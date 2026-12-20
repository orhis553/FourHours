"""Sensitivity to outage duration, load priority, plant ageing and a shared feeder."""
from pathlib import Path
import argparse
import numpy as np
from scipy.io import loadmat
from independent import (P, Plant, year_data, schedule, load_policy, replay, forward_loss, write_csv,
                         write_json, TIERS)

POLICIES=("economic","fixed_020","flat_020","clock_020")


def stress(cache,out):
    ids, primary, trload, trpv = year_data(cache,2010)
    train_power = (trload[:,primary]-trpv[:,primary]).sum(1)/P.dt
    ceiling = train_power.max()
    del trload,trpv
    ids, clean, g, s = year_data(cache)
    assert np.array_equal(primary,clean)
    home=ids[clean]
    load, pv = np.ascontiguousarray(g[:,clean]), np.ascontiguousarray(s[:,clean])
    del g,s
    net=load-pv
    # Test the trained policies without retuning. One factor changes at a time.
    perf,feeder,diurnal,details=[],[],[],[]
    cases=[("2h",.4,4),("4h",.4,8),("8h",.4,16),("20pc",.2,8),("60pc",.6,8)]
    names = ["nominal","faded","low_pv","demand_surge"]
    derated=Plant(capacity=4.0,power=1.75,charge_eff=.9,discharge_eff=.9)
    for key in POLICIES:
        pol=load_policy(cache,key,home)
        with np.load(cache/(key+"_paths.npz")) as archive:
            energy=archive["energy"]
            base_grid=archive["grid"]
        for name,fraction,span in cases:
            loss=forward_loss(fraction*load-pv,energy,steps=span)
            perf.append(dict(policy=key,scenario=name,critical=fraction,hours=span/2,
                 windows=loss.size,unmet_wh=loss.mean()*1e3,intact_pct=(loss<=1e-8).mean()*100))
            if name=="4h":
                for j in range(48):
                    mask=np.arange(j,len(loss),48)
                    diurnal.append(dict(policy=key,start_minute=j*30,starts=len(mask)*len(home),
                        mean_entry_kwh=energy[mask].mean(),loss_wh=loss[mask].mean()*1e3,
                        intact_pct=100*(loss[mask]<=1e-8).mean(),
                        mean_power_kw=base_grid[j::48].sum(1).mean()/P.dt,
                        max_power_kw=base_grid[j::48].sum(1).max()/P.dt))
            del loss
        del energy
        for name,dem,gen,plant in (("faded",1.,1.,derated),("low_pv",1.,.75,P),
                                    ("demand_surge",1.25,1.,P)):
            a=replay(dem*load-gen*pv,pol,plant=plant)
            loss=forward_loss(.4*dem*load-gen*pv,a["energy"],plant=plant)
            perf.append(dict(policy=key,scenario=name,critical=.4,hours=4,windows=loss.size,
                             unmet_wh=1e3*loss.mean(),intact_pct=100*(loss<=1e-8).mean()))
            del a,loss
        for factor in (None,1.0,.8):
            cap=None if factor is None else factor*ceiling
            a=replay(net,pol,ceiling_kw=cap)
            if factor is None:
                np.testing.assert_allclose(a["grid"],base_grid,rtol=0,atol=1e-8)
            loss=forward_loss(.4*load-pv,a["energy"])
            power=a["grid"].sum(1)/P.dt
            ref=cap if cap is not None else ceiling
            feeder.append(dict(policy=key,
                 constraint="none" if factor is None else f"{int(100*factor)}pct_training_peak",
                 training_peak_kw=ceiling,threshold_kw=ref,peak_kw=power.max(),
                 intervals_above=int((power>ref+1e-7).sum()),inelastic_overloads=a["infeasible_steps"] if cap else "",
                 avoidable_excess_kw=a["avoidable_excess_kw"] if cap else "",
                 bill_aud=a["bill"].mean(),unmet_wh=1e3*loss.mean(),intact_pct=100*(loss<=1e-8).mean(),
                 restricted_requests_kwh_per_home=a["denied"].mean()))
            if key=="clock_020" and factor in [None,1.]:
                if cap is None:
                    uncapped=power.copy()
                else:
                    base=net.sum(axis=1)/P.dt
                    for j in range(48):
                        details.append(dict(start_minute=j*30,pv_only_kw=base[j::48].mean(),
                                  capped_kw=power[j::48].mean(),uncapped_kw=uncapped[j::48].mean(),
                                  pv_only_max_kw=base[j::48].max(),capped_max_kw=power[j::48].max(),
                                  uncapped_max_kw=uncapped[j::48].max()))
                    np.savez(cache/"feeder_local.npz",uncontrolled=uncapped,coordinated=power,original=base)
            del a,loss
        del base_grid
        print(key,"stress and feeder cases complete",flush=True)
    write_csv(out/"stress.csv",perf)
    write_csv(out/"feeder.csv",feeder)
    write_csv(out/"by_clock.csv",diurnal)
    write_csv(out/"feeder_profile.csv",details)
    # Compare transparent historical profiles with day-persistence, no look-ahead.
    f=loadmat(cache/"profiles.mat",simplify_cells=True)["f"]
    table,_=schedule(len(net),2012)
    forecast=[]
    for label,actual,signal in [("general",load,"loadMean"),("solar",pv,"pvMean"),("net",net,"netMean")]:
        pred=f[signal][:,clean][table]
        for method,estimate in [("seasonal_clock",pred[48:]),("yesterday",actual[:-48])]:
            delta=estimate-actual[48:]
            forecast.append(dict(channel=label,method=method,count=delta.size,
                         mae_wh=1000*np.abs(delta).mean(),rmse_wh=1000*np.sqrt(np.mean(delta**2))))
    write_csv(out/"profiles.csv",forecast)


if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--cache",type=Path,default=Path("cache"))
    ap.add_argument("--out",type=Path,default=Path("results"))
    args=ap.parse_args()
    stress(args.cache,args.out)
