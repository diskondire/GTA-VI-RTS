-- Phase 4 offline rules only. Consume a field snapshot from the caller.
-- No UI, native reads, orders, rewards, world state or storage.
local F=require("rts_factions")
local I=require("rts_infantry")
local Orders=require("rts_orders")
local Area={}
local epsilon=1e-6 -- absorb floating-point drift at exact tick boundaries

local function between(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi
end

local function point(p)
    return type(p)=="table" and between(p.x,-99999,99999) and between(p.y,-99999,99999)
        and between(p.z,-9999,9999)
end

-- Time limits are simulation seconds. Freeze the definition at start.
function Area.start(r,spec)
    if r.cleaning or r.staging or not between(r.now,0,1e9) or type(spec)~="table"
        or (spec.mode~="Capture" and spec.mode~="Defend")
        or not between(spec.side,1,math.min(4,r.sides)) or spec.side%1~=0 or not point(spec.center)
        or not between(spec.radius,3,100) or not between(spec.goal,1,120)
        or (spec.required~=nil and (not between(spec.required,1,40) or spec.required%1~=0))
        or not between(spec.limit,spec.goal,600) then return end
    return {field=r,mode=spec.mode,side=spec.side,center=table.clone(spec.center),radius=spec.radius,
        goal=spec.goal,deadline=r.now+spec.limit,last=r.now,progress=0,loss=0,status="active",
        required=spec.required or 1}
end

local function finish(a,result)
    a.status,a.field=result,nil
    return result
end

function Area.cancel(a)
    if a.status=="active" then return finish(a,"cancelled") end
    return a.status
end

-- Same-side infantry score. Diplomacy decides who contests, independent of
-- a soldier's fire stance or temporary engagement override. Allies are guests.
local function zone(r,a)
    local ours,hostile,handles,serials=0,0,{},{}
    for _,u in r.units do
        if not u.ready or u.dead or u.gone or u.incapacitated or u.responder or u.ride
            or u.vehicleWait or u.outSince or u.inside then continue end
        -- Battle.tick schedules the next read 100 ms after a position
        -- update. Never credit stale coordinates while a reader is stalled.
        if not between(u.nextRead,r.now-0.9,r.now+0.1+epsilon)
            or (u.order and not Orders.valid(u)) or not u.id or serials[u.id]
            or not between(u.side,1,r.sides) or u.side%1~=0 or not u.claimed or not u.handle or handles[u.handle]
            or not u.group or r.groups[F.groupIndex(u)]~=u.group or not point(u.pos) then return "unknown" end
        handles[u.handle],serials[u.id]=true,true
        if math.abs(u.pos.z-a.center.z)>3 or I.distance2(u.pos,a.center)>a.radius^2 then continue end
        if u.side==a.side then ours+=1
        elseif F.get(r,a.side,u.side)==5 then hostile+=1 end
    end
    a.present,a.opposing=ours,hostile
    if ours>0 and hostile>0 then return "contested" end
    if ours>0 then return if ours>=a.required then "owned" else "short" end
    return if hostile>0 then "hostile" else "empty"
end

-- Only consecutive observations of the same state earn time. Do not
-- interpolate across a long gap, staging, an invalid snapshot or a reset.
function Area.tick(a,r)
    if a.status~="active" then return a.status end
    if r~=a.field or r.cleaning or not between(r.now,a.last,1e9) or a.side>r.sides then return Area.cancel(a) end
    a.present,a.opposing=nil,nil
    local state=if r.staging then "unknown" else zone(r,a)
    local elapsed=r.now-a.last
    if r.now>a.deadline+epsilon then return finish(a,"timeout") end
    if state~=a.zone or elapsed>1+epsilon then
        a.loss=0
        if a.mode=="Capture" then a.progress=0 end
    elseif state=="owned" then
        a.progress+=elapsed
    elseif state=="hostile" and a.mode=="Defend" then
        a.loss+=elapsed
    end
    a.zone,a.last=state,r.now
    if a.progress+epsilon>=a.goal then return finish(a,"complete") end
    if a.loss+epsilon>=3 then return finish(a,"lost") end
    if r.now+epsilon>=a.deadline then return finish(a,"timeout") end
    return a.status
end

return Area
