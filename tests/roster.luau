local R=require("rts_roster")
local origin={x=10,y=20,z=5}
local r=R.new()
local function step(n)
    for _=1,n do R.tick(r,origin,0.1) end
    assert(not unexpected and fake.sets==0)
end
local function empty()
    assert(not next(fake.requests) and not next(fake.models) and not next(fake.groups))
    assert(not next(r.models) and #r.jobs==0 and not r.job and not r.placement)
    assert(not next(fake.actors) and #r.units==0 and not r.cleaning and not R.busy(r))
end
local function add(side,x)
    R.enqueue(r,side,{x=x or 15,y=20,z=5})
end
fake.loading=true add(1) step(5)
assert(fake.issued==0 and next(fake.models))
fake.loading=false step(2) fake.delayGun=true step(5)
assert(#r.units==1 and not r.units[1].ready)
fake.delayGun=false step(3)
add(2,20) step(9)
assert(#r.units==2 and r.units[1].id~=r.units[2].id)
for i,u in r.units do
    local a=actor(u.handle)
    assert(u.ready and a.group==300+i and a.equipped and a.ammo==120 and a.order=="hold")
    assert(a.visible and a.alpha==255)
end
assert(fake.relations[301302]==3 and fake.relations[302301]==3 and fake.relations[301301]==1)
R.reset(r) step(1) empty()
print("PASS tracked handles, delayed streaming and equipment, isolated factions, confirmed delete")

local issued=fake.issued
for _,x in {10,56} do add(1,x) step(4) empty() end
for _,case in {{"snap",3},{"snap",0/0},{"occupied",1},{"occupied",2},{"noMesh",true},{"loading",true}} do
    fake[case[1]]=case[2]
    add(1) step(65)
    fake[case[1]]=nil
    empty()
end
assert(fake.issued==issued)
fake.groups[302]=true add(1) step(6)
assert(fake.groups[302] and not fake.groups[301] and fake.issued==issued)
fake.groups[302]=nil
for _,k in {"failed","refuse","delayGun"} do
    fake[k]=true add(1) step(65) fake[k]=nil
    R.reset(r) step(2) empty()
end
print("PASS occupied, out of bounds, bad nav, group collision, model and grant failures")

fake.ground,fake.snap,fake.groupReadMiss=5,8,true
add(1) step(9)
assert(r.units[1].ready and actor(r.units[1].handle).x==15)
R.reset(r) step(1) empty()
fake.snap,fake.noMesh,fake.groupReadMiss=nil,true,nil
for _,case in {{"ground",3},{"ground",0/0},{"nz",0.1},{"occupied",2}} do
    local key=case[1]
    local old=fake[key]
    fake[key]=case[2] add(1) step(6) empty()
    fake[key]=old
end
world.water=5 add(1) step(6) empty() world.water=nil
fake.noMesh,fake.ground=nil,nil
print("PASS precise ground fallback, height, slope, water and independent occupancy checks")

add(1) step(8)
fake.noDraw=true add(2,20) step(21) fake.noDraw=nil
assert(not R.busy(r) and #r.units==1 and r.units[1].ready and r.status:find("Cannot draw"))
R.reset(r) step(3) empty()
print("PASS restricted weapon draw rejects only the affected infantry and preserves prior units")

for _,timeout in {false,true} do
    fake.pending=true add(1) add(2,18) step(5)
    if timeout then step(110) else R.reset(r) end
    step(5)
    assert(r.cleaning and next(fake.requests) and not next(fake.actors))
    local n=fake.deleted
    fake.pending=false step(4) empty()
    assert(fake.deleted==n+1 and fake.issued==fake.releases)
end
print("PASS cancellation and timeout retain late exact results, cancel queued work and release IDs")

add(1) step(8)
local u=r.units[1]
local a=actor(u.handle)
local n=fake.deleted
for _,case in {{"group",999},{"model","other"},{"mission",false},{"owned",false},{"player",true},{"seated",true}} do
    local k=case[1]
    local saved=a[k]
    a[k]=case[2] R.reset(r) step(18)
    assert(r.cleaning and r.attempts==5 and fake.deleted==n)
    a[k]=saved
end
fake.ignoreDelete=true R.reset(r) step(18)
assert(r.cleaning and r.attempts==5 and fake.deleted==n)
fake.ignoreDelete=false R.reset(r) step(1) empty()
print("PASS identity, seating, ownership and deletion failures block unsafe cleanup and allow retry")

for _,case in {{"float",true},{"drift",15}} do
    fake[case[1]]=case[2] add(1) step(8) empty() fake[case[1]]=nil
end
add(1) step(8)
fake.pending=true add(2,21) step(4)
fake.ignoreDelete=true R.reset(r) step(25)
assert(r.attempts==5 and next(fake.requests))
fake.pending=false step(9)
assert(#r.units==2 and not next(fake.requests))
fake.ignoreDelete=false step(9) empty()
print("PASS refused grounding, displaced spawn and late result past a separate cleanup failure")

do
    local offset=require("rts_preview").offset
    local result,release="VISE::_CREATE_RESULT","VISE::_CREATE_RELEASE"
    local oldPoll,oldRelease=actorNatives[result],actorNatives[release]
    local delayed,unknown,failed,unreleased={},{},{},{}
    actorNatives[result]=function(sig,id)
        assert(fake.requests[id])
        if delayed[id] then return 1 end
        if unknown[id] then return 0 end
        if failed[id] then return 3 end
        return oldPoll(sig,id)
    end
    actorNatives[release]=function(sig,id)
        assert(not delayed[id] and not unknown[id])
        if unreleased[id] then return false end
        return oldRelease(sig,id)
    end

    local function group(size,members)
        origin.layout={group=true,side=1,recipe={role=1,gun=1},members=members,n=size,
            x=20,y=20,z=5.8,yaw=0,clicked=R.clock(r)}
        return origin.layout
    end
    local function probe()
        return R.groupStep(r,origin.layout,offset)
    end
    local function send()
        local click=assert(probe())
        local p=click.groupSlot
        p.manual,p.recipe=true,click.recipe
        R.enqueue(r,click.side,p)
        step(1)
        return p
    end
    local function observed()
        -- The editor's Battle.tick reads positions independently of grants.
        for _,u in r.units do if u.ready then u.pos=actor(u.handle) end end
        local click,made=probe()
        assert(not click and made and not R.busy(r))
        origin.layout=nil
        return made
    end
    local function blocked(size)
        local plan=group(size)
        fake.loading=true
        for i=1,size do send() assert(#r.jobs==i) end
        assert(r.models[r.jobs[1].model]==size and not next(fake.requests))
        fake.loading=nil
        step(1)
        local ids={}
        for i,slot in plan.slots do
            local id=slot.job.request
            assert(fake.requests[id] and not delayed[id])
            delayed[id],ids[i]=true,id
        end
        return ids,plan
    end

    -- All five jobs use one model. The bridge returns slot 3 first.
    local ids,plan=blocked(5)
    local model=r.jobs[1].model
    delayed[ids[3]]=nil step(3)
    assert(r.models[model]==4 and fake.models[model] and R.busy(r))
    assert(plan.slots[3].unit==r.units[1] and not probe())
    for _,id in ids do delayed[id]=nil end
    step(1) assert(#r.units==3) -- at most two heavy prepares per tick
    step(3)
    local made=observed()
    assert(#made==5 and made[3]==r.units[1] and not next(fake.models))
    for i,u in made do
        assert(u.handle==string.format("%016d",ids[i]))
        local dx,dy=offset(0,i,0)
        assert(u.pos.x==20+dx and u.pos.y==20+dy)
    end
    assert(logs[#logs]:find("visible 5/5 first") and not logs[#logs]:find("n/a"))
    print("INFO synthetic 100ms roster ticks "..logs[#logs])
    R.reset(r) step(2) empty()
    print("PASS five in-flight requests, shared model lifetime, out-of-order slots and separate visible and kit observations")

    -- The existing squad can be under fire when reinforcements arrive.
    -- One result is already dead, another dies before the K17 draw. Both
    -- must stay in the cleanup ledger without receiving replacement actors.
    ids,plan=blocked(3)
    fake.requests[ids[1]].hp=0
    for _,request in ids do delayed[request]=nil end
    step(1)
    assert(not r.cleaning and plan.slots[1].unit.dead)
    local victim=actor(plan.slots[2].job.unit.handle)
    victim.hp=0
    step(6)
    made=observed()
    assert(#made==1 and made[1]==plan.slots[3].unit and #r.units==3 and not victim.equipped)
    assert(plan.slots[2].unit.dead and fake.issued==ids[3] and not next(fake.requests))
    assert(logs[#logs]:find("kits 1/3 complete n/a"))
    R.reset(r) step(2) empty()
    print("PASS deaths at tracked return and before arming spend their exact slots without respawn or a field reset")

    plan=group(2)
    local stale=probe()
    local fresh=probe()
    stale.groupSlot.recipe=stale.recipe
    R.enqueue(r,stale.side,stale.groupSlot)
    assert(#r.jobs==0)
    fresh.groupSlot.recipe=fresh.recipe
    R.enqueue(r,fresh.side,fresh.groupSlot)
    step(1) send() step(1)
    local delayedSight=actor(plan.slots[1].job.unit.handle)
    fake.requests[plan.slots[2].job.request].offscreen=true
    step(3)
    assert(delayedSight.equipped and plan.slots[1].visible and not plan.slots[2].visible)
    local verified=assert(plan.slots[2].equipped)
    -- A separate terrain probe or UI can keep groupStep out for a while.
    actor(plan.slots[2].unit.handle).offscreen=nil step(12)
    assert(plan.slots[2].visible>verified and plan.slots[2].equipped==verified)
    made=observed()
    assert(#made==2 and logs[#logs]:find("visible 2/2") and logs[#logs]:find("complete 0.600s",1,true))
    R.reset(r) step(2) empty()
    print("PASS superseded terrain results ignored, visibility sampled after grant and equipment measured before UI returns")

    plan=group(2,{{role=1,gun=3},{role=1,gun=1,armor=0}})
    send() send() step(7)
    made=observed()
    assert(#made==2 and not made[2].armor and plan.verifiedKits==0 and logs[#logs]:find("kits 0/2 complete n/a"))
    R.reset(r) step(2) empty()
    print("PASS failed rifle and unverified zero armor requests cannot count as completed kits")

    -- The navmesh snaps slot 2 toward a still pending slot 1. A count of
    -- nearby world actors alone would miss the duplicate dispatch.
    plan=group(3,{{role=2},{role=3},{role=4}})
    send() step(1)
    local id=plan.slots[1].job.request
    delayed[id]=true
    send() fake.snap=-1 step(1) fake.snap=nil
    assert(r.status=="Squad slot occupied" and not plan.slots[2].job and #r.jobs==1)
    local retry=send()
    assert(retry.y==22.25 and retry.recipe.role==3)
    send() step(1)
    fake.requests[plan.slots[3].job.request].offscreen=true
    failed[id],delayed[id]=true,nil
    step(6)
    -- All six remaining terrain retries for the failed slot are blocked.
    for _=1,6 do local c=probe() assert(c and c.recipe.role==2) end
    made=observed()
    assert(plan.skipped==1 and #made==2 and made[1].role==3 and made[2].role==4)
    assert(logs[#logs]:find("visible 1/3") and logs[#logs]:find("last n/a") and logs[#logs]:find("complete n/a"))
    R.reset(r) step(2) empty()
    print("PASS pending nav snap reservations, per-slot blocked ground and tracked failure preserve other roles and partial evidence")

    add(2,15) step(8)
    local original=r.units[1]
    ids,plan=blocked(3)
    delayed[ids[2]]=nil step(3)
    local survivor=assert(plan.slots[2].unit)
    local count=fake.deleted
    origin.layout=nil step(3)
    assert(R.busy(r) and #r.jobs==2 and not r.cleaning)
    delayed[ids[3]],delayed[ids[1]]=nil,nil step(3)
    assert(fake.deleted==count+2 and not R.busy(r) and r.units[1]==original and r.units[2]==survivor)
    plan=group(3)
    fake.loading=true send() send()
    origin.layout=nil step(2) fake.loading=nil
    assert(not R.busy(r) and not next(fake.models) and #r.units==2)
    R.reset(r) step(2) empty()
    print("PASS cancellation drains late exact results and model leases without deleting prior or already deployed soldiers")

    ids,plan=blocked(3)
    origin.layout=nil
    step(112)
    assert(r.cleaning and #r.jobs==3 and next(fake.models))
    delayed[ids[1]],delayed[ids[3]]=nil,nil step(5)
    assert(r.cleaning and #r.jobs==1 and r.job.request==ids[2] and next(fake.models))
    delayed[ids[2]]=nil step(5) empty()
    assert(fake.releases==fake.issued)
    print("PASS cancellation timeout drains all three late requests and holds the shared model to the final result")

    ids,plan=blocked(3)
    delayed[ids[2]]=nil fake.float=true step(1) fake.float=nil
    assert(not r.cleaning and #r.jobs==2 and not next(fake.actors) and not plan.slots[2].job)
    send() step(4)
    assert(plan.slots[2].unit and #r.units==1)
    -- Reset while two requests are unresolved. An invalid status and a
    -- failed release both remain guarded. A later terminal result reopens
    -- the budget without claiming a second copy of the first result.
    delayed[ids[1]],delayed[ids[3]]=nil,nil
    unknown[ids[1]],unreleased[ids[3]]=true,true
    origin.layout=nil
    R.reset(r) step(21)
    assert(r.cleaning and r.attempts==5 and #r.jobs==2 and fake.requests[ids[1]] and fake.requests[ids[3]])
    assert(not next(fake.actors) and next(fake.models))
    unreleased[ids[3]],unknown[ids[1]]=nil,nil step(12) empty()
    assert(fake.releases==fake.issued)
    print("PASS isolated bad grounding, uncertain request status, independent terminal release failure and late reset recovery")

    ids=blocked(3)
    delayed[ids[1]]=nil step(1)
    local lost=actor(r.units[1].handle)
    lost.owned=false
    step(1) assert(r.cleaning and #r.jobs==3)
    origin.layout=nil
    delayed[ids[2]],delayed[ids[3]]=nil,nil step(22)
    assert(r.cleaning and r.attempts==5 and not next(fake.requests) and #r.units==1)
    assert(actor(r.units[1].handle)==lost and not lost.equipped)
    lost.owned=true R.reset(r) step(2) empty()
    assert(fake.releases==fake.issued)
    actorNatives[result],actorNatives[release]=oldPoll,oldRelease
    print("PASS group ownership loss stops grants, retains unsafe actor and drains the remaining exact IDs independently")
end
