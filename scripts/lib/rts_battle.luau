-- Commands use displayed screen positions and stable unit references. Only the
-- script tick may turn them into native calls. The HUD consumes cached state.
local I=require("rts_infantry")
local R=require("rts_roster")
local Battle={}
local call=vise.native.call

local function alive(u)
    return u.ready and not u.dead and u.pos~=nil
end

local function counts(r)
    local blue,red,selected=0,0,0
    for _,u in r.units do
        if alive(u) then
            if u.side==1 then blue+=1 else red+=1 end
            if u.selected then selected+=1 end
        end
    end
    return blue,red,selected
end

function Battle.hit(screen,u,v,w,h)
    local best,hit=math.huge,nil
    for _,icon in screen do
        local d=((icon.u-u)*w)^2+((icon.v-v)*h)^2
        if d<=math.max(15,h*0.016)^2 and d<best then best,hit=d,icon.unit end
    end
    return hit
end

function Battle.select(r,event)
    for _,u in r.units do u.selected=false end
    if not event.drag then
        local u=Battle.hit(event.screen,event.u,event.v,event.w,event.h)
        if u and alive(u) then u.selected=true end
        return
    end
    local side=nil
    -- A box may span both armies. Prefer Blue and never mix factions.
    for _,icon in event.screen do
        if (icon.u-event.u)*(icon.u-event.x0)<=0 and (icon.v-event.v)*(icon.v-event.y0)<=0
            and alive(icon.unit) then
            icon.unit.selected=true
            side=math.min(side or 2,icon.unit.side)
        end
    end
    for _,u in r.units do if u.side~=side then u.selected=false end end
end

function Battle.squad(r)
    local squad={}
    for _,u in r.units do
        if alive(u) and u.selected then table.insert(squad,u) end
    end
    return squad
end

local function begin(r)
    if r.cleaning or R.busy(r) then r.status="Wait for preparation" return false end
    local blue,red=counts(r)
    if blue==0 or red==0 then r.status="Both sides required" return false end
    if not r.fighting then
        r.fighting=true
        I.relationships(r.groups,true)
        R.note(r,string.format("Battle %dv%d",blue,red))
    end
    return true
end

local function halt(r,message)
    if r.groups[2] then I.relationships(r.groups,false) end
    r.fighting=false
    for _,u in r.units do
        if alive(u) and I.live(u) then I.hold(u) end
    end
    R.note(r,message)
end

function Battle.toggle(r)
    if r.cleaning then return end
    if r.fighting then halt(r,"Battle stopped") else begin(r) end
end

function Battle.target(r,squad,enemy)
    if #squad==0 or not alive(enemy) or enemy.side==squad[1].side then return end
    if not I.live(enemy) then return end
    local n=0
    for _,u in squad do
        if alive(u) and u.side~=enemy.side and I.live(u) then
            if n==0 and not begin(r) then return end
            I.attack(u,enemy,r.now)
            n+=1
        end
    end
    if n>0 then R.note(r,string.format("%d attack #%d",n,enemy.id)) end
end

function Battle.point(r,origin,p)
    if r.cleaning then return end
    if p.side then R.enqueue(r,p.side,p) return end
    local squad=p.squad
    if not squad or #squad==0 then return end
    local n=0
    local cols=math.ceil(math.sqrt(#squad))
    local rows=math.ceil(#squad/cols)
    local assigned={}
    for i,u in squad do
        if not alive(u) or not I.live(u) then continue end
        local row=math.floor((i-1)/cols)
        local width=math.min(cols,#squad-row*cols)
        local q=I.destination(origin,{
            x=p.x+((i-1)%cols-(width-1)/2)*1.9,
            y=p.y+(row-(rows-1)/2)*1.9,z=p.z},false)
        if not q then continue end
        for _,other in assigned do
            if I.distance2(q,other)<1 then q=nil break end
        end
        if q then
            I.move(u,q,r.now)
            table.insert(assigned,q)
            n+=1
        end
    end
    R.note(r,string.format("Move %d/%d",n,#squad))
end

local function progress(r,u)
    local m=u.move
    if not m then return end
    local why
    if I.distance2(u.pos,m.point)<1.25^2 and math.abs(u.pos.z-m.point.z)<2 then
        why="Arrived"
    else
        if I.distance2(u.pos,m.anchor)>0.5^2 then m.anchor,m.changed=u.pos,r.now end
        if call("TASK::GET_NAVMESH_ROUTE_RESULT","h->u32",u.handle)==2 then
            m.blocked=m.blocked or r.now
        else
            m.blocked=nil
        end
        if m.blocked and r.now-m.blocked>=1 then why="No route"
        elseif r.now-m.changed>=5 then why="Stalled"
        elseif r.now-m.start>=35 then why="Timed out" end
    end
    if why then
        if I.live(u) then I.hold(u) end
        R.note(r,why.." #"..u.id)
    end
end

local function observe(r,u)
    local h=u.handle
    local exists=call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
    if exists==false then
        u.dead,u.selected,u.gone=true,false,true
        R.note(r,"Missing #"..u.id)
        return
    end
    assert(exists==true,"Unit existence unknown")
    u.hp=call("ENTITY::GET_ENTITY_HEALTH","h->i32",h)
    if u.hp<=0 or call("ENTITY::IS_ENTITY_DEAD","h->b",h) then
        u.dead,u.selected=true,false
        R.note(r,"Fallen #"..u.id)
        return
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert(math.abs(x)<100000 and math.abs(y)<100000 and math.abs(z)<100000,"Bad unit coordinates")
    u.pos={x=x,y=y,z=z}
    if r.now>=(u.audit or 0) then
        assert(I.identity(u)=="owned","Unit identity changed #"..u.id)
        u.audit=r.now+1
    end
    if u.target and alive(u.target) and r.now>=u.checkCombat then
        u.checkCombat=r.now+3
        if call("PED::IS_PED_IN_COMBAT","h,h->b",h,u.target.handle)==false then
            if I.live(u) and I.live(u.target) then
                I.attack(u,u.target,r.now)
                vise.log("[RTS Units] Combat retry #"..u.id.." -> #"..u.target.id)
            end
        end
    end
    progress(r,u)
end

local function auto(r)
    local blue,red=counts(r)
    if blue==0 or red==0 then
        halt(r,if blue==red then "Draw" elseif blue>0 then "Blue wins" else "Red wins")
        return
    end
    -- Issue once per acquisition. Rockstar owns pathing, aim, cover and fire.
    local checked={}
    local function valid(u)
        if checked[u]==nil then checked[u]=I.live(u) end
        return checked[u]
    end
    for _,u in r.units do
        if not alive(u) or u.move or (u.target and alive(u.target)) then continue end
        local target,distance=nil,math.huge
        for _,v in r.units do
            if alive(v) and v.side~=u.side then
                local d=I.distance2(u.pos,v.pos)
                if d<distance and valid(v) then target,distance=v,d end
            end
        end
        if target and valid(u) then I.attack(u,target,r.now) end
    end
end

function Battle.tick(r,project,moved)
    if r.cleaning then return end
    -- Stagger reads over several ticks. Refresh projection immediately on pan.
    local n=#r.units
    local budget=math.ceil(n/5)
    local start=r.cursor or 0
    for i=1,n do
        local index=(start+i-1)%n+1
        local u=r.units[index]
        if not u.ready or u.dead then continue end
        local refresh=not u.pos or (budget>0 and r.now>=u.nextRead)
        if refresh then
            observe(r,u)
            u.nextRead=r.now+0.1
            r.cursor=index
            budget-=1
        end
        if alive(u) and (moved or refresh) then
            local ok,x,y=pcall(project,u.pos)
            if ok and x and x>=0 and x<=1 and y>=0 and y<=1 then
                u.x,u.y=x,y
            else
                u.x,u.y=nil,nil
            end
        end
    end
    if r.fighting then auto(r) end
end

function Battle.draw(r,mode,row,w,h)
    local blue,red,selected=counts(r)
    local label=if mode==1 then "Blue" elseif mode==2 then "Red" else "Select"
    row(8,"1 Blue   2 Red   3 Select   Space Fight/Stop",true)
    row(9,string.format("%s   Blue %d   Red %d   Selected %d",label,blue,red,selected))
    row(10,(if r.fighting then "LIVE" else "Setup").."  Backspace reset  |  "..r.status,true)
    local screen={}
    if r.cleaning then return screen end
    local ui=vise.ui
    for _,u in r.units do
        if not alive(u) or not u.x then continue end
        table.insert(screen,{u=u.x,v=u.y,unit=u})
        local x,y=u.x*w,u.y*h
        local red,green,blue=1,0.26,0.2
        if u.side==1 then red,green,blue=0.15,0.6,1 end
        ui.draw_rect(x-5,y-5,10,10,red,green,blue,1,5)
        ui.draw_rect(x-15,y-18,30,6,0.04,0.04,0.04,1)
        ui.draw_rect(x-14,y-17,28*math.clamp(u.hp/math.max(1,u.maxHp),0,1),4,red,green,blue,1)
        if u.selected then ui.draw_rect_outline(x-11,y-11,22,22,1,1,0.45,1,11,2) end
    end
    return screen
end

return Battle
