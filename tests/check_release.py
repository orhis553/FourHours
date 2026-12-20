"""Verify the public evidence offline with the Python standard library."""
from pathlib import Path
from statistics import mean
import csv
import json
import math
import re
import zipfile

ROOT = Path(__file__).resolve().parents[1]
RESULT = ROOT / "results"


def rows(name):
    with (RESULT/name).open(encoding="utf-8") as f:
        return list(csv.DictReader(f))


def read(name):
    return json.loads((RESULT/name).read_text(encoding="utf-8"))


def close(x, y, error=1e-7):
    assert math.isfinite(float(x)) and abs(float(x)-float(y)) <= error, (x, y)


def check():
    native, agg = read("native/native.json"), read("native/community.json")
    assert native["release"] == "2025b"
    assert native["cases"] + agg["cases"] == 17
    assert native["comparisons"] + agg["comparisons"] == 16608
    assert max(native["maxAbsKWh"],agg["maxAbsKWh"]) < 1e-8
    assert read("native/pipeline.json")["maxBudgetExcessAUD"] < 1e-6
    assert read("native/properties.json")["trajectories"] == 184320
    matrix = rows("native/fault_matrix.csv")
    assert len(matrix) == 10 and len(matrix[0]) == 7
    for k in list(matrix[0])[1:]:
        assert sum(int(r[k]) for r in matrix) > 0
    for f in ("FourHoursEMS", "FourHoursFeeder"):
        with zipfile.ZipFile(ROOT/"models"/(f+".slx")) as z:
            assert z.testzip() is None
            assert "simulink/blockdiagram.xml" in z.namelist()
            assert "R2025b" in z.read("metadata/coreProperties.xml").decode("utf-8")
    for name, entry, loss in [("dusk",1.3,.167979892757),("price_only",.8,.642979892757)]:
        tab = rows("native/"+name+".csv")
        assert len(tab) == 96
        close(tab[39]["entry"],entry)
        close(sum(float(t["loss"]) for t in tab),loss)
        assert [i for i,t in enumerate(tab) if int(t["online"]) == 0] == list(range(39,47))
        for i,t in enumerate(tab):
            close(t["seconds"],1800*i)
            if i: close(t["entry"],tab[i-1]["next"])
            if not int(t["online"]): close(t["grid"],0)
    feeder = rows("native/community.csv")
    assert len(feeder) == 288
    for cap, target in [(30,0),(11,0),(3,29)]:
        panel = [r for r in feeder if int(r["ceiling_kw"]) == cap]
        assert len(panel)==96
        assert sum(float(r["power_kw"]) > cap + 1e-7 for r in panel) == target
    print("PASS  Native archives, 17 cases, both traces, 3 feeder limits and 6 mutations")

    s = read("study.json")
    assert s["strict_homes"] == 264 and s["complete_homes"] == 299
    assert s["starts_per_home"]*s["strict_homes"] == 4623432
    table = {r["policy"]:r for r in rows("policies.csv") if r["cohort"]=="strict"}
    detail = rows("home_metrics.csv")
    assert len(table)==6 and len(detail)==6*264
    home = {}
    for key,row in table.items():
        homes = {int(v["home"]):v for v in detail if v["policy"]==key}
        assert len(homes)==264 and int(row["windows"])==4623432
        for field in ["bill_aud","unmet_wh","intact_pct","efc"]:
            close(mean(float(z[field]) for z in homes.values()), row[field])
        home[key]=homes
    base = home["fixed_020"]
    prop = home["clock_020"]
    assert set(base)==set(prop)
    d = [float(base[i]["unmet_wh"])-float(prop[i]["unmet_wh"]) for i in base]
    assert sum(v>1e-8 for v in d)==252 and sum(v < -1e-8 for v in d)==12
    ci = next(v for v in rows("paired_intervals.csv") if v["comparator"]=="fixed_020")
    close(ci["reduction_wh"],mean(d))
    close(ci["reduction_pct"],100*mean(d)/float(table["fixed_020"]["unmet_wh"]))
    close(ci["extra_aud"],float(table["clock_020"]["bill_aud"])-float(table["fixed_020"]["bill_aud"]))
    assert int(ci["bootstraps"])==10000
    bills=rows("frontier.csv")
    assert len(bills)==15 and all(float(x["cal_bill_aud"])<=float(x["cal_target_aud"])+1e-7 for x in bills)
    for k in ("clock","flat","fixed"):
        z=next(x for x in bills if x["family"]==k and float(x["budget_pct"])==2)
        close(z["test_unmet_wh"],table[k+"_020"]["unmet_wh"])
        close(z["test_bill_aud"],table[k+"_020"]["bill_aud"])
    daily=rows("daily_unserved.csv")
    assert len(daily)==365 and sum(int(r["windows"]) for r in daily)==4623432
    for k in table:
        close(sum(float(x[k]) for x in daily)*1000/4623432,table[k]["unmet_wh"])
    print("PASS  Per-home means, daily sums, 15 budgets, 252 improvements and 12 reversals")

    fit=rows("fit_diagnostics.csv")
    assert len(fit)==28 and max(float(r["max_period_change_aud"]) for r in fit)<1e-10
    assert max(int(r["max_daily_sweeps"]) for r in fit)==42
    for r in rows("crosscheck.csv"):
        assert int(r["homes"])==299
        for field in ("max_bill_gap_aud","max_loss_gap_wh","max_survival_gap_pp","max_bus_error_kwh",
                      "max_state_error_kwh","inverter_limit_excess_kwh","battery_export_kwh"):
            assert abs(float(r[field])) < 1e-7
    for r in rows("feeder_check.csv"):
        peer=next(z for z in rows("feeder.csv") if z["policy"]=="clock_020" and z["constraint"]==r["constraint"])
        close(r["peak_kw"],peer["peak_kw"])
        close(r["unmet_wh"],peer["unmet_wh"])
    assert len(rows("stress.csv"))==32 and len(rows("numerics.csv"))==10
    device=read("device.json")
    assert device["policy_bytes"]==1152 and device["max_host_native_kwh"]<1e-8
    print("PASS  Convergence, independent replay, feeder checks, stress cases and device representation")

    html=(ROOT/"demo/replay.html").read_text(encoding="utf-8")
    payload=json.loads(html.split('<script id="data" type="application/json">')[1].split('</script>')[0])
    assert "{{DATA}}" not in html
    for tableName, entries in payload.items():
        prefix="native/" if tableName in ("community","price_only","dusk") else ""
        source=rows(prefix+tableName+".csv")
        assert len(entries)==len(source)
        for item,sourceRow in zip(entries,source):
            assert set(item)==set(sourceRow)
            for k,v in item.items():
                if isinstance(v,str): assert v==sourceRow[k]
                else: close(v,sourceRow[k])
    for md in ROOT.rglob("*.md"):
        if ".git" in md.parts or "cache" in md.parts or "build" in md.parts: continue
        for link in re.findall(r"\]\(([^)]+)\)",md.read_text(encoding="utf-8")):
            if "://" in link or link.startswith("#"): continue
            target=md.parent/link.split("#")[0]
            assert target.exists(), (md.name,link)
    print("PASS  Offline replay payload and relative documentation links")


if __name__=="__main__":
    check()
