-- Same request IDs and 16-byte entity space as the infantry bridge. A task
-- only records intent. The test must independently complete a seat change.
do
    local model="0xC38702A78B32861B"
    local null=string.rep("\0",16)
    fake.enters,fake.drives,fake.exits=0,0,0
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
    api("STREAMING::IS_MODEL_A_VEHICLE","u64->b",function(m) return m==model end)
    api("VISE::_CREATE_VEHICLE_TRACKED","u64,v3,f32->u32",function(m,x,y,z,heading)
        guard(m==model and fake.models[m] and not next(fake.requests) and not fake.loading)
        if fake.refuse then return 0 end
        fake.issued+=1
        fake.requests[fake.issued]={vehicle=true,model=m,x=x+(fake.drift or 0),y=y,z=z,
            heading=heading,hp=1000,mission=false,owned=false,seats={},speed=0}
        return fake.issued
    end)
    ped("ENTITY::IS_ENTITY_A_PED","h->b",function(a) return not a.vehicle and not a.door end)
    ped("ENTITY::IS_ENTITY_A_VEHICLE","h->b",function(a) return a.vehicle==true end)
    ped("ENTITY::GET_ENTITY_SPEED","h->f32",function(a) return a.speed or 0 end)
    local delete=actorNatives["ENTITY::DELETE_ENTITY"]
    actorNatives["ENTITY::DELETE_ENTITY"]=function(sig,b)
        local a=actor(buffer.tostring(b))
        if a.vehicle then guard(not next(a.seats)) end
        return delete(sig,b)
    end
    local near=actorNatives["ENTITY::_GET_ENTITIES_NEAR_POINT"]
    actorNatives["ENTITY::_GET_ENTITIES_NEAR_POINT"]=function(sig,x,y,z,r,set,kind)
        local count=near(sig,x,y,z,r,set,kind)
        for _,a in fake.actors do
            if a.vehicle and (a.x-x)^2+(a.y-y)^2<r*r then
                if kind==1 then fake.near-=1 elseif kind==2 then fake.near+=1 end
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
    api("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",function(h)
        local count=0
        for seat in van(h).seats do if seat>=0 then count+=1 end end
        return count
    end)
    api("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",function(h,seat)
        return van(h).seats[seat] or null
    end)
    api("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",function(h,seat)
        return not van(h).seats[seat] and seat~=fake.busySeat
    end)
    ped("PED::IS_PED_IN_VEHICLE","h,h,b,b,b->b",function(a,h) return a.inside==h end)
    ped("PED::GET_VEHICLE_PED_IS_USING","h,b->h",function(a) return a.inside or null end)
    setter("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",function(v,on)
        guard(v.vehicle)
        v.engine=on
    end)
    setter("VEHICLE::BRING_VEHICLE_TO_HALT","h,f32,i32,b,b->",function(v)
        guard(v.vehicle)
        v.braking=true
    end)
    setter("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",function(a,h,ms,seat)
        local v=controlled(van(h))
        guard(not a.vehicle and not a.seated and seat>=-1 and seat<=4 and not v.seats[seat])
        guard(seat~=fake.busySeat)
        a.boarding={handle=h,seat=seat}
        fake.enters+=1
    end)
    api("TASK::TASK_VEHICLE_DRIVE_TO_COORD","h,h,v3,f32,i32,u64,i32,f32,f32->",
        function(driver,h,x,y,z,speed,_,m)
            local a=controlled(actor(driver))
            local v=controlled(van(h))
            guard(a.inside==h and v.seats[-1]==driver and m==v.model and speed>0)
            v.goal={x=x,y=y,z=z}
            fake.drives+=1
        end)
    api("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",function(p,h)
        local a=controlled(actor(p))
        local v=controlled(van(h))
        guard(a.inside==h and v.seats[a.seat]==p)
        a.leaving=true
        fake.exits+=1
    end)
end
