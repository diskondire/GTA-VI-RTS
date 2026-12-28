-- Compose a presented-frame hit map from the last projected actor records.
-- Separation offsets move labels only. Body segments, squad centroids and
-- vehicle bounds remain available at their original screen coordinates.
local F=require("rts_factions")
local C=require("rts_carbon")
local M={}

function M.contains(mark,u,v)
    return mark and math.abs(mark.u-u)<=mark.rx and math.abs(mark.v-v)<=mark.ry
end

local targets={{0,0},{0,1},{0,-1},{1,0},{-1,0},{1,1},{-1,1},{1,-1},{-1,-1},{0,2},{0,-2},{2,0},{-2,0}}

local function layout(w,h,altitude)
    local scale=math.min(h/720,w/1100)*math.clamp(30/(altitude or 34),0.59,1.10)
    local dx,dy=55*scale,48*scale
    local bins={}
    local function open(x,y)
        local key=math.floor(x/dx)+math.floor(y/dy)*1024
        for row=key-1024,key+1024,1024 do
            for i=row-1,row+1 do
                local other=bins[i]
                if other and math.abs(x-other.x)<dx-0.01 and math.abs(y-other.y)<dy-0.01 then return false end
            end
        end
        return true
    end
    return scale,function(u,v,car)
        if u<0 or u>1 or v<0 or v>1 then return end
        local x,y=math.clamp(u*w,dx/2,w-dx/2),math.clamp(v*h,dy/2,h-dy/2)
        for _,offset in targets do
            local a,b=x+offset[1]*dx,y+offset[2]*dy
            if a>=dx/2 and b>=dy/2 and a<=w-dx/2 and b<=h-dy/2 and open(a,b) then
                x,y=a,b
                break
            end
        end
        local mark={x=x,y=y,u=x/w,v=y/h,rx=(if car then 23 else 18)*scale/w,ry=18*scale/h}
        bins[math.floor(x/dx)+math.floor(y/dy)*1024]=mark
        return mark
    end
end

local function badge(ui,m,scale,side,kind,selected,count,hp,strip)
    local x,y=m.x,m.y
    local car=kind=="car"
    local width=if car then 80 else 66
    local key="mark"..side.."_"..(if selected then 1 else 0).."_"..kind
    local painted=ui.tile and ui.tile(key,x-width*scale/3,y-32.5*scale/1.5,width*scale/1.5,70*scale/1.5)
    if not painted then
        local color=C.marks[side]
        ui.draw_rect(x-18*scale,y-17*scale,36*scale,34*scale,0.08,0.1,0.11,1)
        ui.draw_rect(x-13*scale,y-3*scale,6*scale,6*scale,color[1],color[2],color[3],1)
    end
    if not painted or kind=="team" or car then
        local size=(if count<10 then 13 else 11)*scale
        local tx=x+(if car then 8 else 5)*scale
        if not ui.draw_text_px or ui.draw_text_px(tx,y-0.61*size,tostring(count),size,1,1,1,1,2,1)==false then
            ui.draw_text(tx-size/2,y-size/2,tostring(count),1,1,1,1)
        end
        if strip then
            ui.draw_rect(x-17*scale,y+21.5*scale,34*scale,2*scale,0.25,0.28,0.30,1)
            ui.draw_rect(x-17*scale,y+21.5*scale,34*scale*hp,2*scale,0.45,0.79,0.55,1)
        end
    end
end

function M.draw(r,ui,w,h,altitude,budget,selectedCar)
    local screen,cars,teams={},{},{}
    local scale,place=layout(w,h,altitude)
    -- Taper the squad count, plate and health strip together on wide views.
    local squadScale=scale*math.clamp(0.70-0.0005*math.max(0,(altitude or 34)-50),0.61,0.70)
    -- Soldiers remain smaller than their squad. Stop enlarging at about
    -- 28 px wide on a 1080p display, even at minimum camera height.
    local soldierScale=math.min(squadScale*0.77,math.min(h/720,w/1100)*0.42)
    -- Keep body hits even when reinforcements exceed the draw allowance.
    -- A vehicle or squad needs the tile plus its count. Reserve selected
    -- badges first, then spend spare pieces on optional health strips.
    local pending,required,priority={},0,0
    local function queue(hit,u,v,side,kind,selected,count,hp,strip)
        if u<0 or u>1 or v<0 or v>1 then return end
        local cost=if kind=="car" or kind=="team" then 1+#tostring(count) else 1
        required+=cost
        if selected then priority+=cost end
        table.insert(pending,{hit=hit,u=u,v=v,side=side,kind=kind,selected=selected,count=count,hp=hp,strip=strip,cost=cost})
    end
    for _,v in r.vehicles do
        if not F.alive(v) or not v.box or not v.u then continue end
        local box=table.clone(v.box)
        table.insert(cars,box)
        box.mark=nil
        local selected=selectedCar(v)
        local health,max=0,0
        for _,u in v.seats do
            if F.alive(u) then health+=u.hp or 0 max+=u.maxHp or 0 end
        end
        local hp=math.clamp(health/math.max(max,1),0,1)
        queue(box,v.u,v.v,v.side,"car",selected,v.aboard or 0,hp,max>0 and (hp<1 or selected))
    end
    for _,u in r.units do
        if not u.team or not F.alive(u) then continue end
        local g=teams[u.team]
        if not g then
            g={visible=0,x=0,y=0,n=0,hp=0,max=0}
            teams[u.team]=g
        end
        g.n+=1
        g.hp+=u.hp or 0
        g.max+=u.maxHp or 0
        if u.selected then g.selected=true end
        if u.x and (not u.ride or u.ride.phase=="boarding") then
            g.x+=u.x g.y+=u.y g.visible+=1
        end
    end
    for _,u in r.units do
        if not F.alive(u) or not u.x or (u.ride and u.ride.phase~="boarding") then continue end
        local hit={u=u.x,v=u.y,unit=u,baseX=u.baseX,baseY=u.baseY}
        table.insert(screen,hit)
        local group=teams[u.team]
        if group and group.drawn then continue end
        if group then
            group.drawn=true
            hit={u=group.x/group.visible,v=group.y/group.visible,unit=u,squad=true}
            table.insert(screen,hit)
        end
        local hp=math.clamp((if group then group.hp else u.hp or 0)/math.max(1,if group then group.max else u.maxHp or 0),0,1)
        if group then
            queue(hit,hit.u,hit.v,u.side,"team",group.selected,group.n,hp,group.selected or hp<1)
        else
            local level=if hp>=1 then 10 else math.min(9,math.floor(hp*10+0.5))
            queue(hit,hit.u,hit.v,u.side,level,u.selected,1,hp,false)
        end
    end
    local extra=math.max(0,budget-required)
    for _,b in pending do
        if b.selected then priority-=b.cost
        elseif budget-b.cost<priority then continue end
        if b.cost>budget then continue end
        local mark=place(b.u,b.v,b.kind=="car")
        b.hit.mark=mark
        local strip=b.strip and extra>=2
        -- Retain the generous pointer target around the smaller tile.
        local size=if b.kind=="car" then scale elseif b.kind=="team" then squadScale else soldierScale
        badge(ui,mark,size,b.side,b.kind,b.selected,b.count,b.hp,strip)
        budget-=b.cost
        if strip then extra-=2 budget-=2 end
    end
    local wounded={}
    for _,u in r.units do
        if budget<1 then break end
        if not u.incapacitated or not u.x or u.gone then continue end
        if u.team then
            if teams[u.team] or wounded[u.team] then continue end
            wounded[u.team]=true
        end
        if ui.badge then ui.badge("down"..u.side,u.x*w,u.y*h,20*scale) budget-=1 end
    end
    return screen,cars
end

return M
