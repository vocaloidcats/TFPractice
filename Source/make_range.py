"""The practice range itself: the level TFPractice with its signs and lines. Used by make_practice.py.
It is built from the game's own practice range pieces (800 cm grid), which are only referred to, not copied.
Keep the numbers in step with TFPracticeCore.as (TargetX, the arena and the spots)."""
import json, math
KIT="/Game/Discovery/Maps/MP/MP_PracticeRange_01/Environment/PR_ModuleKit_01/SM_PR_ModuleKit_01_"
ATK="/Game/Discovery/Environment/Props/ArenaToolKit/"
G=800
TARGET=13200                               # front of the board with the red dot
MARKS=(5,10,15,20,25,30,40,50,60,75,100,125)
LANE=(0,17*G,-1200,1200)                   # X from, to, Y from, to
HUB=(-3*G,0,-1200,-1200+6*G)
ARENA=(440,440+8*G,2000,2000+6*G)          # 440: its walls stand back to back with the hub's
HALL=(4000,-30000)                         # middle of the scenario hall, so far away that its walls never show from the range
PIT=(-3*G,0,4040,4040+4*G)                 # the room for fights between two players, behind the hub
STATION=(-1100,1000)                       # as in TFPracticeLoadout.as
DOOR=2000                                  # the door between hub and arena is 800 wide from here
actors=[]
def put(mesh,x,y,z=0,yaw=0,pitch=0,scale=None,solid=True,name=None):
    a={"name":name or f"Part_{len(actors)}","class":"StaticMeshActor","mesh":f"{mesh}.{mesh.split('/')[-1]}","location":[x,y,z],"rotation":[pitch,yaw,0]}
    if scale: a["scale"]=scale
    if not solid: a["collisionProfile"]="NoCollision"
    actors.append(a); return a
def kit(n,*a,**k): return put(KIT+n,*a,**k)
def own(n,*a,**k): return put("/TFPractice/Meshes/"+n,*a,**k)
def side(room,which,start,end,pieces=lambda i:"Wall_x800z800_A",z=0):
    """A row of walls along one side of a room. which: -y, +y, -x, +x."""
    x0,x1,y0,y1=room
    for i,at in enumerate(range(start,end,G)):
        p=pieces(i)
        if not p: continue
        if which=="-y": kit(p,at,y0,z,0)
        if which=="+y": kit(p,at+G,y1,z,180)
        if which=="-x": kit(p,x0,at+G,z,-90)
        if which=="+x": kit(p,x1,at,z,90)
def corner(room,which,p="WallCorner_z800_A",z=0):
    x0,x1,y0,y1=room; x,y,yaw={"+-":(x1,y0,0),"++":(x1,y1,90),"-+":(x0,y1,180),"--":(x0,y0,-90)}[which]; kit(p,x,y,z,yaw)
def floor(room):
    x0,x1,y0,y1=room
    for x in range(x0,x1,G):
        for y in range(y0,y1,G): kit("Floor_x800y800_A",x,y)
    # Something thick underneath, so nobody can fall through a thin floor.
    own("SM_Ground",(x0+x1)/2,(y0+y1)/2,-3,scale=[(x1-x0)/100+4,(y1-y0)/100+4,1])
def block(mat,x,y,z,sx,sy,sz,solid=True): own("SM_Cube"+mat,x,y,z,scale=[sx/100,sy/100,sz/100],solid=solid)
def number(m,*a,**k): own(f"SM_Number{m}",*a,solid=False,**k)
SPONSORS=("ENGIMO","HOLTOW","VAIIYA","ISEULT","OZPUSE","DISSUN","VOLPE","IVADA","ALFAACTA","COMETA")
def sponsor(i,x,y,yaw,z=520,s=6):
    n=SPONSORS[i%len(SPONSORS)]; put("/Game/Discovery/Maps/MP/MP_PracticeRange_01/Environment/PR_Sponsors_01/SM_PR_Sponsors_01_"+n,x,y,z,yaw,scale=[s,s,s],solid=False)
def gantry(x,post=1330,z=600):
    for y in (-post,post): block("Dark",x,y,0,30,30,z+30)
    block("Yellow",x,0,z,34,2*post,30)

# The four pairs of tilted jump pads: how much they lean, and how far they are from the middle of the arena.
# Keep in step with TFPracticeRamps.as, which puts the pads on them and hides those that are off.
PICTURE=3360   # height of the panel's picture, as make_billboard.ps1 prints it (2048 wide)
RAMPS=((45,-1300),(40,300),(35,1900),(25,2600))
def ramp(i):
    lean,row=RAMPS[i]; a=math.radians(lean); s,c=math.sin(a),math.cos(a)
    far=2500**2*math.sin(2*a)/1960; far/=1 if i==3 else 2.25
    mx,my=(ARENA[0]+ARENA[1])/2,(ARENA[2]+ARENA[3])/2
    def slab(k,side,mat,down,length,width,thick,solid=True):
        # Down: how far its underside lies below that of the slope itself.
        y,z=far/2+down*s,150*s-down*c
        own("SM_Cube"+mat,mx+row,my+side*y,z,yaw=90*side,pitch=lean,scale=[length/100,width/100,thick/100],solid=solid,name=f"Ramp{i}_{k}_{side}")
    for side in (-1,1):
        slab("Top",side,"Dark",0,300,300,20); slab("Rim",side,"Yellow",-5,312,312,10,False)
        # What it rests on, closed on all sides.
        own(f"SM_Wedge{i}",mx+row,my+side*far/2,0,yaw=90*side,name=f"Ramp{i}_Wedge_{side}")

def hall():
    """One open hall for the three scenarios, 80 x 80 m. See TFPracticeTracks.as for the spots."""
    cx,cy=HALL; first=len(actors); room=(cx-4000,cx+4000,cy-4000,cy+4000); x0,x1,y0,y1=room
    floor(room)
    for w in ("-y","+y"): side(room,w,x0,x1)
    for w in ("-x","+x"): side(room,w,y0,y1)
    for c in ("+-","++","-+","--"): corner(room,c)
    # Above the range's own walls: plain ones up to 36 m, with lines to see one's own movement by.
    for k,(x,y,sx,sy) in enumerate(((cx,y0-220,8900,60),(cx,y1+220,8900,60),(x0-220,cy,60,8900),(x1+220,cy,60,8900))):
        block("Board",x,y,800,sx,sy,2800)
        for z in (800,1600,2400,3200): block("Dark",x,y,z,sx+16,sy+16,24,False)
        for i in range(-4,5):
            if k<2: block("Dark",cx+i*1000,y,800,24,sy+14,2800,False)
            else: block("Dark",x,cy+i*1000,800,sx+14,24,2800,False)
        block("Yellow",x,y,3560,sx+20,sy+20,40,False)
    # HighGroundTrack: a balcony, 32 m up. The player stands right at its edge.
    block("Dark",x0+317,cy,3140,1034-200,500,56); block("Yellow",x0+728,cy,3150,14,500,50.4,False)
    block("Dark",x0+100,cy,0,60,60,3140)
    # UnderTrack: four pads, and the ring in the middle that the bot stays in.
    for x,y in ((-3523,0),(3523,0),(0,3795),(0,-3795)):
        block("Dark",cx+x,cy+y,-19,520,520,20.5,False); block("Yellow",cx+x,cy+y,-19,440,440,21.5,False); block("Dark",cx+x,cy+y,-19,380,380,22.5,False); block("Yellow",cx+x,cy+y,-19,120,120,23.5,False)
    for i in range(36):
        a=math.radians(i*10); own("SM_CubeYellow",cx+780*math.cos(a),cy+780*math.sin(a),-9,i*10+90,scale=[.95,.1,.105],solid=False)
    # Air CELESTIAL: what the player stands on in the air. The mod finds it by its name and never shows it.
    own("SM_CubeDark",cx,cy,1136,scale=[1.2,1.2,.16],name="Platform_0")
    # Where the bots wait, behind the wall.
    block("Dark",cx,cy+7000,-50,1400,600,50)
    # The hall is only for looking at: its walls must not darken the floor.
    for a in actors[first:]:
        if a["mesh"].split(".")[-1].startswith("SM_Cube") and a["location"][2]>=800: a["componentProperties"]={"CastShadow":False}

def pit():
    """The room for two players, 24 x 32 m. The same from both ends. See TFPracticeDuel.as for where they start."""
    x0,x1,y0,y1=PIT; cx,cy=(x0+x1)/2,(y0+y1)/2; floor(PIT)
    side(PIT,"-y",x0,x1,lambda i:"WallEntrance_x800z800_A" if i==1 else "Wall_x800z800_A"); side(PIT,"+y",x0,x1)
    side(PIT,"-x",y0,y1); side(PIT,"+x",y0,y1)
    for c in ("+-","++","-+","--"): corner(PIT,c)
    # The way in, like the one to the arena.
    y=(HUB[3]+y0)/2; block("Yellow",cx,y,-20,G,60,20.5)
    for s in (-1,1):
        block("Dark",cx+s*(G/2-24),y,0,38,56,395); block("Dark",cx+s*(G/2-49),y,0,88,40.6,21)
    block("Dark",cx,y,352,G-10,56,43)
    own("SM_Board2",cx,HUB[3]+192,500,90,90,scale=[.95,.95,1],solid=False)
    # Cover: a block in the middle, so that nobody sees the other one from the start.
    block("Dark",cx,cy,0,560,140,240); block("Yellow",cx,cy,240,572,152,12)
    for s in (-1,1):
        put(ATK+"ATK_BarrierConcrete_01/SM_ATK_BarrierConcrete_01",cx-s*620,cy-s*680,0,0 if s>0 else 180)
        put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",cx+s*720,cy-s*420,0,8 if s>0 else 188)
        put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",cx+s*860,cy-s*420,0,-6 if s>0 else 174)
        put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",cx+s*790,cy-s*425,125,20 if s>0 else 200)
        block("Yellow",cx-s*800,cy-s*1200,-9,260,260,9.6,False); block("Dark",cx-s*800,cy-s*1200,-9,236,236,10,False)
    block("Yellow",cx,cy,-9,2400,12,10,False)
    for i,yy in enumerate((4440,6040,6840)): sponsor(i+1,x0-197,yy,-90); sponsor(i+6,x1+197,yy,90)
    for i,xx in enumerate((-2000,-1200,-400)): sponsor(i+3,xx,y1+197,180)

def level():
    # ---- Rooms ----
    for r in (LANE,HUB,ARENA): floor(r)
    # The lane is one long stretch, and the hub's left wall goes on in line with it.
    side(LANE,"-y",0,LANE[1]); side(HUB,"-y",HUB[0],0)
    side(LANE,"+y",G,LANE[1]); kit("WallCorner_C-90_z800_A",G,1200,0,180)
    side(LANE,"+x",-1200,1200,lambda i:"Wall_x800z800_B"); side(LANE,"+x",-1200,1200,lambda i:"WallTop_x800z800_A",G)
    for c in ("+-","++"): corner(LANE,c,"WallCorner_z800_B"); corner(LANE,c,"WallCornerTop_z800_A",G)
    side(HUB,"-x",-1200,HUB[3]); side(HUB,"+y",HUB[0],0,lambda i:"WallEntrance_x800z800_A" if i==1 else "Wall_x800z800_A")
    side(HUB,"+x",DOOR,HUB[3],lambda i:"WallEntrance_x800z800_A" if i==0 else "Wall_x800z800_A")
    for c in ("--","-+","++"): corner(HUB,c)
    side(ARENA,"-x",ARENA[2],ARENA[3],lambda i:"WallEntrance_x800z800_A" if ARENA[2]+i*G==DOOR else "Wall_x800z800_A")
    side(ARENA,"+x",ARENA[2],ARENA[3]); side(ARENA,"-y",ARENA[0],ARENA[1]); side(ARENA,"+y",ARENA[0],ARENA[1])
    for c in ("+-","++","-+","--"): corner(ARENA,c)
    block("Yellow",220,DOOR+G/2,-20,60,G,20.5)
    # The walls are only fronts, 40 cm apart, and the way through has no sides of its own. This frame closes the gap.
    # Its inner edge covers the round corners of the opening, the feet those at the floor.
    for s in (-1,1):
        block("Dark",220,DOOR+G/2+s*(G/2-24),0,56,38,395); block("Dark",220,DOOR+G/2+s*(G/2-49),0,40.6,88,21)
    block("Dark",220,DOOR+G/2,352,56,G-10,43)
    # ---- Lane: board, lines, numbers ----
    block("Board",TARGET+15,0,0,30,1000,560)
    block("Dark",TARGET+16,0,0,34,1040,20); block("Dark",TARGET+16,0,560,34,1040,20)
    for y in (-510,510): block("Dark",TARGET+16,y,0,34,20,580)
    for m in MARKS:
        x=TARGET-100*m; big=m in (25,50,75,100,125)
        block("Yellow" if big else "White",x,0,-9,12 if big else 7,2400,10,False)
        for y in (-900,900): number(m,x+120,y,1.5,scale=[.9,.9,1])
        for y,yaw in ((-1392,-90),(1392,90)):
            if x>900: number(m,x,y,230,yaw,90,scale=[1.1,1.1,1])
            block("Yellow" if big else "White",x,y+(4 if y<0 else -4),0,7,6,150,False)
    # Every 5 m a short tick at both sides, to read the distances in between.
    for m in range(5,126,5):
        if m not in MARKS:
            for y in (-1120,1120): block("White",TARGET-100*m,y,-9,5,160,10,False)
    for m in (100,75,50,25):
        x=TARGET-100*m; gantry(x); block("Dark",x-14,0,400,8,420,200); number(m,x-19,0,500,0,90,scale=[.95,.95,1])
    for i in range(17):
        if i%2: sponsor(i,i*G+400,-1397,0); sponsor(i+5,i*G+400,1397,180)
    # ---- Hub ----
    gantry(0); block("Dark",-14,0,390,8,820,220); own("SM_Board0",-19,0,500,0,90,solid=False)
    own("SM_Board1",192,DOOR+G/2,500,0,90,scale=[.95,.95,1],solid=False)
    # The panel between the lane and the door to the bots, flat on the wall: that is even from y 1450 to 1985 and z 60 to 740.
    # The picture is 320 cm wide, with a frame of 8 cm.
    high=320*PICTURE/2048
    block("Dark",195,1717,72,12,336,high+16); own("SM_Billboard",188.5,1717,80+high/2,0,90,solid=False,name="Billboard")
    own("SM_Board3",800,-1392,300,-90,90,scale=[.8,.8,1],solid=False)
    # The loadout station between the spawn and the lane. The screen itself is the game's, see TFPracticeLoadout.as.
    x,y=STATION
    for s in (-1,1): block("Dark",x+30,y+s*96,0,8,8,222)
    block("Dark",x+31,y,168,8,208,58); own("SM_Station",x+26,y,197,0,90,solid=False)
    block("Yellow",x,y,-9,150,220,9.6,False); block("Dark",x,y,-9,138,208,10,False)
    block("Yellow",0,0,-9,16,2400,10,False)
    for i,y in enumerate((-800,800,1600,3200)): sponsor(i+2,-2597,y,-90)
    for i,x in ((6,-2000),(8,-400)): sponsor(i,x,3797,180)
    for x,y,yaw in ((-2380,-1180,40),(-2380,3580,-40)): 
        put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",x,y,0,yaw); put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",x+(20 if y<0 else 20),y,125,yaw+25)
        put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",x+190,y+(-60 if y<0 else 60),0,yaw/3)
    for y in (0,2000): put(ATK+"ATK_BarrierConcrete_01/SM_ATK_BarrierConcrete_01",-2330,y,0,90)
    # ---- Arena: the middle stays clear for the bots, see TFPracticeBots.as ----
    x0,x1,y0,y1=ARENA
    for sx,x in ((1,x0-150),(-1,x1+150)):
        for y in (y1+150,)if sx>0 else (y0-150,y1+150):
            put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",x+sx*30,y-(30 if y>4000 else -30),0,12*sx)
            put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",x+sx*200,y-(20 if y>4000 else -20),0,-9)
            put(ATK+"ATK_Box_01/SM_ATK_Box_01_A",x+sx*60,y-(40 if y>4000 else -40),125,30)
    for x in (2040,5240): 
        for y in (y0-40,y1+40): put(ATK+"ATK_BarrierConcrete_01/SM_ATK_BarrierConcrete_01",x,y)
    # A platform with a ramp at the far end, to shoot from above.
    for i in range(4): ramp(i)
    kit("Platform_x400y400_A",x1-20,4400); kit("Ramp_y200_A",x1-20,4400+424,0,-90); kit("Ramp_y200_A",x1-20,4400-424,0,90)
    for i in range(8):
        if i%2: sponsor(i,x0+i*G+400,y0-197,0); sponsor(i+4,x0+i*G+400,y1+197,180)
    for i in range(6):
        if i in (0,2,3,5): sponsor(i+1,x1+197,y0+i*G+400,90)
        if i>1 and i%2==0: sponsor(i+7,x0-197,y0+i*G+400,-90)
    pit(); hall()
    return actors
