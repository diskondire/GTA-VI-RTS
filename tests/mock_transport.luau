-- Same request IDs and 16-byte entity space as the infantry bridge. A task
-- only records intent. The test must independently complete a seat change.
do
    local model="0xC38702A78B32861B"
    local null=string.rep("\0",16)
    fake.enters,fake.drives,fake.exits=0,0,0
    fake.engineWrites=0
    local function guard(condition)
        if not condition then unexpected=true error("unsafe transport task or ownership") end
    end
    local function van(h)
        local v=actor(h)
        guard(v.vehicle)
        return v
    end
    local function controlled(a)
        guard(a.owned and a.mission and not a.player and not a.ambient)
        return a
    end
    local function passengerTarget(h)
        local v=van(h)
        if not v.street then return controlled(v) end
        guard(not v.owned and not v.mission and not v.story and not v.scripted and fake.lastCar~=h)
        return v
    end
    fake.streetModel="0x0000000012345678"
    api("VEHICLE::IS_THIS_MODEL_A_CAR","u64->b",function(m) return m==fake.streetModel end)
    api("PLAYER::GET_PLAYERS_LAST_VEHICLE","->h",function() return fake.lastCar or null end)
    ped("VEHICLE::_IS_VEHICLE_TREATED_AS_MISSION","h->b",function(v) return v.story end)
    ped("VEHICLE::_GET_IS_VEHICLE_SCRIPT_CONTROLLED","h->b",function(v) return v.scripted end)
    ped("VEHICLE::_GET_IS_VEHICLE_PARKED","h->b",function(v) return v.parked end)
    ped("VEHICLE::_GET_IS_VEHICLE_PARKED_AND_UNCLAIMED","h->b",function(v) return v.free end)
    ped("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",function(v) return v.lock end)
    ped("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b,b->b",function(v) return v.drivable end)
    setter("TASK::CLEAR_PED_TASKS","h,b,b->",function(a)
        guard(not a.vehicle and a.inside and a.seat==-1 and actor(passengerTarget(a.inside).seats[-1])==a)
        a.stopped=true
        a.clearStops=(a.clearStops or 0)+1
    end)
    local claim=actorNatives["ENTITY::SET_ENTITY_AS_MISSION_ENTITY"]
    actorNatives["ENTITY::SET_ENTITY_AS_MISSION_ENTITY"]=function(sig,h,...)
        guard(not actor(h).street)
        return claim(sig,h,...)
    end
    local clear=actorNatives["TASK::CLEAR_PED_TASKS_IMMEDIATELY"]
    actorNatives["TASK::CLEAR_PED_TASKS_IMMEDIATELY"]=function(sig,h,...)
        local a=actor(h)
        guard(not a.entering)
        if a.inside then guard(not actor(a.inside).street) end
        a.boarding=nil
        return clear(sig,h,...)
    end
    api("STREAMING::IS_MODEL_A_VEHICLE","u64->b",function(m) return m==model end)
    api("VISE::_CREATE_VEHICLE_TRACKED","u64,v3,f32->u32",function(m,x,y,z,heading)
        guard(m==model and fake.models[m] and not next(fake.requests) and not fake.loading)
        if fake.refuse then return 0 end
        fake.issued+=1
        fake.requests[fake.issued]={vehicle=true,model=m,x=x+(fake.drift or 0),y=y,z=z,
            heading=heading,hp=1000,mission=false,owned=false,seats={},speed=0,engine=false}
        return fake.issued
    end)
    ped("ENTITY::IS_ENTITY_A_PED","h->b",function(a) return not a.vehicle and not a.door end)
    ped("ENTITY::IS_ENTITY_A_VEHICLE","h->b",function(a) return a.vehicle==true end)
    ped("ENTITY::GET_ENTITY_SPEED","h->f32",function(a) return a.speed or 0 end)
    local delete=actorNatives["ENTITY::DELETE_ENTITY"]
    actorNatives["ENTITY::DELETE_ENTITY"]=function(sig,b)
        local a=actor(buffer.tostring(b))
        guard(not a.entering)
        if a.vehicle then guard(not next(a.seats) and not a.street) end
        return delete(sig,b)
    end
    local near=actorNatives["ENTITY::_GET_ENTITIES_NEAR_POINT"]
    local lookup=actorNatives["MISC::_GET_ENTITY_FROM_ITEM"]
    actorNatives["MISC::_GET_ENTITY_FROM_ITEM"]=function(sig,item)
        if fake.streetQuery then
            signature(sig,"u64->h")
            return fake.streetQuery
        end
        return lookup(sig,item)
    end
    actorNatives["ENTITY::_GET_ENTITIES_NEAR_POINT"]=function(sig,x,y,z,r,set,kind)
        local count=near(sig,x,y,z,r,set,kind)
        fake.streetQuery=nil
        for h,a in fake.actors do
            if a.vehicle and (a.x-x)^2+(a.y-y)^2<r*r then
                if kind==1 then fake.near-=1 elseif kind==2 then fake.near+=1 end
                if kind==2 and a.street then fake.streetQuery=h end
            end
        end
        return count
    end
    setter("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY","h,b,i32,b->b",function(v)
        guard(v.vehicle)
        return not fake.float
    end)
    api("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",function(h)
        return van(h).capacity or 7
    end)
    api("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS","u64->i32",function(m)
        guard(m==fake.streetModel)
        return fake.totalSeats or 4
    end)
    api("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",function(h,seat)
        local v=van(h)
        guard(seat>=0 and seat<(v.capacity or 7))
        return v.warpSeat==seat
    end)
    ped("PED::IS_PED_TRYING_TO_ENTER_A_LOCKED_VEHICLE","h->b",function(a) return a.boarding~=nil end)
    api("VEHICLE::_FORCE_VEHICLE_THEFT_BY_PED","h,h,b->",function(car,p,enabled)
        local v=passengerTarget(car)
        local driver=controlled(actor(p))
        guard(enabled and v.street and v.takeover and next(v.seats)==nil and v.speed<0.3)
        guard((v.lock==7 or v.lock==2) and driver.boarding and driver.boarding.seat==-1)
        guard((v.x-driver.x)^2+(v.y-driver.y)^2<3.3^2)
        v.attempts=(v.attempts or 0)+1
    end)
    ped("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",function(a) return a.entering==true end)
    api("VEHICLE::_GET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h->b",function(h,p)
        controlled(actor(p))
        return van(h).lock==7
    end)
    api("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",function(h)
        local count=0
        for seat in van(h).seats do if seat>=0 then count+=1 end end
        return count+(van(h).passengerDelta or 0)
    end)
    api("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",function(h,seat)
        return van(h).seats[seat] or null
    end)
    api("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",function(h,seat)
        return not van(h).seats[seat] and seat~=fake.busySeat
    end)
    ped("PED::IS_PED_IN_VEHICLE","h,h,b,b,b->b",function(a,h) return a.inside==h end)
    ped("PED::GET_VEHICLE_PED_IS_USING","h,b->h",function(a) return a.inside or null end)
    api("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING","h->b",function(h)
        return van(h).engine
    end)
    setter("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",function(v,on,instant,noAutoStart)
        guard(v.vehicle and type(on)=="boolean" and instant and noAutoStart==(not on))
        fake.engineWrites+=1
        if not fake.ignoreEngine then v.engine=on end
    end)
    setter("VEHICLE::BRING_VEHICLE_TO_HALT","h,f32,i32,b,b->",function(v)
        guard(v.vehicle)
        v.braking=true
        v.brakes=(v.brakes or 0)+1
    end)
    setter("VEHICLE::STOP_BRINGING_VEHICLE_TO_HALT","h->",function(v)
        guard(v.vehicle and v.owned and not v.street and v.braking)
        v.braking=nil
        v.released=true
    end)
    setter("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",function(a,h,ms,seat,_,flags)
        local v=passengerTarget(h)
        if v.street then
            guard(ms==-1 and flags==0 and seat<v.capacity)
            if v.takeover then
                guard(v.speed<4 and (seat<0 or (v.seats[-1] and actor(v.seats[-1]).owned)))
            else
                guard(v.lock==1 and v.free and v.parked and not v.engine and v.speed<0.1)
            end
        end
        guard(not a.vehicle and not a.seated and not a.entering and not a.inside and seat>=-1 and seat<=4)
        guard(not v.seats[seat] or (v.takeover and seat==-1 and not actor(v.seats[seat]).mission))
        guard(seat~=fake.busySeat and seat~=v.warpSeat)
        a.boarding={handle=h,seat=seat}
        fake.enters+=1
    end)
    api("TASK::TASK_VEHICLE_TEMP_ACTION","h,h,i32,i32->",function(driver,h,action,duration)
        local a=controlled(actor(driver))
        local v=passengerTarget(h)
        guard(a.inside==h and v.seats[-1]==driver and action==27 and duration>0)
        a.driverStops=(a.driverStops or 0)+1
    end)
    api("TASK::TASK_VEHICLE_DRIVE_TO_COORD","h,h,v3,f32,i32,u64,i32,f32,f32->",
        function(driver,h,x,y,z,speed,_,m,flags)
            local a=controlled(actor(driver))
            local v=passengerTarget(h)
            guard(a.inside==h and v.seats[-1]==driver and m==v.model and speed>0)
            guard(not v.braking and (flags==0x00104083 or flags==0x00184183))
            v.goal={x=x,y=y,z=z,speed=speed,flags=flags}
            fake.drives+=1
        end)
    api("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",function(p,h)
        local a=controlled(actor(p))
        local v=passengerTarget(h)
        guard(a.inside==h and v.seats[a.seat]==p)
        a.leaving=true
        fake.exits+=1
    end)
end
