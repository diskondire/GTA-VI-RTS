-- Real script-side recorder, deterministic native observations. Never feed
-- the detector a hand-authored incident or use a task as proof of a shot.
local Trace,R,B,O,F=require("rts_telemetry"),require("rts_roster"),require("rts_battle"),require("rts_orders"),require("rts_factions")
local origin={x=10,y=20,z=5}
local ground,loaded=fake.ground,fake.loaded
fake.ground,fake.loaded=5,true
local function field(n)
    local r=R.new()
    r.staging,r.automatic=true,true
    local function frames(count,dt)
        for _=1,count do R.tick(r,origin,dt or 0.1) B.tick(r,nil,false) end
    end
    for i=1,n do
        R.enqueue(r,if i%2==0 then 2 else 1,{x=14+math.floor((i-1)/8)*3,y=8+(i%8)*3,z=5})
    end
    frames(10*n)
    assert(#r.units==n and not R.busy(r),r.status.." units "..#r.units)
    r.staging=nil
    frames(1)
    assert(r.fighting and not r.trace)
    return r,frames
end
local function clear(r)
    R.reset(r)
    assert(not r.trace)
    for _=1,6 do R.tick(r,origin,0.1) end
    assert(not r.cleaning and not unexpected and not next(fake.actors) and not next(fake.requests))
end
local r,frames=field(4)
local u,v,w=table.unpack(r.units)
local alt=r.units[4]
local a,b,c=actor(u.handle),actor(v.handle),actor(alt.handle)
local function restart()
    if r.trace then Trace.toggle(r) end
    Trace.toggle(r)
    assert(r.trace)
    a.x,a.y,a.fx,a.fy,a.ammo,a.order,a.target,a.observed=0,0,1,0,100,nil,nil,nil
    a.firing,a.reloading,a.ragdoll=nil,nil,nil
    b.x,b.y,b.hidden,c.x,c.y,c.hidden=6,0,nil,20,0,nil
    u.pos,v.pos,alt.pos={x=0,y=0,z=5},{x=6,y=0,z=5},{x=20,y=0,z=5}
    u.order,u.advance,u.target,u.move=nil,nil,nil,nil
end
local function sample(dt)
    r.now+=dt or 0.44
    r.trace.cursor=0
    local writes=fake.writes
    local first=#logs+1
    Trace.tick(r)
    assert(r.trace and fake.writes==writes and not unexpected)
    if #logs<first then return end
    local row=logs[first]
    assert(#row<=255 and row:find("sample t=",1,true) and row:find(" id=1 ",1,true),row)
    assert(not row:find(u.handle,1,true) and not row:find(v.handle,1,true))
    return row
end
local function incident(kind)
    assert(r.trace.incidents==1,kind.." incidents "..r.trace.incidents.." "..logs[#logs])
    assert(logs[#logs]:find("kind="..kind.." ",1,true),logs[#logs])
end
local before,cost=#logs,fake.unitsCalls
Trace.tick(r)
assert(#logs==before and fake.unitsCalls==cost)
restart()
a.observed=string.rep("D",16)
u.target=v
local row=sample()
assert(logs[#logs]:find("role=1 variant=1 personality=3456789123 cop=0",1,true))
assert(row:find(" r=1 i=1",1,true) and not row:find(u.model,1,true))
assert(row:find("a=2 n=? b=2",1,true) and row:find("c=1.00 l=1 k=0",1,true),row)
a.observed=v.handle
a.hp,a.firing,a.speed,a.ammo=123,true,3.4,97
row=sample()
assert(row:find("v=3.40 hp=123",1,true) and row:find("a=2 n=2",1,true)
    and row:find("ammo=97 x=1",1,true),row)
assert(not u.shot and u.hp~=123 and u.fire.reserve~=97)
a.hp=150
do
    restart()
    a.noPersonality=true
    assert(sample() and logs[#logs]:find("personality=? cop=0",1,true))
    a.noPersonality=nil
    local before=#logs
    sample()
    assert(#logs==before+1,"profile must only be observed once")
end
print("PASS opt-in observer reads actual positions, target match, speed, facing, shot, ammo and HP without changing gameplay")

restart()
for _=1,6 do sample() end
incident("inactive")
for _=1,9 do sample() end
assert(r.trace.incidents==1,"duplicate alert")
restart()
for _,x in {0,3,5,8} do a.x=x sample() end
incident("missed")
restart()
-- The closest opponent is behind cover. Observe a second, visible peer
-- without assigning that peer, or hiding the real assignment if it changes.
b.hidden=true
c.x,alt.pos.x=8,8
sample()
for _=1,6 do sample() end
incident("inactive")
assert(logs[#logs]:find("peer=4 ",1,true))
assert(not u.target)
u.target=v
row=sample()
assert(row:find(" a=2 ",1,true) and row:find(" b=2 ",1,true))
print("PASS an occluded bystander cannot mask every diagnostic sightline, assigned opponent takes priority")
restart()
O.replace(u,"Attack Move")
u.move,u.advance={},{}
for _,x in {0,3,5,8} do a.x=x sample() end
incident("overrun")
restart()
O.replace(u,"Attack Move")
u.advance,u.target,a.target,a.order={},v,v.handle,"attack"
sample()
u.move,u.target,a.target,a.order={},nil,nil,"move"
sample()
incident("interruption")
restart()
for _,target in {v,alt,v,alt} do u.target=target sample() end
incident("oscillation")
restart()
u.target,a.target,a.order=v,v.handle,"attack"
for _=1,12 do sample() end
incident("dry")
print("PASS six candidate incidents from timed real sampler inputs, with duplicate suppression")

restart()
-- Recreate the close contact with real snapshot reads. Transient sight
-- loss and stale or contradictory observations must not assert a pass.
for _,case in {"lost","no sight","short","restored","weapon","no match","shot","unknown","gap","ammo","moved","hold","patrol","first","drop","late","prior fault"} do
    restart()
    O.replace(u,if case=="patrol" then "Patrol" else "Attack Move")
    u.advance,u.target,a.target,a.order={},v,v.handle,"attack"
    a.observed=v.handle
    if case=="hold" then u.discipline="holdfire" end
    b.hidden=case=="no sight"
    if case=="first" then a.fx=-1 end
    sample(0.22)
    if case=="late" or case=="prior fault" then
        a.fx=-1
        if case=="prior fault" then fault="PED::GET_CURRENT_TARGET_FOR_PED" end
        sample(0.22)
        fault=""
        sample(0.22)
    end
    a.fx,b.hidden=-1,true
    for i=1,(if case=="short" then 5 else 7) do
        if case=="restored" and i==4 then b.hidden=false end
        if case=="weapon" and i==4 then u.weapon+=1 end
        if case=="no match" then a.observed=alt.handle end
        if case=="shot" and i==4 then a.firing=true end
        if case=="unknown" and i==4 then fault="PED::GET_CURRENT_TARGET_FOR_PED" end
        if case=="ammo" and i==4 then a.ammo-=1 end
        if case=="moved" then u.move={} end
        if case=="drop" and i==4 then a.order=nil end
        sample(if case=="gap" and i==4 then 0.8 elseif case=="hold" then 0.44 else 0.22)
        fault=""
        a.order,a.firing="attack",nil
    end
    if case=="lost" or case=="late" then
        assert(r.trace.incidents==1 and r.trace.tracks[u].cooldown.turnaway,case)
    else
        assert(r.trace.incidents==0,case)
    end
    if case=="weapon" then u.weapon-=1 end
    u.discipline=nil
end
print("PASS close assigned facing loss needs continuous native target, combat, earlier sight and no weapon activity")

-- Two survivors have just received Stop, Move and explicit Attack. Preserve
-- their earlier lifetime shot flags, but observe this new engagement afresh.
do
    local priorSpeed,priorShot,priorSpent=a.speed,u.shot,u.spent
    local function still()
        restart()
        O.replace(u,"Attack")
        u.target,u.shot,u.spent=v,true,true
        a.hp,a.speed,a.down,a.wounded,a.dying=150,0,false,false,false
        a.fx,b.hidden=-1,true
    end
    still()
    for _=1,5 do sample() end
    assert(r.trace.incidents==0)
    sample()
    incident("stationary")
    for _=1,8 do sample() end
    assert(r.trace.incidents==1)
    still()
    a.fx,b.hidden=1,false
    for _=1,6 do sample() end
    incident("stationary")
    assert(u.shot and u.spent and u.target==v and u.order.kind=="Attack")
    print("PASS stationary armed nonresponse after an explicit order is observed independently of lifetime shots and sight")

    for _,combat in {true,false} do
        still()
        if combat then a.order,a.target,a.observed="attack",v.handle,v.handle end
        sample()
        a.hp=122
        for _=1,4 do sample() end
        assert(r.trace.incidents==0)
        sample()
        incident("hurtquiet")
        assert(logs[#logs]:find("since="..string.format("%.2f",r.now-4*0.44),1,true))
    end
    for _,case in {"stop","move","holdfire","returnfire","paused","order","weapon","peer",
        "gap","blind hold","unknown sight","unknown combat","unknown target","unknown injury",
        "unknown hp","unknown speed","shot","ammo","reload","ragdoll","dying","wounded","down",
        "no ammo","speed","position","height","ally","law","unequipped","holstered","out","controller shot"} do
        still()
        sample()
        a.hp=122
        local oldLast=u.fire.last
        for i=1,5 do
            if i==3 then
                if case=="stop" then O.replace(u,"Stop")
                elseif case=="move" then O.replace(u,"Move") u.move={}
                elseif case=="holdfire" or case=="returnfire" then u.discipline=case
                elseif case=="paused" then u.order.readyAt=r.now+10
                elseif case=="order" then O.replace(u,"Attack")
                elseif case=="weapon" then u.weapon+=1
                elseif case=="peer" then u.target=alt
                elseif case=="blind hold" then O.replace(u,"Hold")
                elseif case=="unknown sight" then fault="ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY"
                elseif case=="unknown combat" then fault="PED::IS_PED_IN_COMBAT"
                elseif case=="unknown target" then a.observed=alt.handle
                elseif case=="unknown injury" then fault="PED::_IS_INCAPACITATED"
                elseif case=="unknown hp" then fault="ENTITY::GET_ENTITY_HEALTH"
                elseif case=="unknown speed" then fault="ENTITY::GET_ENTITY_SPEED"
                elseif case=="shot" then a.firing=true
                elseif case=="ammo" then a.ammo-=1
                elseif case=="reload" then a.reloading=true
                elseif case=="ragdoll" then a.ragdoll=true
                elseif case=="dying" then a.dying=true
                elseif case=="wounded" then a.wounded=true
                elseif case=="down" then a.down=true
                elseif case=="no ammo" then a.ammo=0
                elseif case=="speed" then a.speed=1.2
                elseif case=="position" then a.x+=1
                elseif case=="height" then a.z+=1
                elseif case=="ally" then assert(F.set(r,1,2,1))
                elseif case=="law" then u.role,v.role,a.nativeAlly,b.nativeAlly=2,3,true,true
                elseif case=="unequipped" then u.equipping=true
                elseif case=="holstered" then u.holstered=true
                elseif case=="out" then u.outSince=r.now
                elseif case=="controller shot" then u.fire.last=r.now+0.1 end
            end
            if u.outSince or u.equipping then
                r.now+=0.18
                r.trace.cursor=0
                Trace.tick(r)
                assert(not r.trace.tracks[u])
                u.outSince,u.equipping=nil,nil
                sample(0.26)
            else
                sample(if case=="gap" and i==3 then 0.9 else 0.44)
            end
            fault=""
            a.speed,a.firing,a.ragdoll,a.reloading=0,nil,nil,nil
            a.dying,a.down,a.wounded,a.observed=false,false,false,nil
        end
        assert(r.trace.incidents==0,case)
        if case=="weapon" then u.weapon-=1 end
        if case=="height" then a.z-=1 end
        u.role,v.role,a.nativeAlly,b.nativeAlly=nil,nil,nil,nil
        u.discipline,u.equipping,u.outSince,u.holstered,u.fire.last=nil,nil,nil,nil,oldLast
        assert(F.set(r,1,2,5))
    end
    print("PASS silent damage candidates require a continuous actionable interval after a measured HP drop")

    -- A mobile combat task can be active throughout sight loss and a long
    -- turn. A later fast casualty is not a second failure to respond.
    local function active(auto)
        still()
        if auto then O.clear(u) end
        a.fx,a.speed,a.order,a.target,a.observed=1,2.4,"attack",v.handle,v.handle
        b.hidden=false
    end
    for _,case in {"manual","auto","brief","one","shot","ammo","native","gap","switch","damage",
        "hold","route","unknown","far","no sight","idle","reload","down"} do
        active(case=="auto")
        b.x=if case=="auto" then 12 else 19
        b.hidden=case=="no sight"
        for _=1,(if case=="one" then 1 else 3) do sample(0.41) end
        b.hidden=true
        for i=1,4 do
            if i==3 then
                if case=="shot" then a.firing=true
                elseif case=="ammo" then a.ammo-=1
                elseif case=="native" then a.observed=alt.handle
                elseif case=="switch" then O.replace(u,"Attack")
                elseif case=="damage" then a.hp=130
                elseif case=="hold" then u.discipline="holdfire"
                elseif case=="route" then u.move={}
                elseif case=="unknown" then fault="ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY"
                elseif case=="idle" then a.order=nil
                elseif case=="reload" then a.reloading=true
                elseif case=="down" then a.ragdoll=true end
            end
            sample(if case=="gap" and i==3 then 0.9 else 0.41)
            a.order,a.firing,a.observed,a.reloading,a.ragdoll="attack",nil,v.handle,nil,nil
            u.discipline,u.move,fault=nil,nil,""
        end
        if case=="auto" then
            b.x=9
            sample(0.41)
            for _=1,6 do sample(0.17) end
        end
        if case=="far" then b.x=30 end
        a.fx=-1
        for _=1,(if case=="brief" then 3 elseif case=="auto" then 8 else 4) do
            sample(if case=="auto" then 0.17 else 0.41)
        end
        if case=="manual" or case=="auto" then
            assert(r.trace.incidents==1 and r.trace.tracks[u].cooldown.silentturn,case)
        else
            assert(r.trace.incidents==0,case)
        end
    end
    print("PASS active silent turns require prior forward sight, continuous native assignment and an extended blind turn")

    for _,case in {"visible","flicker","rapid loss","brief","sprint","shot","reload","blind","injury"} do
        active(true)
        sample()
        a.hp=118
        for i=1,(if case=="brief" then 5 else 7) do
            b.hidden=(case=="flicker" and i==3) or (case=="blind" and i>=3 and i<=5)
            if i==4 then
                if case=="rapid loss" then a.hp=63
                elseif case=="sprint" then a.speed=5
                elseif case=="shot" then a.firing=true
                elseif case=="reload" then a.reloading=true
                elseif case=="injury" then a.speed,a.wounded=0,true end
            end
            sample(0.41)
            a.firing,a.reloading=nil,nil
        end
        if case=="visible" or case=="flicker" then
            assert(r.trace.incidents==1 and r.trace.tracks[u].cooldown.hurtquiet,case)
        else
            assert(r.trace.incidents==0,case)
        end
    end
    a.hp,a.speed,u.shot,u.spent,a.wounded=150,priorSpeed,priorShot,priorSpent,nil
    print("PASS moving hurtquiet needs sustained matched combat, stable post-hit HP and repeated unobstructed sight")
end

restart()
local first={point={x=30,y=20,z=5},attack=true}
local second={point={x=40,y=20,z=5},attack=true}
assert(O.route(u,first,false))
assert(O.route(u,second,true))
for _=1,4 do sample() end
assert(O.arrive(u,r.now))
u.order.readyAt=nil
for _=1,4 do sample() end
assert(r.trace.incidents==0)
print("PASS a queued route changing leg clears the diagnostic history without changing order identity")

for _,case in {"Move","Stop","blind","behind","firing","ammo","reload","ragdoll","gap","unknown","police","ally","death","switch"} do
    restart()
    if case=="Move" then O.replace(u,"Move") u.move={}
    elseif case=="Stop" then O.replace(u,"Stop")
    elseif case=="blind" then b.hidden,c.hidden=true,true
    elseif case=="behind" then a.fx=-1
    elseif case=="firing" then a.firing=true
    elseif case=="reload" then a.reloading=true
    elseif case=="ragdoll" then a.ragdoll=true
    elseif case=="unknown" then fault="ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY"
    elseif case=="police" then u.role,v.role,a.nativeAlly,b.nativeAlly=2,3,true,true
    elseif case=="ally" then assert(F.set(r,1,2,1))
    elseif case=="death" then b.hp=0 end
    for i=1,9 do
        if case=="switch" and i%4==0 then O.replace(u,"Hold") end
        if case=="ammo" then a.ammo-=1 end
        row=sample(if case=="gap" and i%4==0 then 1.5 else 0.44)
        if case=="unknown" then assert(row:find(" l=? ",1,true),row) end
    end
    assert(r.trace.incidents==0,case)
    u.role,v.role,a.nativeAlly,b.nativeAlly=nil,nil,nil,nil
    b.hp=150
    assert(F.set(r,1,2,5))
    fault=""
end
restart()
for _,target in {v,alt,v,alt} do u.target=target a.ammo-=1 sample() end
assert(r.trace.incidents==0)
print("PASS intentional orders, combat activity, unknown reads, police conflict, policy, death and gaps suppress false incidents")

restart()
u.target=v
v.vehicleWait=r.now
for _=1,7 do row=sample() end
assert(row:find(" a=? ",1,true) and row:find(" b=4 ",1,true) and r.trace.incidents==0)
v.vehicleWait=nil
local coords=actorNatives["ENTITY::GET_ENTITY_COORDS"]
actorNatives["ENTITY::GET_ENTITY_COORDS"]=function(sig,handle,...)
    if handle==v.handle then error("peer position missing") end
    return coords(sig,handle,...)
end
row=sample()
assert(row:find(" a=2 ",1,true) and row:find(" b=2 q=? ",1,true) and r.trace.incidents==0)
actorNatives["ENTITY::GET_ENTITY_COORDS"]=coords
restart()
fault="PED::GET_CURRENT_TARGET_FOR_PED"
row=sample()
assert(row:find(" n=? ",1,true))
fault="ENTITY::GET_ENTITY_FORWARD_VECTOR"
row=sample()
assert(row:find(" f=? ",1,true) and row:find(" c=? ",1,true))
fault="ENTITY::IS_ENTITY_A_PED"
r.now+=1
Trace.tick(r)
assert(not r.trace and logs[#logs]:find("reason=fault",1,true) and not r.cleaning)
fault=""
print("PASS lost visibility data preserves actor IDs, unknown assignment mutes incidents, probe faults isolate the recorder")

restart()
b.owned=false
assert(sample()==nil and r.trace.skipped==1)
b.owned=true
local old=fake.actors[u.handle]
fake.actors[u.handle]=nil
assert(sample()==nil and not u.gone and r.trace.skipped==2)
fake.actors[u.handle]=old
for _=1,64 do sample(0.19) end
assert(#r.trace.tracks[u].rows<=32)
r.trace.samples=4797
r.now+=0.4
Trace.tick(r)
assert(not r.trace and logs[#logs]:find("reason=limit",1,true))
Trace.toggle(r)
local enabled=r.trace
clear(r)
assert(enabled and not r.trace)
print("PASS ownership failure, missing actor, bounded history, automatic capture limit and cleanup isolation")

r,frames=field(80)
frames(30,1/60)
local selected=r.units[80]
selected.selected=true
local function run(ticks)
    local n,total,maxCalls,start=0,0,0,#logs
    for _=1,ticks do
        r.now+=1/60
        local c,lines=fake.unitsCalls,#logs
        Trace.tick(r)
        local delta=fake.unitsCalls-c
        if delta>0 then n+=1 end
        maxCalls=math.max(maxCalls,delta)
        total+=delta
        assert(#logs-lines<=2 and not unexpected)
    end
    for i=start+1,#logs do assert(#logs[i]<=255) end
    return n,total,maxCalls
end
assert(run(120)==0)
Trace.toggle(r)
local n,total,peak=run(600)
local seen=0
for _,h in r.trace.tracks do seen+=1 assert(#h.rows<=32) end
print(string.format("INFO trace 40v40 selected, %d actors, %d probes/10s, %.2f extra reads/tick, peak %d",seen,n,total/600,peak))
assert(peak<=40 and total/600<=14 and n<=250 and seen==80 and #r.trace.tracks[selected].rows>=8)
Trace.toggle(r)
selected.selected=nil
local observer=r.units[1]
local idle=actor(observer.handle)
idle.order="dropped"
idle.fx,idle.fy=0,1
assert(observer.target==r.units[2])
Trace.toggle(r)
local first=#logs
n,total,peak=run(600)
local flagged,lastAt=0,-math.huge
for i=first+1,#logs do
    if logs[i]:find("incident ",1,true) and logs[i]:find(" id=1 ",1,true)
        and logs[i]:find("kind=inactive",1,true) then
        local at=tonumber(logs[i]:match(" t=([%d.]+)"))
        assert(at-lastAt>=6,"duplicate warning before cooldown")
        flagged+=1
        lastAt=at
    end
end
assert(flagged>=1 and flagged<=2,"lost or repeated idle contact in dense battle")
seen=0
for _ in r.trace.tracks do seen+=1 end
assert(peak<=40 and total/600<=14 and n<=250 and seen==80)
print(string.format("INFO trace 40v40 unselected, %d actors, %d probes/10s, %.2f extra reads/tick, peak %d",seen,n,total/600,peak))
clear(r)
fake.ground,fake.loaded=ground,loaded
print("PASS dense 40v40 capture visits all actors, prioritises selection, bounds samples and adds no inactive reads")
