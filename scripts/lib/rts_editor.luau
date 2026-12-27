-- Only UI state is changed by drawing. Validate the same records again
-- before applying personnel, transport, faction or planned-spawn settings.
local I=require("rts_infantry")
local R=require("rts_roster")
local L=require("rts_loadout")
local B=require("rts_battle")
local Motor=require("rts_transport")
local F=require("rts_factions")
local Catalogue=require("rts_catalogue")
local Editor={}
local kits={
    {name="Guard",gun=1,armor=0},
    {name="Patrol",gun=2,armor=25},
    {name="Assault",gun=3,armor=50},
    {name="Support",gun=5,armor=100},
}
local formations=Catalogue.formations
local white,dim,gold={0.95,0.95,0.91},{0.72,0.73,0.69},{0.94,0.75,0.28}
local heading,ink={0.37,0.30,0.11},{0.07,0.08,0.06}
local function snapshot(e,u)
    e.formation,e.pace=u.formation or "Block",u.pace or "Run"
    e.role,e.gun,e.armor=u.role or 1,u.gun or 1,u.armor
    e.free=if u.rampage then "Rampage" elseif u.freeFire then "Free fire" else "Diplomacy"
end

function Editor.open(s,r,q,kind)
    local e={side=s.catalog.side,kind=kind}
    if kind=="builder" then
        if s.catalog.tab~=2 or s.layout or r.cleaning or F.locked(r) then return end
        e.draft=Catalogue.draft(s.catalog,s.kits[e.side])
    elseif kind=="factions" then
        if F.locked(r) or r.cleaning or R.busy(r) or s.layout then return end
        e.sides,e.relations=r.sides,table.clone(r.relations)
        e.minimum=2
        for _,list in {r.units,r.vehicles} do for _,unit in list do e.minimum=math.max(e.minimum,unit.side) end end
    elseif kind=="kit" then
        snapshot(e,s.kits[e.side])
        e.role=s.catalog.role or e.role
    else
        if not q.side or q.vans>1 or (q.vans>0 and q.foot>0) then return end
        e.van,e.side,e.troops=q.van,q.side,q.troops
        if e.van then
            local v=e.van
            if v.engineKnown and v.engine~=nil then e.engine=if v.engine then "On" else "Off" end
            e.pace=if v.cautious then "Cautious" else "Normal"
        else
            snapshot(e,e.troops[1])
            for _,u in e.troops do
                local other={}
                snapshot(other,u)
                for _,k in {"gun","armor","role","formation","pace","free"} do
                    if e[k]~=other[k] then
                        if k=="armor" then e.mixedArmor=true end
                        e[k]=nil
                    end
                end
            end
        end
    end
    s.edit=e
end

local function settings(s,r,e)
    if e.van then
        Motor.configure(r,e.van,if e.engineChanged then e.engine=="On" else nil,e.pace=="Cautious",R.note)
    elseif e.kind=="factions" then
        if not F.locked(r) and not r.cleaning and not R.busy(r) and e.sides>=e.minimum then
            r.sides,r.relations,r.result,r.policyChanged=e.sides,e.relations,nil,true
            s.catalog.side=math.min(s.catalog.side,r.sides)
            s.commandSide=math.min(s.commandSide or 1,r.sides)
            s.rosterBank=1
            R.note(r,"Teams updated")
        end
    elseif e.kind=="kit" then
        s.kits[e.side]={role=e.role,gun=e.gun,armor=e.armor}
        Catalogue.role(s.catalog,e.role)
        R.note(r,"Template saved")
    else
        if e.moveChanged and not B.configure(r,e.troops,e.formation,e.pace) then
            R.note(r,"Selection unavailable")
            return
        end
        if e.fireChanged and not I.firePolicy(r,e.troops,e.free=="Free fire",e.free=="Rampage") then
            R.note(r,"Fire order unavailable")
            return
        end
        if e.gunChanged or e.armorChanged then
            if not L.apply(r,e.troops,if e.gunChanged then e.gun else nil,if e.armorChanged then e.armor else nil,R.note) then
                R.note(r,"Wait for equipment")
            end
        elseif e.fireChanged then R.note(r,e.free)
        elseif e.moveChanged then R.note(r,"Movement updated") end
    end
end

-- Builder actions operate on an isolated recipe. Only the second Save
-- for an occupied slot can replace it, and any edit disarms confirmation.
local function buildAction(s,r,e,a)
    if F.locked(r) or s.layout then s.edit=nil return end
    if type(a)~="string" then return end
    local d=e.draft
    if a=="saveSquad" then
        if s.catalog.saved[d.slot] and not e.replace then e.replace=true return end
        if Catalogue.save(s.catalog,d) then
            R.note(r,"Squad saved")
            s.edit=nil
        end
        return
    end
    e.replace=nil
    local kind,number=a:match("^draft(%a+)(%d+)$")
    local n=tonumber(number)
    local m=d.members[d.at]
    if kind=="Size" and n>=2 and n<=5 then d.count,d.at=n,math.min(d.at,n)
    elseif kind=="Member" and n>=1 and n<=d.count then d.at=n
    elseif kind=="Role" and I.roles[n] then m.role=n
    elseif kind=="Gun" and L.guns[n] then m.gun=n
    elseif kind=="Armor" and n<=5 then m.armor=if n==0 then nil else (n-1)*25
    elseif kind=="Shape" and formations[n] then d.formation=formations[n]
    elseif kind=="Slot" and Catalogue.slots[n] then d.slot=n end
end

function Editor.action(s,r,q,a)
    local e=s.edit
    if r.cleaning then s.edit=nil return end
    if a=="closeEdit" or a=="foldList" then
        if e.open then e.open=nil else s.edit=nil end
        return
    end
    if e.kind=="builder" then buildAction(s,r,e,a) return end
    if e.troops then
        if e.van~=q.van or #e.troops~=#q.troops or not q.side then s.edit=nil return end
        for i,u in e.troops do if u~=q.troops[i] then s.edit=nil return end end
    end
    if type(a)=="string" and a:sub(1,4)=="drop" then
        e.open=a:sub(5)
        return
    end
    if a then e.open=nil end
    if a=="apply" then
        settings(s,r,e)
        s.edit=nil
    elseif type(a)=="string" then
        local index=tonumber(a:match("^model(%d+)$"))
        local n=tonumber(a:match("^count(%d+)$"))
        local first,second,level=a:match("^pair(%d)(%d)(%d)$")
        if e.kind=="factions" then
            if n and n>=e.minimum and n<=4 then e.sides=n
            elseif first then F.set(e,tonumber(first),tonumber(second),tonumber(level)) end
        elseif index and e.kind=="kit" and I.roles[index] then e.role=index
        elseif a:sub(1,3)=="set" then
            local v=a:sub(4)
            if v=="Off" or v=="On" then e.engine,e.engineChanged=v,true
            elseif v=="Run" or v=="Walk" or v=="Normal" or v=="Cautious" then e.pace,e.moveChanged=v,true
            elseif table.find(formations,v) then
                if #e.troops>1 then
                    local ok=B.reform(r,s,e.troops,v,e.pace)
                    if not ok then e.notice="No clear formation" return end
                    e.notice=r.status
                end
                e.formation,e.moveChanged=v,true
            elseif v=="Free fire" or v=="Diplomacy" or v=="Rampage" then e.free,e.fireChanged=v,true
            elseif not F.locked(r) and not r.equip then
                for i,gun in L.guns do
                    if v==gun.name then e.gun,e.gunChanged=i,true return end
                end
                for _,kit in kits do
                    if v==kit.name then
                        e.gun,e.armor,e.gunChanged,e.armorChanged=kit.gun,kit.armor,true,true
                        return
                    end
                end
                local armor=tonumber(v:match("^(%d+)%%$"))
                if armor and armor<=100 then e.armor,e.armorChanged=armor,true end
            end
        end
    end
end

local function diplomacy(g,e,x,y,w,colors,names)
    g.text("TEAMS",x+20,y+82,18,dim,0)
    for n=2,4 do
        g.btn(if n>=e.minimum then "count"..n else 0,x+229+(n-2)*172,y+68,164,46,tostring(n),e.sides==n)
    end
    g.text("RELATIONSHIPS",x+20,y+147,17,dim,0)
    local row=0
    for a=1,e.sides-1 do
        for b=a+1,e.sides do
            local top=y+184+row*57
            g.text(names[a],x+20,top+12,17,colors[a],0)
            g.text(names[b],x+124,top+12,17,colors[b],0)
            for i,t in {"Ally","Neutral","Enemy"} do
                local level=2*i-1
                g.btn("pair"..a..b..level,x+229+172*(i-1),top,164,44,t,F.get(e,a,b)==level,nil,17)
            end
            row+=1
        end
    end
    g.text("Applies to both sides",x+w/2,y+534,17,dim)
end

local function armorLabel(value)
    return if value==nil then "STOCK" else value.."%"
end

local function builder(g,e)
    local d=e.draft
    local w,h=1040,684
    local x,y=(g.w-w)/2,(g.h-h)/2
    local left,right=x+22,x+462
    g.hit(0,0,g.w,g.h,"closeEdit")
    g.box(0,0,g.w,g.h,ink,0.46)
    g.card(x,y,w,h)
    g.box(x+1,y+1,w-2,52,heading)
    g.text("SQUAD BUILDER",left,y+12,22,white,0)
    g.text("Edit a copy. Deployed troops keep their kit.",x+w-22,y+16,16,white,2)
    g.box(x+438,y+74,1,510,heading)
    g.text("SIZE",left,y+85,17,dim,0)
    for n=2,5 do
        g.btn("draftSize"..n,left+88+(n-2)*78,y+73,71,44,tostring(n),d.count==n,nil,18)
    end
    g.text("MEMBERS",left,y+141,17,dim,0)
    for i=1,d.count do
        local member=d.members[i]
        local top=y+173+(i-1)*63
        local hot=g.hit(left,top,393,56,"draftMember"..i)
        local selected=d.at==i
        g.box(left,top,393,56,if selected then heading else {0.16,0.17,0.15})
        if selected then g.box(left,top,4,56,gold) end
        g.text(string.format("%02d",i),left+14,top+16,17,if selected or hot then gold else dim,0)
        g.text(I.roles[member.role].name,left+54,top+16,17,if hot then gold else white,0)
        g.text(L.guns[member.gun].name,left+225,top+17,16,white,0)
        g.text(armorLabel(member.armor),left+379,top+17,15,dim,2)
    end
    g.text("SAVE AS",left,y+502,17,dim,0)
    for i,name in Catalogue.slots do
        g.btn("draftSlot"..i,left+133*(i-1),y+534,127,46,name,i==d.slot,nil,17)
    end
    local m=d.members[d.at]
    local function grid(label,top,items,cols,kind,selected)
        g.text(label,right,y+top,17,dim,0)
        local cell=564/cols
        for i,item in items do
            local name=if type(item)=="table" then item.name else item
            local id=if kind=="Armor" then i-1 else i
            g.btn("draft"..kind..id,right+cell*((i-1)%cols),y+top+32+math.floor((i-1)/cols)*48,
                cell-7,42,name,selected==i,nil,16)
        end
    end
    grid("APPEARANCE",72,I.roles,3,"Role",m.role)
    grid("PRIMARY",311,L.guns,3,"Gun",m.gun)
    g.text("Armor varies by model",x+w-22,y+452,15,dim,2)
    grid("BODY ARMOR",452,{"STOCK","0%","25%","50%","75%","100%"},6,"Armor",if m.armor==nil then 1 else m.armor/25+2)
    grid("FORMATION",540,formations,4,"Shape",table.find(formations,d.formation))
    g.box(left,y+624,w-44,1,heading)
    g.text(if e.replace then "Select again to replace" else "Saved until script reload",left,y+643,17,if e.replace then gold else dim,0)
    g.btn("closeEdit",x+w-370,y+632,165,43,"CANCEL",false,nil,17)
    g.btn("saveSquad",x+w-193,y+632,171,43,if e.replace then "REPLACE" else "SAVE",true,nil,17)
end

function Editor.draw(g,s,r,q,colors,names)
    local e=s.edit
    if e.kind=="builder" then builder(g,e) return end
    local kit=e.kind=="kit"
    local factions=e.kind=="factions"
    local van=e.van
    local w=if van then 636 else 766
    local h=if van then 347 elseif factions then 650 elseif kit then 475 else 587
    local x,y=(g.w-w)/2,(g.h-h)/2
    g.hit(0,0,g.w,g.h,"closeEdit")
    g.box(0,0,g.w,g.h,ink,0.25)
    g.card(x,y,w,h)
    g.box(x+1,y+1,w-2,50,heading)
    g.text(if van then "EDIT SHUTTLE" elseif factions then "DIPLOMACY" elseif kit then "SPAWN TEMPLATE" else "EDIT INFANTRY",x+20,y+11,21,white,0)
    if not factions then g.text(names[e.side],x+w-21,y+13,19,colors[e.side],2) end
    -- List rows use the same stable IDs as settings. Register the open
    -- list last, above the whole modal, so dismissals cannot apply a change
    -- or reach the game world on the same press.
    local popup
    local function choice(label,Y,values,value,enabled,prefix)
        local left,width=x+182,w-203
        local expanded=e.open==label and enabled
        local current=if prefix and value then values[value].name else value
        local hot=g.hit(left,Y,width,44,if enabled then "drop"..label else 0) and enabled
        local lit=hot or expanded
        local color=if not enabled then dim elseif lit then gold else white
        g.text(label,x+21,Y+12,16,if expanded then gold else dim,0)
        g.box(left,Y,width,44,if lit then gold else {0.23,0.24,0.21})
        g.box(left+1,Y+1,width-2,42,if expanded then heading else {0.15,0.16,0.14})
        g.text(current or (if label=="LOADOUT" then "CUSTOM" elseif enabled then "MIXED" else "UNAVAILABLE"),
            left+17,Y+10,18,color,0)
        g.icon("collapse",left+width-24,Y+22,21,color,"v")
        if not expanded then return end
        popup=function()
            local row=if #values>8 then 36 else 41
            local height=#values*row+8
            local top=if Y+47+height<=g.h-12 then Y+47 else math.max(12,Y-height-3)
            g.hit(0,0,g.w,g.h,"foldList")
            g.box(left-2,top-2,width+4,height+4,ink)
            g.box(left,top,width,height,gold)
            g.box(left+1,top+1,width-2,height-2,ink)
            for i,item in values do
                local t=if type(item)=="table" then item.name else item
                local id=if prefix then prefix..i else "set"..t
                local v=top+4+(i-1)*row
                local hover=g.hit(left+4,v,width-8,row,id)
                if hover or t==current then
                    g.box(left+4,v,width-8,row,if hover then heading else {0.22,0.23,0.19})
                end
                if t==current then g.box(left+5,v+8,4,row-16,gold) end
                g.text(t,left+17,v+10,17,if hover or t==current then gold else white,0)
            end
        end
    end
    local allow=true
    if van then
        allow=not (van.trip or van.pending or van.unload or van.borrowed or F.locked(r))
        g.text(if van.borrowed then "PARKED CAR" else "Vapid Shuttle",x+20,y+69,21,white,0)
        g.text(q.state or "UNAVAILABLE",x+w-22,y+70,18,dim,2)
        choice("ENGINE",y+112,{"Off","On"},e.engine,allow and van.engineKnown and van.engine~=nil)
        choice("DRIVING",y+168,{"Normal","Cautious"},e.pace,allow)
        g.text(if van.borrowed then "Read only" elseif allow then "Speed applies to the next drive" else "Park to change settings",x+w/2,y+228,17,dim)
    elseif factions then diplomacy(g,e,x,y,w,colors,names)
    else
        local editable=not (F.locked(r) or r.equip)
        if kit then choice("APPEARANCE",y+70,I.roles,e.role,true,"model")
        else
            g.text(if e.role then I.roles[e.role].name else "MIXED",x+20,y+68,20,white,0)
            g.text(string.format("%d",#q.troops),x+w-30,y+68,19,white,2)
        end
        local Y=y+(if kit then 131 else 110)
        local preset
        for _,k in kits do if e.gun==k.gun and e.armor==k.armor then preset=k.name end end
        choice("LOADOUT",Y,kits,preset,editable)
        choice("PRIMARY",Y+55,L.guns,if e.gun then L.guns[e.gun].name else nil,editable)
        choice("BODY ARMOR",Y+110,{"0%","25%","50%","75%","100%"},if e.armor then e.armor.."%" elseif not e.mixedArmor then "STOCK" else nil,editable)
        if kit then
            g.text("Applies to new infantry on this side",x+w/2,Y+186,17,dim)
        else
            choice("ENGAGEMENT",Y+165,{"Diplomacy","Free fire","Rampage"},e.free,editable)
            choice("SPEED",Y+220,{"Walk","Run"},e.pace,true)
            choice("FORMATION",Y+275,formations,e.formation,true)
            g.text(e.notice or (if #e.troops>1 then "Formation changes move the squad immediately" else "Formation used on squad orders"),x+w/2,Y+338,16,gold)
            g.text(if e.free=="Rampage" then "Targets nearby civilians, police and other teams"
                elseif e.free=="Free fire" then "Attacks other RTS teams, including allies"
                else "Engage hostile teams only",x+w/2,Y+369,16,dim)
        end
    end
    g.btn("closeEdit",x+15,y+h-62,165,46,"CANCEL")
    g.btn(if allow then "apply" else 0,x+w-180,y+h-62,165,46,"APPLY",allow)
    if popup then popup() end
end

return Editor
