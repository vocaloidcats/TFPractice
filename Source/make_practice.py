"""Makes the level, meshes, materials and screens of TFPractice. Run it from the TFMods folder."""
import json, math, os, struct, re
ONLINE=os.environ.get("OFFLINE")!="1"   # see make_offline.py
A="TFPractice/Assets/"
def dump(name,d,indent=1): json.dump(d,open(A+name+".json","w"),indent=indent)

# ---- Meshes ----
def glb(out,pos,nrm,uv,idx):
    pack=lambda rows:b"".join(struct.pack("<%df"%len(r),*r) for r in rows)
    parts=[pack(pos),pack(nrm),pack(uv),struct.pack("<%dH"%len(idx),*idx)]
    views,off,blob=[],0,b""
    for i,p in enumerate(parts):
        p+=b"\0"*(-len(p)%4)
        views.append({"buffer":0,"byteOffset":len(blob),"byteLength":len(p),"target":34963 if i==3 else 34962}); blob+=p
    acc=[{"bufferView":0,"componentType":5126,"count":len(pos),"type":"VEC3","min":[min(p[i] for p in pos) for i in range(3)],"max":[max(p[i] for p in pos) for i in range(3)]},
         {"bufferView":1,"componentType":5126,"count":len(pos),"type":"VEC3"},{"bufferView":2,"componentType":5126,"count":len(pos),"type":"VEC2"},{"bufferView":3,"componentType":5123,"count":len(idx),"type":"SCALAR"}]
    g={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":"M"}],"materials":[{"name":"M"}],
       "meshes":[{"name":"M","primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"TEXCOORD_0":2},"indices":3,"material":0}]}],"buffers":[{"byteLength":len(blob)}],"bufferViews":views,"accessors":acc}
    j=json.dumps(g).encode(); j+=b" "*(-len(j)%4)
    open(A+out,"wb").write(struct.pack("<4sII",b"glTF",2,28+len(j)+len(blob))+struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(blob),b"BIN\0")+blob)
# A flat disc, 1 m across, lying down.
N=24
glb("dot.glb",[(0,0,0)]+[(.5*math.cos(2*math.pi*i/N),0,.5*math.sin(2*math.pi*i/N)) for i in range(N)],[(0,1,0)]*(N+1),[(.5,.5)]*(N+1),[k for i in range(N) for k in (0,1+(i+1)%N,1+i)])
# A box standing on its origin: half widths and height in m.
def box(x,h,z,tile=4.0):
    faces=[((0,1,0),(1,0,0),(0,0,-1),(0,h,0),x,z),((1,0,0),(0,0,-1),(0,1,0),(x,h/2,0),z,h/2),((-1,0,0),(0,0,1),(0,1,0),(-x,h/2,0),z,h/2),
           ((0,0,1),(1,0,0),(0,1,0),(0,h/2,z),x,h/2),((0,0,-1),(-1,0,0),(0,1,0),(0,h/2,-z),x,h/2)]
    pos,nrm,uv,idx=[],[],[],[]
    for n,u,v,c,hu,hv in faces:
        b=len(pos)
        for su,sv in ((-1,-1),(1,-1),(1,1),(-1,1)):
            pos.append(tuple(c[i]+u[i]*su*hu+v[i]*sv*hv for i in range(3))); nrm.append(n); uv.append(((su+1)*hu/tile,(1-sv)*hv/tile))
        idx+=[b,b+1,b+2,b,b+2,b+3]
    return pos,nrm,uv,idx
glb("cube.glb",*box(.5,1.0,.5,1.0))
glb("ground.glb",*[[(x,y-1,z) for x,y,z in p] if i==0 else p for i,p in enumerate(box(.5,1.0,.5))])
# A flat sign lying on the ground, w x h in m, its text readable for somebody who looks along +X. cell: its part of the picture.
def sign(out,w,h,cell):
    pos=[(-y,0,x) for x,y in ((h/2,-w/2),(h/2,w/2),(-h/2,w/2),(-h/2,-w/2))]; u0,v0,u1,v1=cell
    glb(out,pos,[(0,1,0)]*4,[(u0,v0),(u1,v0),(u1,v1),(u0,v1)],[0,1,2,0,2,3])
def mesh(name,src,mat,col="none"):
    m=f"/TFPractice/Materials/{mat}.{mat}"
    dump(name,{"kind":"staticMesh","package":"/TFPractice/Meshes/"+name,"source":src,"scale":100.0,"collision":col,"materials":[m if mat.startswith("MI_") else {"$object":m,"class":"/Script/Engine.Material"}]})
def material(name,body,**k):
    dump("M_"+name,{"kind":"material","package":"/TFPractice/Materials/M_"+name,"domain":"surface","shadingModel":"defaultLit","blendMode":"opaque","twoSided":False,"shader":f"M_{name}.hlsl",**k})
    open(A+f"M_{name}.hlsl","w").write("//MAIN\nFSurfaceOutput MainPS(FSurfaceInput In)\n{\n    FSurfaceOutput Out = DefaultSurfaceOutput(In);\n"+"".join(f"    {l}\n" for l in body)+"    return Out;\n}\n")
material("Red",["Out.Emissive = DotColor.rgb * Brightness;"],shadingModel="unlit",twoSided=True,scalars={"Brightness":1.6},vectors={"DotColor":[1,.06,.03,1]})
mesh("SM_DotRed","dot.glb","M_Red")
# Colours are linear.
for name,c in (("Yellow",[.93,.5,.024,1]),("White",[.78,.79,.8,1]),("Dark",[.012,.0103,.0144,1]),("Board",[.42,.43,.45,1])):
    material(name,["Out.BaseColor = Tint.rgb;","Out.Roughness = 0.75;"],vectors={"Tint":c}); mesh("SM_Cube"+name,"cube.glb","M_"+name,"box")
mesh("SM_Ground","ground.glb","M_Dark","box")
for name in ("Numbers","Boards"): dump("T_"+name,{"kind":"texture","package":"/TFPractice/Textures/T_"+name,"source":f"T_{name}.png","srgb":True,"generateMips":True})
tex=lambda n:{n:f"/TFPractice/Textures/T_{n}.T_{n}"}
material("Numbers",["Out.OpacityMask = SampleTexture_Numbers(In.UV0).r;","Out.BaseColor = float3(0.78, 0.79, 0.8);","Out.Roughness = 0.75;"],blendMode="masked",opacityMaskClipValue=.4,twoSided=True,textures=tex("Numbers"))
# The boards glow a little, to be readable in the shade.
material("Boards",["float3 Picture = SampleTexture_Boards(In.UV0).rgb;","Out.BaseColor = Picture;","Out.Emissive = Picture * 0.35;","Out.Roughness = 0.7;"],twoSided=True,textures=tex("Boards"))
import make_range
for i,m in enumerate(make_range.MARKS):
    c,r=i%4,i//4; sign(f"number{m}.glb",4,2,(c/4,r/4,(c+1)/4,(r+1)/4)); mesh(f"SM_Number{m}",f"number{m}.glb","M_Numbers")
for i in range(4): sign(f"board{i}.glb",8,2,(0,i/4,1,(i+1)/4)); mesh(f"SM_Board{i}",f"board{i}.glb","M_Boards")

# ---- Level: sky and light like in TFDuels, the rest is in make_range.py ----
m=json.loads(open("TFDuels/Assets/TFDuels.json").read().replace("TFDuels","TFPractice"))
keep=[]
for a in m["actors"]:
    if a["name"].startswith(("Arena","Rest","Spawn_2")): continue
    if a["name"]=="SkyDome": a["location"]=[5000,2000,0]
    if a["name"]=="Spawn_1": a["location"]=[-1700,1400,150]
    keep.append(a)
# The dark floor makes the game's automatic exposure too bright: walls and hands would wash out.
keep.append({"name":"Exposure","class":"/Script/Engine.PostProcessVolume","rootComponentName":"BrushComponent0","rootComponentClass":"/Script/Engine.BrushComponent",
    "properties":{"bUnbound":True,"bEnabled":True,"BlendWeight":1.0,"Priority":10.0,"Settings":{"bOverride_AutoExposureBias":True,"AutoExposureBias":-0.8}}})
m["actors"]=keep+make_range.level(); dump("TFPractice",m,1)

# ---- Screens, see ui/kit.py ----
import sys; sys.path.insert(0,"ui")
from kit import *
src=open("TFPractice/Script/TFPracticeGuns.as").read()
guns=src.split('List = "')[1].split('"')[0].split(",")
texts=[o.split(";") for o in src.split('Texts = "')[1].split('"')[0].split("/")]
styles=src.split('Styles = "')[1].split('"')[0].split("|")
P="TFPracticeWidget"
def out(name,ch): save("TFPractice",name,ch,P)

# Top left corner, always there.
def keys(rows,extra=()):
    lines=[text("KeysHead","SA20","Y100",slot=below(12))]
    for i in range(rows): lines.append(row(f"KeyLine{i}",[size(f"KeySize{i}",cap(f"Key{i}","",{"HorizontalAlignment":"HAlign_Left"}),64,slot=hs(0)),text(f"Meaning{i}","SO16","W100",slot=hs(0))],below(5)))
    k=box("Keys",col("KeysList",[*lines,*extra]),pad(16,16,20,12),"K50"); k["slot"]={"properties":at(0,0,EDGE,40,0,0)}; return k
out("WBP_Keys",[keys(6,[rule("KeysRule","W10",1,below(12,7)),text("KeysGun","SO16B","W75",slot=below(4))])])

# Right side: your aim, against the bots.
def fact(i): return box(f"Fact{i}",row(f"FactLine{i}",[text(f"FactName{i}","SO16","W75",("Hits","Headshots","Kills","Damage")[i],slot=hs(1)),text(f"FactValue{i}","SA20","W100","","Right",hs(1))]),pad(0,9),"-","0")
f=box("Facts",col("FactsList",[text("FactsTitle","SA16","W50","YOUR AIM",slot=below(14)),row("FactsBig",[text("FactsMain","SA48","W100",slot=hs(0,v="VAlign_Bottom")),text("FactsMainName","SO16","W75","accuracy",slot=hs(1,pad(10,0,0,2),"VAlign_Bottom"))],below(12)),rule("FactsRule","W25",1,below(5)),*[fact(i) for i in range(4)]]),pad(20,18,20,10),"K50")
f=size("FactsSize",f,280,slot=at(1,.44,-EDGE,0,1,.5)); out("WBP_Facts",[f])

# Right side: the scenarios.
def line(i,name): return box(f"Track{i}",row(f"TrackLine{i}",[text(f"TrackName{i}","SO16","W75",name,slot=hs(1)),text(f"TrackValue{i}","SA20","W100","","Right",hs(0))]),pad(0,9),"-","0")
t=box("Track",col("TrackList",[text("TrackTitle","SA16","W50",slot=below(14)),row("TrackBig",[text("TrackPoints","SA48","W100",slot=hs(0,v="VAlign_Bottom")),text("TrackPointsName","SO16","W75","points",slot=hs(1,pad(10,0,0,2),"VAlign_Bottom"))],below(12)),rule("TrackRule","W25",1,below(5)),
    *[line(i,n) for i,n in enumerate(("Time left","On target","Of that on the head","Best"))],text("TrackHint","SO16","W75",slot=below(8,8)),*([text("TrackOnline","SO16","Y100",slot=below(8))] if ONLINE else [])]),pad(20,18,20,10),"K50")
t=size("TrackSize",t,280,slot=at(1,.44,-EDGE,0,1,.5)); out("WBP_Track",[t])

# Right side: the recoil trainer. The script moves the dots and changes their size.
IMAGE="/Script/UMG.Image"
def spot(name,d,color): return image(name,color,"R",slot={"LayoutData":{"Offsets":pad(0,0,d,d),"Alignment":{"X":.5,"Y":.5}}})
def bar(name,x,y,w,h): return image(name,"W10","0",slot={"LayoutData":{"Offsets":pad(x,y,w,h),"Alignment":{"X":0,"Y":0}}})
plot=[bar("AxisDown",150,0,1,360),bar("AxisSide",0,22,300,1)]+[spot(f"Shot{i}",7,"Y100") for i in range(80)]+[spot(f"Live{i}",5,"W100") for i in range(80)]+[spot("Guide",15,"R100"),spot("LiveDot",10,"W100")]
draw=box("PlotBox",size("PlotSize",node("Plot",C,plot),300,360),pad(10),"K50",slot=below(12))
def key(name,color,s,slot): return row(name,[size(name+"DotSize",image(name+"Dot",color,"R"),10,10,hs(0,pad(0,0,7,0))),text(name+"Text","SO16","W100",s,slot=hs(0))],slot)
legend=row("Legend",[key("LegendPull","Y100","Ideal pull",hs(1)),key("LegendYou","W100","Your aim",hs(1)),key("LegendPace","R100","Pace",hs(0))],below(14))
def tile(i,name): return box(f"Score{i}",col(f"ScoreBox{i}",[text(f"ScoreValue{i}","SA32","W100","-",slot=below(9)),text(f"ScoreName{i}","SO16","W75",name)]),pad(12,12,8,11),"W10",slot=hs(1,pad(0,0,0 if i==2 else 5,0)))
r=box("Recoil",col("RecoilList",[row("RecoilTop",[text("RecoilGun","SA24","W100",slot=hs(1)),text("RecoilWall","SO16","W75","","Right",hs(0))],below(14)),
    row("Scores",[tile(0,"Control"),tile(1,"Best"),tile(2,"Avg. miss")],below(6)),draw,legend,rule("RecoilRule","W10",1,below(12)),
    row("RecoilEnd",[text("RecoilHint","SO16","W75",slot=hs(1)),text("RecoilShots","SO16B","W100","","Right",hs(0))])]),pad(18,18,18,16),"K75")
r=size("RecoilSize",r,356,slot=at(1,.44,-EDGE,0,1,.5)); out("WBP_Recoil",[r])

# The menu.
HINTS=["","","How far away they keep. ANY and CLOSE are nearer with melee.","They crouch now and then.","","Only Light bots can dash.","Where F3 takes you. Then walk anywhere.","The yellow dots in the trainer.","Leaves with your first shot.","","",""]
def opt(i): return option(i,texts[i][0].capitalize(),HINTS[i],texts[i][2].split("|"))
def big(name,s): return button(name,s,pad(26,17),below(0,16),kind="main",style="SA24")
bots=col("Page0",[*heading("Bots","MOVING BOTS","Turn on one or more. They do not shoot back, and changes count at once."),
    row("Styles",[button(f"Style{i}",s,pad(8,16),hs(1,pad(0,0,0 if i==len(styles)-1 else 6,0))) for i,s in enumerate(styles)],below(12)),text("StyleNote","SO16","W75",slot=below(18)),
    box("RampLine",row("RampParts",[size("RampWordsSize",col("RampWords",[text("RampName","SO20B","W100","Tilted pads"),text("RampHint","SO16","W50","A bot each, padding back and forth.",slot=below(0,8))]),340,slot=hs(0)),
        row("Ramps",[button(f"Ramp{i}",s,pad(4,12),hs(1,pad(0,0,0 if i==3 else 4,0),"VAlign_Fill"),style="SA16") for i,s in enumerate(("LIGHT","MEDIUM","HEAVY","MEGA"))],hs(1))]),pad(16,8,8,8),"W5",slot=below(6)),*[opt(i) for i in range(6)],big("StartBots","GO TO THE BOTS")])
HOW=["Aim at the target at the end of the lane, hold fire and keep the crosshair on it.","Yellow is the way your aim has to move, white is the way it really moves. One dot is one shot.","Aiming and strafing both change the pattern. The drawing follows while you do it."]
def step(i,s): return row(f"HowLine{i}",[box(f"HowNumber{i}",text(f"HowDigit{i}","SA16","W100",str(i+1),"Center"),pad(9,7),"W10",slot=hs(0,pad(0,0,12,0))),text(f"How{i}","SO16","W75",s,slot=hs(1))],below(8))
recoil=col("Page1",[*heading("Recoil","RECOIL TRAINER"," "),option(18,"Target","The bot gives controllers aim assist.",["RED DOT","BOT HEAD"]),option(19,"Bullet time","Slows time down while you fire.",["OFF","75%","50%","25%"]),*[opt(i) for i in (6,7,8)],text("HowTitle","SA16","W50","HOW IT WORKS",slot=below(12,16)),*[step(i,s) for i,s in enumerate(HOW)],big("StartRecoil","GO TO THE LANE")])
cols=[]
def kind(i): return (guns[i].split()+["Gun"])[2]
for c,(l,name) in enumerate(zip("LMH",("LIGHT","MEDIUM","HEAVY"))):
    mine=[i for i,g in enumerate(guns) if g.split()[1]==l]
    cols.append(col(f"Column{c}",[text(f"Class{c}","SA16","W50",name,slot=below(12))]+[button(f"Gun{i}","",pad(14,9),below(5),"Left",style="SA16") for i in mine if kind(i)=="Gun"]+[w for k in ("Gadget","Melee") if any(kind(i)==k for i in mine) for w in [text(f"{k}{c}","SA16","W50",k.upper(),slot=below(8,8))]+[button(f"Gun{i}","",pad(14,9),below(5),"Left",style="SA16") for i in mine if kind(i)==k]],hs(1,pad(0,0,0 if c==2 else 14,0),"VAlign_Top")))
weapons=col("Page2",[*heading("Weapons","WEAPON","It also decides your class. F6 in the recoil trainer goes to the next gun."),row("Columns",cols)])
STEPS=("- 0.5","- 0.05","+ 0.05","+ 0.5")
def step_button(i): return button(f"Time{i}",STEPS[i],pad(4,12),hs(1,pad(0,0,0 if i==3 else 4,0),"VAlign_Fill"),style="SA16")
time=box("TimeLine",row("TimeParts",[size("TimeWordsSize",col("TimeWords",[text("TimeName","SO20B","W100","Reload time"),text("TimeHint","SO16","W50","Hold a button to change it faster.",slot=below(0,8))]),340,slot=hs(0)),
    row("TimeButtons",[step_button(0),step_button(1),text("TimeValue","SA20","W100","","Center",hs(1)),step_button(2),step_button(3)],hs(1))]),pad(16,8,8,8),"W5",slot=below(6))
you=col("Page3",[*heading("You","YOU"),opt(9),time,opt(10),opt(11),option(17,"Commentators","The voices that talk about your kills.",["ON","MUTED"]),button("Reset","RESET ALL SETTINGS",pad(26,14),{"Padding":pad(0,16,0,0),"HorizontalAlignment":"HAlign_Left"})])
TRACKS=[("HIGHGROUNDTRACK","You stand high up. A Heavy comes at you from far away at sprint speed and passes below you. The head counts double."),
    ("PADTRACK","You stand in the middle. A Medium jumps over you from pad to pad, as fast, as high and as far as in the real game."),
    ("UNDERTRACK","You fly from pad to pad, a bot strafes on the ground below. The head counts three times, misses cost points.")]
def track(i,name,about): return box(f"TrackCard{i}",row(f"TrackCardLine{i}",[col(f"TrackCardWords{i}",[text(f"TrackCardName{i}","SA20","W100",name),text(f"TrackCardAbout{i}","SO16","W75",about,slot=below(0,8))],hs(1)),
    col(f"TrackBestBox{i}",[text(f"TrackBest{i}","SA24","W100","-","Right"),text(f"TrackBestName{i}","SO16","W50","best","Right",below(0,6))],hs(0,pad(16,0,20,0))),button(f"StartTrack{i}","PLAY",pad(26,14),hs(0),kind="main")]),pad(16,14,12,14),"W5",slot=below(8))
tracks=col("Page4",[*heading("Tracks","SCENARIOS","Tracking for 60 seconds. You get points while you hold fire with the crosshair on the target. F7 goes to the next one."),
    *[track(i,*t) for i,t in enumerate(TRACKS)],option(20,"Recoil","Each has its own best.",["OFF","ON"]),text("TracksThanks","SO16","W50","After the KovaaK's scenarios of the same names by wa11p1per and M1dnightWerewolf. Ammo never runs out here.",slot=below(0,12))])
def place(i): return box(f"BoardRow{i}",row(f"BoardCells{i}",[size(f"BoardPlaceSize{i}",text(f"BoardPlace{i}","SO16B","W75"),46,slot=hs(0)),text(f"BoardName{i}","SO16B","W100",slot=hs(1)),text(f"BoardPoints{i}","SO16B","W100","","Right",hs(0))]),pad(16,8),"W5" if i%2==0 else "-","0")
def pick(name,words): return row(name+"s",[button(f"{name}{i}",s,pad(4,12),hs(1,pad(0,0,0 if i==len(words)-1 else 4,0),"VAlign_Fill"),style="SA16") for i,s in enumerate(words)],below(6))
board=ONLINE and col("Page5",[*heading("Board","LEADERBOARD"),option(25,"Take part","Shows your name to everybody.",["OFF","ON"],16),
    pick("BoardTrack",[t[0] for t in TRACKS]),pick("BoardKick",("WITHOUT RECOIL","WITH RECOIL")),text("BoardNote","SO20B","W75",slot=below(12,12)),*[place(i) for i in range(10)],
    button("BoardForget","REMOVE MY SCORES",pad(26,14),{"Padding":pad(0,18,0,0),"HorizontalAlignment":"HAlign_Left"})])
out("WBP_Menu",menu("PRACTICE RANGE",[(0,"MOVING BOTS"),(1,"RECOIL TRAINER"),(4,"SCENARIOS"),*([(5,"LEADERBOARD")] if ONLINE else []),(2,"WEAPON"),(3,"YOU")],[bots,recoil,tracks,*([board] if ONLINE else []),weapons,you]))
if __name__=="__main__":
    finish("TFPractice"); print("made,",len(guns),"guns")
