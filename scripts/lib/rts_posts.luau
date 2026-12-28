-- Independent, opt-in pilots for a settled area defence. The area order
-- owns the actor. No global controller or deferred native task queue.
local I=require("rts_infantry")
local E=require("rts_entry")
local T=require("rts_tactics")
local O=require("rts_orders")
local Trace=require("rts_telemetry")
local call=vise.native.call
local P={}

local function still(u)
    if not I.live(u) then return false end
    local h=u.handle
    local speed=call("ENTITY::GET_ENTITY_SPEED","h->f32",h)
    return speed>=0 and speed<=0.18 and call("PED::IS_PED_ON_FOOT","h->b",h)==true
        and call("ENTITY::IS_ENTITY_UPRIGHT","h,f32->b",h,20)==true
        and call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==false
        and call("PED::IS_PED_INCAPACITATED","h->b",h)==false
        and call("PED::IS_PED_FATALLY_INJURED","h->b",h)==false
        and call("PED::IS_PED_RAGDOLL","h->b",h)==false
        and call("PED::IS_PED_SHOOTING","h->b",h)==false
        and call("PED::IS_PED_RELOADING","h->b",h)==false
        and call("PED::GET_CURRENT_TARGET_FOR_PED","h->h",h)==string.rep("\0",16)
        and E.street(u)
end

local function facing(h,angle)
    local x,y=call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",h)
    local length=math.sqrt(x*x+y*y)
    if length>=0.8 and length<=1.05 then
        return math.deg(math.acos(math.clamp((x*math.cos(angle)+y*math.sin(angle))/length,-1,1)))
    end
end

local function orient(m,s,now)
    local h=m.unit.handle
    s.before=facing(h,m.angle)
    if not s.before then return end
    if s.before>15 then
        -- VISE heading is in radians from +Y. Area angles start at +X.
        local yaw=math.atan2(-math.cos(m.angle),math.sin(m.angle))
        call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,yaw)
        s.requested=yaw
    end
    s.readAt=now+0.4
end

local function quiet(r,p)
    return p.phase=="Defend" and not (r.staging or r.equip or r.cleaning)
        and (not p.threat or r.now-p.threat>=2)
end

-- One attempt per assigned post. Never correct drift by spinning the ped.
-- A separate later observation can measure direction, never weapon aim.
function P.settle(r,m)
    local p,u=m.plan,m.unit
    if not (p.face or p.fixed) or p.field~=r or u.order~=m.order or not O.valid(u) or u.order.area~=m
        or u.group~=m.group or u.inside or u.move or u.target or u.holstered or u.street or u.fire
        or not quiet(r,p) or not T.ready(r,u) or not u.holding then return end
    local s=m.settle
    if not s or s.post~=m.post then
        m.settle={post=m.post,due=r.now+0.7}
        return
    end
    if s.returned then
        -- A walk restored mobile posture. Reapply only the optional fixed
        -- setting after a new observed arrival. Never repeat the turn.
        s.done,s.returned,s.readAt,s.due=false,nil,nil,r.now+0.7
        return
    end
    if s.done or r.now<s.due then return end
    s.done=true
    local ok,idle=pcall(still,u)
    if not ok or not idle then
        Trace.area(r,u.id,"settle",if ok then "not idle outdoors" else "read fault")
        return
    end
    if s.readAt then
        if r.now-s.readAt>0.8 then return end
        local read,errorDeg=pcall(facing,u.handle,m.angle)
        if read and errorDeg then
            s.after=errorDeg
            vise.log(string.format("[RTS Posts] #%d facing error %.1f -> %.1f deg",u.id,s.before,s.after))
        end
        return
    end
    if p.fixed then
        local read,fixed=pcall(I.posted,u)
        s.fixed=read and fixed==true
        if s.fixed then Trace.area(r,u.id,"fixed","mode 0 confirmed")
        else vise.log("[RTS Posts] Fixed posture unconfirmed #"..u.id) end
    end
    if p.face and not s.attempted then
        s.attempted=true
        local sent=pcall(orient,m,s,r.now)
        if sent and s.readAt then s.done,s.due=false,s.readAt end
    end
end

local function ready(r,p,attached)
    if not quiet(r,p) or #p.members<2 or r.search or not r.automatic or p.field~=r then return false end
    for _,m in p.members do
        local u=m.unit
        if not attached(m) or not T.ready(r,u) or not table.find(r.units,u) or r.now-m.seen>0.6 or m.phase~="Watch"
            or u.move or u.target or u.fire or not u.holding or u.inside or u.street or u.holstered
            or u.freeFire or u.rampage or m.preferred or m.drift
            or I.distance2(u.pos,m.post)>=1.25^2 or math.abs(u.pos.z-m.post.z)>=2 then return false end
    end
    return true
end

-- An entity coordinate is above the pavement. Compare two ground heights
-- and recheck collision at the actual standing point, once before the scan
-- and again before dispatch. Keep this out of the per-frame readiness loop.
local function footing(p)
    for _,m in p.members do
        local u=m.unit
        if not I.live(u) or not E.street(u) then return false end
        local q=I.ground(u.pos,1.45)
        if not q or u.pos.z<q.z-0.15 or math.abs(q.z-m.post.z)>=1
            or not I.loaded(nil,q) then return false end
    end
    return true
end

local function free(r,d)
    for _,u in r.units do
        local e=u.move and u.move.entry
        local m=u.order and u.order.area
        if u.inside==d.room or (e and e.door.room==d.room) or (m and m.lane and m.lane.door.room==d.room) then
            return false
        end
    end
    return true
end

local function candidate(r,p,within,reserved)
    if not footing(p) then return nil,"street footing unverified" end
    local d,why=E.postDoor(p,r.now)
    if not d then return nil,why or "no verified door" end
    if not within(p,d) or not free(r,d) then return nil,"outside or room reserved" end
    local best
    for _,m in p.members do
        local u=m.unit
        if (u.pos.x-d.x)*d.nx+(u.pos.y-d.y)*d.ny<=-1 and
            (not best or I.distance2(u.pos,d)<I.distance2(best.unit.pos,d)) then best=m end
    end
    if not best or not still(best.unit) then return nil,"no idle street candidate" end
    local route,blocked=E.postRoute(best.unit,d)
    if not route then return nil,blocked or "route unverified" end
    if not within(p,route.slot) or not within(p,route.exit)
        or reserved(r,p,route.slot,best) or reserved(r,p,route.exit,best) then return nil,"outside or slot reserved" end
    return best,route
end

-- Wait until cover ranking has finished. Consume this plan's single scan
-- even on a miss. The same low priority picker tests the outward lane.
function P.probe(r,p,attached,within,reserved)
    if not p.garrison or p.scanned or #p.members<2 then return end
    if not p.scanAt then p.scanAt=r.now+8 end
    if r.now>p.scanAt+8 then
        p.scanned=true
        Trace.area(r,p.members[1].unit.id,"garrison","scan window expired")
        return
    end
    if r.now<p.scanAt or not ready(r,p,attached) then return end
    p.scanned=true
    local ok,m,e=pcall(candidate,r,p,within,reserved)
    Trace.area(r,p.members[1].unit.id,"garrison",if not ok then "candidate fault"
        elseif m then (if e.door.marked then "checking marked lane" else "checking lane") else e)
    if ok and m then
        local q,x=e.slot,e.exit
        local request={member=m,route=e,anchor=m.post,expires=r.now+1,
            ray={x=q.x,y=q.y,z=q.z+1.6,ex=x.x,ey=x.y}}
        m.lane=e
        return request
    end
end

function P.result(r,request,attached)
    local m=request.member
    if m.lane~=request.route then return end
    m.lane=nil
    Trace.area(r,m.unit.id,"lane",request.result or "discarded")
    if attached(m) and request.result=="open" and r.now<=request.expires then m.entryRequest=request end
end

function P.enter(r,m,attached,reserved)
    local a=m.entryRequest
    m.entryRequest=nil
    if not a or r.now>a.expires or a.anchor~=m.post or not ready(r,m.plan,attached) then return end
    local u,e=m.unit,a.route
    if not free(r,e.door) or reserved(r,m.plan,e.slot,m) or reserved(r,m.plan,e.exit,m) then return end
    local ok,valid=pcall(function()
        return footing(m.plan) and still(u) and E.sameRoute(u,e)
    end)
    if not ok or not valid then return end
    E.enterPost(u,e,r.now)
    m.crossing,m.phase=e,"Entering"
end

return P
