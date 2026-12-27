-- One hit map per presented frame, in normalized viewport coordinates.
-- Rows store the actual unit reference so a late release cannot pick a new unit.
local Hud={}
local ink={0.035,0.049,0.063}
local panel={0.085,0.11,0.135}
local tile={0.145,0.181,0.216}
local line={0.22,0.273,0.32}
local dim={0.66,0.74,0.79}
local white={0.946,0.97,1}
local mint={0.41,1,0.81}
local blue={0.26,0.76,1}
local red={1,0.37,0.33}
local amber={1,0.8,0.4}
local marks={blue,red}
local compass={"N","NE","E","SE","S","SW","W","NW"}
local pageSize=5

function Hud.hit(s,u,v)
    if not s.regions or not u then return end
    for i=#s.regions,1,-1 do
        local area=s.regions[i]
        if u>=area[1] and u<=area[3] and v>=area[2] and v<=area[4] then return area[5] end
    end
end

local function hint(s,r,terrain,n)
    if s.scout then
        if r.noticeUntil and r.now<r.noticeUntil then return r.status,amber end
        return s.mapMessage,if s.collision then mint else amber
    end
    if s.mapWarning then return s.mapWarning,amber end
    if s.tracking then return "SHIFT H   CLEAN VIEW    WASD   FREE",mint end
    if r.search then return "SCANNING FOR UNLOCKED DOORS",amber end
    if r.cleaning then return r.status,amber end
    if s.layout then return string.format("DEPLOYING     %02d / %02d",#r.units,s.layout.n*2),mint end
    if r.noticeUntil and r.now<r.noticeUntil and r.status~=r.result then return r.status,white end
    if r.result then return r.result,if r.result=="Blue wins" then blue elseif r.result=="Red wins" then red else white end
    if terrain.status~="RMB mark   Delete clear" and not terrain.point then return terrain.status,amber end
    if s.spawn==3 or s.spawn==4 then
        return if s.spawn==3 then "PLACE BLUE VAN" else "PLACE RED VAN",marks[s.spawn-2]
    end
    for _,u in r.units do
        if u.selected and u.ride then
            return if u.ride.phase=="aboard" then "RMB DRIVE    U UNLOAD" else "BOARDING",mint
        end
    end
    if n==1 and not s.spawn then
        for _,u in r.units do
            if u.selected and u.inside then return "INSIDE     C  ROOM VIEW     HOME  OVERHEAD",amber end
        end
    end
    if n>0 and not s.spawn then return string.format("%02d SELECTED     RMB ORDER     C FOCUS",n),mint end
    if s.spawn then
        return "CLICK GROUND TO PLACE "..(if s.spawn==1 then "BLUE" else "RED"),if s.spawn==1 then blue else red
    end
    if #r.units==0 then return "PLACE INFANTRY   /   CHOOSE A MATCH",dim end
    return if r.fighting then "BATTLE LIVE     SPACE TO HOLD" else "DRAG TO SELECT     SPACE TO FIGHT",dim
end

-- The in-game backend spends one shared sprite per glyph. Keep the roster
-- paged and keep the overlay independent of entity count and native queries.
function Hud.draw(ui,s,r,t,w,h,blues,reds,selected)
    local scale=math.min(h/1080,w/1440)
    local mid,bottom=w/scale/2,h/scale
    local left,right=26,mid*2-286
    local mx,my=s.u*w/scale,s.v*h/scale
    local regions={}
    local function hit(x,y,width,height,action)
        table.insert(regions,{x/(2*mid),y/bottom,(x+width)/(2*mid),(y+height)/bottom,action})
        return mx>=x and mx<=x+width and my>=y and my<=y+height
    end
    local function box(px,py,ww,hh,color,alpha)
        ui.draw_rect(px*scale,py*scale,ww*scale,hh*scale,color[1],color[2],color[3],alpha or 1)
    end
    local function stroke(x0,y0,x1,y1,px,color)
        ui.draw_line(x0*scale,y0*scale,x1*scale,y1*scale,color[1],color[2],color[3],1,px*scale)
    end
    local function label(str,px,py,size,color,align,bold)
        local a=align or 1
        if ui.draw_text_px then
            if ui.draw_text_px(px*scale,py*scale,str,size*scale,color[1],color[2],color[3],1,
                if bold then 2 else 1,a)~=false then return end
        end
        ui.draw_text((px-a*#str*size*0.24)*scale,py*scale,str,color[1],color[2],color[3],1)
    end

    local function title(x,text)
        box(x,26,260,56,panel,0.96)
        box(x,26,260,3,mint)
        for i=0,1 do
            stroke(x+17,53+8*i,x+28,46+8*i,3,mint)
            stroke(x+28,46+8*i,x+39,53+8*i,3,mint)
        end
        label(text,x+54,41,22,white,0,true)
    end
    local function button(id,x,y,wid,key,name,tint,active,muted)
        local hover=hit(x,y,wid,52,id)
        local fill=if active then tint elseif hover then line else tile
        box(x,y,wid,52,fill,if active or hover then 1 else 0.79)
        if not active then box(x,y,4,52,if muted then line else tint) end
        local fg=if active then ink elseif muted then dim else white
        local pad=if wid>140 then 18 else 12
        label(key,x+pad,y+17,15,if active then ink else dim,0,true)
        label(name,x+wid-pad,y+14,19,fg,2,true)
    end
    local time=math.floor(r.duration or 0)
    local state=if s.scout then "SCOUT" elseif r.result then "FINAL" elseif r.fighting then "LIVE" elseif (r.duration or 0)>0 then "HOLD" else "SETUP"
    local accent=if r.fighting then amber else mint
    hit(mid-296,26,592,78,0)
    box(mid-296,26,592,78,ink,0.95)
    box(mid-294,28,228,74,panel)
    box(mid+66,28,228,74,panel)
    box(mid-296,26,5,78,blue)
    box(mid+291,26,5,78,red)
    label("BLUE",mid-268,43,23,blue,0,true)
    label("RED",mid+268,43,23,red,2,true)
    label(string.format("%02d",blues),mid-88,35,37,white,2,true)
    label(string.format("%02d",reds),mid+88,35,37,white,0,true)
    for i,n in {blues,reds} do
        local left=if i==1 then mid-268 else mid+88
        local fraction=math.clamp(n/math.max(1,r.peak or 0),0,1)
        box(left,83,180,5,line)
        if n>0 then box(left+(if i==1 then 180*(1-fraction) else 0),83,180*fraction,5,if i==1 then blue else red) end
    end
    label(state,mid,37,16,accent,1,true)
    label(string.format("%02d:%02d",math.floor(time/60),time%60),mid,59,23,white,1,true)


    local heading=(-math.deg(s.yaw))%360
    local dir=compass[math.floor(heading/45+0.5)%8+1]
    hit(mid-111,104,222,37,0)
    box(mid-111,104,222,37,ink,0.87)
    label(string.format("%s  %03d",dir,math.floor(heading+0.5)%360),mid-53,112,17,white,1,true)
    box(mid-2,112,2,18,line)
    label(string.format("%02d M",math.floor(s.height+0.5)),mid+54,112,17,dim,1,true)
    for _,van in r.vehicles do
        if (s.tracking and s.hide) or not van.ready or not van.u then continue end
        local px,py=van.u*mid*2,van.v*bottom
        local key=if van.side==1 then "car1" else "car2"
        if not ui.badge or not ui.badge(key,px*scale,py*scale,52*scale) then
            box(px-25,py-16,50,32,ink)
            label("VAN",px,py-12,17,marks[van.side],1,true)
        end
        if next(van.seats) then
            box(px-21,py-41,42,21,ink)
            label(tostring(van.aboard or 0),px,py-40,16,white,1,true)
        end
    end
    if s.origin then
        local km=math.sqrt((s.x+s.east-s.origin.x)^2+(s.y+s.north-s.origin.y)^2)/1000
        hit(mid-100,141,200,32,0)
        box(mid-100,141,200,32,ink,0.83)
        label(string.format("%s    %.2f KM",if s.scout then "SCOUT" else "FIELD",km),mid,147,15,mint,1,true)
    end
    local d=r.door
    if d and d.u and not (s.tracking and s.hide) then
        local px,py=d.u*mid*2,d.v*bottom
        box(px-18,py-18,36,36,ink,0.94)
        if not ui.badge or not ui.badge("building",px*scale,py*scale,29*scale,{255,195,80,1}) then
            label("G",px,py-13,21,amber,1,true)
        end
        box(px-18,py+16,36,3,amber)
    end
    local compact=#r.units>14
    if not s.hide then
        local x=right+12
        hit(right,26,260,884,0)
        box(right,82,260,828,ink,0.86)
        title(right,"CREATE")
        label("INFANTRY",x+6,99,15,dim,0,true)
        button(1,x,128,114,"1","BLUE",blue,s.spawn==1,r.fighting)
        button(2,x+122,128,114,"2","RED",red,s.spawn==2,r.fighting)
        button(3,x,188,236,"3","SELECT",mint,not s.spawn)
        label("MATCH",x+6,269,15,dim,0,true)
        local locked=#r.units>0 or s.layout or #r.vehicles>0
        button(4,x,298,114,"4","3v3",mint,false,locked)
        button(5,x+122,298,114,"5","5v5",mint,false,locked)
        button(6,x,358,114,"6","10v10",mint,false,locked)
        button(12,x+122,358,114,"7","20v20",mint,false,locked)
        button(17,x,418,114,"8","30v30",mint,false,locked)
        button(18,x+122,418,114,"9","40v40",mint,false,locked)
        local name=if r.fighting then "HOLD" elseif (r.duration or 0)>0 and not r.result then "RESUME" else "FIGHT"
        button(7,x,505,236,"SPACE",name,accent,r.fighting or (blues>0 and reds>0 and not s.layout))
        button(8,x,565,236,"BS","RESET",red)
        button(19,x,641,236,"G",if r.search then "CANCEL" elseif d then "ENTER" else "FIND DOOR",amber,d~=nil,r.fighting)
        button(20,x,722,236,"N",if s.scout then "SET FIELD" else "SCOUT",mint,s.scout,s.layout~=nil)
        button(21,x,782,236,"O","WAYPOINT",mint,false,s.layout~=nil)
        button(9,x,842,236,"SHIFT H","HIDE UI",dim)

        hit(right,916,260,111,0)
        box(right,916,260,111,ink,0.88)
        label("TRANSPORT",x+6,927,15,dim,0,true)
        label("VAN   /   6",x+40,927,15,dim,0,true)
        button(22,x,960,114,if s.side~=2 then "0" else " ","BLUE",blue,s.spawn==3,r.fighting)
        button(23,x+122,960,114,if s.side==2 then "0" else " ","RED",red,s.spawn==4,r.fighting)
        local showHelp=s.help or #r.units==0
        local y=82
        if showHelp then
            local rows=if s.help and #r.units==0 then {
                "1 / 2   Infantry","0   Transport","3   Select","Drag   Select","RMB   Order",
                "G   Find door","G   Enter","U   Unload","N   Scout","N   Set field","O   Waypoint"
            } elseif compact then {
                "Wheel   Zoom","MMB   Orbit","WASD   Pan","RMB   Order","F2   Exit"
            } else {
                "WASD   Pan","Shift   Fast","Wheel   Zoom","MMB   Orbit","Q E   Rotate","R F   Tilt",
                "C   Focus","Home   Recenter","Drag   Select","RMB   Order","F2   Exit"
            }
            local tall=78+#rows*39
            hit(left,26,260,tall+56,0)
            box(left,y,260,tall,ink,0.84)
            title(left,"CONTROLS")
            for i,text in rows do
                label(text,left+24,y+39*i-19,20,white,0,false)
            end
            y+=tall-62
        else
            local lists={{},{}}
            for _,u in r.units do
                if u.ready and not u.dead and u.pos then table.insert(lists[u.side],u) end
            end
            local count=math.min(#lists[1],pageSize)+math.min(#lists[2],pageSize)
            local tall=246+count*37
            hit(left,26,260,tall+56,0)
            box(left,y,260,tall,ink,0.86)
            title(left,"EDIT")
            for side,list in lists do
                local tint=marks[side]
                local pages=math.max(1,math.ceil(#list/pageSize))
                local page=math.clamp(s.pages[side],1,pages)
                s.pages[side]=page
                local start=(page-1)*pageSize
                local px=left+12
                y+=14
                local hover=hit(px,y,236,45,9+side)
                box(px,y,236,45,if hover then line else tile)
                box(px,y,4,45,tint)
                label(if side==1 then "BLUE" else "RED",px+18,y+10,20,tint,0,true)
                if pages>1 then
                    label(string.format("%d/%d",page,pages),px+153,y+12,16,dim,1,true)
                    local hot=hit(px+188,y,48,45,12+side)
                    box(px+188,y,48,45,if hot then tint else line)
                    label(">",px+212,y+8,22,if hot then ink else white,1,true)
                else
                    label("ALL",px+218,y+12,16,dim,2,true)
                end
                y+=49
                for i=start+1,math.min(start+pageSize,#list) do
                    local unit=list[i]
                    local hot=hit(px,y,236,37,unit)
                    if hot or unit.selected then box(px,y,236,36,if hot then line else tile) end
                    local fill=if unit.selected then mint else tint
                    local hp=math.clamp(unit.hp/math.max(1,unit.maxHp),0,1)
                    if not compact then
                        box(px+13,y+10,3,15,fill)
                        box(px+99,y+16,119,5,line)
                    end
                    label(string.format("%02d",unit.id),px+32,y+6,18,if unit.selected then mint else white,0,true)
                    if unit.inside then label("IN",px+80,y+8,14,amber,1,true)
                    elseif unit.ride then label(if unit.ride.seat==-1 then "D" else "P",px+80,y+8,14,mint,1,true)
                    elseif unit.holstered then label("H",px+80,y+8,14,amber,1,true) end
                    box(px+99,y+16,119*hp,5,fill)
                    y+=37
                end
            end
            button(15,left+12,y+14,236,"C","FOCUS",mint,false,selected==0 and not t.point)
            y+=74
        end
        button(16,left+12,y,236,"H",if s.help then (if #r.units>0 then "ROSTER" else "CAMERA") else "HELP",dim)
        if #r.units==0 and #r.vehicles==0 and not s.layout and not r.cleaning and s.sites then
            local top=y+78
            hit(left,top,260,370,0)
            box(left,top,260,370,ink,0.86)
            box(left,top,260,3,mint)
            label("LOCATIONS",left+17,top+15,17,mint,0,true)
            for i,site in s.sites do
                local active=(s.x+s.east-site.x)^2+(s.y+s.north-site.y)^2<4
                button(24+i,left+12,top+48+60*(i-1),236,"0"..i,site.name,dim,active)
            end
            button(29,left+12,top+295,114,"+","PIN",mint)
            button(30,left+134,top+295,114,">","GO",mint,false,not s.pin)
        end
        if #r.units>0 then
            button(31,left+12,y+66,236,"SHIFT C","FOLLOW CAM",mint,s.tracking,s.layout~=nil)
            y+=64
        end
        if #r.vehicles>0 then button(24,left+12,y+72,236,"U","UNLOAD",amber) end
    end
    local message,tint=hint(s,r,t,selected)
    local length=math.clamp(#message*11+62,296,650)
    if s.hide then
        hit(mid-90,bottom-65,180,42,9)
        box(mid-90,bottom-65,180,42,ink,0.78)
        label("SHIFT H   EDITOR",mid,bottom-54,17,white,1,true)
    else
        hit(mid-length/2,bottom-76,length,48,0)
        box(mid-length/2,bottom-76,length,48,ink,0.91)
        label(message,mid,bottom-63,18,tint,1,true)
    end
    s.regions=regions
end

return Hud
