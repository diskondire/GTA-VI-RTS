-- Zeus / Defilade editor. One normalized hit map per presented frame.
-- Rendering uses cached data only. Region payloads preserve actual unit
-- references, even when a list shrinks between press and release.
local Motor=require("rts_transport")
local Orders=require("rts_orders")
local Map=require("rts_map")
local Preview=require("rts_preview")
local Factions=require("rts_factions")
local Editor=require("rts_editor")
local I=require("rts_infantry")
local Loadout=require("rts_loadout")
local Hud={pageSize=5}
local ink={0.040,0.048,0.041}
local panel={0.078,0.087,0.075}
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

local Catalogue=require("rts_catalogue")
local sizes,presets=Catalogue.sizes,Catalogue.presets
Hud.templates=Catalogue.templates

function Hud.init(s,saved)
    s.drawer,s.minimal=true,true
    s.kits={}
    for i=1,4 do s.kits[i]={role=1,gun=1} end
    s.rosterBank,s.commandSide=1,1
    s.catalog=Catalogue.new(saved)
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
    if s.button~=nil or s.popup or s.edit or s.typing then return true end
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
        if icon then
            -- Keep the dock's longest labels clear of the icon cell.
            if hh<=36 then g.icon(icon,x+17,y+hh/2,24,c)
            else g.icon(icon,x+23,y+hh/2,27,c) end
        end
        local font=size or 19
        g.text(name,x+ww/2+(if icon then 13 else 0),y+(hh-font*1.3)*0.5,font,if active then white else c)
    end
    return g
end

local function selectSide(side)
    return if side<=2 then 9+side else "all"..side
end

local function catalogue(g,s,r,canPlace,canStage)
    local c=s.catalog
    local w,h=g.drawerW,818
    local x,y=g.w-w-12,12
    local area=g.card(x,y,w,h)
    local a,width=x+14,w-28
    g.box(x+1,y+1,w-2,48,panel)
    local fold=g.hit(x,y,w,49,"units")
    g.text("CATALOGUE",a+5,y+10,23,if fold then gold else white,0)
    g.icon("collapse",x+w-34,y+24,22,white,"-")
    local part=(width+6)/3
    for i,name in Catalogue.tabs do
        local bx=a+(i-1)*part
        g.btn("tab"..i,bx,y+60,part-6,42,name,c.tab==i,nil,16)
        if c.tab==i then g.box(bx+2,y+99,part-10,3,marks[c.side]) end
    end
    local collection=Catalogue.collections[c.collection]
    if c.tab~=3 then
        local hot=g.hit(a,y+116,width,43,"collection")
        g.box(a,y+116,width,43,if hot or s.popup=="collection" then gold else border)
        g.box(a+1,y+117,width-2,41,ink)
        g.text("FACTION",a+13,y+126,16,dim,0)
        g.text(collection.name,a+110,y+125,18,white,0)
        g.icon("collapse",a+width-20,y+137,18,white,"v")
    else
        for side=1,2 do
            local top=y+116+(side-1)*52
            local id="army"..side
            local hot=g.hit(a,top,width,43,if not s.layout then id else 0)
            local index=c.matchup[side]
            local title=if index==1 then I.roles[s.kits[side].role].name else Catalogue.template(c,index)[2]
            g.box(a,top,width,43,if hot or s.popup==id then gold else border)
            g.box(a+1,top+1,width-2,41,ink)
            g.text(teams[side],a+12,top+11,16,marks[side],0)
            g.text(title,a+90,top+10,17,white,0)
            g.icon("collapse",a+width-20,top+21,18,white,"v")
        end
    end
    local searchY=y+(if c.tab==3 then 222 else 172)
    local hot=g.hit(a,searchY,width-39,40,"search")
    g.box(a,searchY,width,40,if s.typing or hot then gold else border)
    g.box(a+1,searchY+1,width-2,38,panel)
    g.icon("lens",a+19,searchY+20,22,dim,"?")
    local placeholder=if c.tab==3 then "Search modules" elseif c.tab==2 then "Search groups" elseif c.vehicles and c.tab==1 then "Search vehicles"
        elseif c.collection==1 then "Search units" else "Search "..collection.name
    g.text(if #c.query==0 and not s.typing then placeholder else c.query..(if s.typing then "_" else ""),
        a+39,searchY+8,if #c.query>13 then 14 else 17,if s.typing then white else dim,0)
    if #c.query>0 or s.typing then
        g.text("X",a+width-19,searchY+8,18,if g.hit(a+width-38,searchY,38,40,"clearSearch") then gold else white)
    end
    if c.tab==1 then
        g.btn("personnel",a,y+226,width/2-3,42,"PERSONNEL",not c.vehicles,nil,16)
        g.btn("vehicles",a+width/2+3,y+226,width/2-3,42,"VEHICLES",c.vehicles,nil,16)
    elseif c.tab==2 then
        g.btn("presets",a,y+226,part-6,42,"PRESETS",not c.library,nil,16)
        g.btn("saved",a+part,y+226,part-6,42,"SAVED",c.library,nil,16)
        g.btn(if canPlace then "build" else 0,a+2*part,y+226,part-6,42,"BUILD",false,nil,16)
    end
    local rows,chosen=Catalogue.rows(c,s.kits[c.side])
    local base,foot,row,amount=y+285,y+635,50,5
    area.max=math.max(0,#rows-amount)
    s.drawnDrawer=area
    c.offset=math.clamp(c.offset,0,area.max)
    if #rows==0 then
        local empty=c.library and not next(c.saved)
        local message=if empty then "No saved squads" elseif c.tab==2 then "No matching groups"
            elseif c.tab==3 then "No matching modules" else "No matching units"
        g.text(message,a+10,base+8,18,dim,0)
        if empty then g.text("Build a squad to save it here",a+10,base+43,16,dim,0) end
    end
    for i=c.offset+1,math.min(c.offset+amount,#rows) do
        local item=rows[i]
        local top=base+(i-1-c.offset)*row
        local hover=g.hit(a,top,width,row-2,item.action)
        if item==chosen or hover then
            g.box(a,top,width,row-2,raised)
            if item==chosen then g.box(a,top,3,row-2,gold) end
        end
        g.icon(item.icon,a+28,top+24,30,white)
        g.text(item.name,a+59,top+11,18,if hover then gold else white,0)
        if item.count then
            -- The full formation also appears below the selected recipe.
            if #item.name*18+#item.detail*16<width-118 then g.text(item.detail,a+width-59,top+12,16,dim,2) end
            g.text(string.format("%02d",item.count),a+width-12,top+12,16,gold,2)
        end
        if item.role then g.text(item.gun,a+width-12,top+12,16,if chosen==item then marks[c.side] else dim,2) end
    end
    if area.max>0 then
        g.btn(if c.offset>0 then "up" else 0,a,base+259,57,33,"UP",false,nil,15)
        g.text("Scroll catalogue",x+w/2,base+265,16,dim)
        g.btn(if c.offset<area.max then "down" else 0,a+width-57,base+259,57,33,"DN",false,nil,15)
    end
    g.box(a,foot,width,1,border)
    if not chosen then
        if #rows>0 then
            local prompt=if c.tab==2 then "Choose a group above" elseif c.tab==3 then "Choose a preset above" else "Choose a unit above"
            g.text(prompt,x+w/2,foot+37,18,dim)
        end
        return
    end
    local index=chosen.index
    g.icon(chosen.icon,a+33,foot+52,49,white)
    g.text(chosen.name,a+74,foot+12,20,white,0)
    if index<=3 then
        local kit=s.kits[c.side]
        if index~=1 then g.text(I.roles[c.role].name,a+74,foot+42,16,dim,0) end
        g.text(chosen.gun,a+74,foot+65,if kit.armor then 15 else 17,marks[c.side],0)
        if kit.armor then g.text(kit.armor.."%",a+149,foot+65,14,dim,0) end
        g.btn(if canPlace then "kit" else 0,a+width-101,foot+49,101,39,"LOADOUT",false,nil,15)
    elseif c.tab==3 then
        g.text(if canStage then "At camera centre" else "Clear field first",a+74,foot+42,16,if canStage then dim else gold,0)
        if c.matchup[1]~=1 or c.matchup[2]~=1 then
            g.text("Kits repeat to fill each team",a+74,foot+69,15,dim,0)
        end
    else
        g.text(chosen.detail,a+74,foot+48,if #chosen.detail>22 then 14 else 17,dim,0)
    end
    g.box(a,foot+103,width,1,border)
    if c.tab==3 then
        g.btn(if canStage then "deploy" else 0,a+22,foot+119,width-44,46,"STAGE BATTLE",canStage,nil,17)
    else
        local right=math.floor(width*0.46)
        local placing=s.spawn and index==s.placeIndex and c.side==s.side
        local over=g.hit(a,foot+119,width-right-5,46,"destination")
        g.box(a+3,foot+132,18,18,marks[c.side])
        local narrow=width-right<175
        g.text("PLACE ON:",a+(if narrow then 24 else 28),foot+131,if narrow then 14 else 15,if over then gold else white,0)
        g.text(teams[c.side],a+(if narrow then 102 else 111),foot+131,if narrow then 14 else 15,marks[c.side],0)
        local label=if placing then "CANCEL" elseif c.tab==2 then "PLACE GROUP" elseif c.vehicles then "PLACE VAN" else "PLACE UNIT"
        g.btn(if not canPlace then 0 elseif placing then 3 else "placeChoice",a+width-right,foot+119,right,46,label,canPlace,nil,16)
    end
end

local function live(u)
    return u.ready and u.pos and not u.dead and not u.gone
end
local function activity(u)
    if u.ride then return if u.ride.phase=="aboard" then "ABOARD" elseif u.ride.phase=="leaving" then "UNLOADING" else "BOARDING" end
    if u.street then return "RAMPAGE" end
    if u.target then return "ATTACKING" end
    if u.order and u.order.kind=="Stop" then return "STOPPED" end
    if u.order and u.order.legs and (u.order.home or #u.order.legs>1) then
        return string.upper(Orders.label(u))
    end
    if u.order and u.order.readyAt then return "WAITING" end
    if u.advance then return "ATTACK MOVE" end
    if u.move then return "MOVING" end
    if u.inside then return "INSIDE" end
    if u.holding then return "HOLDING" end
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
        local route=Motor.routeLabel(v)
        q.state=if v.unload then "UNLOADING" elseif v.suspended then "VERIFYING"
            elseif route and route:find("+",1,true) then string.upper(route)
            elseif v.stopping then "STOPPING" elseif v.pending then "DRIVE QUEUED"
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
    tab(if s.layout or r.cleaning then 0 else "map",221,94,"MAP   T")
    tab("sites",323,134,"LOCATIONS",s.menu=="sites")
    tab("battles",465,111,"BATTLES",s.menu=="battles")
    tab(if Factions.locked(r) or r.cleaning or r.job or r.equip or s.layout or #r.queue>0 then 0 else "factions",584,129,"TEAMS",s.edit and s.edit.kind=="factions")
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
        g.hit(834,12,140,42)
        g.text("M   GTA MAP",854,23,16,dim,0)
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
    local width=if wide then 177 else 92
    local span=r.sides*(width+6)-6
    local active=q.side or s.commandSide
    for side=1,r.sides do
        local c,num=marks[side],totals[side]
        local x,y=15+(side-1)*(width+6),72
        local hot=g.hit(x,y,width,55,"side"..side)
        g.box(x,y,width,55,if hot then raised elseif side==active then accent else ink,0.96)
        g.box(x,y,width,3,c)
        if wide then g.icon("person",x+27,y+29,31,c) end
        g.text(teams[side],x+(if wide then 51 else 8),y+16,if wide then 18 else 14,white,0)
        g.text(string.format("%02d",num),x+width-(if wide then 20 else 6),y+16,if wide then 18 else 14,c,2)
    end
    g.btn("cycle",15,133,span,35,",  /  .     Switch teams",false,nil,16)
    g.btn("roster",15,177,span,38,"ROSTER",s.menu=="roster","group",17)
    if s.menu or s.help or s.edit then return end
    local y=219
    -- Shortcuts carry the exact squad even if a different squad dies.
    s.teamPages=math.max(1,math.ceil(#q.groups/4))
    s.teamPage=math.clamp(s.teamPage or 1,1,s.teamPages)
    for i=(s.teamPage-1)*4+1,math.min(#q.groups,s.teamPage*4) do
        local line=q.groups[i]
        local team=line.tag
        local c=marks[team.side]
        local hot=g.hit(15,y,span,40,team)
        g.box(15,y,span,40,if q.team==team then accent elseif hot then raised else ink,0.95)
        g.box(15,y,4,40,c)
        g.text("SQUAD",34,y+9,17,white,0)
        g.text(string.format("%02d",team.id),110,y+9,17,white,0)
        g.text(string.format("%02d",line.count),span-7,y+8,18,c,2)
        y+=43
    end
    if s.teamPages>1 then
        g.btn("teamNext",15,y,span,36,"NEXT",false,nil,16)
        y+=41
    end
    y+=6
    g.btn("home",15,y,span/2-4,36,"RECENTER",false,nil,16)
    g.btn(21,19+span/2,y,span/2-4,36,"WAYPOINT",false,nil,16)
    if not s.minimal then
        for i,item in {{16,"CONTROLS"},{9,"HIDE UI"},{"exit","EXIT RTS"}} do
            g.btn(item[1],15+(i-1)*(span+6)/3,y+42,(span-12)/3,36,item[2],false,nil,15)
        end
    end
end

local function menus(g,s,r,canStage)
    local which=if s.help then "help" else s.menu
    if not which then return end
    local x,y,w=15,219,362
    local function title(t,height)
        g.card(x,y,w,height)
        g.text(t,x+17,y+14,19,white,0)
        g.text("X",x+w-24,y+14,19,if g.hit(x+w-51,y,51,47,"closeMenu") then gold else dim)
        g.box(x+12,y+48,w-24,1,border)
    end
    if which=="help" then
        local lines={"WASD    Fly     Shift    Fast","Wheel    Zoom to cursor","MMB    Look around","R F    Tilt     Q E    Down / up",
            "Home    Recenter     C    Focus","Shift C    Follow or orbit","1  2    Place Blue or Red","0    Shuttle     3    Command","Drag    Select     RMB    Order",
            "RMB / Esc    Cancel placing","U    Unload     T    Map","G    Group     Shift G    Split","Ctrl G    Scan or enter","4 - 9    Battle presets","Hostiles fight on sight","Backspace    Reset field",
            "Shift H    Hide interface","F2 / End    Exit RTS"}
        if #r.units>0 then
            lines[10],lines[14],lines[15]="Shift RMB    Queue","Ctrl/Shift 1-9    Set/Get","X    Stop     Z    Patrol"
        end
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
            g.text("ALL TEAMS",x+17,y+276,18,white,0)
            for i,n in {3,5,10} do
                g.btn(if canStage then "multi"..n else 0,x+13+(i-1)*114,y+317,108,51,r.sides.." x "..n)
            end
        end
    end
end

local function healthColor(h)
    return if h<0.32 then red elseif h<0.65 then gold else green
end

local function inspector(g,s,q,x,y)
    local n=#q.troops
    local van=if q.vans==1 and q.foot==0 then q.van else nil
    local c=marks[q.side]
    local name=if van then (if van.borrowed then "CAR" else "SHUTTLE")
        elseif q.team then "SQUAD" elseif q.role then I.roles[q.role].name else "INFANTRY"
    g.text(name,x+17,y+8,17,white,0)
    if q.team and not van then g.text(string.format("%02d",q.team.id),x+105,y+8,17,c,0) end
    local count=if van then (van.aboard or 0).." / "..(van.crew or math.min(6,(van.capacity or 5)+1)) else tostring(n)
    g.text(count,x+242,y+8,17,white,2)
    g.box(x+14,y+34,232,1,border)
    if van then
        g.icon("transport",x+44,y+65,42,c,"VAN")
        g.text(if van.borrowed then "CAR" else "Vapid Shuttle",x+84,y+42,17,white,0)
        g.text(string.format("#%02d",van.id),x+84,y+67,16,dim,0)
        if van.trip then g.text(string.format("%.0f M",van.trip.remaining),x+242,y+67,17,gold,2) end
    elseif n>5 then
        g.icon("squad",x+48,y+63,37,c)
        g.text("HEALTH",x+87,y+43,15,dim,0)
        local hp=math.clamp(q.hp/math.max(1,q.max),0,1)
        g.box(x+88,y+70,152,7,raised)
        g.box(x+88,y+70,152*hp,7,healthColor(hp))
    else
        for i,u in q.troops do
            local cx=x+15+(i-0.5)*46
            local hp=math.clamp((u.hp or 0)/math.max(1,u.maxHp or 0),0,1)
            if g.hit(cx-22,y+36,44,56,u) then g.box(cx-22,y+36,44,56,raised) end
            g.icon("person",cx,y+58,34,white,"+")
            g.box(cx-16,y+80,32,5,border)
            g.box(cx-16,y+80,32*hp,5,healthColor(hp))
        end
    end
    g.box(x+14,y+95,232,1,border)
    g.box(x+15,y+110,16,16,c)
    local kit=if not van and q.gun then Loadout.guns[q.gun].name elseif not van and n>0 then "MIXED" else teams[q.side]
    g.text(kit,x+40,y+109,14,white,0)
    g.text(q.state or "READY",x+201,y+109,if #(q.state or "")>10 then 12 else 14,white,2)
    if not (q.vans>1 or (van and van.borrowed) or (q.foot>0 and q.vans>0)) then
        g.btn("edit",x+208,y+102,45,32,"EDIT",false,nil,14)
    end
    g.box(x+264,y+12,1,116,border)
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

-- One compact dock. The popup is drawn last, with a full-screen dismissal
-- region. A click in a menu gap can never select a soldier behind it.
local function popup(g,s,which,x,y,w,items)
    if s.popup~=which then return end
    local h=8+#items*41
    local top=if which=="collection" or which=="army1" or which=="army2" then math.min(y,g.h-h-8) else y-h
    g.hit(0,0,g.w,g.h,"dismiss")
    g.card(x,top,w,h)
    for i,item in items do
        local yy=top+4+(i-1)*41
        local hover=g.hit(x+4,yy,w-8,41,item[1])
        if hover or item[3] then g.box(x+4,yy,w-8,41,if item[3] then accent else raised) end
        g.text(item[2],x+18,yy+9,17,if hover then gold else white,0)
    end
end

local function orders(g,s,r,q,t,totals)
    local x,y=16,g.h-155
    local status=notice(s,r,t)
    local n=#q.troops
    local van=q.vans>0 and q.foot==0
    local tool=s.spawn or s.pointOrder or s.layout
    if not status and not tool and q.side and not Factions.locked(r) then status=entryHint(r,q) end
    if status then
        local text=if #status>50 then string.sub(status,1,47).."..." else status
        local width=math.clamp(36+#text*11,206,618)
        g.card(x,y-49,width,39)
        g.text(text,x+width/2,y-40,17,gold)
    end
    if tool then
        local w=632
        g.card(x,y,w,140)
        local title,hint
        if s.layout then
            title,hint="DEPLOYMENT","Deploying"
        elseif s.spawn then
            local item=Catalogue.template(s.catalog,s.placeIndex)
            title=if s.placeIndex==1 then I.roles[s.kits[s.side].role].name else item[2]
            g.text(teams[s.side],x+22,y+11,18,marks[s.side],0)
            hint="Click ground    /    Shift to repeat    /    RMB to cancel"
        else
            title=s.pointOrder
            hint=if title=="ATTACK" then "Click an enemy marker    /    Esc to cancel"
                elseif title=="PICK CREW" then "Click or drag friendly infantry    /    Esc to cancel"
                elseif title=="HIJACK" then if s.carSearch then "Finding a stopped driver" else "Click a car or choose a nearby target"
                elseif title=="PARKED CAR" then "Click beside an empty parked car    /    Esc to cancel"
                elseif title=="BOARD" then "Click a friendly shuttle    /    Esc to cancel"
                else "Click a destination    /    Esc to cancel"
        end
        g.text(title,x+w/2,y+10,19,white)
        if title=="HIJACK" and not s.carSearch then
            g.btn("nearDriver",x+15,y+46,194,42,"NEAREST DRIVER",false,nil,17)
            g.btn("nearEmpty",x+219,y+46,194,42,"NEAREST CAR",false,nil,17)
            g.btn(3,x+423,y+46,194,42,"CANCEL",true,nil,17)
        else
            g.btn(if s.layout then "cancelStage" else 3,x+193,y+46,246,42,"CANCEL",true)
        end
        g.text(hint,x+w/2,y+103,17,dim)
        return
    end
    if not q.side then
        if r.cleaning then return end
        local any=totals[1]+totals[2]+totals[3]+totals[4]>0
        g.card(x,y+76,510,64)
        g.btn(29,x+10,y+87,97,42,"PIN",false,"pin",16)
        if any then
            g.btn(31,x+115,y+87,147,42,if s.tracking then "RELEASE" else "FOLLOW",s.tracking,"follow",16)
        else
            g.btn(20,x+115,y+87,147,42,if s.scout then "SET FIELD" else "SCOUT",s.scout,"eye",16)
        end
        g.btn(16,x+270,y+87,103,42,"HELP",false,nil,16)
        g.btn(15,x+381,y+87,119,42,if s.roomView then "OVERHEAD" else "FOCUS",false,nil,16)
        return
    end
    g.card(x,y,899,140)
    inspector(g,s,q,x,y)
    local base=x+281
    local function btn(id,dx,row,w,name,icon,lit)
        g.btn(if r.cleaning then 0 else id,base+dx,y+37+row*46,w,36,name,lit,icon,15)
    end
    local follow=if s.tracking then "RELEASE" else "FOLLOW"
    if van then
        local v=q.van
        g.text("VEHICLE ORDERS",base+300,y+8,17,white)
        local hint=if not next(v.seats) then "Select infantry and right-click this shuttle"
            elseif v.unload then "Stopping and unloading"
            elseif v.breakIn then if v.forced then "Trying locked door" else "Approaching locked car"
            elseif v.suspended then "Checking vehicle control"
            elseif v.stopping then "Checking stop"
            elseif v.pending and v.pending.groundUntil then "Waiting for road collision"
            elseif v.pending then "Waiting for crew    /    U to cancel"
            elseif v.originalDriver then "Taking driver seat"
            elseif q.state=="BOARDING" then "Boarding    /    RMB to queue drive"
            else "RMB road to drive    /    U to unload"
        if q.vans==1 and not v.borrowed and not Factions.locked(r) and not v.trip and not v.unload and not next(v.seats) then
            btn("crew",0,0,143,"PICK CREW","group")
        elseif v.seats[-1] and not v.unload then btn(32,0,0,143,"DRIVE","drive") end
        if next(v.seats) and not v.unload then btn(24,151,0,143,"UNLOAD","leave") end
        if v.seats[-1] and not v.unload then
            btn("more",302,0,143,"MORE","collapse",s.popup=="more")
        else btn(15,302,0,143,"FOCUS","eye") end
        btn(31,453,0,143,follow,"follow",s.tracking)
        g.text(hint,base+299,y+96,16,dim)
        if v.seats[-1] and not v.unload then
            popup(g,s,"more",base+278,y+33,190,{{15,"FOCUS"},{"stop","STOP    X"}})
        end
        return
    end
    g.text(if n>1 then "SQUAD ORDERS" else "UNIT ORDERS",base+302,y+7,17,white)
    local foot=q.foot>0 and not q.seated and not r.equip
    local unlocked=not Factions.locked(r)
    local inside=q.inside and r.door~=nil
    for _,u in q.troops do
        if inside and u.inside~=r.door.room then inside=false end
    end
    btn(32,0,0,95,"MOVE","move")
    btn(if foot then "advance" else 0,103,0,152,"ATTACK MOVE","target")
    btn(if foot and unlocked then "hold" else 0,263,0,91,"HOLD","hold",q.state=="HOLDING")
    btn(if q.foot>0 and unlocked then 19 else 0,362,0,121,if inside then "EXIT" elseif r.search and not r.search.auto then "CANCEL" else "GARRISON","building")
    btn(31,491,0,112,follow,"follow",s.tracking)
    btn(if n>1 and not q.team then "group" else 0,0,1,105,"G   GROUP")
    btn(if q.grouped then "split" else 0,113,1,94,"SPLIT")
    btn(if n>1 and q.vans==0 then "formation" else 0,215,1,132,"FORMATION")
    local cars,more={},{{15,if s.roomView then "OVERHEAD" elseif q.inside then "ROOM VIEW" else "FOCUS"}}
    if unlocked and q.foot>0 then
        for _,v in r.vehicles do
            if live(v) and not v.borrowed and v.side==q.side and not v.unload and not v.trip and not v.stopping
                and not (v.pending and v.pending.continuation) then
                local direct=q.vans==1 and q.van==v
                table.insert(cars,{if direct then "boardDirect" else "board",if direct then "BOARD VAN" else "BOARD"})
                break
            end
        end
        if foot and q.vans==0 then
            table.insert(cars,{"parked","PARKED CAR"})
            table.insert(cars,{"hijack","HIJACK"})
        end
    end
    if q.seated then table.insert(cars,{24,"UNLOAD"}) end
    if foot then
        if not q.inside then
            table.insert(more,{"stop","STOP    X"})
            table.insert(more,{"patrol","PATROL    Z"})
        end
        for i=1,r.sides do
            if totals[i]>0 and Factions.hostile(r,q.troops[1],i) then table.insert(more,{"attack","ATTACK"}) break end
        end
    end
    btn(if #cars>0 then "cars" else 0,355,1,131,"VEHICLES","collapse",s.popup=="cars")
    if #more==1 then btn(15,494,1,109,more[1][2])
    else btn("more",494,1,109,"MORE","collapse",s.popup=="more") end
    if s.popup=="cars" or s.popup=="more" then
        local vehicles=s.popup=="cars"
        popup(g,s,s.popup,base+(if vehicles then 310 else 414),y+79,190,if vehicles then cars else more)
    end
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
        local canStage=canPlace and #r.units+#r.vehicles+#r.queue==0 and not r.job and not r.equip and not r.fighting and not r.placement
        if not s.edit or s.edit.kind~="builder" then
            toolbar(g,s,r,q,totals)
            if s.drawer then catalogue(g,s,r,canPlace,canStage) end
        end
        if s.edit then
            Editor.draw(g,s,r,q,marks,teams)
        else
            menus(g,s,r,canStage)
            orders(g,s,r,q,t,totals)
            if s.drawer and (s.popup=="army1" or s.popup=="army2") then
                local side=if s.popup=="army1" then 1 else 2
                popup(g,s,s.popup,g.w-g.drawerW+2,175+(side-1)*52,g.drawerW-28,Catalogue.lineups(s.catalog,side))
            elseif s.popup=="collection" and s.drawer then
                local choices={}
                for i,group in Catalogue.collections do
                    table.insert(choices,{"collection"..i,group.name,s.catalog.collection==i})
                end
                popup(g,s,"collection",g.w-g.drawerW+2,175,g.drawerW-28,choices)
            end
        end
    end
    s.regions=g.areas
end

return Hud
