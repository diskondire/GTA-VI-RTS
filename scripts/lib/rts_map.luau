-- Orthographic travel chart. Positions are world metres, north up. The
-- survey image is optional. Clicks, saved locations and live markers use
-- exactly the same transform with or without it.
local Scout=require("rts_scout")
local Map={}
local west,north,width,height=-10156,10742,14868,19316
local C=require("rts_carbon")
local white,dim,accent=C.white,C.dim,C.accent
local ink,grid=C.bg,C.border
local places={
    {name="MT KALAGA",x=-2868,y=6081,z=154},
    {name="PORT GELLHORN",x=-6373.7,y=3844,z=16.6},
    {name="AMBROSIA",x=-3028.18,y=3960.15,z=28.71},
    {name="KOWAACHOBEE",x=-4005.4,y=679.3,z=2.7},
    {name="VICE CITY",x=-1102.213,y=789.837,z=4.382},
    {name="AIRPORT",x=-2303.6,y=-781.2,z=1.9},
    {name="SOUTH COAST",x=-3066.57,y=-3686.25,z=2.28},
    {name="VICE KEYS",x=-2275.58,y=-5708.98,z=4.33},
    {name="GAS STATION",x=-5280.29,y=3580.24,z=64.18},
    {name="QUARRY",x=-5415.5,y=3667.5,z=66.1},
}
-- A chart marker is local to the open chart. Never overwrite the player's
-- GPS. A new waypoint in GTA takes precedence over a pending chart mark.
function Map.navigation(s,force)
    if not force and s.nextGPS and s.age<s.nextGPS then return end
    s.nextGPS=s.age+(if s.map then 0.35 else 0.65)
    local p=Scout.waypoint()
    local m=s.map
    if m then
        if p and (not s.gps or (p.x-s.gps.x)^2+(p.y-s.gps.y)^2>0.25) then m.mark=nil end
        m.waypoint=p
    end
    s.gps=p
end

function Map.open(s)
    s.map={x=west,y=north,z=1}
    Map.navigation(s,true)
    s.scroll,s.tracking,s.menu,s.help,s.hide=0,nil,nil,false,false
    s.orbitX,s.orbitY=0,0
    s.drawnMap=nil
end

local function constrain(m)
    m.x=math.clamp(m.x,west,west+width*(1-1/m.z))
    m.y=math.clamp(m.y,north-height*(1-1/m.z),north)
end

local function fraction(a,u,v)
    if not a or not u then return end
    local dx,dy=(u-a[1])/(a[3]-a[1]),(v-a[2])/(a[4]-a[2])
    if dx>=0 and dx<=1 and dy>=0 and dy<=1 then return dx,dy end
end

function Map.wheel(s,steps)
    local a,m=s.drawnMap,s.map
    local dx,dy=fraction(a,s.displayU,s.displayV)
    if not dx or not m or s.button~=nil then return end
    local z=math.clamp(m.z*1.5^steps,1,64)
    m.x,m.y=m.x+dx*width*(1/m.z-1/z),m.y-dy*height*(1/m.z-1/z)
    m.z=z
    constrain(m)
end

function Map.pan(s,dt,dx,dy)
    local m=s.map
    if s.button~=nil or m.drag then return end
    m.x+=dx*height*dt*0.55/m.z
    m.y+=dy*height*dt*0.55/m.z
    constrain(m)
end

-- A drag never becomes a jump, even if it ends back where it began.
-- Freeze the presented window on press (overlays can redraw between ticks).
function Map.press(s)
    local a=s.drawnMap
    local x,y=fraction(a,s.displayU,s.displayV)
    if x then s.map.drag={x=x,y=y,view=a} end
end
function Map.drag(s,release)
    local m=s.map
    local d=m.drag
    if not d then return end
    local a=d.view
    local x,y=fraction(a,s.displayU,s.displayV)
    if not x then d.moved=true
    elseif d.moved or math.max(math.abs(d.x-x),math.abs(d.y-y))>0.008 then
        d.moved=true
        m.x,m.y=a.x+(d.x-x)*width/a.z,a.y-(d.y-y)*height/a.z
        constrain(m)
    end
    if release then
        m.drag=nil
        if not d.moved and x then
            return {x=a.x+x*width/a.z,y=a.y-y*height/a.z,z=65}
        end
    end
end

function Map.site(s,id)
    if type(id)~="string" then return end
    local i=tonumber(id:match("^region(%d+)$"))
    if i then return places[i] end
    i=tonumber(id:match("^quick(%d+)$"))
    if i then return s.sites[i] end
    if id=="mapPin" then return s.pin end
    if id=="mapHome" then return s.origin or {x=s.x,y=s.y,z=s.z} end
end

function Map.draw(g,s,r,colors,teams,totals)
    local m=s.map
    local h=math.min(g.h-150,952)
    local w=h*width/height
    local x,y=(g.w-w)/2,(g.h-h)/2
    local left,right=x-311,x+w+12
    g.hit(0,0,g.w,g.h,0)
    g.box(0,0,g.w,g.h,ink,0.72)
    g.card(left,y-54,w+622,48)
    g.text("TACTICAL MAP",left+18,y-44,21,white,0)
    g.text("CAMERA TRAVEL",x+w/2,y-41,17,accent)
    g.btn("closeMap",right+144,y-49,150,38,"CLOSE",false,nil,16)
    g.card(x-1,y-1,w+2,h+2)
    g.box(x,y,w,h,C.surface)
    local hot,a=g.hit(x,y,w,h,"mapJump")
    a.x,a.y,a.z=m.x,m.y,m.z
    s.drawnMap=a
    local u,v=(m.x-west)/width,(north-m.y)/height
    local k=g.k
    local painted=g.ui.chart and g.ui.chart(x*k,y*k,w*k,h*k,{u,v,math.min(1,u+1/m.z),math.min(1,v+1/m.z)})
    local scale=h*m.z/height
    local step=if m.z<2 then 2000 elseif m.z<4 then 1000 elseif m.z<8 then 500 elseif m.z<20 then 200 elseif m.z<40 then 100 else 50
    for gx=math.ceil(m.x/step)*step,m.x+width/m.z,step do
        g.box(x+(gx-m.x)*scale,y,1,h,grid,0.26)
    end
    for gy=math.floor(m.y/step)*step,m.y-height/m.z,-step do
        g.box(x,y+(m.y-gy)*scale,w,1,grid,0.26)
    end
    local function pos(p,pad)
        local X,Y=x+(p.x-m.x)*scale,y+(m.y-p.y)*scale
        if X>x+pad and X<x+w-pad and Y>y+pad and Y<y+h-pad then return X,Y end
    end
    local labels={}
    local cameraX,cameraY=pos({x=s.x+s.east,y=s.y+s.north},16)
    local function label(p,name,color,action)
        local X,Y=pos(p,14)
        if not X then return end
        g.box(X-3,Y-3,6,6,color)
        local size=math.min(w-2,16+math.ceil(C.measure(name,15)))
        local l=math.clamp(X+8,x+1,x+w-size-1)
        -- At a saved location the camera reticle can cover its initial.
        if cameraX and math.abs(cameraY-Y)<30 and l<cameraX+19 and l+size>cameraX-19 then
            l=if cameraX+19+size<x+w then cameraX+19 else cameraX-19-size
        end
        for _,item in labels do if math.abs(item.y-Y)<24 and l<item.r and item.l<l+size then return end end
        table.insert(labels,{y=Y,l=l,r=l+size})
        local hover=g.hit(l,Y-13,size,25,action)
        g.box(l,Y-13,size,25,if hover then accent else ink,0.94)
        g.text(name,l+size/2,Y-10,15,if hover then ink else color)
    end
    if m.mark then label(m.mark,"WAYPOINT",accent,"keepMark") end
    if m.waypoint then label(m.waypoint,"GTA GPS",if m.mark then dim else accent,"selectGPS") end
    if s.pin then label(s.pin,"PIN",accent,"mapPin") end
    for i,p in places do label(p,p.name,white,"region"..i) end
    for i,p in s.sites do label(p,p.name,dim,"quick"..i) end
    -- One marker per group, with a bounded number of visible cells for
    -- large, dispersed armies. Crew use the transport's marker.
    local seen,groups,markers={},{},0
    local function dot(p,side)
        if markers>=80 then return end
        local X,Y=pos(p,7)
        if not X then return end
        local key=math.floor(X/9)*1000+math.floor(Y/9)*4+side
        if seen[key] then return end
        seen[key]=true
        g.box(X-5,Y-5,10,10,colors[side])
        markers+=1
    end
    for _,list in {r.vehicles,r.units} do
        for _,actor in list do
            if actor.dead or actor.gone or not actor.pos or not actor.ready or actor.ride then continue end
            if not actor.team then dot(actor.pos,actor.side) continue end
            local p=groups[actor.team] or {x=0,y=0,count=0}
            p.x+=actor.pos.x
            p.y+=actor.pos.y
            p.count+=1
            groups[actor.team]=p
        end
    end
    for team,p in groups do dot({x=p.x/p.count,y=p.y/p.count},team.side) end
    if cameraX then g.icon("target",cameraX,cameraY,34,accent,"+") end
    g.text("N",x+w-18,y+10,17,white)
    g.card(left,y,299,h)
    g.text("REGIONS",left+19,y+16,19,white,0)
    for i,p in places do
        g.btn("region"..i,left+14,y+56+(i-1)*45,271,40,p.name,false,"pin",17)
    end
    g.text("LOCATIONS",left+19,y+523,19,white,0)
    for i,p in s.sites do
        g.btn("quick"..i,left+14,y+568+(i-1)*50,271,44,p.name,false,"battle",17)
    end
    g.btn("mapHome",left+14,y+h-147,271,42,"HOME")
    g.btn(if s.pin then "mapPin" else 0,left+14,y+h-100,271,42,"GO TO PIN")
    local dest=m.mark or m.waypoint
    g.btn(if dest then "mapWaypoint" else 0,left+14,y+h-53,271,42,"TELEPORT TO WAYPOINT",dest~=nil,nil,17)
    g.card(right,y,299,h)
    g.text("NAVIGATION",right+18,y+16,19,white,0)
    for i,l in {"Click to set a waypoint","Drag or WASD to pan","Wheel to zoom","T / Esc / RMB to close"} do
        g.text(l,right+18,y+60+(i-1)*34,17,dim,0)
    end
    g.btn("overview",right+14,y+197,271,40,"WORLD VIEW",false,nil,17)
    g.btn("mapSave",right+14,y+244,132,40,"PIN HERE",false,nil,16)
    g.btn("mapScout",right+153,y+244,132,40,if s.scout then "SET FIELD" else "SCOUT",s.scout,nil,16)
    g.icon("target",right+29,y+314,31,accent,"+")
    g.text("CAMERA",right+60,y+301,18,white,0)
    for i=1,r.sides do
        g.box(right+20,y+303+i*40,18,18,colors[i])
        g.text(teams[i],right+60,y+300+i*40,18,white,0)
        g.text(tostring(totals[i]),right+274,y+300+i*40,18,colors[i],2)
    end
    g.box(right+14,y+501,271,151,C.raised)
    g.box(right+14,y+501,4,151,accent)
    g.text("M   GTA MAP",right+32,y+516,19,accent,0)
    g.text("Set a waypoint in GTA",right+32,y+552,17,white,0)
    g.text("R   Return to RTS",right+32,y+578,17,dim,0)
    if m.mark then
        g.btn("selectGPS",right+26,y+606,246,38,if m.waypoint then "USE GTA GPS" else "CLEAR MARK",false,nil,16)
    else
        g.text("O   Teleport to waypoint",right+32,y+604,17,if m.waypoint then accent else dim,0)
    end
    g.text("GRID",right+18,y+670,17,dim,0)
    g.text(step.." M",right+278,y+670,17,white,2)
    g.text("ZOOM",right+18,y+706,17,dim,0)
    g.text(string.format("%.1fx",m.z),right+278,y+706,17,accent,2)
    local dx,dy=fraction(a,s.u,s.v)
    local preview=if hot and dx then {x=m.x+dx*width/m.z,y=m.y-dy*height/m.z} else dest
    if preview then
        g.text(if hot then "DESTINATION" elseif m.mark then "WAYPOINT" else "GTA GPS",right+18,y+h-125,17,dim,0)
        g.text(string.format("X    %.1f",preview.x),right+18,y+h-86,20,white,0)
        g.text(string.format("Y    %.1f",preview.y),right+18,y+h-52,20,white,0)
    end
    g.card(left,y+h+6,w+622,46)
    g.text(if m.notice and s.age<m.untilTime then m.notice elseif painted then "Location survey    /    Camera only    /    Simulation stays live" else "Camera only    /    Wait for terrain before placing    /    Simulation stays live",g.w/2,y+h+18,17,dim)
end

return Map
