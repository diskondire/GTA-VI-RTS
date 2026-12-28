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
do
    local Crew=require("crew_plan")
    local one,first=create(3)
    R.enqueue(r,3,{x=-1,y=20,z=5}) step(10)
    local two=assert(r.vehicles[2])
    local vans={one,two}
    local units={}
    for i=1,13 do
        local u=soldier(1,i*2-4,10)
        u.selected,u.team=true,if i<7 then 1 else 2
        table.insert(units,u)
    end
    local calls=fake.unitsCalls
    local plan=assert(Crew.plan(r,vans,units))
    local a,b=plan.cars[1].crew,plan.cars[2].crew
    assert(#a==6 and #b==6 and #plan.overflow==1 and Crew.current(r,plan))
    assert(a[1]==units[12] and b[1]==units[1],"driver tie should use the serial")
    local seen={}
    for _,car in plan.cars do
        for _,u in car.crew do
            assert(not seen[u] and not u.ride and u.team==car.crew[1].team)
            seen[u]=true
        end
    end
    assert(not seen[plan.overflow[1]] and not plan.overflow[1].ride)
    assert(not Crew.plan(r,{one,one},units) and not Crew.plan(r,vans,{units[1]}))
    assert(not Crew.plan(r,vans,{units[1],units[1]}))
    for _,pair in {{one,"model","unknown"},{two,"borrowed",true},{two,"trip",{}},{one,"capacity",3},
        {plan.overflow,1,a[1]},{two,"handle",one.handle},{one,"pos",{}},{one,"claimed",false},{a[1],"side",2},{b[1],"selected",false},
        {units[9],"ride",{}},{a[3],"id",500},{b[2],"team",3},{units[6],"vehicleWait",r.now},
        {a[4],"order",{kind="Seek"}},{r,"staging",true},{r,"cleaning",true}} do
        local obj,key,value=table.unpack(pair)
        local prior=obj[key]
        obj[key]=value
        assert(not Crew.current(r,plan),key)
        obj[key]=prior
    end
    assert(Crew.current(r,plan) and fake.unitsCalls==calls)
    for n=1,15 do
        one.capacity=n
        local small=Crew.plan(r,{one},units)
        assert(#small.cars[1].crew==math.min(n+1,6) and #small.overflow==13-math.min(n+1,6))
    end
    one.capacity=plan.cars[1].capacity
    print("PASS P3 crew proposals check driver priority, squad cohesion, capacity, duplicate references, stale ownership and overflow without native calls")

    -- An occupied extra seat and a changed native owner each veto boarding
    -- independently of a matching cached proposal.
    local before=fake.enters
    first.seats[6]=string.rep("F",16)
    assert(Crew.current(r,plan) and not M.board(r,one,a,R.note) and fake.enters==before)
    first.seats[6]=nil first.owned=false
    assert(not M.board(r,one,a,R.note) and fake.enters==before)
    first.owned=true
    local second=actor(two.handle)
    for _,case in {"ownership","speed","backseat","busy","warp","foot","dead","model"} do
        local passenger=actor(b[4].handle)
        if case=="ownership" then second.owned=false
        elseif case=="speed" then second.speed=0.3
        elseif case=="backseat" then second.seats[6]=string.rep("F",16)
        elseif case=="busy" then fake.busySeat=-1
        elseif case=="warp" then second.warpSeat=3
        elseif case=="foot" then passenger.entering=true
        elseif case=="dead" then passenger.hp=0
        else second.model="unknown" end
        local writes=fake.writes
        assert(not Crew.dispatch(r,plan,R.note) and fake.enters==before and fake.writes==writes,case)
        second.owned,second.speed,second.seats[6],fake.busySeat=true,0,nil,nil
        second.warpSeat,passenger.entering,passenger.hp,second.model=nil,nil,150,two.model
    end
    local original=M.board
    M.board=function(field,van,squad,note)
        local result=original(field,van,squad,note)
        second.speed=1
        return result
    end
    assert(not Crew.dispatch(r,plan,R.note) and fake.enters==before+6)
    M.board=original
    second.speed=0 step(7)
    assert(not next(one.seats) and not next(two.seats))
    before=fake.enters
    plan=assert(Crew.plan(r,vans,units))
    local batch=assert(Crew.dispatch(r,plan,R.note))
    assert(Crew.status(r,batch)=="boarding" and not Crew.current(r,plan))
    print("PASS P3 fleet preflight rejects changed second vehicle before the first write and drains a mid-dispatch refusal")
    assert(fake.enters==before+12 and not M.verifiedCrew(r,one) and not M.verifiedCrew(r,two))
    for _,car in plan.cars do
        for _,u in car.crew do enter(u,car.vehicle) end
    end
    step(8)
    assert(M.verifiedCrew(r,one) and M.verifiedCrew(r,two))
    assert(not plan.overflow[1].ride and plan.overflow[1].team==2)
    assert(Crew.status(r,batch)=="ready")
    local rider=a[2]
    local seat=rider.ride.seat
    one.seats[seat]=nil
    assert(Crew.status(r,batch)=="changed")
    one.seats[seat]=rider
    local ride=a[1].ride
    a[1].ride=table.clone(ride)
    assert(Crew.status(r,batch)=="changed")
    local exits=fake.exits
    assert(not Crew.cancel(r,batch,R.note) and not one.unload and two.unload)
    assert(fake.exits==exits+6 and not Crew.cancel(r,batch,R.note))
    a[1].ride=ride
    M.unload(r,one,R.note)
    step(6)
    for _,u in units do if u.ride then leave(u) end end
    step(8)
    R.reset(r) step(10) empty()
    assert(not Crew.current(r,plan))
    r=R.new()
    print("PASS P3 two mocked shuttles use the transport controller to refuse invalid occupancy and ownership, wait for all 12 confirmations, unload and drain")
end

do
    local van,body=create(3)
    local a,b=soldier(1,15,18),soldier(1,15,14)
    local n,w=fake.enters,fake.writes
    fake.busySeat=-1
    assert(not M.board(r,van,{a,b},R.note) and not a.ride and not b.ride)
    assert(fake.enters==n and fake.writes==w and not next(van.seats))
    fake.busySeat=nil body.warpSeat=0
    assert(M.board(r,van,{a,b},R.note) and a.ride.seat==-1 and b.ride.seat==1)
    assert(M.stop(r,van)) step(6)
    assert(not next(van.seats) and not a.ride and not b.ride)
    R.reset(r) step(5) empty()
    print("PASS P3 busy driver blocks every boarding write and new shuttle reservations skip warp-only seats")
end

-- PASSENGER TESTS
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
assert(v.engine and car.goal.speed==5 and car.goal.flags==0x00184183)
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

do
    local van,body=create(3)
    local a,b=soldier(1,15,18),soldier(1,15,15)
    assert(M.board(r,van,{a,b},R.note))
    enter(a,van) enter(b,van) step(4)
    local count,deleted=fake.exits,fake.deleted
    local function stalled(expected)
        step(230)
        assert(r.cleaning and r.attempts==5 and fake.exits==count+expected and fake.deleted==deleted)
        assert(#r.units==2 and r.vehicles[1]==van and a.ride and b.ride)
    end
    R.reset(r) stalled(6)
    R.reset(r) stalled(6) -- automatic cleanup cannot restart the tasks
    body.seats[-1]=foreign
    actor(b.handle).hp=0
    R.reset(r,true) stalled(6)
    body.seats[-1]=a.handle
    actor(b.handle).hp=100
    actor(a.handle).owned=false
    actor(b.handle).seated=false -- conflicting seat and occupancy results
    R.reset(r,true) stalled(6)
    actor(a.handle).owned=true
    actor(b.handle).seated=true
    body.speed=3
    R.reset(r,true) step(6)
    assert(fake.exits==count+6 and fake.deleted==deleted)
    body.speed=0
    stalled(8) -- one extra normal exit per verified rider, no automatic loop
    R.reset(r,true) step(5)
    assert(fake.exits==count+10 and fake.deleted==deleted)
    leave(a) leave(b) step(12) empty()
    print("PASS exhausted exits require manual retry and verified live riders in stopped seats")
end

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

do
    local van,body=create(3)
    local a=soldier(1,15,18)
    local nextStop={x=38,y=22,z=5,append=true}
    local previous=fake.loaded
    fake.loaded=true
    local trips=fake.drives
    assert(M.board(r,van,{a},R.note))
    M.drive(r,van,goal,R.note)
    assert(van.pending and M.drive(r,van,nextStop,R.note))
    local queued=van.pending
    assert(not M.drive(r,van,spawn,R.note) and van.pending==queued and M.routeLabel(van)=="Drive +1")
    assert(not M.drive(r,van,nextStop,R.note) and M.routeLabel(van)=="Drive +1")
    enter(a,van) step(5)
    assert(fake.drives==trips+1 and van.trip and M.routeLabel(van)=="Drive +1")
    assert(not M.drive(r,van,spawn,R.note) and M.routeLabel(van)=="Drive +1")
    body.x,body.y,body.speed=goal.x,goal.y,4
    step(6)
    assert(van.stopping and not van.trip and fake.drives==trips+1)
    assert(M.drive(r,van,{x=47,y=22,z=5,append=true},R.note))
    assert(M.routeLabel(van)=="Drive +2")
    body.speed=0 step(7)
    assert(van.trip and van.trip.goal.x==38 and M.routeLabel(van)=="Drive +1" and fake.drives==trips+2)
    assert(M.stop(r,van)) step(8)
    assert(not van.trip and not van.pending and not M.routeLabel(van) and fake.drives==trips+2)
    assert(M.drive(r,van,nextStop,R.note))
    for i=1,7 do assert(M.drive(r,van,{x=38+5*i,y=22,z=5,append=true},R.note)) end
    assert(not M.drive(r,van,{x=80,y=22,z=5,append=true},R.note) and M.routeLabel(van)=="Drive +7")
    assert(M.drive(r,van,{x=50,y=20,z=5},R.note) and M.routeLabel(van)=="Drive")
    assert(M.drive(r,van,nextStop,R.note))
    body.seats[6]=foreign
    assert(not M.drive(r,van,{x=63,y=22,z=5,append=true},R.note))
    step(6)
    assert(not van.trip and not van.pending and van.unload and fake.drives==trips+4)
    leave(a) step(5)
    body.seats[6]=nil
    R.reset(r) step(8) empty()
    fake.loaded=previous
    print("PASS queued drives survive boarding and braking, require a measured stop and expire on Stop, replacement or a changed crew")
end

do
    local van,body=create(3)
    local a,b=soldier(1,15,18),soldier(1,12,20)
    local previous,trips=fake.loaded,fake.drives
    fake.loaded=true
    assert(M.board(r,van,{a},R.note))
    enter(a,van) step(5)
    assert(M.drive(r,van,goal,R.note))
    assert(M.drive(r,van,{x=58,y=22,z=5,append=true},R.note))
    body.x,body.y,body.speed=goal.x,goal.y,4
    step(6)
    body.speed=0
    fake.loaded=false
    step(7)
    local waiting=assert(van.pending)
    assert(waiting.continuation and not M.board(r,van,{b},R.note))
    assert(not b.ride and not actor(b.handle).boarding and van.pending==waiting and fake.drives==trips+1)
    fake.loaded=true step(5)
    assert(van.trip and van.trip.goal.x==58 and fake.drives==trips+2 and not b.ride)
    M.unload(r,van,R.note) step(6)
    leave(a) step(5)
    R.reset(r) step(10) empty()
    fake.loaded=previous
    print("PASS a road collision wait between waypoints never admits a new crew member")
end

do
    local van,body=create(3)
    local a,b=soldier(1,15,18),soldier(1,16,15)
    local rider=actor(b.handle)
    assert(M.board(r,van,{a,b},R.note))
    local trips=fake.drives
    M.drive(r,van,goal,R.note)
    rider.entering=true
    assert(van.pending and M.stop(r,van))
    step(5)
    assert(not van.pending and not a.ride and b.ride and rider.boarding and fake.drives==trips)
    rider.entering=false step(5)
    assert(not b.ride and not rider.boarding and not van.unload)
    print("PASS Stop cancels a queued drive and preserves an unresolved boarding animation until safe footing")

    assert(M.board(r,van,{a,b},R.note))
    enter(a,van) enter(b,van) step(5)
    assert(M.drive(r,van,goal,R.note))
    body.speed=3
    local commanded=actor(a.handle)
    body.seats[6]=foreign
    assert(not M.stop(r,van) and van.trip and not body.braking and not commanded.stopped)
    body.seats[6]=nil
    body.owned=false
    assert(not M.stop(r,van) and van.trip)
    body.owned=true
    rider.owned=false
    assert(not M.stop(r,van) and van.trip)
    rider.owned=true
    assert(not M.stop(r,table.clone(van)))
    assert(M.stop(r,van) and M.stop(r,van))
    step(5)
    assert(not van.trip and van.stopping and body.braking and commanded.clearStops==1 and body.brakes==1)
    assert(not commanded.leaving and not rider.leaving)
    body.speed=0 step(7)
    assert(not van.stopping and r.status=="Stopped #"..van.id and van.aboard==2)
    assert(M.drive(r,van,goal,R.note) and not body.braking)
    body.speed=3
    assert(M.stop(r,van))
    step(70)
    assert(body.brakes==3 and not van.stopping and r.status=="Stop unconfirmed - retry")
    assert(van.aboard==2 and not commanded.leaving and not rider.leaving)
    print("PASS Stop validates all seats, cancels a drive once, confirms standstill, bounds retries and keeps the crew aboard")

    assert(M.drive(r,van,goal,R.note))
    body.seats[6]=foreign
    step(6)
    assert(not van.trip and van.unload and not body.braking and not commanded.leaving and not rider.leaving)
    body.speed=0 step(5)
    leave(a) leave(b) step(5)
    assert(body.seats[6]==foreign)
    body.seats[6]=nil
    R.reset(r) step(8) empty()
    print("PASS a foreign back-seat entrant aborts a shuttle trip without braking under a stranger")
end

do
    local van,body=create(3)
    local a=soldier(1,15,18)
    assert(M.board(r,van,{a},R.note))
    enter(a,van) step(5)
    local orderCount=fake.drives
    assert(M.drive(r,van,goal,R.note))
    local original=van.trip
    step(95)
    assert(fake.drives==orderCount+1 and not original.retried)
    step(100)
    assert(van.trip==original and original.retried and fake.drives==orderCount+2)
    step(55)
    assert(not van.trip and van.unload and fake.drives==orderCount+2)
    leave(a) step(5)
    assert(M.board(r,van,{a},R.note))
    enter(a,van) step(5)
    assert(M.drive(r,van,goal,R.note))
    fake.occupied=2 step(115) fake.occupied=nil
    assert(van.trip and fake.drives==orderCount+3,"unsafe retry on an obstructed destination")
    assert(M.drive(r,van,goal,R.note))
    body.x+=1.5 step(5)
    body.x-=1.5 step(110)
    assert(van.trip and van.trip.departed and fake.drives==orderCount+4)
    print("PASS a stationary drive retries once without extending the deadline or taking over a detour")
    body.x,body.y,body.speed=goal.x,goal.y,5 step(5)
    assert(not van.trip and van.stopping and r.status~="Van arrived")
    body.x+=8
    body.speed=0 step(7)
    assert(not van.stopping and van.unload and r.status~="Van arrived")
    leave(a) step(5)
    assert(M.board(r,van,{a},R.note))
    enter(a,van) step(5)
    assert(M.drive(r,van,goal,R.note))
    body.x=goal.x step(5)
    assert(not van.trip and not van.stopping and r.status=="Van arrived")
    assert(M.drive(r,van,{x=goal.x+4.7,y=goal.y,z=5},R.note))
    body.x+=0.5 step(5)
    assert(van.trip and not van.unload,"initial roll misclassified as a blocked short trip")
    body.x+=0.8 step(5)
    assert(not van.trip and not van.stopping and r.status=="Van arrived")
    M.unload(r,van,R.note)
    leave(a) step(5)
    R.reset(r) step(8) empty()
    print("PASS arrival requires a measured stop within the destination, including an overshoot regression")
end

do
    local van,body=create(3)
    local a,b=soldier(1,15,18),soldier(1,16,15)
    local remote={x=75,y=20,z=5}
    fake.loaded=true
    assert(M.board(r,van,{a,b},R.note))
    enter(a,van) step(5)
    M.drive(r,van,remote,R.note)
    local sent,orders=fake.enters,fake.drives
    body.warpSeat=1
    fake.busySeat=2
    actor(b.handle).entering=true step(70)
    assert(fake.enters==sent and van.pending and not b.ride.retried)
    actor(b.handle).entering=false
    b.pos={x=19,y=18,z=5}
    step(18)
    assert(fake.enters==sent and van.pending)
    step(30)
    assert(fake.enters==sent+1 and b.ride.seat==3 and van.pending and fake.drives==orders)
    fake.busySeat=nil
    step(35)
    assert(fake.enters==sent+1 and b.ride.seat==3)
    print("PASS a stalled shuttle passenger waits for the animation and approach, then tries one free walkable seat")
    fake.loaded=false enter(b,van) step(10)
    assert(van.pending and van.pending.groundUntil and fake.drives==orders)
    fake.loaded=true step(5)
    assert(van.trip and not van.pending and fake.drives==orders+1)
    M.unload(r,van,R.note)
    leave(a) leave(b) step(5)
    assert(M.board(r,van,{a},R.note))
    M.drive(r,van,remote,R.note)
    enter(a,van) fake.loaded=false step(35)
    assert(not van.trip and not van.pending and r.status=="Road unavailable - retry")
    fake.loaded=true step(5)
    assert(fake.drives==orders+1)
    M.unload(r,van,R.note)
    leave(a) step(5)
    R.reset(r) step(8) empty()
    fake.loaded=nil
    print("PASS transient road collision loss after boarding recovers once while persistent loss expires the command")
end

local B=require("rts_battle")
do
    local van,body=create(3)
    local a,b=soldier(1,15,18),soldier(1,16,15)
    for _,rate in {0/0,-1,1} do
        body.speed=rate
        assert(not M.board(r,van,{a,b},R.note) and not a.ride and not b.ride)
    end
    body.speed=0
    a.holding,b.holding=true,true
    assert(M.board(r,van,{a,b},R.note))
    assert(not a.holding and not b.holding)
    enter(a,van) step(4)
    local dispatched=fake.drives
    M.drive(r,van,goal,R.note)
    body.seats[0]=foreign
    step(270)
    assert(not b.ride and not actor(b.handle).boarding and not van.pending and fake.drives==dispatched)
    assert(body.seats[0]==foreign and not M.drive(r,van,goal,R.note))
    assert(B.point(r,origin,{x=17,y=12,z=5,squad={b}})==1)
    body.seats[0]=nil
    local capacity=van.capacity
    body.capacity=2
    assert(not M.drive(r,van,goal,R.note) and van.capacity==capacity)
    body.capacity=nil
    fake.busySeat=6
    assert(not M.drive(r,van,goal,R.note) and fake.drives==dispatched)
    fake.busySeat=nil
    M.unload(r,van,R.note) leave(a) step(4)
    R.reset(r) step(10) empty()
    print("PASS foreign occupant of a reserved shuttle seat, capacity drift and unverified rear seats block driving")
end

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
assert(M.drive(r,v,long,R.note) and car.goal.speed==6 and car.goal.flags==0x00104083)
assert(car.released and not car.braking and not v.haltApplied)
print("PASS repeated shuttle orders release the previous halt before dispatching a new driver task")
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
    foot.entering=true refuse() foot.entering=false
    r.fighting=true refuse() r.fighting=false
    for _,query in {"MISC::_GET_ENTITY_FROM_ITEM","ENTITY::_GET_ENTITIES_NEAR_POINT",
        "VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING","VEHICLE::_IS_VEHICLE_TREATED_AS_MISSION",
        "VEHICLE::GET_PED_IN_VEHICLE_SEAT","PLAYER::GET_PLAYERS_LAST_VEHICLE"} do
        fault=query refuse() fault=""
    end
    untouched(street)
    print("PASS explicit car query, ambiguity, lock, player, mission, occupancy, unknown reads and roster guards")

    do
        for _,case in {{"parked",false,"Car not parked"},{"free",false,"Car already claimed"},
            {"engine",true,"Engine running"},{"free",nil,"Car claim unknown"}} do
            local key=case[1]
            local previous=street[key]
            street[key]=case[2] refuse()
            assert(r.status==case[3],r.status)
            street[key]=previous
        end
        local key="VEHICLE::_GET_IS_VEHICLE_PARKED_AND_UNCLAIMED"
        local prior,calls=actorNatives[key],0
        actorNatives[key]=function(...)
            calls+=1
            return calls==1 and prior(...)
        end
        refuse()
        actorNatives[key]=prior
        assert(calls==2 and r.status=="Car already claimed")
        print("PASS Parked Car explains each refusal and rechecks eligibility before the first entry task")
    end

    do
        for _,case in {"released","foreign","expired","cancelled"} do
            local loan=assert(M.borrow(r,{d,p},spawn,R.note))
            local drives,exits=fake.drives,fake.exits
            M.drive(r,loan,goal,R.note)
            enter(d,loan) step(5)
            enter(p,loan)
            street.scripted=true step(40)
            assert(loan.suspended and loan.pending and not loan.unload and not loan.trip)
            assert(not M.stop(r,loan) and fake.drives==drives and fake.exits==exits)
            if case=="foreign" then street.seats[2]=foreign
            elseif case=="expired" then step(50) assert(not loan.pending and loan.unload)
            elseif case=="cancelled" then M.unload(r,loan,R.note) assert(not loan.pending and loan.unload) end
            assert(fake.drives==drives and fake.exits==exits)
            street.scripted=false step(5)
            if case=="released" then
                assert(loan.trip and not loan.pending and not loan.unload and fake.drives==drives+1)
                local stops=foot.driverStops
                street.speed=3
                assert(M.stop(r,loan) and not loan.trip and loan.stopping)
                step(5)
                assert(foot.driverStops==stops+1 and not foot.leaving and not street.braking)
                street.speed=0 step(8)
                assert(not loan.stopping and r.status=="Stopped #"..loan.id and loan.aboard==2)
                M.unload(r,loan,R.note)
            else
                assert(not loan.trip and not loan.pending and loan.unload and fake.drives==drives,case)
            end
            leave(d) leave(p) step(6)
            assert(not next(r.vehicles))
            if case=="foreign" then assert(street.seats[2]==foreign) street.seats[2]=nil end
            untouched(street)
        end
        print("PASS queued Parked Car survives brief script control only with the same crew, deadline and uncancelled order")
        print("PASS Stop brakes through the verified borrowed driver, keeps riders aboard and never claims the vehicle")
    end

    do
        for _,case in {"still","settle","speed","return","protected","unknown","obstacle","cancel","timeout"} do
            local loan=assert(M.borrow(r,{d},spawn,R.note))
            local n=fake.drives
            enter(d,loan) step(4)
            assert(M.drive(r,loan,goal,R.note))
            local trip=loan.trip
            local start=trip.start
            if case=="settle" or case=="speed" then street.x+=0.3 end
            if case=="return" then street.x+=1.2 end
            if case=="protected" then street.scripted=true end
            if case=="protected" or case=="speed" then street.speed=0.4 end
            if case=="unknown" then street.speed=0/0 end
            step(6)
            street.speed,street.scripted=0,false
            if case=="return" then street.x=21 end
            if case=="obstacle" then fake.occupied=2 end
            if case=="cancel" then assert(M.stop(r,loan)) end
            step(88)
            assert(fake.drives==n+1 and not trip.retried)
            step(22)
            fake.occupied=nil
            local retry=case=="still" or case=="settle" or case=="timeout"
            assert(fake.drives==n+(if retry then 2 else 1) and trip.start==start,case)
            if retry then assert(trip.retryResult=="issued")
            elseif case=="obstacle" then assert(trip.retryResult=="Choose clear road")
            elseif case=="unknown" then assert(trip.unknownSpeed and not trip.retried)
            elseif case=="cancel" then assert(not loan.trip and not loan.pending and not trip.retried)
            else assert(trip.departed and not trip.retried,case) end
            if case=="protected" then assert(trip.protectedReads>0 and trip.peakSpeed==0.4) end
            if case=="return" then assert(trip.peakDistance>1) end
            if case=="timeout" then
                step(134)
                assert(loan.unload and not loan.trip and fake.drives==n+2)
            else M.unload(r,loan,R.note) end
            step(5) leave(d) step(6)
            assert(not next(r.vehicles) and not d.ride)
            street.x=21
            untouched(street)
        end
        print("PASS P3 borrowed drive samples, suspension, lost speed, obstacle, one stationary retry, Stop and original timeout")
    end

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
    street.scripted=true step(47)
    assert(borrowed.suspended and not M.drive(r,borrowed,goal,R.note))
    assert(not foot.leaving and fake.drives==orders+1)
    street.scripted=false step(5)
    assert(not borrowed.suspended and borrowed.trip and not borrowed.unload)
    print("PASS no task dispatch under temporary vehicle protection and subsequent manifest revalidation")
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
    assert(B.point(r,origin,{x=17,y=12,z=5,squad={d,p}})==2)
    assert(actor(d.handle).order=="move" and actor(p.handle).order=="move" and fake.drives==orders+1)
    R.reset(r) step(8) cleared(street)
    print("PASS parked car driver and seat checks, queued route, measured unload and fresh foot orders")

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
    enter(d,borrowed) step(5)
    street.mission=true
    step(5)
    assert(d.ride and not borrowed.ready and not actor(d.handle).leaving)
    street.seats[-1]=nil
    actor(d.handle).seated=false
    step(6)
    assert(d.ride,"one negative occupancy read lost a rider with an active vehicle handle")
    actor(d.handle).inside,actor(d.handle).seat=nil,nil
    step(6)
    assert(not d.ride and #r.vehicles==0 and street.mission)
    assert(B.point(r,origin,{x=17,y=12,z=5,squad={d}})==1)
    print("PASS lost borrowed car retains the rider until confirmed on foot, then releases orders without reset")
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
    print("PASS foreign entrant, mission change, interrupted boarding and borrowed car reset leave ambient actors intact")

    d,p=soldier(1,15,18),soldier(1,15,15)
    street=parked()
    local passer={x=21,y=20,z=5,hp=120,mission=false,owned=false}
    fake.actors[foreign]=passer
    street.takeover,street.free,street.parked,street.lock=true,false,false,2
    street.seats[-1]=foreign
    local point={x=21,y=20,z=5,vehicle=h,hijack=true}
    local crew={d,p}
    for _,key in {"mission","player","owned"} do
        passer[key]=true refuse(crew,point) passer[key]=false
    end
    street.seats[1]=foreign refuse(crew,point) street.seats[1]=nil
    street.speed=14 refuse(crew,point) street.speed=0
    fake.lastCar=h refuse(crew,point) fake.lastCar=nil
    street.story=true refuse(crew,point) street.story=false
    street.seats[-1]=d.handle refuse(crew,point) street.seats[-1]=foreign
    do
        local foot=actor(d.handle)
        local take=assert(M.borrow(r,crew,point,R.note))
        local prior,stops,exits=fake.drives,foot.driverStops,fake.exits
        M.drive(r,take,goal,R.note)
        foot.entering=true
        street.speed=3
        assert(take.pending and M.stop(r,take))
        step(5)
        assert(not take.pending and d.ride and not p.ride and foot.driverStops==stops)
        foot.entering=false step(5)
        assert(not d.ride and not foot.boarding and #r.vehicles==0 and street.seats[-1]==foreign)
        assert(fake.exits==exits and fake.drives==prior)
        street.speed=0
        print("PASS Stop during a moving takeover releases only our approach and leaves the civilian driver untouched")
    end
    do
        for _,queued in {true,false} do
            local car=assert(M.borrow(r,crew,point,R.note))
            if queued then M.drive(r,car,goal,R.note) end
            local sent,trips=fake.enters,fake.drives
            street.seats[-1]=nil
            enter(d,car)
            street.speed=1 step(6)
            assert(p.ride.waiting)
            -- Let the previous poll see movement, then make the first
            -- stopped observation coincide with the reservation deadline.
            if queued then car.pending.untilTime=r.now+0.05 else p.ride.since=r.now-65 end
            street.speed=0 step(6)
            assert(not p.ride and not car.pending and car.unload and fake.enters==sent and fake.drives==trips)
            leave(d) step(6)
            assert(not next(r.vehicles))
            street.seats[-1]=foreign
        end
        print("PASS P3 takeover passenger wait expires before late entry with or without a queued drive")
    end
    local start,priorStops=fake.enters,actor(d.handle).driverStops or 0
    fake.occupied=2 -- direct hit must win even in a packed parking lot
    borrowed=assert(M.borrow(r,crew,point,R.note),r.status)
    fake.occupied=nil
    step(6)
    assert(fake.enters==start+1 and borrowed.originalDriver==foreign and p.ride.waiting and not actor(p.handle).boarding)
    local trips=fake.drives
    M.drive(r,borrowed,goal,R.note)
    assert(borrowed.pending and not borrowed.trip)
    street.seats[-1]=nil
    street.seats[0]=d.handle
    step(7)
    assert(borrowed.settling and borrowed.pending and not borrowed.unload and p.ride.waiting and fake.enters==start+1)
    street.seats[0]=nil
    enter(d,borrowed) step(5)
    assert(not borrowed.settling)
    print("PASS front-seat crossover is observed without adopting a driver as a passenger or dispatching early")
    assert(not borrowed.originalDriver and fake.enters==start+2 and not p.ride.waiting and fake.drives==trips)
    assert(actor(d.handle).driverStops==priorStops+1)
    -- GTA may reserve the passenger seat before either the count or the
    -- actual seated animation agrees. No premature drive or mass ejection.
    street.seats[0]=p.handle
    street.passengerDelta=-1
    step(5)
    assert(not borrowed.unload and borrowed.pending and fake.drives==trips and p.ride)
    street.seats[0]=nil
    enter(p,borrowed) step(5)
    assert(borrowed.pending and not borrowed.unload and not borrowed.trip)
    street.passengerDelta=nil step(5)
    assert(borrowed.trip and fake.drives==trips+1 and street.goal.x==goal.x)
    street.speed=4
    M.unload(r,borrowed,R.note) step(23)
    assert(actor(d.handle).driverStops>=priorStops+3 and not actor(d.handle).leaving)
    street.speed=0.04 step(5)
    print("PASS passenger animation and delayed counts retain the crew, driver brakes until safe unload")
    leave(p) leave(d) step(5)
    assert(#r.vehicles==0 and not d.ride and not p.ride)
    assert(not passer.owned and not passer.mission and street.lock==2)
    print("PASS explicit hijack filters, exact ray vehicle, occupied driver seat, passenger hold and deferred route")

    do
        d.holding,p.holding=true,true
        borrowed=assert(M.borrow(r,crew,point,R.note))
        assert(not d.holding and not p.holding)
        local enters=fake.enters
        enter(d,borrowed)
        actor(d.handle).owned=false
        step(5)
        assert(p.ride.waiting and fake.enters==enters and not actor(p.handle).boarding)
        actor(d.handle).owned=true
        step(5)
        assert(fake.enters==enters+1 and not p.ride.waiting)
        M.unload(r,borrowed,R.note) step(4)
        leave(d) step(5)
        print("PASS passenger dispatch waits for verified driver ownership even after a matching seat observation")
    end

    borrowed=assert(M.borrow(r,crew,point,R.note))
    enter(d,borrowed) step(4)
    M.drive(r,borrowed,goal,R.note)
    local dispatched=fake.drives
    street.seats[2]=p.handle
    step(4)
    assert(borrowed.pending and not borrowed.unload and p.ride.seat==0 and fake.drives==dispatched)
    street.seats[2]=nil
    actor(p.handle).boarding.seat=2
    enter(p,borrowed) step(5)
    assert(borrowed.aboard==2 and p.ride.seat==2 and borrowed.seats[2]==p and not borrowed.seats[0])
    assert(fake.drives==dispatched+1 and borrowed.trip)
    M.unload(r,borrowed,R.note) step(4)
    leave(d) leave(p) step(5)
    print("PASS alternate passenger position requires an owned, fully seated rider before accepting the route")

    borrowed=assert(M.borrow(r,crew,point,R.note))
    enter(d,borrowed) step(4)
    M.drive(r,borrowed,goal,R.note)
    street.seats[1]=foreign step(4)
    assert(not borrowed.pending and borrowed.unload and not p.ride and not borrowed.trip)
    assert(street.seats[1]==foreign and actor(d.handle).leaving)
    leave(d) step(5)
    street.seats[1]=nil
    print("PASS a real foreign passenger cancels the pending drive and releases our driver")

    borrowed=assert(M.borrow(r,crew,point,R.note))
    enter(d,borrowed) step(5)
    enter(p,borrowed) step(5)
    assert(M.drive(r,borrowed,goal,R.note))
    local stops=actor(d.handle).driverStops
    street.speed,street.seats[1]=2,foreign
    step(25)
    assert(borrowed.unload and not borrowed.trip and not borrowed.pending)
    assert(actor(d.handle).driverStops==stops and not actor(d.handle).leaving)
    street.speed=0 step(5)
    leave(d) leave(p) step(5)
    assert(street.seats[1]==foreign)
    street.seats[1]=nil
    print("PASS moving car with unrelated occupant receives no brake task, owned riders exit once stopped")

    local observed=d.pos
    street.lock=7
    borrowed=assert(M.borrow(r,crew,point,R.note))
    M.drive(r,borrowed,goal,R.note)
    d.pos={x=14,y=18,z=5}
    step(82)
    assert(not street.attempts and borrowed.pending)
    d.pos={x=20,y=19,z=5}
    actor(d.handle).x,actor(d.handle).y=20,19
    step(53)
    assert(street.attempts==1 and borrowed.pending and not borrowed.trip and borrowed.aboard==0)
    assert(borrowed.breakIn and borrowed.forced and street.attempts==1)
    street.lock=1
    local calls=fake.enters
    actor(d.handle).entering=true
    step(14)
    assert(fake.enters==calls and not borrowed.reentered)
    actor(d.handle).entering=false
    step(30)
    assert(fake.enters==calls+1 and street.attempts==1 and borrowed.reentered and borrowed.pending)
    enter(d,borrowed) step(5)
    assert(not borrowed.breakIn and not borrowed.trip and borrowed.pending)
    enter(p,borrowed) step(5)
    assert(borrowed.trip and borrowed.aboard==2)
    M.unload(r,borrowed,R.note) step(5)
    leave(d) leave(p) step(5)
    d.pos=observed
    street.lock=2
    print("PASS native break-in limited to one close, empty-car attempt and actual seat confirmation")

    local close=p.pos
    p.pos={x=7,y=19,z=5}
    borrowed=assert(M.borrow(r,crew,point,R.note))
    M.drive(r,borrowed,goal,R.note)
    enter(d,borrowed) step(10)
    assert(p.ride.walkUntil and p.ride.waiting and actor(p.handle).order=="move")
    assert(not actor(p.handle).boarding and borrowed.pending and not borrowed.trip)
    p.pos={x=18,y=20,z=5}
    step(5)
    assert(not p.ride.waiting and actor(p.handle).boarding and not borrowed.trip)
    enter(p,borrowed) step(5)
    assert(borrowed.trip and borrowed.aboard==2)
    M.unload(r,borrowed,R.note) step(4)
    leave(d) leave(p) step(5)
    p.pos=close
    print("PASS a distant passenger walks up before entering, keeping the drive queued through seat confirmation")

    do
        for _,lost in {"missing","dead"} do
            local reserve=soldier(1,10,13)
            borrowed=assert(M.borrow(r,{d,reserve},point,R.note))
            M.drive(r,borrowed,goal,R.note)
            enter(d,borrowed) step(6)
            assert(reserve.ride.waiting and reserve.ride.walkUntil and borrowed.pending)
            local drives,enters=fake.drives,fake.enters
            if lost=="missing" then fake.actors[reserve.handle]=nil
            else actor(reserve.handle).hp=0 end
            step(5)
            assert(not reserve.ride and not borrowed.pending and not borrowed.trip and borrowed.crew==1)
            assert((lost~="missing" or reserve.gone) and table.find(r.units,reserve))
            assert(d.ride.phase=="aboard" and fake.drives==drives and fake.enters==enters)
            M.unload(r,borrowed,R.note) step(4)
            leave(d) step(5)
        end
        print("PASS missing and dead passengers awaiting dispatch cancel the route without losing their cleanup records")
    end

    street.warpSeat=0
    borrowed=assert(M.borrow(r,crew,point,R.note))
    assert(borrowed.capacity==3 and borrowed.crew==2 and p.ride.seat==1)
    enter(d,borrowed) step(5)
    M.drive(r,borrowed,goal,R.note)
    local expected=fake.drives
    step(65)
    assert(borrowed.pending and fake.drives==expected and p.ride.seat==2 and not borrowed.seats[1])
    local count=fake.enters
    step(70)
    assert(fake.enters==count and p.ride.seat==2)
    enter(p,borrowed) step(5)
    assert(borrowed.trip and fake.drives==expected+1 and borrowed.aboard==2)
    M.unload(r,borrowed,R.note) step(4)
    leave(d) leave(p) step(5)
    street.warpSeat=nil
    print("PASS warp-only seats skipped and one spare door retry without premature drive")

    borrowed=assert(M.borrow(r,crew,point,R.note))
    enter(d,borrowed) step(5)
    M.drive(r,borrowed,goal,R.note)
    expected=fake.drives
    actor(p.handle).entering=true
    count=fake.enters
    step(75)
    assert(fake.enters==count and p.ride.seat==0)
    actor(p.handle).entering=false
    step(200)
    assert(not p.ride and not borrowed.pending and not borrowed.trip and fake.drives==expected)
    assert(borrowed.crew==1 and d.ride.phase=="aboard")
    assert(M.drive(r,borrowed,goal,R.note))
    M.unload(r,borrowed,R.note) step(4)
    leave(d) step(5)
    print("PASS native entering animation is respected and missed reservation cancels queued drive")

    do
        local rear=soldier(1,13,17)
        local group={d,p,rear}
        local team=B.group(r,false,group)
        B.roster(r,team)
        local prior=fake.drives
        borrowed=assert(M.borrow(r,group,point,R.note))
        enter(d,borrowed) step(6)
        enter(p,borrowed) step(5)
        M.drive(r,borrowed,goal,R.note)
        step(80)
        assert(rear.ride.seat==2 and rear.team==team and borrowed.pending and not borrowed.trip)
        step(190)
        assert(not rear.ride and not rear.team and not rear.selected and not actor(rear.handle).boarding)
        assert(d.team==team and p.team==team and d.selected and p.selected)
        assert(borrowed.crew==2 and borrowed.aboard==2 and borrowed.trip and fake.drives==prior+1)
        B.roster(r,rear)
        assert(B.squad(r)[1]==rear and #B.squad(r)==1)
        M.unload(r,borrowed,R.note) step(4)
        leave(d) leave(p) step(5)
        print("PASS grouped passenger misses two doors, splits off selectable on foot and confirmed crew drives once")

        team=B.group(r,false,group)
        borrowed=assert(M.borrow(r,group,point,R.note))
        M.drive(r,borrowed,goal,R.note)
        enter(d,borrowed) step(5)
        enter(p,borrowed) step(5)
        actor(rear.handle).entering=true
        step(270)
        assert(rear.ride and rear.team==team and borrowed.pending and not borrowed.trip)
        actor(rear.handle).entering=false
        enter(rear,borrowed) step(5)
        assert(borrowed.trip and borrowed.aboard==3 and rear.team==team)
        M.unload(r,borrowed,R.note) step(4)
        leave(d) leave(p) leave(rear) step(5)
        assert(B.point(r,origin,{x=17,y=12,z=5,squad=group})==3)
        print("PASS passenger still climbing in at timeout retains reservation, joins route and obeys next foot order")

        borrowed=assert(M.borrow(r,group,point,R.note))
        M.drive(r,borrowed,goal,R.note)
        enter(d,borrowed) step(5)
        enter(p,borrowed) step(5)
        street.seats[0]=nil
        local rider=actor(p.handle)
        rider.seated,rider.inside,rider.seat=false,nil,nil
        enter(rear,borrowed) step(5)
        assert(not p.ride and not borrowed.pending and not borrowed.trip and borrowed.crew==2)
        assert(p.team==team and not rider.leaving)
        M.unload(r,borrowed,R.note) step(4)
        leave(d) leave(rear) step(5)
        print("PASS unexpected exit of a previously confirmed passenger cancels the queued drive")

        prior=fake.drives
        fake.totalSeats=2
        team=B.group(r,false,group)
        B.roster(r,team)
        borrowed=assert(M.borrow(r,group,point,R.note))
        assert(not rear.ride and rear.team==team)
        M.unload(r,borrowed,R.note) step(5)
        assert(not d.ride and p.team==team and rear.team==team and not next(r.vehicles))
        borrowed=assert(M.borrow(r,group,point,R.note))
        M.drive(r,borrowed,goal,R.note)
        enter(d,borrowed) step(6)
        assert(not rear.team and not rear.selected and not rear.ride and d.team==team and p.team==team)
        assert(borrowed.pending and not borrowed.trip)
        enter(p,borrowed) step(5)
        assert(borrowed.trip and fake.drives==prior+1)
        M.unload(r,borrowed,R.note) step(4)
        leave(d) leave(p) step(5)

        team=B.group(r,false,group)
        borrowed=assert(M.borrow(r,group,point,R.note))
        local changed=B.group(r,false,{p,rear})
        enter(d,borrowed) step(6)
        assert(rear.team==changed and p.team==changed)
        M.unload(r,borrowed,R.note) step(4)
        leave(d) step(5)
        for _,case in {"clear","regroup","move","cancel","new drive","unresolved"} do
            team=B.group(r,false,group)
            B.roster(r,team)
            borrowed=assert(M.borrow(r,group,point,R.note))
            local sent=fake.drives
            M.drive(r,borrowed,goal,R.note)
            actor(rear.handle).entering=true
            enter(d,borrowed) step(1)
            assert(rear.team==team and rear.selected and not rear.ride and borrowed.pending)
            if case=="regroup" then team=B.group(r,false,{p,rear})
            elseif case=="cancel" then M.unload(r,borrowed,R.note)
            elseif case=="new drive" then M.drive(r,borrowed,goal,R.note)
            elseif case=="unresolved" then step(6) end
            actor(rear.handle).entering=false
            if case=="move" then
                assert(B.point(r,origin,{x=17,y=12,z=5,squad={rear}})==1)
            end
            step(6)
            if case=="clear" then
                assert(not rear.team and not rear.selected and d.team==team and p.team==team)
            else
                assert(rear.team==team and rear.selected,case)
            end
            assert(not rear.ride and not actor(rear.handle).boarding and fake.drives==sent)
            if case~="cancel" then
                enter(p,borrowed) step(5)
                assert(borrowed.trip and fake.drives==sent+1)
                M.unload(r,borrowed,R.note) step(4)
                leave(p)
            end
            leave(d) step(5)
            if case=="move" then
                assert(rear.move and actor(rear.handle).order=="move")
                require("rts_infantry").hold(rear)
            end
        end
        print("PASS one transient overflow check respects regrouping, new foot and drive orders, cancellation and uncertainty")
        B.group(r,true,group)
        fake.totalSeats=nil
        print("PASS seat shortage commits only after driver confirmation and respects unload and later regrouping")
    end

    street.seats[-1]=foreign
    street.lock=7
    assert(not M.nearest(r,crew,false,R.note))
    borrowed=assert(M.nearest(r,crew,true,R.note))
    assert(borrowed.originalDriver==foreign and fake.sets==0)
    street.speed=12 step(5)
    assert(#r.vehicles==0 and not d.ride and not p.ride and not actor(d.handle).boarding)
    street.speed=0
    street.seats[-1]=nil
    assert(not M.nearest(r,crew,true,R.note))
    street.seats[-1]=foreign
    borrowed=assert(M.borrow(r,crew,point,R.note))
    passer.mission=true step(5)
    assert(#r.vehicles==0 and not d.ride and not p.ride)
    passer.mission=false
    borrowed=assert(M.borrow(r,crew,point,R.note))
    M.drive(r,borrowed,goal,R.note)
    actor(d.handle).entering=true
    M.unload(r,borrowed,R.note) step(4)
    assert(not borrowed.pending and d.ride and not p.ride and street.seats[-1]==foreign)
    fake.pending=true
    R.enqueue(r,1,{x=10,y=10,z=5}) step(5)
    assert(next(fake.requests))
    R.reset(r) step(5)
    assert(r.cleaning and d.ride and fake.actors[d.handle] and next(fake.requests))
    fake.pending=false
    step(6)
    assert(r.cleaning and d.ride and not next(fake.requests))
    actor(d.handle).entering=false
    step(10)
    assert(street.seats[-1]==foreign and not passer.mission and not passer.owned and not borrowed.trip)
    fake.actors[foreign]=nil
    cleared(street)
    fake.streetQuery,fake.ground=nil,nil
    print("PASS cancel takeover on acceleration, mission change or reset, drain late spawn during entry without touching bystanders")
end
