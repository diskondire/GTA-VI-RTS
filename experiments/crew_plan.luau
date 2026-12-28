-- Phase 3 offline harness. Planning is pure. A separate dispatch step uses
-- Motor.board, the actual seat manifest and verifiedCrew as authority.
local F=require("rts_factions")
local I=require("rts_infantry")
local Motor=require("rts_transport")
local Orders=require("rts_orders")
local Crew={}

local function coordinate(x,bound)
    return type(x)=="number" and math.abs(x)<bound
end

local function record(u,side,seen)
    if not u or not F.alive(u) or u.side~=side or not u.claimed or not u.handle
        or not u.id or seen[u.handle] or not coordinate(u.pos.x,100000) or not coordinate(u.pos.y,100000)
        or not coordinate(u.pos.z,10000) then return false end
    seen[u.handle]=true
    return true
end

-- The current roster's passenger count includes extra engine seats. Limit
-- crew size separately and never infer access to a new model from a label.
local function capacity(v)
    if v.borrowed or not v.transport or v.model~=Motor.model or v.suspended or v.settling
        or v.pending or v.trip or v.unload or v.stopping or not v.seats or next(v.seats)
        or type(v.capacity)~="number" or v.capacity%1~=0 or v.capacity<1 or v.capacity>15 then return end
    return math.min(6,v.capacity+1)
end

local function snapshot(u)
    return {ref=u,id=u.id,handle=u.handle,group=u.group,side=u.side,team=u.team,order=u.order}
end

-- Accept explicit empty shuttles and idle selected infantry on one command
-- team. A stale member invalidates the proposal instead of silently filling
-- from another selection. Proximity breaks ties after squad membership.
function Crew.plan(r,vans,troops)
    if r.cleaning or r.staging or r.equip or F.locked(r) or #vans==0 or #vans>#troops or #troops>40 then return end
    local side=vans[1].side
    if not side or side<1 or side>r.sides or side%1~=0 then return end
    local seen,remaining={},{}
    local plan={field=r,cars={},overflow={},refs={}}
    for _,v in vans do
        if not table.find(r.vehicles,v) or not record(v,side,seen) then return end
        local n=capacity(v)
        if not n then return end
        table.insert(plan.refs,snapshot(v))
        table.insert(plan.cars,{vehicle=v,limit=n,capacity=v.capacity,crew={}})
    end
    for _,u in troops do
        if not table.find(r.units,u) or not record(u,side,seen) or not u.selected or not u.group
            or u.group~=r.groups[F.groupIndex(u)] or u.responder or u.ride or u.vehicleWait or u.inside
            or u.equipping or u.outSince or u.move or u.target or u.street or u.advance
            or (u.order and (u.order.kind~="Stop" or not Orders.valid(u))) then return end
        table.insert(plan.refs,snapshot(u))
        remaining[u]=true
    end
    -- All drivers precede any passengers. Round-robin filling leaves the
    -- remaining selected units on foot without changing any physical group.
    for seat=1,6 do
        for _,car in plan.cars do
            if seat>car.limit then continue end
            local driver=car.crew[1]
            local best,rankBest,distanceBest
            for u in remaining do
                local same=driver and driver.team and driver.team==u.team
                local distance=I.distance2(car.vehicle.pos,u.pos)
                local rank=if same then 0 else 1
                if not best or rank<rankBest or (rank==rankBest and (distance<distanceBest
                    or (distance==distanceBest and u.id<best.id))) then
                    best,rankBest,distanceBest=u,rank,distance
                end
            end
            if best then
                table.insert(car.crew,best)
                remaining[best]=nil
            end
        end
    end
    for _,u in troops do if remaining[u] then table.insert(plan.overflow,u) end end
    return plan
end

-- Roster agreement alone never proves native ownership or seat availability.
function Crew.current(r,plan)
    if not plan or plan.field~=r then return false end
    local vans,troops={},{}
    for i,ref in plan.refs do
        local u=ref.ref
        if u.id~=ref.id or u.group~=ref.group or u.handle~=ref.handle or u.side~=ref.side
            or u.team~=ref.team or u.order~=ref.order then return false end
        table.insert(if i<=#plan.cars then vans else troops,u)
    end
    local now=Crew.plan(r,vans,troops)
    if not now or #now.overflow~=#plan.overflow then return false end
    for i,u in now.overflow do if u~=plan.overflow[i] then return false end end
    for i,car in now.cars do
        local prior=plan.cars[i]
        if prior.vehicle~=car.vehicle or prior.capacity~=car.capacity or #prior.crew~=#car.crew then return false end
        for j,u in car.crew do if u~=prior.crew[j] then return false end end
    end
    return true
end

-- Capture the exact ride records we started. Never adopt a replacement
-- reservation, a new trip or a new occupant under a stale cancellation.
local function sameBatch(r,car)
    local v=car.vehicle
    if not table.find(r.vehicles,v) or v.handle~=car.handle or v.id~=car.id or v.side~=car.side
        or v.borrowed or not v.claimed or v.model~=Motor.model or v.pending or v.trip or v.stopping
        or v.suspended or v.settling or not v.ready or v.gone or v.unload or v.seats[-1]~=car.driver then return false end
    for u,ref in car.riders do
        if u.ride~=ref.ride or v.seats[u.ride.seat]~=u then return false end
    end
    for index,u in v.seats do
        local ref=car.riders[u]
        if not ref or u.handle~=ref.handle or u.id~=ref.id or u.side~=car.side or not table.find(r.units,u)
            or not u.ride or u.ride~=ref.ride or u.ride.v~=v or u.ride.seat~=index
            or not u.claimed or u.dead or u.gone or not I.live(u) then return false end
    end
    return true
end

function Crew.cancel(r,batch,note)
    if r.cleaning or not batch or batch.field~=r or batch.closed then return false end
    batch.closed=true
    local all=true
    for _,car in batch.cars do
        if not sameBatch(r,car) then all=false continue end
        local v=car.vehicle
        Motor.unload(r,v,note)
        if next(v.seats) and not v.unload then all=false end
    end
    -- The transport ledger owns seat release. Do not infer a completed exit.
    return all
end

function Crew.dispatch(r,plan,note)
    if not Crew.current(r,plan) then return nil,"Selection changed" end
    for _,car in plan.cars do
        if not Motor.canBoardEmpty(r,car.vehicle,car.crew) then return nil,"Crew unavailable" end
    end
    local batch={field=r,cars={}}
    for _,entry in plan.cars do
        local v=entry.vehicle
        local car={vehicle=v,id=v.id,handle=v.handle,side=v.side,riders={},driver=entry.crew[1]}
        if not Motor.canBoardEmpty(r,v,entry.crew) or not Motor.board(r,v,entry.crew,note) then
            Crew.cancel(r,batch,note)
            return nil,"Boarding interrupted"
        end
        table.insert(batch.cars,car)
        local complete=true
        for _,u in entry.crew do
            if not u.ride or u.ride.v~=v then complete=false continue end
            car.riders[u]={ride=u.ride,handle=u.handle,id=u.id}
        end
        if not complete or v.seats[-1]~=car.driver then
            Crew.cancel(r,batch,note)
            return nil,"Incomplete boarding"
        end
    end
    return batch
end

function Crew.status(r,batch)
    if not batch or batch.closed or batch.field~=r or r.cleaning then return "closed" end
    local waiting=false
    for _,car in batch.cars do
        local v=car.vehicle
        if not sameBatch(r,car) then return "changed" end
        local boarding=false
        for u in car.riders do
            if u.ride.phase=="boarding" then boarding=true
            elseif u.ride.phase~="aboard" then return "changed" end
        end
        if boarding then waiting=true
        elseif not Motor.verifiedCrew(r,v) then return "changed" end
    end
    return if waiting then "boarding" else "ready"
end

return Crew
