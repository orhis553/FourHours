"""Produce a compact English engineering brief from the verified study outputs."""
from pathlib import Path
import os
from datetime import datetime, timezone
import csv
import json
import matplotlib
from reportlab.pdfgen import canvas
from reportlab.lib.pagesizes import A4
from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.utils import ImageReader

ROOT=Path(__file__).resolve().parents[1]
DATA=ROOT/"results"
FIG=ROOT/"docs/figures"
DST=ROOT/"docs/FourHours.pdf"
FONT=Path(matplotlib.get_data_path())/"fonts/ttf"
for k,v in (("Reg","DejaVuSans"),("Bold","DejaVuSans-Bold"),("Mono","DejaVuSansMono")):
    pdfmetrics.registerFont(TTFont(k,str(FONT/(v+".ttf"))))
def table_rows(f):
    with (DATA/f).open(encoding="utf-8") as stream:return list(csv.DictReader(stream))
def obj(f):return json.loads((DATA/f).read_text(encoding="utf8"))
def col(x):return HexColor("#"+x)
ink="102D3C"; dark="0A2634"; aqua="007A6B"; sub="48636E"; rule="D2E1E1"; light="F2F7F5"
mint="74E7C7"; cream="FBFCF8"; gold="FFBD82"; coral="BB5131"
W,H=A4; L=38; R=W-38; width=R-L
# Fixed release date keeps the brief reproducible across rebuilds.
os.environ.setdefault("SOURCE_DATE_EPOCH",str(int(datetime(2026,12,20,tzinfo=timezone.utc).timestamp())))
c=canvas.Canvas(str(DST),pagesize=A4,pageCompression=1,invariant=1)
c.setCreator("FourHours reporting tools")
c.setTitle("FourHours | A reserve for the hours after sunset")
c.setAuthor("Songtao Sang")
c.setSubject("MathWorks Global Student Challenge 2026 | Intelligent Energy Management Systems for Smart Grids")
github="https://github.com/orhis553/FourHours"
def box(x,y,w,h,color,rad=0):
    c.setFillColor(col(color));c.roundRect(x,H-y-h,w,h,rad,fill=1,stroke=0)
def text(x,y,s,size=10,color=ink,f="Reg",right=False,maxwidth=None):
    if maxwidth:assert pdfmetrics.stringWidth(s,f,size)<=maxwidth+.25,(s,pdfmetrics.stringWidth(s,f,size),maxwidth)
    c.setFillColor(col(color));c.setFont(f,size)
    (c.drawRightString if right else c.drawString)(x,H-y,s)
def para(y,s,x=L,w=width,sz=10.3,lead=15,color=ink,f="Reg"):
    lines=[];line=""
    for word in s.split():
        trial=(line+" "+word).strip()
        if line and pdfmetrics.stringWidth(trial,f,sz)>w:
            lines.append(line);line=word
        else:line=trial
    if line:lines.append(line)
    for i,line in enumerate(lines):
        text(x,y+i*lead,line,sz,color,f,maxwidth=w)
    return y+lead*len(lines)
def h2(y,s):text(L,y,s,15,ink,"Bold",maxwidth=width)
def ln(y):box(L,y,width,.65,rule)
def link(x,y,s,url,sz=9.5,color=aqua):
    text(x,y,s,sz,color,"Bold")
    tw=pdfmetrics.stringWidth(s,"Bold",sz)
    if tw+x>R+.5:raise ValueError(s)
    c.linkURL(url,(x,H-y-3,x+tw,H-y+sz+2),relative=0,thickness=0)
    return x+tw
def figure(y,name,h=None):
    img=ImageReader(str(FIG/(name+".png")))
    w0,h0=img.getSize();hh=width*h0/w0 if not h else h
    ww=hh*w0/h0;xx=L+(width-ww)/2
    c.drawImage(img,xx,H-y-hh,ww,hh,mask='auto')
    return y+hh
def normal(n,section,title):
    box(0,0,W,7,aqua)
    text(L,40,"FOURHOURS     /     ENGINEERING BRIEF",8.6,aqua,"Bold")
    text(R,40,section.upper(),8.4,sub,"Mono",True)
    ln(55)
    text(L,94,title,21.0,ink,"Bold",maxwidth=width)
def footer(n):
    ln(789)
    link(L,810,"FourHours",github,8.4)
    text(L+65,810,"Songtao Sang   /   Global Student Challenge 2026",8.1,sub)
    text(R,810,f"{n:02d}   /   04",8.6,aqua,"Mono",True)
    c.showPage()
def grid(y,headers,rows,xs,ht=24,fontsize=9.3,emph=None):
    box(L,y,width,ht,dark,4)
    for j,(x,title) in enumerate(zip(xs,headers)):text(x,y+ht*.67,title,8.4,cream,"Bold",j>0)
    for i,row in enumerate(rows):
        y+=ht
        mark=emph is not None and i==emph
        if i%2==0 or mark:box(L,y,width,ht,"DEF2E9" if mark else light)
        for j,(x,v) in enumerate(zip(xs,row)):text(x,y+ht*.68,str(v),fontsize,aqua if mark else ink,"Bold" if mark else "Reg",j>0)
    return y+ht
summary=obj("study.json")
pol={r["policy"]:r for r in table_rows("policies.csv") if r["cohort"]=="strict"}
ci=next(r for r in table_rows("paired_intervals.csv") if r["comparator"]=="fixed_020")
z=obj("native/native.json");z2=obj("native/community.json")
assert round(float(ci["reduction_pct"]),1)==32.5 and int(ci["homes_lower_loss"])==252
assert z["comparisons"]+z2["comparisons"]==16608
# 1 · Operational decision and headline evidence
box(0,0,W,218,dark)
text(L,39,"MATHWORKS GLOBAL STUDENT CHALLENGE 2026",8.8,mint,"Bold")
text(R,39,"PROJECT 250",9.1,cream,"Mono",True)
text(L-2,99,"FourHours",41,cream,"Bold")
text(L,136,"How much charge should a solar home keep?",18.2,cream,"Bold",maxwidth=width)
e=para(165,"A home battery can reduce the evening bill or keep energy for an unexpected outage. FourHours learns when that reserve matters most and shares charging capacity across homes.",sz=10.6,lead=15.4,color="D8E7E7")
assert e<=218
e=figure(235,"tradeoff")
h2(557,"What changed for a household?")
e=para(582,"A tuned fixed reserve left 110.58 Wh unserved per four-hour event. FourHours left 74.65 Wh. It raised the fully supplied share from 88.96% to 92.11%, added A$2.41 to the mean annual bill and used 34.47 more equivalent full cycles. Battery wear is outside the bill.")
assert e<651
box(L,650,width,99,light,8)
text(L+15,674,"RUN THE TWO-DAY EXAMPLE",8.5,aqua,"Bold")
text(L+15,700,"Open demo/replay.html or call run_demo in MATLAB with Simulink.",10.5,ink,"Bold",maxwidth=width-30)
text(L+15,724,"At 19:30, change the interruption length and watch the two battery trajectories diverge.",9.6,sub,"Reg",maxwidth=width-30)
link(L,771,"Project files",github)
link(L+120,771,"Data and licence",github+"/blob/main/data/README.md")
link(L+274,771,"Native run",github+"/actions/runs/50598259223")
footer(1)
# 2 · Model and AI
normal(2,"Method  /  01","Why the order of sunlight matters")
e=para(122,"Start with an empty battery. A 0.95 kWh demand pulse followed by 1.20 kWh of surplus leaves 0.95 kWh unserved. Reverse the order and the battery supplies the entire load. The same energy totals lead to different outcomes.")
assert e<183
box(L,184,width,82,dark,8)
text(L+16,210,"Loss(x) = b + 0.95 × max(r − x, 0)",14.6,mint,"Mono")
e=para(235,"x is usable DC energy at the start, b is unavoidable AC loss and r is the entry energy beyond which more charge cannot help.",L+16,width-32,9.5,13,"EDF7F4")
assert e<=266
h2(303,"From a four-hour trace to a controller")
e=para(327,"A backward pass finds the breakpoint and unavoidable loss, with explicit limits on inverter power, DC capacity and conversion. MATLAB averages the resulting curves by quarter and half hour. A stochastic dynamic program returns three thresholds per slot for grid charging, local discharge and surplus solar.")
assert e<410
e=figure(398,"overview")
assert e<590
text(L,592,"FourHoursEMS.slx    /    Native MATLAB and Simulink R2025b export",8.6,sub,"Mono")
h2(626,"What generative AI contributed")
e=para(652,"OpenAI Codex wrote the implementation and generated counterexamples. Ten executable cases caught six deliberately altered rules. A second simulator checked 184,320 random paths. A convergence audit exposed a fixed-iteration error, prompting a complete refit with per-home stopping.")
assert e<737
link(L,762,"Derivation and controller",github+"/blob/main/docs/engineering.md")
link(L+214,762,"AI cases and tests",github+"/blob/main/ai/design-notes.md")
footer(2)
# 3 · Comparators and negative results
normal(3,"Evidence  /  02","Where the reserve helps, and where it fails")
e=para(122,"The first year, July 2010 to June 2011, determined the policies. The second set spending allowances and the third tested performance. Ausgrid measured demand and solar. The 5 kWh battery, 2.5 kW inverter, 40% critical load, rates and interruptions are modeled.")
assert e<181
e=figure(181,"who-benefits")
policy_order=[("economic","Price only"),("fixed_02","20% floor"),("fixed_05","50% floor"),("fixed_020","Tuned fixed"),("flat_020","Clock-blind risk"),("clock_020","FourHours")]
lines=[]
for k,desc in policy_order:
    v=pol[k]
    lines.append([desc,f"{float(v['bill_aud']):,.2f}",f"{float(v['unmet_wh']):.2f}",f"{float(v['intact_pct']):.2f}",f"{float(v['efc']):.1f}"])
e=grid(491,["Controller","Bill (AUD/yr)","Unmet (Wh)","Intact (%)","Cycles/yr"],lines,[L+9,281,377,467,R-9],22.6,9.2,5)
e=para(674,"The 50% floor reduced loss further at an additional A$146.18 per home relative to FourHours. Clock-blind risk kept more windows fully served, while FourHours reduced mean loss by 5.13% against that comparison. The best choice depends on which outcome matters to the household.",sz=9.9,lead=14.4)
assert e<748
link(L,765,"All comparison tables",github+"/tree/main/results")
link(L+211,765,"Bootstrap and sensitivity",github+"/blob/main/docs/findings.md")
footer(3)
# 4 · Grid and deployment
normal(4,"Deployment  /  03","Coordinating the midnight charging peak")
e=para(122,"A single scalar limits the part of each battery request purchased from the grid. The rule preserves local PV charging and household service. Any excess that remains after stopping all grid charging is reported as infeasible.")
assert e<183
e=figure(178,"feeder-peak")
h2(500,"How much headroom is enough?")
e=para(523,"The training-year reference of 693.03 kW restricted grid charging in 422 half-hours without exceeding the limit. At 554.42 kW, one interval remained infeasible. The 264-home aggregate has no measured network topology, voltage constraints or line losses.",sz=10.2,lead=14.7)
assert e<=592
h2(614,"Implementation checks")
e=para(639,"Native Simulink and MATLAB agreed across 16,608 values in 17 generated scenarios. The historical run used MATLAB source in GNU Octave with a separate Python replay. A C11 host test stored the policy in 1,152 bytes. Field tests would still need measured circuit priorities, inverter transfer time and protection checks.",sz=10.2,lead=14.7)
assert e<735
link(L,755,"Reproduce",github+"/blob/main/docs/reproduce.md")
link(L+107,755,"Ausgrid archive","https://pierreh.eu/ausgrid-solar-data/")
link(L+250,755,"Berkeley Lab reserve study","https://eta.lbl.gov/publications/bill-savings-vs-backup-power")
footer(4)
c.save()
print(DST.name,DST.stat().st_size,"bytes")
