-- Tracked shuttles share the spawn queue and cleanup ledger. A borrowed
-- car is only an observed seat map for tasks on our own infantry.
local Factions=require("rts_factions")
local I=require("rts_infantry")
local Orders=require("rts_orders")
local call=vise.native.call
local Motor={model="0xC38702A78B32861B"} -- vise-validate: model-hash (Vapid Shuttle)
local empty=string.rep("\0",16)
local function log(message) vise.log("[RTS Transport] "..message) end

local function identity(v,claim)
    local h=v.handle
    if v.borrowed then v.refusal,v.temporary=nil,nil end
    if claim and v.borrowed then return false end
    local exists=call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
    if exists==false then v.gone=true return false end
    if v.gone or exists~=true or call("ENTITY::IS_ENTITY_A_VEHICLE","h->b",h)~=true
        or call("ENTITY::GET_ENTITY_MODEL","h->u64",h)~=v.model then return false end
    local mission=call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
    if v.borrowed then
        if mission~=false or v.claimed or call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h)~=false then
            v.refusal="Mission car"
            return false
        end
        local controlled=call("VEHICLE::_GET_IS_VEHICLE_SCRIPT_CONTROLLED","h->b",h)
        if controlled~=false or call("VEHICLE::_IS_VEHICLE_TREATED_AS_MISSION","h->b",h)~=false then
            v.refusal="Scripted car"
            v.temporary=if controlled~=false then "script control" else "mission treatment"
            return false
        end
        local last=call("PLAYER::GET_PLAYERS_LAST_VEHICLE","->h")
        if last==h then v.refusal="Player vehicle" return false end
        return type(last)=="string" and #last==16 and (last==empty or vise.native.handle_valid(last))
    end
    if claim and not v.claimed and mission==false then
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,false)
        mission=call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
    end
    if mission~=true or call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h)~=true then return false end
    v.claimed=true
    return true
end

local function seat(v,index)
    return call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",v.handle,index)
end

local function seated(ride,u)
    local v=ride.v
    return identity(v,false) and v.seats[ride.seat]==u and seat(v,ride.seat)==u.handle
        and call("PED::IS_PED_IN_VEHICLE","h,h,b,b,b->b",u.handle,v.handle,false,false,false)==true
        and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)==v.handle
end

-- Seat, animation and ped occupancy can update on different ticks. A
-- negative seat read alone is never permission to clear a rider's task.
local function onFoot(u)
    return call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",u.handle,false,false,false)==false
        and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)==empty
        and call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",u.handle)==false
end

-- Verify every reported seat including positions the AI cannot walk to.
local function manifest(v,expectEmpty,stable,boarding)
    local n=call("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",v.handle)
    if not n or n<1 or n>15 or n%1~=0 then return false end
    if (stable or v.capacity) and n~=v.capacity then return false end
    v.capacity=n
    local passengers=0
    for index=-1,n-1 do
        local h=seat(v,index)
        local unit=v.seats[index]
        if index==-1 and v.originalDriver and h==v.originalDriver and not stable
            and (not unit or (unit.ride and unit.ride.phase=="boarding")) then continue end
        if h~=empty then
            if expectEmpty or not unit or h~=unit.handle or not unit.ride
                or unit.ride.v~=v or unit.ride.seat~=index then return false,"foreign occupant" end
            -- The seat and passenger count can publish before the ride
            -- animation finishes. Never relax checks for a drive or reset.
            if not (boarding and unit.ride.phase=="boarding")
                and (not seated(unit.ride,unit) or I.identity(unit)~="owned") then return false,"seat transition" end
            if index>=0 then passengers+=1 end
        elseif (stable and unit) or ((expectEmpty or stable)
            and call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,index)~=true) then
            return false
        end
    end
    if not boarding and passengers~=call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",v.handle) then
        return false,"passenger count"
    end
    return true
end

-- During entry the engine can report one of our passengers in another
-- real seat. Reconcile only a fully identified permutation or an unreserved
-- seat. A stranger, duplicate, driver change, or conflicting reservation
-- cannot redirect an order. Never write to a ped while checking the map.
local function reconcile(r,v)
    local known,seen,changes={},{},{}
    for i,u in v.seats do
        if i>=0 and u.ride and u.ride.v==v and u.ride.seat==i and table.find(r.units,u) then
            known[u.handle]=u
        end
    end
    local driver=v.seats[-1]
    local sliding=false
    for i=0,v.capacity-1 do
        local h=seat(v,i)
        if h==empty then continue end
        -- Some cars publish the driver in the front passenger seat
        -- while climbing across. Never assign that seat or dispatch a
        -- passenger until the actual driver seat is confirmed.
        if driver and h==driver.handle and driver.ride and driver.ride.phase=="boarding"
            and table.find(r.units,driver) and (seat(v,-1)==empty or seat(v,-1)==h) then
            sliding=true
            continue
        end
        local u=known[h]
        if not u then return false end
        if seen[u] then return false,"seat transition" end
        seen[u]=true
        if v.seats[i]~=u then
            if not v.slots or not table.find(v.slots,i) then return false,"seat transition" end
            table.insert(changes,{unit=u,from=u.ride.seat,to=i})
        end
    end
    if sliding then return false,"seat transition" end
    if #changes==0 then return false end
    local saved=v.seats
    local nextSeats=table.clone(saved)
    for _,c in changes do nextSeats[c.from]=nil end
    for _,c in changes do
        if nextSeats[c.to] then return false,"seat transition" end
        nextSeats[c.to]=c.unit
    end
    v.seats=nextSeats
    for _,c in changes do c.unit.ride.seat=c.to end
    local ok,confirmed=pcall(function()
        for _,c in changes do
            local u=c.unit
            if not seated(u.ride,u) or I.identity(u)~="owned" then return false end
        end
        return manifest(v,false,false,true)
    end)
    if not ok or not confirmed then
        v.seats=saved
        for _,c in changes do c.unit.ride.seat=c.from end
        return false,"seat transition"
    end
    for _,c in changes do
        c.unit.ride.waiting=nil
        log(string.format("Confirmed #%d vehicle #%d seat %d -> %d",c.unit.id,v.id,c.from,c.to))
    end
    return true
end

-- The engine setter is void. Only a native observation updates displayed state.
local function readEngine(v)
    local ok,on=pcall(call,"VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING","h->b",v.handle)
    v.engineKnown=ok and type(on)=="boolean"
    if not v.engineKnown then return nil end
    v.engine=on
    return on
end

-- Parked, unclaimed and engine-off are independent requirements. Never
-- promote an uncertain read to permission or fall back to a hijack.
local function parked(v)
    local still=call("VEHICLE::_GET_IS_VEHICLE_PARKED","h->b",v.handle)
    if still~=true then return false,if still==false then "Car not parked" else "Parking status unknown" end
    local free=call("VEHICLE::_GET_IS_VEHICLE_PARKED_AND_UNCLAIMED","h->b",v.handle)
    if free~=true then return false,if free==false then "Car already claimed" else "Car claim unknown" end
    local engine=readEngine(v)
    if engine~=false then return false,if engine==true then "Engine running" else "Engine status unknown" end
    return true
end

function Motor.position(s,p)
    if not I.loaded(s,p) then return nil,"Terrain still loading" end
    local q,why=I.ground(p)
    if not q then return nil,why end
    if I.distance2(s.origin or s,q)<5^2 then return nil,"Too close to player" end
    -- Use the camera bearing. Sample the vehicle footprint at both ends.
    q.heading=s.yaw or 0
    local dx,dy=-math.sin(q.heading),math.cos(q.heading)
    for _,offset in {0,-2.4,2.4} do
        local pos={x=q.x+dx*offset,y=q.y+dy*offset,z=q.z}
        local floor=I.ground(pos)
        if not floor or math.abs(floor.z-q.z)>0.42 then return nil,"Use level ground" end
        if I.near(pos,1,2.45) or I.near(pos,2,4.1) or I.near(pos,3,1.8) then return nil,"Van needs more space" end
    end
    return q
end

function Motor.prepare(v,p)
    local h=v.handle
    assert(identity(v,true),"Vehicle ownership refused")
    assert(manifest(v,true),"Vehicle occupied")
    call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
    call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,255,false)
    call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY","h,b,i32,b->b",h,true,0,true)
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert((x-p.x)^2+(y-p.y)^2<2^2 and math.abs(z-p.z)<2,"Van moved while placing")
    v.pos,v.ready,v.heading={x=x,y=y,z=z},true,p.heading
    v.transport,v.dirty=true,true
    v.cautious,v.engine=false,false
    readEngine(v)
    log(string.format("Van #%d at %.1f %.1f %.1f passenger slots %d",v.id,x,y,z,v.capacity))
end

-- A shuttle is selectable by its projected body as well as its badge.
-- Save the last presented rectangle for press / release hit testing.
function Motor.project(v,project)
    local p=v.pos
    local x,y=project({x=p.x,y=p.y,z=p.z+0.95})
    v.u,v.v,v.box=x,y,nil
    if not x then return end
    local h=v.heading or 0
    local a,b=math.cos(h),math.sin(h)
    local box={vehicle=v,x=x,y=y,l=x,t=y,r=x,b=y}
    for _,offset in {{0,2.6},{0,-2.6},{1.1,0},{-1.1,0}} do
        local u,w=project({x=p.x+offset[1]*a-offset[2]*b,y=p.y+offset[1]*b+offset[2]*a,z=p.z+0.45})
        if u then
            box.l,box.r=math.min(box.l,u),math.max(box.r,u)
            box.t,box.b=math.min(box.t,w),math.max(box.b,w)
        end
    end
    v.box=box
end

local Markers=require("rts_markers")

function Motor.hit(event)
    if event.drag then return end
    local match,best=nil,math.huge
    for _,box in event.vehicles or {} do
        if Markers.contains(box.mark,event.u,event.v) and box.vehicle.ready and not box.vehicle.gone then return box.vehicle end
    end
    if not event.vehicles or #event.vehicles==0 then return end
    for _,icon in event.screen or {} do
        if Markers.contains(icon.mark,event.u,event.v) then return end
    end
    for _,box in event.vehicles do
        local v=box.vehicle
        local d=((box.x-event.u)*event.w)^2+((box.y-event.v)*event.h)^2
        local pad=event.h*0.009
        local body=event.u>=box.l-pad/event.w and event.u<=box.r+pad/event.w
            and event.v>=box.t-pad/event.h and event.v<=box.b+pad/event.h
        if v.ready and not v.gone and d<best and (body or d<=(0.03*event.h)^2) then
            match,best=v,d
        end
    end
    return match
end

function Motor.selected(v)
    if not v.ready or v.gone then return false end
    if v.selected then return true end
    for _,u in v.seats do if u.selected then return true end end
    return false
end

local function speed(v)
    local rate=call("ENTITY::GET_ENTITY_SPEED","h->f32",v.handle)
    return if type(rate)=="number" and rate>=0 and rate<math.huge then rate else -1
end

local function slow(v,limit)
    local rate=speed(v)
    return rate>=0 and rate<limit
end

local function configure(r,v,engine,cautious)
    if not v or v.borrowed or not table.find(r.vehicles,v) or not v.transport or v.model~=Motor.model
        or not v.ready or v.gone or not v.claimed or r.cleaning or Factions.locked(r)
        or v.pending or v.trip or v.stopping or v.unload or not identity(v,false)
        or call("ENTITY::IS_ENTITY_DEAD","h->b",v.handle)~=false then
        return false,"Van unavailable"
    end
    if (engine~=nil and type(engine)~="boolean") or (cautious~=nil and type(cautious)~="boolean") then
        return false,"Invalid van options"
    end
    for _,u in v.seats do
        if not u.ride or u.ride.phase~="aboard" or not table.find(r.units,u) or u.side~=v.side then
            return false,"Wait for boarding"
        end
    end
    if not manifest(v,false,true) then return false,"Check van occupants" end
    local rate=speed(v)
    if not (rate>=0 and rate<0.1) then return false,"Stop van before editing" end
    if engine~=nil then
        local current=readEngine(v)
        if current==nil then return false,"Engine status unavailable" end
        if current~=engine then
            call("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",v.handle,engine,true,not engine)
            if readEngine(v)~=engine then return false,"Engine change unconfirmed" end
        end
    end
    -- Save the profile only after any requested engine change was confirmed.
    if cautious~=nil then v.cautious=cautious end
    return true,if v.cautious then "Van saved - cautious" else "Van saved - normal"
end

function Motor.configure(r,v,engine,cautious,note)
    local ok,applied,message=pcall(configure,r,v,engine,cautious)
    if not ok then
        log("Options failed: "..tostring(applied))
        note(r,"Van options unavailable")
        return false
    end
    note(r,message)
    return applied
end

local function release(v,u,index)
    v.seats[index]=nil
    Orders.clear(u)
    u.ride=nil
end

-- Keep the complete manifest for safety. Only reserve doors a pedestrian
-- can reach without warping. Model capacities include extra scripted seats.
local function access(v)
    local n=call("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS","u64->i32",v.model)
    if not n or n<1 or n>16 or n%1~=0 then return false end
    v.slots={-1}
    for index=0,math.min(v.capacity-1,n-2) do
        if call("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",v.handle,index)==false then
            table.insert(v.slots,index)
        end
    end
    log(string.format("Car seats model=%d capacity=%d walk=%s",n,v.capacity,table.concat(v.slots,",")))
    return true
end

-- Remember only the group present when this order was given. Don't
-- fragment it if the driver is refused, the order changes or the car leaves.
local function rememberOverflow(v,squad)
    for _,u in squad do
        if not u.ride and u.side==v.side and u.team and Factions.alive(u) then
            v.overflow=v.overflow or {members={}}
            v.overflow.members[u]=u.team
        end
    end
end

local function splitFoot(r,v,u,team)
    if not team or u.team~=team or u.ride or not Factions.alive(u) or u.side~=v.side
        or not table.find(r.units,u) then return false end
    if not I.live(u) or not onFoot(u) then return false,true end
    local shared,selected=false,false
    for _,mate in v.seats do
        if mate.team==team and mate.ride and mate.ride.v==v and Factions.alive(mate) then
            shared=true
            if mate.selected then selected=true end
        end
    end
    if not shared then return false end
    u.team=nil
    if selected then u.selected=false end
    local last
    for _,mate in r.units do
        if mate.team~=team or not Factions.alive(mate) then continue end
        if last then last=nil break end
        last=mate
    end
    if last then last.team=nil end
    log(string.format("Split #%d on foot from squad %d for vehicle #%d",u.id,team.id,v.id))
    return true
end

local function confirmedDriver(r,v)
    local d=v.seats[-1]
    return not r.cleaning and not v.unload and not v.suspended and not v.settling and d and d.ride
        and d.ride.phase=="aboard" and table.find(r.units,d) and seated(d.ride,d) and I.live(d)
        and manifest(v,false,false,true)
end

local function idle(u)
    return not (u.order or u.move or u.advance or u.holding or u.target or u.street or u.inside or u.equipping or u.outSince)
end

-- A single contradictory foot read can coincide with driver confirmation.
-- Recheck idle overflow once on the next vehicle observation. A new order,
-- selection, driver or group invalidates that observation.
local function splitOverflow(r,v,note)
    local list=v.overflow
    if not list then return end
    local driver=v.seats[-1]
    if v.unload or v.trip or not driver then v.overflow=nil return end
    if list.retry then
        v.overflow=nil
        if r.now>list.retry or list.driver~=driver.ride or list.order~=v.pending then return end
    end
    if not confirmedDriver(r,v) then return end
    v.overflow=nil
    local n=0
    for u,team in list.members do
        if list.retry and (not idle(u) or list.selected[u]~=u.selected) then continue end
        local split,uncertain=splitFoot(r,v,u,team)
        if split then n+=1
        elseif uncertain and not list.retry and idle(u) then
            v.overflow=v.overflow or {members={},selected={},driver=driver.ride,order=v.pending,retry=r.now+0.5}
            v.overflow.members[u],v.overflow.selected[u]=team,u.selected
        end
    end
    if n>0 then note(r,n.." split off - no seats") end
end

local function board(r,v,squad,note)
    if not Orders.oneSide(squad) then note(r,"Use one team") return end
    if r.cleaning or Factions.locked(r) or v.suspended or v.settling or not v.ready or not identity(v,false)
        or not manifest(v,false) or not slow(v,0.8) or v.unload or v.trip or v.stopping
        or (v.pending and v.pending.continuation) then note(r,"Transport unavailable") return end
    -- An empty handle alone does not guarantee a reservable driver seat.
    -- Never add riders to an orphaned or exiting crew.
    local pilot=v.seats[-1]
    if next(v.seats) and (not pilot or not pilot.ride or pilot.ride.v~=v or pilot.ride.seat~=-1
        or pilot.side~=v.side or not pilot.claimed or not Factions.alive(pilot)
        or not table.find(r.units,pilot) or not I.live(pilot)
        or (pilot.ride.phase~="boarding" and (pilot.ride.phase~="aboard" or not seated(pilot.ride,pilot)))) then
        note(r,"Check driver and seats")
        return
    end
    local count=0
    for _,u in squad do
        if count>=math.min(6,v.capacity+1) then break end
        if u.side~=v.side or not u.ready or u.dead or not u.claimed or u.ride or not table.find(r.units,u)
            or u.inside or u.outSince or u.equipping or (u.move and u.move.entry)
            or not I.live(u) or not onFoot(u) then continue end
        for slot=1,if v.slots then #v.slots else math.min(6,v.capacity+1) do
            local i=if v.slots then v.slots[slot] else slot-2
            if i>=0 and not v.seats[-1] then note(r,"Driver seat unavailable") return end
            if v.seats[i] or seat(v,i)~=empty or call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,i)~=true
                or (i>=0 and call("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",v.handle,i)~=false) then continue end
            if v.borrowed and (slot~=count+1 or not identity(v,false)
                or call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v.handle)~=1
                or not manifest(v,count==0) or not slow(v,0.1)) then
                v.unload=true
                note(r,"Car no longer available")
                return false,"Car no longer available"
            end
            -- The first entry can cause the car to lose parked status.
            -- Verify it again just before that first task, while empty.
            if v.borrowed and count==0 then
                local eligible,reason=parked(v)
                if not eligible then return false,reason end
            end
            I.hold(u)
            Orders.replace(u,"Board")
            v.seats[i]=u
            u.ride={v=v,seat=i,check=seated,team=u.team,phase="boarding",since=r.now}
            call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",u.handle,v.handle,if v.borrowed then -1 else 25000,i,2,0)
            log(string.format("Board #%d vehicle #%d seat %d",u.id,v.id,i))
            count+=1
            break
        end
    end
    if v.borrowed then v.crew=count end
    if count>0 and v.overflow and v.overflow.retry then v.overflow=nil end
    if count>0 and count<#squad then rememberOverflow(v,squad) end
    note(r,if count>0 then string.format("Boarding %d / %d",count,#squad) else "Select same-side infantry")
    return count>0
end

-- Check all proposed groups before committing the first crew. This is
-- only a snapshot. Actual boarding must repeat its own per-seat checks.
function Motor.canBoardEmpty(r,v,squad)
    if r.cleaning or r.staging or r.equip or Factions.locked(r) or not table.find(r.vehicles,v)
        or v.borrowed or not v.claimed or v.model~=Motor.model or not v.transport or not v.ready
        or v.gone or v.suspended or v.settling or v.pending or v.trip or v.stopping or v.unload
        or next(v.seats) or #squad==0 or not identity(v,false)
        or call("ENTITY::IS_ENTITY_DEAD","h->b",v.handle)~=false or not slow(v,0.1)
        or not manifest(v,true,true) then return false end
    local available=1
    for i=0,math.min(4,v.capacity-1) do
        if call("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",v.handle,i)==false then available+=1 end
    end
    if #squad>available then return false end
    local seen={}
    for _,u in squad do
        if seen[u] or not table.find(r.units,u) or not Factions.alive(u) or not u.claimed
            or u.side~=v.side or u.ride or u.vehicleWait or u.equipping or u.inside or u.outSince
            or u.move or u.target or u.advance or u.street or not I.live(u) or not onFoot(u) then return false end
        seen[u]=true
    end
    return true
end

function Motor.board(r,v,squad,note)
    if v.borrowed or not table.find(r.vehicles,v) then note(r,"Transport unavailable") return false end
    return board(r,v,squad,note)
end

-- Never search continuously or fall through to another car after refusal.
-- Use the same itemset bridge as door picking, restricted to vehicles.
local function nearbyCar(p)
    local set=call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if not set or set<0 then return end
    local ok,h=pcall(function()
        call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",p.x,p.y,p.z,4,set,2)
        if call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)~=1 then return end
        local item=call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",0,set)
        if not item or item=="0x0000000000000000" then return end
        return call("MISC::_GET_ENTITY_FROM_ITEM","u64->h",item)
    end)
    call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    if ok and type(h)=="string" and #h==16 and vise.native.handle_valid(h) then return h end
end

local function drivable(v)
    return call("ENTITY::IS_ENTITY_DEAD","h->b",v.handle)==false
        and call("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b,b->b",v.handle,false,false)==true
end

-- A hijack is an entry task on an owned infantryman. A stopped civilian
-- driver may occupy -1 while that task runs. Never grant the same exception
-- to passengers, a replacement driver, the player or mission peds.
local function streetDriver(r,h)
    if type(h)~="string" or #h~=16 or h==empty or not vise.native.handle_valid(h) then return false end
    for _,owned in {r.units,r.responders or {}} do
        for _,u in owned do if u.handle==h then return false end end
    end
    return call("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true
        and call("ENTITY::IS_ENTITY_A_PED","h->b",h)==true
        and call("PED::IS_PED_A_PLAYER","h->b",h)==false
        and call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)==false
        and call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h)==false
        and call("ENTITY::IS_ENTITY_DEAD","h->b",h)==false
end

local function takeover(r,v,squad,note)
    local who=seat(v,-1)
    if who~=empty then
        if not streetDriver(r,who) then return false,"Protected driver" end
        v.originalDriver=who
    end
    if not manifest(v,true) then return false,"Choose a car without passengers" end
    if not access(v) then return false,"Seats unavailable" end
    local driver=squad[1]
    if not identity(v,false) or not I.live(driver) or seat(v,-1)~=who then return false,"Driver changed" end
    -- Reserve passenger slots now so a queued route cannot leave them
    -- behind. Dispatch passengers only after the new driver is seated.
    r.serial+=1
    v.id,v.ready,v.dirty=r.serial,true,true
    v.breakIn=who==empty and (v.lock==2 or v.lock==7)
    table.insert(r.vehicles,v)
    local count=math.min(#squad,6,#v.slots)
    v.crew=count
    for j=1,count do
        local u=squad[j]
        if not I.live(u) or not onFoot(u) then return false,"Crew unavailable" end
        local index=v.slots[j]
        I.hold(u)
        Orders.replace(u,"Board")
        v.seats[index]=u
        u.ride={v=v,seat=index,check=seated,team=u.team,phase="boarding",since=r.now,waiting=index>=0}
    end
    call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",driver.handle,v.handle,-1,-1,2,0)
    if count<#squad then rememberOverflow(v,squad) end
    log(string.format("Hijack #%d car #%d occupied=%s crew=%d",driver.id,v.id,tostring(who~=empty),count))
    note(r,if count<#squad then string.format("Seats %d / %d selected",count,#squad)
        elseif v.breakIn then "Approaching locked car" elseif who==empty then "Taking car" else "Taking driver seat")
    return true
end

local function borrow(r,squad,p,v,note)
    if r.cleaning or Factions.locked(r) or r.equip or not squad or #squad==0 then return false,"Select available infantry" end
    if not I.loaded(r.center,p) then return false,"Terrain still loading" end
    -- The ray identifies a specific car even if two cars are side by side.
    -- Only a ground click uses the unambiguous neighbourhood query.
    local h=if p.vehicle then p.vehicle else nearbyCar(p)
    if not h or not vise.native.handle_valid(h) or call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true
        or call("ENTITY::IS_ENTITY_A_VEHICLE","h->b",h)~=true then return false,"Click directly on a car" end
    for _,existing in r.vehicles do if existing.handle==h then return false,"Car already in use" end end
    local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    if type(model)~="string" or #model~=18 or model=="0x0000000000000000"
        or call("VEHICLE::IS_THIS_MODEL_A_CAR","u64->b",model)~=true then return false,"Choose a road car" end
    v.handle,v.model=h,model
    if not identity(v,false) then return false,v.refusal or "Protected car" end
    if not drivable(v) then return false,"Car unavailable" end
    local lock=call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",h)
    v.lock=lock
    local rate=speed(v)
    if rate<0 then return false,"Car speed unknown" end
    log(string.format("Car %s hit=%s lock=%s speed=%.2f",if v.hijack then "hijack" else "parked",tostring(p.vehicle~=nil),tostring(lock),rate))
    if not (rate>=0 and rate<(if v.hijack then 4 else 0.1)) then return false,"Choose a stopped car" end
    if v.hijack then
        -- Let the native entry task handle breakable locks. No blanket
        -- unlock or vehicle ownership change is needed to request entry.
        if lock~=0 and lock~=1 and lock~=2 and lock~=7 then return false,"Protected lock" end
    else
        if lock~=1 then return false,if lock==nil then "Lock status unknown" else "Car locked" end
        if not manifest(v,true) then return false,"Choose an empty car" end
        if not access(v) then return false,"Seats unavailable" end
        local eligible,reason=parked(v)
        if not eligible then return false,reason end
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if not ((x-p.x)^2+(y-p.y)^2<16 and math.abs(z-p.z)<2.5) then return false,"Car moved" end
    v.pos={x=x,y=y,z=z}
    v.heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",h)
    if not (math.abs(v.heading)<math.huge) then return false,"Car unavailable" end
    v.side=squad[1].side
    local seen={}
    for _,u in squad do
        if not table.find(r.units,u) or seen[u] or u.side~=v.side or not u.ready or u.dead or not u.claimed
            or u.ride or u.inside or u.outSince or u.equipping or (u.move and u.move.entry) or not I.live(u)
            or not onFoot(u) then return false,"Use one team on foot" end
        seen[u]=true
    end
    if v.hijack then return takeover(r,v,squad,note) end
    r.serial+=1
    v.id,v.ready,v.dirty=r.serial,true,true
    table.insert(r.vehicles,v)
    local accepted,reason=board(r,v,squad,note)
    if accepted then
        log(string.format("Parked Car #%d checked empty, unlocked, parked, unclaimed and engine off. Boarding %d",v.id,v.crew))
    end
    return accepted,reason
end

function Motor.borrow(r,squad,p,note,quiet)
    local v={borrowed=true,hijack=p.hijack,transport=true,seats={}}
    local ok,accepted,reason=pcall(borrow,r,squad,p,v,note)
    if ok and accepted then return v end
    if not ok then log("Car query failed: "..tostring(accepted)) end
    if v.id then
        v.unload=true
        if not next(v.seats) then table.remove(r.vehicles,table.find(r.vehicles,v)) end
    end
    if not quiet or v.id then note(r,reason or "Car unavailable") end
    return nil,v.id~=nil
end

-- An explicit nearest-car order uses a small vehicle-only query. Only
-- one candidate is tasked, using the same checks as an exact mouse hit.
local function candidates(pos,set,occupied)
    call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",pos.x,pos.y,pos.z,32,set,2)
    local list={}
    for i=0,math.min(16,call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set))-1 do
        local item=call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",i,set)
        if not item or item=="0x0000000000000000" then continue end
        local h=call("MISC::_GET_ENTITY_FROM_ITEM","u64->h",item)
        if not h or not vise.native.handle_valid(h) or call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true
            or call("ENTITY::IS_ENTITY_A_VEHICLE","h->b",h)~=true then continue end
        local rate=call("ENTITY::GET_ENTITY_SPEED","h->f32",h)
        if not (rate>=0 and rate<1.25) then continue end
        local driver=call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",h,-1)
        if (driver~=empty)~=occupied then continue end
        local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
        local d=(x-pos.x)^2+(y-pos.y)^2
        if d<=32^2 and math.abs(z-pos.z)<3.5 then
            table.insert(list,{vehicle=h,x=x,y=y,z=z,d=d,hijack=true})
        end
    end
    table.sort(list,function(a,b) return a.d<b.d end)
    return list
end

function Motor.nearest(r,squad,occupied,note)
    local lead=squad[1]
    if r.cleaning or not lead or not lead.pos or lead.dead or lead.ride or not table.find(r.units,lead) then return end
    local set=call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if not set or set<0 then return end
    local ok,list=pcall(candidates,lead.pos,set,occupied)
    call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    if not ok then log("Car search failed: "..tostring(list)) return end
    for i=1,math.min(3,#list) do
        local v,committed=Motor.borrow(r,squad,list[i],note,true)
        if v or committed then return v,committed end
    end
end

local function crewReady(r,v)
    local driver=v.seats[-1]
    if not driver or not driver.ride or driver.ride.phase~="aboard" or not seated(driver.ride,driver)
        or not I.live(driver) or not manifest(v,false,true) then return false end
    for index,u in v.seats do
        if not table.find(r.units,u) or u.side~=v.side or not u.claimed or u.dead or u.gone or u.vehicleWait
            or not u.ride or u.ride.phase~="aboard" or u.ride.v~=v or u.ride.seat~=index
            or seat(v,index)~=u.handle or call("ENTITY::IS_ENTITY_DEAD","h->b",u.handle)~=false then return false end
    end
    return true
end

-- Selecting a saved crew cannot grant control over a different vehicle or
-- passengers that boarded later. The caller also verifies exact membership.
function Motor.verifiedCrew(r,v)
    return not r.cleaning and v.ready and v.transport and not v.gone and not v.unload and not v.suspended
        and table.find(r.vehicles,v)~=nil and (v.borrowed or (v.claimed and v.model==Motor.model))
        and identity(v,false) and call("ENTITY::IS_ENTITY_DEAD","h->b",v.handle)==false and crewReady(r,v)
end

local function queuedTrip(v)
    return v.pending or v.trip or (v.stopping and v.stopping.trip)
end

function Motor.routeLabel(v)
    local trip=queuedTrip(v)
    if trip then
        local n=trip.waypoints and #trip.waypoints or 0
        return if n>0 then "Drive +"..n else "Drive"
    end
    return if v.stopping then "Stop" elseif v.unload then "Unload" else nil
end

-- Store the tail on the current trip. Cancelling, losing the driver,
-- unloading or replacing that trip also invalidates all subsequent legs.
local function appendDrive(r,v,p,trip,note)
    local driver=v.seats[-1]
    if trip.driver~=driver.ride or not I.live(driver)
        or (if trip==v.pending then not manifest(v,false,false,true) else not crewReady(r,v)) then
        note(r,"Check driver and seats")
        return
    end
    local tail=trip.waypoints or {}
    if #tail>=Orders.limit-1 then note(r,"Route full") return end
    local dest=I.ground(p)
    if not dest then note(r,"Choose clear road") return end
    if I.distance2(tail[#tail] or trip.goal or trip,dest)<4.5^2 then
        note(r,"Point too close")
        return
    end
    table.insert(tail,dest)
    trip.waypoints=tail
    note(r,"Queued drive #"..v.id.." +"..#tail)
    return true
end

local function drivePoint(r,v,p,note)
    local dest=I.ground(p)
    if not dest or I.near(dest,1,2.5) or I.near(dest,2,3.5) then note(r,"Choose clear road") return end
    local length=math.sqrt(I.distance2(v.pos,dest))
    if length<4.5 then note(r,"Choose a point farther ahead") return end
    return dest,length
end

local function drive(r,v,p,note,retry)
    local driver=v.seats[-1]
    local tail
    if p==v.pending then
        tail,v.pending=p.waypoints,nil
    end
    if r.cleaning or Factions.locked(r) or not v.ready or v.gone or v.unload or v.suspended or not table.find(r.vehicles,v)
        or not v.transport or (not v.borrowed and (not v.claimed or v.model~=Motor.model))
        or not identity(v,false) or call("ENTITY::IS_ENTITY_DEAD","h->b",v.handle)~=false then
        note(r,"Transport unavailable")
        return
    end
    if not driver or not driver.ride or driver.ride.v~=v or driver.ride.seat~=-1
        or driver.side~=v.side or not table.find(r.units,driver) then note(r,"Board a driver first") return end
    if not I.loaded(r.center,p) then note(r,"Terrain still loading") return end
    local trip=queuedTrip(v)
    if p.append and trip and not retry then return appendDrive(r,v,p,trip,note) end
    -- A destination entered while the doors are still open must survive
    -- boarding. Recheck the entire manifest and ground before dispatch.
    for _,u in v.seats do
        if v.settling or (u.ride and u.ride.phase=="boarding") then
            if retry then return end
            -- A refused replacement must not erase an already accepted
            -- route. Check again at dispatch after everyone is seated.
            if v.pending and not drivePoint(r,v,p,note) then return end
            if v.overflow and v.overflow.retry then v.overflow=nil end
            v.pending={x=p.x,y=p.y,z=p.z,driver=driver.ride,untilTime=r.now+(if v.hijack then 65 else 28),waypoints=tail}
            note(r,"Drive queued for vehicle #"..v.id)
            return
        end
    end
    if not crewReady(r,v) then note(r,"Check driver and seats") return end
    local dest,length=drivePoint(r,v,p,note)
    if not dest then return end
    if v.borrowed then
        if not table.find(r.units,driver) or not identity(v,false) or not drivable(v)
            or not manifest(v,false,true) then note(r,"Check driver and seats") return end
    else
        -- Release only the stop requested on our own shuttle. A new
        -- destination may arrive before the previous halt task expires.
        if v.haltApplied then
            call("VEHICLE::STOP_BRINGING_VEHICLE_TO_HALT","h->",v.handle)
            v.haltApplied=nil
        end
        call("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",v.handle,true,true,false)
        readEngine(v)
    end
    local pace=if length>60 then 10 else 5
    if v.cautious then pace*=0.6 end
    -- Keep stop-for-pedestrians/cars/lights. For short manoeuvres also
    -- allow off-road avoidance and native shortcut links on 1.0.2.1.
    local flags=if length<=60 and not v.cautious then 0x00184183 else 0x00104083
    local initial=speed(v)
    if retry and (initial<0 or initial>=0.1) then note(r,"Standstill lost") return end
    call("TASK::TASK_VEHICLE_DRIVE_TO_COORD","h,h,v3,f32,i32,u64,i32,f32,f32->",
        driver.handle,v.handle,dest.x,dest.y,dest.z,pace,0,v.model,
        flags,2.5,if length>60 then 12 else 80)
    v.brake,v.holdUntil,v.stopping=nil,nil,nil
    if retry then
        -- A retry is still the same trip, including the original timeout.
        log(string.format("Retry drive #%d stationary %.1fs remaining %.1f",v.id,r.now-v.trip.start,length))
        note(r,"Retrying drive #"..v.id)
        return true
    end
    if v.overflow and v.overflow.retry then v.overflow=nil end
    v.pending=nil
    v.trip={start=r.now,driver=driver.ride,goal=dest,from=v.pos,best=length,length=length,waypoints=tail,
        progress=r.now,remaining=length,departed=initial>=0.1,unknownSpeed=initial<0,
        peakSpeed=initial,peakDistance=0,samples=0,protectedReads=0}
    -- Requested brake duration is context only. It cannot establish
    -- whether GTA kept the temporary action after a new drive command.
    log(string.format("Driving #%d to %.1f %.1f %.1f speed=%.2f brakeWindow=%.2f",
        v.id,dest.x,dest.y,dest.z,initial,math.max(0,(v.tempUntil or 0)-r.now)))
    note(r,string.format("Driving #%d  %.0f m",v.id,length))
    return true
end

function Motor.drive(r,v,p,note)
    return drive(r,v,p,note,false)
end

-- Task 27 brakes through the seated driver. Clearing a task once leaves
-- a car coasting or lets the new driver pull away during passenger entry.
local function stopDriver(r,v)
    if v.holdUntil and r.now<v.holdUntil then return end
    local driver=v.seats[-1]
    if not driver or not driver.ride or driver.ride.phase~="aboard" or not table.find(r.units,driver)
        or not seated(driver.ride,driver) or not I.live(driver) or not manifest(v,false) then return end
    if v.unload and not v.brake then call("TASK::CLEAR_PED_TASKS","h,b,b->",driver.handle,false,false) end
    call("TASK::TASK_VEHICLE_TEMP_ACTION","h,h,i32,i32->",driver.handle,v.handle,27,2500)
    v.brake,v.holdUntil,v.tempUntil=true,r.now+1.8,r.now+2.5
end

local function brake(r,v)
    if v.borrowed then stopDriver(r,v)
    elseif not v.brake then
        call("VEHICLE::BRING_VEHICLE_TO_HALT","h,f32,i32,b,b->",v.handle,3.0,1500,false,false)
        v.brake,v.haltApplied=true,true
    end
end

-- Called once per selected vehicle. Cancellation never clears a climber's
-- task or moves a rider. A partial boarding uses the normal unload path.
-- A seated crew stays aboard while we independently observe the stop.
function Motor.stop(r,v)
    if r.cleaning or Factions.locked(r) or not v or not table.find(r.vehicles,v)
        or not v.ready or v.gone or v.suspended or v.settling or v.unload or not v.seats[-1]
        or not v.transport or (not v.borrowed and (not v.claimed or v.model~=Motor.model))
        or not identity(v,false) or call("ENTITY::IS_ENTITY_DEAD","h->b",v.handle)~=false then
        return false,"Stop unavailable"
    end
    local boarding=false
    for index,u in v.seats do
        if not table.find(r.units,u) or not u.claimed or u.side~=v.side or not u.ride
            or u.ride.v~=v or u.ride.seat~=index or u.dead or not I.live(u) then return false,"Check crew" end
        if u.ride.phase=="boarding" then boarding=true end
    end
    if boarding then
        if not manifest(v,false,false,true) then return false,"Check vehicle seats" end
        v.pending,v.overflow,v.trip,v.stopping,v.unload=nil,nil,nil,nil,true
        return true,"Boarding cancelled - unloading"
    end
    if not crewReady(r,v) then return false,"Check driver and seats" end
    v.pending,v.overflow=nil,nil
    if v.stopping and not v.stopping.trip then return true,"Stopping #"..v.id end
    local driver=v.seats[-1]
    -- Cancel the native drive as well as its script record. A temporary
    -- brake alone could expire and let the old route resume.
    if v.trip or v.stopping then call("TASK::CLEAR_PED_TASKS","h,b,b->",driver.handle,false,false) end
    v.trip,v.brake,v.holdUntil=nil,nil,nil
    v.stopping={start=r.now,driver=driver.ride}
    brake(r,v)
    log("Stop requested #"..v.id)
    return true,"Stopping #"..v.id
end

-- An ambient vehicle can despawn or become a mission vehicle while the
-- troops are approaching. Cancel on foot only. A seated unit stays on
-- the cleanup ledger until a safe exit or a confirmed return to foot.
local function cancelApproach(r,v)
    v.ready,v.unload,v.trip,v.pending,v.overflow,v.stopping=false,true,nil,nil,nil,nil
    for i,u in v.seats do
        if not table.find(r.units,u) then continue end
        if call("ENTITY::DOES_ENTITY_EXIST","h->b",u.handle)==false then
            u.gone,u.dead=true,true
            release(v,u,i)
        elseif onFoot(u) then
            if I.live(u) then I.hold(u) end
            release(v,u,i)
        end
    end
end

-- A timed-out passenger may leave a confirmed crew. Every other
-- failure (including a driver failure) still cancels the queued route.
local function missed(r,v,u,index,note,canSplit)
    local queued,team=v.pending~=nil,u.ride.team
    release(v,u,index)
    if v.crew then v.crew=math.max(0,v.crew-1) end
    if canSplit and index>=0 and team and confirmedDriver(r,v) and splitFoot(r,v,u,team) then
        note(r,"#"..u.id.." split off on foot")
        return
    end
    v.pending=nil
    if v.trip or v.stopping then
        v.trip,v.stopping,v.unload=nil,nil,true
        note(r,"Crew changed - unloading")
    end
    if index==-1 then v.overflow=nil end
    if not v.unload and not r.cleaning then
        log(string.format("No board #%d vehicle #%d seat %d queued=%s",u.id,v.id,index,tostring(queued)))
        note(r,if queued then "Crew changed - reissue drive" else "Board cancelled #"..u.id)
    end
end

-- A normal entry task gets first refusal. For an explicit hijack of an
-- empty breakable car, allow one native theft attempt at the door. Never
-- unlock a fleet, warp a soldier or try this on a protected/occupied car.
local function attemptEntry(r,v,driver,note)
    local ride=driver.ride
    if not v.breakIn or v.reentered or v.unload or r.cleaning or v.trip or v.originalDriver
        or not ride or ride.phase~="boarding" or ride.seat~=-1 or not driver.pos
        or r.now-ride.since<7 or I.distance2(driver.pos,v.pos)>3.3^2
        or math.abs(driver.pos.z-v.pos.z)>2 or r.now<(v.retryLock or 0) then return end
    v.retryLock=r.now+0.55
    if not table.find(r.units,driver) or not I.live(driver) or not identity(v,false) or not drivable(v)
        or call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",driver.handle,false,false,false)~=false
        or seat(v,-1)~=empty or not slow(v,0.3) or not manifest(v,false,false,true) then return end
    for i=0,v.capacity-1 do if seat(v,i)~=empty then return end end
    local lock=call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v.handle)
    -- Theft can change the lock and terminate the approach without
    -- assigning the seat. Resume walking in once, never during a climb.
    if lock==1 then
        if (v.forced and r.now-v.forced<1)
            or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",driver.handle)~=false
            or call("VEHICLE::_GET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h->b",v.handle,driver.handle)~=false
            or call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,-1)~=true then return end
        v.reentered=true
        call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",driver.handle,v.handle,-1,-1,2,0)
        log(string.format("Door open #%d car #%d - retry driver seat",driver.id,v.id))
        note(r,"Boarding driver")
        return
    end
    if v.forced or (lock~=2 and lock~=7) then return end
    v.forced=r.now
    local trying=call("PED::IS_PED_TRYING_TO_ENTER_A_LOCKED_VEHICLE","h->b",driver.handle)
    local ok,err=pcall(call,"VEHICLE::_FORCE_VEHICLE_THEFT_BY_PED","h,h,b->",v.handle,driver.handle,true)
    local after=call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v.handle)
    log(string.format("Break-in #%d car #%d at door lock %d -> %s trying=%s native=%s",
        driver.id,v.id,lock,tostring(after),tostring(trying),if ok then "requested" else tostring(err)))
    note(r,if ok then "Trying locked door" else "Entry unavailable")
end

-- One alternate door for a stalled passenger. Never replace a native
-- animation already in progress or take another unit's reservation.
local function retryDoor(r,v,u)
    local ride=u.ride
    local driver=v.seats[-1]
    if not ride or ride.v~=v or ride.phase~="boarding" or ride.waiting or ride.retried or ride.seat<0
        or v.unload or r.cleaning or v.trip or v.settling or not table.find(r.units,u) then return end
    ride.nextDoor=r.now+1
    if not driver or not driver.ride or driver.ride.phase~="aboard"
        or not table.find(r.units,driver) or not identity(v,false) or not I.live(u) or not slow(v,0.8)
        or call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",u.handle,false,false,false)~=false
        or call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)~=empty then return end
    if v.borrowed and not v.hijack and (not slow(v,0.1)
        or call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v.handle)~=1 or not parked(v)) then return end
    local busy=call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",u.handle)
    local locked=call("VEHICLE::_GET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h->b",v.handle,u.handle)
    if busy~=false or locked~=false or not I.live(driver)
        or not seated(driver.ride,driver) or seat(v,ride.seat)~=empty or not manifest(v,false,false,true) then return end
    for slot=2,if v.slots then #v.slots else math.min(6,v.capacity+1) do
        local i=if v.slots then v.slots[slot] else slot-2
        if v.seats[i] or seat(v,i)~=empty or call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,i)~=true
            or call("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",v.handle,i)~=false then continue end
        log(string.format("Retry #%d vehicle #%d seat %d -> %d at %.1f m",u.id,v.id,ride.seat,i,
            if u.pos then math.sqrt(I.distance2(u.pos,v.pos)) else -1))
        ride.retried=true
        v.seats[ride.seat]=nil
        v.seats[i],ride.seat=u,i
        local timeout=if v.borrowed then -1 else math.floor((25-r.now+ride.since)*1000)
        call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",u.handle,v.handle,timeout,i,2,0)
        return
    end
end

-- A far passenger can refuse a seat task outright, especially after a
-- driver takeover. Stage on loaded ground on the near side of the car
-- first. The driver and all reservations remain under Motor's control.
local function walkUp(r,v,u,ride)
    if not v.hijack or not u.pos or not v.pos then return false end
    local distance=math.sqrt(I.distance2(u.pos,v.pos))
    if ride.walkUntil then return distance>5 and r.now<ride.walkUntil end
    if distance<=9 or math.abs(u.pos.z-v.pos.z)>3.5 then return false end
    local dx,dy=(u.pos.x-v.pos.x)/distance,(u.pos.y-v.pos.y)/distance
    local lane=if ride.seat%2==0 then 1.05 else -1.05
    local p={x=v.pos.x+dx*3.2-dy*lane,y=v.pos.y+dy*3.2+dx*lane,z=v.pos.z}
    local floor=I.ground(p,1.9)
    local q=floor and I.destination(r.center,floor,false)
    if not q or I.distance2(q,v.pos)<2.3^2 or I.near(q,2,1.55) then return false end
    I.walk(u,q,false)
    ride.walkUntil=r.now+math.min(10,2+distance/2)
    log(string.format("Walk to car #%d passenger #%d from %.1f m",v.id,u.id,distance))
    return true
end

-- A stalled cleanup may be retried by the user. Grant at most one
-- additional normal exit to each already exhausted reservation. No new
-- task is sent here and an automatic reset never renews that allowance.
local exitLimit=3
function Motor.resetDrain(v,retry)
    v.drainStart,v.stopping=nil,nil
    for index,u in v.seats do
        local ride=u.ride
        if ride and ride.v==v and ride.seat==index then
            ride.retryExit=retry and ride.phase=="leaving" and (ride.exits or 0)>=exitLimit
        end
    end
end

local function canRequestExit(r,v,u,index,ride)
    return ((ride.exits or 0)<exitLimit or (r.cleaning and ride.retryExit))
        and ride.v==v and ride.seat==index and table.find(r.units,u)
        and u.claimed and not u.dead and not u.gone and u.side==v.side and I.live(u)
        and call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",u.handle,false,false,false)==true
        and call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",u.handle)==false
end

local function step(r,v,note)
    local n=0
    -- Check before manifest reconciliation or a waiting passenger's early
    -- return. A vanished ped cannot be queried for a seat or tasked again.
    for index,u in v.seats do
        if call("ENTITY::DOES_ENTITY_EXIST","h->b",u.handle)==false then
            u.gone,u.dead=true,true
            missed(r,v,u,index,note)
            if index==-1 then v.trip,v.unload=nil,true end
        end
    end
    -- A passenger held for takeover has no entry task yet. Bound that
    -- reservation even without a pending drive. Cancel before dispatch,
    -- leaving uncertain seats on the usual guarded exit path.
    if v.hijack and not v.unload then
        for _,u in v.seats do
            local ride=u.ride
            if ride and ride.waiting and (r.now-ride.since>=65 or (v.pending and r.now>=v.pending.untilTime)) then
                v.pending,v.overflow,v.unload=nil,nil,true
                note(r,"Passenger wait expired")
                break
            end
        end
    end
    local travel=v.trip or v.stopping
    local pilot=v.seats[-1]
    if travel and not v.unload and (not pilot or pilot.ride~=travel.driver or not table.find(r.units,pilot)
        or not I.live(pilot) or (not v.borrowed and not manifest(v,false,true))) then
        v.unload,v.trip,v.pending,v.stopping=true,nil,nil,nil
        note(r,"Crew changed - unloading")
    end
    if v.borrowed and not v.unload then
        local boarding=false
        for _,u in v.seats do
            if u.ride.phase=="boarding" then boarding=true break end
        end
        if boarding then v.check=r.now+0.1 end
        local valid,reason=manifest(v,false,travel~=nil,boarding)
        if not valid and reason=="foreign occupant" and v.seats[-1] then
            local corrected,why=reconcile(r,v)
            if corrected then valid,reason=manifest(v,false,travel~=nil,boarding)
            elseif boarding and why then reason=why end
        end
        local lost=not v.seats[-1] or not valid
        if lost and v.seats[-1] and (reason=="passenger count" or reason=="seat transition") then
            if not v.settling then
                v.settling=r.now
                log("Car #"..v.id.." verifying "..reason)
            end
            if r.now-v.settling<1.5 then lost=false end
        else v.settling=nil end
        if v.originalDriver then
            if seat(v,-1)~=v.originalDriver then v.originalDriver=nil
            elseif not streetDriver(r,v.originalDriver) then lost,reason=true,"driver changed" end
        end
        if boarding then
            local rate=speed(v)
            if v.hijack then
                if not (rate>=0 and rate<6) then lost,reason=true,"accelerated" end
            elseif call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v.handle)~=1 or not (rate>=0 and rate<0.1) then lost=true end
        end
        if lost then
            log(string.format("Car #%d abort: %s speed %.2f",v.id,reason or "driver or lock lost",speed(v)))
            v.unload,v.trip,v.pending,v.stopping=true,nil,nil,nil
            note(r,if reason=="foreign occupant" then "Unexpected passenger - unloading"
                elseif reason=="accelerated" then "Car pulled away" else "Car no longer available")
        elseif not travel and (boarding or speed(v)>0.18) then
            if boarding and v.hijack and v.seats[-1] then attemptEntry(r,v,v.seats[-1],note) end
            stopDriver(r,v)
        end
    end
    if v.borrowed and v.unload then
        for i,u in v.seats do
            if i>=0 and seat(v,i)~=u.handle
                and call("PED::IS_PED_IN_VEHICLE","h,h,b,b,b->b",u.handle,v.handle,false,false,false)==true then
                reconcile(r,v)
                break
            end
        end
    end
    local canLeave=v.unload and slow(v,if v.borrowed then 0.45 else 0.7)
    if v.unload and not canLeave and (v.borrowed or manifest(v,false)) then brake(r,v) end
    local retry
    for index,u in v.seats do
        local ride=u.ride
        local age=r.now-ride.since
        local who=seat(v,index)
        if ride.waiting and not v.unload and who==empty then
            local driver=v.seats[-1]
            if not driver or not driver.ride then v.unload=true
            elseif not v.settling and driver.ride.phase=="aboard" and table.find(r.units,driver)
                and seated(driver.ride,driver) and I.live(driver) and slow(v,0.8) then
                if not table.find(r.units,u) then v.pending=nil continue end
                if not I.live(u) then
                    -- A casualty on approach remains on the roster for
                    -- cleanup. An uncertain seat stays reserved.
                    if I.identity(u)=="owned" and onFoot(u) then missed(r,v,u,index,note)
                    else v.pending=nil end
                    continue
                end
                if not onFoot(u) then continue end
                if call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,index)==true
                    and call("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",v.handle,index)==false then
                    if walkUp(r,v,u,ride) then continue end
                    ride.walkUntil,ride.waiting,ride.since=nil,nil,r.now
                    call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",u.handle,v.handle,-1,index,2,0)
                    log(string.format("Board #%d vehicle #%d seat %d",u.id,v.id,index))
                else
                    if ride.walkUntil then I.hold(u) end
                    missed(r,v,u,index,note,true)
                end
                continue
            end
        end
        if who~=u.handle then
            if (v.unload or ride.phase~="boarding" or (not ride.waiting and age>26)) and onFoot(u) then
                if I.live(u) then I.hold(u) end
                if ride.phase=="boarding" then missed(r,v,u,index,note,not v.unload and who==empty)
                elseif not v.unload then
                    -- A previously confirmed rider left unexpectedly. This
                    -- is not a passenger timeout authorizing a split.
                    missed(r,v,u,index,note)
                    if index==-1 then v.trip,v.unload=nil,true end
                else
                    release(v,u,index)
                    if not r.cleaning then note(r,"On foot #"..u.id) end
                end
            elseif index>=0 and who==empty and ride.phase=="boarding" and not ride.waiting and not ride.retried then
                -- Do not redirect a passenger still closing the distance.
                -- Busy doors and transient observations need not spend the
                -- one alternate-seat attempt or extend the boarding window.
                local d=if u.pos then math.sqrt(I.distance2(u.pos,v.pos)) else nil
                if d and (not ride.best or d<ride.best-0.6) then ride.best,ride.progress=d,r.now end
                if age>6 and age<24 and r.now>=(ride.nextDoor or 0)
                    and r.now-(ride.progress or ride.since)>2.5 then retry=u end
            end
        elseif who==u.handle and seated(ride,u) then
            if ride.phase=="boarding" then
                ride.phase,ride.since,ride.waiting="aboard",r.now,nil
                Orders.replace(u,"Aboard")
                log(string.format("Aboard #%d seat %d",u.id,index))
                if index==-1 and v.borrowed and not v.unload then
                    if v.breakIn then
                        log(string.format("Driver confirmed #%d car #%d lock now %s",u.id,v.id,
                            tostring(call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v.handle))))
                        v.breakIn=nil
                    end
                    stopDriver(r,v)
                end
            end
            if canLeave and (ride.phase~="leaving" or age>4) and canRequestExit(r,v,u,index,ride) then
                ride.retryExit=nil
                ride.exits=(ride.exits or 0)+1
                ride.phase,ride.since="leaving",r.now
                call("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",u.handle,v.handle,0,0,0,0,0)
            end
            n+=1
        end
    end
    if retry then retryDoor(r,v,retry) end
    splitOverflow(r,v,note)
    if not next(v.seats) then
        if v.breakIn and not v.unload and not r.cleaning then note(r,if v.reentered then "Driver could not board" else "Locked car - try another")
        elseif v.unload and not r.cleaning then note(r,"Unloaded #"..v.id) end
        v.unload,v.trip,v.brake,v.pending,v.selected,v.stopping=nil,nil,nil,nil,nil,nil
    elseif n>0 and not v.unload and n~=v.aboard and not r.cleaning then
        note(r,if v.crew and n<v.crew then string.format("Boarding %d / %d",n,v.crew)
            else string.format("Aboard %d    RMB drive    U exit",n))
    end
    v.aboard=n
end

local function track(v)
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",v.handle,true)
    if not v.pos or (v.pos.x-x)^2+(v.pos.y-y)^2+(v.pos.z-z)^2>0.015^2 or v.trip then
        v.heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",v.handle)
        v.dirty=true
    end
    v.pos={x=x,y=y,z=z}
end

-- Native driving raises the script-control bit while the engine handles
-- the route. Only observe the same car in that interval. No commands are
-- sent until all protection and occupant checks pass again.
local function waiting(r,v)
    local driver=v.seats[-1]
    return v.borrowed and v.temporary and not v.gone and driver and driver.ride
        and driver.ride.phase=="aboard" and seat(v,-1)==driver.handle and table.find(r.units,driver)
end

function Motor.unload(r,v,note)
    if not v or not table.find(r.vehicles,v) or not next(v.seats) then return end
    if not identity(v,false) then
        if waiting(r,v) then
            v.trip,v.pending,v.stopping,v.unload=nil,nil,nil,true
            note(r,"Unload when stopped")
        end
        return
    end
    v.trip,v.pending,v.stopping,v.unload=nil,nil,nil,true
    note(r,"Disembarking")
    step(r,v,note)
end

-- Reaching the radius starts braking. Do not announce arrival while a
-- moving car is passing through the circle or the driver is protected.
local function observeStop(r,v,note)
    local state=v.stopping
    if not state or v.settling or v.unload then return end
    local rate=speed(v)
    local elapsed=r.now-state.start
    if rate>=0 and rate<0.1 then
        if not state.trip and not state.still then state.still=true return end
        v.stopping=nil
        local trip=state.trip
        if trip then
            local moved=math.sqrt(I.distance2(v.pos,trip.from))
            local remaining=math.sqrt(I.distance2(v.pos,trip.goal))
            local arrived=moved>1 and remaining<4.5 and math.abs(v.pos.z-trip.goal.z)<2.5
            log(string.format("Drive stopped #%d moved %.1f remaining %.1f speed %.2f arrived=%s",
                v.id,moved,remaining,rate,tostring(arrived)))
            if not arrived then v.unload=true end
            note(r,if not arrived then "Missed stop - unloading" elseif v.borrowed then "Car arrived" else "Van arrived")
            if arrived and trip.waypoints and #trip.waypoints>0 and not v.pending then
                if not crewReady(r,v) or v.seats[-1].ride~=trip.driver then
                    note(r,"Crew changed - route ended")
                    return
                end
                -- Use the same guarded pending path as a drive ordered
                -- during boarding. It checks collision and all seats again.
                local p=table.remove(trip.waypoints,1)
                v.pending={x=p.x,y=p.y,z=p.z,driver=trip.driver,waypoints=trip.waypoints,
                    continuation=true,untilTime=r.now+3,groundUntil=r.now+2.4}
            end
        else
            log(string.format("Stop confirmed #%d after %.2fs speed %.2f",v.id,elapsed,rate))
            note(r,"Stopped #"..v.id)
        end
    elseif elapsed>=6 then
        v.stopping=nil
        if state.trip then v.unload=true end
        note(r,if state.trip then "Route blocked - unloading" else "Stop unconfirmed - retry")
    else
        state.still=nil
        if elapsed>=2 and not state.retried and crewReady(r,v) then
            state.retried=true
            v.brake=nil
            brake(r,v)
        end
    end
end

-- A car may nudge forward and stop close to the origin. Retain evidence
-- across every sampled movement, even during temporary script protection.
local function motion(v,protected)
    local trip=v.trip
    local moved=math.sqrt(I.distance2(v.pos,trip.from))
    local rate=speed(v)
    trip.samples+=1
    if protected then trip.protectedReads+=1 end
    trip.peakSpeed=math.max(trip.peakSpeed,rate)
    trip.peakDistance=math.max(trip.peakDistance,moved)
    if rate<0 then trip.unknownSpeed=true end
    if moved>0.8 or rate>=0.1 then trip.departed=true end
    trip.remaining=math.sqrt(I.distance2(v.pos,trip.goal))
    return moved
end

local function route(r,v,note)
    local trip=v.trip
    if not trip or v.unload then return end
    local moved=motion(v,false)
    if v.settling then return end
    if trip.remaining<trip.best-0.8 then trip.best,trip.progress=trip.remaining,r.now end
    local detour=trip.remaining>trip.best+math.max(6,trip.length*0.65)
    local near=moved>1 and trip.remaining<4.5 and math.abs(v.pos.z-trip.goal.z)<2.5
    if near or detour or r.now-trip.progress>24 then
        v.trip=nil
        log(string.format("Drive end #%d moved %.1f remaining %.1f maxMove=%.2f maxSpeed=%.2f unknown=%s protected=%d/%d retry=%s",
            v.id,moved,trip.remaining,trip.peakDistance,trip.peakSpeed,tostring(trip.unknownSpeed),
            trip.protectedReads,trip.samples,trip.retryResult or "none"))
        if near and crewReady(r,v) then
            v.stopping={start=r.now,trip=trip,driver=trip.driver}
            brake(r,v)
            note(r,"Braking #"..v.id)
        else
            v.unload=true
            if manifest(v,false,true) then brake(r,v) end
            note(r,"Route blocked - unloading")
        end
    elseif not v.pending and not trip.retried and not trip.departed and trip.remaining>=4.5
        and not trip.unknownSpeed and r.now-trip.start>=10 then
        -- Only recover a car that never set off. Do not interrupt a turn,
        -- queue in traffic or detour. Repeat all dispatch safety checks.
        trip.retried=true
        local function reason(field,message)
            trip.retryResult=message
            note(field,message)
        end
        if drive(r,v,trip.goal,reason,true) then trip.retryResult="issued"
        else
            trip.retryResult=trip.retryResult or "blocked"
            log(string.format("Retry blocked #%d %s",v.id,trip.retryResult))
        end
    end
end

function Motor.tick(r,s,note)
    if r.cleaning then return end
    for i=#r.vehicles,1,-1 do
        local v=r.vehicles[i]
        if v.borrowed and not next(v.seats) then
            v.ready=false
            table.remove(r.vehicles,i)
            continue
        end
        if r.now<(v.check or 0) then continue end
        v.check=r.now+0.25
        if not v.ready or v.gone then
            -- After a car is lost, only observe the reserved soldiers.
            -- A later exit must still release foot orders without reset.
            if (v.borrowed or v.gone) and next(v.seats) then cancelApproach(r,v) end
            continue
        end
        if not identity(v,false) then
            if v.borrowed then
                -- A driver task can briefly change the engine's control
                -- flags. Pause dispatch while the car is protected. Only
                -- the original, occupied seat may return to a live trip.
                if waiting(r,v) then
                    track(v)
                    if v.trip then motion(v,true) end
                    if not v.suspended then
                        v.suspended=r.now
                        log("Car #"..v.id.." waiting for "..v.temporary)
                    end
                    -- A driver can finish boarding as control changes.
                    -- Preserve one existing destination for a bounded wait.
                    -- The original queue deadline and crew still apply.
                    local limit=if v.trip then 24 elseif v.pending then 8 else 3
                    if (r.now-v.suspended>=limit or (v.pending and r.now>v.pending.untilTime)) and not v.unload then
                        v.trip,v.pending,v.stopping,v.unload=nil,nil,nil,true
                        note(r,"Car protected - awaiting exit")
                    end
                    continue
                end
                log("Lost #"..v.id.." "..tostring(v.refusal or (if v.gone then "gone" else "identity")))
                cancelApproach(r,v)
            end
            v.ready=false
            note(r,"Vehicle identity lost - reset")
            continue
        end
        if v.suspended then
            local delay=r.now-v.suspended
            log(string.format("Car #%d verified after %.2fs",v.id,delay))
            v.suspended=nil
            if (v.pending and delay>=8) or not manifest(v,false,true) then
                v.unload,v.trip,v.pending,v.stopping=true,nil,nil,nil
                note(r,"Crew check failed - unloading")
            end
        end
        readEngine(v)
        track(v)
        if next(v.seats) then step(r,v,note) end
        if v.borrowed and not next(v.seats) then
            v.ready=false
            table.remove(r.vehicles,i)
            continue
        end
        local pending=v.pending
        if pending then
            local waiting=false
            for _,u in v.seats do
                if u.ride and u.ride.phase=="boarding" then waiting=true break end
            end
            if not v.seats[-1] or pending.driver~=v.seats[-1].ride then
                v.pending=nil
                note(r,"Driver changed - reissue drive")
            elseif r.now>pending.untilTime then
                v.pending=nil
                note(r,"Boarding timed out")
            elseif pending.groundUntil and r.now>=pending.groundUntil then
                v.pending=nil
                note(r,"Road unavailable - retry")
            elseif not waiting and not v.settling and not (v.overflow and v.overflow.retry)
                and (not v.borrowed or manifest(v,false,true)) then
                if I.loaded(r.center,pending) then
                    Motor.drive(r,v,pending,note)
                elseif not pending.groundUntil then
                    pending.groundUntil=r.now+2.4
                    note(r,"Waiting for road collision")
                end
            end
        end
        if v.trip then route(r,v,note) end
        if v.stopping then observeStop(r,v,note) end
    end
end

-- Reset is asynchronous. No deletion during a seat transition and no
-- deleting a vehicle under a stranger, even after all our own troops left.
function Motor.drain(r,v)
    v.trip,v.pending=nil,nil
    if v.borrowed then
        if not identity(v,false) then
            if waiting(r,v) then
                v.drainStart=v.drainStart or r.now
                return false,r.now-v.drainStart<30
            end
            cancelApproach(r,v)
            v.drainStart=v.drainStart or r.now
            return not next(v.seats),r.now-v.drainStart<16
        end
    elseif not identity(v,true) then
        if v.gone then
            cancelApproach(r,v)
            v.drainStart=v.drainStart or r.now
            return not next(v.seats),r.now-v.drainStart<16
        end
        return false
    end
    if next(v.seats) then
        v.unload=true
        v.drainStart=v.drainStart or r.now
        step(r,v,function() end)
        if next(v.seats) then return false,r.now-v.drainStart<16 end
    end
    if v.borrowed then v.ready=false return true end
    if not manifest(v,true) then return false end
    call("ENTITY::DELETE_ENTITY","buf->",buffer.fromstring(v.handle))
    return call("ENTITY::DOES_ENTITY_EXIST","h->b",v.handle)==false
end

return Motor
