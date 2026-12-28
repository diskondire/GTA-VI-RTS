-- One key in the entry script's VISE JSON store. Never persist runtime
-- entities, selections, team affiliations, UI state or native handles.
local I=require("rts_infantry")
local L=require("rts_loadout")
local Templates={
    slots={"Alpha","Bravo","Charlie","Delta","Echo","Foxtrot","Golf","Hotel","India"},
    formations={"Block","Line","Column","Wedge"},
    nameLimit=12,
}
local key="squads"
local version=2

local function index(n,limit)
    return type(n)=="number" and n>=1 and n<=limit and n%1==0
end

local function repeated(saved,slot,name)
    local function folded(s) return string.upper(s):gsub(" +"," ") end
    local id=folded(name)
    if id=="LOADOUT" then return true end
    for i,label in Templates.slots do
        if i~=slot and (id==folded(label) or saved[i] and id==folded(saved[i][2])) then return true end
    end
    return false
end

-- Both drafts and decoded records pass through this boundary. The builder
-- keeps up to five rows while editing a smaller group. Copy active rows only.
function Templates.recipe(saved,draft,name)
    local slot,n,shape=draft.slot,draft.count,draft.formation
    if not index(slot,#Templates.slots) or not index(n,5) or n<2 or type(draft.members)~="table"
        or not table.find(Templates.formations,shape) then return nil,"Invalid squad" end
    if type(name)~="string" or #name<1 or #name>Templates.nameLimit or name:find("[^a-zA-Z0-9 ]")
        or name:sub(1,1)==" " or name:sub(-1)==" " then return nil,"Invalid name" end
    if repeated(saved,slot,name) then return nil,"Name in use" end
    local members={}
    for i=1,n do
        local m=draft.members[i]
        if type(m)~="table" or not index(m.role,#I.roles) or not index(m.gun,#L.guns) then return nil,"Invalid squad" end
        local a=m.armor
        if a~=nil and not (type(a)=="number" and a>=0 and a<=100 and a%25==0) then return nil,"Invalid squad" end
        members[i]={role=m.role,gun=m.gun,armor=a}
    end
    local team={name=name,detail=shape,formation=shape,members=members}
    return {"saved"..slot,name,"group",n,composition=team}
end

-- Stable slot IDs allow gaps. Member arrays must be dense for VISE.
-- Explicit Stock survives JSON round trips independently of numeric 0%.
local function encode(item)
    local team=item.composition
    local data={name=team.name,formation=team.formation,members={}}
    for i,m in team.members do
        data.members[i]={role=I.roles[m.role].name,gun=L.guns[m.gun].name,armor=m.armor or "Stock"}
    end
    return data
end

local function fields(t,allowed)
    if type(t)~="table" then return false end
    for k in t do if not allowed[k] then return false end end
    return true
end

-- Version 1 is an import format for the three numbered, in-memory recipes
-- from experiment 03. Pin the old indices even if the catalogue is reordered.
local oldRoles={"Security","Police","SWAT","Mafia","Dealer","Cartel","Park ranger","Trail ranger",
    "Bodyguard","Bank guard","Kingfisher","Crew guard"}
local oldGuns={"K17","PD-90","FRA","Duke 556","M350","Goodwin"}
local function resolve(list,name)
    for i,item in list do if item.name==name then return i end end
end

local function decode(saved,slot,data,legacy)
    if not fields(data,{name=true,formation=true,members=true}) or type(data.members)~="table" then return end
    local d={slot=slot,formation=data.formation,members={},count=0}
    for i,m in data.members do
        if not index(i,5) or not fields(m,{role=true,gun=true,armor=true}) then return end
        local role,gun,armor=m.role,m.gun,m.armor
        if legacy then
            role,gun=oldRoles[role],oldGuns[gun]
        elseif armor=="Stock" then armor=nil
        elseif armor==nil then return end
        d.members[i]={role=resolve(I.roles,role),gun=resolve(L.guns,gun),armor=armor}
        d.count+=1
    end
    local name=if legacy and data.name==nil then Templates.slots[slot] else data.name
    return Templates.recipe(saved,d,name)
end

-- Only copy validated records. Comparing against this independent snapshot
-- prevents an unexpected replacement of the library from losing edits.
local function copy(t)
    if type(t)~="table" then return t end
    local result={}
    for k,v in t do result[k]=copy(v) end
    return result
end

local function same(expected,actual)
    if type(expected)~="table" then return expected==actual end
    if type(actual)~="table" then return false end
    for k,v in expected do if not same(v,actual[k]) then return false end end
    for k in actual do if expected[k]==nil then return false end end
    return true
end

local function read(api)
    local raw=api.get(key)
    -- A top-level JSON null may appear as nil. Treat a present key with
    -- no readable value as invalid, distinct from an absent first save.
    if raw==nil and api.keys and table.find(api.keys(),key) then return false end
    return raw
end

local function lock(store,reason)
    store.readonly,store.warning=true,reason
    return store
end

function Templates.open(api)
    local store={squads={},slots={},api=api}
    local ok,raw=pcall(read,api)
    if not ok then return lock(store,"Storage unavailable") end
    if raw~=nil then
        if type(raw)=="table" and type(raw.version)=="number" and raw.version>version then
            return lock(store,"Newer squad data")
        end
        if not fields(raw,{version=true,slots=true}) or (raw.version~=version and raw.version~=1)
            or type(raw.slots)~="table" then return lock(store,"Check squad data") end
        local legacy=raw.version==1
        -- Keep valid siblings available for deployment. An unreadable or
        -- unknown slot makes the entire library read-only, never a rewrite.
        for label in raw.slots do
            local slot=table.find(Templates.slots,label)
            if not slot or legacy and slot>3 then lock(store,"Check squad data") end
        end
        for i,label in Templates.slots do
            if raw.slots[label]~=nil and (not legacy or i<=3) then
                local item=decode(store.squads,i,raw.slots[label],legacy)
                if item then store.squads[i],store.slots[label]=item,encode(item)
                else lock(store,"Check squad data") end
            end
        end
        if store.readonly then return store end
        store.snapshot=copy(raw)
    end
    if type(api.set)~="function" then return lock(store,"Storage unavailable") end
    return store
end

-- VISE accepts a value into its store and writes it asynchronously. Check
-- the immediate API readback here. Disk durability requires a restart test.
function Templates.commit(store,slot,item)
    if store.readonly then return false,store.warning end
    local ok,raw=pcall(read,store.api)
    if not ok then store.warning="Storage unavailable" return false,store.warning end
    if not same(store.snapshot,raw) then
        lock(store,"Squads changed")
        return false,store.warning
    end
    local nextData={version=version,slots=table.clone(store.slots)}
    nextData.slots[Templates.slots[slot]]=encode(item)
    local success,accepted=pcall(store.api.set,key,copy(nextData))
    if not success or accepted~=true then store.warning="Save failed" return false,store.warning end
    local verified,observed=pcall(read,store.api)
    if not verified or not same(nextData,observed) then
        lock(store,"Save failed")
        return false,store.warning
    end
    store.snapshot,store.slots,store.warning=nextData,nextData.slots,nil
    return true
end

return Templates
