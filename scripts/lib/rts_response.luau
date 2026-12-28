-- Optional street encounters. Ambient handles are short-lived read-only
-- targets. Never give them orders or put them in the cleanup ledger.
local F=require("rts_factions")
local I=require("rts_infantry")
local Orders=require("rts_orders")
local R=require("rts_roster")
local call=vise.native.call
local Response={}
local radius=45

local function target(r,u,h,previous)
    if type(h)~="string" or #h~=16 or not vise.native.handle_valid(h) then return end
    for _,unit in r.units do if unit.handle==h then return end end
    if call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true
        or call("ENTITY::IS_ENTITY_A_PED","h->b",h)~=true
        or call("PED::IS_PED_A_PLAYER","h->b",h)~=false
        or call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)~=false
        or call("PED::IS_PED_HUMAN","h->b",h)~=true
        or call("ENTITY::IS_ENTITY_DEAD","h->b",h)~=false then return end
    local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    if type(model)~="string" or #model~=18 or model=="0x0000000000000000"
        or (previous and previous.model~=model) then return end
    local group=call("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",h)
    if not group or group==0x6F0783F5 or group==0x880E50D5 then return end -- Player or companion
    for _,own in r.groups do if own==group then return end end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    local d=(x-u.pos.x)^2+(y-u.pos.y)^2+(z-u.pos.z)^2
    local range=if u.advance then math.min(radius,(u.contact or I.pistolContact)+(if previous then 10 else 0)) else radius
    if not (d<=range^2) then return end
    if call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",u.handle,h,false,false)~=true then return end
    local police=call("PED::_IS_PED_A_COP","h->b",h)==true
    if police then r.rampage.police=r.now end
    return {handle=h,model=model,police=police,d=d}
end

local function nearest(r,u)
    local set=call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if not set or set<0 then return end
    local ok,best=pcall(function()
        local p=u.pos
        call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",p.x,p.y,p.z,radius,set,1)
        local n=call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)
        if not n or n<1 then return end
        -- Rotate through crowds. Limit per-frame LOS and ownership reads.
        local first=(u.streetOffset or 0)%n
        local found
        for i=0,math.min(6,n)-1 do
            local j=(first+i)%n
            u.streetOffset=j+1
            local item=call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",j,set)
            if not item or item=="0x0000000000000000" then continue end
            local h=call("MISC::_GET_ENTITY_FROM_ITEM","u64->h",item)
            local t=target(r,u,h)
            if t then
                if found then return if t.d<found.d then t else found end
                found=t
            end
        end
        return found
    end)
    call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    if not ok then error(best) end
    return best
end

local function scan(r,u)
    if not I.live(u) then return end
    if u.target and u.target.responder and F.alive(u.target) then return end
    local old=u.street
    if old then
        local current=target(r,u,old.handle,old)
        if current then
            if r.now>=old.retry then
                local state=I.fireCheck(u,r.now)
                old.retry=r.now+2.5
                if state~="busy" and state~="redraw" and (state=="quiet"
                    or call("PED::IS_PED_IN_COMBAT","h,h->b",u.handle,old.handle)==false) then
                    I.engage(u,old.handle,r.now)
                    old.retry=r.now+4
                    u.street=old
                end
            end
            return
        end
        I.hold(u)
    end
    if u.target and F.alive(u.target) and F.hostile(r,u,u.target.side)
        and (u.manual or I.distance2(u.pos,u.target.pos)<=radius^2) then return end
    local t=nearest(r,u)
    if not t or not I.live(u) then return end
    I.engage(u,t.handle,r.now)
    t.retry=r.now+3
    u.street,u.manual=t,nil
    if not u.lastStreetLog or t.police or r.now-u.lastStreetLog>=5 then
        u.lastStreetLog=r.now
        vise.log(string.format("[RTS Street] #%d engages %s at %.1fm",u.id,if t.police then "police" else "ambient",math.sqrt(t.d)))
    end
end

-- Allow a native police response first. No global law or wanted-level
-- writes. When needed, send at most two nonselectable tracked officers
-- after actually observing fire, never just for opening the editor.
local function dispatch(r,state,shooter)
    if state.native or #r.responders>=2 or not state.shotAt or not r.center or R.busy(r)
        or r.now<state.shotAt+5 or r.now<(state.tryAt or 0) or (state.tries or 0)>=12 then return end
    if state.police and state.police>=state.shotAt-1 then
        state.native=true
        vise.log("[RTS Street] Nearby police observed, no extra patrol")
        return
    end
    state.tryAt=r.now+0.28
    state.tries=(state.tries or 0)+1
    local a=math.pi*2*((state.tries-1)%6)/6
    local d=if state.tries>6 then 22 else 29
    local origin=state.origin or shooter.pos
    state.origin=origin
    local p={x=origin.x+d*math.sin(a),y=origin.y-d*math.cos(a),z=origin.z}
    if not I.loaded(r.center,p) then return end
    local floor=I.ground(p,3.2)
    if not floor then return end
    local b=buffer.create(16)
    if not call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",floor.x,floor.y,floor.z,true,b,12) then return end
    local q={x=buffer.readf32(b,0),y=buffer.readf32(b,4),z=buffer.readf32(b,8)}
    if not (I.distance2(q,floor)<=6^2 and math.abs(q.z-floor.z)<1.2) then return end
    if not I.destination(r.center,q,true) then return end
    if R.dispatch(r,q) then vise.log("[RTS Street] Tracked patrol requested") end
end

-- These orders are limited to owned patrols and explicitly opted-in
-- shooters. A policy change releases both ends of an active task.
local function patrol(r,state)
    local shooter
    for _,u in r.units do
        if u.rampage and u.reported and F.alive(u) and not u.ride and not u.vehicleWait then shooter=u break end
    end
    if shooter and state then dispatch(r,state,shooter) end
    for _,officer in r.responders do
        if not F.alive(officer) then continue end
        local suspect,d=nil,65^2
        for _,u in r.units do
            if not u.rampage or not u.reported or not F.alive(u) or u.ride or u.vehicleWait then continue end
            local range=I.distance2(u.pos,officer.pos)
            if range<d then suspect,d=u,range end
        end
        if not suspect then
            if officer.target and I.live(officer) then I.hold(officer) end
        elseif officer.target~=suspect and not officer.outSince and I.live(officer) and I.live(suspect) then
            I.attack(officer,suspect,r.now)
            vise.log(string.format("[RTS Street] Patrol #%d responding to #%d",officer.id,suspect.id))
        end
    end
    for _,u in r.units do
        if u.target and u.target.responder and (not u.rampage or not F.alive(u.target)
            or I.distance2(u.pos,u.target.pos)>65^2) and F.alive(u) and not u.ride and I.live(u) then I.hold(u) end
        if not u.rampage or u.discipline or (u.order and u.order.seek) or not F.alive(u) or Orders.paused(u) or u.move or u.advance or u.ride or u.vehicleWait or u.holstered or u.equipping or u.outSince
            or (u.target and F.alive(u.target)) then continue end
        for _,officer in r.responders do
            if F.alive(officer) and I.distance2(u.pos,officer.pos)<=radius^2 and I.live(officer) and I.live(u)
                and ((not u.inside and not u.holding)
                    or call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",u.handle,officer.handle,false,false)==true) then
                I.attack(u,officer,r.now)
                break
            end
        end
    end
end

function Response.tick(r)
    local state=r.rampage
    if not r.cleaning and not r.staging and r.now>=(r.patrolAt or 0) and (#r.responders>0 or (state and state.shotAt)) then
        r.patrolAt=r.now+0.45
        patrol(r,state)
    end
    if not state or r.cleaning or r.staging or r.now<state.next then return end
    local active=false
    for _=1,#r.units do
        state.cursor=state.cursor%#r.units+1
        local u=r.units[state.cursor]
        if not u.rampage or not F.alive(u) then continue end
        active=true
        if u.discipline or (u.order and u.order.seek) or Orders.paused(u) or u.ride or u.vehicleWait or (u.move and not u.advance) or u.holstered or u.outSince or u.equipping or r.now<(u.streetCheck or 0) then continue end
        state.next=r.now+0.045
        u.streetCheck=r.now+0.5
        local ok,err=pcall(scan,r,u)
        if not ok then
            u.streetCheck=r.now+4
            if u.street and I.live(u) then I.hold(u) end
            if not state.warned then
                state.warned=true
                vise.log("[RTS Street] Query unavailable "..tostring(err))
            end
        end
        return
    end
    state.next=r.now+0.05
    if not active then r.rampage=nil end
end

return Response
