-- Deliberately exclude every ambient handle from the normal actor mock.
-- Only these read-only handlers may see it. All entity writes still trap.
do
    local R,B,I=require("rts_roster"),require("rts_battle"),require("rts_infantry")
    local orig=table.clone(actorNatives)
    local r=R.new()
    r.automatic=true
    local home={x=10,y=20,z=5}
    local function step(n)
        for _=1,n do
            R.tick(r,home,0.1)
            B.tick(r,nil,false)
            assert(not unexpected and fake.sets==0)
        end
    end
    for i=1,2 do R.enqueue(r,1,{x=10+3*i,y=20,z=5}) step(12) end
    local u,v=r.units[1],r.units[2]
    local h="street-ped-00001"
    local civilian={x=19,model="0x00000000AABBCCDD",group=101}
    local visible,queries,engaged=true,0,0
    local function read(name,sig,value)
        local old=orig[name]
        api(name,sig,function(handle,...)
            if handle==h then return value() end
            return old(sig,handle,...)
        end)
    end
    read("ENTITY::DOES_ENTITY_EXIST","h->b",function() return not civilian.gone end)
    read("ENTITY::IS_ENTITY_A_PED","h->b",function() return true end)
    read("PED::IS_PED_A_PLAYER","h->b",function() return civilian.player==true end)
    read("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",function() return civilian.mission==true end)
    read("PED::IS_PED_HUMAN","h->b",function() return not civilian.animal end)
    read("ENTITY::IS_ENTITY_DEAD","h->b",function() return civilian.dead==true end)
    read("ENTITY::GET_ENTITY_MODEL","h->u64",function() return civilian.model end)
    read("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",function() return civilian.group end)
    read("ENTITY::GET_ENTITY_COORDS","h,b->v3",function() return civilian.x,22,5 end)
    read("PED::_IS_PED_A_COP","h->b",function() return civilian.police==true end)
    api("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",function(a,b)
        assert(a==u.handle and b==h)
        return visible
    end)
    api("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",function(x,y,z,range,set,kind)
        assert(kind==1 and range==45 and set==71)
        queries+=1
        fake.near=3
        return 3
    end)
    api("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",function(i)
        if civilian.badRead then error("unreadable item") end
        return "0x000000000000000"..(i+1)
    end)
    api("MISC::_GET_ENTITY_FROM_ITEM","u64->h",function(id)
        return ({u.handle,v.handle,h})[tonumber(id:sub(-1))]
    end)
    setter("TASK::TASK_COMBAT_PED","h,h,u32,i32,i32,i32->",function(a,b)
        assert(a==actor(u.handle) and b==h and not civilian.mission and not civilian.player and visible)
        a.target,a.order=b,"attack"
        engaged+=1
    end)
    step(10)
    assert(I.firePolicy(r,{u},true))
    step(6)
    assert(queries==0 and not r.rampage)
    assert(I.firePolicy(r,{u},true,true))
    for _,k in {"player","mission","animal","dead","gone"} do
        civilian[k]=true step(7) civilian[k]=nil
        assert(engaged==0 and not v.rampage)
    end
    for _,k in {301,305,0x880E50D5,0x6F0783F5} do
        civilian.group=k step(6) assert(engaged==0)
    end
    civilian.group=101
    civilian.x=90 step(8)
    civilian.x=19 visible=false step(9)
    assert(queries>0 and queries<19 and engaged==0)
    visible=true step(9)
    assert(engaged==1 and u.street and not u.target and not v.street and not r.fighting)
    civilian.mission=true step(8)
    assert(not u.street and actor(u.handle).order=="hold")
    civilian.mission=nil civilian.police=true step(9)
    assert(r.rampage.police and u.street.police and engaged==2)
    B.point(r,home,{x=24,y=21,z=5,squad={u}})
    step(6) assert(u.move and not u.street and engaged==2)
    I.hold(u)
    step(6) assert(engaged==3)
    civilian.x=57 -- within the ambient scan, beyond K17 Attack Move range
    B.point(r,home,{x=24,y=21,z=5,squad={u},attackMove=true})
    local slot=u.move.point
    step(9) assert(u.move and u.advance and not u.street)
    civilian.x=19
    step(9) assert(u.street and u.advance and not u.move and engaged==4)
    visible=false step(12)
    assert(u.move and u.move.point==slot and u.advance and not u.street)
    I.hold(u) u.advance=nil visible=true
    print("PASS only attack move interrupts a solo Rampage route for a visible contact then resumes the slot")
    assert(I.firePolicy(r,{u},false)) step(6)
    assert(not r.rampage and not u.street and not u.freeFire and u.group==301)
    civilian.badRead=true
    assert(I.firePolicy(r,{u},true,true)) step(6)
    assert(r.rampage.warned and not u.street and fake.sets==0)
    R.reset(r) step(6)
    assert(not r.cleaning and not r.rampage and not next(fake.actors))
    actorNatives=orig
    print("PASS Rampage opt-in, human and mission guards, teammate safety, police, lost targets, manual moves and cleanup")
    -- Native officers suppress the fallback. A confirmed shot is required
    -- for the independent, nonselectable two-officer response.
    r=R.new()
    r.automatic=true
    R.enqueue(r,1,{x=15,y=25,z=5}) step(12)
    u=r.units[1]
    fake.ground,fake.loaded=5,true
    assert(I.firePolicy(r,{u},true,true))
    step(65) assert(#r.responders==0)
    r.rampage.shotAt,r.rampage.police,u.reported=r.now,r.now,true
    step(60) assert(r.rampage.native and #r.responders==0)
    r.rampage.native,r.rampage.police=nil,nil
    local originalTask=actorNatives["TASK::TASK_COMBAT_PED"]
    setter("TASK::TASK_COMBAT_PED","h,h,u32,i32,i32,i32->",function(a,b)
        local enemy=actor(b)
        assert(a.owned and enemy.owned and (a.group==309 and enemy.group==310 or a.group==310 and enemy.group==309))
        a.target,a.order=b,"attack"
    end)
    fake.drift=4
    step(20)
    assert(not r.cleaning and #r.units==1 and #r.responders==0)
    fake.drift=nil
    step(80)
    assert(fake.relations[309310]==5 and fake.relations[310309]==5 and fake.relations[309301]==3)
    assert(#r.responders==2 and u.target.responder and #r.units==1 and not r.fighting)
    B.roster(r,1)
    assert(#B.squad(r)==1 and not r.responders[1].selected)
    for _,p in r.responders do assert(p.group==309 and p.role==2 and p.target==u) end
    assert(I.firePolicy(r,{u},false)) step(10)
    for _,p in r.responders do assert(not p.target) end
    assert(not r.rampage and not u.target)
    R.reset(r) step(7)
    assert(not r.cleaning and not next(fake.actors) and not next(fake.groups) and #r.responders==0)
    actorNatives["TASK::TASK_COMBAT_PED"]=originalTask
    fake.ground,fake.loaded=nil,nil
    print("PASS verified-shot patrol trigger, native police suppression, dedicated roster, disengagement and reset")
end
