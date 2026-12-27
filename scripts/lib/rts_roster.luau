-- One tracked creation at a time. The roster survives camera exit until drained.
local Factions=require("rts_factions")
local I = require("rts_infantry")
local call = vise.native.call
local Entry=require("rts_entry")
local Motor=require("rts_transport")
local Loadout=require("rts_loadout")
local Roster = {}

function Roster.new()
    return {units={},responders={},vehicles={},queue={},groups={},sides=2,relations={},fighting=false,serial=0,now=0,status="Ready",attempts=0}
end

function Roster.note(r,message)
    r.status=message
    r.noticeUntil=r.now+1.5
    vise.log("[RTS Units] "..message)
end

function Roster.busy(r)
    return r.job ~= nil or #r.queue>0 or r.equip~=nil
end

-- Keep the original Blue/Red terrain codes 1..4. The second bank is
-- Green/Violet. Only real side indices cross into combat or transport.
function Roster.code(side,van)
    return side+(if side>2 then 2 else 0)+(if van then 2 else 0)
end

function Roster.enqueue(r,code,p)
    if r.cleaning or Factions.locked(r) or code<1 or code>8 or code%1~=0 then return end
    local side=(code-1)%2+1+(if code>4 then 2 else 0)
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
    if r.job and not r.job.unit and r.job.side==side then count+=1 end
    r.result=nil
    r.peak=math.max(r.peak or 0,count+1)
    local recipe=p.recipe or {}
    local role=if I.roles[recipe.role] then recipe.role else 1
    local models=I.roles[role].models
    local variant=if role==1 then side-1 else count
    table.insert(r.queue,{side=side,point=p,role=role,gun=recipe.gun or 1,armor=recipe.armor,
        model=models[variant%#models+1]})
    r.status="Spawn queued"
end

-- One extra, non-player-controlled patrol uses the same creation queue,
-- but is never a faction, a selectable unit, or a candidate for transport.
function Roster.dispatch(r,p)
    if r.cleaning or not r.rampage or Roster.busy(r) or #r.responders>=2 then return end
    local role=I.roles[2]
    local model=role.models[1+#r.responders%#role.models]
    table.insert(r.queue,{responder=true,side=9,point=p,role=2,model=model,gun=1})
    return true
end

local function finish(r,j)
    if j.request then
        assert(call("VISE::_CREATE_RELEASE","u32->b",j.request),"Request release failed")
        j.request=nil
    end
    if j.loading then
        call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",j.model)
        j.loading=nil
    end
    r.job=nil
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

local function advance(r,origin,j)
    if j.responder and not r.rampage and not j.request then finish(r,j) return end
    if not j.loading then
        local valid=if j.vehicle then call("STREAMING::IS_MODEL_A_VEHICLE","u64->b",j.model)
            else call("STREAMING::IS_MODEL_A_PED","u64->b",j.model)
        if not valid then
            Roster.note(r,"Invalid unit model")
            finish(r,j)
            return
        end
        call("STREAMING::REQUEST_MODEL","u64->",j.model)
        j.loading=true
        j.start=r.now
        r.status=if j.vehicle then "Loading vehicle" else "Loading infantry"
    elseif j.unit then
        local u=j.unit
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
                local list=if j.responder then r.responders else r.units
                assert(list[#list]==u and I.remove(u),"Rejected spawn pending")
                table.remove(list)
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
            I.prepare(j.unit,r.groups[j.side],j.point)
            j.start=r.now
            r.status="Equipping K17"
        elseif r.now-j.start>10 then
            error("Creation timeout, draining")
        end
    elseif r.now-j.start>6 then
        Roster.note(r,"Model timeout")
        finish(r,j)
    elseif call("STREAMING::HAS_MODEL_LOADED","u64->b",j.model) then
        local p,reason
        if j.vehicle then p,reason=Motor.position(origin,j.point)
        else p,reason=I.destination(origin,j.point,true) end
        if not p then
            Roster.note(r,reason)
            finish(r,j)
            return
        end
        if not j.vehicle and not r.groups[j.side] then I.register(r.groups,r.sides,if j.responder then 9 else nil,r) end
        r.center={x=origin.x,y=origin.y,z=origin.z}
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
        r.status="Creating #"..(r.serial+1)
    end
end

function Roster.reset(r)
    table.clear(r.queue)
    r.contenders,r.equip,r.policyChanged,r.staging=nil,nil,nil,nil
    Entry.clear(r)
    r.duration,r.peak,r.result,r.teamSerial,r.rampage=0,0,nil,nil,nil
    r.neutralize=r.neutralize or r.fighting
    r.fighting=false
    r.cleaning=true
    r.attempts,r.retry=0,0
    for _,v in r.vehicles do v.drainStart=nil end
    r.status="Resetting"
end

local function drainJob(r)
    local j=r.job
    if j and (not j.request or collect(r,j)) then finish(r,j) end
end

-- Errors for one unit must not prevent recovery of the others or the camera.
function Roster.drain(r,dt)
    local pending=r.job and r.job.request and not r.job.terminal
    if not r.cleaning or (r.attempts>=5 and not pending) then return end
    r.retry-=dt
    if r.retry>0 then return end
    if r.neutralize and pcall(I.relationships,r.groups,false) then r.neutralize=false end
    local ok,err=pcall(drainJob,r)
    -- Never drop a late result because an unrelated deletion exhausted its
    -- retries. Only a new terminal result or manual retry reopens that budget.
    if pending and (not r.job or r.job.terminal) then r.attempts=0 end
    if r.attempts>=5 then r.retry=0.5 return end
    local waiting=ok and r.job~=nil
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
    if #r.units==0 and #r.responders==0 and #r.vehicles==0 and not r.job and not r.neutralize then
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

-- A rough curb can move a newly grounded officer outside the allowed
-- placement radius. Reject just that verified handle and let dispatch
-- try another bearing. Unresolved ownership still uses the full drain.
local function rejectOfficer(r,j)
    if not j.responder or not j.terminal or not j.unit or r.responders[#r.responders]~=j.unit
        or not j.unit.claimed or not I.remove(j.unit) then return false end
    table.remove(r.responders)
    finish(r,j)
    return true
end

function Roster.tick(r,origin,dt)
    r.now+=dt
    if r.fighting then r.duration=(r.duration or 0)+dt end
    if r.cleaning then Roster.drain(r,dt) return end
    Loadout.tick(r,Roster.note)
    if not r.job and #r.queue>0 then r.job=table.remove(r.queue,1) end
    local j=r.job
    if not j or (j.poll and r.now<j.poll) then return end
    j.poll=r.now+0.04
    local ok,err=pcall(advance,r,origin,j)
    if not ok then
        if j.responder then
            local handled,removed=pcall(rejectOfficer,r,j)
            if handled and removed then
                vise.log("[RTS Street] Rejected patrol placement "..tostring(err))
                return
            end
        end
        Roster.reset(r)
        Roster.note(r,"Reset after "..tostring(err))
    end
end

return Roster
