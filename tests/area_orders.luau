-- Independent observations drive arrivals. Task dispatch never advances a leg.
local A=require("rts_area")
local center={x=34,y=20,z=5}
local function selectOnly(list)
    for _,u in r.units do u.selected=table.find(list,u)~=nil end
end
local function order(list,secure,c,radius)
    selectOnly(list)
    local aim=assert(A.aim(r,list,secure))
    return assert(A.issue(r,aim,c or center,radius or 14,0))
end
local function arrive(p)
    for _,m in p.members do
        local u=m.unit
        if u.move then place(u,u.move.point.x,u.move.point.y) end
    end
end
local function simulate(p,n,dt)
    for _=1,n do arrive(p) step(1,dt) end
end
local function reset()
    clear()
    assert(not r.areas and not r.areaProbe and not next(fake.requests) and not next(fake.models))
end

do
    local u,v=field(A.limit+1,0)
    local b={u,v}
    selectOnly(b)
    local a=assert(A.aim(r,b,false))
    local w=fake.writes
    for _,test in {{r,"staging",true},{u,"handle",v.handle},{v,"selected",false},{u,"group",0},
        {v,"order",{}},{u,"inside",1},{v,"vehicleWait",1},{u,"responder",true},
        {u,"rampage",true},{u,"freeFire",true},{v,"side",2},{r.units[3],"selected",true},{v,"ride",{}},
        {actor(v.handle),"owned",false},{fake,"nz",0.1},{fake,"occupied",2},{fake,"ground",9}} do
        local obj,key,value=table.unpack(test)
        local old=obj[key]
        obj[key]=value
        assert(not A.issue(r,a,center,15,0) and fake.writes==w,key)
        obj[key]=old
    end
    assert(not A.aim(r,{u,u},false))
    selectOnly(r.units)
    assert(not A.aim(r,r.units,false))
    selectOnly(b)
    for _,rad in {0,9,26,math.huge,0/0} do assert(not A.issue(r,a,center,rad,0)) end
    assert(not A.issue(r,a,{x=900,y=0,z=5},12,0))
    fake.loaded=false
    assert(not A.issue(r,a,{x=67,y=20,z=5},12,0))
    fake.loaded=true
    assert(not r.areas and fake.writes==w)
    reset()
    print("PASS P4 area proposal refuses stale selections, ownership changes, restricted actors, unsafe surfaces and invalid radii without writes")
end

do
    field(5,0)
    local p=order(r.units,false)
    step(7)
    for _,m in p.members do
        assert(m.unit.move and not m.posted)
        for _,other in p.members do
            if m~=other then assert((m.post.x-other.post.x)^2+(m.post.y-other.post.y)^2>=1.9^2) end
        end
    end
    simulate(p,6)
    local w=fake.writes
    step(40)
    assert(fake.writes==w)
    local m=p.members[1]
    local u=m.unit
    place(u,m.post.x+2,m.post.y) step(15)
    assert(not u.move)
    place(u,m.post.x+4,m.post.y) step(6)
    assert(not u.move)
    step(17)
    assert(u.move and u.order.area==m and u.move.point.x==m.post.x,r.status.." "..m.phase)
    simulate(p,8)
    selectOnly({u})
    assert(B.stop(r)==1)
    step(3)
    assert(u.order.kind=="Stop" and #p.members==4 and p.phase=="Defend")
    local other=p.members[1].unit
    local before=other.order
    selectOnly({other})
    assert(not O.route(other,{point=center},true) and other.order==before)
    issue(other,22,"Patrol")
    step(3)
    assert(other.order.home and #p.members==3 and u.order.kind=="Stop")
    reset()
    print("PASS P4 five unique posts hold without task churn, tolerate small drift, return after sustained drift and preserve subset orders")
end

do
    local u,v,a,b=field(2,1)
    place(v,36)
    local p=order({u},false)
    step(5)
    assert(u.move and not u.target,"outside shooter")
    place(u,34)
    step(8)
    assert(u.target==v and not u.move and u.holding and a.order=="attack")
    place(u,39) step(8)
    assert(u.target==v and not u.move)
    b.hidden=true step(27)
    assert(not u.target and u.move and u.move.point.x==34,r.status.." "..p.members[1].phase)
    simulate(p,5)
    b.hidden=false place(v,50) step(10)
    assert(not u.target and not u.move)
    place(v,37) step(8)
    assert(u.target==v)
    assert(F.set(r,1,2,1)) step(7)
    assert(not u.target and u.order.area)
    assert(F.set(r,1,2,5))
    B.cycle(r) step(9)
    assert(u.discipline=="holdfire" and not u.target)
    B.cycle(r) step(9)
    assert(u.discipline=="returnfire" and not u.target)
    b.firing=true b.observed=u.handle step(14)
    assert(u.target==v and u.order.area)
    b.firing=false step(60)
    assert(not u.target and not u.move)
    reset()
    print("PASS P4 defence gates both endpoints, sight, truce, hold and matched return fire, then restores the same post after combat")
end

do
    for _,hz in {10,30,60} do
        for n=1,A.limit do
            field(math.max(2,n),0)
            local units={}
            for i=1,n do table.insert(units,r.units[i]) end
            local p=order(units,true,center,if n==1 then 10 else 20)
            step(math.ceil(hz*0.6),1/hz)
            assert(p.phase=="Ingress")
            for _=1,8*hz do
                if p.phase=="Observe" then break end
                for _,m in p.members do
                    if m.leg then assert(m.leg.wave==p.wave and not m.leg.done) end
                end
                simulate(p,1,1/hz)
            end
            assert(p.phase=="Observe",p.phase.." "..n.." "..hz)
            for _,m in p.members do for _,leg in m.work do assert(leg.done) end end
            step(4*hz,1/hz) assert(not p.completed)
            simulate(p,3*hz,1/hz)
            assert(p.completed and p.completed-p.observe>=5 and p.phase=="Defend" and not p.secure)
            for _,m in p.members do assert(m.unit.order.kind=="Defend" and not m.unit.move and m.phase=="Watch") end
            reset()
        end
    end
    print("PASS P4 coordinated sweeps across 1-10 members at 10/30/60 Hz require observed checkpoints and five quiet seconds before defence")
end

do
    -- Generated points stay in their sector. A continuous, modest slope
    -- may span more than the ordinary height check over a long radius.
    local incline
    local function slope(x,y) return 5+(y-center.y)*incline end
    local function grade(hz,radius)
        local u,v=field(2,0)
        incline=1.2/radius
        fake.elevation=slope
        local p=order({u,v},true,center,radius)
        local l=p.members[1].work[2]
        for _=1,hz*8 do
            if l.grade then break end
            simulate(p,1,1/hz)
        end
        assert(l.grade and not l.done and not p.members[1].unit.move,p.phase)
        return p,l,p.members[1].unit
    end
    local function clean()
        fake.elevation,fake.occupied,fake.nz=nil,nil,nil
        fake.loaded=true
        reset()
    end
    for _,hz in {10,30,60} do
        for _,radius in {12,17,25} do
            local p,l,u=grade(hz,radius)
            local pos=l.point
            for _=1,hz*3 do
                if u.move then break end
                step(1,1/hz)
            end
            local dest=assert(u.move).point
            assert(not l.grade and not l.done and math.abs(dest.x-pos.x)<0.01 and math.abs(dest.y-pos.y)<0.01)
            assert(math.abs(dest.z-slope(pos.x,pos.y))<0.01)
            simulate(p,hz*10,1/hz)
            assert(l.done and p.completed and p.completed-p.observe>=5)
            clean()
        end
    end
    print("PASS P4 graded sweeps keep both exact outer points, require observed arrival and quiet at 10/30/60 Hz")
    for _,case in {"cliff","gap","steep","unloaded","vehicle","ped","stale","replace","stop","outside","contact"} do
        local p,l,u=grade(10,17)
        if case=="cliff" then fake.elevation=function() return 6.1 end
        elseif case=="gap" then fake.elevation=function() return nil end
        elseif case=="steep" then fake.nz=0.4
        elseif case=="unloaded" then fake.loaded=false
        elseif case=="vehicle" then fake.occupied=2
        elseif case=="ped" then fake.occupied=1
        elseif case=="stale" then l.grade.last=r.now-1
        elseif case=="outside" then fake.elevation=function(x,y) return 5+(y-center.y)*0.25 end
        elseif case=="replace" then issue(u,18,"Move")
        elseif case=="stop" then selectOnly({u}) assert(B.stop(r)==1)
        else
            A.sighting(r,u)
            assert(not l.grade and not l.done)
            selectOnly({u}) assert(B.stop(r)==1)
        end
        local moves=fake.moves
        step(22)
        assert(not p.completed and not l.done and fake.moves==moves,case)
        if case=="replace" then assert(u.move and u.order.kind=="Move")
        else assert(not u.move and u.order.kind=="Stop",case) end
        clean()
    end
    print("PASS P4 surface continuity, collision, grade, stale reads, occupancy, interruption and order ownership veto unsafe search legs")
end

do
    local u,v,a,b=field(2,1)
    b.hidden=true place(v,35)
    local p=order({u},true)
    step(3) arrive(p) step(5)
    local m=p.members[1]
    local leg=assert(m.leg)
    b.hidden=false step(7)
    assert(u.target==v and m.leg==leg and not leg.done and not u.move)
    b.hidden=true step(12)
    assert(u.move and m.leg==leg and not leg.done)
    simulate(p,20) step(30)
    assert(p.phase=="Observe" and p.quiet)
    b.hidden=false step(9)
    assert(not p.quiet and u.target==v)
    b.hidden=true step(30)
    assert(not p.completed)
    step(34)
    assert(p.completed and u.order.kind=="Defend" and not u.target)
    reset()
    print("PASS P4 combat interrupts a sweep without consuming its leg, late sight resets quiet time and hidden contacts never direct pursuit")
end

do
    for _,case in {"blocked","deadline","stop","policy","replace","drift"} do
        local u,v=field(2,0)
        local p=order({u,v},true)
        step(4)
        if case=="blocked" then fake.route=2 step(35) fake.route=nil
        elseif case=="deadline" then r.now=p.deadline
        elseif case=="policy" then B.cycle(r)
        elseif case=="replace" then selectOnly({u}) issue(u,22,"Move")
        elseif case=="drift" then place(u,-50,-50)
        else selectOnly({u}) B.stop(r) end
        step(8)
        assert(not r.areas and not p.completed and p.phase=="Incomplete",case)
        assert(v.order.kind=="Stop" and not v.move)
        if case=="replace" then assert(u.order.kind=="Move" and u.move)
        else assert(u.order.kind=="Stop" and not u.move) end
        reset()
    end
    print("PASS P4 sweep cancellation, policy changes, drift, blocked paths, expiry and replacement never report success")
end

do
    field(5,0)
    local p=order(r.units,false)
    simulate(p,14)
    local member=p.members[3]
    local count=fake.moves
    member.unit.outSince=r.now
    step(10)
    assert(#p.members==5 and not p.gapAt and fake.moves==count)
    member.unit.outSince=nil
    actor(member.unit.handle).hp=0
    step(11)
    assert(#p.members==4 and p.gapAt and not p.shifts)
    simulate(p,35)
    assert(p.shifts==1 and fake.moves==count+1)
    step(30)
    assert(fake.moves==count+1)
    reset()
    print("PASS P4 confirmed casualty triggers one quiet redistribution, temporary injury keeps a reservation and idle task counts settle")
end

do
    field(4,0)
    local p=order(r.units,true)
    step(6)
    local dead=p.members[2]
    actor(dead.unit.handle).hp=0
    simulate(p,130)
    assert(#p.members==3 and p.completed,p.phase)
    for _,leg in dead.work do assert(leg.inherited and leg.done) end
    reset()
    print("PASS P4 a surviving searcher completes the two unvisited checkpoints inherited from a casualty")
end

do
    local u,v=field(2,0)
    local p=order({u},false)
    local second=order({v},false)
    local a,b=p.members[1],second.members[1]
    assert((a.post.x-b.post.x)^2+(a.post.y-b.post.y)^2>=1.9^2)
    step(3)
    selectOnly({u})
    assert(B.stop(r)==1)
    simulate(second,8)
    assert(#r.areas==1 and v.order.area==b and b.posted and u.order.kind=="Stop")
    reset()
    print("PASS P4 independent overlapping orders respect live reservations and release only the stopped squad")
end

do
    -- Feed synthetic walls through the actual shared shape-test readback.
    local Terrain=require("rts_terrain")
    local old={world.delay,world.expired,world.entity,world.wall,world.miss}
    local function trial(kind)
        local u=field(2,0)
        local p=order({u},false)
        simulate(p,6)
        local m=p.members[1]
        local post,spare=m.post,assert(m.spare)
        local t=Terrain.new(-1)
        local marker={x=0,y=0,z=5}
        t.point=marker
        for i=1,6 do
            A.probe(r,t,player,Terrain.cover)
            local ray=assert(t.probe)
            assert(ray.cover and ray.cover.member==m)
            local before=world.starts
            A.probe(r,t,player,Terrain.cover)
            assert(before==world.starts)
            world.delay=0
            world.wall=i==4 or (kind=="blind" and i>=4)
            world.entity=i==4 and kind=="entity"
            world.expired=i==4 and kind=="expired"
            world.miss=not world.wall
            world.result={x=ray.x+(ray.ex-ray.x)*0.33,y=ray.y+(ray.ey-ray.y)*0.33,z=ray.z,delay=0}
            if i==4 and kind=="cancel" then Terrain.clear(t) end
            if i==6 and kind=="late" then B.stop(r) end
            Terrain.tick(t,player,nil,0.05)
            if kind~="cancel" then assert(t.point==marker) end
            step(1)
        end
        A.probe(r,t,player,Terrain.cover)
        assert(not t.probe)
        simulate(p,12)
        if kind=="edge" then
            assert(m.upgraded and m.post.x==spare.x and m.post.y==spare.y and m.phase=="Watch")
        else
            assert(not m.upgraded and m.post.x==post.x and m.post.y==post.y,kind)
        end
        reset()
    end
    for _,kind in {"edge","blind","entity","expired","cancel","late"} do trial(kind) end
    world.delay,world.expired,world.entity,world.wall,world.miss=table.unpack(old,1,5)
    print("PASS P4 one shared probe ranks a low edge with clear lane, rejects blind, foreign, expired, cancelled and stale samples")
end

-- Matched 40v40. Present identical final positions and visible opponents to
-- Hold and Area. Count actor bridge work, never infer frame time from it.
do
    local positions={}
    local function dense(area)
        field(80,40)
        local plans,groups={},{}
        local blue,red={},{}
        for _,u in r.units do
            local team=if u.side==1 then blue else red
            table.insert(team,u)
            place(u,-42+(#team%8)*2,if u.side==1 then 6 else 9)
        end
        local prep=fake.unitsCalls
        local high=0
        for i=1,8 do
            local angle=2*math.pi*(i-1)/8
            local c={x=12+37*math.cos(angle),y=20+37*math.sin(angle),z=5}
            local units={}
            for j=1,5 do
                local k=(i-1)*5+j
                local u=blue[k]
                table.insert(units,u)
                place(u,c.x-16,c.y-8+j*2)
                place(red[k],c.x+1,c.y-6+j*2)
            end
            local cost=fake.unitsCalls
            if area then
                local p=order(units,false,c,12)
                table.insert(plans,p)
                for _,m in p.members do
                    positions[m.unit.id]=m.post
                    place(m.unit,m.post.x,m.post.y)
                end
            else
                -- Replay the exact post of each serial in the Hold control.
                for _,u in units do
                    local q=assert(positions[u.id])
                    place(u,q.x,q.y)
                end
                selectOnly(units)
                assert(B.hold(r)==5)
            end
            high=math.max(high,fake.unitsCalls-cost)
            table.insert(groups,units)
        end
        local setup=fake.unitsCalls-prep
        local starts=0
        local t={}
        local function start(_,_,req)
            assert(not t.probe)
            starts+=1
            t.probe=req.ray
            return true
        end
        local calls,writes,peak=fake.unitsCalls,fake.writes,0
        for tick=1,600 do
            local before=fake.unitsCalls
            step(1,1/60)
            if t.probe then r.areaProbe.result="open" t.probe=nil end
            A.probe(r,t,player,start)
            assert(starts<=tick)
            peak=math.max(peak,fake.unitsCalls-before)
        end
        for _,p in plans do assert(#p.members==5) end
        for _,line in groups do
            for _,u in line do
                assert(u.target and u.target.side==2 and not u.move and u.holding)
                if area then assert(A.permits(r,u,u.target) and u.order.area) end
            end
        end
        local mean=(fake.unitsCalls-calls)/600
        print(string.format("INFO P4 40v40 %s setup %d worst order %d mean %.2f peak %d writes %d optional starts %d",
            if area then "area" else "hold",setup,high,mean,peak,fake.writes-writes,starts))
        reset()
        return mean,peak
    end
    local cost,top=dense(true)
    local base,peak=dense(false)
    assert(cost<base+25 and top<peak+160)
    print("PASS P4 eight squads in 40v40 acquire only eligible visible contacts and drain on reset")
end

do
    local u,v,a,b=field(2,1)
    u.role,v.role=2,3
    a.nativeAlly,b.nativeAlly=true,true
    place(v,39)
    local tasks=fake.attacks
    local p=order({u},true)
    simulate(p,105)
    assert(p.phase=="Observe" and not p.completed and not p.quiet and a.friendReads and fake.attacks==tasks)
    assert(F.set(r,1,2,1))
    simulate(p,70)
    assert(p.completed and u.order.kind=="Defend")
    reset()
    print("PASS P4 deferred Police/SWAT conflict permits neither an RTS attack nor a false sweep completion")
end

do
    local u=field(2,0)
    local p=order({u},true)
    simulate(p,44)
    assert(p.phase=="Observe" and p.quiet)
    u.nextRead=r.now+3
    step(20)
    assert(not p.quiet and not p.completed)
    step(40)
    assert(not p.completed)
    step(36)
    assert(p.completed)
    reset()
    print("PASS P4 an observation gap resets quiet time and requires fresh reads before handoff")
end

do
    local u=field(2,0)
    local p=order({u},false)
    step(3)
    local m=p.members[1]
    local initial=m.post
    fake.route=2 step(16)
    assert(m.retry and not m.posted and m.post~=initial)
    fake.route=nil simulate(p,10)
    assert(m.posted and u.order.area==m and not u.move)
    place(u,m.post.x+4,m.post.y)
    fake.occupied=2 step(20) fake.occupied=nil
    assert(u.order.kind=="Stop" and not r.areas)
    reset()
    print("PASS P4 a blocked post gets one alternate, later lost ground ends in Stop without retry loops")
end

do
    local u,v=field(2,1)
    local objective=require("area_objective")
    local scoring=assert(objective.start(r,{mode="Capture",center=center,radius=14,side=1,goal=3,limit=60}))
    place(v,39)
    actor(v.handle).hidden=true
    local p=order({u},true)
    for _=1,100 do
        simulate(p,1)
        objective.tick(scoring,r)
    end
    assert(p.completed and scoring.status=="active" and scoring.progress==0 and scoring.opposing==1)
    reset()
    print("PASS P4 an unseen hostile contests scenario scoring independently of a completed tactical search")
end

do
    field(40,0)
    local plans={}
    for n=1,8 do
        local a=(n-1)*math.pi/4
        local members={}
        for i=1,5 do table.insert(members,r.units[5*(n-1)+i]) end
        local c={x=12+math.cos(a)*34,y=20+math.sin(a)*34,z=5}
        table.insert(plans,order(members,false,c,12))
    end
    for i=1,45 do
        for _,p in plans do arrive(p) end
        step(1,1/60)
    end
    local t={}
    local first,requests={},0
    local function start(_,_,req)
        assert(not t.probe)
        t.probe=req.ray
        requests+=1
        local plan=req.member.plan
        first[plan]=first[plan] or requests
        return true
    end
    local writes=fake.writes
    for tick=1,300 do
        if t.probe then r.areaProbe.result="open" t.probe=nil end
        A.probe(r,t,player,start)
        assert(requests<=tick)
        step(1,1/60)
    end
    for _,p in plans do
        assert(first[p] and first[p]<=8)
        for _,m in p.members do
            assert(m.posted and not m.upgraded and not m.unit.move)
        end
    end
    assert(requests<=240 and requests>=200 and writes==fake.writes,requests)
    print("INFO P4 eight quiet squads, "..requests.." optional probe starts over 300 ticks, zero task writes")
    reset()
    print("PASS P4 forty guards rotate cover work across eight squads without starving later orders or starting concurrent probes")
end

do
    local u,v,a,b=field(2,1)
    place(v,80)
    local p=order({u},true,center,25)
    simulate(p,20)
    assert(p.phase=="Observe")
    local dx,dy=u.pos.x-center.x,u.pos.y-center.y
    local k=24/math.sqrt(dx*dx+dy*dy)
    place(v,center.x-dx*k,center.y-dy*k)
    step(75)
    assert(not p.completed and not u.target and not p.quiet and a.order=="hold",p.phase)
    b.hidden=true
    simulate(p,75)
    assert(p.completed)
    reset()
    print("PASS P4 visible opposition beyond K17 range delays the all-clear without extending engagement distance")
end

do
    local u,v=field(2,0)
    local p=order({u},false)
    simulate(p,7)
    assert(require("rts_infantry").firePolicy(r,{u},true,false))
    step(5)
    assert(not r.areas and u.order.kind=="Stop" and u.freeFire and not u.move)
    reset()
    print("PASS P4 explicit free-fire group change retires the area order without restoring old diplomacy")
end

do
    local u=field(2,0)
    local p=order({u},false)
    simulate(p,7)
    local t=Terrain.new(-1)
    local delay=world.delay
    world.delay=2
    A.probe(r,t,player,Terrain.cover)
    local ray=assert(t.probe)
    assert(ray.cover)
    R.reset(r)
    assert(not r.areaProbe and not r.areas)
    Terrain.clear(t)
    local writes=fake.writes
    for _=1,5 do Terrain.tick(t,player,nil,0.1) end
    assert(fake.writes==writes and not t.point and not t.probe and not ray.cover.result)
    world.delay=delay
    for _=1,10 do R.tick(r,origin,0.1) end
    assert(not r.cleaning and not next(fake.actors) and fake.issued==fake.releases)
    print("PASS P4 field reset drains a delayed cover ray without restoring discarded orders or writing a new marker")
end

fake.ground,fake.loaded=ground,loaded
