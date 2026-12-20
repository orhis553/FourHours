"""Independent AC-side replay. No Bellman code and no backward outage formula.

All matrices in this module are time by household. Input energies are in kWh
per half hour. Histogram units and any conversion to watts are explicit.
"""
from dataclasses import dataclass
from pathlib import Path
import csv
import json
import numpy as np
from scipy.io import loadmat


@dataclass(frozen=True)
class Plant:
    capacity: float = 5.0
    power: float = 2.5
    dt: float = 0.5
    charge_eff: float = 0.95
    discharge_eff: float = 0.95
    feed_in: float = 0.06


P = Plant()
TIERS = np.repeat([0.16, 0.30, 0.52, 0.30], [12, 20, 10, 6])
LABELS = {"economic": "Price only", "fixed_02": "Fixed 20%", "fixed_05": "Fixed 50%",
          "fixed_020": "Tuned fixed", "flat_020": "Clock-blind risk", "clock_020": "FourHours"}
PRINCIPAL = list(LABELS)
BUDGETS = (5, 10, 20, 40, 80)
FAMILIES = ("fixed", "flat", "clock")


def write_csv(path, rows):
    if not rows:
        raise ValueError("Empty evidence table")
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as stream:
        w = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def write_json(path, obj):
    path.write_text(json.dumps(obj, indent=2, allow_nan=False, default=lambda v: v.item())+"\n",
                    encoding="utf-8")


def year_data(cache, year=2012):
    y = loadmat(cache / f"year_{year}.mat", simplify_cells=True)
    home = y["home"].astype(int)
    clean = y["isClean"].astype(bool)
    assert clean.sum() == 264 and len(home) == 299
    assert np.all(y["isActual"][:, clean])
    return home, clean, np.ascontiguousarray(y["loadAC"]), np.ascontiguousarray(y["pvAC"])


def schedule(n, year):
    # Independent calendar mapping using actual month names.
    d = np.arange(np.datetime64(f"{year}-07-01"), np.datetime64(f"{year+1}-07-01"))
    month = d.astype("datetime64[M]").astype(int) % 12
    phase = ((month - 6) % 12) // 3
    clock = np.arange(n) % 48
    table = 48*np.repeat(phase, 48) + clock
    return table, TIERS[clock]


def bill_only(net, year=2012):
    _, price = schedule(len(net), year)
    return (np.maximum(0, net)*price[:, None]+np.minimum(net, 0)*P.feed_in).sum(axis=0)


def load_policy(cache, key, home=None):
    raw = loadmat(cache / (key + ".mat"), simplify_cells=True)["pol"]
    idx = slice(None) if home is None else np.searchsorted(raw["home"], home)
    if home is not None:
        np.testing.assert_array_equal(raw["home"][idx], home)
    pack = tuple(np.ascontiguousarray(raw[k][:, idx]) for k in ("buy", "hold", "solar"))
    buy, hold, solar = pack
    assert np.all(buy >= -1e-9) and np.all(solar <= P.capacity+1e-9)
    assert np.all(buy <= hold+1e-9) and np.all(hold <= solar+1e-9)
    return pack


def replay(net, policy, plant=P, year=2012, ceiling_kw=None):
    """AC requests → inverter bounds → stored energy. A site cannot export battery energy."""
    t_len, n = net.shape
    idx, price = schedule(t_len, year)
    buy, hold, solar = (np.minimum(x, plant.capacity) for x in policy)
    assert buy.shape == (192, n)
    dt, ec, ed, cap = plant.dt, plant.charge_eff, plant.discharge_eff, plant.capacity
    pmax = plant.power*dt
    energy = np.empty((t_len+1, n))
    grid = np.empty_like(net)
    energy[0] = cap
    res = np.zeros(4)
    denied = np.zeros(n)
    impossible = 0
    excess = 0.0
    for k, j in enumerate(idx):
        e = energy[k]
        z = net[k]
        replenish = np.maximum(0.0, np.maximum((buy[j]-e)/ec, np.minimum(-z, (solar[j]-e)/ec)))
        release = np.maximum(0.0, np.minimum(z, (e-hold[j])*ed))
        flow = np.minimum((cap-e)/ec, np.maximum(-e*ed,
                          np.clip(replenish-release, -pmax, pmax)))
        if ceiling_kw is not None:
            # Each home keeps its PV. Throttle only the AC charging bought from
            # the feeder, never the inflexible load, PV or on-site discharge.
            request = np.maximum(flow-np.maximum(-z, 0.0), 0.0)
            pre = np.sum(z+flow-request)
            room = max(0.0, ceiling_kw*dt-pre)
            if pre > ceiling_kw*dt + 1e-9:
                impossible += 1
            if request.sum() > room:
                trimmed = request*(1.0-room/request.sum())
                flow -= trimmed
                denied += trimmed
            excess = max(excess, np.sum(z+flow)-max(ceiling_kw*dt, pre))
        grid[k] = z+flow
        delta = np.maximum(0, flow)*ec + np.minimum(0, flow)/ed
        energy[k+1] = e+delta
        res[0] = max(res[0], float(np.max(np.abs(grid[k]-z-flow))))
        res[1] = max(res[1], float(np.max(np.abs(energy[k+1]-e-delta))))
        res[2] = max(res[2], float(np.max(np.abs(flow))-pmax))
        res[3] = max(res[3], float(np.max(np.maximum(-flow, 0)-np.maximum(0, z))))
    assert res.max() < 1e-9 and excess < 1e-8
    assert energy.min() >= -1e-9 and energy.max() <= cap+1e-9
    refill = (cap-energy[-1])/ec
    day_bill = np.maximum(0, grid)*price[:, None]+np.minimum(0, grid)*plant.feed_in
    cost = day_bill.sum(axis=0)+refill*min(price)
    efc = (np.abs(np.diff(energy, axis=0)).sum(axis=0)+cap-energy[-1])/(2*cap)
    return {"energy": energy, "grid": grid, "bill": cost, "refill": refill, "efc": efc,
            "residual": res, "denied": denied, "infeasible_steps": impossible,
            "avoidable_excess_kw": excess/dt}


def forward_loss(net_critical, entry, steps=8, plant=P):
    """Start an isolated battery at each row. Run the actual sequence with clipping."""
    n, homes = net_critical.shape
    windows = n-steps+1
    out = np.zeros((windows, homes))
    ec, ed, cap = plant.charge_eff, plant.discharge_eff, plant.capacity
    limit = plant.dt*plant.power
    for a in range(0, windows, 512):
        b = min(windows, a+512)
        x = np.broadcast_to(entry, (n+1, homes))[a:b].copy() if np.isscalar(entry) else entry[a:b].copy()
        for j in range(steps):
            d = net_critical[a+j:b+j]
            use = np.minimum(np.maximum(d, 0), np.minimum(x*ed, limit))
            take = np.minimum(np.maximum(-d, 0), np.minimum((cap-x)/ec, limit))
            out[a:b] += np.maximum(d-use, 0)
            x = np.clip(x + take*ec - use/ed, 0, cap)
    return out


def check_primary(cache, key, home, clean, a, loss, unavoidable):
    """Check the independently computed arrays against per-home MATLAB source results."""
    grid = a["grid"]
    predicted = np.column_stack([home, clean, a["bill"], loss.mean(0)*1e3,
                                 (loss <= 1e-8).mean(0)*100, a["energy"][:len(loss)].mean(0),
                                 np.maximum(grid, 0).sum(0), np.maximum(-grid, 0).sum(0), a["efc"],
                                 np.maximum(0, grid.max(0))/P.dt, a["refill"], unavoidable])
    actual = np.loadtxt(cache / "matlab_audit" / (key+".csv"), delimiter=",")
    np.testing.assert_allclose(predicted, actual, rtol=2e-10, atol=2e-7)
    delta = np.abs(actual-predicted)
    return {"policy": key, "homes": len(home), "max_bill_gap_aud": delta[:, 2].max(),
            "max_loss_gap_wh": delta[:, 3].max(), "max_survival_gap_pp": delta[:, 4].max(),
            "max_bus_error_kwh": a["residual"][0], "max_state_error_kwh": a["residual"][1],
            "inverter_limit_excess_kwh": a["residual"][2],
            "battery_export_kwh": a["residual"][3]}


def monthly_grid(cache, key, daily, n=365):
    assert len(daily) == n
    np.savetxt(cache / (key+"_daily.csv"), daily, delimiter=",", fmt="%.10g")


def metric_row(key, a, loss, mask, cohort, plant=P):
    x = loss[:, mask]
    g = a["grid"][:, mask]
    return dict(policy=key, cohort=cohort, homes=int(mask.sum()), windows=x.size,
                bill_aud=a["bill"][mask].mean(), unmet_wh=1e3*x.mean(),
                intact_pct=100*(x <= 1e-8).mean(), tail95_wh=1e3*np.quantile(x,.95),
                import_kwh=np.maximum(g,0).sum()/mask.sum(), export_kwh=np.maximum(-g,0).sum()/mask.sum(),
                coincident_peak_kw=g.sum(axis=1).max()/plant.dt, efc=a["efc"][mask].mean(),
                dc_mean_kwh=a["energy"][:-1,mask].mean(), final_refill_kwh=a["refill"][mask].mean())


def daily_panel(loss, mask):
    tot = loss[:, mask].sum(axis=1)
    day = np.arange(len(loss))//48
    return np.column_stack((np.bincount(day, weights=tot), np.bincount(day)*mask.sum()))


def save_policy_trace(cache, key, clean, a, loss):
    # Local analysis only. Individual traces are not distributed in the project.
    np.savez(cache/(key+"_paths.npz"), energy=a["energy"][:, clean], grid=a["grid"][:, clean],
             loss=loss[:, clean])


def evaluate(cache: Path, out: Path):
    home, clean, load, pv = year_data(cache)
    net = load-pv
    crit = .4*load-pv
    pv_bill = bill_only(net)
    unavoidable = 1e3*forward_loss(crit, P.capacity).mean(0)
    tables, evidence, house_rows, frontier, quality, daily = [], [], [], [], [], {}
    keys = PRINCIPAL+[f"{fam}_{b:03}" for b in BUDGETS for fam in FAMILIES if b != 20]
    for key in keys:
        pol = load_policy(cache, key, home)
        a = replay(net, pol)
        loss = forward_loss(crit, a["energy"])
        assert np.min(loss.mean(0)*1000-unavoidable) >= -1e-8
        if key in PRINCIPAL:
            evidence.append(check_primary(cache, key, home, clean, a, loss, unavoidable))
            for cohort, mask in (("strict", clean), ("complete", np.ones_like(clean))):
                tables.append(metric_row(key,a,loss,mask,cohort))
            l = loss.mean(axis=0)*1e3
            s = (loss <= 1e-8).mean(axis=0)*100
            for col in np.flatnonzero(clean):
                house_rows.append(dict(home=int(home[col]),policy=key,bill_aud=a["bill"][col],
                                       unmet_wh=l[col], intact_pct=s[col],efc=a["efc"][col],
                                       full_unmet_wh=unavoidable[col],pv_only_aud=pv_bill[col]))
            daily[key] = daily_panel(loss,clean)
            save_policy_trace(cache,key,clean,a,loss)
        if len(key.split("_")[-1])==3 and key!="economic":
            m=loadmat(cache / (key + ".mat"),simplify_cells=True)["pol"]
            b=int(key.split("_")[-1])/10
            frontier.append(dict(policy=key, family=key.split("_")[0],budget_pct=b,
                                 cal_target_aud=m["calTarget"][clean].mean(),
                                 cal_bill_aud=m["calCost"][clean].mean(),
                                 cal_endpoints=int(m["calCapped"][clean].sum()),
                                 test_bill_aud=a["bill"][clean].mean(),
                                 test_unmet_wh=loss[:,clean].mean()*1e3,
                                 test_intact_pct=(loss[:,clean]<=1e-8).mean()*100))
        print(f"{key:12} {a['bill'][clean].mean():.3f} AUD   {1e3*loss[:,clean].mean():.4f} Wh",flush=True)
        del a, loss
    write_csv(out/"policies.csv",tables)
    write_csv(out/"crosscheck.csv",evidence)
    write_csv(out/"home_metrics.csv",house_rows)
    write_csv(out/"frontier.csv",sorted(frontier,key=lambda z:(z["family"],z["budget_pct"])))
    write_csv(out/"daily_unserved.csv",[
        dict(day=i+1,windows=int(daily["economic"][i,1]),
             **{key:daily[key][i,0] for key in PRINCIPAL}) for i in range(365)])
    write_json(out/"study.json",dict(strict_homes=int(clean.sum()),complete_homes=len(home),
        starts_per_home=len(net)-7,year_start="2012-07-01",year_end="2013-06-30",
        pv_only_aud=pv_bill[clean].mean(),pv_only_coincident_peak_kw=net[:,clean].sum(1).max()/P.dt,
        full_unmet_wh=unavoidable[clean].mean(),input_archive=json.loads((cache/"meters.json").read_text())["archive_sha256"]))


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache",type=Path,default=Path("cache"))
    parser.add_argument("--out",type=Path,default=Path("results"))
    args=parser.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    evaluate(args.cache,args.out)
