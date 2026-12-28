-- Read-only entrance discovery. A door is never unlocked, moved or claimed.
-- Only the normal infantry task moves a unit across the threshold.
local Factions=require("rts_factions")
local I=require("rts_infantry")
local Orders=require("rts_orders")
local call=vise.native.call
local Entry={}
local zero="0x0000000000000000"

local function release(scan)
    if scan and scan.set then
        call("ITEMSETS::DESTROY_ITEMSET","i32->",scan.set)
        scan.set=nil
    end
end

function Entry.clear(r)
    local scan=r.search
    if scan and scan.pin then
        call("INTERIOR::UNPIN_INTERIOR","i32->",scan.pin)
        scan.pin=nil
    end
    r.search,r.door=nil,nil
    release(scan)
end

-- Use the roster's cached state here. Entry.order verifies live ownership
-- before issuing a task. Keep the original threshold while crossing or inside.
local function selectedRoom(r,s)
    local x,y,z=s.x+s.east,s.y+s.north,(s.roomView and s.focusZ) or s.surfaceZ or s.focusZ or s.z
    local floor,nearest=z,43^2
    local selected,room,id=false,nil,nil
    for _,u in r.units do
        if not u.selected or not u.ready or not u.pos or u.dead or u.gone or u.ride then continue end
        selected=true
        -- Travel and free flight can settle onto a roof. Use a nearby
        -- selected soldier's level for the scan, retaining the strict
        -- door-height test so upper floors are not accepted as entrances.
        local distance=(u.pos.x-x)^2+(u.pos.y-y)^2
        if distance<nearest and math.abs(u.pos.z-z)<=12 then
            nearest,floor=distance,u.pos.z
        end
        local crossing=u.move and u.move.entry
        local interior=if crossing then crossing.door.room else u.inside
        if interior then
            local door=if crossing then crossing.door.id else u.insideDoorId
            if room and (room~=interior or (id and door and id~=door)) then return false end
            room,id=interior,door or id
        end
    end
    return selected,room,id,floor
end

function Entry.find(r,s,note,view,order)
    Entry.clear(r)
    local x,y=s.x+s.east,s.y+s.north
    local areas={{x,y,8},{x,y,16}}
    -- Searches return at most 256 props. Use overlapping local cells and
    -- stagger reads. Only a manual request searches the wider cells.
    if not view then
        for _,p in {{20,20},{-20,20},{20,-20},{-20,-20},{0,25},{0,-25},{25,0},{-25,0}} do
            table.insert(areas,{x+p[1],y+p[2],16})
        end
        note(r,"Looking for an unlocked door")
    end
    -- A Garrison click may outlive its selection. Keep the original
    -- members and camera point, never a row index or the next selection.
    local _,room,id,floor=selectedRoom(r,s)
    r.search={areas=areas,seen={},x=x,y=y,z=(view and view.z) or floor or s.focusZ or s.z,
        auto=view~=nil,order=order,room=room,id=id}
end

function Entry.survey(r,s)
    if r.search and not r.search.auto then return end
    local selected,room,id,z
    if not (s.map or s.debug or s.hide or s.tracking or s.scout or s.spawn or s.layout or s.edit or s.typing
        or r.cleaning or Factions.locked(r)) then
        selected,room,id,z=selectedRoom(r,s)
    end
    local d=r.door
    if not selected then
        if r.search or (d and d.auto) then Entry.clear(r) end
        r.survey=nil
        return
    end
    local x,y=s.x+s.east,s.y+s.north
    if d then
        local distance=(d.x-x)^2+(d.y-y)^2
        if not d.auto then
            -- Honor a manual result until the camera leaves its search area.
            if s.focusDoor or (distance<=43^2 and math.abs(d.z-z)<3.5) then return end
            r.survey=nil
        elseif room==d.room and (not id or id==d.id)
            and distance<=16^2 and math.abs(d.z-z)<3.5 then return end
    end
    local v=r.survey
    -- Wait out small pans while settling. After a scan, including a miss,
    -- require a different view or room before allocating another item set.
    local radius=if v and v.done then 4 else 0.4
    if not v or room~=v.room or id~=v.id or (x-v.x)^2+(y-v.y)^2>radius^2
        or math.abs(z-v.z)>math.min(radius,1.5) then
        if r.search or d then Entry.clear(r) end
        r.survey={x=x,y=y,z=z,room=room,id=id,at=s.age+0.4}
    elseif not v.done and s.age>=v.at then
        v.done=true
        Entry.find(r,s,nil,v)
    end
end

local function allowed(h)
    return vise.native.handle_valid(h) and call("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true
        and call("ENTITY::IS_ENTITY_AN_OBJECT","h->b",h)==true
        and call("OBJECT::_IS_PROP_A_DOOR","h->b",h)==true
end

-- Verified walking approaches on 1.0.2.1. These are hints for streamed
-- rooms whose prop was omitted by the object query. They never authorize
-- opening, overriding or assuming the state of a door. The AI still has
-- to walk in, and Entry.check still requires a real room crossing.
local approaches={
    {x=-5280.29,y=3580.24,z=64.18,nx=0.18,ny=0.98,room=525825,id="station"},
    {x=-5339.18,y=3509.02,z=65.81,nx=-0.48,ny=0.88,room=339201,id="office"},
}
local function doorAt(h,origin)
    if not allowed(h) then return end
    origin.doors=(origin.doors or 0)+1
    local id=call("OBJECT::_GET_DOOR_FROM_ENTITY","h->u64",h)
    if not id or id==zero then return end
    local portal
    if origin.id and origin.id~=id then
        -- An overhead approach may resolve before the real doors stream.
        -- Match only the same physical threshold and retain the native ID
        -- separately for identity and lock checks on every subsequent order.
        for _,d in approaches do
            if d.id==origin.id and d.room==origin.room then portal=d break end
        end
        if not portal then return end
    end
    if call("OBJECT::_IS_LOCKED_DOOR","u64->b",id)~=false then
        origin.locked=(origin.locked or 0)+1
        return
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if portal and ((portal.x-x)^2+(portal.y-y)^2>2.3^2 or math.abs(portal.z-z)>1.45) then return end
    local radius=if origin.auto then 16 else 43
    if not ((x-origin.x)^2+(y-origin.y)^2<=radius^2 and math.abs(z-origin.z)<3.5) then return end
    origin.nearby=(origin.nearby or 0)+1
    local heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",h)
    local nx,ny=-math.sin(heading),math.cos(heading)
    local a=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x+nx*2,y+ny*2,z+1)
    local b=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x-nx*2,y-ny*2,z+1)
    -- A door between two rooms is a poor destination for a street
    -- approach. Ctrl+G can still inspect it. Keep known exits accessible.
    if (origin.auto or origin.order) and not origin.room and (a>0)==(b>0) then
        origin.ambiguous=(origin.ambiguous or 0)+1
        return
    end
    if b>0 and a<=0 then nx,ny=-nx,-ny end
    local room=if a>0 then a elseif b>0 then b else call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z+1)
    if origin.room and origin.room~=room then return end
    if not (room>0 and call("INTERIOR::IS_VALID_INTERIOR","i32->b",room)
        and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)) then return end
    if portal and (a>0)==(b>0) then return end
    return {x=x,y=y,z=z,nx=nx,ny=ny,handle=h,id=if portal then portal.id else id,
        propId=id,room=room,both=(a>0)==(b>0),auto=origin.auto}
end

-- With a high camera the room can be known before the props are
-- streamed. Only an explicit Garrison order can warm a nearby interior.
-- Stagger the samples, request collision once and repeat the inner scan.
local samples={{0,0},{0,4},{0,-4},{4,0},{-4,0},{-4,9},{4,9},{-4,-9},{4,-9},
    {9,4},{9,-4},{-9,4},{-9,-4},{0,14},{0,-14},{14,0},{-14,0}}
local function prepareRoom(scan,now)
    if scan.retryAt then
        if now<scan.retryAt then return end
        scan.retryAt,scan.probe=nil,nil
        scan.seen={}
        table.insert(scan.areas,1,{scan.x,scan.y,16})
        return
    end
    local p=samples[scan.probe]
    if not p then scan.probe=nil return end
    scan.probe+=1
    local x,y,z=scan.x+p[1],scan.y+p[2],scan.z+0.3
    local room=call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z)
    if room<=0 then room=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x,y,z) end
    if room<=0 or not call("INTERIOR::IS_VALID_INTERIOR","i32->b",room)
        or (scan.room and scan.room~=room) then return end
    local loaded=call("INTERIOR::IS_INTERIOR_READY","i32->b",room)
    call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",x,y,z)
    if loaded==false then
        call("INTERIOR::PIN_INTERIOR_IN_MEMORY","i32->",room)
        scan.pin=room
    end
    scan.retryAt=now+(if loaded then 0.45 else 1.1)
    vise.log(string.format("[RTS Entry] Stream interior %d ready=%s at %.1f %.1f",room,tostring(loaded),x,y))
end

local function matchesRoom(d)
    return call("INTERIOR::IS_VALID_INTERIOR","i32->b",d.room)==true
        and call("INTERIOR::IS_INTERIOR_READY","i32->b",d.room)==true
        and call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",d.x+d.nx*2,d.y+d.ny*2,d.z+1)==d.room
        and call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",d.x-d.nx*2,d.y-d.ny*2,d.z+1)==0
end

local function approach(scan,now)
    if scan.doors or not (scan.auto or scan.order) then return end
    for _,d in approaches do
        if I.distance2(d,scan)<=16^2 and math.abs(scan.z-d.z)<3.5
            and (not scan.room or scan.room==d.room) and (not scan.id or scan.id==d.id) and matchesRoom(d) then
            local hint=table.clone(d)
            hint.auto,hint.checked=scan.auto,now
            return hint
        end
    end
end

local function sweep(scan,origin,now)
    if scan.probe then return prepareRoom(scan,now) end
    if not scan.set then
        local a=table.remove(scan.areas,1)
        if not a then return true end
        local set=call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
        assert(set and set>=0,"Door query unavailable")
        scan.set=set
        call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",a[1],a[2],origin.z,a[3],set,3)
        scan.n=math.min(256,call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set))
        scan.i=0
    end
    for _=1,8 do
        if scan.i>=scan.n then
            release(scan)
            if scan.order and not scan.best and not scan.checked and #scan.areas==8 and not scan.locked then
                scan.checked,scan.probe=true,1
                return
            end
            if not scan.posts and not scan.best and (#scan.areas==8 or scan.auto and #scan.areas==0) then
                scan.best=approach(scan,now)
            end
            -- Beyond the central cell the first direction searched might
            -- not contain the closest door. Compare all outer candidates.
            return #scan.areas==0 or (scan.best and (not scan.order or I.distance2(scan.best,scan)<=16^2))
        end
        local item=call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->u64",scan.i,scan.set)
        scan.i+=1
        if not item or item==zero then continue end
        local h=call("MISC::_GET_ENTITY_FROM_ITEM","u64->h",item)
        if not h or scan.seen[h] then continue end
        scan.seen[h]=true
        local door=doorAt(h,origin)
        if door and (not scan.best or I.distance2(door,scan)<I.distance2(scan.best,scan)) then
            scan.best=door
        end
    end
end

function Entry.tick(r,s,note)
    local scan=r.search
    if not scan then return end
    if scan.order then
        local selected=0
        for _,u in r.units do if u.selected and Factions.alive(u) then selected+=1 end end
        local valid=selected==#scan.order and not r.cleaning
        for _,u in scan.order do
            if not u.selected or not Factions.alive(u) or not table.find(r.units,u) then valid=false break end
        end
        if not valid then
            Entry.clear(r)
            note(r,"Selection changed")
            return
        end
    end
    local ok,done=pcall(sweep,scan,scan,r.now)
    if not ok or done then
        Entry.clear(r)
        if not ok then
            vise.log("[RTS Entry] "..tostring(done))
            if not scan.auto then note(r,"Door search unavailable") end
        elseif scan.auto then
            r.door=scan.best
            if r.survey then
                r.survey.reason=if scan.best then nil elseif scan.locked then "Door locked"
                    elseif scan.ambiguous then "No street entrance" elseif scan.nearby then "Room unavailable" else nil
            end
        elseif scan.best and scan.order then
            r.door=scan.best
            Entry.order(r,s,scan.order,note)
        elseif scan.best then
            local d=scan.best
            r.door,s.focusDoor=d,d
            vise.log(string.format("[RTS Entry] %.2f %.2f %.2f interior %d normal %.2f %.2f ambiguous=%s",
                d.x,d.y,d.z,d.room,d.nx,d.ny,tostring(d.both)))
            note(r,"Select troops and press Ctrl+G")
        else
            vise.log(string.format("[RTS Entry] Miss %.1f %.1f %.1f doors %d locked %d nearby %d",
                scan.x,scan.y,scan.z,scan.doors or 0,scan.locked or 0,scan.nearby or 0))
            note(r,if scan.locked then "No unlocked door nearby" elseif scan.ambiguous then "No street entrance"
                elseif scan.nearby then "Room unavailable" else "No unlocked door nearby")
        end
    end
end

local function depth(m,p)
    return (p.x-m.door.x)*m.nx+(p.y-m.door.y)*m.ny
end

local function insideTarget(m)
    local door=m.door
    local reach=3.1+math.min(3,m.rank)*1.35
    local q={x=door.x+m.nx*reach-m.ny*m.lane,y=door.y+m.ny*reach+m.nx*m.lane,z=door.z}
    -- Only spread deeper where the collision query confirms this interior.
    if m.rank>0 and call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",q.x,q.y,q.z+1)~=door.room then
        q.x,q.y=door.x+m.nx*3.1-m.ny*m.lane,door.y+m.ny*3.1+m.nx*m.lane
    end
    -- Bit 4 in the ordinary safe-coordinate query excludes interiors.
    -- Keep the water exclusion. Reject snaps back through the door.
    local b=buffer.create(16)
    if call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",q.x,q.y,q.z,true,b,8) then
        local p={x=buffer.readf32(b,0),y=buffer.readf32(b,4),z=buffer.readf32(b,8)}
        if depth(m,p)>1.8 and I.distance2(q,p)<=1.5^2 and math.abs(p.z-q.z)<1 then return p,true end
    end
    return q
end

local function usable(d)
    return d and (if d.checked then matchesRoom(d)
        else allowed(d.handle) and call("OBJECT::_GET_DOOR_FROM_ENTITY","h->u64",d.handle)==(d.propId or d.id)
            and call("OBJECT::_IS_LOCKED_DOOR","u64->b",d.propId or d.id)==false
            and call("INTERIOR::IS_INTERIOR_READY","i32->b",d.room)==true)
end

local function outsideTarget(origin,e,reach)
    local d=e.door
    local p={x=d.x+e.nx*reach-e.ny*e.lane,y=d.y+e.ny*reach+e.nx*e.lane,z=d.z}
    local q=I.destination(origin,p,false)
    if q and depth(e,q)>=1.6
        and call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",q.x,q.y,q.z+1)==0 then return q end
end

local exitClearance=1.4
local function aligned(e,p,width)
    local d=e.door
    return math.abs((p.x-d.x)*e.ny-(p.y-d.y)*e.nx)<width and math.abs(p.z-d.z)<2
end

local function cross(u,e,q,now)
    I.move(u,q,now,u.pace)
    if e.exiting then u.inside=e.door.room end
    u.move.entry=e
    vise.log(string.format("[RTS Entry] #%d from %.1f %.1f to %.1f %.1f %.1f",u.id,u.pos.x,u.pos.y,q.x,q.y,q.z))
end

local function samePhysicalDoor(d,current)
    return current and current.propId==d.propId and current.room==d.room and I.distance2(current,d)<0.2^2
        and math.abs(current.z-d.z)<0.2 and current.nx*d.nx+current.ny*d.ny>0.995 and matchesRoom(d)
end

-- Spend the single scan on a marked physical entrance if one is present.
-- Read the prop again independently. No walk-in hints, shared item sets,
-- scan expansion or second attempt after a changed or unavailable marker.
function Entry.postDoor(p,now)
    local c=p.center
    local radius=math.min(16,p.radius)
    local scan={auto=true,posts=true,x=c.x,y=c.y,z=c.z,seen={},areas={{c.x,c.y,radius}}}
    local d=p.field and p.field.door
    if d and not d.checked and d.handle and d.propId and d.id==d.propId and not d.both
        and I.distance2(d,c)<=radius^2 and math.abs(d.z-c.z)<=3 then
        local current=doorAt(d.handle,scan)
        if samePhysicalDoor(d,current) and current.id==d.id and not current.both
            and I.distance2(current,c)<=radius^2 and matchesRoom(current) then
            current.marked=true
            return current
        end
        return nil,"marked door unverified"
    end
    local ok=pcall(sweep,scan,scan,now)
    release(scan)
    d=scan.best
    if ok and d and d.handle and d.propId==d.id and not d.both and matchesRoom(d) then return d end
    if p.field and p.field.trace then
        if not ok then return nil,"scan fault" end
        return nil,string.format("no verified door, checked %d/%d objects, doors %d locked %d ambiguous %d",
            scan.i or 0,scan.n or 0,scan.doors or 0,scan.locked or 0,scan.ambiguous or 0)
    end
end

function Entry.sameDoor(d)
    local current=doorAt(d.handle,{auto=true,x=d.x,y=d.y,z=d.z,id=d.id,room=d.room})
    return samePhysicalDoor(d,current)
end

function Entry.street(u)
    return call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)==0
        and call("INTERIOR::GET_ROOM_KEY_FROM_ENTITY","h->u32",u.handle)==0
end

function Entry.occupant(u,e)
    return u.inside==e.door.room and u.insideDoorId==e.door.id and u.areaDoor==e.door.id
        and call("INTERIOR::IS_INTERIOR_READY","i32->b",u.inside)==true
        and call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)==u.inside
        and call("INTERIOR::GET_ROOM_KEY_FROM_ENTITY","h->u32",u.handle)==e.room
end

local function clearSlot(q)
    return I.loaded(nil,q) and not I.near(q,1,1.1) and not I.near(q,2,1.4)
end

function Entry.postRoute(u,d)
    local e={door=d,nx=d.nx,ny=d.ny,lane=0,rank=0,automatic=true}
    if depth(e,u.pos)>-1 or not Entry.street(u) or not Entry.sameDoor(d) then return nil,"street or door changed" end
    local q,snapped=insideTarget(e)
    if not snapped then return nil,"no interior navigation point" end
    if not clearSlot(q) or call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",q.x,q.y,q.z+1)~=d.room then
        return nil,"interior slot unverified"
    end
    local exit=outsideTarget(nil,{door=d,nx=-d.nx,ny=-d.ny,lane=0},3.6)
    if not exit or not clearSlot(exit) or not I.ground(exit) or math.abs(q.z-exit.z)>0.6 then
        return nil,"exit unverified"
    end
    e.slot,e.exit=q,exit
    return e
end

function Entry.sameRoute(u,e)
    local ok,route=pcall(Entry.postRoute,u,e.door)
    return ok and route and I.distance2(route.slot,e.slot)<=0.01 and math.abs(route.slot.z-e.slot.z)<=0.1
        and I.distance2(route.exit,e.exit)<=0.01 and math.abs(route.exit.z-e.exit.z)<=0.1
end

function Entry.enterPost(u,e,now)
    cross(u,e,e.slot,now)
end

function Entry.order(r,s,squad,note,refresh)
    if not Orders.oneSide(squad) then note(r,"Use one team") return end
    local d=r.door
    if d and d.checked and #squad>0 and r.now-d.checked>0.75 then
        -- A door may have streamed since the marker was drawn. Give a
        -- real prop and its current lock an unconditional veto.
        Entry.find(r,s,note,nil,squad)
        return
    end
    if not usable(d) then
        if refresh and #squad>0 then
            Entry.find(r,s,note,nil,squad)
            return
        end
        Entry.clear(r)
        note(r,"Door unavailable")
        return
    end
    if #squad==0 then
        if not d.auto then s.focusDoor=d end
        note(r,"Select a squad first")
        return
    end
    -- Everyone crosses in the same direction. Only confirmed occupants
    -- may exit, so a mixed order never pulls a soldier back out by mistake.
    if d.checked then vise.log("[RTS Entry] Walk approach "..d.id) end
    local exiting=true
    for _,u in squad do
        if not u.ride and u.inside~=d.room then exiting=false break end
    end
    for _,u in squad do
        if u.areaDoor and (not exiting or u.areaDoor~=d.id) then
            note(r,"Select occupant at original door")
            return
        end
    end
    local n,ongoing=0,0
    for _,u in squad do
        if u.dead or u.ride or not u.pos or not table.find(r.units,u) or not I.live(u) then continue end
        local previous=u.move and u.move.entry
        if previous and (previous.automatic or previous.door.id==d.id) then ongoing+=1 continue end
        local m={door=d,nx=d.nx,ny=d.ny,lane=({0,1.15,-1.15})[n%3+1],rank=math.floor(n/3),exiting=exiting}
        local q
        if exiting then
            if not u.insideYaw or call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)~=d.room then continue end
            m.nx,m.ny=math.sin(u.insideYaw),-math.cos(u.insideYaw)
            -- Give the second rank its own landing points. Two soldiers
            -- sent to the same spot can leave one wedged in the doorway.
            q=outsideTarget(s,m,3.6+math.min(3,m.rank)*1.6)
            if not q and m.rank>0 then q=outsideTarget(s,m,3.6) end
            if not q then continue end
        else
            if u.inside==d.room then continue end
            if d.both and depth(m,u.pos)>0 then m.nx,m.ny=-m.nx,-m.ny end
            if depth(m,u.pos)>0 then continue end
            q=insideTarget(m)
            if not I.loaded(s,q) then continue end
        end
        Orders.replace(u,if exiting then "Exit" else "Garrison")
        cross(u,m,q,r.now)
        n+=1
    end
    if n==0 then
        note(r,if ongoing>0 then "Crossing in progress" else "No clear path through door")
    else
        note(r,string.format(if exiting then "Exit %d/%d" else "Enter %d/%d",n,#squad))
    end
end

-- A crowded entrance can reject the wide formation slots. Try one
-- narrower crossing without resetting the original deadline. No second
-- push into a room already reached or through a changed lock.
function Entry.retry(u,now)
    local old=u.move
    local e=old and old.entry
    if not e or e.retry or e.crossed or now-old.start>=22 or u.ride or u.outSince
        or not usable(e.door) or not I.live(u) then return false end
    local d=e.door
    local id=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)
    if e.exiting and id==0 then
        -- A crowded exit can report street area and room while the ped
        -- is still on the sill. Require repeated, recent readings and a
        -- live unlocked door before trying a short outward walk.
        local forward=depth(e,u.pos)
        if not (forward>0 and forward<=exitClearance and aligned(e,u.pos,4.5))
            or not e.stableStreet or now-e.street>0.5
            or d.checked or u.inside~=d.room or u.insideDoorId~=d.id
            or call("INTERIOR::GET_ROOM_KEY_FROM_ENTITY","h->u32",u.handle)~=0 then return false end
    elseif id~=(if e.exiting then d.room else 0) then return false end
    e.retry=true
    e.lane,e.rank=e.lane*0.25,0
    local q
    if e.exiting then
        q=outsideTarget(nil,e,2.8)
        if not q then return false end
        e.street,e.stableStreet,e.clear=nil,nil,nil
    elseif e.automatic then
        -- Never widen or change the approved lane on the single retry.
        if not Entry.sameRoute(u,e) then return false end
        q=e.slot
    else
        q=insideTarget(e)
        if not I.loaded(nil,q) then return false end
    end
    I.move(u,q,now,u.pace)
    if e.exiting then u.inside=d.room end
    u.move.start,u.move.entry=old.start,e
    vise.log("[RTS Entry] Retry crossing #"..u.id)
    return true
end

-- Position alone cannot distinguish a roof, the street and a loaded room.
local function crossing(u,now)
    local m=u.move
    local e=m.entry
    if now>=(e.sample or 0) then
        e.sample=now+0.25
        local p=u.pos
        local id=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)
        local room=call("INTERIOR::GET_ROOM_KEY_FROM_ENTITY","h->u32",u.handle)
        local forward=depth(e,p)
        if e.room~=room or e.interior~=id or not e.started then
            e.started,e.room,e.interior=true,room,id
            vise.log(string.format("[RTS Entry] #%d area %d room %u depth %.1f",u.id,id,room,forward))
        end
        if e.exiting then
            if id==0 and room==0 and forward>0 and aligned(e,p,4.5) then
                local clear=forward>exitClearance
                e.stableStreet=e.street and now-e.street<=1
                if e.stableStreet and e.clear and clear then
                    u.inside,u.insideYaw,u.insideDoorId,u.areaDoor=nil,nil,nil,nil
                    vise.log(string.format("[RTS Entry] Outside #%d depth %.1f",u.id,forward))
                    return "Exited"
                end
                -- Give a newly cleared threshold one more observation
                -- before a stale route result can stop the crossing.
                if clear and not e.clear then m.changed,m.blocked=now,nil end
                e.street,e.clear=now,clear
            else
                e.street,e.stableStreet,e.clear=nil,nil,nil
            end
        elseif id>0 and id==e.door.room and room~=0 and forward>1 and aligned(e,p,3.5)
            and (forward>=1.8 or I.distance2(p,m.point)<1) then
            -- Let the first rank clear the doorway before stopping. A
            -- verified crossing still succeeds if furniture blocks the slot.
            e.crossed=e.crossed or now
            if I.distance2(p,m.point)>1.15^2 and now-e.crossed<2.25 then return end
            u.inside,u.insideDoorId=id,e.door.id
            if e.automatic then u.areaDoor=e.door.id end
            u.insideYaw=math.atan2(-e.nx,e.ny)
            vise.log(string.format("[RTS Entry] Inside #%d area %d room %u depth %.1f",u.id,id,room,forward))
            return "Entered"
        end
    end
    if now-m.start>=24 then return "Entry timed out" end
end

function Entry.check(u,now)
    if not u.move.entry.automatic then return crossing(u,now) end
    local ok,why=pcall(crossing,u,now)
    return if ok then why else "Check doorway"
end

return Entry
