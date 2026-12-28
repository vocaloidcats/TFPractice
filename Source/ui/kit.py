"""Shared building blocks for the screens of TFDuels and TFPractice.

A screen is a tree of nodes. Every text and every box also gets a "look" here (font, colour,
corners, edge, first text). The layout goes to Assets/<name>.json, the looks go to
Script/<mod>Looks.as, and the script puts them on when it makes the widget (Dress in Kit.as).
Colours: W = white, K = black, Y = yellow, R = red, then the opacity. "-" = invisible.
"""
import json
H="/Script/UMG.HorizontalBox"; V="/Script/UMG.VerticalBox"; C="/Script/UMG.CanvasPanel"
IMG="/Script/Angelscript.EmbarkImageWidget"
LOOKS={}; TREES={}; now={}
EDGE=68   # the game's own HUD keeps this distance to the sides

def pad(l=0,t=None,r=None,b=None):
    t=l if t is None else t; r=l if r is None else r; b=t if b is None else b
    return {"Left":l,"Top":t,"Right":r,"Bottom":b}
def node(name,cls,ch=None,slot=None,props=None):
    n={"name":name,"class":cls}
    if slot: n["slot"]={"properties":dict(slot)}
    if props: n["properties"]=props
    if ch: n["children"]=ch
    return n
def look(name,*row):
    assert name not in now,"twice: "+name
    now[name]=row
FILL={"HorizontalAlignment":"HAlign_Fill","VerticalAlignment":"VAlign_Fill"}
def hs(fill=0,p=None,v="VAlign_Center",h="HAlign_Fill"): return {"Size":{"SizeRule":"Fill" if fill else "Automatic","Value":fill or 1},"Padding":p or pad(0),"HorizontalAlignment":h,"VerticalAlignment":v}
def below(b,t=0): return {"Padding":pad(0,t,0,b)}
def at(ax,ay,x,y,px,py): return {"bAutoSize":True,"LayoutData":{"Offsets":pad(x,y,0,0),"Anchors":{"Minimum":{"X":ax,"Y":ay},"Maximum":{"X":ax,"Y":ay}},"Alignment":{"X":px,"Y":py}}}
def full(): return {"LayoutData":{"Offsets":pad(0),"Anchors":{"Minimum":{"X":0,"Y":0},"Maximum":{"X":1,"Y":1}},"Alignment":{"X":0,"Y":0}}}

def text(name,style,color,s="",just="Left",slot=None):
    look(name,"T",style,color,s)
    return node(name,"/Script/Angelscript.EmbarkTextBlock",None,slot,{"Text":{"$text":""},"TextJustification":just,"TextOverflowPolicy":"Ellipsis"})
def image(name,color,radius="0",edge="",slot=None,props=None):
    look(name,"B",color,radius,edge); return node(name,IMG,None,slot,props)
def row(name,ch,slot=None): return node(name,H,ch,slot)
def col(name,ch,slot=None): return node(name,V,ch,slot)
def size(name,child,w=None,h=None,slot=None,minw=None,minh=None):
    p={}
    for key,v in (("WidthOverride",w),("HeightOverride",h),("MinDesiredWidth",minw),("MinDesiredHeight",minh)):
        if v: p[key]=v; p["bOverride_"+key]=True
    return node(name,"/Script/UMG.SizeBox",[child],slot,p)
def box(name,child,p,color,radius="2",edge="",slot=None,v="VAlign_Center",h="HAlign_Fill"):
    child["slot"]={"properties":{"Padding":p,"HorizontalAlignment":h,"VerticalAlignment":v}}
    return node(name,"/Script/UMG.Overlay",[image(name+"Back",color,radius,edge,FILL),child],slot)
def rule(name,color="W10",h=1,slot=None): return size(name+"Size",image(name,color),None,h,slot)
def click(name): return node(name+"Click","/Script/UMG.Button",slot=FILL,props={"RenderOpacity":0.0,"IsFocusable":False})
def button(name,s="",p=None,slot=None,just="Center",style="SA20",kind="plain"):
    """The clear button on top takes the click, the look comes from the parts under it."""
    b=box(name,text(name+"Text",style,"K100" if kind=="main" else "W100",s,just),p or pad(16,12),"Y100" if kind=="main" else "W10",slot=slot)
    b["children"].append(click(name)); return b
def tab(name,s,slot=None):
    b=box(name,text(name+"Text","SA24","W50",s,"Center"),pad(2,10,2,16),"-","0",slot=slot)
    b["children"]+=[rule(name+"Line","-",3,{"HorizontalAlignment":"HAlign_Fill","VerticalAlignment":"VAlign_Bottom"}),click(name)]
    return b
def cap(name,s,slot=None,color="W90"):
    """A key, as light as the ones of the game."""
    return box(name+"Cap",text(name,"SO16B","K100",s,"Center"),pad(8,6),color,slot=slot)
def option(i,label,hint,choices,b=6):
    """A name with a short explanation, and every choice as a button of its own."""
    cells=[]
    for k,c in enumerate(choices):
        cells.append(button(f"Pick{i}_{k}",c,pad(4,12),hs(1,pad(0,0,0 if k==len(choices)-1 else 4,0),"VAlign_Fill"),style="SA16"))
    words=[text(f"Option{i}","SO20B","W100",label)]+([text(f"Hint{i}","SO16","W50",hint,slot=below(0,8))] if hint else [])
    return box(f"OptionLine{i}",row(f"OptionParts{i}",[size(f"OptionWords{i}Size",col(f"OptionWords{i}",words),340,slot=hs(0)),row(f"Picks{i}",cells,hs(1))]),pad(16,8,8,8),"W5",slot=below(b))
def heading(name,s,note="",b=16):
    return [text(name+"Title","SA24","W100",s,slot=below(10 if note else b))]+([text(name+"Note","SO16","W75",note,slot=below(b))] if note else [])
def table(name,wide,p,style="SO16B",color="W100",back=None,slot=None):
    cells=[text(f"{name}Cell{c}",style,color,"","Left" if c==0 else "Right",hs(w)) for c,w in enumerate(wide)]
    return box(name,row(name+"Line",cells),p,back or "-",slot=slot)
def menu(title,tabs,pages,top=92,least=700,extra=()):
    head=row("Top",[text("MenuTitle","SA32","W100",title,slot=hs(1)),*extra,button("Close","CLOSE",pad(14,10),hs(0,pad(0,0,10,0)),style="SA16"),cap("CloseKey","F4",hs(0))],below(20))
    line=row("Tabs",[tab(f"Tab{i}",s,hs(0,pad(0,0,34,0))) for i,s in tabs])
    body=box("Menu",col("MenuList",[head,line,rule("TabsRule","W25",1,below(26)),*pages]),pad(36,28,36,32),"K90",v="VAlign_Top")
    win=size("MenuSize",body,1120,slot=at(.5,0,0,top,.5,0),minh=least)
    # Clicks beside the menu must not fire the gun.
    catch=node("CatchAll","/Script/UMG.Button",slot=full(),props={"RenderOpacity":0.0,"IsFocusable":False})
    return [node("MenuRoot",C,[catch,win],full())]

def save(mod,name,ch,parent):
    global now
    json.dump({"kind":"widget","package":f"/{mod}/{name}","parentClass":"/Script/Angelscript."+parent,"root":node("RootCanvas",C,ch)},open(f"{mod}/Assets/{name}.json","w"),indent=1)
    LOOKS[name]=dict(now); TREES[name]=ch; now.clear()
def finish(mod,extra=""):
    """The script side: the shared kit and the looks."""
    out=f"// Made by make_board.py and make_practice.py, do not edit. How every text and box looks at first:\n// kind, name, then style, colour and text, or colour, corners and edge.\nnamespace {mod}Looks\n{{\n{extra}    FString Of(const FString&in Widget)\n    {{\n        FString Rows;\n"
    for name,rows in LOOKS.items():
        out+=f'        if (Widget == "{name}")\n        {{\n'; part=""
        lines=["~".join((r[0],n,*r[1:])) for n,r in rows.items()]
        for i,l in enumerate(lines):
            assert '"' not in l and "\\" not in l and l.count("~")==4,l
            part+=l+"\\n"
            if len(part)>700 or i==len(lines)-1: out+=f'            Rows += "{part}";\n'; part=""
        out+="        }\n"
    open(f"{mod}/Script/{mod}Looks.as","w").write(out+"        return Rows;\n    }\n}\n")
    open(f"{mod}/Script/{mod}Kit.as","w").write(open("ui/Kit.as").read().replace("@MOD@",mod))
