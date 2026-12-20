"""Connect local solver diagnostics to the released machine-readable results."""
import argparse
import csv
from pathlib import Path
import json
import shutil
import numpy as np
from scipy.io import loadmat
from independent import write_csv,write_json

def package(cache,out):
    audit=cache/"matlab_audit"
    checks=[]
    for key in sorted(cache.glob("*.mat")):
        if key.stem!="economic" and not (len(key.stem.split("_")[-1])==2 and key.stem.startswith(("fixed_","clock_","flat_"))):
            continue
        x=loadmat(key,simplify_cells=True)["pol"]
        checks.append(dict(policy=key.stem,lambda_risk=x["lambda"],floor_fraction=x["floor"],
                           max_period_change_aud=float(np.max(x["finalChange"])),
                           max_daily_sweeps=int(np.max(x["iterations"])),
                           median_daily_sweeps=float(np.median(x["iterations"])),
                           home_quarters_above_tol=int((x["finalChange"]>=x["p"]["periodTol"]).sum()),
                           convex_gap_aud=float(x["convexError"])))
    assert len(checks)==28 and all(v["home_quarters_above_tol"]==0 for v in checks)
    write_csv(out/"fit_diagnostics.csv",checks)
    cols=("state_intervals","net_samples","day_passes","lambda_risk","cal_bill_aud","cal_loss_wh",
          "mean_abs_bill_change_aud","mean_abs_loss_change_wh","max_period_change_aud","convex_gap_aud")
    a=np.loadtxt(audit/"numerics.csv",delimiter=",")
    assert a.shape==(10,10)
    write_csv(out/"numerics.csv",[dict(zip(cols,v)) for v in a])
    cols=("policy","changed_all","changed_strict","max_change_kwh","period_change_8_aud",
          "period_change_final_aud","mean_abs_bill_aud","mean_abs_loss_wh",
          "max_abs_bill_aud","max_abs_loss_wh","base_loss_wh")
    a=np.loadtxt(audit/"horizons.csv",delimiter=",")
    assert a.shape==(4,11)
    keys=["economic","fixed_01","clock_05","clock_08"]
    write_csv(out/"horizons.csv",[dict(zip(cols,[keys[int(v[0])-1]]+v[1:].tolist())) for v in a])
    a=np.loadtxt(audit/"feeder.csv",delimiter=",")
    with (out/"feeder.csv").open(encoding="utf-8") as f:
        rf=[r for r in csv.DictReader(f) if r["policy"]=="clock_020"]
    np.testing.assert_allclose(a[:,[1,5,6]],np.array([[r[k] for k in ("peak_kw","bill_aud","unmet_wh")] for r in rf],float),atol=1e-7,rtol=0)
    assert np.array_equal(a[1:,2],a[1:,3])
    write_csv(out/"feeder_check.csv",[dict(constraint=r["constraint"],peak_kw=v[1],limited_intervals=int(v[4]),
        excess_intervals=int(v[2]),infeasible_intervals=int(v[3]),mean_bill_aud=v[5],unmet_wh=v[6])
        for r,v in zip(rf,a)])
    shutil.copyfile(cache/"meters.json",out/"meters.json")
    meter=json.loads((cache/"meters.json").read_text())
    assert [round(y["mean_use_kwh"]) for y in meter["years"]]==[6980,6596,6387]
    assert [round(y["mean_pv_kwh"]) for y in meter["years"]]==[2119,2083,2181]
    print("Matched all three published annual summaries and all three feeder cases.")
    print("Retained 28 training diagnostics, 10 grid checks and 4 horizon checks.")

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--cache",type=Path,default=Path("cache"))
    ap.add_argument("--out",type=Path,default=Path("results"))
    args=ap.parse_args()
    package(args.cache,args.out)
