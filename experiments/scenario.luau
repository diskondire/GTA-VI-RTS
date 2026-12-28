-- Offline controller. Call after the normal roster and battle steps.
-- The existing roster owns all entity work, including late request cleanup.
local F=require("rts_factions")
local I=require("rts_infantry")
local L=require("rts_loadout")
local R=require("rts_roster")
local B=require("rts_battle")
local Preview=require("rts_preview")
local Area=require("area_objective")
local File=require("scenario_file")
local Scenario={}

function Scenario.start(r,origin,definition)
    local data,why=File.decode(definition)
    if not data then return nil,why end
    if r.scenario or not r.automatic or r.cleaning or r.staging or R.busy(r) or origin.layout
        or not r.units[1] or r.sides~=data.sides then return nil,"Wait for staged field" end
    local s={field=r,origin=origin,first=r.units[1],sides=r.sides,started=r.now,last=r.now,status="active",
        areas={},zones=data.zones or {},waves={}}
    for i,o in data.objectives do
        local area=Area.start(r,o)
        if not area then return nil,"Area unavailable" end
        s.areas[i]=area
    end
    for i,w in data.waves or {} do s.waves[i]={spec=w,status="waiting"} end
    r.scenario=s
    return s
end

local function release(s)
    -- Never clear a newer player placement. Dropping only our layout lets
    -- Roster.tick detach cancelled jobs, poll late results and remove them.
    if s.plan and s.origin.layout==s.plan then s.origin.layout=nil end
    s.plan,s.current=nil,nil
end

local function finish(s,status)
    for _,a in s.areas do Area.cancel(a) end
    for _,wave in s.waves do
        if wave.status=="waiting" or wave.status=="queued" or wave.status=="placing" then
            wave.status="cancelled"
        end
    end
    release(s)
    if s.field.scenario==s then s.field.scenario=nil end
    s.status,s.field,s.origin,s.first=status,nil,nil,nil
    return status
end

function Scenario.cancel(s)
    if s.status=="active" then return finish(s,"cancelled") end
    return s.status
end

local function triggered(s,w,t)
    local area=s.areas[w.objective]
    if w.trigger=="complete" then return area.status=="complete" end
    if area.status~="active" or area.zone=="unknown" then return false end
    if w.trigger=="elapsed" then return t-s.started+1e-6>=w.seconds end
    if w.trigger=="progress" then return area.progress+1e-6>=w.seconds end
    return area.zone==w.trigger
end

-- A ground order may snap by 1.5 metres at final nav validation. Reserve
-- this margin inside the assigned side's circle even on alternate slots.
function Scenario.permits(zone,side,p)
    return zone.side==side and math.abs(p.z-zone.center.z)<=1
        and I.distance2(zone.center,p)<=(zone.radius-1.5)^2
end

local function deploy(s,r)
    local origin=s.origin
    if not s.plan then
        if r.staging or origin.layout or R.busy(r) then return end
        for _,wave in s.waves do
            if wave.status~="queued" then continue end
            local w=wave.spec
            local z=s.zones[w.zone]
            local count=0
            for _,u in r.units do if u.side==z.side then count+=1 end end
            if count+w.count>40 or #r.units+w.count>80 then wave.status="capacity" return end
            s.plan={group=true,side=z.side,x=z.center.x,y=z.center.y,z=z.center.z+0.8,
                yaw=z.yaw,n=w.count,formation="Line",recipe={role=File.resolve(I.roles,w.role),gun=File.resolve(L.guns,w.gun)}}
            wave.status,s.current,origin.layout="placing",wave,s.plan
            break
        end
    end
    if not s.plan then return end
    local plan,wave=s.plan,s.current
    local zone=s.zones[wave.spec.zone]
    local click,made=R.groupStep(r,plan,Preview.offset)
    if made then
        -- Slot identity, not total roster growth, determines wave results.
        wave.ready=#made
        wave.status=if #made==plan.n then "ready" elseif #made>0 then "partial" else "blocked"
        release(s)
    elseif click then
        local p=click.groupSlot
        if not Scenario.permits(zone,plan.side,p) or not I.loaded(origin,p) then return end
        local floor=I.ground(p)
        if not floor or not Scenario.permits(zone,plan.side,floor) then return end
        floor.side,floor.recipe=click.side,click.recipe
        B.point(r,origin,floor)
    end
end

function Scenario.tick(s,r)
    if s.status~="active" then return s.status end
    if s.field~=r or r.scenario~=s or r.cleaning or r.units[1]~=s.first or r.sides~=s.sides or not r.automatic or F.locked(r)
        or not (r.now>=s.last and r.now<=1e9) or (s.plan and (s.origin.layout~=s.plan or r.placement~=s.plan)) then
        return Scenario.cancel(s)
    end
    s.last=r.now
    local complete=true
    for _,a in s.areas do
        local status=Area.tick(a,r)
        if status=="active" then complete=false
        elseif status~="complete" then return finish(s,status) end
    end
    -- A terminal result always wins over a simultaneous reinforcement.
    if complete then return finish(s,"complete") end
    if not r.staging then
        for _,wave in s.waves do
            if wave.status=="waiting" and triggered(s,wave.spec,r.now) then wave.status="queued" end
        end
    end
    if not pcall(deploy,s,r) then return finish(s,"deployment error") end
    return s.status
end

return Scenario
