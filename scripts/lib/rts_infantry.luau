-- Build 1.0.2.1. Only the owner of a tracked result may pass a unit here.
local Infantry = {}
local call = vise.native.call
local pistol = 0x5875B5DC -- K17
Infantry.models = {
    "0x0CF7D6E42B585A9F", -- vise-validate: model-hash (g_m_m_penthouse_security_00)
    "0xAFC1AF61FA615800", -- vise-validate: model-hash (g_m_m_penthouse_security_01)
}
local names = {"VI_RTS_E03_BLUE", "VI_RTS_E03_RED"}

function Infantry.relationships(groups, active)
    local relation = if active then 5 else 3 -- hate / ignore
    for side=1,2 do
        call("PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->",
            relation, groups[side], groups[3-side])
    end
end

function Infantry.register(groups)
    for side,name in names do
        local key = vise.joaat(name)
        assert(call("PED::_IS_RELATIONSHIP_GROUP_ADDED","u32->b",key) == false, "Group already in use")
        local out = buffer.create(8)
        assert(call("PED::ADD_RELATIONSHIP_GROUP","u32,buf->b",key,out), "Group refused")
        -- 1.0.2.1 can still return false from _IS_RELATIONSHIP_GROUP_ADDED
        -- on later ticks. Require the echoed key and verify each ped below.
        assert(buffer.readu32(out,0) == key,"Group registration mismatch")
        groups[side] = key
        call("PED::SET_RELATIONSHIP_BETWEEN_GROUPS","i32,u32,u32->",1,key,key)
    end
    Infantry.relationships(groups,false)
end

function Infantry.unregister(groups)
    for side,key in groups do
        call("PED::REMOVE_RELATIONSHIP_GROUP","u32->",key)
        if call("PED::_IS_RELATIONSHIP_GROUP_ADDED","u32->b",key) == false then groups[side]=nil end
    end
end

local function near(p,kind,radius)
    -- Count only. Never fetch an ambient handle, even for collision checks.
    local set = call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if not set or set < 0 then return true end
    local ok,count = pcall(function()
        call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",p.x,p.y,p.z,radius,set,kind)
        return call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)
    end)
    call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    return not ok or count ~= 0
end

function Infantry.distance2(a,b)
    return (a.x-b.x)^2 + (a.y-b.y)^2
end

-- A safe-coordinate search can jump to a distant footpath. Validate the
-- original ground independently rather than moving a click to that footpath.
local function ground(p)
    local b,n=buffer.create(16),buffer.create(16)
    buffer.fill(b,0,255)
    if not call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",p.x,p.y,p.z+2.5,b,n) then
        return nil,"Ground not loaded"
    end
    local z=buffer.readf32(b,0)
    if not (math.abs(z-p.z)<=0.8) then return nil,"Ground height mismatch" end
    local nz=buffer.readf32(n,8)
    if not (nz>=0.71 and nz<=1.01) then return nil,"Steep or unknown ground" end
    for _,ref in {z+3,math.max(z,0)+40} do
        buffer.fill(b,0,255)
        if call("WATER::GET_WATER_HEIGHT_NO_WAVES","v3,buf->b",p.x,p.y,ref,b) then
            if not (buffer.readf32(b,0)<z-0.05) then return nil,"Water" end
            break
        end
    end
    return {x=p.x,y=p.y,z=z}
end

Infantry.near=near
Infantry.ground=ground

-- The old starting circle has no authority over the rest of the map.
-- Outside the immediate camera start area require explicit collision
-- residency in addition to the usual surface and occupancy checks.
function Infantry.loaded(origin,p)
    if not p or not (math.abs(p.x)<100000 and math.abs(p.y)<100000 and math.abs(p.z)<10000) then return false end
    if origin and origin.z and Infantry.distance2(origin,p)<=30^2 and math.abs(p.z-origin.z)<=6 then return true end
    return call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",p.x,p.y,p.z+0.9)==true
end

function Infantry.destination(origin,p,spawn)
    if not Infantry.loaded(origin,p) then return nil,"Terrain still loading" end
    local b = buffer.create(16)
    buffer.fill(b,0,255)
    local q,reason
    if call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",p.x,p.y,p.z,true,b,12) then
        local nav={x=buffer.readf32(b,0),y=buffer.readf32(b,4),z=buffer.readf32(b,8)}
        if Infantry.distance2(p,nav)<=1.5^2 and math.abs(nav.z-p.z)<=0.8 then q=nav end
    end
    if not q then q,reason=ground(p) end
    if not q then return nil,reason end
    if (q.x~=p.x or q.y~=p.y or math.abs(p.z-q.z)>0.15) and not Infantry.loaded(origin,q) then
        return nil,"Terrain still loading"
    end
    if spawn then
        if Infantry.distance2(origin.origin or origin,q)<2^2 then return nil,"Too close to player" end
        if near(q,1,1.4) then return nil,"Pedestrian in the way" end
        if near(q,2,2.8) then return nil,"Vehicle in the way" end
    end
    return q
end

-- Fail closed on missing reads. A previously claimed entity must still belong
-- to this script. Do not reclaim a lost mission entity, even for deletion.
function Infantry.identity(u)
    local h = u.handle
    local exists = call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
    if exists == false then u.gone=true return "gone" end
    if u.gone then return "unsafe" end
    if exists ~= true or call("ENTITY::IS_ENTITY_A_PED","h->b",h) ~= true then return "unsafe","not a ped" end
    if call("PED::IS_PED_A_PLAYER","h->b",h) ~= false then return "unsafe","player" end
    local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    if model ~= u.model then return "unsafe","model "..tostring(model) end
    if call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",h,false,false,false) ~= false then
        if not u.ride or not u.ride.check(u.ride,u) then return "unsafe","vehicle" end
    end
    local mission = call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
    if mission == false and not u.claimed then return "new" end
    if mission ~= true or call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h) ~= true then
        return "unsafe","mission="..tostring(mission).." or script mismatch"
    end
    if u.group and call("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",h) ~= u.group then
        return "unsafe","group"
    end
    return "owned"
end

-- Only an exact newly returned handle can cross this boundary.
local function claim(u)
    local state,why = Infantry.identity(u)
    if state == "new" then
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",u.handle,true,false)
        state,why = Infantry.identity(u)
    end
    if state == "owned" then u.claimed=true end
    return state,why
end

function Infantry.live(u)
    return Infantry.identity(u) == "owned" and call("ENTITY::IS_ENTITY_DEAD","h->b",u.handle) == false
end

function Infantry.hold(u)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",u.handle,true)
    call("PED::SET_PED_KEEP_TASK","h,b->",u.handle,false)
    call("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",u.handle,false,false)
    call("TASK::TASK_STAND_STILL","h,i32->",u.handle,-1)
    u.move,u.target = nil,nil
end

function Infantry.remove(u)
    if u.gone then return true end
    local state = claim(u)
    if state == "gone" then return true end
    if state ~= "owned" then return false end
    if (u.target or u.move) and not u.dead then
        -- Share the ownership check. A task failure must not prevent deletion.
        pcall(function()
            if call("ENTITY::IS_ENTITY_DEAD","h->b",u.handle)==false then Infantry.hold(u) end
        end)
    end
    call("ENTITY::DELETE_ENTITY","buf->",buffer.fromstring(u.handle))
    return call("ENTITY::DOES_ENTITY_EXIST","h->b",u.handle) == false
end

function Infantry.prepare(u,group,point)
    local h = u.handle
    local state,why=claim(u)
    assert(state == "owned","Tracked identity refused: "..tostring(why or state))
    assert(call("ENTITY::IS_ENTITY_DEAD","h->b",h)==false, "Spawn not alive")
    call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
    call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,255,false)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
    call("PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH","h,u32->",h,group)
    call("PED::SET_PED_RELATIONSHIP_GROUP_HASH","h,u32->",h,group)
    assert(call("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",h)==group,"Group assignment failed")
    u.group=group
    assert(call("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY","h,b->b",h,false),"Grounding failed")
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert((x-point.x)^2+(y-point.y)^2<=2^2 and math.abs(z-point.z)<=1.8,"Spawn drift")
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,115,false)
    call("PED::SET_PED_CONFIG_FLAG","h,i32,b->",h,7,true)
    call("PED::SET_PED_CONFIG_FLAG","h,i32,b->",h,50,false)
    call("PED::SET_PED_CONFIG_FLAG","h,i32,b->",h,197,false)
    call("WEAPON::SET_ALLOW_ANY_WEAPON_DROP","h,b->",h,false)
    call("WEAPON::SET_PED_DROPS_WEAPONS_WHEN_DEAD","h,i32,b->",h,1,true)
    Infantry.hold(u)
    u.maxHp = call("ENTITY::GET_ENTITY_MAX_HEALTH","h,b->i32",h,false)
    call("WEAPON::_GIVE_WEAPON_COLLECTION_TO_PED","h,u32,u32->",h,0xADBC0C67,0x066532DD)
end

function Infantry.arm(u)
    local h = u.handle
    if not call("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",h,pistol,0,false) then return false end
    assert(Infantry.live(u),"Ownership lost during equipment")
    call("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",h,pistol,true,0,false,false,4)
    local ammo = call("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON","h,u32->u32",h,pistol)
    if ammo == 0 then ammo = call("WEAPON::_GET_DEFAULT_AMMO_TYPE_FOR_WEAPON","u32->u32",pistol) end
    assert(ammo and ammo~=0,"Missing K17 ammo type")
    call("WEAPON::SET_PED_AMMO_BY_TYPE","h,u32,i32,u32->",h,ammo,120,0xE5191663)
    u.ammo=ammo
    return true
end

function Infantry.move(u,p,now)
    u.inside=nil
    -- Inline 0x80-byte task struct. A positive engine timeout can warp a ped.
    local b=buffer.create(0x80)
    buffer.writef32(b,0x08,p.x)
    buffer.writef32(b,0x0C,p.y)
    buffer.writef32(b,0x10,p.z)
    buffer.writef32(b,0x18,2)
    buffer.writei32(b,0x20,-1)
    buffer.writef32(b,0x24,0.65)
    buffer.writef32(b,0x2C,40000)
    buffer.writef32(b,0x58,40000)
    call("TASK::TASK_FOLLOW_NAV_MESH_TO_COORD","h,sbuf->",u.handle,b)
    u.target=nil
    u.move={point=p,anchor=u.pos,start=now,changed=now,
        limit=math.max(35,12+math.sqrt(Infantry.distance2(p,u.pos)))}
end

-- Inventory ownership and a full magazine do not mean the area permits guns.
function Infantry.drawn(u)
    local gun=buffer.create(8)
    return call("WEAPON::GET_CURRENT_PED_WEAPON","h,buf,i32,b->b",u.handle,gun,0,false)
        and buffer.readu32(gun,0)==pistol
end

function Infantry.attack(u,enemy,now)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",u.handle,7,true)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",u.handle,8,false)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",u.handle,43,true)
    call("TASK::TASK_COMBAT_PED","h,h,u32,i32,i32,i32->",u.handle,enemy.handle,0,0,12000,0)
    call("PED::SET_PED_KEEP_TASK","h,b->",u.handle,true)
    u.move,u.target=nil,enemy
    u.checkCombat=now+3
end

return Infantry
