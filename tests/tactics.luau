-- Execute the real scheduler with the same passive mocks as firefights.
local T,Trace,I=require("rts_tactics"),require("rts_telemetry"),require("rts_infantry")
local function cycle(name)
    check("fire cycle",B.cycle(r),name)
end
local function seek(u,x,yaw)
    return B.point(r,origin,{squad={u},x=x,y=20,z=5,yaw=yaw,seek=true})
end

do
    local u,v,a=field(3,1)
    local friend=r.units[3]
    step(5)
    assert(u.target==v and friend.target==v)
    B.target(r,{u},v)
    assert(u.manual and u.order.kind=="Attack")
    cycle("Hold fire")
    assert(not u.fire and not u.target and not u.order and not u.manual and a.order=="hold")
    B.target(r,{u},v)
    step(70)
    assert(not u.target and a.order=="hold" and friend.target==v and v.target)
    friend.selected=true
    assert(T.selection({u,friend})=="mixedfire")
    local shot=friend.fire
    cycle("Fire at will")
    assert(not u.discipline and friend.fire==shot)
    step(5)
    assert(u.target==v and u.group==301 and friend.group==301 and v.group==302)
    clear()
    print("PASS Fire Cycle interrupts manual combat, suppresses reacquisition and normalizes mixed squads without disturbing a firing teammate")
end

do
    local u,v,a=field(3,1)
    local friend=r.units[3]
    local mate=actor(friend.handle)
    step(6)
    local current,writes=u.fire,fake.writes
    v.selected=true
    assert(not B.cycle(r))
    v.selected=nil friend.selected=true
    for _,case in {"ownership","model","seated","group","change","equip","staging","vehicle","dying","entry","cleanup"} do
        local key,value=mate.model,friend.id
        if case=="ownership" then mate.owned=false
        elseif case=="model" then mate.model="unknown"
        elseif case=="seated" then mate.seated=true
        elseif case=="group" then mate.group=307
        elseif case=="change" then O.replace(friend,"Hold") friend.id=99
        elseif case=="equip" then friend.equipping=true
        elseif case=="staging" then r.staging=true
        elseif case=="vehicle" then friend.vehicleWait=r.now
        elseif case=="dying" then friend.outSince=r.now
        elseif case=="entry" then friend.move={entry=true}
        else r.cleaning=true end
        assert(not B.cycle(r) and u.fire==current and not u.discipline and not friend.discipline,case)
        mate.owned,mate.model,mate.seated,mate.group=true,key,nil,friend.group
        friend.id,friend.equipping,r.staging,friend.vehicleWait,friend.outSince,friend.move,r.cleaning=value,nil,nil,nil,nil,nil,nil
        O.clear(friend)
    end
    assert(writes==fake.writes and a.order=="attack")
    clear()
    print("PASS mixed command teams, stale orders, ownership failures and unsafe transitions reject Fire atomically")
end

for _,kind in {"Attack Move","Patrol","Move","Hold","Stop","Garrison"} do
    local u,v,a=field(2,1)
    if kind=="Hold" then B.hold(r)
    elseif kind=="Stop" then B.stop(r)
    elseif kind=="Garrison" then u.inside="test room"
    else issue(u,28,kind) issue(u,36,"Move",true) end
    step(8)
    local o=u.order
    cycle("Hold fire")
    step(10)
    assert(u.order==o and not u.target and not u.fire,kind)
    if o and o.legs then assert(#o.legs==2 and u.move.point.x==28,kind) end
    cycle("Return fire")
    B.target(r,{u},v)
    step(6)
    assert(u.order==o and not u.target,kind)
    cycle("Fire at will")
    step(10)
    if kind=="Stop" or kind=="Move" then assert(not u.target,kind)
    else assert(u.target==v,kind) end
    if kind=="Hold" then assert(u.holding and u.stationary) end
    if kind=="Garrison" then assert(u.inside=="test room" and u.stationary) u.inside=nil end
    clear()
end
print("PASS fire changes retain waypoints, ordinary walks, Patrol, Stop, defensive Hold and Garrison")

for _,hz in {10,30,60} do
    local u,v,a,b=field(2,1)
    place(u,4) place(v,13)
    cycle("Hold fire") cycle("Return fire")
    step(hz,1/hz)
    assert(not u.target and v.target==u and not next(u.defense))
    b.observed=u.handle
    a.hp-=1 b.ammo-=1
    step(hz,1/hz)
    assert(not u.target and not next(u.defense),"HP, ammo and target alone")
    b.observed,b.firing=string.rep("x",16),true
    step(hz,1/hz)
    assert(not next(u.defense) and not u.target,"unknown native target")
    b.observed,b.targetFault=u.handle,true
    step(hz,1/hz)
    assert(not u.target and not next(u.defense),"failed target query")
    b.targetFault,b.hidden=nil,true
    step(hz,1/hz)
    assert(u.defense[v] and not u.target,"no line of sight")
    b.hidden=nil
    step(hz,1/hz)
    assert(u.target==v and u.stationary and a.order=="attack","missing retaliation")
    local attack=u.fire
    step(hz*6,1/hz)
    assert(u.target==v and u.fire==attack,"continued threat should refresh")
    b.firing=nil
    step(hz*6,1/hz)
    assert(not u.target and a.order=="hold" and not u.move and not T.allowed(r,u,v),"expired")
    clear()
end
print("PASS Return Fire needs an observed matching hostile shot, verifies visibility, refreshes and expires at 10, 30 and 60 Hz")

do
    local u,v,a,b=field(3,2)
    local other=r.units[3]
    place(u,3) place(v,11) place(other,4)
    cycle("Hold fire") cycle("Return fire")
    b.observed,b.firing=u.handle,true
    step(12)
    assert(u.target==v and not T.allowed(r,u,other))
    b.firing=nil
    local id,owner,battle=v.id,u.side,r.contenders
    v.id=200 assert(not T.allowed(r,u,v)) v.id=id
    u.side=3 assert(not T.allowed(r,u,v)) u.side=owner
    r.contenders={} assert(not T.allowed(r,u,v)) r.contenders=battle
    local group=v.group
    v.group=307 assert(not T.allowed(r,u,v)) v.group=group
    cycle("Fire at will") cycle("Hold fire") cycle("Return fire")
    step(8)
    assert(not u.target and not next(u.defense),"evidence survived mode replacement")
    b.firing=true step(8)
    assert(u.target==v)
    assert(F.set(r,1,2,3))
    r.policyChanged=true
    step(6)
    assert(not u.target and not r.fighting)
    assert(F.set(r,1,2,5))
    r.policyChanged,b.firing=true,nil
    step(6)
    assert(r.fighting and not u.target)
    clear()
    print("PASS retaliation stays individual, excludes closer non-shooters and rejects stale identities, groups, stance and encounter")
end

do
    local u,v,a,b=field(2,1)
    issue(u,35,"Attack Move") issue(u,45,"Move",true)
    cycle("Hold fire") cycle("Return fire")
    b.observed,b.firing=u.handle,true
    step(14)
    assert(u.target==v and u.advance and not u.move and #u.order.legs==2)
    b.firing=nil step(58)
    assert(not u.target and u.move and u.move.point.x==35 and #u.order.legs==2)
    B.stop(r)
    b.firing=true step(16)
    assert(not u.target and not u.advance and u.order.kind=="Stop" and not next(u.defense))
    clear()
    print("PASS a defensive Attack Move resumes the exact interrupted queue and Stop overrides fresh shots")
end

do
    local u,v,a,b=field(2,1)
    assert(I.firePolicy(r,{u},true,true))
    cycle("Hold fire")
    step(24)
    assert(u.rampage and u.freeFire and not u.street and not u.target and not u.reported)
    assert(not seek(u,25))
    cycle("Return fire") step(10)
    assert(not u.street and not u.target and u.rampage)
    assert(I.firePolicy(r,{u},false,false))
    step(6)
    assert(not u.rampage and not u.freeFire and u.discipline=="returnfire")
    clear()
    print("PASS fire restrictions cover Rampage and street targeting independently of engagement policy")
end

do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,7) a.fx,a.fy=1,0
    local first=#logs+1
    cycle("Hold fire") Trace.toggle(r)
    step(40)
    local function latest()
        local rows=r.trace.tracks[u].rows
        return rows[#rows]
    end
    assert(latest().mode=="H" and not latest().watch and not latest().permitted)
    cycle("Return fire") step(38)
    assert(latest().mode=="R" and not latest().watch and not latest().permitted)
    for i=first,#logs do
        local line=logs[i]
        if line:find("[RTS Trace] incident ",1,true) and line:find(" id=1 ",1,true) then error(line) end
    end
    b.firing,b.observed=true,u.handle
    step(9)
    assert(latest().permitted and latest().watch and u.target==v)
    cycle("Fire at will") step(7)
    assert(latest().mode=="W" and latest().watch)
    clear()
    print("PASS intentional silence suppresses inactive and walk-past alerts, confirmed retaliation restores incident checks")
end

for _,yaw in {0,math.pi/2,math.pi,math.pi*1.5} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,24)
    O.replace(v,"Stop")
    b.hidden=true
    local moves=fake.moves
    assert(seek(u,24,yaw)==1)
    local o=u.order
    local count,why=B.point(r,origin,{squad={u},x=35,y=20,z=5,append=true})
    assert(count==0 and why=="Finish or replace Seek" and o==u.order)
    for i,offset in {0,-8,8,0} do
        assert(u.move and u.advance and not u.target and u.order==o and o.kind=="Seek")
        local p=u.move.point
        assert(math.abs(p.x-24-offset*math.cos(yaw))<0.01 and math.abs(p.y-20-offset*math.sin(yaw))<0.01)
        a.x,a.y=p.x,p.y
        step(4)
    end
    b.hidden=nil step(12)
    assert(not u.target and not u.move and u.order.kind=="Stop" and not u.advance and fake.moves==moves+4)
    clear()
end
print("PASS Seek walks the four validated formation legs in each camera orientation, rejects appends and ends stopped")

for _,case in {"too far","held","return","indoor","rampage","seat","holster","unselected","stale","foreign","mixed","probe"} do
    local u,v,a=field(2,1)
    B.stop(r)
    local o=u.order
    local p={squad={u},x=22,y=20,z=5,seek=true}
    if case=="too far" then p.x=100
    elseif case=="held" then cycle("Hold fire")
    elseif case=="return" then cycle("Hold fire") cycle("Return fire")
    elseif case=="indoor" then u.inside="room"
    elseif case=="rampage" then assert(I.firePolicy(r,{u},true,true))
    elseif case=="seat" then u.ride={}
    elseif case=="holster" then u.holstered=true
    elseif case=="unselected" then u.selected=nil
    elseif case=="stale" then p.refs=O.capture(p.squad) p.refs[u].id=47
    elseif case=="foreign" then a.owned=false
    elseif case=="mixed" then p.squad={u,v} v.selected=true
    elseif case=="probe" then fake.loaded=false p.x=64 end
    local writes=fake.writes
    local accepted=B.point(r,origin,p)
    assert((not accepted or accepted==0) and not u.move and not u.target and u.order==o and fake.writes==writes,case)
    a.owned,u.ride,u.inside,u.holstered,fake.loaded=true,nil,nil,nil,true
    clear()
end
print("PASS Seek rejects distant, unstreamed, restricted, stale, unowned, mounted, garrisoned and cross-team dispatch without replacing Stop")

for _,case in {"steep","water","no ground","collision","vehicle","stalled","deadline","drift"} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,20)
    b.hidden=true O.replace(v,"Stop")
    assert(seek(u,52)==1)
    local moves=fake.moves
    if case=="steep" then fake.nz=0.4
    elseif case=="water" then world.water=10
    elseif case=="no ground" then fake.ground=nil
    elseif case=="collision" then fake.loaded=false
    elseif case=="vehicle" then fake.occupied=2
    elseif case=="stalled" then fake.route=2
    elseif case=="deadline" then
        b.hidden=nil step(6) assert(u.target==v)
        a.firing=true
        step(456)
    elseif case=="drift" then a.x,a.y=22,37 end
    if case~="drift" and case~="deadline" and case~="stalled" then a.x,a.y=52,20 end
    step(45)
    assert(u.order and u.order.kind=="Stop" and not u.move and not u.advance and not u.target,case.." "..r.status)
    -- The standard navigation recovery allows one sidestep and one resume.
    check("bounded moves "..case,fake.moves-moves,if case=="stalled" then 2 else 0)
    fake.nz,world.water,fake.ground,fake.loaded,fake.occupied,fake.route=nil,nil,5,true,nil,nil
    b.hidden=nil step(8)
    assert(not u.target and a.order=="hold",case)
    clear()
end
print("PASS unsafe flanks, failed detour, terrain timeout, elapsed deadline and corridor breach all end Seek without automatic pursuit")

do
    local u,v,a,b=field(5,4)
    place(u,0) place(v,22)
    for i=2,5 do
        local p=r.units[i]
        O.replace(p,"Stop")
        if i>2 then place(p,i+2) actor(p.handle).hidden=true end
    end
    assert(seek(u,60)==1)
    step(10)
    assert(not u.target and u.move,"distant contact outside sector")
    local far=r.units[5]
    actor(far.handle).hidden=nil
    step(12)
    assert(u.target==far and not u.move and u.advance)
    actor(far.handle).hidden=true
    a.reloading=true step(20)
    assert(u.target==far and not u.move,"interrupted reload")
    a.reloading=nil step(32)
    assert(u.move and u.move.point.x==60)
    place(u,27) place(v,45)
    step(7)
    assert(u.target==v and not u.move and u.order.seek)
    place(v,1) step(10)
    assert(not u.target and u.move and u.move.point.x==60)
    B.target(r,{u},v)
    assert(u.manual and u.target==v and u.order.kind=="Attack" and not u.advance,"explicit Attack replaces the sector")
    clear()
    print("PASS Seek engages visible local ambushes and sector contacts, protects reloads, releases fleeing contacts and accepts Attack replacement")
end

for _,kind in {"Stop","Hold","Move","Patrol","Attack Move","Fire","Change","Reset"} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,6)
    assert(seek(u,24)==1)
    step(8)
    assert(u.target==v and u.order.seek)
    local sweep=u.order
    if kind=="Reset" then clear() continue end
    if kind=="Fire" then cycle("Hold fire")
    elseif kind=="Stop" then B.stop(r)
    elseif kind=="Hold" then B.hold(r)
    elseif kind=="Change" then sweep.handle="stale"
    else issue(u,37,kind) end
    step(5)
    assert(u.order~=sweep and not (u.order and u.order.seek),kind)
    if kind=="Fire" or kind=="Stop" then assert(not u.move and not u.target and u.order.kind=="Stop",kind)
    elseif kind=="Hold" then assert(u.holding and u.target==v)
    elseif kind=="Change" then assert(not u.advance and not u.move)
    else assert(u.order.kind==kind and u.order.legs[1].point.x==37) end
    clear()
end
print("PASS Seek cancellation, order replacement, cleanup and stale-handle rejection discard every generated waypoint")

do
    local u,v,a,b=field(3,2)
    u.role,v.role=2,3
    a.nativeAlly,b.nativeAlly=true,true
    local other=r.units[3]
    place(u,0) place(v,4) place(other,10)
    O.replace(v,"Stop") O.replace(other,"Stop")
    assert(seek(u,20)==1)
    step(14)
    assert(u.target==other and u.policeWait[v] and a.friendReads==1)
    cycle("Hold fire") cycle("Return fire")
    assert(u.order.kind=="Stop" and not u.target)
    clear()
    print("PASS Seek retains the Police/SWAT conflict guard and takes a visible eligible alternative")
end

-- Pair every returning soldier with one specific aggressor. The observed
-- handle and firing flag come from the fixture, never from the assigned task.
local function dense(enabled)
    field(80,40)
    local blue,red={},{}
    for _,u in r.units do
        local line=if u.side==1 then blue else red
        table.insert(line,u)
        place(u,(if u.side==1 then -1 else 1)*(3+math.floor((#line-1)/8)*2),10+((#line-1)%8)*2)
        u.selected=u.side==1
    end
    cycle("Hold fire") cycle("Return fire")
    for i,v in red do
        local u=blue[i]
        B.target(r,{v},u)
        actor(v.handle).observed=u.handle
        actor(v.handle).firing=true
    end
    if enabled then Trace.toggle(r) end
    local calls,writes,tasks,peak=fake.unitsCalls,fake.writes,fake.attacks,0
    for tick=1,600 do
        local before=fake.unitsCalls
        step(1,1/60)
        peak=math.max(peak,fake.unitsCalls-before)
        if tick==120 or tick==600 then
            for i,u in blue do assert(u.target==red[i] and not u.move and u.stationary and not u.shot) end
        end
    end
    local mean=(fake.unitsCalls-calls)/600
    local total=fake.attacks-tasks
    local changes=fake.writes-writes
    print(string.format("INFO P2B 40v40 returning trace %s, %.2f actor calls/tick, peak %d, %d samples, %d responses",
        tostring(enabled),mean,peak,if r.trace then r.trace.samples else 0,total))
    assert(total==40 and not unexpected)
    for _,v in red do actor(v.handle).firing=false end
    step(360,1/60)
    for i,u in blue do assert(not u.target and not u.move and actor(u.handle).order=="hold" and red[i].target==u) end
    clear()
    return mean,changes,peak
end
do
    local cost,writes,peak=dense(false)
    local traced,changes,high=dense(true)
    assert(changes==writes and traced-cost<=14 and high-peak<=40)
    print("PASS P2B paired 40v40 holds the exact shooters, expires without pursuit and preserves write totals under telemetry")
end

do
    local u,v,a,b=field(2,1)
    cycle("Hold fire") cycle("Return fire")
    step(6)
    b.observed=u.handle
    T.shot(r,v)
    local first=assert(u.defense[v])
    r.now+=0.95
    local reads=fake.unitsCalls
    T.shot(r,v)
    assert(fake.unitsCalls==reads and u.defense[v]==first,"duplicated native audit")
    r.now+=0.1 b.observed=nil
    T.shot(r,v)
    assert(u.defense[v]==first,"unverified refresh")
    r.now+=4.1
    assert(not T.allowed(r,u,v))
    b.observed=u.handle b.firing=true
    assert(F.set(r,1,2,1))
    assert(I.firePolicy(r,{v},true,false))
    step(20)
    assert(v.target==u and not u.target and not next(u.defense),"one-sided Free fire is not reciprocal diplomacy")
    assert(I.firePolicy(r,{u},true,false))
    step(12)
    assert(u.target==v and u.freeFire and v.freeFire and u.discipline=="returnfire")
    clear()
    print("PASS burst sampling never renews on a skipped or missing target and unilateral Free fire preserves the defender's diplomacy")
end

fake.ground,fake.loaded=ground,loaded
