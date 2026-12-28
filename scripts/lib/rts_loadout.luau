-- Stock weapon keys and reserve sizes from VISE 1.0.0 weapon_catalog.hpp.
-- Only a tracked infantry record can enter the queue. No world enumeration.
local Factions=require("rts_factions")
local I=require("rts_infantry")
local call=vise.native.call
local Loadout={}
-- Contact distances are editor tuning for Attack Move, not weapon stats.
Loadout.guns={
    {name="K17",      hash=0x5875B5DC,ammo=120,contact=I.pistolContact},
    {name="PD-90",    hash=0x78F78BAD,ammo=250,contact=50},
    {name="FRA",      hash=0xD20C3144,ammo=240,contact=65},
    {name="Duke 556", hash=0x298D4E30,ammo=240,contact=65},
    {name="M350",     hash=0xD1882243,ammo=300,contact=65},
    {name="Goodwin",  hash=0xF2FB85F4,ammo=300,contact=65},
}

-- Presets use stock appearances and the same verified equipment queue as
-- the inspector. They never rewrite a faction's custom infantry template.
Loadout.compositions={
    {name="Police patrol (3)",alias="Patrol detail",detail="2 Police + 1 SWAT",members={
        {role=2,gun=1},{role=3,gun=2,armor=25},{role=2,gun=1},
    }},
    {name="SWAT raid (5)",alias="Raid team",detail="3 SWAT + 2 Police",members={
        {role=3,gun=3,armor=50},{role=3,gun=4,armor=50},{role=3,gun=2,armor=50},
        {role=2,gun=1},{role=2,gun=2},
    }},
    {name="Mixed gang (5)",alias="Street crew",detail="2 Mafia + 2 Cartel + 1 Dealer",members={
        {role=4,gun=2},{role=4,gun=1},{role=6,gun=3},{role=6,gun=1},{role=5,gun=1},
    }},
    {name="SWAT pair (2)",detail="2 SWAT",members={
        {role=3,gun=3,armor=50},{role=3,gun=4,armor=50},
    }},
    {name="Security escort (3)",alias="VIP escort",detail="2 Bodyguards + 1 Security",members={
        {role=9,gun=2},{role=1,gun=1},{role=9,gun=2},
    }},
    {name="Bank security (4)",alias="Bank detail",detail="2 Bank guards + 2 Security",members={
        {role=10,gun=1},{role=10,gun=1},{role=1,gun=2},{role=1,gun=3},
    }},
    {name="Mafia escort (3)",detail="2 Mafia + 1 Bodyguard",members={
        {role=4,gun=4},{role=9,gun=1},{role=4,gun=2},
    }},
    {name="Cartel squad (4)",detail="4 Cartel",members={
        {role=6,gun=3},{role=6,gun=2},{role=6,gun=1},{role=6,gun=5},
    }},
    {name="Dealer pair (2)",alias="Lookouts",detail="2 Dealers",members={
        {role=5,gun=1},{role=5,gun=2},
    }},
    {name="Park rangers (2)",alias="Ranger pair",detail="2 Park rangers",members={
        {role=7,gun=1},{role=7,gun=3},
    }},
    {name="Ranger patrol (4)",alias="Trail patrol",detail="2 Park + 2 Trail rangers",members={
        {role=8,gun=4},{role=7,gun=1},{role=7,gun=2},{role=8,gun=6},
    }},
    {name="Kingfishers (4)",alias="River crew",detail="2 Kingfishers + 2 Guards",members={
        {role=11,gun=2},{role=11,gun=1},{role=12,gun=4},{role=12,gun=3},
    }},
    {name="Kingfishers (3)",alias="River patrol",detail="2 Kingfishers + 1 Guard",members={
        {role=11,gun=2},{role=12,gun=6},{role=11,gun=1},
    }},
    {name="Traffic pair (2)",detail="2 Traffic police",members={
        {role=13,gun=1},{role=13,gun=1},
    }},
    {name="Beach patrol (3)",detail="2 Beach + 1 Police",members={
        {role=14,gun=1},{role=14,gun=1},{role=2,gun=2},
    }},
    {name="Airport unit (4)",detail="3 Airport + 1 Tactical",members={
        {role=15,gun=1},{role=15,gun=2},{role=15,gun=1},{role=16,gun=3,armor=25},
    }},
    {name="Tactical team (4)",detail="4 Tactical police",members={
        {role=16,gun=3,armor=25},{role=16,gun=4,armor=25},{role=16,gun=2,armor=25},{role=16,gun=3,armor=25},
    }},
}

local gunNatives={
    "WEAPON::IS_WEAPON_VALID","WEAPON::HAS_PED_GOT_WEAPON","WEAPON::SET_CURRENT_PED_WEAPON",
    "WEAPON::GET_CURRENT_PED_WEAPON","WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON",
    "WEAPON::_GET_DEFAULT_AMMO_TYPE_FOR_WEAPON","WEAPON::SET_PED_AMMO_BY_TYPE",
    "WEAPON::GET_PED_AMMO_BY_TYPE","WEAPON::_REFILL_AMMO_IN_CURRENT_PED_WEAPON",
}
local armorNatives={
    "PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART","PED::_GET_PED_ARMOUR_ON_BODY_PART",
    "PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART","PED::_GET_PED_TOTAL_ARMOUR",
}

local function supported(list)
    for _,name in list do
        if not vise.native.resolve(name) then return false end
    end
    return true
end

local function member(r,u)
    return table.find(r.units,u) and u.id and u.ready and u.claimed and u.group and u.group==r.groups[Factions.groupIndex(u)]
        and u.handle and not u.dead and not u.gone and not u.ride
end

local function live(r,j)
    local u=j.unit
    return not Factions.locked(r) and not r.cleaning and member(r,u) and u.handle==j.handle
        and u.id==j.id and I.live(u)
end

-- nil leaves that part of the loadout alone. A later selection change cannot
-- redirect a request to another unit. Additional spawns may queue behind it.
function Loadout.apply(r,squad,index,percent,note)
    if Factions.locked(r) or r.cleaning or not squad or #squad==0
        or (index==nil and percent==nil) or (index~=nil and not Loadout.guns[index])
        or (percent~=nil and not (type(percent)=="number" and percent>=0 and percent<=100)) then
        return false
    end
    local jobs=r.equip or {}
    local seen={}
    for _,j in jobs do seen[j.unit]=true end
    for _,u in squad do
        if seen[u] or not member(r,u) then return false end
        seen[u]=true
    end
    for _,u in squad do
        u.equipping=true
        table.insert(jobs,{unit=u,handle=u.handle,id=u.id,index=index,percent=percent})
    end
    r.equip=jobs
    note(r,"Equipping "..#jobs)
    return true
end

-- The 1.0.2.1 SET_PED_ARMOUR native writes a timer. Use the six real zones
-- and keep their individual values for recovery if a write is refused.
local function readArmor(h,percent)
    local before,after={},{}
    local capacity,prior=0,0
    local empty=0
    for zone=0,5 do
        local max=call("PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART","h,i32->f32",h,zone)
        local value=call("PED::_GET_PED_ARMOUR_ON_BODY_PART","h,i32->f32",h,zone)
        -- This model may have no component on some or every zone.
        -- Leave absent (-1/-1) parts untouched, even during rollback.
        if max==-1 and value==-1 then empty+=1 continue end
        assert(max>=0 and max<math.huge and value>=0 and value<math.huge,"Armor unavailable")
        before[zone]=value
        after[zone]=max*percent/100
        capacity+=max
        prior+=value
    end
    local actual=call("PED::_GET_PED_TOTAL_ARMOUR","h->f32",h)
    assert(math.abs(actual-prior)<=0.01,"Armor unavailable")
    -- The trainer's fallback when this ped has no published zone maxima.
    -- Accept this scale only if the game confirms every requested value.
    if capacity==0 then
        for zone=0,5 do if before[zone]~=nil then after[zone]=percent end end
    end
    return before,after,empty==6
end

local function setArmor(h,levels)
    local total=0
    for zone=0,5 do
        if levels[zone]==nil then continue end
        call("PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART","h,f32,i32,b->",h,levels[zone],zone,false)
        total+=levels[zone]
    end
    local actual=call("PED::_GET_PED_TOTAL_ARMOUR","h->f32",h)
    if not (math.abs(actual-total)<=0.01) then
        vise.log(string.format("[RTS Loadout] Armor readback %g / %g",actual,total))
        return false
    end
    for zone=0,5 do
        if levels[zone]==nil then continue end
        local value=call("PED::_GET_PED_ARMOUR_ON_BODY_PART","h,i32->f32",h,zone)
        if not (math.abs(value-levels[zone])<=0.01) then return false end
    end
    return true
end

local function has(h,key)
    return call("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",h,key,0,false)
end

-- An accepted give is asynchronous and can cost a full frame. Submit once,
-- then verify possession, draw and reserve separately on later ticks.
local function equip(j,now)
    local h,gun=j.handle,Loadout.guns[j.index]
    local key=gun.hash
    local held=has(h,key)
    if held~=true then
        assert(held==false,"Inventory unavailable")
        if j.requested or j.ammo then return false end
        assert(vise.native.resolve("VISE::_GIVE_ITEM_TO_PED"),"Grant unsupported")
        -- Fit 2 replaces the old slot item without dropping it in the world.
        assert(call("VISE::_GIVE_ITEM_TO_PED","h,u32,i32,i32->i32",h,key,1,2)==1,"Grant refused")
        j.requested,j.changed=true,true
        return false
    end
    if not j.ammo then
        local ammo=call("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON","h,u32->u32",h,key)
        if ammo==0 then ammo=call("WEAPON::_GET_DEFAULT_AMMO_TYPE_FOR_WEAPON","u32->u32",key) end
        assert(ammo and ammo>0,"No ammunition type")
        j.changed=true
        call("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",h,key,true,0,false,false,4)
        local amount=if j.reverting then j.oldReserve else gun.ammo
        call("WEAPON::SET_PED_AMMO_BY_TYPE","h,u32,i32,u32->",h,ammo,amount,0xE5191663)
        j.ammo,j.deadline=ammo,now+1.5
        return false
    end
    local out=buffer.create(8)
    if not call("WEAPON::GET_CURRENT_PED_WEAPON","h,buf,i32,b->b",h,out,0,false)
        or buffer.readu32(out,0)~=key
        or not (call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",h,j.ammo)>0) then return false end
    call("WEAPON::_REFILL_AMMO_IN_CURRENT_PED_WEAPON","h->b",h)
    return true
end

local function advance(r,j)
    if not vise.native.available() or not live(r,j) then return "Unit unavailable" end
    local u=j.unit
    if not j.deadline then
        if (u.target or u.street) and not u.ride then I.hold(u) end
        if j.percent~=nil then
            assert(supported(armorNatives),"Armor unsupported")
            j.before,j.after,j.empty=readArmor(j.handle,j.percent)
        end
        if j.index then
            assert(supported(gunNatives),"Weapon unsupported")
            assert(call("WEAPON::IS_WEAPON_VALID","u32->b",Loadout.guns[j.index].hash),"Invalid weapon")
            if not j.reverting then
                j.oldIndex=u.gun or 1
                j.oldReserve=call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",j.handle,u.ammo)
                assert(j.oldReserve>=0,"Reserve unavailable")
            end
        end
        j.deadline=r.now+3
    end
    assert(r.now<=j.deadline,"Equipment timeout")
    if j.index and not equip(j,r.now) then return end
    if j.after then
        j.writingArmor=true
        if j.empty then
            u.armor=0
            j.noArmor=j.percent>0
        elseif setArmor(j.handle,j.after) then
            u.armor=j.percent
        else error("Armor readback failed") end
    end
    if j.index then
        u.gun,u.weapon,u.ammo=j.index,Loadout.guns[j.index].hash,j.ammo
        u.contact=Loadout.guns[j.index].contact
        u.holstered=nil
    end
    vise.log(string.format("[RTS Loadout] #%d verified %s armor %s",u.id,Loadout.guns[u.gun or 1].name,tostring(u.armor)))
    if j.noArmor then return "Armor unavailable" end
    if j.armorLost then return "Armor unconfirmed" end
    return if j.reverting then "Equipment failed, gun restored" else "Equipped"
end

-- A failed draw can leave the ped unarmed. Attempt the previous weapon once
-- using the same checks. Never reclaim a lost handle or reset other units.
local function recover(r,j)
    if not vise.native.available() or not live(r,j) then return end
    if j.writingArmor then
        local ok,restored=pcall(setArmor,j.handle,j.before)
        if not ok or not restored then j.unit.armor=nil j.armorLost=true end
    end
    if j.reverting then j.unit.holstered=true return end
    if j.changed then
        j.reverting,j.index=true,j.oldIndex
        j.deadline,j.ammo,j.requested=nil,nil,nil
        j.percent,j.after,j.writingArmor=nil,nil,nil
        return true
    end
end

function Loadout.tick(r,note)
    local jobs=r.equip
    if not jobs then return end
    if Factions.locked(r) or r.cleaning then r.equip=nil return end
    local j=jobs[1]
    if j.poll and r.now<j.poll then return end
    j.poll=r.now+0.06
    local ok,result=pcall(advance,r,j)
    if not ok then
        vise.log("[RTS Loadout] #"..j.id.." "..tostring(result))
        local safe,retrying=pcall(recover,r,j)
        if safe and retrying then return end
        result="Equipment failed"
    end
    if result then
        j.unit.equipping=nil
        table.remove(jobs,1)
        if #jobs==0 then r.equip=nil end
        note(r,result.." #"..j.id)
    end
end

return Loadout
