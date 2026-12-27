-- Zeus / Defilade editor. One normalized hit map per presented frame.
-- Rendering uses cached data only. Region payloads preserve actual unit
-- references, even when a list shrinks between press and release.
local Motor=require("rts_transport")
local Map=require("rts_map")
local Preview=require("rts_preview")
local Factions=require("rts_factions")
local Editor=require("rts_editor")
local I=require("rts_infantry")
local Loadout=require("rts_loadout")
local Hud={pageSize=5}
local ink={0.075,0.079,0.062}
local panel={0.125,0.133,0.114}
local raised={0.188,0.196,0.168}
local border={0.397,0.392,0.325}
local white={0.949,0.945,0.91}
local dim={0.71,0.718,0.678}
local gold={0.94,0.75,0.28}
local accent={0.54,0.383,0.063}
local blue,red={0.29,0.65,0.91},{0.886,0.388,0.345}
local green={0.61,0.87,0.38}
local marks={blue,red,{0.37,0.85,0.48},{0.78,0.57,1}}
local teams={"BLUE","RED","GREEN","VIOLET"}
local compass={"N","NE","E","SE","S","SW","W","NW"}

-- id, title, icon, count. The final category stages both sides at the
-- current camera. Group templates create one selectable squad on completion.
Hud.templates={
    {"guard","Security  /  K17","person",1},
    {"team","Infantry team (3)","group",3},
    {"squad","Infantry squad (5)","group",5},
    {"van","Vapid Shuttle","transport",1},
}
local sizes={3,5,10,20,30,40}
local presets={4,5,6,12,17,18}
for i,n in sizes do
    table.insert(Hud.templates,{"preset"..n,n.."v"..n,"battle",n,presets[i]})
end
-- Keep existing template indices stable for hotkeys and saved UI actions.
local groups={2,3}
for i,team in Loadout.compositions do
    table.insert(Hud.templates,{"mixed"..i,team.name,"group",#team.members,composition=team})
    table.insert(groups,#Hud.templates)
end
local categories={
    {"Infantry",{1}},{"Groups",groups},{"Transport",{4}},{"Battle presets",{5,6,7,8,9,10}}
}
function Hud.init(s)
    s.drawer=true
    s.kits={}
    for i=1,4 do s.kits[i]={role=1,gun=1} end
    s.rosterBank=1
    s.catalog={side=1,index=1,fold={},offset=0,query=""}
end

function Hud.hit(s,u,v)
    if not s.regions or not u then return end
    for i=#s.regions,1,-1 do
        local a=s.regions[i]
        if u>=a[1] and u<=a[3] and v>=a[2] and v<=a[4] then return a[5] end
    end
end

-- Called at input delivery with the last displayed cursor. Even an empty
-- part of a visible panel owns the wheel. Never leak it back to the camera.
function Hud.wheel(s,steps)
    if s.debug then return false end
    if s.map then Map.wheel(s,steps) return true end
    if s.button~=nil then return true end
    local u,v=s.displayU,s.displayV
    if not u or Hud.hit(s,u,v)==nil then return false end
    local a=s.drawnDrawer
    if a and u>=a[1] and u<=a[3] and v>=a[2] and v<=a[4] and not s.edit then
        local c=s.catalog
        c.scroll=(c.scroll or 0)-steps
        local delta=math.modf(c.scroll)
        c.scroll-=delta
        c.offset=math.clamp(c.offset+delta,0,a.max)
    end
    return true
end

local function canvas(ui,s,w,h)
    local k=math.min(h/1080,w/1520)
    local W,H=w/k,h/k
    local g={k=k,w=W,h=H,drawerW=math.clamp(W*0.188,324,550),areas={},ui=ui}
    local mx,my=s.u*W,s.v*H
    function g.hit(x,y,ww,hh,id)
        local a={x/W,y/H,(x+ww)/W,(y+hh)/H,id or 0}
        table.insert(g.areas,a)
        return mx>=x and mx<=x+ww and my>=y and my<=y+hh,a
    end
    function g.box(x,y,ww,hh,c,a)
        if ww<=0 or hh<=0 then return end
        ui.draw_rect(x*k,y*k,ww*k,hh*k,c[1],c[2],c[3],a or 1)
    end
    function g.text(t,x,y,size,c,align)
        local a=align or 1
        if ui.draw_text_px and ui.draw_text_px(x*k,y*k,t,size*k,c[1],c[2],c[3],1,2,a)~=false then return end
        ui.draw_text((x-a*#t*size*0.24)*k,y*k,t,c[1],c[2],c[3],1)
    end
    function g.icon(key,x,y,size,c,fallback)
        if ui.badge and ui.badge(key,x*k,y*k,size*k,{c[1]*255,c[2]*255,c[3]*255,1}) then return end
        if fallback then g.text(fallback,x,y-11,17,c) end
    end
    function g.card(x,y,ww,hh)
        local _,a=g.hit(x,y,ww,hh)
        g.box(x,y,ww,hh,border,0.94)
        g.box(x+1,y+1,ww-2,hh-2,ink,0.94)
        return a
    end
    function g.btn(id,x,y,ww,hh,name,active,icon,size)
        local hot=g.hit(x,y,ww,hh,id) and id~=0
        local c=if id==0 then dim elseif hot then gold else white
        local fill=if active then accent elseif hot then raised else ink
        if g.compact and not active and not hot then
            g.box(x,y,ww,hh,raised,0.96)
        else
            g.box(x,y,ww,hh,if active or hot then gold else border,0.94)
            g.box(x+1,y+1,ww-2,hh-2,fill,0.97)
        end
        if icon then g.icon(icon,x+23,y+hh/2,27,c) end
        local font=size or 19
        g.text(name,x+ww/2+(if icon then 13 else 0),y+(hh-font*1.3)*0.5,font,if active then white else c)
    end
    return g
end

local function selectSide(side)
    return if side<=2 then 9+side else "all"..side
end

local function catalogue(g,s,r,totals,canPlace,canStage)
    local c=s.catalog
    local w=g.drawerW
    local h=math.min(g.h-24,1056)
    local x,y=g.w-w-12,12
    local area=g.card(x,y,w,h)
    local a=x+14
    local width=w-28
    g.box(x+1,y+1,w-2,48,panel)
    local fold=g.hit(x,y,w,49,"units")
    g.text("UNITS",a+5,y+10,23,if fold then gold else white,0)
    g.icon("collapse",x+w-34,y+24,24,white,"-")
    local wide=r.sides==2
    local part=(width+6)/r.sides
    for side=1,r.sides do
        local bx=a+(side-1)*part
        g.btn("side"..side,bx,y+60,part-6,42,teams[side],c.side==side,nil,if wide then 19 else 15)
        g.box(bx+3,y+98,part-12,4,marks[side])
    end
    local kit=s.kits[c.side]
    local hot=g.hit(a,y+116,width-38,41,"search")
    g.box(a,y+116,width,41,if s.typing or hot then gold else border)
    g.box(a+1,y+117,width-2,39,panel)
    g.icon("lens",a+19,y+136,24,dim,"?")
    g.text(if #c.query==0 and not s.typing then "Search units" else c.query..(if s.typing then "_" else ""),
        a+41,y+124,18,if s.typing then white else dim,0)
    if #c.query>0 or s.typing then
        g.text("X",a+width-19,y+124,18,if g.hit(a+width-38,y+116,38,41,"clearSearch") then gold else white)
    end
    local list={}
    for i,cat in categories do
        local first=#list
        local match=string.find(string.upper(cat[1]),c.query,1,true)
        for _,j in cat[2] do
            local item=Hud.templates[j]
            if j==1 then
                for k,role in I.roles do
                    local name=if k==1 then item[2] else role.name
                    if match or string.find(string.upper(name),c.query,1,true) then
                        if #list==first then table.insert(list,-i) end
                        if not c.fold[i] then table.insert(list,100+k) end
                    end
                end
            elseif match or string.find(string.upper(item[2]),c.query,1,true)
                or (item.composition and string.find(string.upper(item.composition.detail),c.query,1,true)) then
                if #list==first then table.insert(list,-i) end
                if not c.fold[i] then table.insert(list,j) end
            end
        end
    end
    local base=y+170
    local foot=y+h-266
    local row=38
    local amount=math.floor((foot-base-38)/row)
    area.max=math.max(0,#list-amount)
    s.drawnDrawer=area
    c.offset=math.clamp(c.offset,0,area.max)
    if #list==0 then g.text("No matching units",a+10,base+8,18,dim,0) end
    for i=c.offset+1,math.min(c.offset+amount,#list) do
        local j=list[i]
        local top=base+(i-1-c.offset)*row
        local role=if j>100 then j-100 else nil
        if role then j=1 end
        local inside=g.hit(a,top,width,row-2,if j<0 then "fold"..(-j) elseif not canPlace then 0 elseif role and role>1 then "role"..role else "pick"..j)
        if j<0 then
            local closed=c.fold[-j]
            g.icon(if closed then "right" else "collapse",a+15,top+18,19,white,if closed then ">" else "-")
            g.text(categories[-j][1],a+36,top+4,21,if inside then gold else white,0)
        else
            local item=Hud.templates[j]
            local active=j==c.index and (not role or role==kit.role)
            if active or inside then
                g.box(a,top,width,row-2,if active and (s.spawn or item[5]) then accent else raised)
            end
            if not (g.compact and item[5]) then g.icon(item[3],a+53,top+18,26,if item.composition and not active then gold else white) end
            g.text(if role then I.roles[role].name else item[2],a+(if g.compact and item[5] then 43 else 81),top+6,19,white,0)
            if item[5] then g.text(tostring(j-1),a+width-16,top+7,17,dim,2) end
        end
    end
    if area.max>0 then
        g.btn(if c.offset>0 then "up" else 0,a,foot-40,57,33,"UP",false,nil,15)
        g.text("Scroll catalogue",x+w/2,foot-34,16,dim)
        g.btn(if c.offset<area.max then "down" else 0,a+width-57,foot-40,57,33,"DN",false,nil,15)
    end
    local item=Hud.templates[c.index]
    local preset=item[5]
    local allow=if preset then canStage else canPlace
    g.box(a,foot,width,1,border)
    g.icon(item[3],a+33,foot+51,58,white)
    local infantry=c.index<=3
    g.text(if c.index==1 then I.roles[kit.role].name else item[2],a+82,foot+14,20,white,0)
    local detail=if preset then "Blue and Red" elseif item.composition then item.composition.detail
        elseif infantry then Loadout.guns[kit.gun].name else teams[c.side]
    g.text(detail,a+82,foot+51,if item.composition then 15 else 18,if preset then dim else marks[c.side],0)
    if infantry then g.btn(if canPlace then "kit" else 0,a+width-122,foot+45,120,38,"LOADOUT",false,nil,16) end
    local placing=s.spawn and c.index==s.placeIndex and c.side==s.side
    if preset then
        g.btn(if allow then "deploy" else 0,a+22,foot+96,width-44,48,"STAGE BATTLE",allow)
        g.text(if canStage then "At camera centre" else "Clear field first",x+w/2,foot+152,17,dim)
    else
        local line=if r.cleaning then "Resetting" elseif s.layout then "Deploying"
            elseif placing then "Click ground to place" else "Choose a unit above"
        g.text(line,x+w/2,foot+105,19,if placing then gold else white)
        if placing then
            g.text(if s.fromDrawer then "Shift to repeat" else "RMB / Esc    Cancel placing",x+w/2,foot+143,17,dim)
        end
    end
    g.box(a,foot+193,width,1,border)
    for side=1,r.sides do
        local X=a+8+(side-1)*width/r.sides
        g.box(X,foot+211,18,18,marks[side])
        if wide then g.text(teams[side],X+29,foot+208,19,white,0) end
        g.text(string.format("%02d",totals[side]),X+width/r.sides-16,foot+208,18,white,2)
    end
end

local function live(u)
    return u.ready and u.pos and not u.dead and not u.gone
end
local function activity(u)
    if u.ride then return if u.ride.phase=="aboard" then "ABOARD" elseif u.ride.phase=="leaving" then "UNLOADING" else "BOARDING" end
    if u.street then return "RAMPAGE" end
    if u.target then return "ATTACKING" end
    if u.advance then return "ATTACK MOVE" end
    if u.move then return "MOVING" end
    if u.inside then return "INSIDE" end
    if u.holstered then return "HOLSTERED" end
    return "READY"
end

function Hud.list(r,side)
    local result={}
    for _,v in r.vehicles do
        if v.side==side and live(v) then table.insert(result,v) end
    end
    for _,u in r.units do
        if u.side==side and live(u) then table.insert(result,u) end
    end
    return result
end

-- Snapshot what is actually alive, including a selected empty vehicle.
function Hud.selection(r)
    local q={troops={},groups={},hp=0,max=0,vans=0,foot=0,seated=false}
    local groups={}
    for _,u in r.units do
        if u.team and live(u) then
            local team=groups[u.team]
            if not team then
                team={tag=u.team,count=0,selected=0}
                table.insert(q.groups,team)
                groups[u.team]=team
            end
            team.count+=1
            if u.selected then
                team.selected+=1
                q.grouped=true
            end
        end
        if not u.selected or not live(u) then continue end
        table.insert(q.troops,u)
        if #q.troops==1 then q.role=u.role q.gun=u.gun
        else
            if q.role~=u.role then q.role=nil end
            if q.gun~=u.gun then q.gun=nil end
        end
        q.side=u.side
        q.hp+=u.hp or 0
        q.max+=u.maxHp or 0
        local state=activity(u)
        if not u.ride then q.foot+=1 else q.seated=true end
        if u.inside and not u.ride then q.inside=true end
        q.state=if not q.state or q.state==state then state else "MIXED"
    end
    for _,v in r.vehicles do
        if not live(v) then continue end
        if Motor.selected(v) then
            if next(v.seats) then q.seated=true end
            q.vans+=1
            q.van=q.van or v
            q.side=v.side
        end
    end
    if q.vans==1 and q.foot==0 then
        local v=q.van
        q.state=if v.unload then "UNLOADING" elseif v.pending then "DRIVE QUEUED"
            elseif v.originalDriver then "HIJACKING" elseif v.trip then "DRIVING" elseif not next(v.seats) then "EMPTY"
            elseif not v.seats[-1] then "NO DRIVER" elseif v.crew and (v.aboard or 0)<v.crew then "BOARDING"
            elseif v.seats[-1].ride.phase=="aboard" then "DRIVER READY" else "BOARDING"
    end
    for _,team in q.groups do
        if team.selected==team.count and team.count==#q.troops then q.team=team.tag end
    end
    return q
end

local function toolbar(g,s,r,q,totals)
    local function tab(id,x,width,t,active)
        g.btn(id,x,12,width,42,t,active)
    end
    tab("menu",15,90,"MENU",not s.minimal)
    tab("units",113,100,"UNITS",s.drawer)
    tab(if s.layout or r.cleaning then 0 else "map",221,94,"MAP   M")
    tab("sites",323,134,"LOCATIONS",s.menu=="sites")
    tab("battles",465,111,"BATTLES",s.menu=="battles")
    tab(if Factions.locked(r) or r.cleaning or r.job or r.equip or s.layout or #r.queue>0 then 0 else "factions",584,129,"FACTIONS",s.edit and s.edit.kind=="factions")
    tab(8,721,105,"RESET")
    local edge=if s.drawer then g.w-g.drawerW-28 else g.w-15
    local state=if r.cleaning then "RESETTING" elseif r.rampage then "RAMPAGE" elseif r.result then r.result elseif r.fighting then "LIVE"
        elseif s.layout then "DEPLOYING" elseif r.automatic then "AUTO" else "SETUP"
    g.card(edge-140,12,140,42)
    g.text(state,edge-70,21,18,if r.fighting or r.result then gold else white)
    local gps=s.gps and not (s.layout or r.cleaning or s.typing or s.edit)
    if gps then
        local width=math.min(249,edge-982)
        g.btn(21,834,12,width,42,"TELEPORT TO WAYPOINT",true,nil,if width<220 then 14 else 17)
    elseif not s.typing then
        g.text("V   GTA MAP",854,23,16,dim,0)
    end
    if edge>=(if gps then 1524 else 1448) and not g.compact then
        local start=s.origin or s
        local km=math.sqrt((s.x+s.east-start.x)^2+(s.y+s.north-start.y)^2)/1000
        local heading=(-math.deg(s.yaw))%360
        g.card(edge-432,12,283,42)
        g.text(compass[math.floor(heading/45+0.5)%8+1].." "..string.format("%03d",math.floor(heading+0.5)%360),edge-387,23,16,white)
        g.text(string.format("Z %.0f",s.eyeZ or s.z+s.height),edge-300,23,16,white)
        g.icon("pin",edge-242,33,21,dim)
        g.text(string.format("%.2f KM",km),edge-163,23,16,dim,2)
    end
    local wide=r.sides==2
    for side=1,r.sides do
        local c,num=marks[side],totals[side]
        local x=if side>2 then 124 else 15
        local y=68+(side-1)%2*49
        local w=if wide then 214 else 105
        local hot=g.hit(x,y,w,44,if num>0 then selectSide(side) else 0)
        g.box(x,y,w,44,if q.side==side then c else border)
        g.box(x+2,y+2,w-4,40,if hot and num>0 then raised else ink,0.97)
        if wide then g.icon("person",x+24,y+22,30,c) end
        g.text(teams[side],x+(if wide then 54 else 8),y+11,if wide then 19 else 15,white,0)
        g.text(string.format("%02d",num),x+w-(if wide then 21 else 8),y+10,if wide then 20 else 17,c,2)
    end
    g.btn("roster",15,166,214,38,"ROSTER",s.menu=="roster","group",17)
    if s.menu or s.help or s.edit then return end
    local y=214
    -- Page by group identity. Each rendered shortcut carries the actual
    -- group table, so a loss cannot redirect a click to its replacement.
    s.teamPages=math.max(1,math.ceil(#q.groups/4))
    s.teamPage=math.clamp(s.teamPage or 1,1,s.teamPages)
    for i=(s.teamPage-1)*4+1,math.min(#q.groups,s.teamPage*4) do
        local line=q.groups[i]
        local team=line.tag
        local c=marks[team.side]
        local hot=g.hit(15,y,214,40,team)
        g.box(15,y,214,40,if q.team==team then accent elseif hot then raised else ink,0.95)
        g.box(15,y,4,40,c)
        g.text("SQUAD",34,y+9,17,white,0)
        g.text(string.format("%02d",team.id),110,y+9,17,white,0)
        g.text(string.format("%02d",line.count),208,y+8,18,c,2)
        y+=43
    end
    if s.teamPages>1 then
        g.btn("teamNext",15,y,214,36,"NEXT",false,nil,16)
        y+=41
    end
    if not s.minimal then
        y+=8
        for _,item in {{"home","RECENTER"},{21,"WAYPOINT"},{16,"CONTROLS"},{9,"HIDE UI"},{"exit","EXIT RTS"}} do
            g.btn(item[1],15,y,214,36,item[2],false,nil,16)
            y+=39
        end
    end
end

local function menus(g,s,r,canStage)
    local which=if s.help then "help" else s.menu
    if not which then return end
    local x,y,w=15,216,362
    local function title(t,height)
        g.card(x,y,w,height)
        g.text(t,x+17,y+14,19,white,0)
        g.text("X",x+w-24,y+14,19,if g.hit(x+w-51,y,51,47,"closeMenu") then gold else dim)
        g.box(x+12,y+48,w-24,1,border)
    end
    if which=="help" then
        local lines={"WASD    Fly     Shift    Fast","Wheel    Zoom to cursor","MMB    Look around","R F    Tilt     Q E    Down / up",
            "Home    Recenter     C    Focus","Shift C    Follow or orbit","1  2    Place Blue or Red","0    Shuttle     3    Command","Drag    Select     RMB    Order",
            "RMB / Esc    Cancel placing","U    Unload     M    Map","G    Group     Shift G    Split","Ctrl G    Scan or enter","4 - 9    Battle presets","Hostiles fight on sight","Backspace    Reset field",
            "Shift H    Hide interface","F2 / End    Exit RTS"}
        title("CONTROLS",564)
        for i,v in lines do g.text(v,x+18,y+56+27*(i-1),18,white,0) end
    elseif which=="roster" then
        title("ROSTER",566)
        local top=y+56
        if r.sides>2 then g.btn("bank",x+150,y+6,141,35,if s.rosterBank==1 then "MORE SIDES" else "BACK",false,nil,15) end
        for side=s.rosterBank,math.min(r.sides,s.rosterBank+1) do
            local list=Hud.list(r,side)
            local last=math.max(1,math.ceil(#list/Hud.pageSize))
            local page=math.clamp(s.pages[side],1,last)
            s.pages[side]=page
            local hot=g.hit(x+12,top,w-24,40,selectSide(side))
            g.box(x+12,top,w-24,40,if hot then raised else panel)
            g.text(teams[side],x+22,top+8,19,marks[side],0)
            g.text("ALL",x+124,top+10,16,dim)
            if last>1 then
                g.text(string.format("%d/%d",page,last),x+w-110,top+10,16,white)
                g.btn(if side>2 then "next"..side else 12+side,x+w-72,top,58,40,"NEXT",false,nil,15)
            end
            local start=(page-1)*Hud.pageSize
            for i=start+1,math.min(start+Hud.pageSize,#list) do
                local u=list[i]
                local Y=top+42+(i-start-1)*40
                local active=u.selected or (u.transport and Motor.selected(u))
                if g.hit(x+12,Y,w-24,39,u) or active then g.box(x+12,Y,w-24,39,if active then accent else raised) end
                local label=if u.borrowed then "CAR" elseif u.transport then "SHUTTLE" elseif u.ride then (if u.ride.seat==-1 then "DRIVER" else "PASSENGER")
                    elseif u.inside then "INSIDE" elseif u.holstered then "HOLSTERED" else I.roles[u.role or 1].name
                g.text(string.format("%02d",u.id),x+26,Y+8,17,white,0)
                g.text(label,x+78,Y+8,17,white,0)
                if u.transport then
                    g.text((u.aboard or 0).." / "..(u.crew or math.min(6,(u.capacity or 5)+1)),x+w-23,Y+8,17,white,2)
                else
                    g.box(x+w-109,Y+17,82*math.clamp((u.hp or 0)/math.max(1,u.maxHp or 0),0,1),6,green)
                end
            end
            top+=251
        end
    elseif which=="sites" then
        title("LOCATIONS",382)
        for i,site in s.sites do
            g.btn(24+i,x+14,y+60+(i-1)*51,w-28,44,site.name,false,"pin")
        end
        g.btn(29,x+14,y+265,162,44,"PIN")
        g.btn(if s.pin then 30 else 0,x+186,y+265,162,44,"GO")
        g.btn(20,x+14,y+316,162,44,if s.scout then "SET FIELD" else "SCOUT",s.scout)
        g.btn(21,x+186,y+316,162,44,"WAYPOINT")
    elseif which=="battles" then
        title("BATTLE PRESETS",if r.sides>2 then 406 else 262)
        for i,n in sizes do
            g.btn(if canStage then presets[i] else 0,x+14+(i-1)%2*172,y+60+math.floor((i-1)/2)*51,162,44,n.."v"..n)
        end
        g.text(if canStage then "Blue and Red" else "Clear field first",x+w/2,y+220,18,dim)
        if r.sides>2 then
            g.box(x+12,y+258,w-24,1,border)
            g.text("ALL FACTIONS",x+17,y+276,18,white,0)
            for i,n in {3,5,10} do
                g.btn(if canStage then "multi"..n else 0,x+13+(i-1)*114,y+317,108,51,r.sides.." x "..n)
            end
        end
    end
end

local function healthColor(h)
    return if h<0.32 then red elseif h<0.65 then gold else green
end

local function inspector(g,s,q,alive,canBorrow)
    if not q.side then return end
    local x,y=15,g.h-252
    local n=#q.troops
    local van=if q.vans==1 and q.foot==0 then q.van else nil
    local c=marks[q.side]
    if not van and (n>1 or q.grouped) and not s.spawn and not s.layout and not s.pointOrder then
        g.btn(if n>1 and not q.team then "group" else 0,x,y-41,119,36,"G   GROUP",false,nil,16)
        g.btn(if q.grouped then "split" else 0,x+123,y-41,140,36,"SHIFT G   SPLIT",false,nil,16)
        g.btn(if n>1 and q.vans==0 then "edit" else 0,x+267,y-41,109,36,"FORM",false,nil,16)
    end
    if not van and q.foot>0 and q.vans==0 and not s.menu and not s.help and not s.pointOrder and not s.spawn
        and not s.layout and canBorrow then
        local gap=if n>1 or q.grouped then 82 else 41
        g.btn("parked",x,y-gap,186,36,"PARKED CAR",false,"transport",16)
        g.btn("hijack",x+190,y-gap,186,36,"HIJACK",false,"move",16)
    end
    g.card(x,y,376,238)
    g.text(if van and van.borrowed then "CAR" elseif van then "SHUTTLE" elseif q.team then "SQUAD" elseif q.role then I.roles[q.role].name else "INFANTRY",x+17,y+11,18,white,0)
    if q.team and not van then g.text(string.format("%02d",q.team.id),x+95,y+11,18,c,0) end
    if q.gun and not van then g.text(Loadout.guns[q.gun].name,x+168,y+13,14,dim) end
    g.text(string.format("%d / %d",n,alive),x+268,y+11,17,white,2)
    g.text("SELECTED",x+360,y+11,15,dim,2)
    g.box(x+15,y+44,346,1,border)
    if van then
        g.icon("transport",x+52,y+89,54,c,"VAN")
        g.text(if van.hijack then "CAR" elseif van.borrowed then "PARKED CAR" else "Vapid Shuttle",x+100,y+57,19,white,0)
        g.text(string.format("#%02d",van.id),x+351,y+57,18,dim,2)
        g.text(string.format("%d / %d",van.aboard or 0,van.crew or math.min(6,(van.capacity or 5)+1)),x+100,y+93,18,white,0)
        g.text("ABOARD",x+188,y+95,15,dim,0)
        if van.trip then g.text(string.format("%.0f M",van.trip.remaining),x+350,y+92,18,gold,2) end
    elseif n>5 then
        g.icon("group",x+60,y+91,64,c)
        g.text(string.format("%d",n),x+110,y+69,30,white,0)
        g.text("SELECTED",x+194,y+76,18,dim,0)
    else
        for i,u in q.troops do
            local cx=x+16+(i-0.5)*68.8
            local hp=math.clamp((u.hp or 0)/math.max(1,u.maxHp or 0),0,1)
            if g.hit(cx-32,y+47,64,88,u) then g.box(cx-32,y+47,64,88,raised) end
            g.icon("person",cx,y+72,39,white,"+")
            g.box(cx-20,y+95,40,5,border)
            g.box(cx-20,y+95,40*hp,5,healthColor(hp))
            g.text(tostring(u.id),cx,y+106,17,white)
        end
    end
    g.box(x+15,y+137,346,1,border)
    g.box(x+20,y+156,19,19,c)
    g.text(teams[q.side],x+51,y+153,18,white,0)
    g.text(q.state or "READY",x+130,y+154,16,white,0)
    g.btn(if q.vans>1 or (van and van.borrowed) or (q.foot>0 and q.vans>0) then 0 else "edit",x+282,y+147,80,36,"EDIT",s.edit~=nil,nil,16)
    local health=math.clamp(q.hp/math.max(q.max,1),0,1)
    g.text(if van then "CREW HP" else "HEALTH",x+18,y+197,16,dim,0)
    g.box(x+112,y+204,242,8,raised)
    if q.max>0 then g.box(x+112,y+204,242*health,8,healthColor(health)) end
end

local function notice(s,r,t)
    if r.cleaning then return r.status end
    if s.awaitGround then return "Loading destination" end
    if s.layout then
        local p=s.layout
        return string.format("Deploying   %d / %d",math.max(0,#r.units-(p.base or 0)),if p.group then p.n else p.n*p.factions)
    end
    if r.equip then return "Equipping "..#r.equip end
    if s.mapWarning then return s.mapWarning end
    if s.scout then return s.mapMessage end
    if r.search and not r.search.auto then return "Searching for doors" end
    if r.job or #r.queue>0 then return r.status end
    if r.noticeUntil and r.now<r.noticeUntil and r.status~=r.result then return r.status end
    if not t.point and s.pickNotice and s.pickNotice>s.age then return t.status end
    if s.roomView then return "Room view    /    C to return" end
    if s.tracking then return "Following   /   WASD to release" end
end

-- Use only cached survey and crossing data. A ready entrance is not proof
-- that anyone reached the room. Count only confirmed interior readbacks.
local function entryHint(r,q)
    if q.seated or q.foot==0 then return end
    local count,crossing,leaving=0,false,false
    for _,u in q.troops do
        if u.inside then count+=1 end
        local entry=u.move and u.move.entry
        if entry then crossing=true leaving=entry.exiting end
    end
    if crossing then
        return string.format(if leaving then "Outside   %d / %d" else "Inside   %d / %d",
            if leaving then q.foot-count else count,q.foot)
    end
    if r.search then
        if r.search.probe then return "Checking interior" end
        return if r.search.auto then "Scanning nearby doors" else "Searching for doors"
    end
    if r.door then
        if count==q.foot then return "Inside    /    Exit to leave" end
        if count>0 then return string.format("Inside   %d / %d",count,q.foot) end
        return if r.door.checked then "Walk-in route    /    Garrison" else "Door found    /    Garrison"
    end
    if r.survey and r.survey.reason then return r.survey.reason end
end

local function orders(g,s,r,q,t,totals)
    local right=if s.drawer then g.w-g.drawerW-26 else g.w-15
    local w=math.min(708,right-410)
    local x=math.clamp((g.w-w)/2,402,right-w)
    local mid=x+w/2
    local y=g.h-139
    local status=notice(s,r,t)
    if status then
        local text=if #status>47 then string.sub(status,1,44).."..." else status
        local width=math.clamp(26+#text*11,206,w)
        g.card(mid-width/2,y-49,width,39)
        g.text(text,mid,y-41,17,gold)
    end
    g.card(x,y,w,125)
    if s.spawn then
        local item=Hud.templates[s.placeIndex]
        g.text(teams[s.side],mid-145,y+10,18,marks[s.side])
        g.text(if s.placeIndex==1 then I.roles[s.kits[s.side].role].name else item[2],mid+30,y+10,19,white)
        g.btn(3,mid-129,y+39,258,44,"CANCEL",true)
        g.text(if s.fromDrawer then "Click ground    /    Shift to repeat    /    RMB to cancel"
            else "Click ground to place    /    RMB or Esc to cancel",mid,y+94,17,dim)
        return
    end
    local list={}
    local title,hint
    if s.pointOrder then
        title=s.pointOrder
        hint=if title=="ATTACK" then "Click an enemy marker    /    Esc to cancel"
            elseif title=="PICK CREW" then "Click or drag friendly infantry    /    Esc to cancel"
            elseif title=="HIJACK" then if s.carSearch then "Finding a stopped driver" else "Click a car or choose a nearby target"
            elseif title=="PARKED CAR" then "Click beside an empty parked car    /    Esc to cancel"
            elseif title=="BOARD" then "Click a friendly shuttle    /    Esc to cancel"
            else "Click a destination    /    Esc to cancel"
        list=if title=="HIJACK" and not s.carSearch then {
            {"nearDriver","NEAREST DRIVER"},{"nearEmpty","NEAREST CAR"},{3,"CANCEL"}
        } else {{3,"CANCEL"}}
    elseif q.side then
        if q.vans>0 and q.foot==0 then
            title="VEHICLE ORDERS"
            local v=q.van
            if v.seats[-1] and not v.unload then table.insert(list,{32,"DRIVE","move"}) end
            if q.vans==1 and not v.borrowed and not Factions.locked(r) and not v.trip and not v.unload and not next(v.seats) then
                table.insert(list,{"crew","PICK CREW","group"})
            end
            if next(v.seats) and not v.unload then table.insert(list,{24,"UNLOAD","leave"}) end
            hint=if not next(v.seats) then "Select infantry and right-click this shuttle"
                elseif v.unload then "Stopping and unloading"
                elseif v.breakIn then if v.forced then "Trying locked door" else "Approaching locked car"
                elseif v.pending then "Waiting for crew    /    U to cancel"
                elseif v.originalDriver then "Taking driver seat"
                elseif q.state=="BOARDING" then "Boarding    /    RMB to queue drive"
                else "RMB road to drive    /    U to unload"
        else
            title=if #q.troops>1 then "SQUAD ORDERS" else "UNIT ORDERS"
            list={{32,"MOVE","move"}}
            if q.foot>0 and not q.seated and not r.equip then
                table.insert(list,{"advance","ATTACK MOVE","target"})
            end
            local enemies=false
            for _,u in q.troops do
                for i=1,r.sides do if totals[i]>0 and Factions.hostile(r,u,i) then enemies=true break end end
                if enemies then break end
            end
            if not q.seated and enemies and not r.equip then table.insert(list,{"attack","ATTACK","target"}) end
            if not Factions.locked(r) then
                for _,v in r.vehicles do
                    if live(v) and not v.borrowed and v.side==q.side and not v.unload and not v.trip then
                        local chosen=q.vans==1 and q.van
                        local direct=chosen and chosen.ready and chosen.side==q.side and not chosen.gone
                        table.insert(list,{if direct then "boardDirect" else "board",if direct then "BOARD VAN" else "BOARD","transport"})
                        break
                    end
                end
                if #list<5 and q.foot>0 then
                    local inside=r.door~=nil
                    for _,u in q.troops do
                        if not u.ride and (not r.door or u.inside~=r.door.room) then inside=false break end
                    end
                    table.insert(list,{19,if inside then "EXIT" elseif r.search and not r.search.auto then "CANCEL" else "GARRISON","building"})
                end
            end
            hint=if not q.team and #q.troops>1 then "G to group    /    RMB to move"
                else "RMB to move or attack    /    Click ground to deselect"
            if not Factions.locked(r) then hint=entryHint(r,q) or hint end
        end
        if #list<5 and (q.inside or s.roomView) then
            table.insert(list,{15,if s.roomView then "OVERHEAD" else "ROOM VIEW","eye"})
        elseif #list<3 then table.insert(list,{15,"FOCUS","eye"}) end
        if #list<5 then table.insert(list,{31,if s.tracking then "RELEASE" else "FOLLOW","eye"}) end
    else
        title=if s.layout then "DEPLOYMENT" elseif s.scout then "SCOUT" else "FREE CAMERA"
        hint="WASD   Fly    Q / E   Down / Up    Wheel   Zoom    MMB   Look"
        if s.layout then list={{"cancelStage","CANCEL"}}
        else
            list={{"home","RECENTER","pin"},{29,"PIN"}}
            if totals[1]+totals[2]+totals[3]+totals[4]>0 then table.insert(list,{31,if s.tracking then "RELEASE" else "FOLLOW","eye"})
            else table.insert(list,{20,if s.scout then "SET FIELD" else "SCOUT","eye"}) end
            table.insert(list,{16,"HELP"})
        end
    end
    g.text(title,mid,y+7,17,white)
    local bw=math.min(201,(w-26-10*(#list-1))/#list)
    for i,btt in list do
        g.btn(if r.cleaning then 0 else btt[1],mid+(i-1-#list/2)*(bw+10)+5,y+37,bw,47,btt[2],
            btt[1]==31 and s.tracking,if bw<144 then nil else btt[3],if bw<120 then 13 elseif bw<160 then 15 else 18)
    end
    g.text(hint,mid,y+94,if w<605 then 15 else 17,dim)
end

local function world(g,s,r)
    local spent=0
    for _,v in r.vehicles do
        if not live(v) or not v.u or spent>=24 or v.u<0 or v.u>1 or v.v<0 or v.v>1 then continue end
        local x,y=v.u*g.w,v.v*g.h
        local selected=Motor.selected(v)
        if selected then
            g.icon("ring",x,y,61,gold)
            spent+=1
        end
        g.icon("car"..v.side,x,y,52,white,"VAN")
        spent+=1
        if next(v.seats) then
            g.box(x-21,y-45,42,21,ink)
            g.text(tostring(v.aboard or 0),x,y-44,16,white)
            spent+=2
        end
    end
    for _,u in r.responders or {} do
        if u.ready and not u.dead and not u.gone and u.x and u.x>0 and u.x<1 and u.y>0 and u.y<1 then
            local x,y=u.x*g.w,u.y*g.h
            g.box(x-39,y-12,78,24,ink,0.94)
            g.text("POLICE",x,y-10,15,gold)
        end
    end
    local d=r.door
    if d and d.u then
        g.box(d.u*g.w-18,d.v*g.h-18,36,36,ink)
        g.icon("building",d.u*g.w,d.v*g.h,29,gold,"+")
    end
end

function Hud.draw(ui,s,r,t,w,h,b,n,selected,totals)
    local g=canvas(ui,s,w,h)
    totals=totals or Factions.totals(r)
    if s.map then
        s.drawnDrawer=nil
        Map.draw(g,s,r,marks,teams,totals)
        s.regions=g.areas
        return
    end
    if s.spawn then Preview.draw(g,s,marks[s.side]) end
    g.compact=ui.budget and (b+n+totals[3]+totals[4]>=24 or #r.vehicles>2 or s.edit~=nil or r.sides>2)
    s.drawnDrawer=nil
    if not (s.hide and s.tracking) then world(g,s,r) end
    if s.hide then
        local mid=g.w/2
        g.card(mid-121,12,242,43)
        g.text("BLUE",mid-101,21,18,blue,0)
        g.text(tostring(b),mid-17,20,19,white,2)
        g.text(tostring(n),mid+17,20,19,white,0)
        g.text("RED",mid+101,21,18,red,2)
        if not s.tracking then g.btn(9,mid-109,g.h-62,218,44,"SHIFT H   EDITOR",false,nil,16) end
    else
        local q=Hud.selection(r)
        local canPlace=not (r.cleaning or Factions.locked(r) or s.layout)
        local canStage=canPlace and #r.units+#r.vehicles+#r.queue==0 and not r.job
        toolbar(g,s,r,q,totals)
        if s.drawer then catalogue(g,s,r,totals,canPlace,canStage) end
        if s.edit then
            Editor.draw(g,s,r,q,marks,teams)
        else
            menus(g,s,r,canStage)
            inspector(g,s,q,totals[q.side] or 0,canPlace and not r.equip)
            orders(g,s,r,q,t,totals)
        end
    end
    s.regions=g.areas
end

return Hud
