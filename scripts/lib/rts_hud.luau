-- Carbon Compact Orders. All actions refer to the last displayed hit map.
-- Rendering uses cached records only. Native validation runs on the tick.

local Motor=require("rts_transport")
local Orders=require("rts_orders")
local T=require("rts_tactics")
local Area=require("rts_area")
local Map=require("rts_map")
local Preview=require("rts_preview")
local Factions=require("rts_factions")
local Editor=require("rts_editor")
local I=require("rts_infantry")

local Groups=require("rts_groups")
local C=require("rts_carbon")
local Hud={pageSize=5}
local white,dim,ink=C.white,C.dim,C.control
local marks,teams=C.marks,{"BLUE","RED","GREEN","VIOLET"}

local Catalogue=require("rts_catalogue")
local sizes,presets=Catalogue.sizes,Catalogue.presets
Hud.templates=Catalogue.templates

function Hud.init(s,saved)
    s.drawer=true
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
        c.offset=math.clamp(c.offset+delta*2,0,a.max)
    end
    return true
end


local function selectSide(side)
    return if side<=2 then 9+side else "all"..side
end


-- The rail and the card grid are one scroll owner. Two complete rows avoid
-- cutting the third row into the 198px viewport. Scroll by one pair.
local function cardCopy(g,item,x,y,width)
    local name,second=C.wrap(item.name,11,width)
    local detail=item.detail
    if item.role then detail="Individual personnel" end
    local info,more=C.wrap(detail,9,width,true)
    local top=y+(if second or more then 23 else 27)
    g.text(name,x,top,11,white,0,width)
    if second then
        g.text(second,x,top+12,10,white,0,width)
        top+=12
    end
    g.text(info,x,top+15,9,dim,0,width,true)
    if more then g.text(more,x,top+25,9,dim,0,width,true) end
end

local function catalogue(g,s,canPlace)
    local c=s.catalog
    local modules=c.tab==3
    local x,w,bottom=12,310,g.h-12
    local h=if not s.drawer then 34 elseif modules then 257 else 416
    local y=bottom-h
    local area=g.card(x,y,w,h)
    local a,width=x+6,w-12
    local team=marks[c.side]
    local collection=Catalogue.collections[c.collection]
    local fold=g.hit(x+1,bottom-33,w-2,32,"units")
    g.box(x+1,bottom-33,w-2,32,if fold then C.hover else C.raised)
    g.text("CATALOGUE",x+8,bottom-32,11,white,0)
    local caption=if modules then "Modules" elseif c.tab==2 then (if c.library then "Saved" else "Groups")
        elseif c.vehicles then "Vehicles" else "Units"
    g.text(caption,x+8,bottom-18,9,dim,0,nil,true)
    if not modules then
        local tail=x+12+C.measure(caption,9,true)
        g.box(tail,bottom-13,2,2,dim)
        g.text(collection.name,tail+6,bottom-18,9,dim,0,nil,true)
    end
    g.icon(if s.drawer then "collapse" else "right",x+w-14,bottom-17,9,dim)
    if not s.drawer then return end
    g.box(x+1,bottom-34,w-2,1,C.border)
    s.drawnDrawer=area

    local function tabs(items,top,height,active)
        local pitch=(width+3)/#items
        for i,entry in items do
            local left=a+(i-1)*pitch
            local lit=active==i
            local id=entry[1]
            if id~=0 and not g.over(left,top,pitch-3,height)
                and g.plate("tab"..entry[2].."_"..(if lit then 1 else 0),left,top,pitch-3,height) then
                g.hit(left,top,pitch-3,height,id)
            else
                g.btn(id,left,top,pitch-3,height,entry[2],lit)
                if lit then g.box(left+1,top+height-3,pitch-5,2,C.accent) end
            end
        end
    end
    tabs({{"tab1","UNITS"},{"tab2","GROUPS"},{"tab3","MODULES"}},y+6,25,c.tab)
    local sy=y+36
    local hot=g.hit(a,sy,width,26,"search")
    g.frame(a,sy,width,26,ink,if s.typing or hot then C.accent else C.border)
    local placeholder=if modules then "Search modules" elseif c.tab==2 then "Search groups" elseif c.vehicles then "Search vehicles"
        elseif c.collection==1 then "Search units" else "Search "..collection.name
    g.text(if #c.query==0 and not s.typing then placeholder else c.query..(if s.typing then "_" else ""),
        a+6,sy+6,11,if s.typing then white else dim,0,width-36,true)
    if #c.query>0 or s.typing then
        g.text("X",a+width-13,sy+6,11,if g.hit(a+width-26,sy,26,26,"clearSearch") then white else dim)
    end
    if c.tab==1 then
        tabs({{"personnel","PERSONNEL"},{"vehicles","VEHICLES"}},y+67,23,if c.vehicles then 2 else 1)
    elseif c.tab==2 then
        tabs({{"presets","PRESETS"},{"saved","SAVED"},{if canPlace then "build" else 0,"BUILD"}},
            y+67,23,if c.library then 2 else 1)
    end
    local base=if modules then y+73 else y+101
    local left=if modules then a else a+81
    local rows,chosen
    if modules then
        rows,chosen=Catalogue.modules(c)
    else
        rows,chosen=Catalogue.rows(c,s.kits[c.side])
        g.box(a,base-6,width,1,C.border)
        g.box(a+75,base,1,198,C.border)
        local rail=g.plate("factions",a,base,71,198)
        for i,group in Catalogue.collections do
            local top=base+(i-1)*25
            local over=g.hit(a,top,71,23,"collection"..i)
            local active=c.collection==i
            if rail and not over and not active then continue end
            g.frame(a,top,71,23,if active then C.active elseif over then C.hover else ink,
                if active or over then C.accent else C.border)
            if active then g.box(a+1,top+1,2,21,team) end
            g.text(group.name,a+5,top+5,10,white,0,62,true)
        end
    end
    area.max=math.max(0,#rows-Catalogue.pageSize)
    c.offset=math.clamp(c.offset,0,area.max)
    local span=(a+width-left+3)/2
    if #rows==0 then
        local empty=c.library and not next(c.saved)
        local message=if empty then "No saved squads" elseif c.tab==2 then "No matching groups"
            elseif modules then "No matching modules" else "No matching units"
        g.text(message,left+6,base+9,11,dim,0,nil,true)
        if empty then g.text("Build a squad to save it here",left+6,base+28,10,dim,0,nil,true) end
    end
    for i=c.offset+1,math.min(#rows,c.offset+Catalogue.pageSize) do
        local j=i-c.offset-1
        local item=rows[i]
        local high=if c.tab==2 then 76 else 66
        local bx,by=left+(j%2)*span,base+math.floor(j/2)*(high+3)
        local hover=g.hit(bx,by,span-3,high,item.action)
        local active=item==chosen
        if modules or hover or not g.plate("card"..item.icon..(if active then "_lit" else "_idle"),bx,by,span-3,high) then
            g.frame(bx,by,span-3,high,if active then C.active elseif hover then C.hover else C.raised,
                if active or hover then C.accent else C.border)
            g.icon(item.icon,bx+15,by+14,18,white)
        end
        if active then g.box(bx+1,by+1,2,high-2,team) end
        if item.count then g.text(tostring(item.count),bx+span-10,by+6,9,dim,2) end
        cardCopy(g,item,bx+6,by,span-15)
    end
    if area.max>0 then
        local top=base+173
        g.btn(if c.offset>0 then "up" else 0,left,top,39,24,"UP",false,nil,9)
        g.text("Scroll catalogue",left+span-1,top+6,10,dim)
        g.btn(if c.offset<area.max then "down" else 0,a+width-39,top,39,24,"DN",false,nil,9)
    end

    local foot=bottom-112
    g.box(a,foot,width,1,C.border)
    if not chosen then
        if #rows>0 then
            local prompt=if c.tab==2 then "Choose a group above" elseif modules then "Choose a preset above" else "Choose a unit above"
            g.text(prompt,x+w/2,foot+16,11,dim,1,width,true)
        end
        return
    end
    local index=chosen.index
    local kit=not modules and index<=3 and Catalogue.kit(c,s.kits[c.side])
    local mid=a+27
    g.icon(chosen.icon,a+11,foot+23,21,team)
    g.text(chosen.name,mid,foot+9,11,white,0,if kit then 189 else 266)
    if kit then
        local tx=mid
        if index~=1 then
            local name=I.roles[c.role].name
            g.text(name,tx,foot+24,10,dim,0,nil,true)
            tx+=C.measure(name,10,true)+8
        end
        g.text(chosen.gun,tx,foot+24,10,dim,0,nil,true)
        if kit.armor then g.text(kit.armor.."%",tx+C.measure(chosen.gun,10,true)+8,foot+24,10,team,0) end
        g.btn(if canPlace then "kit" else 0,a+width-72,foot+10,72,25,"LOADOUT",false,nil,9)
    else
        g.text(chosen.detail,mid,foot+24,10,dim,0,266,true)
    end
    local line=bottom-65
    if modules then
        g.btn(if not s.layout then "configure" else 0,a,line,width,26,"CONFIGURE",true)
    else
        local placing=s.spawn and index==s.placeIndex and c.side==s.side
        local label=if placing then "CANCEL" elseif c.tab==2 then "PLACE GROUP" elseif c.vehicles then "PLACE VAN" else "PLACE UNIT"
        local bx=(width-4)/2
        local over=g.hit(a,line,bx,26,"destination")
        g.frame(a,line,bx,26,if over then C.hover else C.surface)
        local start=a+(bx-C.measure(teams[c.side],10)-16)/2
        g.box(start,line+9,8,8,team)
        g.text(teams[c.side],start+16,line+7,10,white,0)
        g.btn(if not canPlace then 0 elseif placing then 3 else "placeChoice",a+bx+4,line,bx,26,label,canPlace)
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
    if u.order and u.order.area then
        local m=u.order.area
        return if m.phase=="Watch" then (if m.plan.secure then "SECURING" else "DEFENDING") else string.upper(m.phase)
    end
    if u.order and u.order.seek then return "SEEK" end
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
        if q.side and q.side~=u.side then q.invalid=true end
        local policy=if u.rampage then "RAMPAGE" elseif u.freeFire then "FREE FIRE" else "DIPLOMACY"
        local shape=u.formation or "Block"
        q.policy=if not q.policy or q.policy==policy then policy else "MIXED"
        if not q.formation then q.formation=shape elseif q.formation~=shape then q.mixedFormation=true end
        if #q.troops==1 then q.route=u.order
        elseif q.route and (not u.order or q.route.kind~=u.order.kind or q.route.index~=u.order.index
            or #(q.route.legs or {})~=#(u.order.legs or {})) then q.route=nil end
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
            if q.side and q.side~=v.side then q.invalid=true end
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
    if q.invalid or r.cleaning then q.side=nil end
    q.canFire=q.side and q.foot>0 and not q.seated and q.vans==0
    q.canSeek=q.canFire
    q.canArea=q.canFire and #q.troops<=Area.limit
    for _,u in q.troops do
        if not T.ready(r,u) then q.canFire=false end
        if not T.canSeek(r,u) then q.canSeek=false end
        if not Area.eligible(r,u,false) then q.canArea=false end
    end
    return q
end

local function toolbar(g,s,r,q,totals)
    for i,v in {{"menu","MENU",12,91,"nav_menu",s.menu=="menu"},{"units","UNITS",107,91,"nav_units",s.drawer},
        {"map","MAP",202,81,"nav_map",false},{"teams","TEAMS",287,98,"nav_teams",s.menu=="teams"}} do
        local id=if v[1]=="map" and (s.layout or r.cleaning) then 0 else v[1]
        local hot=g.hit(v[3],12,v[4],36,id) and id~=0
        local state=if v[6] then "lit" elseif hot then "hot" else "idle"
        if id~=0 and g.plate("nav"..i.."_"..state,v[3],12,v[4],36) then continue end
        g.frame(v[3],12,v[4],36,if v[6] then C.active elseif hot then C.hover else C.panel,
            if v[6] or hot then C.accent else C.border)
        if v[6] then g.box(v[3]+1,45,v[4]-2,2,C.accent) end
        local tint=if id==0 then dim else white
        g.icon(v[5],v[3]+21,30,17,tint)
        g.text(v[2],v[3]+38,22,12,tint,0,v[4]-43)
    end
    g.btn(if r.cleaning or s.layout then 0 else "combat",389,12,102,36,"COMBAT",s.menu=="combat",nil,12)
    if s.menu or s.help then return end
    local active=q.side or s.commandSide
    local x,y=g.w-240,64
    local extra=if r.sides>2 then 27 else 0
    local plate=g.plate("teams"..r.sides,x,y,228,72+extra)
    if plate then g.hit(x,y,228,72+extra)
    else
        g.card(x,y,228,72+extra)
        g.text("COMMAND TEAMS",x+8,y+9,11,white,0)
        g.frame(x+174,y+8,46,16,C.surface)
        g.text(r.sides.." SIDES",x+197,y+10,9,dim,1,43,true)
    end
    for side=1,r.sides do
        local a,b=x+8+(side-1)%2*108,y+27+math.floor((side-1)/2)*27
        local color=marks[side]
        local hot=g.hit(a,b,104,24,if s.layout or r.cleaning then 0 else "side"..side)
        local lit=side==active
        if plate then
            if lit or hot then g.plate("side"..side..(if hot then "_hot" else "_lit"),a,b,104,24) end
        else
            g.frame(a,b,104,24,C.mix(C.surface,color,if hot then 0.24 elseif lit then 0.16 else 0.10),
                if lit or hot then color else C.mix(C.surface,color,0.6))
            g.icon("person",a+12,b+12,13,color)
            g.text(teams[side],a+23,b+6,10,white,0)
        end
        g.text(tostring(totals[side]),a+99,b+5,11,color,2)
    end
    local hint=y+53+extra
    g.hit(x+8,hint,212,18,"cycle")
    if not plate then
        g.text("SWITCH TEAMS",x+61,hint+2,9,dim,0,nil,true)
        for i,key in {",","."} do
            local left=x+134+18*(i-1)
            g.frame(left,hint+1,15,13,C.raised)
            g.text(key,left+7.5,hint-1,11,white)
        end
    end
    g.box(x+1,hint+19,226,1,C.border)
end

local function shields(g,s,side,cards)
    local max=math.max(1,math.floor((g.w-786)/40))
    local count=math.min(max,#cards)
    local center=math.clamp(g.w/2-30,332+count*20,g.w-436-count*20)
    local top=g.h-57
    for i,b in cards do
        local row=math.floor((i-1)/max)
        local n=math.min(max,#cards-row*max)
        local x=center-n*20+2+((i-1)%max)*40
        local y=top-49*(math.ceil(#cards/max)-1-row)
        local hot=g.hit(x,y,36,45,if s.layout then 0 else b.refs)
        local state=if b.picked then "lit" elseif hot then "hot" else "idle"
        if state=="hot" or not g.plate("badge"..side.."_"..b.index.."_"..b.icon.."_"..state,x,y,36,45) then
            if not g.tile("shield"..side.."_"..state,x,y,36,45) then
                g.frame(x,y,36,41,C.raised,marks[side])
            end
            g.text(tostring(b.index),x+18,y+1,10,if b.picked then C.bg else white)
            g.icon(b.icon,x+11,y+24.5,15,white)
        end
        g.text(tostring(b.count),x+26,y+18,10,white)
        g.box(x+6.5,y+35,23*b.hp,2,C.health)
    end
end

-- Full-screen capture under dialogs and popups. A gap is a blocker,
-- not a terrain click, even when a unit moves behind the cursor.
local function dialog(g,title,w,h)
    local x,y=(g.w-w)/2,(g.h-h)/2
    g.hit(0,0,g.w,g.h,"closeMenu")
    g.box(0,0,g.w,g.h,C.bg,0.46)
    g.card(x,y,w,h)
    g.text(title,x+13,y+11,13,white,0)
    g.btn("closeMenu",x+w-36,y+6,29,26,"X")
    g.box(x+10,y+38,w-20,1,C.border)
    return x,y
end

local function popup(g,s,which,x,y,w,items)
    if s.popup~=which then return end
    local cols=if #items>12 then 2 else 1
    local count=math.ceil(#items/cols)
    local height=8+count*28
    local left=math.min(x,g.w-w*cols-8)
    local top=math.clamp(y-height,8,g.h-height-8)
    g.hit(0,0,g.w,g.h,"dismiss")
    g.card(left,top,w*cols,height)
    for i,item in items do
        local yy=top+4+(i-1)%count*28
        local xx=left+4+math.floor((i-1)/count)*w
        local hover=g.hit(xx,yy,w-8,28,item[1])
        if hover or item[3] then g.box(xx,yy,w-8,28,if hover then C.hover else C.active) end
        g.text(item[2],xx+7,yy+7,11,item[4] or (if item[3] then white else dim),0,w-20)
    end
end

local function roster(g,s,r)
    local x,y=dialog(g,"TEAMS",514,327)
    local size=Factions.locked(r) or r.cleaning or r.job or r.equip or s.layout or #r.queue>0
    g.btn(if size then 0 else "factions",x+11,y+47,151,27,"DIPLOMACY")
    g.btn("roster",x+166,y+47,151,27,"ROSTER",true)
    if r.sides>2 then g.btn("bank",x+321,y+47,182,27,if s.rosterBank==1 then "MORE SIDES" else "BACK") end
    for side=s.rosterBank,math.min(r.sides,s.rosterBank+1) do
        local list=Hud.list(r,side)
        local last=math.max(1,math.ceil(#list/Hud.pageSize))
        local page=math.clamp(s.pages[side],1,last)
        s.pages[side]=page
        local a,b=x+11+249*(side-s.rosterBank),y+83
        local hot=g.hit(a,b,242,30,selectSide(side))
        g.box(a,b,242,30,if hot then C.hover else C.surface)
        g.text(teams[side],a+8,b+8,11,marks[side],0)
        g.text("ALL",a+85,b+8,10,dim)
        if last>1 then
            g.text(string.format("%d/%d",page,last),a+149,b+8,11,white)
            g.btn(if side>2 then "next"..side else 12+side,a+184,b,58,30,"NEXT")
        end
        local start=(page-1)*Hud.pageSize
        for i=start+1,math.min(start+Hud.pageSize,#list) do
            local u=list[i]
            local Y=b+33+(i-start-1)*34
            local active=u.selected or (u.transport and Motor.selected(u))
            local hover=g.hit(a,Y,242,32,u)
            g.box(a,Y,242,32,if active then C.active elseif hover then C.hover else C.raised)
            local name=if u.borrowed then "CAR" elseif u.transport then "SHUTTLE" elseif u.ride then (if u.ride.seat==-1 then "DRIVER" else "PASSENGER")
                elseif u.inside then "INSIDE" elseif u.holstered then "HOLSTERED" else I.roles[u.role or 1].name
            g.text(tostring(u.id),a+7,Y+9,11,white,0,29)
            g.text(name,a+42,Y+9,11,white,0,105)
            if u.transport then
                g.text((u.aboard or 0).." / "..(u.crew or math.min(6,(u.capacity or 5)+1)),a+234,Y+9,11,white,2)
            else
                g.box(a+154,Y+14,78,4,C.border)
                g.box(a+154,Y+14,78*math.clamp((u.hp or 0)/math.max(1,u.maxHp or 0),0,1),4,C.health)
            end
        end
    end
    local q=Hud.selection(r)
    local pages=math.max(1,math.ceil(#q.groups/4))
    s.teamPages=pages
    s.teamPage=math.clamp(s.teamPage or 1,1,pages)
    for i=(s.teamPage-1)*4+1,math.min(#q.groups,s.teamPage*4) do
        local item=q.groups[i]
        local team=item.tag
        local left=x+11+(i-1)%4*105
        local over=g.hit(left,y+289,101,27,team)
        g.box(left,y+289,101,27,if q.team==team then C.active elseif over then C.hover else ink)
        g.box(left,y+289,3,27,marks[team.side])
        g.text("SQUAD",left+8,y+296,10,white,0)
        g.text(tostring(team.id),left+54,y+296,10,dim,0,24)
        g.text(tostring(item.count),left+95,y+296,10,marks[team.side],2)
    end
    if pages>1 then g.btn("teamNext",x+431,y+289,72,27,"NEXT") end
end

local function battles(g,s,r,which,canStage)
    local custom=which=="custom"
    local dev=which=="developer"
    local sides=if custom then s.battleSides or r.sides else 2
    -- The full lineup covers the battle form. Skip its hidden controls so
    -- nine long saved names still fit the 360-piece sprite budget.
    if custom and s.popup then
        for side=1,sides do
            if s.popup=="army"..side then
                local choices=Catalogue.lineups(s.catalog,side)
                local h=68+math.ceil(#choices/2)*28
                local x,y=dialog(g,string.upper(teams[side]).." LINEUP",432,h)
                popup(g,s,s.popup,x+12,y+h-10,204,choices)
                return
            end
        end
    end
    local w,h=432,if custom then 378 elseif dev then 247 else 204
    local x,y=dialog(g,if custom then "CUSTOM BATTLE" elseif dev then "DEVELOPER TOOLS" else "QUICK BATTLE",w,h)
    local c=s.catalog
    local top=y+50
    if custom then
        for i=2,4 do
            g.btn("battleSides"..i,x+12+(i-2)*137,top,134,28,i.." TEAMS",i==sides)
        end
        for side=1,sides do
            local id="army"..side
            local index=c.matchup[side]
            local label=if index==1 then "LOADOUT" else Catalogue.template(c,index)[2]
            local by=top+36+(side-1)*33
            g.text(teams[side],x+14,by+7,11,marks[side],0)
            g.btn(id,x+105,by,314,29,label,s.popup==id,"collapse",11)
        end
        g.text("Kits repeat to fill each team",x+w/2,top+173,10,dim,1,nil,true)
        top+=194
    end
    for i,n in sizes do
        if sides>2 and n>10 then break end
        local id=if dev then (if canStage then presets[i] else 0) else "pick"..(i+4)
        local label=if sides==2 then n.."v"..n else sides.." x "..n
        g.btn(id,x+12+(i-1)%3*137,top+math.floor((i-1)/3)*34,134,31,label,not dev and c.index==i+4)
    end
    if dev then
        g.btn("diagnostics",x+12,top+80,w-24,32,"DIAGNOSTICS")
        g.text(if canStage then "STRESS TEST" else "Clear field first",x+w/2,top+136,11,dim)
    else
        local by=y+h-46
        g.text(if canStage then "At camera centre" else "Clear field first",x+13,by+9,11,if canStage then dim else C.warning,0,nil,true)
        g.btn(if canStage then "deploy" else 0,x+w-189,by,177,33,"STAGE BATTLE",canStage)
    end
end

local function combatPanel(g,s,r)
    local x,y=dialog(g,"COMBAT TUNING",464,407)
    local draft=s.tuneDraft or r.tuning or I.defaults
    local active=r.tuning or I.defaults
    g.text("All teams    /    On foot",x+16,y+49,11,dim,0)
    g.btn("tuneLethal",x+274,y+42,174,24,if draft.lethal then "LETHAL DOWNS   ON" else "LETHAL DOWNS   OFF",draft.lethal)
    for i,spec in I.knobs do
        local k,title,lo,hi,_,unit=table.unpack(spec)
        local top=y+71+(i-1)*39
        local n=draft[k]
        g.text(title,x+16,top+7,12,white,0)
        g.btn(if n>lo then "tuneDown"..i else 0,x+278,top,34,29,"-")
        g.text(tostring(n)..unit,x+362,top+7,12,if n==active[k] then white else C.accent)
        g.btn(if n<hi then "tuneUp"..i else 0,x+414,top,34,29,"+")
    end
    local m=draft.extra
    g.text(string.format("Attack Move     K17 %d m     PD-90 %d m     Rifles %d m",42+m,50+m,65+m),x+16,y+233,11,white,0)
    g.text("Accuracy cap 60. Higher stock retained.",x+16,y+253,10,dim,0,433)
    local report=s.tuneHint or r.tuneReport or "Orders stay active"
    g.text(report,x+16,y+274,11,C.accent,0,430)
    local sample
    for _,u in r.units do
        if not u.dead and not u.gone and u.accuracy and (not sample or u.selected) then
            sample=u
            if u.selected then break end
        end
    end
    local example=if sample then string.format("Accuracy #%d     Stock %d     Target %d     Read %d",
        sample.id,sample.accuracyBase,sample.accuracyGoal,sample.accuracy) else "Session presets A and B"
    g.text(example,x+16,y+293,10,dim,0,430)
    for i,id in {"A","B"} do
        local left=x+16+(i-1)*219
        g.btn("tuneSave"..id,left,y+317,104,30,"SAVE "..id)
        g.btn(if r.tuneSlots and r.tuneSlots[id] then "tuneLoad"..id else 0,left+109,y+317,104,30,"LOAD "..id)
    end
    g.btn("tuneReset",x+16,y+360,125,32,"DEFAULTS")
    g.btn("closeMenu",x+147,y+360,126,32,"CLOSE")
    g.btn(if r.cleaning or r.tuneJob then 0 else "tuneApply",x+279,y+360,169,32,"APPLY",true)
end

local function menus(g,s,r,canStage,q)
    local which=if s.help then "help" else s.menu
    if which=="help" then
        local lines={"WASD    Fly     Shift    Fast","Wheel    Raise / lower camera","MMB    Look around","R F    Tilt down / up",
            "Home    Recenter     C    Focus","Shift C    Follow or orbit","1  2    Place Blue or Red","0    Shuttle     3    Command",
            "Drag    Select     RMB    Order","RMB / Esc    Cancel placing","U    Unload     T    Map","G    Form squad     Shift G    Disband",
            "Ctrl G    Scan or enter","4 - 9    Battle presets","Backspace    Reset field","Shift H    Hide interface","F2 / End    Exit RTS",
            "Shift + click    Queue","Ctrl / Shift + 1-9    Set / recall","Ctrl + Shift + 1-9    Clear","X    Stop      Z    Patrol"}
        local x,y=dialog(g,"CONTROLS",304,507)
        for i,v in lines do g.text(v,x+15,y+49+21*(i-1),12,white,0,274) end
    elseif which=="combat" then combatPanel(g,s,r)
    elseif which=="teams" then roster(g,s,r)
    elseif which=="menu" then
        local x,y=dialog(g,"MENU",353,217)
        local cells={{16,"CONTROLS"},{9,"HIDE UI"},{15,if s.roomView then "OVERHEAD" elseif q.inside then "ROOM VIEW" else "FOCUS"},
            {31,if s.tracking then "RELEASE" else "FOLLOW"},{"developer","DEVELOPER TOOLS"},{8,"RESET"},{"exit","EXIT RTS"}}
        for i,entry in cells do
            g.btn(entry[1],x+11+(i-1)%2*167,y+50+math.floor((i-1)/2)*40,163,35,entry[2],false,nil,11)
        end
    else battles(g,s,r,which,canStage) end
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

local function inspector(g,s,q,x,y)
    local n=#q.troops
    local van=if q.vans==1 and q.foot==0 then q.van else nil
    local color=marks[q.side]
    g.text("SQUAD INFO",x,y+3,9,white,0)
    if not s.layout and g.hit(x+152,y,20,18,"deselect") then g.box(x+152,y,20,18,C.hover) end
    g.text("X",x+162,y+2,12,dim)
    local title=if van then (if van.borrowed then "CAR" else "Vapid Shuttle")
        elseif q.team then q.team.name or "SQUAD" elseif q.role then I.roles[q.role].name else "INFANTRY"
    g.text(string.upper(title),x,y+24,13,white,0,117)
    if q.team and not q.team.name and not van then g.text(tostring(q.team.id),x+55,y+24,13,white,0,45) end
    local count=if van then (van.aboard or 0).." / "..(van.crew or math.min(6,(van.capacity or 5)+1)) else tostring(n)
    g.text(count,x+171,y+24,12,color,2,50)
    g.text(teams[q.side],x,y+45,9,dim,0,nil,true)
    local tx=x+4+C.measure(teams[q.side],9,true)
    g.box(tx,y+50,2,2,dim)
    local formation=if q.mixedFormation then "MIXED FORMATION" else string.upper(q.formation or "Block").." FORMATION"
    g.text(if van then q.state else formation,tx+6,y+45,9,dim,0,x+170-tx-6,true)
    if van then
        g.icon("transport",x+23,y+82,33,color)
        g.text("VEHICLE",x+51,y+69,10,white,0)
        g.text(tostring(van.id),x+102,y+69,10,color,0)
        if van.trip and van.trip.remaining then g.text(string.format("%.0f M",van.trip.remaining),x+51,y+86,10,dim,0) end
    else
        for i=1,math.min(n,5) do
            local u=q.troops[i]
            local cx=x+12+(i-1)*30
            local hp=math.clamp((u.hp or 0)/math.max(1,u.maxHp or 0),0,1)
            if g.hit(cx-12,y+62,24,48,if s.layout then 0 else u) then g.box(cx-12,y+62,24,48,C.hover) end
            if not g.plate("member"..i,cx-12,y+62,24,48) then
                g.icon("person",cx,y+76,22,white)
                g.box(cx-12,y+91,24,3,C.border)
                g.text(tostring(i),cx,y+97,9,dim,1,nil,true)
            end
            g.box(cx-12,y+91,24*hp,3,C.health)
        end
        if n>5 then g.text("+"..(n-5),x+171,y+72,10,dim,2,24) end
    end
    g.box(x,y+117,172,1,C.border)
    local editable=not (s.layout or q.vans>1 or (van and van.borrowed) or (q.foot>0 and q.vans>0))
    local area=editable and q.canArea
    g.text(q.state or "READY",x,y+130,10,dim,0,if area then 81 elseif editable then 120 else 169,true)
    if area then g.btn("area",x+84,y+125,44,23,"AREA",s.popup=="area",nil,9) end
    if editable then g.btn("edit",x+132,y+125,40,23,"EDIT",false,nil,9) end
    g.box(x+177,y,1,148,C.border)
end

local function vehicles(r,q)
    local items={}
    if not q.side then return items end
    local unlocked=not Factions.locked(r)
    if q.foot==0 and q.vans>0 then
        local v=q.van
        if q.vans==1 and not v.borrowed and unlocked and not v.trip and not v.unload and not next(v.seats) then
            table.insert(items,{"crew","PICK CREW"})
        elseif v.seats[-1] and not v.unload then table.insert(items,{32,"DRIVE"}) end
        if next(v.seats) and not v.unload then table.insert(items,{24,"UNLOAD"}) end
        table.insert(items,{15,"FOCUS"})
        return items
    end
    if unlocked and q.foot>0 then
        for _,v in r.vehicles do
            if live(v) and not v.borrowed and v.side==q.side and not v.unload and not v.trip and not v.stopping
                and not (v.pending and v.pending.continuation) then
                local direct=q.vans==1 and q.van==v
                table.insert(items,{if direct then "boardDirect" else "board",if direct then "BOARD VAN" else "BOARD"})
                break
            end
        end
        if not q.seated and not r.equip and q.vans==0 then
            table.insert(items,{"parked","PARKED CAR"})
            table.insert(items,{"hijack","HIJACK"})
        end
    end
    if q.seated then table.insert(items,{24,"UNLOAD"}) end
    return items
end

local function route(g,q,x,y)
    local o=q.route
    if not o or not o.legs or #o.legs<2 then return end
    local amount=math.min(4,#o.legs)
    for i=1,amount do
        local index=math.clamp((o.index or 1)-1,0,#o.legs-amount)+i
        local left=x+55*(i-1)
        g.box(left,y,53,14,C.active)
        g.text(tostring(index),left+4,y+2,8,white,0)
        g.text(if o.seek then "SEEK" elseif o.home then "PATROL" elseif o.legs[index].attack then "ATK MOVE" else "MOVE",
            left+14,y+2,8,dim,0,37)
    end
end

local function orders(g,s,r,q,cards)
    local n=#q.troops
    local enabled=q.side and not r.cleaning and not s.layout
    local width=if q.side then 416 else 232
    local x,y=g.w-width-12,g.h-174
    g.card(x,y,width,162)
    if q.side then inspector(g,s,q,x+7,y+7) end
    local left=g.w-237
    local crew=q.vans>0 and q.foot==0
    g.text(if crew then "VEHICLE ORDERS" else "SQUAD ORDERS",left,y+9,11,white,0,139)
    g.frame(left+141,y+7,77,15,C.surface)
    g.text(q.policy or "CONTEXTUAL",left+179.5,y+9,8,dim,1,72,true)

    local foot=q.foot>0 and q.vans==0 and not q.seated and not r.equip
    local inside=q.inside and r.door~=nil
    for _,u in q.troops do if inside and u.inside~=r.door.room then inside=false end end
    local search=r.search and not r.search.auto
    local cars=vehicles(r,q)
    local assigned=false
    for _,card in cards do if card.overlap then assigned=true break end end
    local function cmd(i,key,id,ok,lit,tip)
        local bx=left+((i-1)%4)*55
        local by=y+25+math.floor((i-1)/4)*38
        local use=enabled and ok
        local hover=g.hit(bx,by,53,36,if use then id else 0)
        if hover and (tip or not use) then g.tip=tip end
        local state=if not use then "off" elseif lit then "lit" elseif hover then "hot" else "idle"
        if not g.tile("cmd_"..key.."_"..state,bx,by,53,36) then
            g.btn(if use then id else 0,bx,by,53,36,string.upper(key),lit,nil,8)
        end
    end
    cmd(1,"advance","advance",foot,s.pointOrder=="ATTACK MOVE","Attack Move")
    cmd(2,"stop","stop",n>0,q.state=="STOPPED","Stop    X")
    cmd(3,"hold","hold",foot and not Factions.locked(r),q.state=="HOLDING","Hold position")
    cmd(4,"patrol","patrol",foot and not q.inside,s.pointOrder=="PATROL","Patrol    Z")
    cmd(5,if inside then "exit" elseif search then "cancel" else "garrison",19,foot and not Factions.locked(r),search)
    cmd(6,"seek","seek",q.canSeek,s.pointOrder=="SEEK" or (q.route and q.route.seek),"Seek & Destroy")
    cmd(7,if s.tracking then "release" else "follow",31,true,s.tracking,"Follow camera")
    cmd(8,"formation","formation",foot and n>1,false,"Formation")
    cmd(9,"cars","cars",#cars>0,s.popup=="cars","Vehicle orders")
    local mode=if enabled and q.canFire then T.selection(q.troops) else "fire"
    cmd(10,mode,"fire",q.canFire,false,if q.canFire then T.names[mode] else "Select ready infantry")
    cmd(11,"group","assignGroup",n>0 and Groups.free(r,q.side)~=nil,false,"Assign next free control group")
    cmd(12,"split","splitGroup",assigned or q.grouped,false,"Split into individual soldiers")
    route(g,q,left,y+140)
    popup(g,s,"cars",left,y-4,157,cars)
    if s.popup=="area" then
        popup(g,s,"area",x+7,y-4,189,{
            {"areaFace",if s.posts and s.posts.face then "FACE OUTWARD   ON" else "FACE OUTWARD   OFF",s.posts and s.posts.face},
            {"areaFixed",if s.posts and s.posts.fixed then "FIXED POST   ON" else "FIXED POST   OFF",s.posts and s.posts.fixed},
            {if #q.troops>=2 then "areaRoom" else 0,if #q.troops<2 then "GARRISON · NEED 2+"
                elseif s.posts and s.posts.garrison then "AUTO GARRISON   ON" else "AUTO GARRISON   OFF",s.posts and s.posts.garrison},
            {if q.canArea then "areaDefend" else 0,"ESTABLISH DEFENCE",false,if q.canArea then C.health else dim},
            {if q.canArea and q.canSeek then "areaSecure" else 0,
                if q.canSeek then "SECURE AREA" else "SECURE · FIRE AT WILL",false,if q.canSeek then C.marks[2] else dim},
        })
    end
end

local function notices(g,s,r,t,q)
    local message=notice(s,r,t)
    local tool=s.spawn or s.pointOrder or s.layout
    if not message and not tool and q.side and not Factions.locked(r) then message=entryHint(r,q) end
    local crewHint
    if not tool and q.vans==1 and q.foot==0 then
        local v=q.van
        crewHint=if not next(v.seats) then "Select infantry and right-click this shuttle"
            elseif v.unload then "Stopping and unloading"
            elseif v.breakIn then if v.forced then "Trying locked door" else "Approaching locked car"
            elseif v.suspended then "Checking vehicle control"
            elseif v.stopping then "Checking stop"
            elseif v.pending and v.pending.groundUntil then "Waiting for road collision"
            elseif v.pending then "Waiting for crew    /    U to cancel"
            elseif v.originalDriver then "Taking driver seat"
            elseif q.state=="BOARDING" then "Boarding    /    RMB to queue drive"
            else "RMB road to drive    /    U to unload"
    end
    if not message then message,crewHint=crewHint,nil end
    if not (r.cleaning or s.layout) and g.tip then message=g.tip end
    local active=q.side or s.commandSide
    local line=64
    if message then
        local w=math.clamp(C.measure(message,10)+22,94,431)
        g.hit(12,line,w,28)
        g.box(12,line,w,28,C.panel)
        g.box(12,line,3,28,marks[active])
        g.text(message,22,line+8,10,white,0,w-18)
        line+=32
    end
    local state=if r.cleaning then "RESETTING" elseif r.rampage then "RAMPAGE" elseif r.result then r.result
        elseif s.layout then "DEPLOYING" else nil
    local label=if s.spawn then "Click ground to place" elseif s.pointOrder then s.pointOrder else state
    if label then
        local cx=g.w/2
        local width=math.max(65,C.measure(label,10)+20)
        g.hit(cx-width/2,69,width,25)
        g.box(cx-width/2,69,width,25,C.panel)
        g.text(label,cx,75,10,white)
    end
    if not tool then
        if crewHint and crewHint~=message then
            local span=C.measure(crewHint,10)+22
            g.hit(12,line,span,28)
            g.box(12,line,span,28,C.panel)
            g.text(crewHint,22,line+8,10,dim,0)
        end
        return
    end
    local prompt=if s.layout then "DEPLOYMENT" elseif s.spawn then "Shift to repeat"
        elseif s.areaAim then if not s.areaAim.center then "Place centre" elseif s.areaAim.radius then
            string.format("Radius %.1f m   (10-25 m)",s.areaAim.radius) else "Set radius 10-25 m"
        elseif s.pointOrder=="PICK CREW" then "Select crew"
        elseif s.pointOrder=="HIJACK" then if s.carSearch then "Finding a stopped driver" else "Aim at a stopped car"
        elseif s.pointOrder=="PARKED CAR" then "Click near a parked car"
        elseif s.pointOrder=="BOARD" then "Click a friendly shuttle"
        else "Click a destination"
    if s.pointOrder=="HIJACK" and not s.carSearch then
        g.card(12,line,357,34)
        g.btn("nearDriver",16,line+4,129,26,"NEAREST DRIVER")
        g.btn("nearEmpty",149,line+4,127,26,"NEAREST CAR")
        g.btn(3,280,line+4,85,26,"CANCEL")
    else
        local w=math.max(110,C.measure(prompt,10)+19)
        g.card(12,line,w+84,34)
        g.text(prompt,21,line+10,10,white,0)
        g.btn(if s.layout then "cancelStage" else 3,12+w,line+4,80,26,"CANCEL")
    end
end


local function world(g,r)
    for _,u in r.responders or {} do
        if u.ready and not u.dead and not u.gone and u.x and u.x>0 and u.x<1 and u.y>0 and u.y<1 then
            local x,y=u.x*g.w,u.y*g.h
            g.box(x-26,y-8,52,16,ink,0.94)
            g.text("POLICE",x,y-7,10,C.warning)
        end
    end
    local d=r.door
    if d and d.u then
        g.box(d.u*g.w-12,d.v*g.h-12,24,24,ink)
        g.icon("building",d.u*g.w,d.v*g.h,20,C.accent,"+")
    end
end

function Hud.draw(ui,s,r,t,w,h,b,n,selected,totals)
    local g=C.canvas(ui,s,w,h,s.map or s.edit)
    s.drawnDrawer=nil
    totals=totals or Factions.totals(r)
    if s.map then
        Map.draw(g,s,r,marks,teams,totals)
    elseif s.edit then
        Editor.draw(g,s,r,Hud.selection(r),marks,teams)
    elseif s.hide then
        -- The game HUD watchdog expects a drawn frame even in film view.
        local start=(g.w-r.sides*83)/2
        g.card(start,12,r.sides*83,27)
        for side=1,r.sides do
            local x=start+(side-1)*83
            g.text(teams[side],x+7,19,10,marks[side],0)
            g.text(tostring(totals[side]),x+75,19,10,white,2)
        end
        if not s.tracking then
            world(g,r)
            g.btn(9,g.w/2-72,g.h-41,144,29,"SHIFT H   EDITOR")
        end
    else
        local q=Hud.selection(r)
        local canPlace=not (r.cleaning or Factions.locked(r) or s.layout)
        local canStage=canPlace and #r.units+#r.vehicles+#r.queue==0 and not r.job and not r.equip and not r.fighting and not r.placement
        if s.menu or s.help then
            menus(g,s,r,canStage,q)
            if not s.popup then toolbar(g,s,r,q,totals) end
        else
            if s.spawn then Preview.draw(C.canvas(ui,s,w,h,true),s,marks[s.side]) end
            world(g,r)
            toolbar(g,s,r,q,totals)
            -- Keep the drawer and its input rectangles at the same independent scale.
            local drawer=C.canvas(ui,s,w,h,false,true)
            drawer.areas=g.areas
            catalogue(drawer,s,canPlace)
            if drawer.tip then g.tip=drawer.tip end
            local side=q.side or s.commandSide
            local cards=Groups.cards(r,side)
            shields(g,s,side,cards)
            orders(g,s,r,q,cards)
            notices(g,s,r,t,q)
        end
    end
    s.regions=g.areas
end

return Hud
