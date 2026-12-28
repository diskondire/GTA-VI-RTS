-- The bridge only records tasks. Advance a route by changing the observed
-- position, visibility or health and running the real roster and battle.
local B,R,O=require("rts_battle"),require("rts_roster"),require("rts_orders")
local F=require("rts_factions")
local origin={x=10,y=20,z=5}
local ground,loaded,snap,mesh,route=fake.ground,fake.loaded,fake.snap,fake.noMesh,fake.route
fake.ground,fake.loaded,fake.snap,fake.noMesh,fake.route=5,true,nil,nil,nil
local r
local function step(n)
    for _=1,n do
        R.tick(r,origin,0.1)
        B.tick(r,nil,false)
    end
    assert(not unexpected and fake.sets==0)
end
local function field(sides)
    r=R.new()
    r.staging,r.automatic=true,true
    for i,side in sides do
        R.enqueue(r,R.code(side,false),{x=10+4*i,y=20,z=5})
        step(10)
        local u=assert(r.units[i],r.status)
        assert(u.ready and u.claimed and u.pos and u.side==side and not R.busy(r))
    end
    r.staging=nil
    B.roster(r,r.units[1])
    return table.unpack(r.units)
end
local function clear()
    local moves=fake.moves
    R.reset(r)
    for _,u in r.units do assert(not u.order and not u.advance and not u.holding) end
    step(6)
    assert(not r.cleaning and not R.busy(r) and #r.units==0 and not next(r.groups))
    assert(fake.moves==moves and not next(fake.actors) and not next(fake.requests) and not next(fake.groups))
    assert(fake.issued==fake.releases)
end
local function issue(x,kind,append)
    return B.point(r,origin,{x=x,y=24,z=5,squad=B.squad(r),attackMove=kind=="Attack Move",
        patrol=kind=="Patrol",append=append})
end
local function goal(u,x,y)
    local a=actor(u.handle)
    local p=u.move and u.move.point
    assert(p and a.order=="move" and a.goal and not u.target,r.status)
    for _,q in {p,a.goal} do
        assert(math.abs(q.x-x)<0.0001 and math.abs(q.y-(y or 24))<0.0001 and q.z==5)
    end
end
local function arrive(u)
    local a=actor(u.handle)
    assert(a.order=="move" and a.goal)
    a.x,a.y,a.z=a.goal.x,a.goal.y,a.goal.z
    step(#r.units)
end

do
    local u,v=field({1,2})
    local a=actor(u.handle)
    assert(issue(30,"Patrol")==1 and issue(40,"Move",true)==1)
    step(7)
    assert(r.fighting and u.target==v and O.label(u)=="Patrol 1/3")
    assert(B.stop(r)==1 and O.label(u)=="Stop" and not u.order.legs)
    local moves=fake.moves
    step(40)
    assert(v.target==u and not u.target and not u.move and not u.advance and not u.holding)
    assert(a.order=="hold" and fake.moves==moves and O.paused(u))
    assert(u.order.reads>1 and u.order.drift==0 and not u.order.sampleAt)
    assert(B.hold(r)==1 and O.label(u)=="Hold" and not O.paused(u))
    step(8)
    assert(u.holding and u.target==v and a.order=="attack" and a.combatMove==0)
    assert(B.stop(r)==1 and not u.target and not u.holding)
    B.target(r,{u},v)
    assert(u.target==v and u.manual and O.label(u)=="Attack" and a.combatMove==1)
    assert(B.stop(r)==1 and issue(26,"Move",true)==1 and O.label(u)=="Move")
    goal(u,26)
    clear()
    print("PASS Stop cancels a patrol and suppresses acquisition, Hold defends, explicit orders resume")
end

do
    local u=field({1})
    local a=actor(u.handle)
    assert(issue(28,"Patrol")==1 and issue(42,"Move",true)==1)
    local active,motion,writes=u.order,u.move,fake.writes
    for _,change in {{r,"automatic",false},{u,"vehicleWait",r.now},{u,"outSince",r.now},
        {u,"equipping",true},{motion,"entry",{}},{a,"owned",false},{a,"mission",false},
        {a,"player",true},{a,"model","changed"},{a,"group",0},{a,"seated",true}} do
        local record,key=change[1],change[2]
        local original=record[key]
        record[key]=change[3]
        assert(B.stop(r)==0 and fake.writes==writes,key)
        assert(u.order==active and #active.legs==2 and u.move==motion and u.advance,key)
        record[key]=original
    end
    assert(B.stop(r)==1 and not u.move and not u.advance and O.label(u)=="Stop")
    clear()
    print("PASS Stop waits for safe footing and rejects conflicting ownership, model and group reads")
end

do
    local u,v=field({1,2})
    local a,b=actor(u.handle),actor(v.handle)
    local moves=fake.moves
    assert(issue(22,"Move")==1)
    assert(B.configure(r,{u},nil,"Walk"))
    assert(issue(34,"Attack Move",true)==1 and issue(44,"Move",true)==1)
    assert(B.configure(r,{u},nil,"Run"))
    step(6)
    assert(fake.moves==moves+1 and a.pace==2 and O.label(u)=="Move +2")
    goal(u,22)
    b.hidden=true
    arrive(u)
    goal(u,34)
    assert(a.pace==1 and u.advance and O.label(u)=="Attack Move +1")
    b.hidden=false step(7)
    assert(u.target==v and not u.move and u.advance and a.order=="attack")
    b.hidden=true step(8)
    assert(u.target==v and fake.moves==moves+2)
    step(15)
    goal(u,34)
    assert(a.pace==1 and O.label(u)=="Attack Move +1")
    arrive(u)
    goal(u,44)
    assert(not u.advance and a.pace==1 and O.label(u)=="Move")
    b.hp=0 step(5)
    arrive(u)
    assert(not u.order and not u.move and not u.advance and fake.moves==moves+4)
    clear()
    print("PASS Move and Attack Move preserve FIFO order, saved pace, contact grace and exact resumption")
end

do
    local u=field({1})
    local a=actor(u.handle)
    local moves=fake.moves
    assert(issue(24,"Patrol")==1 and issue(36,"Move",true)==1)
    local patrol=u.order
    local n,why=B.point(r,origin,{x=14,y=20,z=5,squad={u},append=true})
    assert(n==0 and why=="Patrol returns home" and u.order==patrol)
    fake.snap=0.75
    for _=1,2 do
        for i,x in {24,36,14} do
            goal(u,x,if i==3 then 20 else 24)
            assert(u.order==patrol and u.advance and O.label(u)=="Patrol "..i.."/3")
            arrive(u)
            step(4)
            assert(O.paused(u) and not u.move and a.order=="hold")
            step(4)
        end
    end
    goal(u,24)
    assert(fake.moves==moves+7)
    fake.snap=nil
    arrive(u)
    assert(O.paused(u) and issue(48,"Move")==1)
    step(12)
    goal(u,48)
    assert(O.label(u)=="Move" and not u.advance and fake.moves==moves+8)
    clear()
    print("PASS Patrol cycles clicked legs and home without navigation drift and yields during the dwell")
end

do
    local u=field({1})
    local moves=fake.moves
    assert(issue(24,"Move",true)==1)
    local n,why=issue(25,"Attack Move",true)
    assert(n==0 and why=="Point too close" and #u.order.legs==1)
    for i=2,O.limit do assert(issue(20+4*i,"Move",true)==1) end
    n,why=issue(100,"Move",true)
    assert(n==0 and why=="Route full" and #u.order.legs==O.limit and fake.moves==moves+1)
    goal(u,24)
    arrive(u)
    assert(issue(100,"Move",true)==1 and #u.order.legs==O.limit)
    goal(u,28)
    fake.route=2 step(15) fake.route=nil
    assert(not u.move and not u.order and not u.advance and fake.moves==moves+2)
    clear()
    print("PASS duplicate and excess waypoints never restart movement, route failure cancels the tail")
end

do
    for _,case in {"recover","expire","blocked","stop","reset"} do
        local u=field({1})
        assert(issue(22,"Move")==1 and issue(64,"Attack Move",true)==1 and issue(80,"Move",true)==1)
        local moves=fake.moves
        if case=="blocked" then
            fake.noMesh,fake.ground=true,12
        else
            fake.loaded=false
        end
        arrive(u)
        if case=="blocked" then
            assert(not u.order and r.status=="Route blocked #"..u.id)
            fake.noMesh,fake.ground=nil,5
        else
            local deadline=assert(u.order.expires)
            step(9)
            assert(O.paused(u) and not u.move and u.order.expires==deadline and fake.moves==moves)
            if case=="expire" then
                step(21)
                assert(not u.order and r.status=="Route expired #"..u.id and r.now-deadline<0.8)
            elseif case=="stop" then
                assert(B.stop(r)==1 and O.label(u)=="Stop")
            end
        end
        if case~="reset" then
            fake.loaded=true
            step(6)
            if case=="recover" then
                goal(u,64)
                assert(u.advance and O.label(u)=="Attack Move +1" and fake.moves==moves+1)
            else
                assert(not u.move and not u.advance and fake.moves==moves)
            end
        end
        clear()
        fake.loaded=true
    end
    print("PASS queued terrain is revalidated with a fixed deadline, invalid floors and canceled waits stay closed")
end

do
    local a,b=field({1,2})
    assert(F.set(r,1,2,1))
    assert(issue(25,"Patrol")==1 and issue(32,"Move",true)==1)
    B.roster(r,b)
    assert(issue(28,"Move")==1)
    local first,second,writes=a.order,b.order,fake.writes
    a.selected=true
    assert(not issue(36,"Move",true) and B.stop(r)==0 and B.hold(r)==0)
    assert(not B.configure(r,{a,b},"Wedge","Walk"))
    assert(fake.writes==writes and a.order==first and b.order==second and #first.legs==2)
    B.roster(r,a)
    assert(B.stop(r)==1 and O.label(a)=="Stop")
    step(3)
    assert(b.order==second and O.label(b)=="Move" and not r.fighting)
    goal(b,28)
    clear()
    print("PASS allied teams retain separate routes and mixed-team commands fail before any native write")
end

do
    local u=field({1})
    local refs=O.capture({u})
    local function tryStale()
        local writes=fake.writes
        B.point(r,origin,{x=33,y=25,z=5,squad={u},refs=refs})
        assert(fake.writes==writes and not u.move and not u.order)
    end
    u.selected=false tryStale() u.selected=true
    u.id+=1 tryStale() u.id-=1
    u.side=2 tryStale() u.side=1
    local h=u.handle
    u.handle=string.rep("Z",16) tryStale() u.handle=h
    u.ride={} tryStale() u.ride=nil
    assert(O.matches(refs,u))
    clear()
    print("PASS a delayed ground click is bound to the original record, selection, side, serial, handle and ride")
end

do
    for _,case in {"id","side","handle","death"} do
        local u=field({1})
        assert(issue(22,"Patrol")==1 and issue(38,"Move",true)==1)
        arrive(u)
        assert(O.paused(u))
        local moves=fake.moves
        if case=="death" then actor(u.handle).hp=0
        elseif case=="id" then u.id+=100
        elseif case=="side" then u.order.side=2
        else u.order.handle=string.rep("X",16) end
        step(12)
        assert(not u.order and not u.advance and not u.move and fake.moves==moves)
        if case=="death" then assert(u.dead and not u.selected) end
        clear()
    end
    print("PASS death and stale serial, side or handle invalidate an awaiting patrol leg")
end

do
    for _,case in {"resume","replace","stale"} do
        local u,v=field({1,2})
        assert(issue(30,"Patrol")==1 and issue(40,"Move",true)==1)
        step(7)
        assert(u.target==v and not u.move and u.advance and O.label(u)=="Patrol 1/3")
        local moves=fake.moves
        if case=="replace" then
            B.target(r,{u},v)
            assert(u.manual and O.label(u)=="Attack" and not u.advance and not u.order.legs)
        elseif case=="stale" then
            u.id+=100
        end
        actor(v.handle).hidden=true
        step(24)
        if case=="resume" then
            goal(u,30)
            assert(O.label(u)=="Patrol 1/3" and fake.moves==moves+1)
            arrive(u) step(9) goal(u,40)
        else
            assert(not u.move and not u.advance and fake.moves==moves)
            if case=="stale" then assert(not u.order) else assert(u.manual and u.target==v) end
        end
        clear()
    end
    print("PASS Patrol resumes its exact interrupted leg unless replaced or invalidated during combat")
end

do
    local a,b=field({1,1})
    B.roster(r,1)
    assert(B.configure(r,{a,b},"Line","Run"))
    assert(issue(28,"Move")==2 and issue(42,"Attack Move",true)==2)
    goal(a,27.05) goal(b,28.95)
    local moves=fake.moves
    B.roster(r,b)
    origin.yaw=math.pi/2
    arrive(a)
    goal(a,41.05) goal(b,28.95)
    assert(fake.moves==moves+1 and a.advance and not b.advance)
    assert(B.stop(r)==1 and O.label(b)=="Stop" and not b.order.legs)
    step(5)
    goal(a,41.05)
    assert(not b.move and fake.moves==moves+1)
    actor(a.handle).hp=0 step(4)
    assert(a.dead and not a.order and not a.advance and fake.moves==moves+1)
    origin.yaw=nil
    clear()
    print("PASS squad arrivals advance independently, saved formation slots survive camera and selection changes")
end

fake.ground,fake.loaded,fake.snap,fake.noMesh,fake.route=ground,loaded,snap,mesh,route
