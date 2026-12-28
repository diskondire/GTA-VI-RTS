-- Orders describe player intent. Native walks and attacks can be replaced
-- during a contact without consuming a leg or changing the active route.
-- Only the owner of the actor can commit an order or execute a pending leg.
local Orders={limit=8}

function Orders.oneSide(squad)
    for _,u in squad do
        if u.side~=squad[1].side then return false end
    end
    return true
end

-- A terrain probe may resolve after a seat transition, death or reset.
-- Bind the exact selected records at the click, including their current ride.
function Orders.capture(squad)
    local refs={}
    for _,u in squad do
        refs[u]={side=u.side,id=u.id,handle=u.handle,ride=u.ride}
    end
    return refs
end

function Orders.matches(refs,u)
    local ref=refs[u]
    return ref and u.selected and ref.id==u.id and ref.side==u.side
        and ref.handle==u.handle and ref.ride==u.ride
end

function Orders.clear(u)
    u.order,u.advance,u.holding,u.nextWatch=nil,nil,nil,nil
end

function Orders.replace(u,kind)
    Orders.clear(u)
    local order={kind=kind,side=u.side,id=u.id,handle=u.handle}
    u.order=order
    if kind=="Hold" then u.holding=true end
    if kind=="Stop" and u.defense then u.defense={} end
    return order
end

function Orders.valid(u)
    local o=u.order
    return o and u.id==o.id and u.side==o.side and u.handle==o.handle
end

function Orders.paused(u)
    local o=u.order
    return o and (o.kind=="Stop" or o.readyAt~=nil)
end

function Orders.current(o)
    if not o or not o.legs then return end
    return if o.index==0 then o.home else o.legs[o.index]
end

local function distinct(a,b)
    return (a.x-b.x)^2+(a.y-b.y)^2>=2.5^2 or math.abs(a.z-b.z)>=2
end

-- An ordinary route consumes the head. A patrol keeps its original
-- starting point, then cycles all clicked points in insertion order.
-- Appending to an idle soldier starts a route immediately.
function Orders.route(u,leg,append,home)
    local o=u.order
    if append and o and o.area then return false,"Replace area order first" end
    if append and not home and o and o.legs then
        if not Orders.valid(u) then return false,"Unit changed" end
        if o.seek then return false,"Finish or replace Seek" end
        if #o.legs>=Orders.limit then return false,"Route full" end
        if not distinct(o.legs[#o.legs].point,leg.point) then return false,"Point too close" end
        if o.home then
            if not distinct(o.home.point,leg.point) then return false,"Patrol returns home" end
            leg.attack=true
        end
        table.insert(o.legs,leg)
        return true,false
    end
    if home and not distinct(home,leg.point) then return false,"Point too close" end
    local kind=if home then "Patrol" elseif leg.attack then "Attack Move" else "Move"
    o=Orders.replace(u,kind)
    o.legs,o.index={leg},1
    if home then
        leg.attack=true
        o.home={point=home,pace=leg.pace,attack=true}
    end
    return true,true
end

-- Normal movement hands control back to automatic combat. A bounded
-- search must also remain bounded after a failure or its last waypoint.
function Orders.finish(u)
    if u.order and u.order.seek then Orders.replace(u,"Stop") else Orders.clear(u) end
end

function Orders.arrive(u,now)
    local o=u.order
    if not o or not o.legs or not Orders.valid(u) then Orders.clear(u) return end
    if o.home then
        o.index=if o.index==#o.legs then 0 else o.index+1
        o.readyAt=now+0.65
    else
        table.remove(o.legs,1)
        if #o.legs==0 then Orders.finish(u) return end
        o.kind=if o.seek then "Seek" elseif o.legs[1].attack then "Attack Move" else "Move"
        o.readyAt=now
    end
    -- A queued or returning leg gets one bounded wait for streamed ground.
    o.expires=o.readyAt+2.4
    return true
end

-- A short description for the selection dock. Reads cached state only.
function Orders.label(u)
    local o=u.order
    if not o then return end
    if o.home then
        return string.format("Patrol %d/%d",if o.index==0 then #o.legs+1 else o.index,#o.legs+1)
    end
    if o.seek then return "Seek" end
    if o.legs and #o.legs>1 then return string.format("%s +%d",o.kind,#o.legs-1) end
    return o.kind
end

return Orders
