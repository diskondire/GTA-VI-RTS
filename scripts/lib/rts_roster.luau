-- One ledger entry per tracked creation. Only a single editor squad can
-- overlap requests. Presets, vehicles, responders and ordinary clicks stay FIFO.
local Factions=require("rts_factions")
local Orders=require("rts_orders")
local I = require("rts_infantry")
local call = vise.native.call
local Entry=require("rts_entry")
local Motor=require("rts_transport")
local Loadout=require("rts_loadout")
local Scout=require("rts_scout")
local Trace=require("rts_telemetry")
local Roster = {}
local maxGroup=5 -- the largest formation supported by the placement preview

function Roster.new()
    return {units={},responders={},vehicles={},queue={},jobs={},models={},groups={},sides=2,relations={},
        fighting=false,serial=0,now=0,status="Ready",attempts=0}
end

function Roster.note(r,message)
    r.status=message
    r.noticeUntil=r.now+1.5
    vise.log("[RTS Units] "..message)
end

function Roster.busy(r)
    return r.placement~=nil or #r.jobs>0 or #r.queue>0 or r.equip~=nil
end

-- Keep the original Blue/Red terrain codes 1..4. The second bank is
-- Green/Violet. Only real side indices cross into combat or transport.
function Roster.code(side,van)
    return side+(if side>2 then 2 else 0)+(if van then 2 else 0)
end

-- Unlike the simulation step, VISE's clock includes time lost to slow frames.
function Roster.clock(r)
    return if vise.time and vise.time.clock then vise.time.clock() else r.now
end

local function sampleVisible(r,slot,h)
    if call("ENTITY::IS_ENTITY_VISIBLE","h->b",h)==true and call("ENTITY::IS_ENTITY_ON_SCREEN","h->b",h)==true then
        slot.visible=Roster.clock(r)
    end
end

-- Probe completion and the HUD can lag a native result by many frames.
-- Sample on the tick that actually verifies each kit, including the last
-- optional equipment job. No visibility call can stop or delay placement.
local function observeSlots(r)
    for _,slot in r.placement.slots do
        local u=slot.unit or (slot.job and slot.job.unit)
        if not u or not u.claimed or u.gone or u.dead then continue end
        if not slot.visible and r.now>=(slot.nextSight or 0) then
            slot.nextSight=r.now+0.05
            pcall(sampleVisible,r,slot,u.handle)
        end
        local kit=slot.recipe
        if not slot.equipped and u.ready and not u.equipping and not u.holstered and u.gun==(kit.gun or 1)
            and (kit.armor==nil or u.armor==kit.armor) then slot.equipped=Roster.clock(r) end
    end
end

local function summary(plan)
    local first,last,equipped,seen,kits=nil,nil,nil,0,0
    for _,slot in plan.slots do
        if slot.visible then
            seen+=1
            first=math.min(first or slot.visible,slot.visible)
            last=math.max(last or slot.visible,slot.visible)
        end
        if slot.equipped then
            kits+=1
            equipped=math.max(equipped or slot.equipped,slot.equipped)
        end
    end
    local function elapsed(t)
        return if t then string.format("%.3fs",t-plan.clicked) else "n/a"
    end
    plan.verifiedKits=kits
    -- Never infer visibility from a create result, or equipment from a grant.
    vise.log(string.format("[RTS Group] side %d visible %d/%d first %s last %s kits %d/%d complete %s",
        plan.side,seen,plan.n,elapsed(first),elapsed(seen==plan.n and last),kits,plan.n,elapsed(kits==plan.n and equipped)))
end

-- Called only when the terrain channel has drained. Each successful probe
-- carries its own slot through Battle.point; a missing enqueue is a blocked
-- probe. Never infer success from roster length or request completion order.
function Roster.groupStep(r,plan,offset)
    if r.cleaning or Factions.locked(r) then return end
    if not plan.slots then
        if Roster.busy(r) then return end
        assert(plan.n>=1 and plan.n<=maxGroup,"Unsupported squad size")
        plan.clicked=plan.clicked or Roster.clock(r)
        plan.slots={}
        for i=1,plan.n do
            local recipe=if plan.members then plan.members[i] else plan.recipe
            plan.slots[i]={plan=plan,recipe=table.clone(recipe or {}),tries=0}
        end
        r.placement=plan
    end
    if plan~=r.placement then return end
    local made={}
    for i,slot in plan.slots do
        local u=slot.unit
        if u then
            if Factions.alive(u) then table.insert(made,u) end
        elseif not slot.job and not slot.skipped then
            if slot.tries>=7 then
                slot.skipped=true
                plan.skipped=(plan.skipped or 0)+1
                continue
            end
            local dx,dy=offset(plan.yaw,i,slot.tries,plan.n,plan.formation)
            slot.tries+=1
            plan.index=i
            local recipe=table.clone(slot.recipe)
            recipe.slot=slot
            slot.probe=recipe
            return {side=Roster.code(plan.side,false),groupSlot={x=plan.x+dx,y=plan.y+dy,z=plan.z-0.8},recipe=recipe}
        end
    end
    if #r.jobs>0 or r.equip then return end
    r.placement=nil
    summary(plan)
    return nil,made
end

local function start(r,j)
    table.insert(r.jobs,j)
    r.job=r.jobs[1] -- compatibility with the HUD's work indicator
end

function Roster.enqueue(r,code,p)
    if r.cleaning or Factions.locked(r) or code<1 or code>8 or code%1~=0 then return end
    local side=(code-1)%2+1+(if code>4 then 2 else 0)
    local recipe=p.recipe or {}
    local slot=recipe.slot
    if slot and (slot.plan~=r.placement or slot.probe~=recipe or slot.job or slot.unit or slot.skipped or slot.plan.side~=side
        or #r.jobs>=maxGroup or (code-1)%4>=2) then return end
    r.sides=math.max(r.sides,side)
    if (code-1)%4>=2 then
        table.insert(r.queue,{side=side,vehicle=true,point=p,model=Motor.model})
        r.status="Van queued"
        return
    end
    local count=0
    for _,list in {r.units,r.queue} do
        for _,u in list do if not u.vehicle and u.side==side then count+=1 end end
    end
    for _,j in r.jobs do if not j.unit and not j.vehicle and j.side==side then count+=1 end end
    r.result=nil
    r.peak=math.max(r.peak or 0,count+1)
    local role=if I.roles[recipe.role] then recipe.role else 1
    local models=I.roles[role].models
    local variant=if role==1 then side-1 else count
    local j={side=side,point=p,role=role,gun=recipe.gun or 1,armor=recipe.armor,
        model=models[variant%#models+1],slot=slot}
    if slot then
        slot.probe,slot.job=nil,j
        start(r,j)
    else table.insert(r.queue,j) end
    r.status="Spawn queued"
end

-- One extra, non-player-controlled patrol uses the same creation queue,
-- but is never a faction, a selectable unit, or a candidate for transport.
function Roster.dispatch(r,p)
    if r.cleaning or r.staging or not r.rampage or Roster.busy(r) or #r.responders>=2 then return end
    local role=I.roles[2]
    local model=role.models[1+#r.responders%#role.models]
    table.insert(r.queue,{responder=true,side=9,point=p,role=2,model=model,gun=1})
    return true
end

local function finish(r,j)
    if j.request then
        assert(j.terminal,"Unresolved request release")
        assert(call("VISE::_CREATE_RELEASE","u32->b",j.request),"Request release failed")
        j.request=nil
    end
    if j.loading then
        if r.models[j.model]==1 then
            call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",j.model)
            r.models[j.model]=nil
        else r.models[j.model]-=1 end
        j.loading=nil
    end
    if j.slot then
        j.slot.job=nil
        if j.unit and (j.unit.ready or j.unit.dead) then j.slot.unit=j.unit
        else j.slot.point,j.slot.visible,j.slot.nextSight=nil,nil,nil end
    end
    table.remove(r.jobs,assert(table.find(r.jobs,j)))
    r.job=r.jobs[1]
end

-- A terminal result must be recorded BEFORE release, even on reset or errors.
local function collect(r,j)
    if j.terminal then return true end
    local state,h=call("VISE::_CREATE_RESULT","u32->i32,h",j.request)
    if state==1 then return false end
    if state==3 then
        j.terminal=true
        Roster.note(r,"Spawn failed")
        return true
    end
    assert(state==2 and type(h)=="string" and #h==16 and vise.native.handle_valid(h),
        "Unresolved tracked result")
    for _,u in r.units do assert(u.handle~=h,"Duplicate tracked handle") end
    for _,v in r.vehicles do assert(v.handle~=h,"Duplicate vehicle") end
    for _,v in r.responders do assert(v.handle~=h,"Duplicate responder") end
    r.serial+=1
    j.unit={id=r.serial,side=j.side,handle=h,model=j.model,role=j.role}
    if j.responder then
        j.unit.responder=true
        table.insert(r.responders,j.unit)
    elseif j.vehicle then
        j.unit.seats={}
        table.insert(r.vehicles,j.unit)
    else
        table.insert(r.units,j.unit)
    end
    j.terminal=true
    return true
end

-- A cancelled probe cannot withdraw a request already sent to VISE.
-- Continue polling its exact ID; only the corresponding actor may be removed.
local function removeResult(r,j)
    local list=if j.responder then r.responders else r.units
    local index=table.find(list,j.unit)
    assert(index and I.remove(j.unit),"Rejected spawn pending")
    table.remove(list,index)
    j.unit=nil
end

-- Reinforcements can be killed between tracked creation and weapon
-- readback. Count that slot as spent, without replacing a casualty or
-- forgetting the exact actor that reset must still verify and remove.
local function fallen(r,j)
    local u=j.unit
    if not j.slot or j.slot.plan~=r.placement or not u.claimed
        or call("ENTITY::IS_ENTITY_DEAD","h->b",u.handle)~=true then return false end
    assert(I.identity(u)=="owned","Lost identity during deployment")
    u.dead,u.selected=true,false
    finish(r,j)
    Roster.note(r,"Fallen #"..u.id.." during deployment")
    return true
end

local function advance(r,origin,j)
    if j.slot and j.slot.plan~=r.placement then
        if j.request and not collect(r,j) then
            if r.now-j.start>10 then error("Cancelled creation timeout, draining") end
            return
        end
        if j.unit then removeResult(r,j) end
        finish(r,j)
        return
    end
    if j.responder and not r.rampage and not j.request then finish(r,j) return end
    if not j.loading then
        -- A model is leased until the LAST job using it is terminal. A
        -- quick result must not invalidate a slower squadmate's request.
        if not r.models[j.model] then
            local valid=if j.vehicle then call("STREAMING::IS_MODEL_A_VEHICLE","u64->b",j.model)
                else call("STREAMING::IS_MODEL_A_PED","u64->b",j.model)
            if not valid then
                Roster.note(r,"Invalid unit model")
                finish(r,j)
                return
            end
            call("STREAMING::REQUEST_MODEL","u64->",j.model)
        end
        r.models[j.model]=(r.models[j.model] or 0)+1
        j.loading=true
        j.start=r.now
        r.status=if j.vehicle then "Loading vehicle" else "Loading infantry"
    elseif j.unit then
        local u=j.unit
        if fallen(r,j) then return end
        if not u.ammo then
            if I.arm(u) then
                j.equipTime=r.now
                r.status="Checking pistol"
            end
        elseif not I.drawn(u) then
            if r.now-j.equipTime>1.25 then
                -- In firearm-restricted areas a manually placed soldier may
                -- still walk, drive and enter buildings. Never bypass the zone.
                if j.point.manual and I.live(u)
                    and call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",u.handle,u.ammo)>0 then
                    u.ready,u.holstered=true,true
                    finish(r,j)
                    Roster.note(r,"Holstered #"..u.id.." - transport ready")
                    return
                end
                -- Rejected placement, not a usable unit. Preserve the rest
                -- of the formation. A failed delete uses normal recovery.
                removeResult(r,j)
                finish(r,j)
                Roster.note(r,"Cannot draw here - try open ground")
                return
            end
        elseif call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",u.handle,u.ammo)>0 then
            assert(I.live(u),"Lost while arming")
            call("WEAPON::_REFILL_AMMO_IN_CURRENT_PED_WEAPON","h->b",u.handle)
            u.ready=true
            Roster.note(r,if j.responder then "Patrol responding #"..u.id
                else "Ready #"..u.id.." / side "..u.side.." / "..I.roles[u.role].name)
            if j.gun>1 or j.armor then
                if not Loadout.apply(r,{u},if j.gun>1 then j.gun else nil,j.armor,Roster.note) then
                    Roster.note(r,"Kit unavailable - K17")
                end
            end
            finish(r,j)
            return
        end
        if r.now-j.start>5 then error("Weapon or ammo timeout") end
    elseif j.request then
        if collect(r,j) then
            if not j.unit then finish(r,j) return end
            if j.vehicle then
                Motor.prepare(j.unit,j.point)
                Roster.note(r,"Van ready - RMB to board")
                finish(r,j)
                return
            end
            I.prepare(j.unit,r.groups[j.side],j.point,r.tuning)
            if j.slot and j.slot.plan.formation then j.unit.formation=j.slot.plan.formation end
            j.start=r.now
            r.status="Equipping K17"
        elseif r.now-j.start>10 then
            error("Creation timeout, draining")
        end
    elseif j.waiting and origin.age>=(j.slot and j.slot.plan or j).waitUntil then
        local plan=if j.slot then j.slot.plan else j
        if not plan.expired then vise.log("[RTS Scout] Placement collision budget expired") plan.expired=true end
        Roster.note(r,"Terrain still loading")
        finish(r,j)
    elseif r.now-j.start>6 and not j.waiting then
        Roster.note(r,"Model timeout")
        finish(r,j)
    elseif call("STREAMING::HAS_MODEL_LOADED","u64->b",j.model) then
        local p,reason,missing
        if j.vehicle then p,reason=Motor.position(origin,j.point)
        else p,reason,missing=I.destination(origin,j.point,true) end
        if p and j.slot then
            -- Pending peds may still be absent from the native occupancy
            -- query. Reject nav snaps into an already dispatched slot.
            for _,other in j.slot.plan.slots do
                if other.point and I.distance2(other.point,p)<1.4^2 then
                    p,reason=nil,"Squad slot occupied"
                    break
                end
            end
        end
        if not p then
            if Scout.retrySlot(origin,j,reason,missing) then
                j.poll=r.now+0.15
                r.status="Loading destination"
                return
            end
            Roster.note(r,reason)
            finish(r,j)
            return
        end
        if j.waiting then
            Scout.confirm(origin,p,true)
            vise.log("[RTS Scout] Placement ground recovered before creation")
        end
        if not j.vehicle and not r.groups[j.side] then I.register(r.groups,r.sides,if j.responder then 9 else nil,r) end
        local player=origin.origin or origin
        r.center={x=player.x,y=player.y,z=player.z}
        local id
        if j.vehicle then
            id=call("VISE::_CREATE_VEHICLE_TRACKED","u64,v3,f32->u32",j.model,p.x,p.y,p.z,p.heading)
        else
            id=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",
                j.model,p.x,p.y,p.z,if j.side==1 then 0 else math.pi)
        end
        if not id or id<=0 then
            Roster.note(r,"Spawn refused")
            finish(r,j)
            return
        end
        p.manual=j.point.manual
        j.request,j.start,j.point=id,r.now,p
        if j.slot then j.slot.point=p end
        r.status="Creating #"..(r.serial+1)
    end
end

function Roster.reset(r,manualRetry)
    if r.trace then Trace.stop(r,"reset") end
    r.controlGroups=nil
    r.tuneJob,r.tuneReport=nil,nil
    r.areas,r.areaProbe,r.areaCursor=nil,nil,nil
    for _,u in r.units do Orders.clear(u) end
    local retryExits=manualRetry==true and r.cleaning and r.attempts>=5
    table.clear(r.queue)
    r.placement=nil
    r.contenders,r.equip,r.policyChanged,r.staging=nil,nil,nil,nil
    Entry.clear(r)
    r.duration,r.peak,r.result,r.teamSerial,r.rampage=0,0,nil,nil,nil
    r.neutralize=r.neutralize or r.fighting
    r.fighting=false
    r.cleaning=true
    r.attempts,r.retry=0,0
    for _,v in r.vehicles do Motor.resetDrain(v,retryExits) end
    r.status="Resetting"
end

local function drainJob(r,j)
    if not j.request or collect(r,j) then finish(r,j) end
end

-- Errors for one unit must not prevent recovery of the others or the camera.
function Roster.drain(r,dt)
    if not r.cleaning then return end
    r.retry-=dt
    if r.retry>0 then return end
    if r.attempts<5 and r.neutralize and pcall(I.relationships,r.groups,false) then r.neutralize=false end
    local ok,err=true,nil
    for i=#r.jobs,1,-1 do
        local j=r.jobs[i]
        local pending=j.request and not j.terminal
        if r.attempts>=5 and not pending then continue end
        local safe,why=pcall(drainJob,r,j)
        if not safe then ok,err=false,why end
        -- Keep polling each late result even past an unrelated failure.
        -- Only a new terminal result or manual retry reopens the budget.
        if pending and j.terminal then r.attempts=0 end
    end
    if r.attempts>=5 then r.retry=0.5 return end
    local waiting=ok and #r.jobs>0
    local exiting=false
    for i=#r.vehicles,1,-1 do
        local v=r.vehicles[i]
        local safe,removed,waitForSeat=pcall(Motor.drain,r,v)
        if safe and removed then table.remove(r.vehicles,i)
        elseif not safe then err=removed
        elseif waitForSeat then exiting=true end
    end
    for _,list in {r.units,r.responders} do
        for i=#list,1,-1 do
            local u=list[i]
            if u.ride then continue end
            local removed,gone=pcall(I.remove,u)
            if removed and gone then table.remove(list,i)
            elseif not removed then err=gone end
        end
    end
    if exiting then
        r.status="Waiting for passengers"
        r.retry=0.15
        return
    end
    if #r.units==0 and #r.responders==0 and #r.vehicles==0 and #r.jobs==0 and not r.neutralize then
        ok,err=pcall(I.unregister,r.groups)
        if ok and not next(r.groups) then
            r.center=nil
            r.neutralize=false
            r.cleaning=false
            Roster.note(r,"Field clear")
            return
        end
    end
    if waiting and #r.units==0 and #r.responders==0 then
        r.status="Waiting for late spawn"
        r.retry=0.1
        return
    end
    r.attempts+=1
    r.retry=0.25
    if r.attempts==1 then vise.log("[RTS Units] Cleanup retry "..tostring(err or "identity or delete unconfirmed")) end
    if r.attempts>=5 then Roster.note(r,"Cleanup pending - End to retry") end
end

-- Isolate a bad grounding or kit only if the exact new result can be
-- safely removed. An uncertain identity still requires a full drain.
local function rejectPlacement(r,j)
    if not j.terminal or not j.unit or j.unit.ready or not j.unit.claimed then return false end
    if fallen(r,j) then return "fallen" end
    if j.slot and (j.slot.plan~=r.placement or j.unit.group~=r.groups[j.side]) then return false end
    removeResult(r,j)
    finish(r,j)
    return true
end

function Roster.tick(r,origin,dt)
    r.now+=dt
    if r.fighting then r.duration=(r.duration or 0)+dt end
    if r.cleaning then Roster.drain(r,dt) return end
    if r.placement and origin.layout~=r.placement then r.placement=nil end
    I.tuneTick(r)
    Loadout.tick(r,Roster.note)
    if not r.placement and #r.jobs==0 and #r.queue>0 then start(r,table.remove(r.queue,1)) end
    if #r.jobs==0 then
        if r.placement then observeSlots(r) end
        return
    end
    -- Several models can become resident on the same frame. Keep grants
    -- serialized in Loadout and cap heavy prepare calls to two per tick.
    local prepared=0
    for _,j in table.clone(r.jobs) do
        if j.poll and r.now<j.poll then continue end
        local poll=j.request and not j.terminal
        if poll and prepared>=2 then continue end
        j.poll=r.now+0.04
        local ok,err=pcall(advance,r,origin,j)
        if poll and j.unit then prepared+=1 end
        if not ok then
            if j.responder or j.slot then
                local handled,removed=pcall(rejectPlacement,r,j)
                if handled and removed then
                    if removed=="fallen" then continue end
                    local label=if j.responder then "[RTS Street] Rejected patrol" else "[RTS Group] Rejected slot"
                    vise.log(label.." placement "..tostring(err))
                    continue
                end
            end
            Roster.reset(r)
            Roster.note(r,"Reset after "..tostring(err))
            return
        end
    end
    if r.placement then observeSlots(r) end
end

return Roster
