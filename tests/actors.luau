-- Fake the bridge, not the RTS. Positions, casualties and asynchronous responses
-- change only when a test supplies them. No route finding or damage simulation.
local actorNatives={}
local groupKeys={VI_RTS_E03_RESPONSE=309,
    VI_RTS_E03_BLUE_STREET=310,VI_RTS_E03_RED_STREET=311,VI_RTS_E03_GREEN_STREET=312,VI_RTS_E03_VIOLET_STREET=313,
    VI_RTS_E03_BLUE=301,VI_RTS_E03_RED=302,VI_RTS_E03_GREEN=303,VI_RTS_E03_VIOLET=304,
    VI_RTS_E03_BLUE_FREE=305,VI_RTS_E03_RED_FREE=306,VI_RTS_E03_GREEN_FREE=307,VI_RTS_E03_VIOLET_FREE=308}
local fake={actors={},requests={},groups={},relations={},models={},issued=0,deleted=0,
    attacks=0,moves=0,releases=0,sets=0,unitsCalls=0,writes=0}
local function api(name,expected,fn)
    actorNatives[name]=function(sig,...)
        signature(sig,expected)
        fake.unitsCalls+=1
        return fn(...)
    end
end
local function actor(h)
    if not fake.actors[h] or fake.actors[h].ambient then
        unexpected=true
        error("foreign or missing actor")
    end
    return fake.actors[h]
end
local function ped(name,expected,fn)
    api(name,expected,function(h,...) return fn(actor(h),...) end)
end
local function setter(name,expected,fn)
    ped(name,expected,function(a,...)
        if a.player or not a.owned or not a.mission then unexpected=true error("foreign write") end
        fake.writes+=1
        if fn then return fn(a,...) end
    end)
end
api("STREAMING::IS_MODEL_A_PED","u64->b",function(m) return #m==18 end)
api("STREAMING::REQUEST_MODEL","u64->",function(m) fake.models[m]=true end)
api("STREAMING::HAS_MODEL_LOADED","u64->b",function(m) return fake.models[m] and not fake.loading end)
api("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",function(m) fake.models[m]=nil end)
api("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",function(x,y,z,on,b,flags)
    assert(on and (flags==12 or flags==8))
    write3(b,x+(fake.snap or 0),y,z)
    return not fake.noMesh
end)
api("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",function(x,y,z,b,n)
    if not fake.ground then return false end
    local height=if fake.elevation then fake.elevation(x,y) else fake.ground
    if height==nil then return false end
    buffer.writef32(b,0,height)
    write3(n,0,0,fake.nz or 1)
    return true
end)
api("ITEMSETS::CREATE_ITEMSET","b->i32",function() fake.sets+=1 return 71 end)
api("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",function(x,y,z,r,set,kind)
    assert(set==71)
    fake.near=if fake.occupied==kind then 1 else 0
    if kind==3 and fake.door then fake.near=1 end
    if kind==1 then
        for _,a in fake.actors do if (a.x-x)^2+(a.y-y)^2<r*r then fake.near+=1 end end
    end
    return 1 -- Deliberately distinct from the set size
end)
api("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",function(id) assert(id==71) return fake.near end)
api("ITEMSETS::DESTROY_ITEMSET","i32->",function() fake.sets-=1 end)
api("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",function(model,x,y,z)
    local n=0
    for _,other in fake.requests do
        assert(not other.vehicle and (other.x-x)^2+(other.y-y)^2>=1.4^2)
        n+=1
    end
    assert(fake.models[model] and n<5 and not fake.loading)
    if fake.refuse then return 0 end
    fake.issued+=1
    fake.requests[fake.issued]={model=model,x=x+(fake.drift or 0),y=y,z=z,hp=150,mission=false,owned=false}
    return fake.issued
end)
api("VISE::_CREATE_RESULT","u32->i32,h",function(id)
    local a=assert(fake.requests[id])
    if fake.pending then return 1 end
    if fake.failed then return 3 end
    local h=string.format("%016d",id)
    fake.actors[h]=a
    return 2,h
end)
api("VISE::_CREATE_RELEASE","u32->b",function(id)
    assert(fake.requests[id] and not fake.pending)
    fake.requests[id]=nil
    fake.releases+=1
    return true
end)
api("ENTITY::DOES_ENTITY_EXIST","h->b",function(h) return fake.actors[h]~=nil end)
ped("ENTITY::IS_ENTITY_A_PED","h->b",function() return true end)
ped("PED::IS_PED_A_PLAYER","h->b",function(a) return a.player==true end)
ped("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",function(a) return a.seated==true end)
ped("ENTITY::IS_ENTITY_DEAD","h->b",function(a) return a.hp<=0 end)
ped("ENTITY::GET_ENTITY_MODEL","h->u64",function(a) return a.model end)
ped("ENTITY::GET_ENTITY_COORDS","h,b->v3",function(a) return a.x,a.y,a.z end)
ped("ENTITY::GET_ENTITY_HEALTH","h->i32",function(a) return a.hp end)
ped("PED::IS_PED_RAGDOLL","h->b",function(a) return a.ragdoll==true end)
ped("PED::_GET_PED_PERSONALITY","h->u32",function(a)
    if a.noPersonality then error("unavailable") end
    return 3456789123
end)
ped("PED::_IS_PED_A_COP","h->b",function(a) return a.police==true end)
ped("PED::IS_PED_ON_FOOT","h->b",function(a) return a.upright==true and not a.seated end)
ped("ENTITY::IS_ENTITY_UPRIGHT","h,f32->b",function(a) return a.upright==true end)
ped("PED::IS_PED_FATALLY_INJURED","h->b",function(a) return a.fatal==true end)
ped("PED::_IS_INCAPACITATED","h,b,b->b",function(a) return a.wounded==true end)
ped("PED::IS_PED_INCAPACITATED","h->b",function(a) return a.down==true end)
ped("PED::IS_PED_FLEEING","h->b",function() return false end)
ped("ENTITY::GET_ENTITY_MAX_HEALTH","h,b->i32",function() return 150 end)
ped("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",function(a) return a.mission end)
ped("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",function(a) return a.owned end)
ped("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",function(a,script,grab)
    if a.mission or a.player or grab or not script then unexpected=true end
    a.mission,a.owned=true,true
end)
api("ENTITY::DELETE_ENTITY","buf->",function(b)
    local h=buffer.tostring(b)
    local a=actor(h)
    if a.player or a.seated or not a.owned or not a.mission then unexpected=true end
    if not fake.ignoreDelete then fake.actors[h]=nil fake.deleted+=1 end
    buffer.fill(b,0,0)
end)
api("PED::_IS_RELATIONSHIP_GROUP_ADDED","u32->b",function(k)
    return not fake.groupReadMiss and fake.groups[k]==true
end)
api("PED::ADD_RELATIONSHIP_GROUP","u32,buf->b",function(k,b)
    if fake.groups[k] then unexpected=true end
    fake.groups[k]=true
    buffer.writeu32(b,0,k)
    return true
end)
api("PED::REMOVE_RELATIONSHIP_GROUP","u32->",function(k) fake.groups[k]=nil end)
api("PED::SET_RELATIONSHIP_BETWEEN_GROUPS","i32,u32,u32->",function(level,g1,g2)
    assert(fake.groups[g1] and fake.groups[g2])
    fake.relations[g1*1000+g2]=level
end)
setter("PED::SET_PED_RELATIONSHIP_GROUP_HASH","h,u32->",function(a,g) a.group=g end)
setter("PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH","h,u32->",function(a,g) a.default=g end)
ped("PED::IS_PED_IN_COMBAT","h,h->b",function(a,h) return a.target==h and a.order=="attack" end)
ped("PED::_IS_FRIENDLY_WITH_PED","h,h,b,b->b",function(a,h,one,two)
    assert(not one and not two and a.owned and actor(h).owned)
    a.friendReads=(a.friendReads or 0)+1
    if a.failFriendRead then error("pair unavailable") end
    return a.nativeAlly and actor(h).nativeAlly or false
end)
ped("PED::GET_RELATIONSHIP_BETWEEN_PEDS","h,h->u32",function(a,h)
    return fake.relations[a.group*1000+actor(h).group]
end)
ped("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",function(a) return a.group end)
setter("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->")
setter("ENTITY::SET_ENTITY_VISIBLE","h,b->",function(a,on) a.visible=on end)
ped("ENTITY::IS_ENTITY_VISIBLE","h->b",function(a) return a.visible==true end)
ped("ENTITY::IS_ENTITY_ON_SCREEN","h->b",function(a) return not a.offscreen end)
setter("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",function(a,alpha) a.alpha=alpha end)
setter("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY","h,b->b",function() return not fake.float end)
setter("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",function(a,key,value)
    a.combatFlags=a.combatFlags or {}
    a.combatFlags[key]=value
end)
setter("PED::SET_PED_CAN_BE_INCAPACITATED","h,b->",function(a,v) a.canBeDown=v end)
setter("PED::SET_PED_DIES_WHEN_INJURED","h,b->",function(a,v) a.lethal=v end)
setter("PED::SET_PED_CAN_BE_TARGETED_WHEN_INJURED","h,b->",function(a,v) a.targetable=v end)
setter("PED::_SET_PED_BLEEDOUT_TIME","h,f32->",function(a,v) a.bleedTime=v end)
ped("PED::_IS_PED_DYING","h->b",function(a) return a.dying==true end)
setter("PED::SET_PED_COMBAT_MOVEMENT","h,i32->",function(a,v) a.combatMove=v end)
setter("PED::SET_PED_COMBAT_RANGE","h,i32->",function(a,v) a.combatRange=v end)
ped("PED::GET_COMBAT_FLOAT","h,i32->f32",function(a,index)
    assert(index==30)
    return a.maxShooting or 25
end)
setter("PED::SET_COMBAT_FLOAT","h,i32,f32->",function(a,index,value)
    assert(index==30 and value>=25 and value<=75 and not a.seated)
    if not a.refuseRange then a.maxShooting=value end
end)
ped("PED::GET_PED_COMBAT_MOVEMENT","h->i32",function(a) return a.combatMove end)
ped("PED::GET_PED_COMBAT_RANGE","h->i32",function(a) return a.combatRange end)
ped("PED::_GET_PED_SEEING_RANGE","h->f32",function(a)
    if fake.noSightRange then error("unavailable") end
    return a.seeing or 50
end)
setter("PED::_SET_SENSES_RANGE_MULTIPLIER","h,f32->b",function(a,n)
    assert(n==1.2 and not a.seeing)
    if not fake.ignoreSight then a.seeing=50*n end
    return not fake.ignoreSight
end)
ped("PED::GET_PED_ACCURACY","h->i32",function(a)
    if fake.accuracyFault then error("no accuracy read") end
    return a.accuracy or fake.baseAccuracy or 30
end)
setter("PED::SET_PED_ACCURACY","h,i32->",function(a,n)
    a.accuracyWrites=(a.accuracyWrites or 0)+1
    if not fake.ignoreAccuracy then a.accuracy=n+(fake.accuracyDelta or 0) end
end)
setter("PED::SET_PED_COMBAT_ABILITY","h,i32->",function(a,value) a.ability=value end)
ped("PED::IS_PED_RELOADING","h->b",function(a) return a.reloading==true end)
setter("PED::SET_PED_FLEE_ATTRIBUTES","h,i32,b->")
setter("PED::SET_PED_KEEP_TASK","h,b->")
setter("PED::SET_PED_CONFIG_FLAG","h,i32,b->")
ped("PED::IS_PED_SHOOTING","h->b",function(a) return a.firing==true end)
ped("WEAPON::GET_CURRENT_PED_WEAPON","h,buf,i32,b->b",function(a,b)
    buffer.writeu32(b,0,if fake.noDraw then 0x5595784F else a.gun)
    return true
end)
setter("WEAPON::SET_ALLOW_ANY_WEAPON_DROP","h,b->")
setter("WEAPON::SET_PED_DROPS_WEAPONS_WHEN_DEAD","h,i32,b->")
setter("WEAPON::_GIVE_WEAPON_COLLECTION_TO_PED","h,u32,u32->",function(a,key,reason)
    assert(key==0xADBC0C67 and reason==0x066532DD)
    a.gun=0x5875B5DC
end)
ped("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",function(a,key) return a.gun==key and not fake.delayGun end)
setter("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",function(a) a.equipped=true end)
ped("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON","h,u32->u32",function() return 42 end)
setter("WEAPON::SET_PED_AMMO_BY_TYPE","h,u32,i32,u32->",function(a,key,n) assert(key==42) a.ammo=n end)
ped("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",function(a) return a.ammo end)
setter("WEAPON::_REFILL_AMMO_IN_CURRENT_PED_WEAPON","h->b",function() return true end)
setter("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",function(a) a.target,a.order=nil,nil end)
setter("TASK::TASK_STAND_STILL","h,i32->",function(a) a.order="hold" end)
setter("TASK::TASK_FOLLOW_NAV_MESH_TO_COORD","h,sbuf->",function(a,b)
    assert(buffer.len(b)==128 and buffer.readi32(b,32)==-1 and buffer.readf32(b,88)==40000)
    a.pace=buffer.readf32(b,0x18)
    assert(a.pace==1 or a.pace==2)
    a.order,a.target="move",nil
    a.goal={x=buffer.readf32(b,8),y=buffer.readf32(b,12),z=buffer.readf32(b,16)}
    fake.moves+=1
end)
ped("TASK::GET_NAVMESH_ROUTE_RESULT","h->u32",function() return fake.route or 1 end)
setter("TASK::TASK_COMBAT_PED","h,h,u32,i32,i32,i32->",function(a,h,flags,response,duration,last)
    assert(flags==0 and response==0 and duration==12000 and last==0)
    local enemy=actor(h)
    if a.hp<=0 or enemy.hp<=0 or not enemy.owned or a.group==enemy.group or not a.equipped
        or fake.relations[a.group*1000+enemy.group]~=5 then unexpected=true end
    a.target,a.order=h,"attack"
    fake.attacks+=1
end)
api("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",function() return "0x0000000000000001" end)
api("MISC::_GET_ENTITY_FROM_ITEM","u64->h",function() return fake.door end)
ped("ENTITY::IS_ENTITY_AN_OBJECT","h->b",function(a) return a.door==true end)
ped("OBJECT::_IS_PROP_A_DOOR","h->b",function(a) return a.door==true end)
ped("ENTITY::GET_ENTITY_HEADING","h->f32",function() return 0 end)
setter("ENTITY::SET_ENTITY_HEADING","h,f32->",function(a,yaw)
    a.headingRequests=(a.headingRequests or 0)+1
    a.requestedHeading=yaw
end)
ped("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",function(a) return a.fx or 0,a.fy or 1,0 end)
-- The engine's observed target can differ from the requested task.
ped("PED::GET_CURRENT_TARGET_FOR_PED","h->h",function(a)
    if a.targetFault then error("target unavailable") end
    return a.observed or string.rep("\0",16)
end)
ped("OBJECT::_GET_DOOR_FROM_ENTITY","h->u64",function(a) assert(a.door) return a.propId or "0x0000000000000009" end)
api("OBJECT::_IS_LOCKED_DOOR","u64->b",function() return fake.locked==true end)
api("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",function(_,y) return if y>26 then 10 else 0 end)
api("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",function() return if fake.streamDoor then 10 else 0 end)
api("INTERIOR::PIN_INTERIOR_IN_MEMORY","i32->",function(id)
    assert(fake.streamDoor and id==10 and not fake.pin)
    fake.pin=id
end)
api("INTERIOR::UNPIN_INTERIOR","i32->",function(id)
    assert(fake.pin==id)
    fake.pin=nil
end)
api("INTERIOR::IS_VALID_INTERIOR","i32->b",function(id) return id==10 end)
api("INTERIOR::IS_INTERIOR_READY","i32->b",function() return not fake.unloaded end)
ped("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",function(a) return a.area or 0 end)
ped("INTERIOR::GET_ROOM_KEY_FROM_ENTITY","h->u32",function(a) return a.room or 0 end)
api("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b",function() return fake.switch==true end)
api("STREAMING::IS_LOAD_SCENE_ACTIVE","->b",function() return false end)
api("STREAMING::_IS_FOCUS_SET","->b",function() return fake.focus~=nil end)
api("STREAMING::SET_FOCUS_POS_AND_VEL","v3,v3->",function(x,y,z)
    fake.focus={x=x,y=y,z=z}
end)
api("STREAMING::CLEAR_FOCUS","->",function() fake.focus=nil end)
api("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",function() end)
api("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",function() return fake.loaded==true end)
api("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",function(from,to)
    assert(actor(from) and actor(to))
    fake.sightChecks=(fake.sightChecks or 0)+1
    actor(from).sightChecks=(actor(from).sightChecks or 0)+1
    return not actor(to).hidden
end)
api("MAP::IS_WAYPOINT_ACTIVE","->b",function() return true end)
api("MAP::_GET_WAYPOINT_COORDS","->v3",function() return -2000,800,0 end)
