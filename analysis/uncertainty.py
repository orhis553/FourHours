"""Paired bootstrap, chronological block sensitivity and budget checks."""
import argparse
import csv
import json
from pathlib import Path
import numpy as np
from independent import PRINCIPAL, write_csv, write_json


def rows(f):
    with f.open(encoding="utf-8") as s:
        return list(csv.DictReader(s))


def interval(d):
    return [float(x) for x in np.quantile(d,[.025,.975])]


def analysis(out):
    x = rows(out/"home_metrics.csv")
    data = {}
    for k in PRINCIPAL:
        s = sorted([r for r in x if r["policy"] == k], key=lambda r: int(r["home"]))
        data[k] = np.array([[float(r[a]) for a in ("home","bill_aud","unmet_wh","intact_pct","efc")] for r in s])
    ref = data["clock_020"]
    N = len(ref)
    assert N == 264
    B = 10000
    rng = np.random.default_rng(20261220)
    samples = rng.integers(0,N,(B,N),dtype=np.int32)
    comp = []
    for key in PRINCIPAL:
        if key=="clock_020":
            continue
        z = data[key]
        assert np.array_equal(z[:,0],ref[:,0])
        loss = z[:,2]-ref[:,2]
        cost = ref[:,1]-z[:,1]
        survive = ref[:,3]-z[:,3]
        rel = 100*loss.mean()/z[:,2].mean()
        lb = loss[samples].mean(1)
        relative = 100*lb/z[:,2][samples].mean(1)
        r = dict(comparator=key,n=N,bootstraps=B,homes_lower_loss=int((loss>1e-8).sum()),
                 homes_tied_loss=int((abs(loss)<=1e-8).sum()),homes_higher_loss=int((loss < -1e-8).sum()),
                 homes_lower_cost_and_loss=int(((cost < -1e-8)&(loss>1e-8)).sum()),
                 median_home_wh=float(np.median(loss)))
        for name, val, boots in [("reduction_wh",loss.mean(),lb), ("reduction_pct",rel,relative),
                ("extra_aud",cost.mean(),cost[samples].mean(1)),
                ("coverage_change_pp",survive.mean(),survive[samples].mean(1)),
                ("extra_efc",(ref[:,4]-z[:,4]).mean(),(ref[:,4]-z[:,4])[samples].mean(1))]:
            r[name]=val
            r[name+"_lo"],r[name+"_hi"]=interval(boots)
        comp.append(r)
    write_csv(out/"paired_intervals.csv",comp)
    daily=rows(out/"daily_unserved.csv")
    assert sum(int(r["windows"]) for r in daily)==4623432
    assert len(daily)==365
    days = len(daily)
    def col(k): return np.array([float(r[k]) for r in daily])
    # Resample the entire panel synchronously, allowing common weather shocks.
    # Circular blocks preserve the 365-day calendar length and adjacent windows.
    streak=14
    boot=[]
    for _ in range(B//250):
        start=rng.integers(0,days,(250,(days+streak-1)//streak))
        index=((start[:,:,None]+np.arange(streak)) % days).reshape(250,-1)[:,:days]
        den=col("fixed_020")[index].sum(1)
        num=col("clock_020")[index].sum(1)
        boot.extend((100*(den-num)/den).tolist())
    frontier=rows(out/"frontier.csv")
    c = next(r for r in frontier if r["policy"]=="clock_020")
    bill=float(c["test_bill_aud"])
    fixed = sorted([(float(r["test_bill_aud"]),float(r["test_unmet_wh"])) for r in frontier if r["family"]=="fixed"])
    assert fixed[0][0] < bill < fixed[-1][0]
    adj=np.interp(bill,*zip(*fixed))
    summary = dict(seed=20261220, replicates=B, paired_unit="household",block_length_days=streak,
            temporal_block_reduction_pct=interval(boot),matched_aud=bill,
            interpolated_fixed_wh=adj, descriptive_matched_reduction_pct=100*(1-float(c["test_unmet_wh"])/adj))
    write_json(out/"robustness_summary.json",summary)
    print(json.dumps(comp[3],indent=2))
    print(json.dumps(summary,indent=2))


if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out",type=Path,default=Path("results"))
    analysis(ap.parse_args().out)
