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
local beforeZoom,eyeX,eyeY=camera.z,camera.x,camera.y
motion({dx=230,dy=70,wheel=-120}) frames(4)
assert(math.abs((beforeZoom-camera.z)-2.3)<0.02 and math.abs(camera.x-eyeX)<0.01 and math.abs(camera.y-eyeY)<0.01 and cx>1100)
motion({dx=0,dy=0,wheel=120}) frames(4)
assert(math.abs(camera.z-beforeZoom)<0.01 and math.abs(camera.x-10)<0.01)
motion({dx=0,dy=0,wheel=6120}) frames(3) assert(math.abs(camera.z-beforeZoom)<0.01)
for _=1,3 do motion({dx=0,dy=0,wheel=-1860}) frames(6) end
assert(math.abs(camera.z-8.5)<0.01)
motion({dx=0,dy=0,wheel=-2400}) tap(HOME) frames(6)
assert(camera.z==beforeZoom and cx==960 and cy==540)
tap(END) stopped()
print("PASS vertical wheel travel away from centre, inverse, close limit and Home cancellation")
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
local function tapDoor() keys[0x11]=true tap(0x47) keys[0x11]=nil end
tap(F2) setup(1) point(1) tap(1) selected(1)
local one=actor(handle(fake.issued-1))
fake.door=string.rep("D",16)
fake.actors[fake.door]={door=true,x=10,y=26,z=5}
fake.locked=true tapDoor() frames(18)
assert(rows[11]:find("No unlocked") and fake.sets==0,rows[11])
fake.locked=false tapDoor() frames(5)
assert(rows[11]:find("Select troops"))
fake.locked=true tapDoor()
assert(one.order=="hold" and rows[11]:find("Door unavailable"))
fake.locked=false tapDoor() frames(5)
tapDoor() frames(4)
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
tapDoor() frames(4)
assert(one.order=="move" and one.goal.y<25,rows[11])
tapDoor() frames(3) assert(rows[11]:find("Crossing in progress"))
one.x,one.y=one.goal.x,one.goal.y
frames(4) assert(one.order=="move","outside position alone is insufficient")
do
    local attempts=fake.moves
    one.area,one.room,one.y=0,0,25.4
    fake.loaded=true
    frames(55)
    assert(fake.moves==attempts+1 and one.order=="move" and one.goal.y<24.4,rows[11])
    fake.loaded=nil
    one.x,one.y=one.goal.x,one.goal.y
end
frames(9) assert(one.order=="hold" and rows[11]:find("Exited"),rows[11])
print("PASS confirmed exit through the same door, duplicate command suppression and automatic sill retry")
tap(RESET) frames(4) assert(fake.actors[fake.door].door)
fake.actors[fake.door]=nil fake.door=nil
empty() tap(END) stopped()
print("PASS door scan, lock change, threshold depth, indoor room readback and untouched door")

do
    local R,E=require("rts_roster"),require("rts_entry")
    local r=R.new()
    local s={x=10,y=20,z=5,east=0,north=0,age=0}
    R.enqueue(r,1,{x=14,y=20,z=5})
    for _=1,10 do R.tick(r,s,0.1) end
    local u=assert(r.units[1])
    local a=actor(u.handle)
    u.pos={x=a.x,y=a.y,z=a.z}
    fake.door=string.rep("D",16)
    fake.actors[fake.door]={door=true,x=10,y=26,z=5}
    local function quiet() error("unexpected status from automatic survey") end
    local function scan(n)
        for _=1,n do
            s.age+=0.1
            E.survey(r,s)
            E.tick(r,s,quiet)
            assert(not s.focusDoor)
        end
    end
    local callsBefore,writes=fake.unitsCalls,fake.writes
    scan(9)
    u.selected=true
    for _,key in {"debug","hide","tracking","scout","spawn","layout","edit","typing"} do
        s[key]=true scan(9) s[key]=nil
    end
    r.fighting=true scan(9) r.fighting=false
    r.cleaning=true scan(9) r.cleaning=false
    u.ride={} scan(9) u.ride=nil
    u.dead=true scan(9) u.dead=nil
    for i=12,0,-1 do s.east=i scan(1) end
    scan(2)
    assert(fake.unitsCalls==callsBefore and not r.door and not r.search)
    scan(6)
    assert(r.door and r.door.auto and r.door.room==10 and not r.search and fake.sets==0)
    callsBefore=fake.unitsCalls
    scan(100)
    assert(fake.unitsCalls==callsBefore and fake.writes==writes)

    E.order(r,s,{u},R.note)
    local crossing=assert(u.move)
    scan(9)
    assert(u.move==crossing and r.door==crossing.entry.door)
    a.area,a.room,u.pos=10,99,crossing.point
    assert(E.check(u,r.now)=="Entered")
    u.move=nil
    writes=fake.writes
    s.east=80 scan(10)
    assert(not r.door and not r.search and u.inside==10)
    callsBefore=fake.unitsCalls
    scan(100)
    assert(fake.unitsCalls==callsBefore)
    s.east=0 fake.unloaded=true scan(10) fake.unloaded=nil
    assert(not r.door and u.inside==10)
    local originalId=u.insideDoorId -- only the same portal can be used to exit
    u.insideDoorId="0x000000000000000A" scan(10)
    assert(not r.door,"different door would replace the confirmed exit")
    u.insideDoorId=originalId
    s.east=6 scan(10)
    assert(r.door and r.door.id==crossing.entry.door.id and u.inside==10 and fake.writes==writes)
    E.order(r,s,{u},R.note)
    assert(u.move.entry.exiting and u.move.point.y<25)
    a.area,a.room,u.pos=0,0,u.move.point
    assert(not E.check(u,r.now) and u.inside==10)
    a.room=99
    assert(not E.check(u,r.now+0.3) and u.inside==10)
    a.room=0
    assert(not E.check(u,r.now+0.6) and u.inside==10)
    assert(E.check(u,r.now+0.9)=="Exited" and not u.inside)
    u.move=nil

    -- A wide search-and-enter order survives the asynchronous sweep,
    -- but a changed selection must cancel before tasking anyone.
    a.y,u.pos.y=20,20
    s.focusZ=9.5 -- camera ground sample on the gas station roof
    local before=fake.moves
    E.find(r,s,R.note,nil,{u})
    u.selected=false
    E.tick(r,s,R.note)
    assert(not r.search and fake.moves==before)
    u.selected=true
    E.find(r,s,R.note,nil,{u})
    E.tick(r,s,R.note)
    assert(u.move and u.move.entry and not s.focusDoor and fake.moves==before+1)
    u.move=nil
    E.clear(r)
    r.survey=nil
    scan(9)
    assert(r.door and r.door.auto and r.door.z==5)
    -- The cached prop disappeared between scanning and clicking the HUD.
    r.door.handle=string.rep("X",16)
    E.order(r,s,{u},R.note,true)
    assert(r.search and r.search.order and not u.move)
    E.tick(r,s,R.note)
    assert(u.move and u.move.entry and u.move.entry.door.handle==fake.door)
    local started=u.move.start
    fake.loaded=true
    fake.locked=true
    assert(not E.retry(u,r.now+5))
    fake.locked=nil
    assert(E.retry(u,r.now+5) and not E.retry(u,r.now+10))
    assert(u.move.start==started and E.check(u,started+25)=="Entry timed out")
    fake.loaded=nil u.move=nil
    E.clear(r)
    r.survey,s.focusZ=nil,nil
    print("PASS stale Garrison button refreshes once, retry respects a new lock and the original deadline")
    print("PASS door scans use nearby infantry height over a roof")
    print("PASS one-click garrison uses stable selected units and cancels on selection change")

    -- No automatic entry into internal doors. A deliberate order can
    -- request a short streaming retry, always returning the room lease.
    local collision="INTERIOR::GET_INTERIOR_FROM_COLLISION"
    local sample=actorNatives[collision]
    actorNatives[collision]=function() return 10 end
    scan(9)
    assert(not r.door and not r.search and not u.move)
    assert(r.survey.reason=="No street entrance")
    actorNatives[collision]=sample
    fake.locked=true r.survey=nil scan(9)
    assert(not r.door and r.survey.reason=="Door locked")
    fake.locked=false r.survey=nil
    print("PASS background survey distinguishes locked and internal doors without issuing orders")
    fake.streamDoor,fake.unloaded=true,true
    local function stream()
        E.find(r,s,R.note,nil,{u})
        for _=1,3 do E.tick(r,s,R.note) end
        assert(r.search and fake.pin==10 and fake.sets==0 and not u.move)
    end
    stream()
    u.selected=false
    E.tick(r,s,R.note)
    assert(not r.search and not fake.pin)
    u.selected=true
    stream()
    fake.unloaded=nil
    r.now+=1.3
    E.tick(r,s,R.note)
    E.tick(r,s,R.note)
    assert(u.move and u.move.entry and not fake.pin and not r.search)
    fake.streamDoor=nil
    u.move,r.survey=nil,nil
    E.clear(r)
    print("PASS reject internal door and retry unloaded entry with release on completion or cancellation")

    -- Known crossing is a walking hint only. A real locked object,
    -- missing interior, or same room on both sides must veto it.
    local saved=table.clone(s)
    local handle=fake.door
    local valid=actorNatives["INTERIOR::IS_VALID_INTERIOR"]
    local oldPos=u.pos
    s.x,s.y,s.z,s.east=-5280.29,3580.24,64.18,0
    u.pos={x=s.x,y=s.y-9,z=s.z+0.8}
    fake.door=nil
    actorNatives["INTERIOR::IS_VALID_INTERIOR"]=function(_,id) return id==525825 end
    actorNatives[collision]=function() return 525825 end
    scan(9) assert(not r.door)
    actorNatives[collision]=function(_,_,y) return if y>s.y then 525825 else 0 end
    r.survey=nil
    scan(9) assert(r.door and r.door.id=="station" and not u.move)
    E.order(r,s,{u},R.note)
    assert(u.move and u.move.entry and not u.inside)
    u.pos=u.move.point
    assert(not E.check(u,r.now))
    u.move=nil
    u.pos={x=s.x,y=s.y-9,z=s.z+0.8}
    r.now+=1
    fake.door,fake.locked=handle,true
    E.order(r,s,{u},R.note)
    assert(r.search and not u.move)
    for _=1,14 do E.tick(r,s,R.note) end
    assert(not r.door and not r.search and not u.move)
    fake.locked=false
    -- Descending into room view can cause the actual door props to stream
    -- after an accepted walk-in. Match only the proven exterior entrance.
    local prop=fake.actors[handle]
    fake.actors[handle]={door=true,x=s.x+5,y=s.y,z=s.z}
    u.inside,u.insideDoorId,u.insideYaw=525825,"station",0
    u.pos={x=s.x,y=s.y+3,z=s.z+1}
    a.area,a.room=525825,22
    r.survey=nil scan(10)
    assert(not r.door)
    fake.actors[handle].x=s.x+0.5
    r.survey=nil scan(10)
    assert(r.door and r.door.id=="station" and r.door.propId=="0x0000000000000009")
    fake.locked=true
    E.order(r,s,{u},R.note)
    assert(not u.move and not r.door)
    fake.locked=false
    r.survey=nil scan(10)
    -- Raid team at the station. The rear rank must not be sent to
    -- the same exterior points as the soldiers already standing there.
    for i=1,4 do R.enqueue(r,1,{x=s.x+i*2.5,y=s.y+3,z=s.z}) end
    for _=1,40 do R.tick(r,s,0.1) end
    assert(#r.units==5)
    local raid={}
    for i=2,5 do
        local member=r.units[i]
        member.inside,member.insideDoorId,member.insideYaw=525825,"station",0
        member.pos={x=s.x,y=s.y+3,z=s.z+1}
        local ped=actor(member.handle)
        ped.area,ped.room=525825,22
        table.insert(raid,member)
    end
    table.insert(raid,u)
    E.order(r,s,raid,R.note)
    assert(u.move and u.move.entry.exiting)
    assert(raid[4].move.point.y<raid[1].move.point.y-1 and raid[5].move.point.y<raid[2].move.point.y-1)
    local start,attempts=u.move.start,fake.moves
    for i=1,4 do
        local member=raid[i]
        local ped=actor(member.handle)
        member.pos,ped.area,ped.room=member.move.point,0,0
        assert(not E.check(member,start+1) and E.check(member,start+1.3)=="Exited")
        member.move=nil
    end
    u.pos,a.area,a.room={x=s.x,y=s.y-0.6,z=s.z+1},0,0
    fake.loaded=true
    assert(not E.check(u,start+1) and not E.retry(u,start+1))
    assert(not E.check(u,start+1.3) and not E.retry(u,start+5))
    assert(not E.check(u,start+5) and not E.check(u,start+5.3))
    u.pos.x=s.x+6
    assert(not E.retry(u,start+5.3))
    u.pos.x=s.x
    u.insideDoorId="office"
    assert(not E.retry(u,start+5.3))
    u.insideDoorId="station"
    a.room=22
    assert(not E.retry(u,start+5.3))
    a.room=0
    fake.locked=true
    assert(not E.retry(u,start+5.3))
    fake.locked=false
    assert(fake.moves==attempts and u.inside==525825)
    assert(E.retry(u,start+5.3) and u.move.start==start and u.inside==525825)
    assert(fake.moves==attempts+1 and u.move.point.y<s.y-1.6 and not E.retry(u,start+10))
    assert(not E.check(u,start+5.6) and u.inside==525825)
    u.pos=u.move.point
    assert(not E.check(u,start+6) and u.inside==525825)
    assert(E.check(u,start+6.3)=="Exited" and not u.inside and not u.insideYaw and not u.insideDoorId)
    fake.loaded=nil
    u.move=nil E.clear(r)
    print("PASS five station exits use separate ranks and one verified retry from 0.6 m without assuming clearance")
    fake.actors[handle]=prop
    print("PASS confirmed entrance resolves the same newly streamed unlocked door on exit")
    actorNatives[collision],actorNatives["INTERIOR::IS_VALID_INTERIOR"]=sample,valid
    u.pos,r.survey=oldPos,nil
    s=saved
    print("PASS walking hint needs an exterior crossing, a fresh search, real room proof and no lock")

    -- Simulate a dense cell so the first sweep retains an item set.
    local key="ITEMSETS::GET_ITEMSET_SIZE"
    local size=actorNatives[key]
    actorNatives[key]=function() return 12 end
    local function partial()
        E.survey(r,s)
        s.age+=0.5
        E.survey(r,s)
        E.tick(r,s,quiet)
        assert(r.search and r.search.auto and fake.sets==1)
    end
    s.east=0 partial()
    s.edit={} scan(1) s.edit=nil
    assert(not r.search and fake.sets==0)
    partial()
    E.find(r,s,R.note)
    actorNatives[key]=size
    assert(not r.search.auto and fake.sets==0)
    E.survey(r,s)
    E.tick(r,s,R.note)
    assert(r.door and not r.door.auto and s.focusDoor==r.door)
    s.focusDoor=nil
    scan(10)
    assert(r.door and not r.door.auto)
    s.east=90 scan(10)
    assert(not r.door and not r.search)
    s.east=6
    fault="ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET" scan(10) fault=""
    assert(not r.door and not r.search and fake.sets==0)
    R.reset(r)
    for _=1,5 do R.tick(r,s,0.1) end
    assert(fake.actors[fake.door].door)
    fake.actors[fake.door]=nil fake.door=nil
    empty()
    print("PASS quiet door discovery, settled views, preserved room exit, scan interruption and manual takeover")
end

tap(F2)
fake.focus={external=true}
tap(0x4E) assert(fake.focus.external and rows[11]:find("Focus already"))
fake.focus=nil fake.ground=5
tap(0x4E) frames(4)
assert(fake.focus)
tap(0x4E) assert(rows[11]:find("Find loaded"))
keys[0x57]=true frames(40) keys[0x57]=nil frames(6)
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
keys[0x44]=true frames(182) keys[0x44]=nil frames(8)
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
keys[0x10]=true keys[0x57]=true frames(32)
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

do
    local R,B=require("rts_roster"),require("rts_battle")
    local r=R.new()
    local origin={x=10,y=20,z=5,yaw=math.pi/2}
    for i=1,5 do
        R.enqueue(r,1,{x=13+i*2,y=20,z=5})
        for _=1,10 do R.tick(r,origin,0.1) end
        local u=assert(r.units[i],r.status)
        local a=actor(u.handle)
        u.pos={x=a.x,y=a.y,z=a.z}
        assert(u.ready and u.formation=="Block" and u.pace=="Run")
    end
    B.roster(r,1)
    local squad=B.squad(r)
    local function move()
        B.point(r,origin,{x=10,y=25,z=5,squad=squad})
    end
    local function goal(i,dx,dy,speed)
        local a=actor(squad[i].handle)
        assert(a.order=="move" and a.pace==speed)
        assert(math.abs(a.goal.x-10-dx)<0.001 and math.abs(a.goal.y-25-dy)<0.001 and a.goal.z==5)
    end
    move()
    goal(1,-1.9,-0.95,2)
    goal(5,0.95,0.95,2)
    local writes=fake.writes
    local previous=squad[1].move
    assert(B.configure(r,squad,"Line","Walk"))
    assert(fake.writes==writes and squad[1].move==previous)
    goal(1,-1.9,-0.95,2)
    move()
    for i=1,5 do goal(i,0,(i-3)*1.9,1) end
    assert(B.configure(r,squad,"Column",nil))
    move()
    for i=1,5 do goal(i,(i-3)*1.9,0,1) end
    assert(B.configure(r,squad,"Wedge","Run"))
    move()
    goal(1,1.9,-3.8,2)
    goal(3,-1.9,0,2)
    goal(5,1.9,3.8,2)
    assert(B.configure(r,{squad[1]},"Line","Walk"))
    move()
    goal(1,-1.9,-0.95,2)
    goal(5,0.95,0.95,2)
    assert(squad[1].formation=="Line" and squad[1].pace=="Walk")
    assert(B.configure(r,squad,"Line",nil))
    move()
    goal(1,0,-3.8,2)
    assert(B.configure(r,squad,nil,"Walk"))
    fake.noMesh=true
    local moves=fake.moves
    move()
    assert(fake.moves==moves and r.status=="Move 0/5 - Ground not loaded",r.status)
    fake.noMesh=nil
    local accepted,why=B.point(r,origin,{x=110,y=25,z=5,squad=squad})
    assert(accepted==0 and why=="Terrain still loading" and fake.moves==moves)
    assert(r.status=="Move 0/5 - Terrain still loading")
    fake.loaded=true
    assert(B.point(r,origin,{x=110,y=25,z=5,squad=squad})==5)
    fake.loaded=nil
    local last=squad[5]
    local a=actor(last.handle)
    writes=fake.writes
    assert(not B.configure(r,{},"Block","Run"))
    assert(not B.configure(r,squad,"Circle","Run"))
    assert(not B.configure(r,squad,"Block","Sprint"))
    assert(not B.configure(r,{table.clone(last)},"Block","Run"))
    for _,field in {"selected","ride","dead"} do
        local old=last[field]
        last[field]=if field=="selected" then false else true
        assert(not B.configure(r,squad,"Block","Run"))
        last[field]=old
    end
    a.owned=false
    assert(not B.configure(r,squad,"Block","Run"))
    a.owned=true
    a.seated=true
    assert(not B.configure(r,squad,"Block","Run"))
    a.seated=false
    assert(fake.writes==writes)
    for _,u in squad do assert(u.formation=="Line" and u.pace=="Walk") end
    R.reset(r)
    for _=1,5 do R.tick(r,origin,0.1) end
    empty()
    print("PASS infantry formation, camera rotation, pace, mixed choices, terrain and ownership checks")
end

do
    local F,B,R=require("rts_factions"),require("rts_battle"),require("rts_roster")
    local origin={x=10,y=20,z=5}
    local r=R.new()
    local function step(n)
        for _=1,n do
            R.tick(r,origin,0.1)
            B.tick(r,nil,false)
        end
        assert(not unexpected and fake.sets==0)
    end
    local function field(n)
        r=R.new()
        for side=1,n do
            R.enqueue(r,if side<=2 then side else side+2,{x=10+3*side,y=20,z=5})
            step(10)
            local u=assert(r.units[side],r.status)
            assert(u.ready and u.side==side and u.group==300+side)
            u.x,u.y=0.2*side,0.5
        end
        assert(r.sides==n)
        return r.units
    end
    local function verify(active)
        for a,ga in r.groups do
            for b,gb in r.groups do
                local expected=if a==b then 1 elseif active then F.get(r,a,b) else 3
                assert(fake.relations[ga*1000+gb]==expected)
            end
        end
    end
    local function clear()
        R.reset(r)
        assert(not F.set(r,1,2,1))
        step(5)
        assert(not r.cleaning and not next(r.groups) and #r.units==0)
        empty()
    end
    do
        local function policeField()
            local team=field(2)
            team[1].role,team[2].role=2,3
            local one,two=actor(team[1].handle),actor(team[2].handle)
            one.nativeAlly,two.nativeAlly=true,true
            r.automatic=true
            return team[1],team[2],one,two
        end
        local blue,red,a,b=policeField()
        local count=fake.attacks
        step(32)
        assert(r.fighting and not r.result and not blue.target and not red.target and fake.attacks==count)
        assert(a.friendReads==1 and b.friendReads==1 and r.status:find("Police clash"))
        verify(true)
        local point={x=22,y=22,z=5,squad={blue}}
        assert(B.point(r,origin,point)==1)
        local move=blue.move
        B.target(r,{blue},red)
        assert(blue.move==move and not blue.manual and r.status:find("Police clash"))
        a.nativeAlly=false
        B.target(r,{blue},red)
        assert(blue.manual and blue.target==red and not blue.move)
        clear()
        print("PASS native police conflict defers automatic pursuit, preserves Move and rechecks manual targeting")

        blue,red,a,b=policeField()
        a.hidden,b.hidden=true,true
        step(4)
        assert(not blue.target and not red.target)
        a.nativeAlly=false
        step(85)
        assert(blue.target==red and red.target==blue)
        clear()
        print("PASS hidden police targets get a bounded wait and become available when the native condition clears")

        blue,red,a,b=policeField()
        step(3)
        R.enqueue(r,2,{x=19,y=20,z=5})
        step(12)
        local security=assert(r.units[3])
        assert(blue.target==security and security.target==blue and not red.target)
        local reaches=actor(security.handle)
        assert(not reaches.friendReads and a.friendReads==1)
        verify(true)
        clear()
        print("PASS a non-police reinforcement remains eligible while incompatible patrols stay separate")

        blue,red,a,b=policeField()
        a.failFriendRead=true
        step(3)
        assert(blue.target==red and not red.target)
        a.failFriendRead=nil
        a.order,a.upright,a.entering="dropped",true,true
        step(40)
        assert(blue.target==red and a.order=="dropped" and blue.retries==0)
        a.entering=false
        step(32)
        assert(not blue.target and not red.target and a.order=="hold")
        clear()
        print("PASS unavailable friendship read keeps ordinary targeting and a confirmed dry drop can recover to idle")
    end

    assert(F.get(r,1,1)==1 and F.get(r,1,2)==5 and F.get(r,4,2)==5)
    for _,args in {{1,1,5},{0,2,3},{1,5,1},{1,2.5,3},{"1",2,1},{1,2,0},{1,2,2},{1,2,4}} do
        assert(not F.set(r,table.unpack(args)))
    end
    assert(not next(r.relations) and F.get(r,1,0)==3)
    local units=field(3)
    local before=fake.attacks
    B.toggle(r) step(2)
    assert(r.fighting and fake.attacks==before+3)
    verify(true)
    actor(units[1].handle).hp=0 step(5)
    assert(r.fighting and units[2].target==units[3] and units[3].target==units[2])
    actor(units[2].handle).hp=0 step(5)
    assert(not r.fighting and r.result=="Green wins")
    verify(false)
    clear()
    print("PASS three-sided free-for-all, live retarget, Green victory and ceasefire")

    units=field(4)
    local function draw()
        local marks={}
        local screen,blue,red,selected,totals=B.draw(r,nil,function() end,1920,1080,{
            budget=function() return 6 end,
            tile=function(key) table.insert(marks,key) return true end,
        },false,false)
        assert(#screen==4 and blue==1 and red==1 and table.concat(totals,",")=="1,1,1,1")
        return screen,marks,selected
    end
    local screen,marks=draw()
    assert(marks[3]=="mark3_0_10" and marks[4]=="mark4_0_10")
    for i=3,4 do
        local x=screen[i].u
        B.select(r,{screen=screen,drag=true,x0=x-0.04,u=x+0.04,y0=0.4,v=0.6,w=1920,h=1080})
        local _,badges,count=draw()
        assert(count==1 and badges[i]=="mark"..i.."_1_10" and B.squad(r)[1]==units[i])
    end
    local foreign={ready=true,pos=origin,handle=neighbor,side=2}
    fake.actors[neighbor]=civilian
    B.target(r,{units[1]},foreign)
    B.target(r,{foreign},units[1])
    assert(not r.fighting and not civilian.mission and not civilian.order)
    fake.actors[neighbor]=nil
    before=fake.attacks
    B.toggle(r) step(3)
    assert(r.fighting and fake.attacks==before+4)
    verify(true)
    B.toggle(r) verify(false)
    for a=1,3 do
        for b=a+1,4 do
            assert(F.set(r,b,a,3) and F.get(r,a,b)==3 and F.get(r,b,a)==3)
        end
    end
    assert(not F.hasEnemies(r))
    B.toggle(r)
    assert(not r.fighting and r.status=="No enemies")
    assert(F.set(r,1,2,1) and F.set(r,4,1,5) and F.set(r,2,4,5))
    assert(F.get(r,2,1)==1 and F.get(r,1,4)==5)
    before=fake.attacks
    B.target(r,{units[1]},units[2])
    B.target(r,{units[3]},units[1])
    assert(not r.fighting and fake.attacks==before)
    B.target(r,{units[1]},units[4])
    assert(r.fighting and units[1].target==units[4])
    assert(not F.set(r,1,4,3) and F.get(r,4,1)==5)
    step(5)
    verify(true)
    assert(units[2].target==units[4] and not units[3].target and fake.attacks==before+3)
    B.target(r,{units[4]},units[3])
    assert(units[4].target~=units[3] and fake.attacks==before+3)
    actor(units[4].handle).hp=0 step(6)
    assert(not r.fighting and r.result=="Alliance wins")
    verify(false)
    clear()
    print("PASS four factions, icons, selection, symmetric diplomacy, manual attack, neutral spectator and allied victory")

    units=field(3)
    assert(F.set(r,1,3,3))
    B.toggle(r) step(3)
    actor(units[2].handle).hp=0 step(6)
    assert(not r.fighting and r.result=="Truce")
    verify(false)
    assert(F.set(r,1,3,5))
    B.toggle(r) step(3)
    assert(r.fighting and units[1].target==units[3] and units[3].target==units[1])
    clear()
    assert(fake.relations[301303]==3 and fake.relations[303301]==3)
    print("PASS neutral survivors, revised relationships after hold and reset during multi-side combat")

    units=field(4)
    assert(F.set(r,1,3,3) and F.set(r,1,4,3) and F.set(r,2,3,3) and F.set(r,2,4,3))
    assert(F.set(r,1,2,1))
    B.toggle(r) step(3)
    assert(r.fighting and units[3].target==units[4] and units[4].target==units[3])
    actor(units[3].handle).hp=0
    actor(units[4].handle).hp=0
    step(5)
    assert(not r.fighting and r.result=="Draw")
    clear()
    print("PASS simultaneous Green and Violet casualties leave neither spectator as winner")

    local I=require("rts_infantry")
    units=field(3)
    R.enqueue(r,1,{x=22,y=20,z=5})
    step(10)
    assert(F.set(r,1,2,1) and F.set(r,1,3,3) and F.set(r,2,3,3))
    assert(not F.hasEnemies(r))
    assert(I.firePolicy(r,{units[1]},true))
    assert(F.hasEnemies(r) and units[1].group==305 and units[4].group==301)
    B.toggle(r) step(3)
    assert(r.fighting and units[1].target==units[2] and not units[4].target)
    assert(fake.relations[305301]==1 and fake.relations[301305]==1)
    assert(fake.relations[305302]==5 and fake.relations[301302]==1)
    assert(not I.firePolicy(r,{units[4]},true))
    B.target(r,{units[1]},units[4])
    assert(units[1].target==units[2])
    B.toggle(r)
    assert(I.firePolicy(r,{units[1]},false) and not F.hasEnemies(r))
    clear()
    print("PASS opt-in free fire respects teammates, leaves allies unchanged and only commands the chosen soldier")

    units=field(2)
    local survivor=units[2]
    local a=actor(survivor.handle)
    B.toggle(r)
    a.hp,a.fatal,a.upright=49,true,true
    step(18)
    assert(not survivor.dead and r.fighting and a.combatMove==1 and a.combatRange==2 and a.lethal and a.canBeDown==false)
    a.upright,a.ragdoll=false,true
    step(20)
    assert(survivor.dead and survivor.incapacitated and r.result=="Blue wins")
    a.upright,a.ragdoll=true,false
    step(18)
    assert(not survivor.dead and not survivor.incapacitated and not r.result and not r.fighting)
    B.roster(r,survivor)
    assert(survivor.selected and not units[1].selected)
    clear()
    print("PASS standing wounded soldier, down marker state, verified recovery and restored selection")

    units=field(2)
    R.enqueue(r,1,{x=13,y=23,z=5}) step(10)
    R.enqueue(r,2,{x=17,y=23,z=5}) step(10)
    B.toggle(r) step(4)
    assert(units[1].target~=units[3].target and units[2].target~=units[4].target)
    B.toggle(r)
    B.roster(r,1)
    local before=fake.moves
    assert(B.reform(r,origin,B.squad(r),"Column","Run"))
    assert(fake.moves==before+2 and units[1].move and units[3].move and not units[4].move)
    assert(units[1].move.point.x==units[3].move.point.x)
    clear()
    print("PASS distributed engagement, defensive native settings and immediate formation without another waypoint")
    units=field(2)
    r.automatic=true
    local enemy=actor(units[2].handle)
    local target=units[2]
    target.selected=true
    enemy.hp,enemy.down,enemy.ragdoll=119,true,true
    step(30)
    assert(r.fighting and target.selected and not target.dead and units[1].target==target)
    enemy.hp,enemy.dying=9,true
    step(18)
    assert(r.fighting and target.outSince and not target.dead and not r.result)
    enemy.dying,enemy.down,enemy.ragdoll=false,false,false
    step(10)
    assert(not target.outSince and target.selected and enemy.targetable and enemy.bleedTime==2.5)
    enemy.hp=0 step(5)
    assert(target.dead and not r.fighting and r.result=="Blue wins")
    clear()
    print("PASS automatic skirmish retains selection across knockdowns until confirmed native death")

    do
        local u=field(2)[1]
        r.automatic=true
        local a=actor(u.handle)
        a.hp,a.dying=105,true
        step(8)
        assert(u.outSince)
        local key="PED::_IS_PED_DYING"
        local dying=actorNatives[key]
        actorNatives[key]=function() return nil end
        a.hp,a.dying=150,false
        step(12)
        assert(u.outSince)
        actorNatives[key]=dying
        step(10)
        assert(not u.outSince)
        local g={x=27,y=22,z=5,squad={u}}
        assert(B.point(r,origin,g)==1)
        local before=fake.moves
        assert(B.point(r,origin,g)==1 and fake.moves==before)
        a.order="interrupted"
        step(26)
        assert(B.point(r,origin,g)==1 and fake.moves==before+1 and a.order=="move")
        fake.route=2
        for i=1,20 do a.x+=0.3 step(1) end
        assert(u.move and a.order=="move")
        fake.route=nil
        a.x,a.y=u.move.point.x,u.move.point.y
        step(4)
        assert(not u.move)
        clear()
        print("PASS positive recovery at full HP, stale Move replacement and real progress during route errors")
    end

    do
        units=field(2)
        r.automatic=true
        local waiting,other=units[1],units[2]
        R.enqueue(r,1,{x=17,y=23,z=5})
        step(10)
        local ally=assert(r.units[3])
        local a=actor(waiting.handle)
        a.seated=true
        waiting.selected,waiting.audit=true,0
        step(22)
        assert(waiting.vehicleWait and not waiting.ride and waiting.selected and not waiting.dead)
        assert(r.fighting and not r.cleaning and #r.units==3 and a.owned)
        local n=fake.moves
        B.point(r,origin,{x=28,y=29,z=5,squad={waiting,other}})
        assert(fake.moves==n and not other.move and not waiting.move and r.status=="Use one team")
        B.point(r,origin,{x=28,y=29,z=5,squad={waiting,ally}})
        assert(fake.moves==n+1 and ally.move and not waiting.move)
        assert(B.hold(r)==0)
        B.target(r,{waiting},other)
        assert(not waiting.manual and not waiting.holding)
        a.owned=false
        local state,why=require("rts_infantry").identity(waiting)
        assert(state=="unsafe" and why~="vehicle")
        a.owned=true
        a.seated=false
        a.inside=string.rep("V",16)
        step(6) assert(waiting.vehicleWait)
        a.inside,a.entering=nil,true
        step(6) assert(waiting.vehicleWait)
        a.entering=false
        step(6)
        assert(not waiting.vehicleWait and waiting.selected and r.fighting and waiting.target==other)
        assert(B.point(r,origin,{x=28,y=29,z=5,squad={waiting}})==1)
        assert(waiting.move and not waiting.target and fake.moves==n+2)
        clear()
        print("PASS unexpected vehicle read isolates one owned soldier until a verified return on foot")
    end
    units=field(3)
    local mover,foe,ally=units[1],units[2],units[3]
    assert(F.set(r,1,3,1))
    r.automatic=true
    local sight=actor(mover.handle).sightChecks or 0
    local order={x=28,y=29,z=5,squad={mover},attackMove=true}
    actor(foe.handle).x,foe.pos.x=89,89
    assert(B.point(r,origin,order)==1)
    step(8)
    assert(mover.move and mover.advance and not mover.target and (actor(mover.handle).sightChecks or 0)==sight)
    local slot=mover.move.point
    actor(foe.handle).x=18
    actor(foe.handle).hidden=true
    step(9)
    assert(not mover.target and mover.move and actor(mover.handle).sightChecks>sight)
    actor(foe.handle).hidden=nil
    step(7)
    assert(mover.target==foe and not mover.move and mover.advance)
    actor(foe.handle).hidden=true
    step(6)
    assert(mover.target==foe)
    step(17)
    assert(mover.move and mover.move.point==slot and not mover.target)
    actor(foe.handle).hidden=nil
    step(9)
    B.target(r,{mover},foe)
    assert(mover.manual and not mover.advance)
    B.point(r,origin,order)
    step(6)
    assert(mover.target==foe and mover.advance)
    actor(foe.handle).hp=0
    step(10)
    assert(not r.fighting and mover.move and mover.move.point.x==28 and not mover.target)
    actor(mover.handle).x,actor(mover.handle).y=28,29
    step(6)
    assert(not mover.move and not mover.advance)
    clear()
    print("PASS attack move respects allies, range, occlusion, cover grace, manual attack and post-victory resumption")

    units=field(2)
    mover,foe=units[1],units[2]
    r.automatic=true
    actor(foe.handle).x,foe.pos.x=75,75
    order={x=26,y=26,z=5,squad={mover},attackMove=true}
    assert(B.point(r,origin,order)==1)
    step(7)
    assert(mover.move and not mover.target)
    local rifle=require("rts_loadout").guns[3]
    mover.gun,mover.weapon,mover.contact=3,rifle.hash,rifle.contact
    actor(mover.handle).gun=rifle.hash
    step(7)
    assert(mover.target==foe and mover.advance and not mover.move)
    actor(foe.handle).x=85
    step(9)
    assert(mover.target==foe and mover.advance)
    actor(foe.handle).x=90
    step(9)
    assert(mover.move and not mover.target)
    clear()
    print("PASS rifle users can stop at a longer distance, keep contact through a short retreat and resume outside range")

    units=field(2)
    mover=units[1]
    actor(units[2].handle).hidden=true
    r.automatic=true
    fake.ground,fake.route=5,2
    order={x=26,y=26,z=5,squad={mover},attackMove=true}
    assert(B.point(r,origin,order)==1)
    slot=mover.advance.point
    step(14)
    local detour=assert(mover.move)
    assert(detour.detour and mover.advance.retried and detour.point~=slot)
    fake.route=nil
    actor(mover.handle).x,actor(mover.handle).y=detour.point.x,detour.point.y
    step(3)
    assert(mover.move.point==slot)
    fake.route=2 step(16)
    assert(not mover.move and not mover.advance)
    fake.ground,fake.route=nil,nil
    clear()
    print("PASS attack move retries a blocked route once via a separate waypoint and returns to the original slot")

    units=field(2)
    r.automatic=true
    mover,foe=units[1],units[2]
    local shooter=actor(mover.handle)
    step(3)
    assert(mover.fire.reserve==shooter.ammo and not mover.spent)
    assert(shooter.ability==2 and shooter.combatFlags[102] and shooter.combatFlags[10])
    assert(not shooter.combatFlags[16] and not shooter.combatFlags[13])
    shooter.order,shooter.reloading="dropped",true
    step(36)
    assert(shooter.order=="dropped" and (mover.retries or 0)==0)
    shooter.reloading,shooter.firing=false,true
    step(28)
    assert(shooter.order=="dropped" and mover.shot)
    shooter.firing=false
    step(25)
    assert(shooter.order=="attack" and mover.retries==1)
    local I=require("rts_infantry")
    shooter.ammo-=1
    assert(I.fireCheck(mover,r.now)=="busy" and mover.spent)
    assert(I.fireCheck(mover,r.now+0.75)=="busy")
    assert(I.fireCheck(mover,r.now+1.25)~="busy")
    fake.noDraw=true
    local reserve=shooter.ammo
    assert(I.fireCheck(mover,r.now+2)=="redraw" and shooter.ammo==reserve)
    assert(I.fireCheck(mover,r.now+3)=="busy" and shooter.ammo==reserve)
    fake.noDraw=nil
    clear()
    print("PASS firing, ammo use and reload protect native actions, an interrupted fighter recovers, redraw keeps ammo")

    units=field(3)
    mover,foe,ally=units[1],units[2],units[3]
    r.automatic=true
    step(3)
    local former=assert(mover.target)
    actor(former.handle).hidden=true
    step(60)
    assert(mover.target and mover.target~=former)
    B.target(r,{mover},former)
    step(65)
    assert(mover.target==former and mover.manual)
    clear()
    print("PASS automatic retarget through blocked sightline preserves a manual focus-fire order")

    units=field(2)
    mover,foe=units[1],units[2]
    mover.inside=10
    actor(foe.handle).hidden=true
    r.automatic=true
    step(12) assert(not mover.target)
    actor(foe.handle).hidden=nil
    step(10) assert(mover.target==foe and actor(mover.handle).combatMove==0)
    actor(foe.handle).hidden=true
    step(35) assert(not mover.target and mover.inside==10 and actor(mover.handle).order=="hold")
    B.point(r,origin,{x=25,y=21,z=5,squad={mover}})
    assert(not mover.inside and actor(mover.handle).combatMove==1)
    clear()
    print("PASS garrison stands and defends visible contacts only, leaving restores defensive movement")

    do
        units=field(2)
        mover,foe=units[1],units[2]
        local a,b=actor(mover.handle),actor(foe.handle)
        B.roster(r,mover)
        local writes=fake.writes
        assert(B.hold(r)==0 and fake.writes==writes,"legacy diagnostics must stay separate")
        r.automatic=true
        for _,flag in {"ride","equipping","outSince","vehicleWait"} do
            mover[flag]=true
            assert(B.hold(r)==0 and fake.writes==writes and not mover.holding)
            mover[flag]=nil
        end
        mover.move={entry={}}
        assert(B.hold(r)==0 and mover.move.entry and fake.writes==writes)
        mover.move=nil
        a.owned=false
        assert(B.hold(r)==0 and not mover.holding and fake.writes==writes)
        a.owned=true
        b.hidden=true
        assert(B.point(r,origin,{x=29,y=25,z=5,squad={mover},attackMove=true})==1)
        assert(mover.advance and mover.move and B.hold(r)==1 and r.status=="Hold 1/1")
        step(10)
        assert(r.fighting and mover.holding and not mover.move and not mover.advance)
        assert(not mover.target and a.order=="hold" and foe.target==mover)
        b.hidden=false
        step(8)
        assert(mover.target==foe and a.combatMove==0 and not foe.holding)
        b.hidden=true step(32)
        assert(mover.holding and not mover.target and a.order=="hold")
        b.hidden=false step(9)
        B.target(r,{mover},foe)
        assert(not mover.holding and mover.manual and mover.target==foe and a.combatMove==1)
        assert(B.hold(r)==1)
        assert(B.point(r,origin,{x=28,y=29,z=5,squad={mover}})==1)
        step(12)
        assert(mover.move and not mover.holding and not mover.target and a.combatMove==1)
        assert(B.hold(r)==1)
        assert(B.point(r,origin,{x=28,y=29,z=5,squad={mover},attackMove=true})==1)
        step(8)
        assert(not mover.holding and mover.advance and mover.target==foe and a.combatMove==1)
        clear()
        print("PASS selected Hold cancels an advance, defends only visible contacts and yields to attack and movement")
    end

    do
        units=field(3)
        mover,foe,ally=units[1],units[2],units[3]
        local near,far=actor(foe.handle),actor(ally.handle)
        near.hidden=true
        far.x,ally.pos.x=53,53
        local a=actor(mover.handle)
        a.maxShooting=96
        near.refuseRange=true
        r.automatic=true
        step(4)
        assert(mover.target==ally and a.maxShooting==96 and mover.fireRange==96)
        assert(not foe.fireRange and not r.cleaning and foe.target)
        assert(a.combatFlags[19]==false and a.combatFlags[28]==false and a.combatFlags[85]==false and a.combatFlags[96]==false)
        B.target(r,{mover},foe)
        step(4)
        assert(mover.manual and mover.target==foe)
        near.hidden=false
        foe.ride,ally.ride={},{}
        step(3)
        assert(not mover.target and a.order=="hold","boarding must end stale automatic or manual focus")
        foe.ride,ally.ride=nil,nil
        step(5)
        assert(mover.target and not mover.manual)
        clear()
        print("PASS prefer a visible target over hidden pursuit, preserve higher native range and suspend attacks on boarders")
    end

    do
        -- Feed observations to the real contact tracker. No mock result
        -- asserts weapon effectiveness, native movement or a causal hit.
        local guns=require("rts_loadout").guns
        for i,gun in guns do
            units=field(2)
            mover,foe=units[1],units[2]
            local a,b=actor(mover.handle),actor(foe.handle)
            mover.gun,mover.weapon,mover.contact=i,gun.hash,gun.contact
            a.gun,a.ammo=gun.hash,gun.ammo
            local start=#logs
            local function findTrace(token)
                local lines=0
                for j=start+1,#logs do
                    local key="[RTS Combat] #1 -> #2 "..gun.name.." "..token
                    if string.find(logs[j],key,1,true) then lines+=1 end
                end
                return lines
            end
            local range=({42,50,65,65,65,65})[i]
            b.x,foe.pos.x=a.x+range-1,a.x+range-1
            b.hidden=true
            r.automatic=true
            assert(B.point(r,origin,{x=28,y=29,z=5,squad={mover},attackMove=true})==1)
            step(8)
            assert(not mover.target and mover.move and not mover.fire)
            b.hidden=false step(8)
            local f=assert(mover.fire)
            assert(f.initial==range-1 and not f.first and not f.damage and f.gun==gun.name)
            assert(mover.target==foe and a.maxShooting==range+10 and findTrace("acquire los=true")==1)
            a.x+=2
            if i%2==0 then
                a.firing=true step(3) a.firing=false
                assert(f.first=="shot" and mover.shot and findTrace("shot")==1)
            else
                a.ammo=-1 step(3)
                assert(not f.first and not mover.spent)
                a.ammo=gun.ammo-2 step(3)
                assert(f.first=="ammo" and mover.spent and not mover.shot and not mover.reported and findTrace("ammo")==1)
            end
            b.hp=130 step(3)
            b.hp=120 step(3)
            assert(f.damage and findTrace("targetHP=")==1)
            a.order="interrupted" step(30)
            assert(mover.retries==1 and mover.fire==f and findTrace("retry")==1)
            local measured=false
            for j=start+1,#logs do
                if string.find(logs[j],"#1 -> #2 "..gun.name.." retry",1,true)
                    and string.find(logs[j],"closed=2.0 retries=1",1,true) then measured=true end
            end
            assert(measured,"loss of range or retries in contact trace")
            if i==3 then
                I.hold(mover)
                mover.gun,mover.weapon,mover.contact=1,guns[1].hash,guns[1].contact
                a.gun=mover.weapon
                B.target(r,{mover},foe)
                assert(mover.fireRange==52 and a.maxShooting==52 and mover.stockRange==25)
            end
            clear()
        end
        print("PASS six supported weapons, occluded and open Attack Move, first shot or ammo, HP loss, retry and separation traces")
    end

    do
        -- Reproduce the 90.4 m FRA standoff. Only the test changes native
        -- positions, combat readback, LOS, shots and damage independently.
        local gun=require("rts_loadout").guns[3]
        local function pair(both,initial,visible)
            local units=field(2)
            local u,v=units[1],units[2]
            local a,b=actor(u.handle),actor(v.handle)
            for _,p in units do
                local native=actor(p.handle)
                p.gun,p.weapon,p.contact=3,gun.hash,gun.contact
                native.gun,native.ammo,native.upright,native.hidden=gun.hash,gun.ammo,true,not visible
            end
            b.x,v.pos.x=a.x+(initial or 90.4),a.x+(initial or 90.4)
            v.holding=not both
            fake.loaded,fake.ground=true,5
            r.automatic=true
            step(3)
            assert(u.target==v and not u.manual and u.fire and not u.fire.first)
            return u,v,a,b
        end
        local function dropped(a,b,n)
            for _=1,n do
                if a.order=="attack" then a.order="dropped" end
                if b and b.order=="attack" then b.order="dropped" end
                step(1)
            end
        end
        local u,v,a,b=pair(true)
        local fa,fb=u.fire,v.fire
        local moves=fake.moves
        dropped(a,b,42)
        assert(fake.moves==moves and not fa.first and not fb.first)
        b.x+=5 -- The live pair drifted apart before the second retry.
        dropped(a,b,36)
        assert(a.order=="move" and b.order=="move" and fake.moves==moves+2)
        assert(a.goal.x==a.x+18 and math.abs(b.goal.x-b.x+18)<0.01 and not u.move and not v.move)
        assert(fa.approach and fb.approach and u.target==v and v.target==u)
        a.x,b.x=a.goal.x,b.goal.x
        step(10)
        assert(fa.steps==2 and fb.steps==2 and a.order=="move" and b.order=="move")
        a.x,b.x=a.x+2.45,b.x-2.45
        step(10)
        assert(a.order=="attack" and b.order=="attack" and not fa.approach and not fb.approach)
        assert(fa==u.fire and fb==v.fire and not fa.first and not fb.first and fa.initial==90.4)
        local line=#logs
        a.firing,b.ammo=true,gun.ammo-1
        step(4)
        b.hp=130 step(3)
        assert(fa.first=="shot" and fb.first=="ammo" and fa.damage and u.retries==2)
        local measured=false
        for j=line+1,#logs do
            if logs[j]:find("FRA shot",1,true) and logs[j]:find("initial=90.4 range=54.5 closed=35.9 retries=2",1,true) then
                measured=true
            end
        end
        assert(measured)
        clear()
        print("PASS dropped 90 m pursuits recover on both sides and retain first shot, ammo, HP, range and retries")

        -- At dusk both rifles reached 53-54 m, then dropped another
        -- task at 55.1 m. Two 1.6 m walks spent the old final attempts.
        u,v,a,b=pair(true)
        fa,fb=u.fire,v.fire
        local function separation(distance)
            b.x=a.x+distance
            u.pos.x,v.pos.x=a.x,b.x
        end
        step(118)
        separation(92.4)
        a.order,b.order="dropped","dropped"
        step(42)
        assert(fa.steps==1 and fb.steps==1 and u.retries==0 and v.retries==0)
        a.x=a.goal.x
        separation(59.7)
        step(8)
        assert(fa.steps==2 and fb.steps==1)
        a.x+=0.4
        separation(56)
        step(8)
        assert(fb.steps==2)
        separation(53.8)
        step(9)
        assert(fa.dryContact and fb.dryContact and u.retries==1 and v.retries==1)
        moves=fake.moves
        step(114)
        assert(a.order=="attack" and b.order=="attack" and fake.moves==moves)
        separation(55.1)
        a.order,b.order="dropped","dropped"
        step(30)
        local last=if fa.finalApproach then fa else fb
        local opposite=if last==fa then fb else fa
        assert(last.approach and last.steps==3 and opposite.steps==2 and not opposite.approach)
        assert(fake.moves==moves+1 and math.abs(math.abs(last.approach.point.x-last.approach.anchor.x)-11.6)<0.01)
        assert(not fa.first and not fb.first and not fa.damage and not fb.damage)
        separation(44.7)
        a.hidden,b.hidden=false,false
        step(9)
        assert(not last.approach and a.order=="attack" and b.order=="attack" and fake.moves==moves+1)
        a.firing,b.ammo=true,gun.ammo-1
        step(4)
        assert(fa.first=="shot" and fb.first=="ammo" and fa.initial==90.4 and fb.initial==90.4)
        clear()
        u,v,a,b=pair(false,54.5,true)
        moves=fake.moves
        a.firing=true step(5) a.firing=false
        dropped(a,nil,175)
        assert(u.fire.first=="shot" and u.contact==65 and not u.fire.steps and fake.moves==moves)
        clear()
        print("PASS dusk rifle retry uses one final approach to 44 m, avoids paired overshoot and keeps visible 54.5 m contact")

        u,v,a,b=pair(false,54.5,true)
        local originalFire=u.fire
        R.enqueue(r,2,{x=16,y=23,z=5}) step(10)
        local peer=r.units[3]
        local c=actor(peer.handle)
        c.x,c.y,c.hidden,peer.holding=b.x,b.y+3,false,true
        step(68)
        assert(u.target==v and u.fire==originalFire and u.retries==0,"give the first visible attempt time to aim")
        a.ammo-=1 step(4)
        assert(u.fire.spent and u.retries==0)
        step(78)
        assert(u.fire==originalFire and u.retries==0,"do not restart a recent burst")
        step(205)
        assert(u.fire==originalFire and u.target==v and u.retries>=1 and u.retries<=3)
        clear()
        print("PASS active visible rifle keeps an equal contact and allows aim time after each retry or burst")

        for _,case in {"pair","reloaded","shot","spent"} do
            u,v,a,b=pair(case=="pair",52)
            moves=fake.moves
            if case=="reloaded" then a.reloading=true
            elseif case=="shot" then a.firing=true
            elseif case=="spent" then a.ammo-=1 end
            step(36)
            a.reloading,a.firing=false,false
            dropped(a,if case=="pair" then b else nil,85)
            if case=="shot" or case=="spent" then
                assert(fake.moves==moves and not u.fire.approach)
            else
                assert(fake.moves==moves+1,case)
                local mover=if a.order=="move" then a else b
                mover.x+=if mover==a then 1 else -1
                step(7)
                assert(mover.order=="move","the close approach must not stop after one metre")
                mover.x=mover.goal.x step(8)
                assert(mover.order=="attack" and fake.moves==moves+1)
            end
            clear()
        end
        print("PASS one-sided recovery at 52 m distinguishes spent ammo and actual fire from a prior reload")

        u,v,a,b=pair(false,85)
        moves=fake.moves
        for i=1,140 do
            b.x=a.x+85+(if (i//23)%2==0 then 2 else 0)
            if i==120 then a.order="dropped" end
            step(1)
        end
        assert(fake.moves==moves+1 and u.fire.approach,"oscillation must not count as sustained closure")
        clear()
        print("PASS repeated movement around the same cover no longer starves dropped-task recovery")

        -- The native task can report active for a full 12 s and only
        -- drop on the next review. A brief drop still gets a retry first.
        for _,case in {"quiet","short","shot","ammo","closure","occupied"} do
            u,v,a,b=pair(false)
            local f=u.fire
            moves=fake.moves
            step(64)
            if case=="shot" then a.firing=true
            elseif case=="ammo" then a.ammo-=1
            elseif case=="closure" then a.x+=3 end
            step(4)
            a.firing=false
            step(if case=="short" then 4 else 50)
            assert(u.retries==0 and a.order=="attack" and fake.moves==moves and not f.approach)
            if case=="occupied" then fake.occupied=2 end
            a.order="dropped"
            step(23)
            fake.occupied=nil
            if case=="quiet" then
                assert(f.approach and f.approach.start-f.start>=10 and f.approach.start-f.start<15)
                assert(u.fire==f and u.retries==0 and a.order=="move" and fake.moves==moves+1)
            else
                assert(u.retries==1 and a.order=="attack" and fake.moves==moves and not f.approach,case)
                if case=="shot" or case=="ammo" then assert(f.first==case and r.now-f.last<10) end
                if case=="closure" then assert(r.now-f.progress<10) end
                if case=="occupied" then assert(f.steps==1) end
            end
            clear()
        end
        u,v,a,b=pair(false)
        step(118)
        local original=u.fire
        R.enqueue(r,2,{x=16,y=23,z=5}) step(10)
        local nextTarget=assert(r.units[3])
        local c=actor(nextTarget.handle)
        c.x,nextTarget.pos.x,c.hidden,nextTarget.holding=b.x,b.x,true,true
        b.hp=0 step(4)
        assert(u.target==nextTarget and u.fire~=original and u.fire.start-original.start>10)
        moves=fake.moves
        dropped(a,nil,42)
        assert(u.retries==1 and fake.moves==moves and not u.fire.approach)
        clear()
        print("PASS first drop after ten quiet seconds, shorter drops, recent fire, closure, hazards and fresh targets")

        u,v,a,b=pair(false)
        dropped(a,nil,78)
        assert(u.fire.approach and v.holding and b.order=="hold")
        a.x=a.goal.x step(7)
        assert(u.fire.steps==2 and a.order=="move" and a.goal.x==a.x+18)
        a.x,b.hidden=b.x-64,false
        step(9)
        assert(a.order=="attack" and u.target==v and v.holding and b.order=="hold")
        clear()
        print("PASS one mobile fighter can close a second leg while the defender holds, then react to fresh sight")

        u,v,a,b=pair(false,62.6)
        dropped(a,nil,78)
        local f=u.fire
        local leg=assert(f.approach)
        moves=fake.moves
        assert(math.abs(b.x-a.goal.x-53.5)<0.01 and u.contact==65)
        fake.noDraw=true step(15)
        assert(f.redraw and f.approach==leg and f.steps==1)
        fake.noDraw=nil step(6)
        assert(fake.moves==moves and f.approach==leg and not f.first)
        a.x=b.x-54.5
        step(8)
        assert(not f.approach and a.order=="attack" and f.steps==1 and f==u.fire)
        dropped(a,nil,110)
        assert(fake.moves==moves+1 and f.finalApproach and f.approach and math.abs(b.x-a.goal.x-43.5)<0.01)
        b.hidden=false step(8)
        assert(not f.approach and a.order=="attack","new sight interrupts the last walk even at 54.5 m")
        clear()
        u,v,a,b=pair(false,60.4)
        dropped(a,nil,78)
        assert(u.fire.approach)
        moves=fake.moves
        a.firing=true step(35)
        assert(u.fire.first=="shot" and not u.fire.approach and fake.moves==moves)
        clear()
        print("PASS quiet rifles close from 60 m, redraw keeps the route and actual shooting supersedes it")

        u,v,a,b=pair(false)
        moves=fake.moves
        step(110)
        assert(a.order=="attack" and fake.moves==moves,"active combat")
        for _=1,85 do b.x-=0.2 dropped(a,nil,1) end
        assert(fake.moves==moves,"native closure")
        for _,flag in {"reloading","firing","ragdoll","entering","down"} do
            a[flag]=true
            dropped(a,nil,96)
            a[flag]=nil
            assert(fake.moves==moves,flag)
        end
        a.inside=string.rep("V",16)
        dropped(a,nil,90)
        assert(fake.moves==moves,"conflicting vehicle read")
        a.inside=nil
        B.target(r,{u},v)
        dropped(a,nil,120)
        assert(u.manual and fake.moves==moves)
        clear()
        print("PASS no automatic walk for active combat, native closure, bursts, reload, injury, transition or manual focus")

        u,v,a,b=pair(false)
        moves=fake.moves
        fake.loaded=false dropped(a,nil,78)
        fake.loaded,fake.occupied=true,2 dropped(a,nil,48)
        fake.occupied,fake.nz=nil,0.4 dropped(a,nil,58)
        fake.nz=nil dropped(a,nil,160)
        assert(fake.moves==moves and u.fire.steps==3 and not u.fire.approach)
        clear()
        u,v,a,b=pair(false)
        fake.route=2
        dropped(a,nil,78)
        assert(u.fire.approach)
        step(18)
        assert(not u.fire.approach and a.order=="attack")
        fake.route=nil
        dropped(a,nil,360)
        assert(fake.moves==moves+3 and not u.fire.approach,"blocked or stationary walks must end")
        clear()
        print("PASS unloaded, occupied, steep, blocked and stalled approaches stay within the per-contact budget")

        for _,order in {"focus","hold","move","attackMove","board","truce"} do
            u,v,a,b=pair(false)
            dropped(a,nil,78)
            assert(u.fire.approach)
            if order=="focus" then B.target(r,{u},v)
            elseif order=="hold" then B.roster(r,u) assert(B.hold(r)==1)
            elseif order=="board" then v.ride={}
            elseif order=="truce" then assert(F.set(r,1,2,3)) r.policyChanged=true
            else assert(B.point(r,origin,{x=20,y=21,z=5,squad={u},attackMove=order=="attackMove"})==1) end
            moves=fake.moves
            step(1)
            local attacks=fake.attacks
            local moving=order=="move" or order=="attackMove"
            step(if moving then 40 else 120)
            assert(fake.moves==moves and fake.attacks==attacks and not (u.fire and u.fire.approach),order)
            if order=="focus" then assert(u.manual and a.order=="attack")
            elseif moving then assert(a.order=="move" and u.move and a.goal.x==20)
            else assert(a.order=="hold" and not u.target) end
            v.ride=nil
            clear()
        end
        fake.loaded,fake.ground=nil,nil
        print("PASS focus, Hold, new movement, boarding and diplomacy cancel pursuit without a stale re-engagement")
    end

    -- Profile the automatic path separately from the legacy B session.
    -- Half the actors shoot continuously, the rest need a dry-fire review.
    r=R.new()
    r.automatic,r.staging=true,true
    fake.loaded=true
    for i=0,39 do
        for side=1,2 do
            R.enqueue(r,side,{x=10+(if side==1 then -1 else 1)*(7+math.floor(i/8)*2.5),
                y=11+(i%8)*2.5,z=5})
        end
    end
    step(850)
    assert(#r.units==80 and not r.fighting)
    for i,u in r.units do actor(u.handle).firing=i%2==1 end
    r.staging=nil
    step(15)
    local measured=fake.unitsCalls
    local assignments=fake.attacks
    for _=1,600 do R.tick(r,origin,1/60) B.tick(r,nil,false) end
    local mean=(fake.unitsCalls-measured)/600
    local changes=fake.attacks-assignments
    print(string.format("INFO automatic 40v40 mixed firing and idle actors %.2f calls/tick, %d task changes over 10s",mean,changes))
    assert(not unexpected and mean<65 and changes>0 and changes<=80)
    for i,u in r.units do
        assert(u.target and u.target.side~=u.side)
        assert(not u.fire.gun,"dense battle should not run per-contact traces")
        if i%2==1 then assert(u.shot and (u.retries or 0)==0) end
    end
    clear()
    fake.loaded=nil
    print("PASS automatic 40v40 honours firing and bounds the idle combat task rate")
end
