"""Compile the portable device step and compare it with native Simulink exports."""
import argparse
import csv
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import numpy as np
from scipy.io import loadmat
from independent import P, forward_loss, load_policy, replay, year_data, write_json

ROOT=Path(__file__).resolve().parents[1]


def main(cache,out,cc):
    build=cache/"c_build"
    build.mkdir(parents=True,exist_ok=True)
    binary=build/("check.exe" if os.name=="nt" else "check")
    cmd=[cc,"-std=c11","-O2","-Wall","-Wextra","-Werror",
         str(ROOT/"device/fourhours.c"),str(ROOT/"device/host_check.c"),"-lm","-o",str(binary)]
    subprocess.run(cmd,check=True,timeout=90)
    version=subprocess.check_output([cc,"--version"], text=True,timeout=15).splitlines()[0]
    jobs=[]
    for k in ("dusk","price_only"):
        a=np.genfromtxt(out/"native"/(k+".csv"),delimiter=",",names=True)
        x=np.column_stack([a[v] for v in ("entry","load","pv","online","buy","hold","solar")])
        x[:,4:]=np.rint(x[:,4:]*1000)
        y=np.column_stack([a[v] for v in ("next","grid","loss","spill","charge")])
        jobs.append((x,y))
    all_x=np.vstack([x for x,y in jobs])
    all_y=np.vstack([y for x,y in jobs])
    payload=io.StringIO()
    np.savetxt(payload,all_x,fmt=["%.16g"]*3+["%d"]*4)
    proc=subprocess.run([str(binary)],input=payload.getvalue(),text=True,capture_output=True,check=True,timeout=30)
    observed=np.loadtxt(io.StringIO(proc.stdout))
    np.testing.assert_allclose(observed,all_y,rtol=0,atol=1e-9)
    # Independent evaluation of the effect of quantizing the complete Q-by-clock table.
    home,clean,load,pv=year_data(cache)
    policy=load_policy(cache,"clock_020",home[clean])
    rounded=tuple(np.rint(x*1000)/1000 for x in policy)
    a=replay(load[:,clean]-pv[:,clean],rounded)
    loss=forward_loss(.4*load[:,clean]-pv[:,clean],a["energy"])
    base=[r for r in csv.DictReader((out/"policies.csv").open(encoding="utf8"))
          if r["policy"]=="clock_020" and r["cohort"]=="strict"][0]
    result=dict(compiler=version,compiler_flags="-std=c11 -O2 -Wall -Wextra -Werror",
        policy_bytes=int(proc.stderr.strip().split("=")[1]),
        self_checks=7,signals=5,steps=len(all_x),max_host_native_kwh=float(abs(observed-all_y).max()),
        quantized_bill_aud=float(a["bill"].mean()),quantized_loss_wh=float(1000*loss.mean()),
        quantized_intact_pct=float(100*(loss<=1e-8).mean()),
        bill_delta_aud=float(a["bill"].mean())-float(base["bill_aud"]),
        loss_delta_wh=float(1000*loss.mean())-float(base["unmet_wh"]))
    print(json.dumps(result,indent=2))
    write_json(out/"device.json",result)


if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--cache",type=Path,default=Path("cache"))
    ap.add_argument("--out",type=Path,default=Path("results"))
    ap.add_argument("--cc",default="gcc")
    args=ap.parse_args()
    main(args.cache,args.out,args.cc)
