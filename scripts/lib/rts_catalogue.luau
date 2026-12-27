-- The catalogue only describes prospective placements. Teams and diplomacy
-- belong to the field. Browsing must never edit actors or their templates.
local I=require("rts_infantry")
local L=require("rts_loadout")
local Catalogue={}
Catalogue.collections={
    {name="All factions",roles={1,2,3,4,5,6,7,8,9,10,11,12}},
    {name="Police",roles={2,3}},
    {name="Mafia",roles={4}},
    {name="Security",roles={1,9,10}},
    {name="Cartel",roles={6}},
    {name="Dealer",roles={5}},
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

function Catalogue.new()
    return {side=1,tab=1,collection=1,vehicles=false,offset=0,query="",role=1,index=1}
end

local function supports(c,role)
    return table.find(Catalogue.collections[c.collection].roles,role)~=nil
end

function Catalogue.browse(c,tab,collection,vehicles)
    c.tab,c.collection=tab or c.tab,collection or c.collection
    c.vehicles=if vehicles~=nil then vehicles else c.vehicles
    if not supports(c,c.role) then c.role=Catalogue.collections[c.collection].roles[1] end
    c.index=if c.tab==3 then 5 elseif c.tab==2 then 2 elseif c.vehicles then 4 else 1
    c.query,c.offset,c.scroll="",0,0
end

function Catalogue.role(c,role)
    if not supports(c,role) then c.collection=1 end
    c.role=role
end

-- Search accepts letters, digits and spaces. Match PD90 to PD-90 and
-- Duke556 to Duke 556 without editing the displayed query or kit names.
local function searchKey(text)
    return (string.upper(text):gsub("[^A-Z0-9]",""))
end

-- Values in the list include their exact placement identity. Search also
-- considers the real equipment in mixed templates, including secondary roles.
function Catalogue.rows(c,kit)
    local rows,chosen={},nil
    local query=searchKey(c.query)
    local function row(index,role)
        local item=templates[index]
        local mixed=item.composition
        local name=if role then I.roles[role].name else item[2]
        local gun=if index<=3 then L.guns[kit.gun].name else nil
        local detail=if mixed then mixed.detail elseif item[5] then "Blue and Red"
            elseif index==4 then "Up to 6 seats" else gun
        local tags=name.." "..detail
        if mixed then
            local match=false
            for _,m in mixed.members do
                if supports(c,m.role) then match=true end
                tags..=" "..I.roles[m.role].name.." "..L.guns[m.gun].name
            end
            if not match then return end
        elseif index==2 or index==3 then
            tags..=" "..I.roles[c.role].name
        end
        if query~="" and not string.find(searchKey(tags),query,1,true) then return end
        local entry={index=index,role=role,name=name,gun=gun,detail=detail,icon=item[3],
            action=if role and role~=1 then "role"..role else "pick"..index}
        table.insert(rows,entry)
        if index==c.index and (not role or role==c.role) then chosen=entry end
    end
    if c.tab==3 then
        for i=5,10 do row(i) end
    elseif c.tab==2 then
        row(2) row(3)
        for i=11,#templates do row(i) end
    elseif c.vehicles then
        row(4)
    else
        for _,role in Catalogue.collections[c.collection].roles do row(1,role) end
    end
    return rows,chosen
end

return Catalogue
