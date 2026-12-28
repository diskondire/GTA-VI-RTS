-- Isolated single-player experiment for issue 1. No effect until an
-- explicit chord on an empty RTS field at home. Never freeze, disable
-- collision, alter gravity, change NPC policy, claim an entity or touch a save.
local I=require("rts_infantry")
local Scout=require("rts_scout")
local R=require("rts_roster")
local call=vise.native.call
local Trial={}
local active
local function log(s) vise.log("[RTS Trial] "..s) end
local function vec(x,y,z)
    assert(type(x)=="number" and type(y)=="number" and type(z)=="number"
        and math.abs(x)<100000 and math.abs(y)<100000 and math.abs(z)<10000,"invalid coordinate")
    return {x=x,y=y,z=z}
end
local function dist(a,b) return math.sqrt(I.distance2(a,b)+(a.z-b.z)^2) end
local function position(h) return vec(call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)) end
local function velocity(h) return vec(call("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",h,-1)) end
local function alpha(h) return call("ENTITY::GET_ENTITY_ALPHA","h->i32",h) end
local function damageable(h) return call("ENTITY::GET_ENTITY_CAN_BE_DAMAGED","h->b",h) end
local function yaw(h) return call("ENTITY::GET_ENTITY_HEADING","h->f32",h) end
local function loaded(p)
    return call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",p.x,p.y,p.z)==true
end
local function present(t)
    local h=t.ped
    return type(h)=="string" and #h==16 and vise.native.handle_valid(h)==true
        and call("PLAYER::PLAYER_PED_ID","->h")==h
        and call("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true
        and call("ENTITY::IS_ENTITY_A_PED","h->b",h)==true
        and call("PED::IS_PED_A_PLAYER","h->b",h)==true
        and call("ENTITY::GET_ENTITY_MODEL","h->u64",h)==t.model
end
local function fit(t)
    local h=t.ped
    return call("ENTITY::IS_ENTITY_DEAD","h->b",h)==false
        and call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",h,true,false,false)==false
        and call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==false
        and call("ENTITY::IS_ENTITY_ATTACHED","h->b",h)==false
        and call("ENTITY::GET_ENTITY_COLLISION_DISABLED","h->b",h)==false
        and call("PED::IS_PED_RAGDOLL","h->b",h)==false
        and call("PLAYER::GET_PLAYER_WANTED_LEVEL","h->i32",h)==0
        and call("ENTITY::GET_ENTITY_HEALTH","h->i32",h)==t.hp
        and call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b")==false
        and call("STREAMING::IS_LOAD_SCENE_ACTIVE","->b")==false
end
local function homeLoaded(t)
    local h=t.ped
    return loaded(t.home) and call("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY","h->b",h)==true
        and call("ENTITY::IS_ENTITY_WAITING_FOR_WORLD_COLLISION","h->b",h)==false
        and call("ENTITY::_IS_ENTITY_FROZEN","h->b",h)==false
        and call("PED::IS_PED_ON_FOOT","h->b",h)==true
        and call("PED::IS_PED_FALLING","h->b",h)==false
end
local zero={x=0,y=0,z=0}
local function speed(h,p)
    call("ENTITY::SET_ENTITY_VELOCITY","h,v3->",h,p.x,p.y,p.z)
end
local function warp(t,p)
    local h=t.ped
    assert(present(t),"identity changed before movement")
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",h,p.x,p.y,p.z,false,false,false,0.0)
    speed(h,zero)
end
local function protect(t)
    local h=t.ped
    if t.damage then
        t.wroteDamage=true
        call("ENTITY::SET_ENTITY_CAN_BE_DAMAGED","h,b->",h,false)
    end
    if t.alpha~=0 then
        t.wroteAlpha=true
        call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,0,false)
    end
end
local function protected(t)
    return alpha(t.ped)==0 and damageable(t.ped)==false
end
local function snapshot(s,mode)
    local h=s.ped
    local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    assert(type(model)=="string" and #model==18 and model~="0x0000000000000000","unknown model")
    local t={ped=h,model=model,mode=mode,age=0,samples=0,maxDelta=0}
    assert(present(t),"not current player")
    t.home,t.vel,t.yaw=position(h),velocity(h),yaw(h)
    t.hp,t.alpha,t.damage=call("ENTITY::GET_ENTITY_HEALTH","h->i32",h),alpha(h),damageable(h)
    assert(type(t.hp)=="number" and t.hp>0 and type(t.yaw)=="number" and math.abs(t.yaw)<7
        and type(t.damage)=="boolean" and t.alpha==255
        and call("ENTITY::IS_ENTITY_VISIBLE","h->b",h)==true,"incomplete snapshot")
    assert(fit(t) and homeLoaded(t) and dist(t.vel,zero)<0.05
        and call("STREAMING::_IS_FOCUS_SET","->b")==false,"need still, healthy player on loaded ground")
    local floor,why=I.ground(t.home,1.8)
    assert(floor,why or "home ground")
    t.offset=t.home.z-floor.z
    assert(t.offset>=-0.1 and t.offset<=1.45,"unknown foot height")
    t.floor=floor
    return t
end

function Trial.busy() return active~=nil end
-- Only the measured terminal camera, with a short swept move after B.
local view=vec(-2320.1228,-809.1678,11.3626)
local pitch,heading=-0.031637,2.825185
local function clearField(s,r)
    return not (r.cleaning or R.busy(r) or r.fighting or #r.units>0 or #r.vehicles>0 or #r.responders>0
        or s.layout or s.edit or s.map or s.popup or s.menu or s.help or s.typing or s.debug or s.spawn
        or s.pointOrder or s.button or s.dragU or s.awaitGround)
end
function Trial.arm(s,r)
    if active or not clearField(s,r) or s.ownsFocus or s.origin or s.scout then
        log("Refused, need idle home view") return
    end
    local ok,t=pcall(snapshot,s,"B")
    if not ok then log("Refused "..tostring(t)) return end
    active=t
    s.hide=true
    protect(t)
    log("Check airport protection")
end
-- Sample the terminal independently of the roster. Never task an ambient
-- ped. Report the same 45 m sphere for A and B, including seated scenarios.
local function population(set,room)
    call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",view.x,view.y,view.z,45,set,1)
    local total=call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)
    local seen={}
    local live,inside,outside,riders,other,skipped=0,0,0,0,0,0
    for i=0,math.min(64,total)-1 do
        local item=call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",i,set)
        local h=item and item~="0x0000000000000000" and call("MISC::_GET_ENTITY_FROM_ITEM","u64->h",item)
        if not h or seen[h] or not vise.native.handle_valid(h)
            or call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true or call("ENTITY::IS_ENTITY_A_PED","h->b",h)~=true then
            skipped+=1 continue
        end
        seen[h]=true
        if call("PED::IS_PED_A_PLAYER","h->b",h)~=false or call("PED::IS_PED_HUMAN","h->b",h)~=true
            or call("ENTITY::IS_ENTITY_DEAD","h->b",h)~=false then continue end
        live+=1
        local id=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",h)
        if call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",h,false,false,false) then riders+=1
        elseif room>0 and id==room then inside+=1
        elseif id==0 then outside+=1
        else other+=1 end
    end
    return string.format("items %d live %d same %d exterior %d rider %d other %d skipped %d",
        total,live,inside,outside,riders,other,skipped+math.max(0,total-64))
end
local function observe(t,phase)
    if t.observe and t.age<t.observe and t.phase==phase then return end
    t.observe,t.phase=t.age+2,phase
    local id=call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",view.x,view.y,view.z)
    local col=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",view.x,view.y,view.z)
    local room=if col>0 and call("INTERIOR::IS_VALID_INTERIOR","i32->b",col) then col else id
    local ready=room>0 and call("INTERIOR::IS_VALID_INTERIOR","i32->b",room)
        and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)
    local player=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",t.ped)
    local set=call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if not set or set<0 then log("No itemset") return end
    local ok,result=pcall(population,set,room)
    call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    log(string.format("%s room %d/%d sampled %d ready %s player %d %s",phase,id,col,room,tostring(ready),player,
        if ok then result else "count unavailable"))
end
local function look(s,p)
    call("CAMERA::SET_CAM_ROT","i32,v3,i32,b->",s.cam,pitch,0,heading,2,false)
    call("CAMERA::SET_CAM_COORD","i32,v3,b->",s.cam,p.x,p.y,p.z,false)
end
local function clear(t,q)
    -- At the first entry the entire area must be empty. Once our own ped
    -- occupies it the all-entity capsule excludes only that exact player.
    return loaded(q) and (t.moved or not I.near(q,1,2)) and not I.near(q,2,4)
end
local function clearance(t,q)
    if not t.check then
        if not clear(t,q) then
            error(string.format("occupied camera: collision %s ped %s car %s",tostring(loaded(q)),
                tostring(I.near(q,1,2)),tostring(I.near(q,2,4))))
        end
        local id=call("SHAPETEST::START_SHAPE_TEST_CAPSULE","v3,v3,f32,i32,h,i32->i32",
            q.x,q.y,q.z-0.74,q.x,q.y,q.z+0.80,0.43,-1,t.ped,4)
        assert(type(id)=="number" and id~=0 and id~=-1,"clearance refused")
        t.check={id=id,expires=t.age+0.75}
        return false
    end
    local hit=buffer.create(16)
    buffer.fill(hit,0,255)
    local status=call("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",
        t.check.id,hit,buffer.create(16),buffer.create(16),buffer.create(16),false)
    if status==1 and t.age<t.check.expires then return false end
    assert(status==2 and buffer.readi32(hit,0)==0 and clear(t,q),"camera capsule status "..tostring(status).." hit "..tostring(buffer.readi32(hit,0)))
    t.check=nil
    return true
end
function Trial.cancel(reason,ownsFocus)
    local t=active
    if t and ownsFocus then t.remote=true end
    if t and not t.returning then
        t.returning,t.elapsed,t.confirmed=true,0,0
        log("Returning "..t.mode.." "..reason)
    end
end
local function undoFlags(t)
    local h=t.ped
    if t.wroteAlpha and alpha(h)~=t.alpha then
        call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,t.alpha,false)
    end
    if t.wroteDamage and damageable(h)~=t.damage then
        call("ENTITY::SET_ENTITY_CAN_BE_DAMAGED","h,b->",h,t.damage)
    end
end
local function recover(t,dt,final)
    local h,p=t.ped,t.home
    t.elapsed+=dt
    assert(present(t),"awaiting original player")
    -- The editor can stream home out before we find a usable player
    -- position. Return our own focus even if there was no displacement.
    if (t.moved or t.remote) and not t.back then
        if not t.request or t.elapsed>=t.request then
            call("STREAMING::SET_FOCUS_POS_AND_VEL","v3,v3->",p.x,p.y,p.z,0,0,0)
            call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",p.x,p.y,p.z)
            t.request=t.elapsed+0.20
        end
        if not final and (not loaded(p) or not I.ground(t.floor,0.5)) then
            if t.at and t.mode=="B" and dist(position(h),t.at)<1.4 then warp(t,t.at) end
            return
        end
        if t.moved then
            warp(t,p)
            call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,t.yaw)
        end
        t.back=true
        t.settle=t.elapsed+0.30
    end
    if t.moved and not final then
        if not homeLoaded(t) or not I.ground(t.floor,0.5) or dist(position(h),p)>0.12 then
            warp(t,p)
            t.speedRestored,t.confirmed=nil,0
            return
        end
        if t.elapsed<t.settle then return end
        if math.abs(math.sin((yaw(h)-t.yaw)/2))>0.01 then
            call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,t.yaw)
        end
    end
    if t.moved and not t.speedRestored then speed(h,t.vel) t.speedRestored=true end
    undoFlags(t)
    local err=dist(position(h),p)
    local verified=alpha(h)==t.alpha and damageable(h)==t.damage and call("ENTITY::IS_ENTITY_VISIBLE","h->b",h)==true
        and err<=0.12 and math.abs(math.sin((yaw(h)-t.yaw)/2))<0.012 and dist(velocity(h),t.vel)<0.12
        and call("ENTITY::GET_ENTITY_COLLISION_DISABLED","h->b",h)==false and homeLoaded(t)
    t.confirmed=if verified then t.confirmed+1 else 0
    if t.confirmed>=3 or (final and verified) then
        log(string.format("Restored %s after %.2fs error %.3fm alpha %d damage %s HP %d collision on",
            t.mode,t.elapsed,err,t.alpha,tostring(t.damage),t.hp))
        if not fit(t) then log("Player condition differs at return, no health or wanted writes") end
        active=nil
    end
end
function Trial.tick(s,r,dt)
    local t=active
    if not t then return end
    dt=math.clamp(dt,0,0.1)
    if s and s.ownsFocus then t.remote=true end
    if t.returning then recover(t,dt,false) return end
    t.age+=dt
    assert(s and s.ped==t.ped and present(t) and clearField(s,r),"identity or field changed")
    assert(t.age<45 and fit(t),"unsafe player or timeout")
    if t.age<0.2 then return end
    local h=t.ped
    if not t.checked then
        assert(protected(t),"cannot protect")
        undoFlags(t)
        t.checked=t.age
        return
    end
    if not t.launched then
        if t.age<t.checked+0.2 then return end
        assert(homeLoaded(t) and alpha(h)==t.alpha and damageable(h)==t.damage
            and dist(position(h),t.home)<0.10,"failed local round trip")
        protect(t)
        t.launched=t.age
        return
    end
    assert(protected(t),"lost alpha or protection")
    -- Use normal free-camera focus. The comparison changes only the real
    -- player location. Do not unpin interiors or alter collision flags.
    if not t.remote then
        s.east,s.north=view.x-s.x,view.y-s.y
        s.focusZ,s.surfaceZ,s.streamAt=view.z,view.z,0
        look(s,view)
    end
    local target=t.at or view
    Scout.track(s,dt,target.x,target.y,target.z)
    t.remote=s.ownsFocus
    assert(t.remote,"focus unavailable")
    local eye=vec(call("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3"))
    if not t.at then
        if not t.baseline then
            assert(t.age-t.launched<8,"no terminal collision or camera")
            if dist(eye,view)>0.03 or not loaded(view) then return end
            t.baseline=t.age
            log("A airport settled, player at home")
        end
        assert(dist(eye,view)<0.03 and dist(position(h),t.home)<0.20,"baseline moved")
        observe(t,"A")
        if t.age-t.baseline<10 then return end
        if not clearance(t,view) then return end
        t.moved,t.at,t.placed,t.nextRead,t.step=true,view,t.age,t.age,0
        warp(t,view)
        assert(dist(position(h),view)<0.12,"placement readback")
        log("B airport player at eye")
    end
    local elapsed=t.age-t.placed
    observe(t,"B")
    assert(dist(eye,t.at)<0.12 and dist(position(h),t.at)<1.4,"camera or player displaced")
    assert(loaded(t.at),"eye collision lost")
    if elapsed>=0.45 then
        assert(call("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY","h->b",h)==true
            and call("ENTITY::IS_ENTITY_WAITING_FOR_WORLD_COLLISION","h->b",h)==false
            and call("ENTITY::_IS_ENTITY_FROZEN","h->b",h)==false,"player collision lost")
    end
    local delta=dist(position(h),eye)
    t.samples+=1
    t.maxDelta=math.max(t.maxDelta,delta)
    if t.age>=t.nextRead then
        t.nextRead=t.age+1
        log(string.format("B %.2fs eye delta %.3fm alpha %d damage %s",elapsed,delta,alpha(h),tostring(damageable(h))))
    end
    if elapsed>=12 and t.step<20 and elapsed>=12+t.step*0.12 then
        local offset=0.04*math.min(t.step+1,19-t.step)
        local q=vec(view.x+offset,view.y,view.z)
        if clearance(t,q) then
            t.at,t.step=q,t.step+1
            look(s,q)
        end
    end
    if dist(position(h),t.at)>0.003 then warp(t,t.at) else speed(h,zero) end
    if elapsed>=17 and t.step==20 then
        log(string.format("Completed airport hold and 20 checked steps, %d reads, max eye delta %.3fm",t.samples,t.maxDelta))
        return true
    end
end
function Trial.error(err)
    local t=active
    if not t then log(tostring(err)) return end
    if not t.warn or t.elapsed and t.elapsed>=t.warn then
        log("Guard "..tostring(err))
        t.warn=(t.elapsed or 0)+2
    end
    Trial.cancel("guard")
end
function Trial.unload()
    if active then
        Trial.cancel("unload")
        local ok,err=pcall(recover,active,0,true)
        if not ok or active then log("Unconfirmed recovery at unload "..tostring(err)) end
    end
end
return Trial
