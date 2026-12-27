-- Ground transport is always an exact tracked result. It shares the roster's
-- streaming queue and cleanup ledger. Never borrow an ambient vehicle or ped.
local I=require("rts_infantry")
local call=vise.native.call
local Motor={model="0xC38702A78B32861B"} -- vise-validate: model-hash (Vapid Shuttle)
local empty=string.rep("\0",16)
local function log(message) vise.log("[RTS Transport] "..message) end

local function owner(v,claim)
    local h=v.handle
    local exists=call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
    if exists==false then v.gone=true return false end
    if v.gone or exists~=true or call("ENTITY::IS_ENTITY_A_VEHICLE","h->b",h)~=true
        or call("ENTITY::GET_ENTITY_MODEL","h->u64",h)~=v.model then return false end
    local mission=call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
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
    return owner(v,false) and v.seats[ride.seat]==u and seat(v,ride.seat)==u.handle
        and call("PED::IS_PED_IN_VEHICLE","h,h,b,b,b->b",u.handle,v.handle,false,false,false)==true
        and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)==v.handle
end

-- Verify every reported seat including positions the AI cannot walk to.
local function manifest(v,expectEmpty)
    local n=call("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",v.handle)
    if not n or n<1 or n>15 then return false end
    v.capacity=n
    local passengers=0
    for index=-1,n-1 do
        local h=seat(v,index)
        local unit=v.seats[index]
        if h~=empty then
            if expectEmpty or not unit or h~=unit.handle or not unit.ride
                or unit.ride.v~=v or not seated(unit.ride,unit) or I.identity(unit)~="owned" then return false end
            if index>=0 then passengers+=1 end
        elseif expectEmpty and call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,index)~=true then
            return false
        end
    end
    return passengers==call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",v.handle)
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
    assert(owner(v,true),"Vehicle ownership refused")
    assert(manifest(v,true),"Vehicle occupied")
    call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
    call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,255,false)
    call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY","h,b,i32,b->b",h,true,0,true)
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert((x-p.x)^2+(y-p.y)^2<2^2 and math.abs(z-p.z)<2,"Van moved while placing")
    v.pos,v.ready,v.heading={x=x,y=y,z=z},true,p.heading
    v.transport,v.dirty=true,true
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

function Motor.hit(event)
    if event.drag then return end
    local match,best=nil,math.huge
    for _,box in event.vehicles or {} do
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
    return call("ENTITY::GET_ENTITY_SPEED","h->f32",v.handle)
end
local function release(v,u,index)
    v.seats[index]=nil
    u.ride=nil
end

function Motor.board(r,v,squad,note)
    if r.cleaning or r.fighting or not v.ready or not owner(v,false)
        or not manifest(v,false) or speed(v)>0.8 or v.unload then note(r,"Transport unavailable") return end
    local count=0
    for _,u in squad do
        if u.side~=v.side or not u.ready or u.dead or u.ride or not I.live(u) then continue end
        for i=-1,math.min(4,v.capacity-1) do
            if v.seats[i] or seat(v,i)~=empty or call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v.handle,i)~=true then continue end
            I.hold(u)
            v.seats[i]=u
            u.ride={v=v,seat=i,check=seated,phase="boarding",since=r.now}
            call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",u.handle,v.handle,25000,i,2,0)
            log(string.format("Board #%d van #%d seat %d",u.id,v.id,i))
            count+=1
            break
        end
    end
    note(r,if count>0 then string.format("Boarding %d / %d",count,#squad) else "Select same-side infantry")
    return count>0
end

function Motor.drive(r,v,p,note)
    local driver=v.seats[-1]
    v.pending=nil
    if r.cleaning or r.fighting or not v.ready or v.gone or v.unload or not owner(v,false) then
        note(r,"Transport unavailable")
        return
    end
    if not driver or not driver.ride then note(r,"Board a driver first") return end
    if not I.loaded(r.center,p) then note(r,"Terrain still loading") return end
    -- A destination entered while the doors are still open must survive
    -- boarding. Recheck the entire manifest and ground before dispatch.
    for _,u in v.seats do
        if u.ride and u.ride.phase=="boarding" then
            v.pending={x=p.x,y=p.y,z=p.z,untilTime=r.now+27}
            note(r,"Drive queued for van #"..v.id)
            return
        end
    end
    if driver.ride.phase~="aboard" or not seated(driver.ride,driver) or not I.live(driver)
        or not manifest(v,false) then note(r,"Check driver and seats") return end
    for index,u in v.seats do
        if not u.ride or u.ride.phase~="aboard" or seat(v,index)~=u.handle then note(r,"Wait for boarding") return end
    end
    local dest=I.ground(p)
    if not dest or I.near(dest,1,2.5) or I.near(dest,2,3.5) then note(r,"Choose clear road") return end
    local length=math.sqrt(I.distance2(v.pos,dest))
    if length<4.5 then note(r,"Choose a point farther ahead") return end
    call("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",v.handle,true,true,false)
    -- These are local manoeuvres. Avoid a long road-network detour
    -- through an adjacent block when the unit is already in the car park.
    call("TASK::TASK_VEHICLE_DRIVE_TO_COORD","h,h,v3,f32,i32,u64,i32,f32,f32->",
        driver.handle,v.handle,dest.x,dest.y,dest.z,if length>60 then 10 else 5,0,v.model,
        0x00104083,2.5,if length>60 then 12 else 80)
    v.brake=nil
    v.trip={start=r.now,goal=dest,from=v.pos,best=length,length=length,progress=r.now,remaining=length}
    log(string.format("Driving #%d to %.1f %.1f %.1f",v.id,dest.x,dest.y,dest.z))
    note(r,string.format("Driving #%d  %.0f m",v.id,length))
    return true
end

local function brake(v)
    if not v.brake then
        call("VEHICLE::BRING_VEHICLE_TO_HALT","h,f32,i32,b,b->",v.handle,3.0,1500,false,false)
        v.brake=true
    end
end

local function step(r,v,note)
    local n=0
    local canLeave=v.unload and speed(v)<0.7
    if v.unload and not canLeave and manifest(v,false) then brake(v) end
    for index,u in v.seats do
        local ride=u.ride
        local age=r.now-ride.since
        local who=seat(v,index)
        if who==empty then
            if call("ENTITY::DOES_ENTITY_EXIST","h->b",u.handle)==false then
                u.gone,u.dead=true,true
                release(v,u,index)
            elseif call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",u.handle,false,false,false)==false
                and (v.unload or ride.phase~="boarding" or age>26) then
                if I.live(u) then I.hold(u) end
                release(v,u,index)
                if not r.cleaning then note(r,(if ride.phase=="boarding" then "Board cancelled #" else "On foot #")..u.id) end
            end
        elseif who==u.handle and seated(ride,u) then
            if ride.phase=="boarding" then
                ride.phase,ride.since="aboard",r.now
                log(string.format("Aboard #%d seat %d",u.id,index))
            end
            if canLeave and (ride.phase~="leaving" or age>4) and (ride.exits or 0)<3 and I.live(u) then
                ride.exits=(ride.exits or 0)+1
                ride.phase,ride.since="leaving",r.now
                call("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",u.handle,v.handle,0,0,0,0,0)
            end
            n+=1
        end
    end
    if not next(v.seats) then
        if v.unload and not r.cleaning then note(r,"Unloaded #"..v.id) end
        v.unload,v.trip,v.brake,v.pending,v.selected=nil,nil,nil,nil,nil
    elseif n>0 and not v.unload and n~=v.aboard and not r.cleaning then
        note(r,string.format("Aboard %d    RMB drive    U exit",n))
    end
    v.aboard=n
end

function Motor.unload(r,v,note)
    if not v or not next(v.seats) or not owner(v,false) then return end
    v.trip,v.pending,v.unload=nil,nil,true
    note(r,"Disembarking")
    step(r,v,note)
end

function Motor.tick(r,s,note)
    if r.cleaning then return end
    for _,v in r.vehicles do
        if not v.ready or v.gone or r.now<(v.check or 0) then continue end
        v.check=r.now+0.25
        if not owner(v,false) then
            v.ready=false
            note(r,"Vehicle identity lost - reset")
            continue
        end
        local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",v.handle,true)
        if not v.pos or (v.pos.x-x)^2+(v.pos.y-y)^2+(v.pos.z-z)^2>0.015^2 or v.trip then
            v.heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",v.handle)
            v.dirty=true
        end
        v.pos={x=x,y=y,z=z}
        if next(v.seats) then step(r,v,note) end
        local pending=v.pending
        if pending then
            local waiting=false
            for _,u in v.seats do
                if u.ride and u.ride.phase=="boarding" then waiting=true break end
            end
            if r.now>pending.untilTime then
                v.pending=nil
                note(r,"Boarding timed out")
            elseif not waiting then Motor.drive(r,v,pending,note) end
        end
        local trip=v.trip
        if trip then
            local dist=I.distance2(v.pos,trip.goal)
            trip.remaining=math.sqrt(dist)
            if trip.remaining<trip.best-0.8 then trip.best,trip.progress=trip.remaining,r.now end
            local detour=trip.remaining>trip.best+math.max(6,trip.length*0.65)
            if dist<4.5^2 or detour or r.now-trip.progress>24 then
                if manifest(v,false) then brake(v) end
                local moved=math.sqrt(I.distance2(v.pos,trip.from))
                local arrived=dist<4.5^2 and moved>1
                v.trip=nil
                log(string.format("Drive end #%d moved %.1f remaining %.1f",v.id,moved,math.sqrt(dist)))
                if not arrived then v.unload=true end
                note(r,if arrived then "Van arrived" else "Route blocked - unloading")
            end
        end
    end
end

-- Reset is asynchronous. No deletion during a seat transition and no
-- deleting a vehicle under a stranger, even after all our own troops left.
function Motor.drain(r,v)
    if not owner(v,true) then
        if v.gone then
            for i,u in v.seats do release(v,u,i) end
            return true
        end
        return false
    end
    if next(v.seats) then
        v.unload=true
        v.trip,v.pending=nil,nil
        v.drainStart=v.drainStart or r.now
        step(r,v,function() end)
        if next(v.seats) then return false,r.now-v.drainStart<16 end
    end
    if not manifest(v,true) then return false end
    call("ENTITY::DELETE_ENTITY","buf->",buffer.fromstring(v.handle))
    return call("ENTITY::DOES_ENTITY_EXIST","h->b",v.handle)==false
end

return Motor
