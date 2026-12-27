-- One tracked creation at a time. The roster survives camera exit until drained.
local I = require("rts_infantry")
local call = vise.native.call
local Roster = {}

function Roster.new()
    return {units={},queue={},groups={},serial=0,now=0,status="Ready",attempts=0}
end

function Roster.note(r,message)
    r.status=message
    r.noticeUntil=r.now+1.5
    vise.log("[RTS Units] "..message)
end

function Roster.busy(r)
    return r.job ~= nil or #r.queue>0
end

function Roster.enqueue(r,side,p)
    if r.cleaning or r.fighting then return end
    local count=0
    for _,list in {r.units,r.queue} do
        for _,u in list do if u.side==side then count+=1 end end
    end
    if r.job and not r.job.unit and r.job.side==side then count+=1 end
    r.result=nil
    r.peak=math.max(r.peak or 0,count+1)
    table.insert(r.queue,{side=side,point=p,model=I.models[side]})
    r.status="Spawn queued"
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
    r.serial+=1
    j.unit={id=r.serial,side=j.side,handle=h,model=j.model}
    table.insert(r.units,j.unit)
    j.terminal=true
    return true
end

local function advance(r,origin,j)
    if not j.loading then
        if not call("STREAMING::IS_MODEL_A_PED","u64->b",j.model) then
            Roster.note(r,"Invalid infantry model")
            finish(r,j)
            return
        end
        call("STREAMING::REQUEST_MODEL","u64->",j.model)
        j.loading=true
        j.start=r.now
        r.status="Loading infantry"
    elseif j.unit then
        local u=j.unit
        if not u.ammo then
            if I.arm(u) then
                j.equipTime=r.now
                r.status="Checking pistol"
            end
        elseif not I.drawn(u) then
            if r.now-j.equipTime>1.25 then
                -- Rejected placement, not a usable unit. Preserve the rest
                -- of the formation. A failed delete uses normal recovery.
                assert(r.units[#r.units]==u and I.remove(u),"Rejected spawn pending")
                table.remove(r.units)
                finish(r,j)
                Roster.note(r,"Cannot draw here - try open ground")
                return
            end
        elseif call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",u.handle,u.ammo)>0 then
            assert(I.live(u),"Lost while arming")
            call("WEAPON::_REFILL_AMMO_IN_CURRENT_PED_WEAPON","h->b",u.handle)
            u.ready=true
            Roster.note(r,"Ready #"..u.id.." / side "..u.side)
            finish(r,j)
            return
        end
        if r.now-j.start>5 then error("Weapon or ammo timeout") end
    elseif j.request then
        if collect(r,j) then
            if not j.unit then finish(r,j) return end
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
        local p,reason=I.destination(origin,j.point,true)
        if not p then
            Roster.note(r,reason)
            finish(r,j)
            return
        end
        if not r.groups[1] then I.register(r.groups) end
        r.center={x=origin.x,y=origin.y}
        local id=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",
            j.model,p.x,p.y,p.z,if j.side==1 then 0 else math.pi)
        if not id or id<=0 then
            Roster.note(r,"Spawn refused")
            finish(r,j)
            return
        end
        j.request,j.start,j.point=id,r.now,p
        r.status="Creating #"..(r.serial+1)
    end
end

function Roster.reset(r)
    table.clear(r.queue)
    r.duration,r.peak,r.result=0,0,nil
    r.neutralize=r.neutralize or r.fighting
    r.fighting=false
    r.cleaning=true
    r.attempts,r.retry=0,0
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
    for i=#r.units,1,-1 do
        local u=r.units[i]
        local removed,gone=pcall(I.remove,u)
        if removed and gone then table.remove(r.units,i)
        elseif not removed then err=gone end
    end
    if #r.units==0 and not r.job then
        ok,err=pcall(I.unregister,r.groups)
        if ok and not next(r.groups) then
            r.center=nil
            r.neutralize=false
            r.cleaning=false
            Roster.note(r,"Field clear")
            return
        end
    end
    if waiting and #r.units==0 then
        r.status="Waiting for late spawn"
        r.retry=0.1
        return
    end
    r.attempts+=1
    r.retry=0.25
    if r.attempts==1 then vise.log("[RTS Units] Cleanup retry "..tostring(err or "identity or delete unconfirmed")) end
    if r.attempts>=5 then Roster.note(r,"Cleanup pending - End to retry") end
end

function Roster.tick(r,origin,dt)
    r.now+=dt
    if r.fighting then r.duration=(r.duration or 0)+dt end
    if r.cleaning then Roster.drain(r,dt) return end
    if not r.job and #r.queue>0 then r.job=table.remove(r.queue,1) end
    local j=r.job
    if not j or (j.poll and r.now<j.poll) then return end
    j.poll=r.now+0.04
    local ok,err=pcall(advance,r,origin,j)
    if not ok then
        Roster.reset(r)
        Roster.note(r,"Reset after "..tostring(err))
    end
end

return Roster
