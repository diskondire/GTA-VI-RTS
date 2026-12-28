-- Field-only selection shortcuts. A slot remembers individual tracked
-- records, never an editable squad tag, a team filter or a vehicle order.
local F=require("rts_factions")
local I=require("rts_infantry")
local Motor=require("rts_transport")
local call=vise.native.call
local empty=string.rep("\0",16)
local Groups={}

local function label(r,side,index)
    if r.cleaning or type(side)~="number" or not F.names[side] or side>r.sides
        or type(index)~="number" or index<1 or index>9 or index%1~=0 then return end
    return F.names[side].." "..index
end

-- A second ledger entry for a handle or serial invalidates both. Build
-- this index on a key press only, including vehicles and response officers.
local function unique(map,key,record)
    if key~=nil and key==key then map[key]=if map[key]==nil then record else false end
end

local function records(r)
    local f={units={},vehicles={},ids={},handles={},seats={}}
    for _,list in {r.units,r.vehicles,r.responders} do
        for _,u in list do
            unique(f.ids,u.id,u)
            unique(f.handles,u.handle,u)
        end
    end
    for _,u in r.units do f.units[u]=true end
    for _,v in r.vehicles do
        if type(v.seats)~="table" then return end
        f.vehicles[v]=true
        for _,u in v.seats do
            -- Motor.selected sees any selected occupant, even a stale link.
            if type(u)~="table" or (u.selected and not f.units[u]) then return end
            unique(f.seats,u,v)
        end
    end
    return f
end

local function current(f,u)
    return F.alive(u) and u.model and type(u.id)=="number" and u.id>0 and u.id%1==0
        and f.ids[u.id]==u and type(u.handle)=="string" and #u.handle==16
        and f.handles[u.handle]==u and vise.native.handle_valid(u.handle)==true
end

local function member(r,f,side,ref)
    local u=ref.unit
    if not f.units[u] or u.side~=side or u.id~=ref.id or u.handle~=ref.handle or u.model~=ref.model
        or u.responder or u.transport or u.claimed~=true or not u.group or u.group~=r.groups[F.groupIndex(u)]
        or not current(f,u) then return false end
    local ride=u.ride
    if not ride then
        -- A dismounted member is available again after confirmed footing.
        return f.seats[u]==nil and I.live(u)==true
            and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)==empty
            and call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",u.handle)==false
    end
    -- Never gain authority over a new ride by recalling a foot selection.
    local v=ride.v
    return ride==ref.ride and ride.phase=="aboard" and ride.seat==ref.seat
        and f.vehicles[v] and v==ref.vehicle and v.side==side and v.id==ref.vehicleId
        and v.handle==ref.vehicleHandle and v.model==ref.vehicleModel and v.borrowed==ref.borrowed
        and v.transport and (if v.borrowed then not v.claimed else v.claimed==true and v.model==Motor.model)
        and not v.settling and not v.originalDriver and not v.unload and not v.suspended
        and f.seats[u]==v and v.seats[ride.seat]==u and current(f,v)
        and I.live(u)==true and call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",u.handle,false,false,false)==true
end

local function resolve(r,side,refs)
    local f=records(r)
    local chosen,crews={},{}
    if not f then return chosen,0 end
    for _,ref in refs do
        local ok,valid=pcall(member,r,f,side,ref)
        if ok and valid then
            local u=ref.unit
            chosen[u]=true
            if u.ride then crews[u.ride.v]=true end
        end
    end
    -- Any passenger can expose the vehicle controls. Include only a whole
    -- verified crew with its driver. An added passenger vetoes that crew.
    for v in crews do
        local complete=chosen[v.seats[-1]]
        for _,u in v.seats do if not chosen[u] then complete=false break end end
        if complete then
            local ok,verified=pcall(Motor.verifiedCrew,r,v)
            complete=ok and verified==true
        end
        if not complete then for _,u in v.seats do chosen[u]=nil end end
    end
    local count=0
    for _ in chosen do count+=1 end
    return chosen,count
end

function Groups.assign(r,side,index)
    local name=label(r,side,index)
    if not name then return false,"Group unavailable" end
    local refs={}
    for _,u in r.units do
        if not u.selected then continue end
        if u.side~=side then return false,"Select one team" end
        local ref={unit=u,id=u.id,handle=u.handle,model=u.model}
        if u.ride then
            if type(u.ride)~="table" or type(u.ride.v)~="table" then return false,"Check crew" end
            local v=u.ride.v
            ref.ride,ref.seat,ref.vehicle=u.ride,u.ride.seat,v
            ref.vehicleId,ref.vehicleHandle,ref.vehicleModel,ref.borrowed=v.id,v.handle,v.model,v.borrowed
        end
        table.insert(refs,ref)
    end
    if #refs==0 then return false,"Select infantry" end
    local chosen,count=resolve(r,side,refs)
    if count~=#refs then return false,"Check units and crew" end
    for _,v in r.vehicles do
        if v.selected and not chosen[v.seats[-1]] then return false,"Check crew" end
    end
    -- Commit only after the whole selection passes. A failed assignment
    -- leaves the previous shortcut and every selection flag alone.
    r.controlGroups=r.controlGroups or {}
    r.controlGroups[side]=r.controlGroups[side] or {}
    r.controlGroups[side][index]=refs
    return true,name.." saved "..count
end

function Groups.recall(r,side,index)
    local name=label(r,side,index)
    if not name then return false,"Group unavailable" end
    local bank=r.controlGroups and r.controlGroups[side]
    local refs=bank and bank[index]
    if not refs then return false,name.." empty" end
    local chosen,count=resolve(r,side,refs)
    if count==0 then return false,name.." unavailable" end
    for _,v in r.vehicles do v.selected=false end
    for _,u in r.units do u.selected=chosen[u]==true end
    return true,name.." selected "..count.."/"..#refs
end

function Groups.clear(r,side,index)
    local name=label(r,side,index)
    if not name then return false,"Group unavailable" end
    local bank=r.controlGroups and r.controlGroups[side]
    if not bank or not bank[index] then return false,name.." empty" end
    bank[index]=nil
    if not next(bank) then r.controlGroups[side]=nil end
    if not next(r.controlGroups) then r.controlGroups=nil end
    return true,name.." cleared"
end

function Groups.reset(r)
    r.controlGroups=nil
    return true,"Control groups cleared"
end

return Groups
