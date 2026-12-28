-- Offline harness only. Observe one designated passenger for five seconds.
-- No passenger task, aim, weapon change, logging or driver intervention.
local Motor=require("rts_transport")
local Orders=require("rts_orders")
local I=require("rts_infantry")
local F=require("rts_factions")
local call=vise.native.call
local Trial={}
local empty=string.rep("\0",16)

local function at(u)
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",u.handle,true)
    return {x=x,y=y,z=z}
end
local function distance(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end

local function observe(r,t)
    local v,d,p,q=t.vehicle,t.driver,t.passenger,t.target
    if r~=t.field or not r.automatic or r.cleaning or r.staging or r.equip
        or v.borrowed or not v.claimed or v.model~=Motor.model or v.pending or v.trip
        or v.stopping or v.settling or v.unload or v.braking or v.suspended
        or v.id~=t.id or v.handle~=t.handle or v.side~=t.side or v.seats[-1]~=d
        or v.seats[t.seat]~=p or t.seat<0 or t.seat>=v.capacity
        or not Motor.verifiedCrew(r,v) then return nil,"transport" end
    for index in v.seats do
        if index~=-1 and index~=t.seat then return nil,"extra rider" end
    end
    for u,ref in t.refs do
        if not table.find(r.units,u) or u.id~=ref.id or u.handle~=ref.handle or u.side~=ref.side
            or u.ride~=ref.ride or not F.alive(u) or not u.claimed or u.responder or u.outSince
            or u.equipping or u.inside or not u.group or r.groups[F.groupIndex(u)]~=u.group
            or not I.live(u) then return nil,"identity" end
        if u~=q and (u.order~=ref.order or not Orders.valid(u) or u.order.kind~="Aboard")
            then return nil,"order" end
    end
    if q.ride or q.role~=1 or F.get(r,p.side,q.side)~=5 or q.rampage or q.freeFire
        or p.discipline or p.rampage or p.freeFire or p.holstered or p.gun~=1
        or p.weapon~=t.weapon or p.ammo~=t.ammo or not I.drawn(p) then return nil,"policy" end
    local speed=call("ENTITY::GET_ENTITY_SPEED","h->f32",v.handle)
    local pos=at(v)
    if not (speed>=0 and speed<0.1 and distance(pos,t.origin or pos)<=0.25) then return nil,"motion" end
    local a,b=at(p),at(q)
    local range=distance(a,b)
    if not (range>0 and range<=25 and math.abs(a.z-b.z)<=3 and distance(a,pos)<=5)
        then return nil,"range" end
    local h=p.handle
    local clear=call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",h,q.handle,false,false)
    local firing=call("PED::IS_PED_SHOOTING","h->b",h)
    local ammo=call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",h,p.ammo)
    local target=call("PED::GET_CURRENT_TARGET_FOR_PED","h->h",h)
    if type(clear)~="boolean" or type(firing)~="boolean" or not (ammo>=0 and ammo%1==0)
        then return nil,"read" end
    t.origin=t.origin or pos
    -- Never resolve an unrecognized target or infer a clear window from LOS.
    return {time=r.now-t.start,seat=t.seat,speed=speed,range=range,clear=clear,
        firing=firing,reserve=ammo,used=t.reserve and math.max(0,t.reserve-ammo) or 0,
        target=if target==q.handle then "match" elseif target==empty then "none" else "unknown",
        candidate=clear and ammo>0}
end

function Trial.sample(r,t)
    if t.closed then return nil,t.closed end
    if not (r.now>=t.last and r.now<t.start+5) then t.closed="clock" return nil,t.closed end
    local v=t.vehicle
    if r~=t.field or r.cleaning or v.pending or v.trip or v.stopping or v.unload or v.suspended then
        t.closed="transport"
        return nil,t.closed
    end
    if r.now<t.nextAt then return nil,"waiting" end
    local ok,s,reason=pcall(observe,r,t)
    if not ok or not s then t.closed=if ok then reason else "read" return nil,t.closed end
    t.reserve,t.last,t.nextAt=s.reserve,r.now,r.now+0.2
    table.insert(t.samples,s)
    return s
end

function Trial.arm(r,v,p,q)
    local d=v and v.seats and v.seats[-1]
    if not d or not p or not p.ride or not q or d==p or p==q or d==q
        or d.handle==p.handle or d.handle==q.handle or p.handle==q.handle
        or not p.ammo or not p.weapon then return nil,"crew" end
    local t={field=r,vehicle=v,driver=d,passenger=p,target=q,seat=p.ride.seat,
        side=v.side,id=v.id,handle=v.handle,weapon=p.weapon,ammo=p.ammo,
        refs=Orders.capture({p,d,q}),start=r.now,last=r.now,nextAt=r.now,samples={}}
    for u,ref in t.refs do ref.order=u.order end
    local s,reason=Trial.sample(r,t)
    if not s then return nil,reason end
    return t
end

return Trial
