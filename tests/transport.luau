-- Explicit seat observations and fixed coordinates, no synthetic pathfinder.
local R=require("rts_roster")
local M=require("rts_transport")
local origin={x=10,y=20,z=5}
local spawn={x=21,y=20,z=5}
local goal={x=27,y=22,z=5}
local r=R.new()
local function step(n)
    for _=1,n do
        R.tick(r,origin,0.1)
        if not r.cleaning then M.tick(r,origin,R.note) end
    end
    assert(not unexpected and fake.sets==0)
end
local function empty()
    assert(not r.cleaning and not R.busy(r) and #r.units==0 and #r.vehicles==0,r.status)
    assert(not next(fake.requests) and not next(fake.models) and not next(fake.actors))
    assert(not next(fake.groups) and fake.issued==fake.releases)
end
local function create(key)
    R.enqueue(r,key,spawn)
    step(10)
    local v=assert(r.vehicles[1],r.status)
    local a=actor(v.handle)
    assert(v.side==key-2 and a.vehicle and a.owned and a.mission)
    return v,a
end
local function soldier(side,x,y)
    R.enqueue(r,side,{x=x,y=y,z=5})
    step(10)
    local u=assert(r.units[#r.units],r.status)
    local a=actor(u.handle)
    assert(u.ready and u.side==side)
    u.pos={x=a.x,y=a.y,z=a.z}
    return u
end
local function enter(u,v)
    local a=actor(u.handle)
    local row=assert(a.boarding,"missing enter task")
    local car=actor(v.handle)
    assert(row.handle==v.handle and not car.seats[row.seat])
    car.seats[row.seat]=u.handle
    a.seated,a.inside,a.seat=true,v.handle,row.seat
    a.boarding=nil
    a.x,a.y,a.z=car.x,car.y,car.z
end
local function leave(u)
    local a=actor(u.handle)
    assert(a.leaving and a.seated,"missing leave task")
    local car=actor(a.inside)
    assert(car.seats[a.seat]==u.handle)
    car.seats[a.seat]=nil
    a.seated,a.inside,a.seat,a.leaving=false,nil,nil,nil
    a.x,a.y=car.x+3,car.y
end
local function rejectedEdit(v)
    local writes,profile=fake.engineWrites,v.cautious
    assert(M.configure(r,v,not v.engine,not profile,R.note)==false)
    assert(fake.engineWrites==writes and v.cautious==profile and not unexpected)
end

fake.ground=5
local issued=fake.issued
for kind=1,3 do
    fake.occupied=kind
    R.enqueue(r,3,spawn) step(6)
    assert(fake.issued==issued,"occupied spawn dispatched")
    fake.occupied=nil
    R.reset(r) step(3) empty()
end
fake.loading=true
R.enqueue(r,4,spawn) step(4)
assert(fake.issued==issued and next(fake.models))
fake.loading,fake.pending=false,true
step(5) assert(next(fake.requests))
R.reset(r) step(4)
assert(r.cleaning and next(fake.requests) and not next(fake.actors))
fake.pending=false step(8) empty()
print("PASS blocked transport placement, delayed model and late tracked van on reset")

local v,car=create(3)
local squad={}
for i=1,6 do table.insert(squad,soldier(1,15+(i-1)%3*2.5,12+math.floor((i-1)/3)*2.5)) end
local enemy=soldier(2,12,15)
local n=fake.enters
M.board(r,v,{enemy},R.note) step(2)
assert(not enemy.ride and fake.enters==n,"opposing faction entered")
M.board(r,v,squad,R.note) step(4)
assert(fake.enters==n+6,r.status)
rejectedEdit(v)
for i,u in squad do
    local a=actor(u.handle)
    assert(u.ride.phase=="boarding" and a.boarding and a.boarding.seat==i-2 and not a.seated)
end
local driven=fake.drives
for i=2,6 do enter(squad[i],v) end
step(4)
M.drive(r,v,goal,R.note)
assert(fake.drives==driven and v.pending,"driver reservation treated as occupied")
rejectedEdit(v)
-- A stranger entering during the last boarding animation must invalidate
-- both a previously queued command and subsequent explicit commands.
car.seats[6]=string.rep("F",16)
enter(squad[1],v) step(5)
assert(not v.pending and fake.drives==driven,"queued order ignored a foreign occupant")
for i,u in squad do assert(u.ride.phase=="aboard" and car.seats[i-2]==u.handle) end
assert(v.aboard==6)
car.seats[6]=string.rep("F",16)
rejectedEdit(v)
M.drive(r,v,goal,R.note)
assert(fake.drives==driven,"drove with a foreign passenger")
car.seats[6]=nil
M.drive(r,v,goal,R.note) step(2)
assert(fake.drives==driven+1 and car.engine and car.goal.x==goal.x and car.goal.y==goal.y,r.status)
assert(v.engine and car.goal.speed==5)
rejectedEdit(v)
car.x,car.y,car.speed=goal.x,goal.y,5
step(4)
assert(not v.trip and car.braking,"driver did not brake near destination")
local exits=fake.exits
M.unload(r,v,R.note) step(5)
assert(fake.exits==exits,"unloaded moving vehicle")
car.speed=0 step(4)
assert(fake.exits==exits+6)
rejectedEdit(v)
for _,u in squad do assert(u.ride.phase=="leaving","unload accepted before exit") leave(u) end
step(6)
for _,u in squad do assert(not u.ride,"confirmed exit still reserved") end
assert(not next(car.seats))
R.reset(r) step(10) empty()
print("PASS six assigned seats, same-side guard, confirmed driver, drive destination and delayed exit")

v,car=create(4)
local before=fake.deleted
local foreign=string.rep("F",16)
car.seats[6]=foreign -- outside our five passenger slots but inside engine capacity
R.reset(r) step(20)
assert(r.cleaning and car.seats[6]==foreign and fake.actors[v.handle]==car and fake.deleted==before)
car.seats[6]=nil
for _,key in {"owned","mission"} do
    car[key]=false
    R.reset(r) step(20)
    assert(r.cleaning and fake.actors[v.handle]==car and fake.deleted==before and car[key]==false)
    car[key]=true
end
R.reset(r) step(10) empty()
print("PASS foreign back-seat occupant and lost mission ownership block van deletion until retry")

v,car=create(3)
local driver=soldier(1,15,18)
M.board(r,v,{driver},R.note) step(270)
assert(not driver.ride and not next(v.seats),"timed-out reservation was not released")
M.board(r,v,{driver},R.note) step(4)
enter(driver,v) step(5)
R.reset(r) step(3)
assert(r.cleaning and car.seats[-1]==driver.handle and fake.actors[v.handle]==car)
leave(driver) step(15) empty()
print("PASS reservation timeout, reboarding and reset waiting for owned driver exit")

v,car=create(3)
driver=soldier(1,15,18)
M.board(r,v,{driver},R.note) enter(driver,v) step(4)
M.drive(r,v,goal,R.note) step(4)
assert(v.trip)
car.x,car.y,car.speed=11,18,4
step(5)
assert(car.braking and not v.trip and v.unload and not actor(driver.handle).leaving)
car.speed=0 step(5)
leave(driver) step(6)
assert(not driver.ride and not v.unload and not v.trip)
R.reset(r) step(10) empty()
print("PASS driving detour brakes early and waits for a stopped vehicle before unloading")

local B=require("rts_battle")
v,car=create(3)
driver=soldier(1,15,18)
local passenger=soldier(1,16,15)
M.board(r,v,{driver,passenger},R.note)
M.project(v,function(p) return 0.5+(p.x-21)*0.02,0.5-(p.y-20)*0.02 end)
local evt={u=0.4,v=0.4,x0=0.6,y0=0.6,w=1920,h=1080,screen={},vehicles={v.box},drag=true}
assert(B.select(r,evt)==v and #B.squad(r)==2 and M.selected(v))
local long={x=132.5,y=20,z=5,squad=B.squad(r)}
B.point(r,origin,long)
assert(not v.pending and not v.trip,"accepted a distant order without streamed terrain")
fake.loaded=true
B.point(r,origin,long)
assert(v.pending and not v.trip)
local deliveries=fake.drives
enter(driver,v) step(5) assert(fake.drives==deliveries)
enter(passenger,v) step(5)
assert(v.trip and not v.pending and fake.drives==deliveries+1 and car.goal.x==132.5)
assert(car.goal.speed==10,"normal long drive speed changed")
-- A moving van can cross the former radius, and slow long drives can
-- exceed the former fixed time limit while making progress.
for i=1,28 do car.x+=3.7 step(10) end
assert(v.trip and not v.unload)
car.x=132.4 step(5) assert(car.braking and not v.trip)
evt.drag=false evt.u,evt.v=0.5,0.548
assert(B.select(r,evt)==v and #B.squad(r)==2,"missed a click on the van body")
B.roster(r,nil)
assert(#B.squad(r)==0 and not M.selected(v))
B.roster(r,v) assert(#B.squad(r)==2 and M.selected(v))
M.unload(r,v,R.note) step(6)
leave(driver) leave(passenger) step(5)
R.reset(r) step(10) empty()
print("PASS loaded van selection, reserved crew, queued drive and distant orders")

v,car=create(3)
assert(v.engine==false and v.engineKnown and v.cautious==false)
rejectedEdit(table.clone(v)) -- a matching handle does not establish roster membership
for _,change in {{"owned",false},{"mission",false},{"model","other"},{"speed",0.25},{"speed",0/0},
    {"hp",0},{"capacity",3}} do
    local k=change[1]
    local prior=car[k]
    car[k]=change[2] rejectedEdit(v) car[k]=prior
end
fake.busySeat=6 rejectedEdit(v) fake.busySeat=nil
fault="VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING" rejectedEdit(v) fault=""
assert(not v.engineKnown)
car.engine=true step(4)
assert(v.engineKnown and v.engine,"engine cache missed an external change")
fake.ignoreEngine=true
assert(not M.configure(r,v,false,true,R.note) and v.engine and not v.cautious)
fake.ignoreEngine=nil
assert(M.configure(r,v,false,nil,R.note) and not car.engine and not v.engine)
local writes=fake.engineWrites
assert(M.configure(r,v,nil,true,R.note) and v.cautious and fake.engineWrites==writes)
assert(M.configure(r,v,false,true,R.note) and fake.engineWrites==writes)
assert(M.configure(r,v,true,false,R.note) and car.engine and v.engine and not v.cautious)
R.reset(r) rejectedEdit(v) step(8) empty()
print("PASS van engine readback, missed writes, stationary guard, reserved seats and stale edit rejection")

v,car=create(4)
driver=soldier(2,15,18)
M.board(r,v,{driver},R.note) enter(driver,v) step(5)
car.seats[-1]=nil rejectedEdit(v) car.seats[-1]=driver.handle
actor(driver.handle).owned=false rejectedEdit(v) actor(driver.handle).owned=true
assert(M.configure(r,v,true,true,R.note) and v.engine and v.cautious)
assert(M.drive(r,v,goal,R.note) and car.goal.speed==3)
car.x,car.y=goal.x,goal.y step(5)
assert(M.drive(r,v,long,R.note) and car.goal.speed==6)
car.x,car.y=long.x,long.y step(5)
assert(M.configure(r,v,nil,false,R.note))
assert(M.drive(r,v,goal,R.note) and car.goal.speed==10)
M.unload(r,v,R.note) step(4)
leave(driver) step(5)
R.reset(r) step(10) empty()
fake.ground,fake.loaded=nil,nil
print("PASS owned driver verification and cautious short and long orders with normal profile restoration")

do
    fake.ground=5
    local h=string.rep("C",16)
    local function parked()
        local a={vehicle=true,street=true,x=21,y=20,z=5,model=fake.streetModel,hp=800,
            seats={},capacity=3,owned=false,mission=false,story=false,scripted=false,speed=0,engine=false,
            lock=1,drivable=true,parked=true,free=true}
        fake.actors[h]=a
        return a
    end
    local function untouched(a)
        assert(fake.actors[h]==a and not a.owned and not a.mission and not a.braking and not a.engine)
        assert(not unexpected and fake.sets==0)
    end
    local function cleared(a)
        untouched(a)
        fake.actors[h]=nil
        empty()
    end
    local d,p=soldier(1,15,18),soldier(1,15,15)
    local other=soldier(2,12,15)
    local street=parked()
    local function refuse(group,point)
        local starts,changes=fake.enters,fake.writes
        assert(not M.borrow(r,group or {d},point or spawn,R.note))
        assert(#r.vehicles==0 and fake.enters==starts and fake.writes==changes and fake.sets==0 and not unexpected)
    end
    refuse({}) refuse({d,d}) refuse({d,other}) refuse({table.clone(d)})
    refuse(nil,{x=12,y=12,z=5})
    fake.occupied=2 refuse() fake.occupied=nil
    for _,change in {{"mission",true},{"owned",true},{"story",true},{"scripted",true},{"parked",false},{"free",false},
        {"lock",0},{"lock",2},{"speed",0.3},{"speed",0/0},{"hp",0},{"engine",true},{"capacity",0},
        {"capacity",16},{"z",8},{"drivable",false},{"model",M.model},{"vehicle",false},{"free"}} do
        local key=change[1]
        local saved=street[key]
        street[key]=change[2] refuse() street[key]=saved
    end
    for _,where in {-1,2} do street.seats[where]=foreign refuse() street.seats[where]=nil end
    fake.busySeat=1 refuse() fake.busySeat=nil
    fake.lastCar=h refuse() fake.lastCar="bad" refuse() fake.lastCar=nil
    local foot=actor(d.handle)
    foot.player=true refuse() foot.player=nil
    foot.owned=false refuse() foot.owned=true
    foot.seated=true refuse() foot.seated=false
    foot.inside=h refuse() foot.inside=nil
    r.fighting=true refuse() r.fighting=false
    for _,query in {"MISC::_GET_ENTITY_FROM_ITEM","ENTITY::_GET_ENTITIES_NEAR_POINT",
        "VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING","VEHICLE::_IS_VEHICLE_TREATED_AS_MISSION",
        "VEHICLE::GET_PED_IN_VEHICLE_SEAT","PLAYER::GET_PLAYERS_LAST_VEHICLE"} do
        fault=query refuse() fault=""
    end
    untouched(street)
    print("PASS explicit car query, ambiguity, lock, player, mission, occupancy, unknown reads and roster guards")

    local borrowed=assert(M.borrow(r,{d,p},spawn,R.note),r.status)
    assert(borrowed.borrowed and not borrowed.claimed and borrowed.ready and borrowed.handle==h)
    assert(d.ride.seat==-1 and p.ride.seat==0 and #r.vehicles==1)
    assert(not M.borrow(r,{other},spawn,R.note))
    assert(not M.board(r,borrowed,{other},R.note))
    rejectedEdit(borrowed)
    local orders=fake.drives
    M.drive(r,borrowed,goal,R.note)
    assert(borrowed.pending and fake.drives==orders)
    enter(d,borrowed) enter(p,borrowed)
    street.parked,street.free=false,false
    step(4)
    assert(borrowed.trip and fake.drives==orders+1 and street.goal.x==goal.x)
    assert(not M.drive(r,table.clone(borrowed),goal,R.note))
    street.seats[2]=foreign
    assert(not M.drive(r,borrowed,goal,R.note))
    street.seats[2]=nil
    fake.lastCar=h
    assert(not M.drive(r,borrowed,goal,R.note))
    fake.lastCar=nil
    foot.owned=false
    assert(not M.drive(r,borrowed,goal,R.note))
    foot.owned=true
    assert(fake.drives==orders+1)
    street.speed=2
    M.unload(r,borrowed,R.note)
    assert(foot.stopped and not foot.leaving and not street.braking)
    street.speed=0 step(4)
    leave(p) leave(d) step(5)
    assert(not d.ride and not p.ride and #r.vehicles==0 and not borrowed.ready)
    assert(not M.drive(r,borrowed,goal,R.note))
    R.reset(r) step(8) cleared(street)
    print("PASS borrowed car driver and seat checks, queued route, measured unload and no vehicle writes")

    d=soldier(1,15,18)
    street=parked()
    borrowed=assert(M.borrow(r,{d},spawn,R.note))
    street.seats[-1]=foreign
    step(5)
    assert(not d.ride and not actor(d.handle).boarding and street.seats[-1]==foreign and #r.vehicles==0)
    street.seats[-1]=nil
    borrowed=assert(M.borrow(r,{d},spawn,R.note))
    street.mission=true step(5)
    assert(not d.ride and not actor(d.handle).boarding and #r.vehicles==0 and street.mission)
    street.mission=false
    borrowed=assert(M.borrow(r,{d},spawn,R.note))
    R.reset(r) step(8) cleared(street)
    d=soldier(1,15,18)
    street=parked()
    borrowed=assert(M.borrow(r,{d},spawn,R.note))
    enter(d,borrowed) step(4)
    street.seats[1]=foreign
    R.reset(r) step(3)
    assert(r.cleaning and actor(d.handle).leaving and street.seats[1]==foreign)
    leave(d) step(8)
    assert(street.seats[1]==foreign)
    cleared(street)
    fake.streetQuery,fake.ground=nil,nil
    print("PASS foreign entrant, mission change, interrupted boarding and borrowed car reset leave ambient actors intact")
end
