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
for i,u in squad do
    local a=actor(u.handle)
    assert(u.ride.phase=="boarding" and a.boarding and a.boarding.seat==i-2 and not a.seated)
end
local driven=fake.drives
for i=2,6 do enter(squad[i],v) end
step(4)
M.drive(r,v,goal,R.note)
assert(fake.drives==driven and v.pending,"driver reservation treated as occupied")
-- A stranger entering during the last boarding animation must invalidate
-- both a previously queued command and subsequent explicit commands.
car.seats[6]=string.rep("F",16)
enter(squad[1],v) step(5)
assert(not v.pending and fake.drives==driven,"queued order ignored a foreign occupant")
for i,u in squad do assert(u.ride.phase=="aboard" and car.seats[i-2]==u.handle) end
assert(v.aboard==6)
car.seats[6]=string.rep("F",16)
M.drive(r,v,goal,R.note)
assert(fake.drives==driven,"drove with a foreign passenger")
car.seats[6]=nil
M.drive(r,v,goal,R.note) step(2)
assert(fake.drives==driven+1 and car.engine and car.goal.x==goal.x and car.goal.y==goal.y,r.status)
car.x,car.y,car.speed=goal.x,goal.y,5
step(4)
assert(not v.trip and car.braking,"driver did not brake near destination")
local exits=fake.exits
M.unload(r,v,R.note) step(5)
assert(fake.exits==exits,"unloaded moving vehicle")
car.speed=0 step(4)
assert(fake.exits==exits+6)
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
fake.ground,fake.loaded=nil,nil
print("PASS loaded van selection, reserved crew, queued drive and distant orders")
