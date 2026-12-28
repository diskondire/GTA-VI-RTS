-- The catalogue only describes prospective placements. Teams and diplomacy
-- belong to the field. Browsing must never edit actors or their templates.
local I=require("rts_infantry")
local L=require("rts_loadout")
local Templates=require("rts_templates")
local Catalogue={}
Catalogue.collections={
    {name="All factions",roles={1,9,10,19,20,2,3,13,14,15,16,7,8,4,17,18,6,21,22,5,23,24,11,12}},
    {name="Police",roles={2,3,13,14,15,16}},
    {name="Mafia",roles={4,17,18}},
    {name="Security",roles={1,9,10,19,20}},
    {name="Cartel",roles={6,21,22}},
    {name="Dealer",roles={5,23,24}},
    {name="Rangers",roles={7,8}},
    {name="Kingfishers",roles={11,12}},
}
Catalogue.tabs={"UNITS","GROUPS","MODULES"}
Catalogue.sizes={3,5,10,20,30,40}
Catalogue.presets={4,5,6,12,17,18}
local templates={
    {"guard","Security","person",1},
    {"team","Infantry team (3)","group",3},
    {"squad","Infantry squad (5)","squad",5},
    {"van","Vapid Shuttle","transport",1},
}
for i,n in Catalogue.sizes do
    table.insert(templates,{"preset"..n,n.."v"..n,"battle",n,Catalogue.presets[i]})
end
for i,team in L.compositions do
    table.insert(templates,{"mixed"..i,team.name,"group",#team.members,composition=team})
end
Catalogue.templates=templates
-- Presentation order only. Keep template IDs and saved slots stable.
local presetOrder={11,12,24,25,26,27,14,15,16,20,21,17,18,19,13,23,22}

Catalogue.open=Templates.open
Catalogue.slots=Templates.slots
Catalogue.formations=Templates.formations
Catalogue.nameLimit=Templates.nameLimit
Catalogue.pageSize=6

-- Always scroll by whole rows, including an odd last card.
function Catalogue.lastOffset(count)
    return math.max(0,math.ceil((count-Catalogue.pageSize)/2)*2)
end

-- The entry point opens one VISE store. Each F2 session gets an independent
-- selection. A plain shelf remains useful for an isolated offline catalogue.
function Catalogue.new(saved)
    local store=if saved and saved.squads then saved else nil
    return {saved=store and store.squads or saved or {},store=store,matchup={1,1,1,1},module=1,library=false,
        side=1,tab=1,collection=1,vehicles=false,offset=0,query="",role=1,index=1}
end

local function supports(c,role)
    return table.find(Catalogue.collections[c.collection].roles,role)~=nil
end

function Catalogue.template(c,index)
    return templates[index] or c.saved[index-#templates]
end

function Catalogue.groupName(c,index)
    local item=Catalogue.template(c,index)
    if index==2 or index==3 then return I.roles[c.role].name.." ("..item[4]..")" end
    return item[2]
end

function Catalogue.browse(c,tab,collection,vehicles,library)
    if tab then c.library=tab==2 and library==true end
    c.tab,c.collection=tab or c.tab,collection or c.collection
    c.vehicles=if vehicles~=nil then vehicles else c.vehicles
    if not supports(c,c.role) then c.role=Catalogue.collections[c.collection].roles[1] end
    c.index=if c.tab==3 then 5 elseif c.library then 0 elseif c.tab==2 then 2 elseif c.vehicles then 4 else 1
    c.query,c.offset,c.scroll="",0,0
end

function Catalogue.role(c,role)
    if not supports(c,role) then c.collection=1 end
    c.role,c.groupKit=role,nil
end

-- A group copied to another destination must not overwrite its team loadout.
function Catalogue.kit(c,kit)
    return (c.tab==2 and not c.library and c.groupKit) or kit
end

-- Search accepts letters, digits and spaces. Match PD90 to PD-90 and
-- Duke556 to Duke 556 without editing the displayed query or kit names.
local function searchKey(text)
    return (string.upper(text):gsub("[^A-Z0-9]",""))
end

-- Values in the list include their exact placement identity. Search also
-- considers the real equipment in mixed templates, including secondary roles.
function Catalogue.rows(c,kit)
    kit=Catalogue.kit(c,kit)
    local rows,chosen={},nil
    local query=searchKey(c.query)
    local function row(index,role)
        local item=Catalogue.template(c,index)
        local mixed=item.composition
        local name=if role then I.roles[role].name else Catalogue.groupName(c,index)
        local gun=if index<=3 then L.guns[kit.gun].name else nil
        local detail=if mixed then mixed.detail elseif item[5] then "Blue and Red"
            elseif index==4 then "Up to 6 seats" else gun
        local tags=name.." "..detail
        if index>#templates then tags..=" "..Catalogue.slots[index-#templates] end
        if mixed then
            if mixed.alias then tags..=" "..mixed.alias end
            local match=false
            for _,m in mixed.members do
                if supports(c,m.role) then match=true end
                tags..=" "..I.roles[m.role].name.." "..L.guns[m.gun].name
            end
            if not match then return end
        elseif index==2 or index==3 then
            tags..=" "..I.roles[c.role].name.." "..item[2]
        end
        if query~="" and not string.find(searchKey(tags),query,1,true) then return end
        local entry={index=index,role=role,name=name,gun=gun,detail=detail,icon=item[3],
            count=if index>#templates then item[4] else nil,
            action=if role and role~=1 then "role"..role else "pick"..index}
        table.insert(rows,entry)
        if index==c.index and (not role or role==c.role) then chosen=entry end
    end
    if c.tab==3 then
        for i=5,10 do row(i) end
    elseif c.library then
        for i=1,#Catalogue.slots do
            if c.saved[i] then row(#templates+i) end
        end
    elseif c.tab==2 then
        row(2) row(3)
        for _,i in presetOrder do row(i) end
    elseif c.vehicles then
        row(4)
    else
        for _,role in Catalogue.collections[c.collection].roles do row(1,role) end
    end
    return rows,chosen
end

-- Remember each faction's preset and saved shelves independently. Only
-- restore a visible choice. Never re-arm placement when changing filters.
function Catalogue.navigate(c,kit,tab,collection,vehicles,library)
    c.views=c.views or {}
    local function key()
        return (if c.library then "saved" else "preset")..c.collection
    end
    local personnel=c.tab==1 and not c.vehicles
    local previous=c.tab==2 and c.index
    if previous then
        c.views[key()]={role=c.role,index=c.index,query=c.query,offset=c.offset}
    end
    Catalogue.browse(c,tab,collection,vehicles,library)
    if c.tab~=2 then return end
    local view=c.views[key()]
    if view then
        if not personnel and supports(c,view.role) then c.role=view.role end
        c.index,c.query,c.offset=view.index,view.query,view.offset
    elseif previous and (previous==2 or previous==3) and not c.library then
        c.index=previous
    end
    local _,chosen=Catalogue.rows(c,kit)
    if not chosen then c.index=0 end
end

-- Keep size searches (e.g. 5v5) while exposing just the two supported
-- battle workflows. No demo-only modules or placement side effects.
function Catalogue.modules(c)
    local rows,chosen={},nil
    local query=searchKey(c.query)
    local presets=Catalogue.rows(c)
    for i,name in {"Quick Battle","Custom Battle"} do
        local detail=if i==1 then "Standard presets" else "Team lineups"
        local exact=string.find(searchKey(name.." "..detail),query,1,true)
        if not exact and not (i==1 and #presets>0) then continue end
        local row={name=name,detail=detail,icon=if i==1 then "battle" else "group",
            action="module"..i,module=i,size=if not exact then presets[1].index else nil}
        table.insert(rows,row)
        if c.module==i then chosen=row end
    end
    return rows,chosen
end

-- Modules choose an equipment sequence for each team. A normal team
-- loadout remains the default and shortcuts always use that loadout.
function Catalogue.lineups(c,side)
    local choices={{"lineup"..side.."_1","LOADOUT",c.matchup[side]==1}}
    for j=1,#presetOrder+#Catalogue.slots do
        local i=presetOrder[j] or (#templates+j-#presetOrder)
        local item=Catalogue.template(c,i)
        if item and item.composition then
            table.insert(choices,{"lineup"..side.."_"..i,item[2],c.matchup[side]==i})
        end
    end
    return choices
end

-- Freeze the composition before the first terrain probe. Retrying a
-- blocked position must keep its role, gun and armor, even with 40 slots.
function Catalogue.battleKits(c,side,kit)
    local item=c and Catalogue.template(c,c.matchup[side])
    if not item or not item.composition then return {table.clone(kit)} end
    local result={}
    for i,m in item.composition.members do result[i]=table.clone(m) end
    return result
end

-- Copy the visible choice only. Search can hide a stale selection.
-- Neither editing a draft nor replacing a slot mutates previous recipes.
function Catalogue.draft(c,kit)
    kit=Catalogue.kit(c,kit)
    local _,chosen=Catalogue.rows(c,kit)
    local item=chosen and Catalogue.template(c,chosen.index)
    local team=item and item.composition
    local slot=1
    if chosen and chosen.count then slot=chosen.index-#templates
    else
        for i=1,#Catalogue.slots do
            if not c.saved[i] then slot=i break end
        end
    end
    local members={}
    for i=1,5 do
        local original=team and team.members[i]
        members[i]=if original then table.clone(original) else {role=c.role,gun=kit.gun,armor=kit.armor}
    end
    return {members=members,count=if item then item[4] else 3,at=1,slot=slot,
        formation=if team and team.formation then team.formation else "Block"}
end

function Catalogue.squadName(c,draft)
    if draft.name~=nil then return draft.name end
    local current=c.saved[draft.slot]
    return if current then current[2] else Catalogue.slots[draft.slot]
end

function Catalogue.save(c,draft)
    if type(draft)~="table" then return false,"Invalid squad" end
    local slot,name=draft.slot,Catalogue.squadName(c,draft)
    if type(name)=="string" and #name<=Catalogue.nameLimit then
        name=name:gsub("^ +",""):gsub(" +$","")
        if name=="" then name=Catalogue.slots[slot] end
    end
    local item,reason=Templates.recipe(c.saved,draft,name)
    if not item then return false,reason end
    if c.store then
        local ok,why=Templates.commit(c.store,slot,item)
        if not ok then return false,why end
    end
    c.saved[slot]=item
    local visible=false
    for _,m in item.composition.members do
        if supports(c,m.role) then visible=true break end
    end
    Catalogue.browse(c,2,if visible then c.collection else 1,nil,true)
    c.index=#templates+slot
    local rows,chosen=Catalogue.rows(c)
    c.offset=Catalogue.lastOffset(table.find(rows,chosen))
    return true
end

return Catalogue
