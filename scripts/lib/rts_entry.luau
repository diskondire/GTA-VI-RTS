-- Read-only entrance discovery. A door is never unlocked, moved or claimed.
-- Only the normal infantry task moves a unit across the threshold.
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

function Entry.find(r,s,note)
    Entry.clear(r)
    local x,y=s.x+s.east,s.y+s.north
    local areas={{x,y,8},{x,y,16}}
    -- Searches return at most 256 props. Use overlapping local cells and
    -- stagger reads. Search nearest to the current view before wider cells.
    for _,p in {{0,0},{20,20},{-20,20},{20,-20},{-20,-20},{0,25},{0,-25},{25,0},{-25,0}} do
        table.insert(areas,{s.x+p[1],s.y+p[2],16})
    end
    r.search={areas=areas,seen={},x=x,y=y}
    note(r,"Looking for an unlocked door")
end

local function allowed(h)
    return vise.native.handle_valid(h) and call("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true
        and call("ENTITY::IS_ENTITY_AN_OBJECT","h->b",h)==true
        and call("OBJECT::_IS_PROP_A_DOOR","h->b",h)==true
end

local function doorAt(h,origin)
    if not allowed(h) then return end
    local id=call("OBJECT::_GET_DOOR_FROM_ENTITY","h->u64",h)
    if not id or id==zero or call("OBJECT::_IS_LOCKED_DOOR","u64->b",id)~=false then return end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if not ((x-origin.x)^2+(y-origin.y)^2<=43^2 and math.abs(z-origin.z)<3.5) then return end
    local heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",h)
    local nx,ny=-math.sin(heading),math.cos(heading)
    local a=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x+nx*2,y+ny*2,z+1)
    local b=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x-nx*2,y-ny*2,z+1)
    if b>0 and a<=0 then nx,ny=-nx,-ny end
    local room=if a>0 then a elseif b>0 then b else call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z+1)
    if not (room>0 and call("INTERIOR::IS_VALID_INTERIOR","i32->b",room)
        and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)) then return end
    return {x=x,y=y,z=z,nx=nx,ny=ny,handle=h,id=id,room=room,both=(a>0)==(b>0)}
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
            return scan.best~=nil or #scan.areas==0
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
    local ok,done=pcall(sweep,scan,s)
    if not ok or done then
        Entry.clear(r)
        if not ok then
            vise.log("[RTS Entry] "..tostring(done))
            note(r,"Door search unavailable")
        elseif scan.best then
            local d=scan.best
            r.door,s.focusDoor=d,d
            vise.log(string.format("[RTS Entry] %.2f %.2f %.2f interior %d normal %.2f %.2f ambiguous=%s",
                d.x,d.y,d.z,d.room,d.nx,d.ny,tostring(d.both)))
            note(r,"Select troops and press G")
        else
            note(r,"No unlocked door nearby")
        end
    end
end

local function depth(m,p)
    return (p.x-m.door.x)*m.nx+(p.y-m.door.y)*m.ny
end

local function insideTarget(m)
    local door=m.door
    local q={x=door.x+m.nx*3.1-m.ny*m.lane,y=door.y+m.ny*3.1+m.nx*m.lane,z=door.z}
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
    if #squad==0 then s.focusDoor=d note(r,"Select a squad first") return end
    local n=0
    for _,u in squad do
        if u.dead or u.ride or not I.live(u) then continue end
        local m={door=d,nx=d.nx,ny=d.ny,lane=({0,0.9,-0.9})[n%3+1]}
        if d.both and depth(m,u.pos)>0 then m.nx,m.ny=-m.nx,-m.ny end
        if depth(m,u.pos)>0 then continue end
        local q=insideTarget(m)
        if I.distance2(s,q)>45^2 or math.abs(q.z-s.z)>6 then continue end
        I.move(u,q,r.now)
        u.move.entry=m
        n+=1
        vise.log(string.format("[RTS Entry] #%d from %.1f %.1f to %.1f %.1f %.1f",u.id,u.pos.x,u.pos.y,q.x,q.y,q.z))
    end
    note(r,string.format("Enter %d/%d",n,#squad))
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
        if id>0 and id==e.door.room and room~=0 and forward>1 and lateral<3.5
            and math.abs(p.z-e.door.z)<2 and (forward>=1.8 or I.distance2(p,m.point)<1) then
            u.inside=id
            u.insideYaw=math.atan2(-e.nx,e.ny)
            vise.log(string.format("[RTS Entry] Inside #%d area %d room %u depth %.1f",u.id,id,room,forward))
            return "Entered"
        end
    end
    if now-m.start>=24 then return "Entry timed out" end
end

return Entry
