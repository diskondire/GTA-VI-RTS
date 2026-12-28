-- Offline codec for one scenario definition. The caller injects a test
-- store. No script storage, runtime references or field snapshots here.
local Area=require("area_objective")
local I=require("rts_infantry")
local L=require("rts_loadout")
local File={key="scenarioDraft",version=1}

local function number(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi
end

local function index(n,hi)
    return number(n,1,hi) and n%1==0
end

local function object(t,keys)
    if type(t)~="table" or getmetatable(t) then return false end
    for k in t do if not keys[k] then return false end end
    return true
end

local function list(t,limit)
    if type(t)~="table" or getmetatable(t) then return false end
    local n=0
    for k in t do
        if not index(k,limit) then return false end
        n+=1
    end
    if n==0 then return false end
    for i=1,n do if t[i]==nil then return false end end
    return true
end

local function point(p)
    return object(p,{x=true,y=true,z=true}) and number(p.x,-99999,99999)
        and number(p.y,-99999,99999) and number(p.z,-9999,9999)
end

function File.resolve(list,name)
    for i,item in list do if item.name==name then return i end end
end

-- Stable names survive catalogue reorder. Never silently substitute a
-- different weapon, faction, position or team for an unsupported record.
function File.decode(raw)
    if not object(raw,{version=true,name=true,sides=true,objectives=true,zones=true,waves=true})
        or raw.version~=File.version or not index(raw.sides,4) or raw.sides<2
        or type(raw.name)~="string" or #raw.name>40 or not raw.name:find("%S") or raw.name:find("%c")
        or not list(raw.objectives,8) then return nil,"Invalid scenario or version" end
    local data={name=raw.name,version=File.version,sides=raw.sides,objectives={}}
    local field={now=0,sides=raw.sides}
    local owner
    for i,o in raw.objectives do
        if not object(o,{side=true,center=true,radius=true,mode=true,goal=true,limit=true,required=true})
            or not point(o.center) or not Area.start(field,o) or (owner and o.side~=owner) then
            return nil,"Invalid objective"
        end
        owner=o.side
        data.objectives[i]=table.clone(o)
        data.objectives[i].center=table.clone(o.center)
    end
    if raw.zones~=nil then
        if not list(raw.zones,8) then return nil,"Invalid zones" end
        data.zones={}
        for i,z in raw.zones do
            if not object(z,{side=true,center=true,radius=true,yaw=true}) or not index(z.side,raw.sides)
                or not point(z.center) or not number(z.radius,4,60) or not number(z.yaw,-math.pi,math.pi) then
                return nil,"Invalid zone"
            end
            data.zones[i]=table.clone(z)
            data.zones[i].center=table.clone(z.center)
        end
    end
    if raw.waves~=nil then
        if not data.zones or not list(raw.waves,8) then return nil,"Invalid waves" end
        data.waves={}
        for i,w in raw.waves do
            if not object(w,{zone=true,objective=true,trigger=true,count=true,role=true,gun=true,seconds=true})
                or not index(w.zone,#data.zones) or not index(w.objective,#data.objectives)
                or not index(w.count,5) or not File.resolve(I.roles,w.role) or not File.resolve(L.guns,w.gun) then
                return nil,"Invalid reinforcement"
            end
            local o=data.objectives[w.objective]
            if w.trigger=="elapsed" or w.trigger=="progress" then
                local limit=if w.trigger=="progress" then o.goal else o.limit
                if not number(w.seconds,0,limit) or w.seconds>=limit then return nil,"Invalid threshold" end
            elseif w.seconds~=nil or (w.trigger~="contested" and w.trigger~="hostile" and w.trigger~="complete") then
                return nil,"Invalid condition"
            end
            data.waves[i]=table.clone(w)
        end
    end
    return data
end

-- Compare only validated bounded objects. Preserve future versions,
-- unreadable data, present nulls and modifications made since opening.
local function same(a,b)
    if type(a)~="table" then return a==b end
    if type(b)~="table" then return false end
    for k,v in a do if not same(v,b[k]) then return false end end
    for k in b do if a[k]==nil then return false end end
    return true
end

local function read(api)
    local raw=api.get(File.key)
    if raw~=nil then return File.decode(raw) end
    if table.find(api.keys(),File.key) then return nil,"Unreadable scenario" end
end

function File.open(api)
    local ok,data,err=pcall(read,api)
    if not ok or err then return nil,err or "Storage unavailable" end
    return {api=api,snapshot=data},if data then File.decode(data) else nil
end

function File.save(store,definition)
    if store.locked then return false,"Reopen storage" end
    local data,err=File.decode(definition)
    if not data then return false,err end
    local ok,previous,reason=pcall(read,store.api)
    if not ok or reason or not same(store.snapshot,previous) then
        store.locked=true
        return false,"Scenario changed"
    end
    local written,accepted=pcall(store.api.set,File.key,(File.decode(data)))
    if not written or accepted~=true then store.locked=true return false,"Write rejected" end
    local verified,current=pcall(read,store.api)
    if not verified or not same(data,current) then store.locked=true return false,"Readback failed" end
    store.snapshot=data
    return true
end

return File
