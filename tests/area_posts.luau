-- Independent observations only. Native writes change neither the mock's
-- forward vector nor its physical position, room or door crossing state.
local A,E,Terrain=require("rts_area"),require("rts_entry"),require("rts_terrain")
local center={x=34,y=20,z=5}
local t
local function order(units,options,yaw,secure)
    for _,u in r.units do
        u.selected=table.find(units,u)~=nil
        actor(u.handle).upright=true
    end
    local aim=assert(A.aim(r,units,secure,options))
    return assert(A.issue(r,aim,center,14,yaw or math.pi/2))
end
local function arrive(p)
    for _,m in p.members do
        if m.unit.move and not m.unit.move.entry then
            local q=m.unit.move.point
            place(m.unit,q.x,q.y)
        end
    end
end
local function settle(p)
    for _=1,7 do arrive(p) step(1) end
    for _,m in p.members do assert(m.posted and m.phase=="Watch",m.phase) end
end
local function reset()
    fault=""
    fake.route,fake.occupied,fake.unloaded,fake.locked,fake.noMesh,fake.snap=nil,nil,nil,nil,nil,nil
    fake.loaded=true
    if fake.door then fake.actors[fake.door]=nil fake.door=nil end
    clear()
    assert(not r.areas and not r.areaProbe and not fake.pin and fake.sets==0)
end

do
    for _,yaw in {0,math.pi/2,math.pi,-math.pi/2,math.pi*5.25} do
        local u,v,a=field(2,0)
        local options={face=true}
        local p=order({u},options,yaw)
        options.face=false
        settle(p)
        local m=p.members[1]
        step(20)
        if yaw==0 then assert(not a.headingRequests)
        else
            check("one heading",a.headingRequests,1)
            assert(math.abs(-math.sin(a.requestedHeading)-math.cos(m.angle))<0.0001)
            assert(math.abs(math.cos(a.requestedHeading)-math.sin(m.angle))<0.0001)
        end
        assert(m.settle.after==m.settle.before and a.combatMove==1)
        local writes=fake.writes
        step(100)
        assert(fake.writes==writes)
        reset()
    end
    print("PASS P4 D radians, five bearings, already aligned, independent mismatched readback and no continuous corrections")
end

do
    local u,v,a,b=field(2,0)
    local p=order({u,v},{face=true,fixed=true})
    settle(p)
    for _=1,15 do if a.headingRequests and b.headingRequests then break end step(1) end
    for _,m in p.members do
        local x=actor(m.unit.handle)
        assert(x.headingRequests==1 and m.settle.fixed and x.combatMove==0)
        x.fx,x.fy=math.cos(m.angle),math.sin(m.angle)
    end
    step(12)
    for _,m in p.members do assert(m.settle.after<0.1) end
    issue(u,18,"Move")
    assert(a.combatMove==1 and b.combatMove==0)
    step(5)
    assert(#p.members==1 and u.move and v.order.area)
    reset()
    print("PASS P4 D independent outward sectors, sampled alignment, stationary setting readback and mobile restoration")
end

do
    for _,key in {"speed","reloading","firing","ragdoll","observed","upright","area","room","targetFault","down","fatal",
        "ENTITY::SET_ENTITY_HEADING","ENTITY::GET_ENTITY_FORWARD_VECTOR","PED::SET_PED_COMBAT_MOVEMENT"} do
        local u,v,a=field(2,0)
        local p=order({u},{face=true,fixed=true})
        settle(p)
        if key:find("::") then fault=key
        elseif key=="speed" then a.speed=0.5
        elseif key=="observed" then a.observed=v.handle
        elseif key=="room" or key=="area" then a[key]=10
        elseif key=="upright" then a.upright=false
        else a[key]=true end
        step(22)
        fault=""
        if key=="PED::SET_PED_COMBAT_MOVEMENT" then assert(not u.stationary and a.combatMove==1 and a.headingRequests==1)
        else assert(not a.headingRequests,key) end
        assert(not u.move and u.order.area and u.holding)
        reset()
    end
    print("PASS P4 D busy, moving, indoor and unavailable native cases skip unsafe work without dropping the order")
end

local function doorField(secure)
    local u,v=field(2,0)
    local p=order({u,v},{garrison=true},math.pi/2,secure)
    fake.door=string.rep("D",16)
    fake.actors[fake.door]={door=true,x=31,y=26,z=5}
    t=Terrain.new(-1)
    if not secure then settle(p) end
    return p,p.members[1],actor(p.members[1].unit.handle)
end
local function prepare(p)
    for _,m in p.members do m.cover={index=7} end
    A.probe(r,t,player,Terrain.cover)
    assert(not t.probe and p.scanAt)
    step(81)
end
do
    local trace=require("rts_telemetry")
    local function saw(first,fragment)
        for i=first,#logs do
            if logs[i]:find("[RTS Area]",1,true) and logs[i]:find(fragment,1,true) then return true end
        end
        return false
    end
    for _,enabled in {false,true} do
        local first=#logs+1
        local p,m=doorField()
        if enabled then trace.toggle(r) end
        p.fixed=true
        prepare(p)
        fake.locked=true
        local moves=fake.moves
        A.probe(r,t,player,Terrain.cover)
        assert(p.scanned and not r.areaProbe and not t.probe and fake.moves==moves and fake.sets==0)
        assert(saw(first,"locked 1")==enabled and saw(first,"mode 0 confirmed")==enabled)
        if enabled then trace.toggle(r) end
        reset()
    end
    local u=field(2,0)
    local p=order({u},{},0,true)
    trace.toggle(r)
    local first=#logs+1
    for _=1,10 do
        if p.phase=="Sweep" then break end
        arrive(p)
        step(1)
    end
    assert(p.phase=="Sweep")
    local z=fake.ground
    fake.ground=z+2
    for _=1,20 do arrive(p) step(1) end
    fake.ground=z
    assert(saw(first,"Ground height mismatch") and not p.completed and u.order.kind=="Stop")
    local count=#logs
    for _=1,160 do trace.area(r,1,"post","test") end
    assert(r.trace.areaEvents==128 and #logs-count<128)
    trace.toggle(r)
    reset()
    print("PASS P4 opt-in area telemetry reports sampled posture, locked scan and rejected sweep without new movement")
end

local function lane(p,m)
    A.probe(r,t,player,Terrain.cover)
    local ray=assert(t.probe,"lane missing "..tostring(p.scanned).." "..m.phase)
    local request=assert(ray.cover)
    assert(request.route and request.member==m and request.route.door.handle==(fake.door or r.door.handle))
    assert(ray.y>26 and ray.ey<26 and not m.unit.move)
    return request
end
local function finish(kind)
    local ray=t.probe
    local wall,miss,expired=world.wall,world.miss,world.expired
    world.wall,world.miss,world.expired=kind=="blocked",kind~="blocked",kind=="expired"
    world.result={x=ray.x,y=ray.y-2,z=ray.z,delay=0}
    if kind=="discard" then Terrain.clear(t) end
    Terrain.tick(t,player,nil,0.05)
    world.wall,world.miss,world.expired=wall,miss,expired
    A.probe(r,t,player,Terrain.cover)
end
do
    for _,case in {"standing","above","below","wrong floor","lost collision","cold lane","late step","stale street"} do
        local p,m=doorField()
        prepare(p)
        local other=p.members[2].unit
        for _,s in p.members do
            local u=s.unit
            actor(u.handle).z=s.post.z+1.1
            u.pos.z=actor(u.handle).z
        end
        local moves=fake.moves
        if case=="above" then other.pos.z=p.members[2].post.z+1.65
        elseif case=="below" then other.pos.z=p.members[2].post.z-0.6
        elseif case=="wrong floor" then fake.ground=6.05
        elseif case=="lost collision" then fake.loaded=false end
        if case=="standing" or case=="cold lane" or case=="late step" or case=="stale street" then
            local request=lane(p,m)
            finish()
            if case=="cold lane" then fake.loaded=false
            elseif case=="late step" then actor(other.handle).z=p.members[2].post.z+1.65 other.pos.z=actor(other.handle).z
            elseif case=="stale street" then actor(other.handle).area=10 end
            step(4)
            if case=="standing" then
                assert(m.crossing==request.route and m.unit.move.entry==request.route)
            else assert(not m.crossing and not m.unit.move and fake.moves==moves,case) end
        else
            A.probe(r,t,player,Terrain.cover)
            assert(not t.probe and not r.areaProbe and not m.unit.move and fake.moves==moves,case)
        end
        fake.ground=5
        reset()
    end
    print("PASS P4 standing origin above ground uses real footing, rechecks on dispatch and rejects wrong floor, loss of street or collision")
end

do
    for _,case in {"fresh","locked","moved","different id","wrong room","walk-in","alias","both","cold","far","not a door","late lock"} do
        local p,m=doorField()
        prepare(p)
        local d=assert(E.postDoor(p,r.now))
        local h=d.handle
        r.door=d
        -- Dense cell: the marked prop is absent from the indexed batch.
        fake.door=nil
        if case=="locked" then fake.locked=true
        elseif case=="moved" then fake.actors[h].x+=0.3
        elseif case=="different id" then fake.actors[h].propId="0x0000000000000010"
        elseif case=="wrong room" then d.room=11
        elseif case=="walk-in" then d.checked=r.now
        elseif case=="alias" then d.id="station"
        elseif case=="both" then d.both=true
        elseif case=="cold" then fake.unloaded=true
        elseif case=="far" then d.x+=30
        elseif case=="not a door" then fake.actors[h].door=false end
        local moves=fake.moves
        if case=="fresh" or case=="late lock" then
            local request=lane(p,m)
            assert(request.route.door.marked and request.route.door~=d and d.marked==nil)
            finish()
            if case=="late lock" then fake.locked=true end
            step(5)
            if case=="fresh" then assert(m.crossing==request.route and fake.moves==moves+1)
            else assert(not m.crossing and fake.moves==moves) end
        else
            A.probe(r,t,player,Terrain.cover)
            assert(p.scanned and not t.probe and not m.crossing and fake.moves==moves,case)
        end
        assert(r.door==d and fake.sets==0)
        fake.door=h
        reset()
    end
    print("PASS P4 marked physical entrance has fresh identity, lock and geometry checks without accepting a walk-in or alias")
end

local function start()
    local p,m,a=doorField()
    prepare(p)
    local request=lane(p,m)
    finish()
    step(5)
    assert(m.crossing==request.route and m.unit.move.entry==m.crossing,m.phase.." "..tostring(request.result))
    assert(not m.unit.inside and m.unit.order==m.order)
    return p,m,a,m.unit,request.route
end
local function enter(m,a,e)
    place(m.unit,e.slot.x,e.slot.y)
    a.area,a.room=10,731
    step(6)
    assert(m.phase=="Garrison" and m.unit.inside==10 and m.unit.areaDoor==e.door.id and not m.unit.move)
end

do
    local p,m,a,u,e=start()
    place(u,e.slot.x,e.slot.y)
    step(4)
    assert(not u.inside and m.phase=="Entering")
    enter(m,a,e)
    local moves=fake.moves
    step(60)
    assert(u.holding and u.order.area==m and fake.moves==moves and not p.members[2].unit.move)
    B.point(r,origin,{squad={u},x=23,y=20,z=5})
    assert(not u.move and u.inside and u.order.area)
    r.door=e.door
    E.order(r,origin,{u,p.members[2].unit},R.note)
    assert(not u.move and not p.members[2].unit.move)
    E.order(r,origin,{u},R.note)
    assert(u.move.entry.exiting and u.order.kind=="Exit")
    a.area,a.room=0,0
    place(u,31,22.4)
    step(10)
    assert(not u.inside and not u.areaDoor and not u.move and #p.members==1)
    issue(u,18,"Move")
    assert(u.move and u.order.kind=="Move")
    reset()
    print("PASS P4 D real shared lane result, one entrant, room plus depth evidence, stable Garrison and verified manual Exit")
end

do
    for _,kind in {"locked","cold","no prop","room-room","outside","no mesh","blocked exit","vehicle","occupied",
        "moving","shooting","unknown interior","hidden lock","distant snap","unloaded collision","missing query"} do
        local p,m,a=doorField()
        prepare(p)
        local d=fake.actors[fake.door]
        if kind=="locked" then fake.locked=true
        elseif kind=="cold" then fake.unloaded=true
        elseif kind=="no prop" then d.door=false
        elseif kind=="room-room" then d.y=30
        elseif kind=="outside" then d.x=46
        elseif kind=="no mesh" then fake.noMesh=true
        elseif kind=="blocked exit" then fake.occupied=1
        elseif kind=="vehicle" then fake.occupied=2
        elseif kind=="occupied" then p.members[2].unit.inside=10
        elseif kind=="moving" then a.speed=1
        elseif kind=="shooting" then a.firing=true
        elseif kind=="unknown interior" then a.area=10
        elseif kind=="hidden lock" then fault="OBJECT::_IS_LOCKED_DOOR"
        elseif kind=="distant snap" then fake.snap=3
        elseif kind=="unloaded collision" then fake.loaded=false
        elseif kind=="missing query" then fault="ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET" end
        local moves=fake.moves
        A.probe(r,t,player,Terrain.cover)
        assert(not t.probe and not r.areaProbe and fake.moves==moves and fake.sets==0,kind)
        if kind~="occupied" then
            assert(p.scanned and not m.unit.move and m.unit.order==m.order,kind)
            fault=""
            fake.locked=false
            step(10)
            A.probe(r,t,player,Terrain.cover)
            assert(not t.probe and fake.moves==moves,kind)
        end
        reset()
    end
    print("PASS P4 D sixteen entrance vetoes leave manual surveys, doors and outdoor tasks alone and release item sets")
end

do
    for _,kind in {"blocked","discard","expired","late","lock","identity","door moved","slot moved","combat","Stop",
        "replacement","casualty","reset","reloading","stale group","ownership","another entrant"} do
        local p,m,a=doorField()
        prepare(p)
        local req=lane(p,m)
        local u=m.unit
        local mate=p.members[2].unit
        local d=fake.actors[fake.door]
        if kind=="late" then step(12)
        elseif kind=="lock" then fake.locked=true
        elseif kind=="identity" then d.propId="0x0000000000000010"
        elseif kind=="door moved" then d.x+=1
        elseif kind=="slot moved" then fake.snap=0.4
        elseif kind=="combat" then A.sighting(r,u)
        elseif kind=="Stop" then B.stop(r)
        elseif kind=="replacement" then issue(u,18,"Move")
        elseif kind=="casualty" then actor(mate.handle).hp=0 step(4)
        elseif kind=="reset" then R.reset(r)
        elseif kind=="reloading" then a.reloading=true
        elseif kind=="stale group" then mate.group=0
        elseif kind=="ownership" then a.owned=false
        elseif kind=="another entrant" then mate.inside=10 end
        local moves=fake.moves
        finish(kind)
        if kind=="ownership" or kind=="stale group" or kind=="another entrant" then
            -- Do not run the whole roster audit against a foreign actor.
            local function none() return nil end
            m.seen=r.now
            A.step(r,m,none,none)
            a.owned=true
            mate.group=m.group
            mate.inside=nil
        elseif kind~="reset" then step(5) end
        assert(not m.crossing and not m.occupant and fake.moves==moves,kind)
        if kind=="reset" then
            for _=1,8 do R.tick(r,origin,0.1) end
            assert(not r.cleaning and not r.areas and not r.areaProbe)
        end
        reset()
    end
    print("PASS P4 D seventeen blocked or stale lane outcomes reject dispatch after picker, order, field, prop and actor changes")
end

do
    local p,m,a,u,e=start()
    local deadline=u.move.start
    fake.route=2
    step(16)
    assert(e.retry and u.move and u.move.start==deadline)
    local moves=fake.moves
    step(20)
    assert(not u.move and not u.inside and m.phase=="Watch" and m.order==u.order and fake.moves==moves)
    reset()
    local p,m,a,u,e=start()
    place(u,31,26.4)
    a.area,a.room=10,0
    step(65)
    assert(not u.move and not u.inside and u.order.kind=="Stop" and #p.members==1)
    reset()
    local p,m,a,u,e=start()
    fake.locked=true
    step(6)
    assert(not u.move and not u.inside and u.order.kind=="Stop")
    reset()
    local p,m,a,u,e=start()
    local moves=fake.moves
    B.point(r,origin,{squad={u},x=23,y=20,z=5})
    assert(m.crossing and u.move.entry and fake.moves==moves)
    assert(B.stop(r)==2)
    step(20)
    assert(not u.move and not r.areas and u.order.kind=="Stop" and fake.moves==moves)
    reset()
    local p,m,a,u,e=start()
    enter(m,a,e)
    a.room=888
    step(4)
    assert(u.order.kind=="Stop" and not u.move and not u.target)
    reset()
    print("PASS P4 D one retry on original deadline, street fallback, ambiguous sill, lock change, crossing Stop and room loss")
end

do
    local p,m,a=doorField(true)
    for _=1,120 do
        if p.completed then break end
        assert(not p.scanned and not m.crossing and not m.settle)
        A.probe(r,t,player,Terrain.cover)
        assert(not t.probe)
        arrive(p) step(1)
    end
    assert(p.completed)
    settle(p)
    prepare(p)
    local req=lane(p,m)
    finish() step(5)
    enter(m,a,req.route)
    assert(p.completed and not p.secure and m.unit.order.kind=="Defend")
    reset()
    print("PASS P4 D Secure requires observed sweep and quiet handoff before the optional doorway pilot")
end

do
    local u,v,a=field(2,0)
    for _,options in {{},{face=false,fixed=false,garrison=false},{garrison=true}} do
        local p=order({u},options)
        settle(p)
        p.members[1].cover={index=7}
        local writes=fake.writes
        step(101)
        t=Terrain.new(-1)
        A.probe(r,t,player,Terrain.cover)
        assert(not t.probe and not p.scanned and not a.headingRequests and a.combatMove==1 and writes==fake.writes)
    end
    reset()
    print("PASS P4 D default controls and single-member garrison requests preserve ordinary outdoor watch")
end

do
    local u,v,a=field(2,0)
    local p=order({u},{fixed=true,face=true})
    settle(p)
    step(18)
    assert(a.headingRequests==1 and a.combatMove==0)
    place(u,40) step(18)
    assert(u.move and a.combatMove==1)
    settle(p) step(18)
    assert(not u.move and a.combatMove==0 and a.headingRequests==1)
    reset()
    print("PASS P4 D drift recovery temporarily restores walking and reapplies fixed posture without a second turn")
end

do
    -- No request is sent to a foreign, changed or replaced soldier.
    local u,v,a=field(2,0)
    local p=order({u},{face=true,fixed=true})
    settle(p)
    local m=p.members[1]
    local Posts=require("rts_posts")
    local initial=fake.writes
    for _,change in {{a,"mission",false},{a,"owned",false},{a,"seated",true},{a,"player",true},
        {a,"model","different"},{u,"ride",{}},{u,"vehicleWait",1},{u,"outSince",1},{u,"equipping",true},
        {u,"group",0},{u,"claimed",false},{r,"cleaning",true},{r,"staging",true}} do
        local obj,k,x=table.unpack(change)
        local old=obj[k]
        obj[k]=x
        m.settle={post=m.post,due=0}
        Posts.settle(r,m)
        obj[k]=old
        assert(fake.writes==initial,k)
    end
    B.stop(r)
    step(10)
    assert(not a.headingRequests and not r.areas)
    reset()
    print("PASS P4 D ownership, mission, seat, group, player, field and lifecycle checks precede optional post writes")
end

do
    local u,v,a,b=field(3,1)
    local mate=r.units[3]
    place(v,80)
    local p=order({u,mate},{garrison=true,fixed=true,face=true})
    fake.door=string.rep("D",16)
    fake.actors[fake.door]={door=true,x=31,y=26,z=5}
    t=Terrain.new(-1)
    settle(p)
    prepare(p)
    local m=p.members[1]
    local req=lane(p,m)
    finish() step(5)
    local guard=m.unit
    local man=actor(guard.handle)
    assert(m.crossing and not guard.target)
    place(v,36)
    step(4)
    assert(m.crossing and guard.move and not guard.target)
    enter(m,man,req.route)
    step(8)
    assert(guard.target==v and not guard.move and man.combatMove==0)
    local turns=man.headingRequests
    place(v,60) step(10)
    assert(not guard.target and not guard.move and guard.inside)
    for _,x in r.units do x.selected=x==guard end
    B.cycle(r)
    assert(guard.discipline=="holdfire")
    place(v,36) step(16)
    assert(not guard.target)
    B.cycle(r) B.cycle(r)
    b.hidden=true step(10)
    assert(not guard.target)
    b.hidden=false step(10)
    assert(guard.target==v)
    assert(F.set(r,1,2,1)) step(10)
    assert(not guard.target and not guard.move and man.headingRequests==turns)
    reset()
    print("PASS P4 D contact waits for crossing, respects area, visibility, Hold fire and truce indoors and never retasks a turn")
end

do
    local p,m,a=doorField()
    prepare(p)
    r.search={manual=true}
    A.probe(r,t,player,Terrain.cover)
    assert(not t.probe and not p.scanned and r.search.manual)
    r.search=nil
    t.queued={}
    A.probe(r,t,player,Terrain.cover)
    assert(not t.probe and not p.scanned and t.queued)
    t.queued=nil
    world.refuse=true
    A.probe(r,t,player,Terrain.cover)
    world.refuse=false
    step(5)
    assert(p.scanned and not t.probe and not m.lane and not m.crossing)
    reset()
    local p,m,a=doorField()
    prepare(p)
    step(81)
    A.probe(r,t,player,Terrain.cover)
    assert(not t.probe and p.scanned)
    reset()
    print("PASS P4 D manual picker and survey priority, unavailable ray and expired scan window do not schedule late entry")
end

do
    local function measure(enabled)
        field(40,0)
        local plans={}
        for n=1,8 do
            local angle=(n-1)*math.pi/4
            local group={}
            for i,u in r.units do
                actor(u.handle).upright=true
                u.selected=math.ceil(i/5)==n
                if u.selected then table.insert(group,u) end
            end
            local c={x=12+math.cos(angle)*34,y=20+math.sin(angle)*34,z=5}
            local aim=assert(A.aim(r,group,false,{face=enabled,fixed=enabled,garrison=enabled}))
            table.insert(plans,assert(A.issue(r,aim,c,12,0)))
        end
        local requests,scanned,turns,peak=0,0,0,0
        local state={}
        local function begin(_,_,req)
            assert(not state.probe and not req.route)
            state.probe=req.ray
            requests+=1
            return true
        end
        local initial=fake.unitsCalls
        for tick=1,720 do
            local before=fake.unitsCalls
            for _,p in plans do arrive(p) end
            step(1,1/60)
            if state.probe then r.areaProbe.result="open" state.probe=nil end
            A.probe(r,state,player,begin)
            peak=math.max(peak,fake.unitsCalls-before)
            local scans=0
            for _,p in plans do if p.scanned then scans+=1 end end
            assert(scans<=scanned+1)
            scanned=scans
        end
        local cost=fake.unitsCalls-initial
        for _,u in r.units do
            local x=actor(u.handle)
            assert(not u.move and u.holding and (x.headingRequests or 0)<=1)
            assert(x.combatMove==(if enabled then 0 else 1))
            turns+=x.headingRequests or 0
        end
        assert(scanned==(if enabled then 8 else 0))
        assert(turns==(if enabled then 32 else 0),turns)
        local writes=fake.writes
        step(90,1/60)
        assert(fake.writes==writes)
        print(string.format("INFO P4 D quiet 40 options=%s mean %.2f peak %d actor calls/tick, %d scans, %d heading requests, %d rays",
            tostring(enabled),cost/720,peak,scanned,turns,requests))
        reset()
    end
    measure(false)
    measure(true)
    print("PASS P4 D eight simultaneous orders cap scans, independent turns and writes, then remain idle")
end

do
    local p,m,a,u,e=start()
    fault="INTERIOR::GET_ROOM_KEY_FROM_ENTITY"
    step(7)
    fault=""
    assert(u.order.kind=="Stop" and not u.inside and not u.move)
    reset()
    local p,m,a,u,e=start()
    enter(m,a,e)
    fake.unloaded=true
    step(5)
    assert(u.order.kind=="Stop" and u.inside and u.areaDoor==e.door.id and not u.move)
    reset()
    local p,m,a,u,e=start()
    local moves=fake.moves
    for i=1,50 do
        if not u.move then break end
        place(u,29+i%2,23)
        step(5)
    end
    assert(not m.crossing and not u.inside and u.order.area and not e.retry)
    assert(fake.moves<=moves+1)
    reset()
    print("PASS P4 D missing room read, cold occupant and moving 24-second entry timeout terminate safely")
end

fake.ground,fake.loaded=ground,loaded
