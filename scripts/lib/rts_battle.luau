-- Commands use displayed screen positions and stable unit references. Only the
-- script tick may turn them into native calls. The HUD consumes cached state.
local I=require("rts_infantry")
local Motor=require("rts_transport")
local Entry=require("rts_entry")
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

local function fromVehicle(u,v)
    return u.ride and u.ride.v==v and v.seats[u.ride.seat]==u
end

function Battle.roster(r,choice)
    -- A van row or map hit selects the vehicle AND every reserved occupant.
    -- Direct passenger selection also exposes the vehicle's orders.
    for _,v in r.vehicles do
        v.selected=v.ready and not v.gone and (choice==v or (choice==v.side and next(v.seats)~=nil))
    end
    for _,u in r.units do
        u.selected=alive(u) and (choice==u or choice==u.side or (u.ride and u.ride.v.selected)) or false
    end
end

function Battle.select(r,event)
    if not event.drag then
        local v=Motor.hit(event)
        Battle.roster(r,v or Battle.hit(event.screen,event.u,event.v,event.w,event.h))
        return v
    end
    local x1,x2=math.min(event.x0,event.u),math.max(event.x0,event.u)
    local y1,y2=math.min(event.y0,event.v),math.max(event.y0,event.v)
    local side=nil
    local first
    Battle.roster(r,nil)
    for _,box in event.vehicles or {} do
        local v=box.vehicle
        local mx,my=event.h/event.w*0.02,0.02
        if v.ready and not v.gone and x1<=math.max(box.r,box.x+mx) and x2>=math.min(box.l,box.x-mx)
            and y1<=math.max(box.b,box.y+my) and y2>=math.min(box.t,box.y-my) then
            v.selected=true
            side=math.min(side or 2,v.side)
        end
    end
    for _,icon in event.screen do
        if icon.u>=x1 and icon.u<=x2 and icon.v>=y1 and icon.v<=y2 and alive(icon.unit) then
            icon.unit.selected=true
            side=math.min(side or 2,icon.unit.side)
        end
    end
    for _,v in r.vehicles do
        if v.side~=side then v.selected=false end
        if v.selected then
            first=first or v
            for _,u in v.seats do
                if alive(u) and fromVehicle(u,v) then u.selected=true end
            end
        end
    end
    for _,u in r.units do if u.side~=side then u.selected=false end end
    return first
end

function Battle.squad(r)
    local squad={}
    for _,u in r.units do
        if alive(u) and u.selected then table.insert(squad,u) end
    end
    return squad
end

local function begin(r)
    if r.cleaning or R.busy(r) then R.note(r,"Wait for preparation") return false end
    for _,v in r.vehicles do
        if next(v.seats) then R.note(r,"U - unload before combat") return false end
    end
    for _,u in r.units do
        if alive(u) and u.holstered then
            if not I.live(u) or not I.arm(u) or not I.drawn(u) then
                R.note(r,"Move #"..u.id.." to open ground")
                return false
            end
            u.holstered=nil
        end
    end
    local blue,red=counts(r)
    if blue==0 or red==0 then R.note(r,"Both sides required") return false end
    if not r.fighting then
        r.fighting=true
        r.result=nil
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
    local driven,vans,foot={},{},{}
    for _,u in squad do
        if not alive(u) then continue end
        if u.ride then
            local v=u.ride.v
            if not driven[v] and fromVehicle(u,v) and table.find(r.vehicles,v) then
                driven[v]=true
                table.insert(vans,v)
            end
        else
            table.insert(foot,u)
        end
    end
    -- Separate drop-off points for a convoy. Keep on-foot selections in
    -- formation to the rear instead of silently discarding their orders.
    local a,b=math.cos(origin.yaw or 0),math.sin(origin.yaw or 0)
    for i,v in vans do
        local offset=(i-(#vans+1)/2)*6
        Motor.drive(r,v,{x=p.x+a*offset,y=p.y+b*offset,z=p.z},R.note)
    end
    if #foot==0 then return end
    squad=foot
    if #vans>0 then p={x=p.x+7*b,y=p.y-7*a,z=p.z} end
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
    if m.entry then why=Entry.check(u,r.now) end
    if why then
        -- A confirmed room crossing or an expired entry attempt is terminal.
    elseif not m.entry and I.distance2(u.pos,m.point)<1.25^2 and math.abs(u.pos.z-m.point.z)<2 then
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
        elseif r.now-m.start>=(m.limit or 35) then why="Timed out" end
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
    local before=u.hp
    u.hp=call("ENTITY::GET_ENTITY_HEALTH","h->i32",h)
    if before and u.hp<before and not u.damaged then
        vise.log(string.format("[RTS Units] Hit #%d HP %d -> %d",u.id,before,u.hp))
        u.damaged=true
    end
    if u.hp<=0 or call("ENTITY::IS_ENTITY_DEAD","h->b",h) then
        u.dead,u.selected=true,false
        R.note(r,"Fallen #"..u.id)
        return
    end
    -- Wounded peds can stop fighting long before the engine reports death.
    -- Use the game's state. Keep the handle for reset and never apply damage.
    if u.hp<u.maxHp and r.now>=(u.checkInjury or 0) then
        u.checkInjury=r.now+0.5
        local fatal=call("PED::IS_PED_FATALLY_INJURED","h->b",h)
        local down=call("PED::IS_PED_INCAPACITATED","h->b",h)
        -- 1.0.2.1 can keep a wounded unit at 10 HP while the first two
        -- predicates are false. The additional game state distinguishes it
        -- from an armed, still active soldier with the same health.
        local wounded=not fatal and not down and call("PED::_IS_INCAPACITATED","h->b",h)
        if fatal or down or wounded then
            u.outSince=u.outSince or r.now
            if fatal or r.now-u.outSince>=0.8 then
                u.dead,u.selected,u.incapacitated=true,false,true
                R.note(r,"Incapacitated #"..u.id..(if wounded then " (injury)" else ""))
                return
            end
        else
            u.outSince=nil
        end
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert(math.abs(x)<100000 and math.abs(y)<100000 and math.abs(z)<100000,"Bad unit coordinates")
    u.pos={x=x,y=y,z=z}
    -- Travel outside the original view does not delete either army.
    -- Revalidate the handle and ownership before every further order.
    if r.now>=(u.audit or 0) then
        local state,why=I.identity(u)
        if u.ride and why=="vehicle" then u.audit=r.now+0.2 return end
        assert(state=="owned","Unit identity changed #"..u.id.." "..tostring(why or state))
        u.audit=r.now+1
    end
    if u.target and alive(u.target) then
        if not u.shot and r.now>=(u.sampleShot or 0) then
            u.sampleShot=r.now+0.34
            if call("PED::IS_PED_SHOOTING","h->b",h) then
                u.shot=true
                vise.log("[RTS Units] Firing #"..u.id.." side "..u.side)
            end
        end
    end
    if u.target and alive(u.target) and r.now>=u.checkCombat then
        u.checkCombat=r.now+3
        if call("PED::IS_PED_IN_COMBAT","h,h->b",h,u.target.handle)==false then
            if I.live(u) and I.live(u.target) then
                u.retries=(u.retries or 0)+1
                I.attack(u,u.target,r.now)
                if u.retries==1 or u.retries==3 then
                    vise.log(string.format("[RTS Units] Combat retry #%d (%d HP) -> #%d (%d HP) flee=%s gun=%s",
                        u.id,u.hp,u.target.id,u.target.hp,tostring(call("PED::IS_PED_FLEEING","h->b",h)),tostring(I.drawn(u))))
                end
            end
        end
    end
    progress(r,u)
end

local function auto(r)
    local blue,red=counts(r)
    if blue==0 or red==0 then
        r.result=if blue==red then "Draw" elseif blue>0 then "Blue wins" else "Red wins"
        halt(r,r.result)
        return
    end
    -- Issue once per acquisition. Rockstar owns pathing, aim, cover and fire.
    local dispatch=if #r.units<=10 then 10 else 6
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
        if target and valid(u) then
            if u.target and u.target~=target then
                vise.log("[RTS Units] Retarget #"..u.id.." -> #"..target.id)
            end
            u.retries=0
            I.attack(u,target,r.now)
            dispatch-=1
            if dispatch==0 then break end
        end
    end
end

function Battle.tick(r,project,moved)
    if r.cleaning then return end
    -- Stagger reads over several ticks. Refresh projection immediately on pan.
    local n=#r.units
    local budget=math.min(6,math.ceil(n/5))
    local start=r.cursor or 0
    for i=1,n do
        local index=(start+i-1)%n+1
        local u=r.units[index]
        if not u.ready or u.dead then continue end
        local refresh=not u.pos or (budget>0 and r.now>=u.nextRead)
        if refresh then
            observe(r,u)
            if r.cleaning then return end
            u.nextRead=r.now+0.1
            r.cursor=index
            budget-=1
        end
        if project and alive(u) and (moved or refresh) then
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

-- Reuse the observed unit positions for the camera. No extra actor queries.
-- Prioritize an explicit selection over the midpoint of the whole fight.
function Battle.center(r)
    local x,y,z,count,selected=0,0,0,0,false
    for _,u in r.units do
        if not alive(u) then continue end
        if u.selected and not selected then x,y,z,count,selected=0,0,0,0,true end
        if selected and not u.selected then continue end
        x+=u.pos.x
        y+=u.pos.y
        z+=u.pos.z
        count+=1
    end
    if count>0 then return x/count,y/count,z/count,selected end
end

function Battle.draw(r,mode,row,w,h,ui,diagnostics,clean)
    local blue,red,selected=counts(r)
    local label=if mode==1 then "Blue" elseif mode==2 then "Red" else "Select"
    row(8,"1 Blue  2 Red  3 Select   4 3v3  5 5v5  6 10v10",true)
    row(9,string.format("%s   Blue %d   Red %d   Selected %d",label,blue,red,selected))
    row(10,(if r.fighting then "LIVE" else "Setup").."  Space battle  BS reset  "..r.status,true)
    local screen={}
    if clean or r.cleaning then return screen,blue,red,selected end
    local budget=if ui.budget then ui.budget() else math.huge
    local population=blue+red
    local detail=population<=math.floor(budget/3)
    for _,u in r.units do
        if not alive(u) or not u.x or (u.ride and u.ride.phase~="boarding") then continue end
        table.insert(screen,{u=u.x,v=u.y,unit=u})
        local x,y=u.x*w,u.y*h
        local red,green,blue=1,0.26,0.2
        if u.side==1 then red,green,blue=0.15,0.6,1 end
        local health=math.clamp(u.hp/math.max(1,u.maxHp),0,1)
        if budget<=0 then continue end
        if diagnostics and (not ui.budget or population<=15) then
            ui.draw_rect(x-5,y-5,10,10,red,green,blue,1,5)
            ui.draw_rect(x-15,y-18,30,6,0.04,0.04,0.04,1)
            ui.draw_rect(x-14,y-17,28*health,4,red,green,blue,1)
            if u.selected then ui.draw_rect_outline(x-11,y-11,22,22,1,1,0.45,1,11,2) end
        else
            local k=h/1080
            local size=if detail then 32 else 23
            local key=(if u.selected then "sel" else "dot")..u.side
            if not ui.badge or not ui.badge(key,x,y,size*k) then
                ui.draw_rect(x-6*k,y-6*k,12*k,12*k,red,green,blue,1,6)
                if u.selected and not ui.budget then ui.draw_rect_outline(x-14*k,y-14*k,28*k,28*k,0.56,1,0.75,1,14,3*k) end
            end
            budget-=1
            if detail or (health<0.9 and budget>population-#screen+1) then
                ui.draw_rect(x-20*k,y-24*k,40*k,7*k,0.02,0.03,0.05,0.92)
                ui.draw_rect(x-18*k,y-22*k,36*k*health,3*k,red,green,blue,1)
                budget-=2
            end
        end
    end
    return screen,blue,red,selected
end

return Battle
