-- Build 1.0.2.1. Only the owner of a tracked result may pass a unit here.
local Factions=require("rts_factions")
local Infantry = {}
local call = vise.native.call
local pistol = 0x5875B5DC -- K17
local emptyVehicle=string.rep("\0",16)
Infantry.pistolContact=42
Infantry.models = {
    "0x0CF7D6E42B585A9F", -- vise-validate: model-hash (g_m_m_penthouse_security_00)
    "0xAFC1AF61FA615800", -- vise-validate: model-hash (g_m_m_penthouse_security_01)
}
-- Default appearances from the installed VISE ped catalogue. Only use
-- these models through the tracked creator. Never adopt a local street ped.
Infantry.roles={
    {name="Security",models=Infantry.models},
    {name="Police",law=true,models={
        "0x0BAF7D0D002F6FFE", -- vise-validate: model-hash (s_m_x_vb_policeambient_00)
        "0x104FC936332E200B", -- vise-validate: model-hash (s_f_x_vb_policeambient_00)
    }},
    {name="SWAT",law=true,models={
        "0xE30935864A8FDB5A", -- vise-validate: model-hash (s_m_x_aa_armoredswat_00)
        "0xF3DE794C9BFD8990", -- vise-validate: model-hash (s_m_x_aa_lightarmoredswat_00)
    }},
    {name="Mafia",models={
        "0x60EF4825CE79BDFE", -- vise-validate: model-hash (g_m_m_italian_mafia_00)
        "0xB8728E14ED8561C8", -- vise-validate: model-hash (g_m_m_italian_mafia_01)
        "0x89EA2441B3E2733E", -- vise-validate: model-hash (g_m_m_italian_mafia_02)
    }},
    {name="Dealer",models={
        "0x2E70E9F62DCE6D6F", -- vise-validate: model-hash (com_dlr_miss_dealer_m_00)
    }},
    {name="Cartel",models={
        "0x052C28DD4E645BE0", -- vise-validate: model-hash (g_m_m_coa_cartel_00)
    }},
    {name="Park ranger",models={
        "0xA5624D7F943BF2D0", -- vise-validate: model-hash (s_m_x_aa_parkranger_00)
        "0x9B6F23983ACBEF8A", -- vise-validate: model-hash (s_f_x_aa_parkranger_00)
    }},
    {name="Trail ranger",models={
        "0x4CF70D905763200F", -- vise-validate: model-hash (s_m_x_aa_wildernessranger_00)
    }},
    {name="Bodyguard",models={
        "0x4C526F3BBA2D8444", -- vise-validate: model-hash (s_m_x_privatesecuritybodyguard_00)
    }},
    {name="Bank guard",models={
        "0x7A0560E1931C1ECE", -- vise-validate: model-hash (s_m_x_aa_securityguardbank_00)
        "0x19C1DCF503E4D576", -- vise-validate: model-hash (s_f_x_aa_securityguardbank_00)
    }},
    {name="Kingfisher",models={
        "0xC6781EFA67D2DAE7", -- vise-validate: model-hash (g_m_m_kingfishers_00)
        "0xE04258F0C2377648", -- vise-validate: model-hash (g_f_m_kingfishers_00)
    }},
    {name="Crew guard",models={
        "0x9BF5447492AEEFE2", -- vise-validate: model-hash (g_m_m_kingfishers_grd_00)
    }},
    -- Append-only. Existing saved squads map appearance names to roles.
    {name="Traffic police",law=true,models={
        "0x7B01DF1013D9F4D7", -- vise-validate: model-hash (s_m_x_vb_policebike_00)
        "0xEF6B3FFB9C2FC569", -- vise-validate: model-hash (s_f_x_vb_policebike_00)
    }},
    {name="Beach police",law=true,models={
        "0x5E3EA50245DD7619", -- vise-validate: model-hash (s_m_x_vb_policebeach_00)
        "0xF9F15F93B83EE75D", -- vise-validate: model-hash (s_f_x_vb_policebeach_00)
    }},
    {name="Airport police",law=true,models={
        "0x0919D05FDCAF3819", -- vise-validate: model-hash (s_m_x_vd_policeairport_00)
        "0x8D0AB576048238D2", -- vise-validate: model-hash (s_f_x_vd_policeairport_00)
    }},
    {name="Tactical police",law=true,models={
        "0xC92A7B24E3281567", -- vise-validate: model-hash (s_m_x_lx_policelighttactical_00)
        "0xA18BA334EBDA2C28", -- vise-validate: model-hash (s_m_x_vd_policeairporttacticallight_00)
    }},
}
-- Pin two of the existing random Mafia looks without changing old squads.
local additionalRoles={
    {name="Mafia guard",models={
        Infantry.roles[4].models[2],
    }},
    {name="Mafia muscle",models={
        Infantry.roles[4].models[3],
    }},
    {name="Depot guard",models={
        "0x51048E72E85EB5C5", -- vise-validate: model-hash (s_m_x_aa_securityguardwarehouse_00)
        "0xF2F705FE98F8F648", -- vise-validate: model-hash (s_f_x_aa_securityguardwarehouse_00)
    }},
    {name="Private guard",models={
        "0x338C29CB996D7D58", -- vise-validate: model-hash (s_m_x_aa_privatesecurityhighend_00)
        "0x1DB6838691F188B1", -- vise-validate: model-hash (s_f_x_aa_privatesecurityhighend_00)
    }},
    {name="Cartel raider",models={
        "0x066C599259BED553", -- vise-validate: model-hash (m_coa_raid_f_00)
        "0x6708580C9390D55C", -- vise-validate: model-hash (m_coa_raid_m_00)
        "0x641ADC6A796205D2", -- vise-validate: model-hash (m_coa_raid_m_01)
        "0x8D0059BE9FCCF15B", -- vise-validate: model-hash (m_coa_raid_m_02)
    }},
    {name="Cartel crew",models={
        "0x6B90BA9B7E0C8552", -- vise-validate: model-hash (m_coa_ship_m_00)
        "0xBF0232E4E1CD05A2", -- vise-validate: model-hash (m_coa_ship_m_01)
    }},
    {name="Dealer runner",models={
        "0x0833EDC9D59BA974", -- vise-validate: model-hash (com_dlr_miss_f_00)
    }},
    {name="Dealer guard",models={
        "0x969B69A3803BE5D5", -- vise-validate: model-hash (com_dlr_miss_m_00)
    }},
}
for _,role in additionalRoles do table.insert(Infantry.roles,role) end

function Infantry.law(role)
    local item=Infantry.roles[role]
    return item~=nil and item.law==true
end
local names = {"VI_RTS_E03_BLUE","VI_RTS_E03_RED","VI_RTS_E03_GREEN","VI_RTS_E03_VIOLET"}

function Infantry.relationships(groups,active,r)
    for a,key in groups do
        for b,other in groups do
            if a~=b then
                local relation=if a==9 or b==9 then (if r and not r.cleaning then Factions.level(r,a,b) else 3)
                    elseif active then Factions.level(r or {},a,b)
                    elseif Factions.side(a)==Factions.side(b) then 1 else 3
                call("PED::SET_RELATIONSHIP_BETWEEN_GROUPS","i32,u32,u32->",relation,key,other)
            end
        end
    end
end

function Infantry.register(groups,count,extra,r)
    local pending={}
    for side=extra or 1,extra or count or 2 do
        if groups[side] then continue end
        local name=if side==9 then "VI_RTS_E03_RESPONSE" elseif side>=10 then names[side-9].."_STREET"
            elseif side>4 then names[side-4].."_FREE" else names[side]
        local key=vise.joaat(name)
        assert(call("PED::_IS_RELATIONSHIP_GROUP_ADDED","u32->b",key)==false,"Group already in use")
        pending[side]=key
    end
    for side,key in pending do
        local out=buffer.create(8)
        assert(call("PED::ADD_RELATIONSHIP_GROUP","u32,buf->b",key,out),"Group refused")
        -- On this build the registration query can still read false. Require
        -- the echoed key and verify every ped's group after assignment.
        assert(buffer.readu32(out,0)==key,"Group registration mismatch")
        groups[side]=key
        call("PED::SET_RELATIONSHIP_BETWEEN_GROUPS","i32,u32,u32->",1,key,key)
    end
    Infantry.relationships(groups,r and r.fighting,r)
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
local function ground(p,tolerance)
    local b,n=buffer.create(16),buffer.create(16)
    buffer.fill(b,0,255)
    if not call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",p.x,p.y,p.z+2.5,b,n) then
        return nil,"Ground not loaded"
    end
    local z=buffer.readf32(b,0)
    if not (math.abs(z-p.z)<=(tolerance or 0.8)) then return nil,"Ground height mismatch" end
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
    local player=origin and (origin.origin or origin)
    if player and player.z and Infantry.distance2(player,p)<=30^2 and math.abs(p.z-player.z)<=6 then return true end
    return call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",p.x,p.y,p.z+0.9)==true
end

function Infantry.destination(origin,p,spawn,requireNav)
    if not Infantry.loaded(origin,p) then return nil,"Terrain still loading" end
    local b = buffer.create(16)
    buffer.fill(b,0,255)
    local q,reason
    if call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",p.x,p.y,p.z,true,b,12) then
        local nav={x=buffer.readf32(b,0),y=buffer.readf32(b,4),z=buffer.readf32(b,8)}
        if Infantry.distance2(p,nav)<=1.5^2 and math.abs(nav.z-p.z)<=0.8 then q=nav end
    end
    if requireNav and not q then return nil,"No nearby footpath" end
    if not q then q,reason=ground(p) end
    if not q then return nil,reason end
    if (q.x~=p.x or q.y~=p.y or math.abs(p.z-q.z)>0.15) and not Infantry.loaded(origin,q) then
        return nil,"Terrain still loading",q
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
    local mission = call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
    local fresh=mission == false and not u.claimed
    if not fresh and (mission ~= true or call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h) ~= true) then
        return "unsafe","mission="..tostring(mission).." or script mismatch"
    end
    if u.group and call("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",h) ~= u.group then
        return "unsafe","group"
    end
    -- Only a verified script ped may wait out a vehicle transition. A
    -- mission, model or group mismatch still takes the strict error path.
    if call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",h,false,false,false) ~= false then
        if not u.ride or not u.ride.check(u.ride,u) then return "unsafe","vehicle" end
    elseif u.vehicleWait and (call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)~=emptyVehicle
        or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false) then
        -- Do not lift a previous suspension, even during cleanup, on just
        -- one contradictory read while boarding or leaving an unknown car.
        return "unsafe","vehicle"
    end
    return if fresh then "new" else "owned"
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
    return not u.vehicleWait and Infantry.identity(u) == "owned" and call("ENTITY::IS_ENTITY_DEAD","h->b",u.handle) == false
end

-- Change only the chosen owned infantry. Never rewrite the relationship
-- matrix of the whole faction for one soldier's rules of engagement.
function Infantry.firePolicy(r,squad,enabled,rampage)
    if r.cleaning or Factions.locked(r) or r.equip or not squad[1] then return false end
    local side=squad[1].side
    for _,u in squad do
        if not table.find(r.units,u) or u.side~=side or u.dead or u.ride or not u.ready or not Infantry.live(u) then return false end
    end
    if rampage then enabled=true end
    local index=if rampage then side+9 elseif enabled then side+4 else side
    if not r.groups[index] then
        if not pcall(Infantry.register,r.groups,nil,index,r) then return false end
    end
    local group=r.groups[index]
    for _,u in squad do
        if u.group~=group then
            if not Infantry.live(u) then return false end
            call("PED::SET_PED_RELATIONSHIP_GROUP_HASH","h,u32->",u.handle,group)
            if call("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",u.handle)~=group then return false end
            u.group,u.freeFire=group,enabled
            call("PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH","h,u32->",u.handle,group)
        end
    end
    for _,u in squad do
        if u.street and not rampage and Infantry.live(u) then Infantry.hold(u) end
        u.rampage,u.streetCheck=if rampage then true else nil,nil
        if not rampage then u.reported=nil end
    end
    if rampage then
        r.rampage=r.rampage or {cursor=0,next=0}
        r.result=nil
    end
    r.policyChanged=true
    return true
end

function Infantry.hold(u)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",u.handle,true)
    call("PED::SET_PED_KEEP_TASK","h,b->",u.handle,false)
    call("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",u.handle,false,false)
    call("TASK::TASK_STAND_STILL","h,i32->",u.handle,-1)
    u.move,u.target,u.street,u.manual,u.fire=nil,nil,nil,nil,nil
end

function Infantry.remove(u)
    if u.gone then return true end
    local state = claim(u)
    if state == "gone" then return true end
    if state ~= "owned" then return false end
    if (u.target or u.move or u.street) and not u.dead then
        -- Share the ownership check. A task failure must not prevent deletion.
        pcall(function()
            if call("ENTITY::IS_ENTITY_DEAD","h->b",u.handle)==false then Infantry.hold(u) end
        end)
    end
    call("ENTITY::DELETE_ENTITY","buf->",buffer.fromstring(u.handle))
    return call("ENTITY::DOES_ENTITY_EXIST","h->b",u.handle) == false
end

-- These values belong to the current RTS runtime, never the squad library.
Infantry.defaults=table.freeze({bonus=5,extra=0,scan=320,retry=1100,lethal=true})
Infantry.knobs={
    {"bonus","Accuracy bonus",0,25,5," pts"},
    {"extra","Spotting bonus",0,10,2," m"},
    {"scan","Scan interval",200,600,40," ms"},
    {"retry","Dropped task retry",900,2300,200," ms"},
}

local function tuneAccuracy(u,settings)
    local h=u.handle
    local current=call("PED::GET_PED_ACCURACY","h->i32",h)
    if type(current)~="number" or not (current>=0 and current<=100) or current%1~=0 then return "invalid read" end
    -- Reapply from the original model value, never from a previous boost.
    if u.accuracyBase and current~=u.accuracy and current~=u.accuracyBase then return "external change" end
    local base=u.accuracyBase or current
    u.accuracyBase=base
    local goal=if base<60 then math.min(base+settings.bonus,60) else base
    if goal~=current and not (u.accuracyGoal==goal and u.accuracy==current) then
        call("PED::SET_PED_ACCURACY","h,i32->",h,goal)
    end
    local actual=if goal==current then current else call("PED::GET_PED_ACCURACY","h->i32",h)
    -- In game 35 -> 40 reads back 39 while 45 -> 50 reads back 50.
    -- Keep the observed improvement. Do not chase rounding with more writes.
    if actual~=goal and not (actual==goal-1 and actual>base) then
        return string.format("stock=%d requested=%d readback=%s",base,goal,tostring(actual))
    end
    u.accuracy,u.accuracyGoal=actual,goal
    if u.id<=10 then
        vise.log(string.format("[RTS AI] Accuracy #%d stock=%d requested=%d readback=%d",u.id,base,goal,actual))
    end
    return true
end

local function applyOne(r,ref)
    local u=ref.unit
    if u.id~=ref.id or u.model~=ref.model or u.handle~=ref.handle or not table.find(r.units,u)
        or u.dead or u.gone or u.responder or u.ride or u.street or u.outSince or not u.ready or u.equipping
        or not u.claimed or not u.group or u.group~=r.groups[Factions.groupIndex(u)] or not Infantry.live(u)
        or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",u.handle)~=false
        or call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)~=emptyVehicle then return false end
    return tuneAccuracy(u,r.tuning)==true
end

function Infantry.apply(r,draft)
    if r.cleaning or r.tuneJob or r.placement or r.equip or #r.jobs>0 or #r.queue>0 then return false end
    if type(draft.lethal)~="boolean" then return false end
    local settings={lethal=draft.lethal}
    for _,spec in Infantry.knobs do
        local v=draft[spec[1]]
        if type(v)~="number" or v<spec[3] or v>spec[4] or (v-spec[3])%spec[5]~=0 then return false end
        settings[spec[1]]=v
    end
    local refs={}
    for _,u in r.units do
        if not u.dead and not u.gone and not u.responder then
            table.insert(refs,{unit=u,id=u.id,model=u.model,handle=u.handle})
        end
    end
    r.tuning=settings
    r.tuneJob={refs=refs,index=1,confirmed=0}
    r.tuneReport="Applying"
    return true
end

function Infantry.tuneTick(r)
    local j=r.tuneJob
    if not j or r.cleaning then return end
    for _=1,2 do
        local ref=j.refs[j.index]
        if not ref then break end
        local ok,confirmed=pcall(applyOne,r,ref)
        if ok and confirmed then j.confirmed+=1 end
        j.index+=1
    end
    if j.index>#j.refs then
        r.tuneJob=nil
        r.tuneReport=if #j.refs==0 then "Applied to future deployments" else
            string.format("Accuracy verified %d/%d   Unconfirmed %d",j.confirmed,#j.refs,#j.refs-j.confirmed)
        vise.log("[RTS AI] "..r.tuneReport)
    end
end

function Infantry.prepare(u,group,point,tuning)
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
    u.formation,u.pace="Block","Run"
    assert(call("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY","h,b->b",h,false),"Grounding failed")
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert((x-point.x)^2+(y-point.y)^2<=2^2 and math.abs(z-point.z)<=1.8,"Spawn drift")
    -- Let the engine resolve hits. A confirmed combat down can be
    -- finalized by the roster observer if Lethal downs is enabled.
    call("PED::SET_PED_CAN_BE_INCAPACITATED","h,b->",h,false)
    call("PED::SET_PED_DIES_WHEN_INJURED","h,b->",h,true)
    call("PED::SET_PED_CAN_BE_TARGETED_WHEN_INJURED","h,b->",h,true)
    call("PED::_SET_PED_BLEEDOUT_TIME","h,f32->",h,2.5)
    -- Bias native AI toward defensive movement and ranged engagement.
    -- A readback verifies the assigned values, not how much cover exists.
    local movement=if u.responder then 2 else 1
    call("PED::SET_PED_COMBAT_MOVEMENT","h,i32->",h,movement)
    call("PED::SET_PED_COMBAT_RANGE","h,i32->",h,2)
    local motion=call("PED::GET_PED_COMBAT_MOVEMENT","h->i32",h)
    local reach=call("PED::GET_PED_COMBAT_RANGE","h->i32",h)
    if u.id==1 or u.responder or motion~=movement or reach~=2 then
        vise.log(string.format("[RTS AI] #%d movement %s range %s",u.id,tostring(motion),tostring(reach)))
    end
    -- 1.0.2.1 eCombatAbility and eCombatAttributes. Keep cover and
    -- reloading, avoid charging or switching to an arrest mid-firefight.
    call("PED::SET_PED_COMBAT_ABILITY","h,i32->",h,2)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,102,true)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,10,true)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,16,false)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,13,false)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,115,false)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,19,false) -- CanCommandeerVehicles
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,28,false) -- CanShootWithoutLos
    if not u.responder then
        local ok,verified=pcall(tuneAccuracy,u,tuning or Infantry.defaults)
        if (not ok or verified~=true) and u.id<=10 then
            vise.log("[RTS AI] Accuracy unconfirmed #"..u.id.." "..tostring(verified))
        end
        call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,85,false) -- PreferMelee
        call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",h,96,false) -- SwitchToAdvanceIfCantFindCover
    end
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
    local h,weapon = u.handle,u.weapon or pistol
    if not call("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",h,weapon,0,false) then return false end
    assert(Infantry.live(u),"Ownership lost during equipment")
    call("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",h,weapon,true,0,false,false,4)
    local ammo = call("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON","h,u32->u32",h,weapon)
    if ammo == 0 then ammo = call("WEAPON::_GET_DEFAULT_AMMO_TYPE_FOR_WEAPON","u32->u32",weapon) end
    assert(ammo and ammo~=0,"Missing ammo type")
    call("WEAPON::SET_PED_AMMO_BY_TYPE","h,u32,i32,u32->",h,ammo,120,0xE5191663)
    u.ammo,u.gun,u.weapon=ammo,u.gun or 1,weapon
    return true
end

local function posture(u,stationary)
    if (u.stationary==true)==stationary then return end
    call("PED::SET_PED_COMBAT_MOVEMENT","h,i32->",u.handle,if stationary then 0 elseif u.responder then 2 else 1)
    u.stationary=stationary
end

-- The same posture cache restores normal movement on the next walk or
-- mobile engagement. A readback describes the setting only.
function Infantry.posted(u)
    posture(u,true)
    local mode=call("PED::GET_PED_COMBAT_MOVEMENT","h->i32",u.handle)
    if mode==1 then u.stationary=false end
    return mode==0
end

-- Seat approaches and formation orders share the native walk task.
-- Only the latter are completed by Battle.progress.
function Infantry.walk(u,p,walking)
    posture(u,false)
    -- Inline 0x80-byte task struct. A positive engine timeout can warp a ped.
    local b=buffer.create(0x80)
    buffer.writef32(b,0x08,p.x)
    buffer.writef32(b,0x0C,p.y)
    buffer.writef32(b,0x10,p.z)
    buffer.writef32(b,0x18,if walking then 1 else 2)
    buffer.writei32(b,0x20,-1)
    buffer.writef32(b,0x24,0.65)
    buffer.writef32(b,0x2C,40000)
    buffer.writef32(b,0x58,40000)
    call("TASK::TASK_FOLLOW_NAV_MESH_TO_COORD","h,sbuf->",u.handle,b)
end

function Infantry.move(u,p,now,pace)
    local walking=(pace or u.pace)=="Walk"
    Infantry.walk(u,p,walking)
    u.inside,u.advance,u.fire,u.holding=nil,nil,nil,nil
    u.target,u.street,u.manual=nil,nil,nil
    u.move={point=p,anchor=u.pos,start=now,changed=now,
        limit=math.max(35,12+math.sqrt(Infantry.distance2(p,u.pos))*(if walking then 1.5 else 1))}
end

-- Inventory ownership and a full magazine do not mean the area permits guns.
function Infantry.drawn(u)
    local gun=buffer.create(8)
    return call("WEAPON::GET_CURRENT_PED_WEAPON","h,buf,i32,b->b",u.handle,gun,0,false)
        and buffer.readu32(gun,0)==(u.weapon or pistol)
end

-- Reserve deltas are evidence of ammo use only. They never request police.
function Infantry.sampleAmmo(u,now)
    local f=u.fire
    local reserve=u.ammo and call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",u.handle,u.ammo)
    if not reserve or reserve<0 then return end
    if f.reserve and reserve<f.reserve then
        if not f.spent then
            vise.log(string.format("[RTS AI] Ammo #%d side %d %d -> %d peer=%d t=%.2f dt=%.2f",
                u.id,u.side,f.reserve,reserve,f.peer or 0,now,now-(f.start or now)))
        end
        u.spent=true
        f.last,f.spent,f.activity=now,true,now
    end
    f.reserve=reserve
end

-- Keep lifetime flags for the original responder logic. A different
-- target has its own first evidence, even on a later wave in the same field.
function Infantry.shot(u,now)
    local f=u.fire
    if f then
        if not f.fired and f.peer then
            vise.log(string.format("[RTS Units] Firing #%d side %d peer=%d t=%.2f dt=%.2f",
                u.id,u.side,f.peer,now,now-(f.start or now)))
        end
        f.last,f.fired,f.activity=now,true,now
    end
end

-- A short shooting sample can miss a complete burst. Ammo consumption
-- and reload state also count as progress. Never interrupt an active burst,
-- reload or knockdown just because the engine reports no combat task.
function Infantry.fireBusy(u,now)
    local f=u.fire
    if not f then return false end
    if f.last and now-f.last<1 then return true end
    if call("PED::IS_PED_SHOOTING","h->b",u.handle)==true then
        Infantry.shot(u,now)
        return true
    end
    if call("PED::IS_PED_RELOADING","h->b",u.handle)==true
        or call("PED::IS_PED_RAGDOLL","h->b",u.handle)==true then
        f.last=now
        return true
    end
    Infantry.sampleAmmo(u,now)
    return f.last~=nil and now-f.last<1
end

function Infantry.fireCheck(u,now)
    local f=u.fire
    if not f then return end
    if Infantry.fireBusy(u,now) then return "busy" end
    if not Infantry.drawn(u) then
        if f.redraw and now-f.redraw<4 then return "busy" end
        local gun=u.weapon or pistol
        if call("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",u.handle,gun,0,false)==true and Infantry.live(u) then
            call("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",u.handle,gun,true,0,false,false,4)
            if not f.redraw then vise.log("[RTS AI] Redraw #"..u.id) end
            f.redraw=now
            return "redraw"
        end
        return "missing"
    end
    if now-(f.last or f.start)>4.5 then return "quiet" end
end

function Infantry.engage(u,handle,now)
    posture(u,u.inside~=nil or u.holding==true or u.discipline=="returnfire")
    if not u.fire or u.fire.handle~=handle then
        -- Sample on acquisition so the first short burst is also visible
        -- to a later review, even if every shot occurred between ticks.
        local reserve=u.ammo and call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",u.handle,u.ammo)
        u.fire={start=now or 0,handle=handle,reserve=reserve}
    end
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",u.handle,7,true)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",u.handle,8,false)
    call("PED::SET_PED_COMBAT_ATTRIBUTES","h,i32,b->",u.handle,43,true)
    call("TASK::TASK_COMBAT_PED","h,h,u32,i32,i32,i32->",u.handle,handle,0,0,12000,0)
    -- The native task has its own 12 s duration. Keep the contact's first
    -- observation separate so reissuing cannot reset fire or damage traces.
    u.fire.issued=now
    call("PED::SET_PED_KEEP_TASK","h,b->",u.handle,true)
    u.move,u.target,u.street=nil,nil,nil
end

-- 1.0.2.1 eCombatFloats[30] is MaxShootingDistance. Preserve larger
-- model defaults. Re-evaluate on gun changes, including switching back
-- from a rifle. This does not alter weapon damage, ammo or accuracy.
local function rangeForGun(u)
    local requested=(u.contact or Infantry.pistolContact)+10
    local current=call("PED::GET_COMBAT_FLOAT","h,i32->f32",u.handle,30)
    if not (current>=0 and current<math.huge) then return end
    if current~=u.fireRange then u.stockRange=current end
    local wanted=math.max(u.stockRange,requested)
    if current~=wanted then
        call("PED::SET_COMBAT_FLOAT","h,i32,f32->",u.handle,30,wanted)
        current=call("PED::GET_COMBAT_FLOAT","h,i32->f32",u.handle,30)
    end
    if current==wanted then u.fireRange=current return true end
end

function Infantry.attack(u,enemy,now)
    if not u.responder and not enemy.responder and u.rangeGun~=u.weapon then
        -- A failed readback must not pin a weapon as verified. Retry
        -- only on an existing combat dispatch, never by issuing a new one.
        local retry=u.rangeRetry
        if not retry or retry.weapon~=u.weapon then retry={weapon=u.weapon,n=0,next=0} end
        if retry.n<3 and now>=retry.next then
            local ok,applied=pcall(rangeForGun,u)
            if ok and applied then
                u.rangeGun,u.rangeRetry=u.weapon,nil
            else
                if retry.n==0 then vise.log("[RTS AI] Shooting distance unconfirmed #"..u.id) end
                retry.n,retry.next=retry.n+1,now+3
                u.rangeGun,u.fireRange,u.rangeRetry=nil,nil,retry
            end
        end
    end
    Infantry.engage(u,enemy.handle,now)
    u.target=enemy
    u.checkCombat=now+3
end

return Infantry
