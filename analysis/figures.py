"""Render the checked policy, feeder and household summaries without a network."""
import argparse
import csv
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
from matplotlib import pyplot as plt
from matplotlib.ticker import StrMethodFormatter
import numpy as np

INK="#102D3C"; GREEN="#007D70"; ORANGE="#C24F30"; GREY="#506978"
LINE="#D4E1E4"; PAPER="#F5F8F6"; BLUE="#496BBA"
plt.rcParams.update({"font.family":"DejaVu Sans","font.size":10,"text.color":INK,
                     "axes.labelcolor":GREY,"axes.edgecolor":LINE,"axes.spines.top":False,
                     "axes.spines.right":False,"axes.spines.left":False,"axes.linewidth":.7,
                     "xtick.color":GREY,"ytick.color":GREY,"xtick.major.size":0,"ytick.major.size":0,
                     "svg.fonttype":"none","svg.hashsalt":"FourHours-2026",
                     "figure.facecolor":PAPER,"axes.facecolor":PAPER})


def read(f):
    with f.open(encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def vec(rows,key):
    return np.array([float(r[key]) for r in rows])


def axis(fig,pos):
    a=fig.add_axes(pos)
    a.set_axisbelow(True)
    a.grid(axis="y",color=LINE,lw=.8)
    a.tick_params(axis="both",labelsize=9,pad=7)
    return a


def heading(tag,title,sub):
    f=plt.figure(figsize=(12,6.7))
    f.text(.056,.934,tag,color=GREEN,weight="bold",size=9,va="top")
    f.text(.055,.868,title,weight="bold",size=22,va="top")
    f.text(.056,.79,sub,color=GREY,size=10.6,va="top")
    return f


def export(f,root,name,foot):
    f.text(.055,.045,foot,size=8.9,color=GREY)
    f.savefig(root/(name+".png"),dpi=180)
    svg=root/(name+".svg")
    f.savefig(svg,metadata={"Date":None})
    text=svg.read_text(encoding="utf-8")
    svg.write_text("\n".join(row.rstrip() for row in text.splitlines())+"\n",encoding="utf-8",newline="\n")
    plt.close(f)


def panel(f,x,arr):
    for y,text,sz,col,bold in arr:
        f.text(x,y,text,size=sz,color=col,weight="bold" if bold else "normal")


def tradeoff(src,dst):
    rows=read(src/"frontier.csv")
    ci=next(r for r in read(src/"paired_intervals.csv") if r["comparator"]=="fixed_020")
    f=heading("01    /    HELD-OUT YEAR     •     JUL 2012 – JUN 2013",
              "How much backup does the same allowance buy?",
              "Each point is a policy calibrated on the preceding year. Lower and farther left is better.")
    a=axis(f,[.09,.202,.54,.47])
    a.set_xlim(1020,1155); a.set_ylim(15,163)
    a.set_yticks([25,50,75,100,125,150])
    a.set_xticks(np.arange(1025,1151,25));a.xaxis.set_major_formatter(StrMethodFormatter('{x:,.0f}'))
    a.set_xlabel("Mean annual variable bill per home (AUD)",labelpad=9)
    a.set_ylabel("Unserved energy per four-hour outage (Wh)",labelpad=9)
    for key,marker,ls,col in [("fixed","s","-",ORANGE),("flat","^","--",BLUE),("clock","o","-",GREEN)]:
        r=sorted([v for v in rows if v["family"]==key],key=lambda v:float(v["budget_pct"]))
        x,y=vec(r,"test_bill_aud"),vec(r,"test_unmet_wh")
        a.plot(x,y,marker=marker,color=col,ls=ls,markersize=6,lw=2.2,markeredgecolor=PAPER,markeredgewidth=.8)
        if key in ("clock","fixed"):
            a.scatter(x[2],y[2],s=160,facecolor="none",edgecolor=col,lw=1.3,zorder=8)
            a.annotate(f"{y[2]:.1f} Wh", (x[2],y[2]), xytext=((12,9) if key=="fixed" else (-17,-24)),
                       textcoords="offset points",fontsize=9,weight="bold",color=col)
    for x,key,c,mark in [(.094,"FourHours",GREEN,"●"),(.246,"Tuned fixed",ORANGE,"■"),(.39,"Clock-blind risk",BLUE,"▲")]:
        f.text(x,.705,mark+"  "+key,color=c,size=10,weight="bold")
    f.add_artist(plt.Line2D([.671,.671],[.19,.7],transform=f.transFigure,color=LINE))
    panel(f,.703,[(.675,"2% CALIBRATION ALLOWANCE",9,GREY,True),
                  (.558,f"{float(ci['reduction_pct']):.1f}%",40,GREEN,True),
                  (.505,"less unmet energy",15,INK,True),
                  (.448,f"95% interval   {float(ci['reduction_pct_lo']):.1f}–{float(ci['reduction_pct_hi']):.1f}%",10.5,GREY,False),
                  (.347,"+A$"+f"{float(ci['extra_aud']):.2f}",19,INK,True),
                  (.301,"per home in the test year",10.3,GREY,False),
                  (.212,f"{ci['homes_lower_loss']} of {ci['n']} homes improved.",11,INK,True)])
    export(f,dst,"tradeoff","Ausgrid meter replay  /  264 homes  /  4,623,432 overlapping starts  /  10,000 paired household resamples")


def feeder(src,dst):
    rows=read(src/"feeder_profile.csv")
    tab=[r for r in read(src/"feeder.csv") if r["policy"]=="clock_020"]
    f=heading("02    /    VIRTUAL FEEDER     •     264 HOMES","Synchronized charging pushes the peak to midnight",
              "Only grid charging is scaled. Each curve shows the largest half-hour import at that clock time across the year.")
    a=axis(f,[.09,.202,.59,.458])
    x=vec(rows,"start_minute")/60
    for c,label,col,style in [("pv_only_max_kw","PV only",GREY,":"),("uncapped_max_kw","Independent",ORANGE,"-"),
                              ("capped_max_kw","Shared limit",GREEN,"-")]:
        z=vec(rows,c)
        a.step(np.r_[x,24],np.r_[z,z[-1]],where="post",label=label,color=col,ls=style,lw=2.2)
    a.set_xlim(0,24);a.set_ylim(0,980)
    a.set_xticks(np.arange(0,25,4),[f"{t:02}:00" for t in range(0,25,4)])
    a.set_ylabel("Peak net import (kW)",labelpad=10);a.set_xlabel("Meter clock",labelpad=8)
    a.legend(ncol=3,loc="lower left",bbox_to_anchor=(-.02,1.015),frameon=False,fontsize=9.5)
    a.axhline(float(tab[1]["threshold_kw"]),ls=(0,(3,4)),lw=.9,color=GREEN,alpha=.7)
    incr=float(tab[1]['unmet_wh'])-float(tab[0]['unmet_wh'])
    panel(f,.724,[(.663,"INDEPENDENT",9,ORANGE,True),(.577,f"{float(tab[0]['peak_kw']):.1f} kW",24,ORANGE,True),
                  (.481,"COORDINATED",9,GREEN,True),(.395,f"{float(tab[1]['peak_kw']):.1f} kW",24,GREEN,True),
                  (.281,f"+{incr:.2f} Wh",18,INK,True),(.228,"unserved per interruption",10,GREY,False)])
    export(f,dst,"feeder-peak","Limit set from the training-year PV-only peak. This aggregate omits network topology, voltages and line losses.")


def distribution(src,dst):
    allr=read(src/"home_metrics.csv")
    def loss(k):
        return {int(a["home"]):float(a["unmet_wh"]) for a in allr if a["policy"]==k}
    fixed,proposed=loss("fixed_020"),loss("clock_020")
    assert set(fixed)==set(proposed)
    delta=np.sort([fixed[i]-proposed[i] for i in fixed])
    rows=read(src/"by_clock.csv")
    worse=int((delta<0).sum())
    f=heading("03    /    FAILURE ANALYSIS     •     HELD-OUT YEAR","The benefit depends on the home and the hour",
              f"A lower average shortfall still leaves {worse} homes worse off. Both panels use the same calibrated comparison.")
    a=axis(f,[.09,.212,.366,.42]); b=axis(f,[.566,.212,.387,.42])
    a.bar(np.arange(1,len(delta)+1),delta,width=1,color=np.where(delta>=0,GREEN,ORANGE),linewidth=0)
    a.axhline(0,color=INK,lw=.7);a.set_xlim(0,265);a.set_xticks([1,66,132,198,264])
    a.set_ylabel("Fixed minus FourHours (Wh)",labelpad=8);a.set_xlabel("Household rank by change",labelpad=8)
    f.text(.09,.696,"A    Household differences",weight="bold",size=12)
    f.text(.566,.696,"B    Mean shortfall by start time",weight="bold",size=12)
    for key,label,c in [("fixed_020","Tuned fixed",ORANGE),("clock_020","FourHours",GREEN)]:
        z=[r for r in rows if r["policy"]==key]
        b.plot(vec(z,"start_minute")/60,vec(z,"loss_wh"),lw=2.5,color=c,label=label)
    b.set_xlim(0,24);b.set_xticks([0,6,12,18,24],["00:00","06:00","12:00","18:00","24:00"])
    b.set_ylabel("Unserved energy (Wh)",labelpad=7);b.set_xlabel("Outage start on the meter clock",labelpad=8)
    b.legend(frameon=False,fontsize=9,loc="upper left",bbox_to_anchor=(.085,1))
    export(f,dst,"who-benefits","The rank plot pairs policies within each home. Synthetic outages begin before the first affected dispatch step.")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input",type=Path,default=Path("results"))
    parser.add_argument("--output",type=Path,default=Path("docs/figures"))
    opts=parser.parse_args()
    opts.output.mkdir(exist_ok=True,parents=True)
    for function in (tradeoff,feeder,distribution):function(opts.input,opts.output)
