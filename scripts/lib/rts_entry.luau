-- Read-only entrance discovery. A door is never unlocked, moved or claimed.
-- Only the normal infantry task moves a unit across the threshold.
local Factions=require("rts_factions")
local I=require("rts_infantry")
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
    r.search,r.door=nil,nil
    release(scan)
end

-- Use the roster's cached state here. Entry.order verifies live ownership
-- before issuing a task. Keep the original threshold while crossing or inside.
local function selectedRoom(r,s)
    local x,y,z=s.x+s.east,s.y+s.north,s.focusZ or s.z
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

local function doorAt(h,origin)
    if not allowed(h) then return end
    origin.doors=(origin.doors or 0)+1
    local id=call("OBJECT::_GET_DOOR_FROM_ENTITY","h->u64",h)
    if not id or id==zero or (origin.id and origin.id~=id) then return end
    if call("OBJECT::_IS_LOCKED_DOOR","u64->b",id)~=false then
        origin.locked=(origin.locked or 0)+1
        return
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    local radius=if origin.auto then 16 else 43
    if not ((x-origin.x)^2+(y-origin.y)^2<=radius^2 and math.abs(z-origin.z)<3.5) then return end
    origin.nearby=(origin.nearby or 0)+1
    local heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",h)
    local nx,ny=-math.sin(heading),math.cos(heading)
    local a=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x+nx*2,y+ny*2,z+1)
    local b=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x-nx*2,y-ny*2,z+1)
    if b>0 and a<=0 then nx,ny=-nx,-ny end
    local room=if a>0 then a elseif b>0 then b else call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z+1)
    if origin.room and origin.room~=room then return end
    if not (room>0 and call("INTERIOR::IS_VALID_INTERIOR","i32->b",room)
        and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)) then return end
    return {x=x,y=y,z=z,nx=nx,ny=ny,handle=h,id=id,room=room,both=(a>0)==(b>0),auto=origin.auto}
end

local function sweep(scan,origin)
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
    local ok,done=pcall(sweep,scan,scan)
    if not ok or done then
        Entry.clear(r)
        if not ok then
            vise.log("[RTS Entry] "..tostring(done))
            if not scan.auto then note(r,"Door search unavailable") end
        elseif scan.auto then
            r.door=scan.best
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
            note(r,"No unlocked door nearby")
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
        if depth(m,p)>1.8 and I.distance2(q,p)<=1.5^2 and math.abs(p.z-q.z)<1 then return p end
    end
    return q
end

function Entry.order(r,s,squad,note)
    local d=r.door
    if not d or not allowed(d.handle) or call("OBJECT::_GET_DOOR_FROM_ENTITY","h->u64",d.handle)~=d.id
        or call("OBJECT::_IS_LOCKED_DOOR","u64->b",d.id)~=false
        or call("INTERIOR::IS_INTERIOR_READY","i32->b",d.room)~=true then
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
    local exiting=true
    for _,u in squad do
        if not u.ride and u.inside~=d.room then exiting=false break end
    end
    local n,ongoing=0,0
    for _,u in squad do
        if u.dead or u.ride or not u.pos or not table.find(r.units,u) or not I.live(u) then continue end
        local previous=u.move and u.move.entry
        if previous and previous.door.id==d.id then ongoing+=1 continue end
        local m={door=d,nx=d.nx,ny=d.ny,lane=({0,1.15,-1.15})[n%3+1],rank=math.floor(n/3),exiting=exiting}
        local q
        if exiting then
            if not u.insideYaw or call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)~=d.room then continue end
            m.nx,m.ny=math.sin(u.insideYaw),-math.cos(u.insideYaw)
            local outside={x=d.x+m.nx*3.6-m.ny*m.lane,y=d.y+m.ny*3.6+m.nx*m.lane,z=d.z}
            q=I.destination(s,outside,false)
            if not q or depth(m,q)<1.6 then continue end
        else
            if u.inside==d.room then continue end
            if d.both and depth(m,u.pos)>0 then m.nx,m.ny=-m.nx,-m.ny end
            if depth(m,u.pos)>0 then continue end
            q=insideTarget(m)
            if not I.loaded(s,q) then continue end
        end
        I.move(u,q,r.now,u.pace)
        if exiting then u.inside=d.room end
        u.move.entry=m
        n+=1
        vise.log(string.format("[RTS Entry] #%d from %.1f %.1f to %.1f %.1f %.1f",u.id,u.pos.x,u.pos.y,q.x,q.y,q.z))
    end
    if n==0 then
        note(r,if ongoing>0 then "Crossing in progress" else "No clear path through door")
    else
        note(r,string.format(if exiting then "Exit %d/%d" else "Enter %d/%d",n,#squad))
    end
end

-- Position alone cannot distinguish a roof, the street and a loaded room.
function Entry.check(u,now)
    local m=u.move
    local e=m.entry
    if now>=(e.sample or 0) then
        e.sample=now+0.25
        local p=u.pos
        local id=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",u.handle)
        local room=call("INTERIOR::GET_ROOM_KEY_FROM_ENTITY","h->u32",u.handle)
        local forward=depth(e,p)
        local lateral=math.abs((p.x-e.door.x)*e.ny-(p.y-e.door.y)*e.nx)
        if e.room~=room or e.interior~=id or not e.started then
            e.started,e.room,e.interior=true,room,id
            vise.log(string.format("[RTS Entry] #%d area %d room %u depth %.1f",u.id,id,room,forward))
        end
        if e.exiting then
            if id==0 and forward>1.4 and lateral<4.5 and math.abs(p.z-e.door.z)<2 then
                u.inside,u.insideYaw,u.insideDoorId=nil,nil,nil
                return "Exited"
            end
        elseif id>0 and id==e.door.room and room~=0 and forward>1 and lateral<3.5
            and math.abs(p.z-e.door.z)<2 and (forward>=1.8 or I.distance2(p,m.point)<1) then
            -- Let the first rank clear the doorway before stopping. A
            -- verified crossing still succeeds if furniture blocks the slot.
            e.crossed=e.crossed or now
            if I.distance2(p,m.point)>1.15^2 and now-e.crossed<2.25 then return end
            u.inside,u.insideDoorId=id,e.door.id
            u.insideYaw=math.atan2(-e.nx,e.ny)
            vise.log(string.format("[RTS Entry] Inside #%d area %d room %u depth %.1f",u.id,id,room,forward))
            return "Entered"
        end
    end
    if now-m.start>=24 then return "Entry timed out" end
end

return Entry
