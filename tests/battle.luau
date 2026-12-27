-- Drive real F2, HUD-only clicks, virtual pointer, order and exit callbacks.
local BLUE,RED,SELECT,FIGHT,RESET=0x31,0x32,0x33,0x20,0x08
local function frames(n)
    for _=1,n do frame(0.1) end
end
local function aim(x,y)
    local steps=math.max(1,math.ceil(math.max(math.abs(cx-x),math.abs(cy-y))/140))
    axes[U]={(x-cx)/(h*0.135*steps),(y-cy)/(h*0.135*steps)}
    frames(steps)
    axes[U]=nil
    assert(math.abs(cx-x)<1.6 and math.abs(cy-y)<1.6)
end
local function point(i)
    aim(icons[i].x,icons[i].y)
end
local function spawn(x,y)
    aim(x,y)
    keys[1]=true renderOnly() keys[1]=false renderOnly()
    frames(8)
end
local function setup(n)
    for side,key in {BLUE,RED} do
        tap(key)
        for i=1,n do
            spawn(680+(side-1)*540+math.floor((i-1)/5)*74,365+((i-1)%5)*82)
            assert(#icons==(side-1)*n+i,rows[11])
        end
    end
    tap(SELECT)
    assert(icons[1].b==1 and icons[n+1].r==1 and #bars==2*n and bars[1]==28)
end
local function empty()
    assert(not next(fake.groups) and not next(fake.requests) and not next(fake.models))
    assert(not next(fake.actors) and fake.issued==fake.releases and not unexpected)
end
local function selected(n)
    assert(rows[10]:find("Selected "..n),rows[10])
end
local function box(x,y,tx,ty)
    aim(x,y) keys[1]=true frame()
    aim(tx,ty) keys[1]=false frame()
end
local function handle(i) return string.format("%016d",i) end

tap(F2) active()
local first=fake.issued+1
local neighbor=string.rep("A",16)
local civilian={x=10,y=28,z=5,model="0x0CF7D6E42B585A9F",ambient=true,hp=150}
fake.actors[neighbor]=civilian
setup(1)
point(1) tap(1) selected(1)
assert(#outlines==1 and outlines[1][3]==22)
point(2) tap(2)
assert(fake.attacks==2 and actor(handle(first)).target==handle(first+1))
assert(fake.relations[301302]==5 and fake.relations[302301]==5)
frames(15) assert(fake.attacks==2)
tap(FIGHT)
assert(fake.relations[301302]==3 and fake.relations[302301]==3)
for _,a in fake.actors do
    if a~=civilian then assert(a.order=="hold" and not a.target) end
end
tap(RESET)
assert(fake.actors[neighbor]==civilian and not civilian.mission and not civilian.order)
fake.actors[neighbor]=nil
empty() active()
print("PASS HUD-only placement, faction and health display, click selection, attack starts 1v1, ceasefire")

first=fake.issued+1
setup(3)
box(780,605,600,305) selected(3)
local moves=fake.moves
aim(975,720) world.delay=4 tap(2)
point(4) tap(1) selected(1)
frames(6) world.delay=0
assert(fake.moves==moves+3 and actor(handle(first+3)).order=="hold")
local a,b,c=actor(handle(first)),actor(handle(first+1)),actor(handle(first+2))
assert(a.goal.x~=b.goal.x and a.goal.y~=c.goal.y)
a.x,a.y=a.goal.x,a.goal.y
frames(4) assert(a.order=="hold" and b.order=="move")
fake.route=2 frames(15) fake.route=nil
assert(b.order=="hold" and c.order=="hold" and rows[11]:find("No route"))
point(4) tap(2) assert(fake.attacks==2)
aim(940,330) tap(2) frames(54)
assert(rows[11]:find("Stalled"),rows[11])
box(580,280,1360,800) selected(3)
tap(FIGHT)
for _,v in fake.actors do assert(v.order=="attack") end
tap(RESET) active() empty()
print("PASS 3v3 reverse and mixed boxes, movement snapshot, spacing, arrival, no route, stall and friendly guard")

first=fake.issued+1
setup(5)
local before=fake.attacks
tap(FIGHT)
assert(fake.attacks==before+10 and rows[11]:find("5v5"))
local cost=fake.unitsCalls
for _=1,600 do frame() end
print(string.format("INFO 5v5 steady actor calls %.2f/tick at 60 Hz, excluding camera and projection",
    (fake.unitsCalls-cost)/600))
assert((fake.unitsCalls-cost)/600<9 and fake.attacks==before+10)
actor(handle(first)).order="interrupted"
frames(34)
assert(fake.attacks==before+11 and actor(handle(first)).order=="attack")
box(600,300,750,750) selected(5)
point(9) tap(2)
local victim=handle(first+8)
for i=0,4 do assert(actor(handle(first+i)).target==victim) end
actor(victim).hp=75 frames(6) assert(bars[9]==14)
actor(victim).hp=0 frames(6)
assert(#icons==9 and rows[10]:find("Red 4"))
for i=0,4 do assert(actor(handle(first+i)).target~=victim) end
for _,v in fake.actors do if v.group==302 then v.hp=0 end end
frames(6)
assert(rows[11]:find("Blue wins") and #icons==5)
local deleted=fake.deleted
tap(RESET) empty() assert(fake.deleted==deleted+10)
print("PASS 5v5 automatic orders, manual focus, supplied damage and deaths, retarget, victory and corpse reset")

setup(1) tap(FIGHT)
fake.ignoreDelete=true tap(RESET)
assert(fake.relations[301302]==3 and fake.relations[302301]==3)
for _,v in fake.actors do assert(v.order=="hold" and not v.target) end
fake.ignoreDelete=false frames(4) empty()
print("PASS interrupted native task recovery and ceasefire on delayed battlefield deletion")

local issued=fake.issued
tap(BLUE)
world.delay=4 aim(700,500) tap(1) tap(RESET) frames(6)
assert(fake.issued==issued) world.delay=0
fake.pending=true tap(BLUE) spawn(680,540) tap(END)
stopped() assert(next(fake.requests))
tap(F2) stopped()
fake.pending=false frames(4) empty()
tap(F2) tap(RED) spawn(1270,540)
fake.ignoreDelete=true tap(RESET) frames(16)
assert(rows[11]:find("pending"))
tap(END) stopped() frames(17)
fake.ignoreDelete=false tap(END) empty()
for _,reason in {"restore","native","reload","camera","player"} do
    tap(F2) tap(BLUE) spawn(710,530)
    assert(next(fake.actors))
    if reason=="restore" then restore() frame()
    elseif reason=="native" then ready=false frame() ready=true frame()
    elseif reason=="reload" then unload("reload") frame()
    elseif reason=="camera" then rendering=98 frames(2) assert(rendering==98) rendering=nil
    else player+=1 frame() end
    stopped() empty()
end
print("PASS stale spawn ray, pending exit, lockout and retry, restore, native outage, reload, takeover and player loss")

tap(F2) tap(BLUE)
world.delay=5 aim(680,540) tap(1) tap(FIGHT) frames(14)
world.delay=0
assert(#icons==1 and not rows[11]:find("LIVE"))
local h1=handle(fake.issued)
local original=actor(h1)
keys[0x44]=true frame(0.1) keys[0x44]=false
assert(icons[1].x<675)
tap(HOME) tap(SELECT) point(1) tap(1) selected(1)
fake.actors[h1]=nil frames(3)
assert(#icons==0) selected(0)
fake.actors[h1]={ambient=true,model=original.model}
tap(RESET) assert(fake.actors[h1].ambient)
fake.actors[h1]=nil empty()
tap(END) stopped()
print("PASS early start guard, pan alignment, disappearance and stale handle reuse without ambient writes")

tap(F2) setup(10) tap(FIGHT)
assert(rows[11]:find("10v10"))
cost=fake.unitsCalls
for _=1,120 do frame() end
print(string.format("INFO exploratory 10v10 steady actor calls %.2f/tick at 60 Hz, excluding camera and projection",
    (fake.unitsCalls-cost)/120))
tap(END) stopped() empty()
print("PASS exploratory 10v10 dispatch and exit cleanup (offline only)")

tap(F2) setup(1) tap(FIGHT)
actor(handle(fake.issued)).x=58
frames(6) assert(#icons<=2 and not rows[11]:find("Field clear"))
assert(fake.actors[handle(fake.issued)] and fake.actors[handle(fake.issued)].owned)
tap(RESET) frames(4) empty() tap(END) stopped()
print("PASS infantry past the former boundary remains owned until explicit reset")

tap(F2) setup(1) tap(FIGHT)
local casualty=actor(handle(fake.issued))
casualty.hp,casualty.down=48,true
frames(3) assert(#icons==2)
frames(15) assert(#icons==1 and rows[11]:find("Blue wins"))
tap(RESET) frames(3) empty() tap(END) stopped()
print("PASS sustained native incapacitation ends combat and retains wounded for cleanup")

tap(F2) setup(1) tap(FIGHT)
local wounded=actor(handle(fake.issued))
wounded.hp=10
frames(25) assert(#icons==2,"low health alone must not remove a live fighter")
wounded.wounded=true frames(4)
wounded.wounded=false frames(10) assert(#icons==2,"recovered unit removed")
wounded.wounded=true frames(19)
assert(#icons==1 and rows[11]:find("Blue wins"),rows[11])
tap(RESET) frames(3) empty() tap(END) stopped()
print("PASS sustained secondary incapacitation at 10 HP, recovery and low-health survivor")

tap(F2) tap(0x34) frames(90)
assert(#icons==6 and rows[11]:find("Squads ready"),rows[11])
tap(FIGHT) assert(rows[11]:find("3v3"))
tap(RESET) frames(3) empty()
tap(0x35) frames(130)
assert(#icons==10 and rows[11]:find("Squads ready"),rows[11])
tap(FIGHT) assert(rows[11]:find("5v5"))
tap(RESET) frames(3) empty()
tap(0x36) frames(260)
assert(#icons==20 and rows[11]:find("Squads ready"),rows[11])
tap(RESET) frames(3) empty()
fake.occupied=2 tap(0x35) frames(40) fake.occupied=nil
assert(rows[11]:find("Blocked"),rows[11]) empty()
tap(0x35) frames(10) tap(RESET) frames(12) empty() tap(END) stopped()
print("PASS 3v3 and 5v5 placement shortcuts, occupied slots, cancellation and reset")
tap(F2) tap(0x37) frames(470)
assert(#icons==40 and rows[11]:find("Squads ready"),rows[11])
tap(FIGHT) frames(12) assert(rows[11]:find("20v20"),rows[11])
tap(RESET) frames(5) empty() tap(END) stopped()
print("PASS 20v20 staging and reset with no per-side cap")
tap(F2)
local beforeZoom=camera.z
motion({dx=230,dy=70,wheel=120}) frames(4)
assert(camera.z<beforeZoom-3 and camera.x>10 and cx>1100)
motion({dx=0,dy=0,wheel=-120}) frames(4)
assert(math.abs(camera.z-beforeZoom)<0.01 and math.abs(camera.x-10)<0.01)
motion({dx=0,dy=0,wheel=6120}) frames(3) assert(math.abs(camera.z-beforeZoom)<0.01)
motion({dx=0,dy=0,wheel=1860}) frames(6)
assert(math.abs(camera.z-8.5)<0.01)
motion({dx=0,dy=0,wheel=-2400}) tap(HOME) frames(6)
assert(camera.z==beforeZoom and cx==960 and cy==540)
tap(END) stopped()
print("PASS pointer-anchored wheel zoom, inverse, close limit and Home cancellation")
tap(F2)
local beforeMass=fake.attacks
tap(0x39) frames(850)
assert(#icons==80 and rows[11]:find("Squads ready"),rows[11].." "..#icons)
tap(FIGHT) frames(25)
assert(fake.attacks==beforeMass+80)
local massCost=fake.unitsCalls
for _=1,180 do frame() end
print(string.format("INFO simulated 40v40 steady actor calls %.2f/tick at 60 Hz",(fake.unitsCalls-massCost)/180))
tap(RESET) frames(12) empty() tap(END) stopped()
print("PASS exploratory 40v40 placement, staggered native dispatch and full reset")
tap(F2) setup(1) point(1) tap(1) selected(1)
local one=actor(handle(fake.issued-1))
fake.door=string.rep("D",16)
fake.actors[fake.door]={door=true,x=10,y=26,z=5}
fake.locked=true tap(0x47) frames(18)
assert(rows[11]:find("No unlocked") and fake.sets==0,rows[11])
fake.locked=false tap(0x47) frames(5)
assert(rows[11]:find("Select troops"))
fake.locked=true tap(0x47)
assert(one.order=="hold" and rows[11]:find("Door unavailable"))
fake.locked=false tap(0x47) frames(5)
tap(0x47) frames(4)
assert(one.order=="move" and one.goal.y>28,rows[11])
one.area,one.room=10,99
frames(4) assert(one.order=="move")
one.x,one.y,one.room=one.goal.x,one.goal.y,0
frames(5) assert(one.order=="move")
one.room=99 frames(6)
assert(one.order=="hold" and rows[11]:find("Entered"),rows[11])
tap(0x43)
assert(camera.z<one.z+1.5 and camera.z>one.z and camera.y<one.y,"indoor view")
tap(HOME) assert(camera.z==39)
tap(RESET) frames(4) assert(fake.actors[fake.door].door)
fake.actors[fake.door]=nil fake.door=nil
empty() tap(END) stopped()
print("PASS door scan, lock change, threshold depth, indoor room readback and untouched door")
tap(F2)
fake.focus={external=true}
tap(0x4E) assert(fake.focus.external and rows[11]:find("Focus already"))
fake.focus=nil fake.ground=5
tap(0x4E) frames(4)
assert(fake.focus)
tap(0x4E) assert(rows[11]:find("Find loaded"))
keys[0x57]=true frames(25) keys[0x57]=nil frames(6)
assert(fake.focus.y>65)
fake.loaded=true world.water=10 frames(12)
tap(0x4E) assert(rows[11]:find("Find loaded"))
world.water=nil frames(10)
world.water=10 tap(0x4E) assert(rows[11]:find("Find loaded"))
world.water=nil frames(10)
tap(0x4E) assert(rows[11]:find("Field set"),rows[11])
tap(HOME) assert(not fake.focus and camera.z==39)
tap(0x4F) frames(8)
assert(fake.focus and fake.focus.x==-2000 and fake.focus.y==800)
tap(0x4E) assert(rows[11]:find("Field set"))
fault="STREAMING::CLEAR_FOCUS" tap(END)
assert(fake.focus and not camera)
fault="" frame() assert(not fake.focus) stopped()
fake.ground,fake.loaded=nil,nil
print("PASS scout travel, waypoint, loaded ground gate, foreign focus and failed clear recovery")
tap(F2)
fake.noDraw=true
tap(BLUE) spawn(680,440) frames(20)
tap(RED) spawn(1200,440) frames(20)
assert(#icons==2,rows[11])
tap(FIGHT) assert(rows[11]:find("open ground") and not rows[11]:find("LIVE"),rows[11])
fake.noDraw=nil tap(FIGHT) assert(rows[11]:find("1v1"))
tap(RESET) frames(4) empty() tap(END) stopped()
print("PASS holstered manual units can deploy but cannot start combat until allowed to draw")

tap(F2)
fake.loaded=true fake.ground=5
setup(1)
local oldId=fake.issued
local owned=actor(handle(oldId))
keys[0x44]=true frames(83) keys[0x44]=nil frames(8)
assert(camera.x>150 and fake.focus and math.abs(fake.focus.x-camera.x)<3)
assert(owned.owned and fake.issued==oldId)
tap(BLUE) spawn(960,540) frames(14)
assert(fake.issued==oldId+1 and actor(handle(oldId+1)).x>150,rows[11])
tap(0x4F) frames(9)
assert(fake.focus and fake.focus.x==-2000 and owned.owned)
tap(0x4E) frames(3)
assert(rows[11]:find("Field set") and owned.owned)
tap(RESET) frames(7) empty() tap(HOME) frames(2)
assert(not fake.focus and camera.x==10)
fake.loaded,fake.ground=nil,nil
tap(END) stopped()
print("PASS free camera past the start with a live roster, remote placement, waypoint and reset")

tap(F2)
fake.loaded=true fake.ground=5
keys[0x10]=true keys[0x57]=true frames(27)
keys[0x10]=nil keys[0x57]=nil frames(8)
assert(fake.focus.y>190 and camera.y>190)
local far=fake.issued
tap(0x35) frames(130)
assert(fake.issued==far+10 and actor(handle(far+1)).y>180,rows[11])
tap(RESET) frames(5) empty()
tap(0x4F) frames(12)
tap(BLUE) spawn(960,540) frames(12)
assert(fake.issued==far+11 and math.abs(actor(handle(far+11)).x+2000)<1,rows[11])
tap(RESET) frames(5) empty()
fake.loaded=false
tap(0x4F) frames(2)
tap(0x34) frames(8)
assert(fake.issued==far+11)
fake.loaded=true
frames(110)
assert(fake.issued==far+17 and math.abs(actor(handle(far+15)).x+2000)<10,rows[11])
tap(RESET) frames(5) tap(HOME) frames(3)
assert(not fake.focus and camera.x==10)
tap(END) stopped() empty()
fake.loaded,fake.ground=nil,nil
print("PASS F2 fast travel and remote squads or individual waypoint placement without confirming a field")
