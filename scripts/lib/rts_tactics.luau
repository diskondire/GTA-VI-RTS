-- Engagement permission is independent of team hostility and route intent.
-- All state belongs to a field record. Never follow an observed native handle.
local F=require("rts_factions")
local I=require("rts_infantry")
local Orders=require("rts_orders")
local T={names={fire="Fire at will",holdfire="Hold fire",returnfire="Return fire",mixedfire="Mixed fire modes"}}

-- Cached eligibility for the dock. Recheck the whole selection against
-- current native ownership on the script thread before changing fire mode.
function T.ready(r,u)
    return r.automatic and not (r.cleaning or r.staging or r.equip or u.responder or u.ride
        or u.vehicleWait or u.outSince or u.equipping or (u.move and u.move.entry))
        and F.alive(u) and u.claimed and u.group and r.groups[F.groupIndex(u)]==u.group
end

function T.canSeek(r,u)
    return T.ready(r,u) and not (u.inside or u.rampage or u.holstered or u.discipline)
end

function T.selection(squad)
    local current
    for _,u in squad do
        local mode=u.discipline or "fire"
        if current and current~=mode then return "mixedfire" end
        current=mode
    end
    return current or "fire"
end

function T.cycle(r,squad)
    if #squad==0 or not Orders.oneSide(squad) then return end
    for _,u in squad do
        if not u.selected or not table.find(r.units,u) or not T.ready(r,u)
            or (u.order and not Orders.valid(u)) or not I.live(u) then return end
    end
    local current=T.selection(squad)
    local mode=if current=="fire" then "holdfire" elseif current=="holdfire" then "returnfire" else nil
    for _,u in squad do
        if u.discipline==mode then continue end
        -- Interrupt a live attack, never cancel a walk or consume a waypoint.
        -- A sweep is explicitly aggressive, so ending it leaves a local Stop.
        local sweep=u.order and (u.order.seek or (u.order.area and u.order.area.plan.secure))
        if sweep or u.target or u.street or u.fire then I.hold(u) end
        if sweep then Orders.replace(u,"Stop")
        elseif u.order and u.order.kind=="Attack" then Orders.clear(u) end
        u.discipline,u.nextWatch=mode,nil
        u.defense=if mode=="returnfire" then {} else nil
    end
    return T.names[mode or "fire"]
end

-- A task, ammunition loss, a health change or nearby gunfire cannot identify
-- an attacker. Require an observed shot AND a matching native target on the
-- same read. A new stance, order owner or encounter invalidates old evidence.
function T.shot(r,v)
    local u=v.target
    if not u or not u.defense or not r.fighting or not r.contenders or not T.ready(r,u)
        or not T.ready(r,v) or not F.hostile(r,u,v.side) or Orders.paused(u) then return end
    -- A burst needs one confirmation, not a full ownership audit on every
    -- shot. A skipped observation NEVER extends the five-second window.
    local prior=u.defense[v]
    if prior and prior.untilTime>r.now+4 and T.allowed(r,u,v) then return end
    if not table.find(r.units,u) or not table.find(r.units,v) then return end
    local ok,actual=pcall(vise.native.call,"PED::GET_CURRENT_TARGET_FOR_PED","h->h",v.handle)
    if not ok or actual~=u.handle or not I.live(v) or not I.live(u) then return end
    -- Bound memory to one entry per tracked shooter. Never write from telemetry.
    u.defense[v]={untilTime=r.now+5,battle=r.contenders,shooter=v.handle,id=v.id,side=v.side,
        group=v.group,recipient=u.handle,owner=u.side,serial=u.id,ownGroup=u.group}
    if not u.target then u.nextWatch=nil end
end

function T.allowed(r,u,v)
    if u.discipline then
        local shot=u.defense and u.defense[v]
        return u.discipline=="returnfire" and shot and r.fighting and shot.battle==r.contenders
            and r.now<shot.untilTime and v.handle==shot.shooter and v.id==shot.id and v.side==shot.side
            and v.group==shot.group and u.handle==shot.recipient and u.id==shot.serial
            and u.side==shot.owner and u.group==shot.ownGroup and not (v.responder or v.outSince)
    end
    local o=u.order
    if not o or not o.seek then return true end
    -- A nearby ambush on the way in or a contact in the assigned sector.
    return Orders.valid(u) and r.now<o.seek.deadline and not (u.rampage or v.responder or v.outSince)
        and (I.distance2(v.pos,o.seek.center)<=32^2 or I.distance2(u.pos,v.pos)<=12^2)
end

-- Sweep the marked formation slot, its two flanks and the slot again.
-- Flanks are only proposals. Battle.nextLeg validates their surface and
-- collision at dispatch time. No search for hidden actors or random routes.
function T.seek(r,u,leg,yaw)
    local center=leg.point
    if I.distance2(u.pos,center)>80^2 then return false,"Seek within 80 m" end
    local o=Orders.replace(u,"Seek")
    o.seek={center=center,origin=u.pos,deadline=r.now+45}
    o.legs,o.index={leg},1
    for _,distance in {-8,8} do
        local p={x=center.x+math.cos(yaw)*distance,y=center.y+math.sin(yaw)*distance,z=center.z}
        table.insert(o.legs,{point=p,pace=leg.pace,attack=true})
    end
    table.insert(o.legs,{point=center,pace=leg.pace,attack=true})
    return true,true
end

-- Reject drift past a 16 m corridor around the original approach, including
-- the endpoints. Losing the search must never fall through to global pursuit.
function T.expired(r,u)
    local sweep=u.order.seek
    if r.now>=sweep.deadline or u.discipline or u.rampage or u.inside then return true end
    local a,b=sweep.origin,sweep.center
    local x,y=b.x-a.x,b.y-a.y
    local t=math.clamp(((u.pos.x-a.x)*x+(u.pos.y-a.y)*y)/math.max(x*x+y*y,0.01),0,1)
    return (u.pos.x-a.x-x*t)^2+(u.pos.y-a.y-y*t)^2>16^2
end

return T
