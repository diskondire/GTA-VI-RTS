-- Exercise the actual equipment queue with the roster's tracked peds. Extend
-- the existing fake bridge just for this block, then restore every handler.
do
    local L,R=require("rts_loadout"),require("rts_roster")
    local r=R.new()
    local origin={x=10,y=20,z=5}
    for i=1,2 do
        R.enqueue(r,1,{x=13+i*3,y=20,z=5})
        for _=1,10 do R.tick(r,origin,0.1) end
    end
    local u,v=r.units[1],r.units[2]
    assert(u.ready and v.ready and not R.busy(r))
    local actorA,actorB=actor(u.handle),actor(v.handle)
    local pistol=L.guns[1].hash
    local old,resolve=table.clone(actorNatives),vise.native.resolve
    local missing,refuse,skipAmmo,badDraw,breakZone
    local grants=0
    for _,a in {actorA,actorB} do
        a.bag={[pistol]=true}
        a.levels=table.create(6,0)
    end
    vise.native.resolve=function(name)
        return if name~=missing and actorNatives[name] then "0x1000000000000001" else nil
    end
    api("WEAPON::IS_WEAPON_VALID","u32->b",function(hash)
        for _,gun in L.guns do if gun.hash==hash then return true end end
        return false
    end)
    setter("VISE::_GIVE_ITEM_TO_PED","h,u32,i32,i32->i32",function(a,key,n,fit)
        assert(n==1 and fit==2 and not a.waiting)
        grants+=1
        if refuse then return 0 end
        a.waiting=key
        return 1
    end)
    ped("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",function(a,key,slot,flag)
        assert(slot==0 and not flag)
        return a.bag[key]==true
    end)
    setter("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",function(a,key,on,slot,p,q,mode)
        assert(a.bag[key] and on and slot==0 and not p and not q and mode==4)
        a.gun=if key==badDraw then 0 else key
    end)
    ped("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON","h,u32->u32",function(_,key)
        return if key==pistol then 42 else 0
    end)
    api("WEAPON::_GET_DEFAULT_AMMO_TYPE_FOR_WEAPON","u32->u32",function() return 43 end)
    setter("WEAPON::SET_PED_AMMO_BY_TYPE","h,u32,i32,u32->",function(a,key,n,reason)
        assert((key==42 or key==43) and reason==0xE5191663)
        a.ammo=if skipAmmo and key==43 then 0 else n
    end)
    ped("PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART","h,i32->f32",function(a,zone)
        return if a.missingZone or a.skip==zone then -1 elseif a.noMax then 0 else 20+zone*4
    end)
    ped("PED::_GET_PED_ARMOUR_ON_BODY_PART","h,i32->f32",function(a,zone) return if a.missingZone or a.skip==zone then -1 else a.levels[zone+1] end)
    setter("PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART","h,f32,i32,b->",function(a,value,zone,damage)
        assert(not damage and zone>=0 and zone<6 and not a.missingZone and a.skip~=zone)
        if zone~=breakZone and not a.missingZone then a.levels[zone+1]=value end
    end)
    ped("PED::_GET_PED_TOTAL_ARMOUR","h->f32",function(a)
        local total=0
        for _,value in a.levels do total+=value end
        return total
    end)
    local function step(n)
        for _=1,n do
            r.now+=0.1
            L.tick(r,R.note)
        end
    end
    local function grant(a)
        a.bag[assert(a.waiting)]=true
        a.waiting=nil
    end
    local function apply(squad,index,percent)
        return L.apply(r,squad,index,percent,R.note)
    end

    -- No optimistic metadata and no batch of synchronous grants in one tick.
    assert(apply({u,v},3,50) and not apply({u},2,25))
    step(3)
    assert(grants==1 and actorA.waiting==L.guns[3].hash and not actorB.waiting)
    assert(u.ammo==42 and not u.armor and r.equip)
    grant(actorA)
    step(1)
    assert(u.ammo==42 and not u.armor)
    step(2)
    assert(u.gun==3 and u.contact==45 and u.weapon==L.guns[3].hash and u.ammo==43 and u.armor==50)
    assert(actorA.ammo==240 and actorA.gun==u.weapon and actorA.levels[6]==20)
    assert(grants==2 and actorB.waiting)
    grant(actorB)
    step(2)
    assert(not r.equip and v.weapon==u.weapon and v.armor==50)
    assert(apply({u},nil,0))
    step(1)
    assert(u.armor==0 and actorA.levels[1]==0 and actorB.levels[1]==10)
    actorA.noMax=true
    assert(apply({u},nil,25))
    step(1)
    assert(u.armor==25 and actorA.levels[6]==25)
    assert(apply({u},nil,0))
    step(1)
    actorA.noMax=nil
    assert(apply({u},1,nil))
    step(2)
    assert(u.weapon==pistol and actorA.gun==pistol and u.ammo==42)
    print("PASS staggered inventory, delayed draw and ammo confirmation, six-zone armor and K17 return")

    -- SWAT exposes some valid armor zones and returns -1 for others.
    actorA.skip=2
    assert(apply({u},nil,50)) step(1)
    assert(u.armor==50 and actorA.levels[1]==10 and actorA.levels[3]==0 and actorA.levels[6]==20)
    assert(apply({u},nil,0)) step(1)
    actorA.skip=nil
    print("PASS partially equipped models skip unavailable zones and verify the supported total")

    actorA.missingZone=true
    assert(apply({u},3,50)) step(3)
    assert(not r.equip and u.gun==3 and u.armor==0 and r.status:find("Armor unavailable"))
    assert(apply({u},1,0)) step(3)
    assert(u.gun==1 and u.contact==32 and u.armor==0)
    actorA.missingZone=nil
    print("PASS unavailable armor on all six zones does not roll back a verified weapon")

    -- Fail closed on bad targets, unsupported features and lost ownership.
    local writes=fake.writes
    assert(not apply({table.clone(u)},3,50) and not apply({u},99,50) and not apply({u},1,101))
    r.fighting=true
    assert(not apply({u},3,nil))
    r.fighting=false
    u.ride={}
    assert(not apply({u},3,50))
    u.ride=nil
    assert(apply({u},3,nil))
    actorA.owned=false
    step(1)
    actorA.owned=true
    assert(apply({u},3,nil))
    table.remove(r.units,1)
    step(1)
    table.insert(r.units,1,u)
    assert(not r.equip and fake.writes==writes)
    assert(apply({u},3,nil))
    actorA.player=true
    step(1)
    actorA.player=nil
    assert(not r.equip and fake.writes==writes)
    assert(apply({u},3,nil))
    r.cleaning=true
    step(1)
    r.cleaning=false
    for _,name in {"VISE::_GIVE_ITEM_TO_PED","PED::_GET_PED_TOTAL_ARMOUR"} do
        missing=name
        assert(apply({u},4,100))
        step(1)
        assert(not r.equip and fake.writes==writes and u.armor==0 and u.weapon==pistol)
    end
    missing=nil
    refuse=true
    assert(apply({u},5,100))
    step(1)
    refuse=nil
    assert(not r.equip and u.weapon==pistol and u.armor==0)
    print("PASS rejects changed ownership, passengers, active battle, reset, absent natives and refused grants")

    -- A bad draw, empty reserve or partially accepted armor update must not
    -- turn an existing unit into a successful new loadout or erase its squad.
    for _,failure in {"draw","ammo","armor"} do
        badDraw=if failure=="draw" then L.guns[3].hash else nil
        skipAmmo=failure=="ammo"
        breakZone=if failure=="armor" then 2 else nil
        assert(apply({u},3,100))
        step(22)
        assert(not r.equip and not r.cleaning and #r.units==2)
        assert(u.weapon==pistol and u.ammo==42 and actorA.gun==pistol and actorA.ammo==120)
        assert(v.gun==3 and actorB.gun==v.weapon and u.armor==0)
        for _,value in actorA.levels do assert(value==0) end
    end
    breakZone=nil
    -- If a new weapon occupied the old slot, restoration needs a fresh grant.
    badDraw=L.guns[3].hash
    assert(apply({u},3,nil))
    step(1)
    actorA.bag[pistol]=nil
    step(18)
    assert(r.equip and actorA.waiting==pistol)
    grant(actorA)
    step(2)
    assert(not r.equip and actorA.gun==pistol and u.ammo==42)
    badDraw=nil
    local count=grants
    assert(apply({u},4,nil))
    step(35)
    assert(grants==count+1 and not r.equip and u.weapon==pistol and actorA.gun==pistol)
    actorA.waiting=nil
    assert(apply({u},6,nil))
    step(1)
    writes=fake.writes
    actorA.owned=false
    grant(actorA)
    step(2)
    assert(fake.writes==writes and not r.equip and u.weapon==pistol)
    actorA.owned=true

    -- The spawn path must verify its ordinary K17 first. The optional recipe
    -- then follows the same equipment queue as an edit of an existing unit.
    local collection="WEAPON::_GIVE_WEAPON_COLLECTION_TO_PED"
    actorNatives[collection]=function(sig,h,...)
        old[collection](sig,h,...)
        local a=actor(h)
        a.bag,a.levels={[pistol]=true},table.create(6,0)
    end
    local recipe={gun=5,armor=75}
    R.enqueue(r,2,{x=24,y=24,z=5,recipe=recipe})
    recipe.gun,recipe.armor=1,0
    for _=1,12 do R.tick(r,origin,0.1) end
    local w=assert(r.units[3],r.status)
    local actorC=actor(w.handle)
    assert(w.ready and w.weapon==pistol and R.busy(r) and actorC.waiting==L.guns[5].hash)
    grant(actorC)
    for _=1,3 do R.tick(r,origin,0.1) end
    assert(not R.busy(r) and w.gun==5 and w.armor==75 and actorC.ammo==300)
    assert(apply({w},4,nil))
    vise.native.resolve=resolve
    table.clear(actorNatives)
    for name,fn in old do actorNatives[name]=fn end
    R.reset(r)
    assert(not r.equip)
    for _=1,6 do R.tick(r,origin,0.1) end
    assert(not next(fake.actors) and not r.cleaning and not unexpected)
    print("PASS equipment timeout recovery, partial armor rollback, ownership loss during grant and spawn recipe reset")
end
