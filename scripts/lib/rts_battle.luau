-- Commands use displayed screen positions and stable unit references. Only the
-- script tick may turn them into native calls. The HUD consumes cached state.
local I=require("rts_infantry")
local Motor=require("rts_transport")
local Entry=require("rts_entry")
local R=require("rts_roster")
local Scout=require("rts_scout")
local Orders=require("rts_orders")
local Factions=require("rts_factions")
local Response=require("rts_response")
local Loadout=require("rts_loadout")
local Markers=require("rts_markers")
local Trace=require("rts_telemetry")
local T=require("rts_tactics")
local Area=require("rts_area")
local Battle={}
local call=vise.native.call

local alive=Factions.alive

local function enemyOf(r,u,v,replacing)
    if not v or v.ride or u.ride or u.vehicleWait or v.vehicleWait or not alive(v) then return false end
    if not replacing and u.order and u.order.area and not Area.permits(r,u,v) then return false end
    if (u.discipline or (not replacing and u.order and u.order.seek)) and not T.allowed(r,u,v) then return false end
    if u.responder then return v.rampage and v.reported end
    if v.responder then return u.rampage end
    return Factions.hostile(r,u,v.side)
end

function Battle.hit(screen,u,v,w,h)
    local best,hit=math.huge,nil
    for i=#screen,1,-1 do
        local icon=screen[i]
        if Markers.contains(icon.mark,u,v) then return icon.unit end
        local x,y=(u-icon.u)*w,(v-icon.v)*h
        local d=x*x+y*y
        -- The ground badge and the top of the body can be far apart.
        -- Capture the body segment on the displayed frame, never a later pose.
        if icon.baseX then
            local dx,dy=(icon.baseX-icon.u)*w,(icon.baseY-icon.v)*h
            local a=math.clamp((x*dx+y*dy)/math.max(1,dx*dx+dy*dy),0,1)
            d=math.min(d,(x-a*dx)^2+(y-a*dy)^2)
        end
        if d<=math.max(15,h*0.018)^2 and d<best then best,hit=d,icon.unit end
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
        u.selected=alive(u) and (choice==u or choice==u.side or (u.team and choice==u.team)
            or (u.ride and u.ride.v.selected)) or false
    end
end

function Battle.select(r,event)
    if not event.drag then
        local v=Motor.hit(event)
        local u=Battle.hit(event.screen,event.u,event.v,event.w,event.h)
        if event.add and u and not v and alive(u) then
            for _,other in r.units do
                if other.selected and other.side~=u.side then return end
            end
            for _,car in r.vehicles do car.selected=false end
            u.selected=not u.selected
            return
        end
        Battle.roster(r,v or (u and (u.team or u)))
        return v
    end
    local x1,x2=math.min(event.x0,event.u),math.max(event.x0,event.u)
    local y1,y2=math.min(event.y0,event.v),math.max(event.y0,event.v)
    local side=event.onlySide
    local first
    if event.add then
        for _,u in r.units do if u.selected and alive(u) then side=side or u.side break end end
    else Battle.roster(r,nil) end
    local locked=side
    for _,box in event.vehicles or {} do
        local v=box.vehicle
        local mx,my=event.h/event.w*0.02,0.02
        if (not locked or locked==v.side) and v.ready and not v.gone and x1<=math.max(box.r,box.x+mx) and x2>=math.min(box.l,box.x-mx)
            and y1<=math.max(box.b,box.y+my) and y2>=math.min(box.t,box.y-my) then
            v.selected=true
            side=math.min(side or v.side,v.side)
        end
    end
    local function within(x,y) return x and x>=x1 and x<=x2 and y>=y1 and y<=y2 end
    for _,icon in event.screen do
        if (not locked or icon.unit.side==locked) and (within(icon.u,icon.v) or within(icon.baseX,icon.baseY)
            or (icon.mark and within(icon.mark.u,icon.mark.v))
            or (icon.baseX and within((icon.baseX+icon.u)/2,(icon.baseY+icon.v)/2))) and alive(icon.unit) then
            icon.unit.selected=true
            side=math.min(side or icon.unit.side,icon.unit.side)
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
    local groups={}
    for _,u in r.units do
        if u.side~=side then u.selected=false
        elseif u.selected and u.team and not event.add then groups[u.team]=true end
    end
    for _,u in r.units do if u.team and groups[u.team] and alive(u) then u.selected=true end end
    return first
end

function Battle.squad(r)
    local squad={}
    for _,u in r.units do
        if alive(u) and u.selected then table.insert(squad,u) end
    end
    return squad
end

-- Check the complete selection before writing even one task. Allied
-- sides may share targets but never a player order.
local function sameSide(r,squad)
    if not Orders.oneSide(squad) then R.note(r,"Use one team") return false end
    return true
end

function Battle.cycle(r)
    local mode=T.cycle(r,Battle.squad(r))
    R.note(r,mode or "Select ready infantry on one team")
    return mode
end

-- A local defensive order, independent of the legacy global ceasefire.
-- Never interrupt a seat transition or leave a doorway half-confirmed.
function Battle.hold(r)
    if r.cleaning or not r.automatic then return 0 end
    local squad=Battle.squad(r)
    if not sameSide(r,squad) then return 0 end
    local n=0
    for _,u in squad do
        if u.ride or u.vehicleWait or u.equipping or u.outSince or (u.move and u.move.entry) or not I.live(u) then continue end
        I.hold(u)
        Orders.replace(u,"Hold")
        n+=1
    end
    R.note(r,if #squad==0 then "Select infantry" else string.format("Hold %d/%d",n,#squad))
    return n
end

-- Stop is local to this selection. It suppresses autonomous orders until
-- a new explicit command. Hold remains a distinct defensive stance.
function Battle.stop(r)
    if r.cleaning or not r.automatic then return 0 end
    local squad=Battle.squad(r)
    local side=squad[1] and squad[1].side
    local count,vehicles,detail=0,{},nil
    if not sameSide(r,squad) then return 0 end
    for _,u in squad do
        if u.ride then
            local v=u.ride.v
            if v and v.side==side and table.find(r.vehicles,v) and fromVehicle(u,v) and vehicles[v]==nil then
                local ok,why=Motor.stop(r,v)
                vehicles[v],detail=ok,why
            end
            if v and vehicles[v] then count+=1 end
        elseif not u.vehicleWait and not u.outSince and not u.equipping
            and (not (u.move and u.move.entry) or u.move.entry.automatic) and I.live(u) then
            if u.move and u.move.entry then
                Entry.check(u,r.now)
                detail="Stopped - check doorway"
            end
            I.hold(u)
            local order=Orders.replace(u,"Stop")
            if #r.units<=10 then order.sampleAt=r.now+0.4 end
            count+=1
        end
    end
    local text=if #squad==0 then "Select troops first" elseif detail then detail
        elseif count==0 then "Wait for current transition" else string.format("Stop %d/%d",count,#squad)
    R.note(r,text)
    return count
end

-- Membership is editor metadata on owned unit records. It never changes
-- Rockstar relationship groups. A new field starts without any memberships.
function Battle.group(r,split,units)
    if r.cleaning then return end
    local squad=units or Battle.squad(r)
    local first=squad[1]
    if not first or (#squad<2 and not split) then R.note(r,"Select two or more soldiers") return end
    local existing={}
    for _,u in squad do
        if u.side~=first.side or not alive(u) or not table.find(r.units,u) then R.note(r,"Selection changed") return end
        if u.team then existing[u.team]=true end
    end
    if split and not units then
        for _,u in r.units do
            if u.team and existing[u.team] then u.team=nil end
        end
        R.note(r,if next(existing) then "Squad disbanded" else "No squad selected")
        return
    end
    local team
    if not split then
        r.teamSerial=(r.teamSerial or 0)+1
        team={isTeam=true,id=r.teamSerial,side=first.side}
    end
    for _,u in squad do u.team=team end
    -- Regrouping a subset may leave a singleton in the old team.
    for old in existing do
        local remaining,count=nil,0
        for _,u in r.units do if u.team==old and alive(u) then remaining=u count+=1 end end
        if count==1 then remaining.team=nil end
    end
    if split then R.note(r,"Split selection") return end
    R.note(r,string.format("Squad %02d formed - %d units",team.id,#squad))
    return team
end

local formations={Block=true,Line=true,Column=true,Wedge=true}

-- Validate the complete selection before changing preferences. An open menu
-- may outlive a selection, a vehicle reservation or a unit's ownership.
function Battle.configure(r,squad,formation,pace)
    if r.cleaning or not squad or #squad==0 or (formation==nil and pace==nil) then return false end
    if not sameSide(r,squad) then return false end
    if formation~=nil and not formations[formation] then return false end
    if pace~=nil and pace~="Run" and pace~="Walk" then return false end
    for _,u in squad do
        if not table.find(r.units,u) or not u.selected or not alive(u) or u.ride
            or not u.handle or not I.live(u) then return false end
    end
    for _,u in squad do
        u.formation=formation or u.formation
        u.pace=pace or u.pace
    end
    return true
end

local function begin(r)
    if r.cleaning then return false end
    if r.fighting then return true end
    if not r.automatic and R.busy(r) then R.note(r,"Wait for preparation") return false end
    local totals,participants=Factions.totals(r),{}
    if not Factions.hasEnemies(r,totals,participants) then
        local missing=totals[3]+totals[4]==0 and (totals[1]==0 or totals[2]==0)
        R.note(r,if missing then "Both sides required" else "No enemies")
        return false
    end
    for _,v in r.vehicles do
        if not r.automatic and participants[v.side] and next(v.seats) then R.note(r,"U - unload before combat") return false end
    end
    for _,u in r.units do
        if not r.automatic and participants[u.side] and alive(u) and u.holstered then
            if not I.live(u) or not I.arm(u) or not I.drawn(u) then
                R.note(r,"Move #"..u.id.." to open ground")
                return false
            end
            u.holstered=nil
        end
    end
    local sizes={}
    for i,n in totals do if participants[i] then table.insert(sizes,tostring(n)) end end
    r.fighting,r.contenders,r.result=true,participants,nil
    -- While neutral, walking units still update their staggered travel
    -- timers. A fresh battle must not inherit that delay on a live leg.
    -- The next ordinary actor observation still owns all target checks.
    if r.automatic then
        for _,u in r.units do
            if participants[u.side] and u.advance and u.move and Orders.valid(u)
                and u.order.kind=="Attack Move" then u.advance.next=r.now end
        end
    end
    I.relationships(r.groups,true,r)
    R.note(r,"Battle "..table.concat(sizes,"v"))
    return true
end

local function result(r,totals)
    local winner
    for side,n in totals do
        if n==0 then continue end
        -- Pairwise alliances are not transitive. All survivors must agree.
        for other=1,side-1 do
            if totals[other]>0 and Factions.get(r,side,other)~=1 then return "Truce" end
        end
        winner=if winner then "Alliance wins" else Factions.names[side].." wins"
    end
    return winner or "Draw"
end

local function halt(r,message)
    if next(r.groups) then I.relationships(r.groups,false,r) end
    r.fighting=false
    -- Staggered observation can see one casualty a tick before another.
    -- Reuse the final ownership and death checks to count actual survivors.
    local survivors={0,0,0,0}
    for _,u in r.units do
        if r.contenders[u.side] and alive(u) and I.live(u) then
            survivors[u.side]+=1
            if not u.ride and not u.move and not u.street then
                if u.order and u.order.kind=="Attack" then Orders.clear(u) end
                I.hold(u)
            end
        end
    end
    if not message then r.result=result(r,survivors) end
    r.contenders=nil
    R.note(r,message or r.result)
end

function Battle.toggle(r)
    if r.cleaning or r.automatic then return end
    if r.fighting then halt(r,"Battle stopped") else begin(r) end
end

local function visible(u,v)
    return call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",u.handle,v.handle,false,false)==true
end

-- On 1.0.2.1 two law models can report hate (5) between RTS sides
-- while the engine still considers the individual officers friendly.
-- Reissuing that contact made both flee, sometimes into unrelated cars.
-- Only examine a live candidate, never every entry in the ranking loop.
local policeNote="Police clash - mix in another role"
local function policeConflict(r,u,v)
    if not r.automatic or not r.fighting or u.responder or v.responder
        or (u.role~=2 and u.role~=3) or (v.role~=2 and v.role~=3)
        or not u.claimed or not v.claimed or u.side==v.side then return false end
    local ok,friend=pcall(call,"PED::_IS_FRIENDLY_WITH_PED","h,h,b,b->b",u.handle,v.handle,false,false)
    if not ok or friend~=true then return false end
    local read,level=pcall(call,"PED::GET_RELATIONSHIP_BETWEEN_PEDS","h,h->u32",u.handle,v.handle)
    if not read or level~=5 then return false end
    u.policeWait=u.policeWait or {}
    u.policeWait[v]={battle=r.contenders,own=u.group,other=v.group,untilTime=r.now+8}
    if r.policeNotice~=r.contenders then
        r.policeNotice=r.contenders
        vise.log(string.format("[RTS Combat] #%d -> #%d native friendly despite hostile groups",u.id,v.id))
        R.note(r,policeNote)
    end
    return true
end

local function deferred(r,u,v)
    local w=u.policeWait and u.policeWait[v]
    return w and w.battle==r.contenders and w.own==u.group and w.other==v.group and r.now<w.untilTime
end

-- Small automatic engagements get a per-contact trace. Times are sampled
-- on staggered observations. A target HP loss cannot identify the shooter.
local function trace(r,u,event)
    local f,v=u.fire,u.target
    local distance=math.sqrt(I.distance2(u.pos,v.pos)+(u.pos.z-v.pos.z)^2)
    f.initial=f.initial or distance
    vise.log(string.format("[RTS Combat] #%d -> #%d %s %s t=%.2f dt=%.2f initial=%.1f range=%.1f closed=%.1f retries=%d",
        u.id,v.id,f.gun,event,r.now,r.now-f.start,f.initial,distance,f.initial-distance,u.retries or 0))
end

local function attack(r,u,v,sight)
    local previous=u.fire
    I.attack(u,v,r.now)
    local f=u.fire
    -- A fresh order can explicitly focus the same enemy during an approach.
    f.approach=nil
    if f==previous then return end
    u.retries=0
    f.peer=v.id
    f.separation,f.progress=math.sqrt(I.distance2(u.pos,v.pos)),r.now
    if r.automatic and sight and f.separation<=10 and not (u.responder or v.responder or u.inside or u.holding) then
        f.probe=r.now+0.65
        if u.advance and u.order and u.order.kind=="Attack Move" then f.opening=u.advance end
    end
    if not r.automatic or #r.units>10 or u.responder or v.responder then return end
    local gun=Loadout.guns[u.gun or 1]
    f.gun=if gun then gun.name else "Unknown"
    u.sampleShot=nil
    -- Reuse the contact check. A diagnostic sample on a manual order or
    -- fallback pursuit must not turn a failed query into a field reset.
    if sight==nil then
        local ok,seen=pcall(visible,u,v)
        sight=if ok then seen else "unknown"
    end
    trace(r,u,string.format("acquire los=%s max=%s",tostring(sight),tostring(u.fireRange or "unknown")))
end

function Battle.target(r,squad,enemy)
    local first=squad[1]
    if r.cleaning or not first or not table.find(r.units,first) or not table.find(r.units,enemy) then return end
    if not sameSide(r,squad) then return end
    if not alive(enemy) or first.side==enemy.side then R.note(r,"Choose a live enemy") return end
    if not I.live(enemy) then return end
    local n,blocked,restricted=0,false,false
    for _,u in squad do
        -- A right-click does not silently lift an explicit fire restriction.
        if u.discipline then restricted=true continue end
        if u.move and u.move.entry and (u.move.entry.automatic or u.areaDoor) then continue end
        if not u.equipping and not u.holstered and u.side==first.side and enemyOf(r,u,enemy,true) and alive(u)
            and table.find(r.units,u) and I.live(u) and (not u.inside or visible(u,enemy)) then
            if n==0 and not begin(r) then return end
            -- Recheck explicit orders immediately without discarding the previous order.
            if policeConflict(r,u,enemy) then blocked=true continue end
            Orders.replace(u,"Attack")
            -- A repeated explicit click can recover a dropped task. Protect
            -- native aim and bursts, including a rapid double-click.
            local f=u.fire
            if u.target~=enemy or not u.manual or not f or f.handle~=enemy.handle
                or (f.approach and f.approach.lateral and not I.fireBusy(u,r.now))
                or (r.now-(f.issued or f.start)>=1 and
                    call("PED::IS_PED_IN_COMBAT","h,h->b",u.handle,enemy.handle)==false and not I.fireBusy(u,r.now)) then
                attack(r,u,enemy)
            end
            u.manual,u.advance=true,nil
            if u.fire then u.fire.response=nil end
            vise.log(string.format("[RTS Orders] Attack #%d -> #%d t=%.2f",u.id,enemy.id,r.now))
            n+=1
        end
    end
    if n>0 then R.note(r,string.format("%d attack #%d",n,enemy.id))
    elseif blocked then R.note(r,policeNote)
    elseif restricted then R.note(r,"Select Fire at will")
    else R.note(r,"Choose a live enemy") end
end

local function footSettings(squad)
    local formation,pace=squad[1].formation,squad[1].pace
    for _,u in squad do
        if u.formation~=formation then formation="Block" end
        if u.pace~=pace then pace="Run" end
    end
    return formation or "Block",pace or "Run"
end

local function footOffset(formation,i,count,a,b)
    if formation=="Block" then
        -- Keep the original world-aligned grid and center each partial row.
        local cols=math.ceil(math.sqrt(count))
        local rows=math.ceil(count/cols)
        local row=math.floor((i-1)/cols)
        local width=math.min(cols,count-row*cols)
        return ((i-1)%cols-(width-1)/2)*1.9,(row-(rows-1)/2)*1.9
    end
    local right,forward=i-(count+1)/2,0
    if formation=="Column" then
        right,forward=0,-right
    elseif formation=="Wedge" then
        -- The center soldier (a pair for even squads) leads the flanks.
        local depth=math.floor((count-1)/2)
        forward=depth/2-math.floor(math.abs(right))
    end
    return (a*right-b*forward)*1.9,(b*right+a*forward)*1.9
end

local function moveBatch(r,origin,p)
    local squad=p.squad
    if not squad or #squad==0 then return end
    local driven,vans,foot={},{},{}
    if not sameSide(r,squad) then return end
    if p.seek then
        for _,u in squad do
            if not T.canSeek(r,u) or not u.selected or not table.find(r.units,u)
                or (p.refs and not Orders.matches(p.refs,u)) or not I.live(u) then
                R.note(r,"Seek needs ready infantry at will")
                return
            end
        end
    end
    for _,u in squad do
        if not alive(u) or not table.find(r.units,u) then continue end
        if p.refs and not Orders.matches(p.refs,u) then continue end
        if u.ride then
            if p.attackMove or p.patrol then continue end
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
    local yaw=p.yaw or origin.yaw or 0
    local a,b=math.cos(yaw),math.sin(yaw)
    for i,v in vans do
        local offset=(i-(#vans+1)/2)*6
        Motor.drive(r,v,{x=p.x+a*offset,y=p.y+b*offset,z=p.z,append=p.append},R.note)
    end
    if #foot==0 then
        if p.patrol or p.attackMove then R.note(r,"Select infantry on foot") end
        return
    end
    local formation,pace=footSettings(foot)
    local batch={pending={},assigned={},total=#foot,pace=pace}
    local gap=if #vans>0 then 7 else 0
    for i,u in foot do
        local dx,dy=footOffset(formation,i,#foot,a,b)
        table.insert(batch.pending,{unit=u,id=u.id,handle=u.handle,side=u.side,index=i,
            slot={x=p.x+dx+gap*b,y=p.y+dy-gap*a,z=p.z},radius=math.sqrt(dx*dx+dy*dy)})
    end
    return batch
end

local function overlaps(q,assigned)
    for _,other in assigned do
        if I.distance2(q,other)<1 then return true end
    end
    return false
end

local function destination(origin,task,assigned,reform)
    local slot,radius=task.slot,task.radius
    if reform then
        slot=I.ground(slot,math.min(3,0.9+radius*0.42)) or slot
    end
    local q,why,cold=I.destination(origin,slot,false)
    if not q and radius>0 and not reform and why=="Ground height mismatch" then
        -- Outer formation slots can differ in elevation on slopes.
        local floor=I.ground(slot,math.min(2.25,0.8+radius*0.42))
        if floor then
            slot=floor
            q,why,cold=I.destination(origin,slot,false)
        end
    end
    if q and overlaps(q,assigned) then
        -- Two nav snaps can converge on a kerb. Check the actual requested
        -- ground under the ordinary slope, water and collision constraints.
        q,why=I.ground(slot)
        if q and not I.loaded(origin,q) then return nil,"Terrain still loading",q end
        if q and overlaps(q,assigned) then return nil,"Overlapping slots" end
    end
    return q,why,cold
end

local function contactRange(u)
    if u.inside then return 45 end
    return u.contact or I.pistolContact
end

-- A fresh attacking leg can start in contact. Do not replace a verified
-- ongoing fight with a walk just to reacquire the same foe next tick.
local function inContact(r,u)
    local v=u.target
    if not r.automatic or not r.fighting or u.move or u.inside or u.holstered
        or not v or v.responder or not enemyOf(r,u,v) or v.outSince or deferred(r,u,v)
        or not u.fire or u.fire.handle~=v.handle or u.fire.approach
        or math.abs(u.pos.z-v.pos.z)>8 or I.distance2(u.pos,v.pos)>contactRange(u)^2
        or not table.find(r.units,v) or not I.live(v) or not visible(u,v) or policeConflict(r,u,v) then return false end
    return call("PED::IS_PED_IN_COMBAT","h,h->b",u.handle,v.handle)==true or I.fireBusy(u,r.now)
end

local function dispatch(r,u,leg,index)
    local q,prior=leg.point,u.move
    local fresh=prior and not prior.entry and not prior.detour and r.now-(prior.changed or 0)<1.5
        and I.distance2(prior.point,q)<=0.35^2 and math.abs(q.z-prior.point.z)<=0.6
    local keep=leg.attack and inContact(r,u)
    if keep then u.manual=nil
    elseif not fresh then I.move(u,q,r.now,leg.pace) end
    u.advance=if leg.attack then {point=q,pace=leg.pace,next=r.now+0.04*(index%5),seen=if keep then r.now else nil} else nil
    u.order.readyAt,u.order.expires=nil,nil
end

local function nextLeg(r,u)
    local o=u.order
    if not o or not o.readyAt or r.now<o.readyAt then return end
    if not Orders.valid(u) or u.ride or not alive(u) then Orders.clear(u) return end
    if u.vehicleWait or u.outSince or u.equipping then return end
    local leg=Orders.current(o)
    if not leg or not I.live(u) then Orders.finish(u) return end
    if r.now>=o.expires then
        Orders.finish(u)
        R.note(r,"Route expired #"..u.id)
        return
    end
    local q,why=I.destination(r.center,leg.point,false)
    if o.seek and q then
        -- Generated flanks get a ground, water and occupancy check in
        -- addition to the route's normal collision and navigation checks.
        local floor
        floor,why=I.ground(q)
        if not floor or not I.loaded(r.center,floor) or I.near(floor,2,1.3) then q=nil
        else q=floor end
    end
    if not q or I.distance2(q,leg.point)>1.5^2 then
        if Scout.transient(why) then o.readyAt=r.now+0.25 return end
        Orders.finish(u)
        R.note(r,"Route blocked #"..u.id)
        return
    end
    -- The route stores the original slots. A second nav snap can never
    -- cumulatively walk a patrol away from its clicked endpoints.
    if not I.loaded(r.center,leg.point) then o.readyAt=r.now+0.25 return end
    if o.seek then leg.point=q end
    dispatch(r,u,leg,u.id)
    if #r.units<=10 then
        vise.log(string.format("[RTS Orders] #%d %s to %.1f %.1f",u.id,Orders.label(u),leg.point.x,leg.point.y))
    end
end

function Battle.point(r,origin,p)
    if r.cleaning then return end
    if p.side then R.enqueue(r,p.side,p) return end
    local batch=p.moveBatch or moveBatch(r,origin,p)
    if not batch then return end
    local pending={}
    local pace=batch.pace
    for _,task in batch.pending do
        local u=task.unit
        if not alive(u) or u.ride or u.vehicleWait or u.outSince or u.equipping
            or (p.moveBatch and (not u.selected or u.id~=task.id or u.handle~=task.handle or u.side~=task.side
                or not table.find(r.units,u))) or not I.live(u) then
            batch.reason=batch.reason or (if u.vehicleWait then "Vehicle check" else "Unit unavailable")
            continue
        end
        if u.areaDoor or (u.move and u.move.entry and u.move.entry.automatic) then
            batch.reason="Exit or stop crossing first"
            continue
        end
        if p.seek and (not u.selected or not T.canSeek(r,u)) then
            batch.reason=batch.reason or "Seek unavailable"
            continue
        end
        local q,why,missing=destination(origin,task,batch.assigned,p.reform)
        if not q then
            if not p.reform and origin.ownsFocus and Scout.transient(why) then
                task.cold=missing or task.slot
                table.insert(pending,task)
            else
                batch.reason=batch.reason or why or "No valid ground"
            end
            continue
        end
        local home
        if p.patrol then
            local start=not u.inside and not (u.move and u.move.entry) and I.ground(u.pos,1.95)
            if not start or not I.loaded(origin,start) then
                batch.reason=batch.reason or "Check patrol start"
                continue
            end
            home=start
        end
        local leg={point=q,pace=pace,attack=p.attackMove or p.seek}
        local ok,start
        if p.seek then ok,start=T.seek(r,u,leg,p.yaw or origin.yaw or 0)
        else ok,start=Orders.route(u,leg,p.append,home) end
        if not ok then batch.reason=batch.reason or start continue end
        if start then dispatch(r,u,leg,task.index) else batch.appended=true end
        table.insert(batch.assigned,q)
    end
    local n,total=#batch.assigned,batch.total
    -- There is one global collision request. Rotate across cold slots
    -- without changing formation order or extending the shared deadline.
    local cold
    if #pending>0 then
        batch.nextCold=(batch.nextCold or 0)%#pending+1
        cold=pending[batch.nextCold].cold
    end
    if cold and Scout.retryMove(origin,p,cold) then
        if not p.moveBatch then
            vise.log(string.format("[RTS Orders] Waiting on %d/%d slots at %.1f %.1f %.1f",#pending,total,cold.x,cold.y,cold.z))
        end
        batch.pending,p.moveBatch=pending,batch
        r.status="Loading destination"
        return n,nil,true
    elseif cold then
        batch.reason=batch.reason or "Terrain still loading"
    elseif p.moveBatch then
        if n>0 then Scout.confirm(origin,p,true) end
        vise.log(string.format("[RTS Orders] Formation rechecked after %.2fs",origin.age-p.started))
    end
    p.moveBatch=nil
    local reason=batch.reason
    if reason then
        vise.log(string.format("[RTS Orders] Rejected %d/%d at %.1f %.1f %.1f - %s",
            total-n,total,p.x,p.y,p.z,reason))
    end
    local msg=string.format(if p.reform then "Form up %d/%d" elseif p.patrol then "Patrol %d/%d"
        elseif p.seek then "Seek %d/%d" elseif batch.appended then "Queued %d/%d" elseif p.attackMove then "Attack move %d/%d" else "Move %d/%d",n,total)
    R.note(r,if n==0 and reason then msg.." - "..reason else msg)
    return n,if n==0 then reason else nil
end

-- Reform around the displayed squad, without needing a waypoint. Preserve
-- indoor and vehicle tasks, and never dispatch an order to an unselected ped.
function Battle.reform(r,origin,squad,name,pace)
    if #squad<2 or r.cleaning then return false end
    local p={x=0,y=0,z=0,squad=squad,reform=true}
    for _,u in squad do
        if not alive(u) or u.ride or u.inside or (u.move and u.move.entry) or not u.selected then return false end
        p.x+=u.pos.x p.y+=u.pos.y p.z+=u.pos.z
    end
    if not Battle.configure(r,squad,name,pace) then return false end
    p.x,p.y,p.z=p.x/#squad,p.y/#squad,p.z/#squad
    -- Cached entity origins can be above the navmesh at foot level.
    local floor=I.ground(p,2.1)
    if floor then p.z=floor.z end
    local moved=Battle.point(r,origin,p) or 0
    return moved>0
end

-- A blocked route gets one short, validated sidestep. Keep the actual
-- order unchanged so a contact or reaching the detour resumes its slot.
local function detour(r,u,a)
    if a.retried or u.ride or u.outSince or not I.live(u) then return false end
    a.retried=true
    local dx,dy=a.point.x-u.pos.x,a.point.y-u.pos.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance<2 then return false end
    local side=if u.id%2==0 then 1.9 else -1.9
    for _=1,2 do
        local p={x=u.pos.x+(dx-dy*side)/distance,y=u.pos.y+(dy+dx*side)/distance,z=u.pos.z}
        local floor=I.ground(p,1.65)
        local q=floor and I.destination(r.center,floor,false)
        if q and I.distance2(q,u.pos)>1.5^2 and not I.near(q,2,1.3) then
            I.move(u,q,r.now,a.pace)
            u.advance,u.move.detour=a,true
            vise.log("[RTS Units] Attack move detour #"..u.id)
            return true
        end
        side=-side
    end
    return false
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
        if m.blocked and r.now-m.blocked>=1 and r.now-m.changed>=1 then why="No route"
        elseif r.now-m.changed>=5 then why="Stalled"
        elseif r.now-m.start>=(m.limit or 35) then why="Timed out" end
    end
    if why then
        if why=="No route" or why=="Stalled" then
            if m.entry and Entry.retry(u,r.now) then return end
            if u.advance and detour(r,u,u.advance) then return end
        end
        if m.detour and u.advance then
            u.move=nil
            u.advance.next=r.now
            return
        end
        u.advance=nil
        if I.live(u) then I.hold(u)
        elseif u.order and u.order.area then return end
        if u.order and u.order.area then
            if m.entry then why=Area.crossed(r,u.order.area,m.entry,why) or why
            else Area.progress(r,u.order.area,why=="Arrived") end
        elseif why=="Arrived" then
            Orders.arrive(u,r.now)
        elseif why~="Entered" then
            Orders.finish(u)
        end
        R.note(r,why.." #"..u.id)
    end
end

-- Fatal injury alone is not a death certificate. A standing, armed ped
-- can flag it after a hit. Keep a reversible casualty state until the
-- game confirms death, disappearance or recovery on the same handle.
local function unable(h)
    local fatal=call("PED::IS_PED_FATALLY_INJURED","h->b",h)
    local down=call("PED::IS_PED_INCAPACITATED","h->b",h)
    local injured=call("PED::_IS_INCAPACITATED","h,b,b->b",h,false,false)
    if not (fatal or down or injured) then return end
    if call("PED::IS_PED_SHOOTING","h->b",h) then return end
    if not injured and call("PED::IS_PED_RAGDOLL","h->b",h)==false
        and call("PED::IS_PED_ON_FOOT","h->b",h) and call("ENTITY::IS_ENTITY_UPRIGHT","h,f32->b",h,30) then return end
    return if down then "down" elseif injured then "injury" else "fatal"
end

local function recheck(r,u)
    u.revisit=r.now+0.85
    local state=I.identity(u)
    if state~="owned" then
        if state=="gone" then u.incapacitated=nil end
        return
    end
    local h=u.handle
    u.hp=call("ENTITY::GET_ENTITY_HEALTH","h->i32",h)
    if u.hp<=0 or call("ENTITY::IS_ENTITY_DEAD","h->b",h) then
        u.incapacitated=nil
        vise.log("[RTS Units] Confirmed fallen #"..u.id)
        return
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    u.pos={x=x,y=y,z=z}
    if unable(h) then u.recovering=nil return end
    if not u.recovering then u.recovering=true u.revisit=r.now+0.24 return end
    -- A casualty may stand up after the battle was declared over. Never
    -- silently resume fighting. Make the survivor commandable again.
    u.dead,u.incapacitated,u.recovering,u.outSince=nil,nil,nil,nil
    u.move,u.target,u.nextRead=nil,nil,0
    if not r.fighting then I.hold(u) r.result=nil end
    R.note(r,"Recovered #"..u.id.." / side "..u.side)
end

-- Check visibility only on the best few candidates, never every pair.
-- Nearby attackers favour different threats. Explicit player focus-fire
-- orders and targets in the middle of a burst retain their priority.
local function contact(r,u,range,avoid,pressure,verify)
    if not pressure then
        pressure={}
        for _,mate in r.units do
            if mate~=u and mate.side==u.side and alive(mate) and mate.target then
                pressure[mate.target]=(pressure[mate.target] or 0)+1
            end
        end
    end
    -- Always keep the two best candidates. After an entirely blocked
    -- scan, rotate the last LOS check by stable serial through the rest.
    local after=u.scanAfter
    local first,second,third,d1,d2,d3=nil,nil,nil,math.huge,math.huge,math.huge
    local function rank(v)
        if v==avoid or not enemyOf(r,u,v) or v.outSince or math.abs(u.pos.z-v.pos.z)>8 then return end
        if deferred(r,u,v) then
            -- Never equate a deferred Police/SWAT contact with cleared ground.
            if u.order and u.order.area and u.order.area.plan.secure then Area.sighting(r,u) end
            return
        end
        local d=I.distance2(u.pos,v.pos)
        if d>range^2 then return end
        local cost=math.sqrt(d)+(pressure[v] or 0)*5.5
        if u.order and u.order.area and d>contactRange(u)^2 then cost+=1000 end
        if cost<d1 then first,d1,v,cost=v,cost,first,d1 end
        if not v then return end
        if cost<d2 then second,d2,v,cost=v,cost,second,d2 end
        if not v then return end
        if after then
            if not third or (v.id>after and third.id<=after)
                or ((v.id>after)==(third.id>after) and v.id<third.id) then third=v end
        elseif cost<d3 then third,d3=v,cost end
    end
    for _,v in r.units do rank(v) end
    if u.rampage then for _,v in r.responders do rank(v) end end
    u.scanAfter=nil
    if not first then return end
    local live=verify or I.live
    if not live(u) then return end
    for _,v in {first,second,third} do
        if v and live(v) and visible(u,v) then
            if u.order and u.order.area then Area.sighting(r,u) end
            if not policeConflict(r,u,v) then return v,true end
        end
    end
    if third then u.scanAfter=third.id end
end

local function firstFire(r,u,shot)
    local f=u.fire
    if f and f.gun and not f.first and (shot or f.spent) then
        f.first=if shot then "shot" else "ammo"
        trace(r,u,f.first)
    end
end

-- Only replace a stalled, dropped mobile pursuit. Keep the exact contact
-- and ammo sample during navigation. Ordinary orders discard the fire record,
-- so there is no independent route or target to resume after cancellation.
local function approach(r,u,sight)
    local f,v=u.fire,u.target
    local range=contactRange(u)
    local start,stop,goal=range+2,if sight then range else range-2,range-3
    -- Test normal rifle contact first. A dry pair that reached ~54 m
    -- and then lost another task can try once at ~44 m. A clear sightline
    -- always restores the full contact range, even during the last walk.
    local hiddenRifle=not sight and range>55
    local distance=math.sqrt(I.distance2(u.pos,v.pos))
    -- Some contacts start inside the first walk's stop band. After a
    -- failed retry they need the same one-sided recovery as a distant
    -- pair. A reload or knockdown is recent activity, never proof of fire.
    local closer=hiddenRifle and not f.fired and not f.spent and (f.dryContact or f.finalApproach
        or (not f.approach and (u.retries or 0)>=1 and distance<=55))
    if closer then start,stop,goal=48,45,43.5
    elseif hiddenRifle then start,stop,goal=55,55,53.5 end
    local leg=f.approach
    if leg then
        local arrived=I.distance2(u.pos,leg.point)<1.25^2 and math.abs(u.pos.z-leg.point.z)<2
        if I.distance2(u.pos,leg.anchor)>0.5^2 then leg.anchor,leg.changed=u.pos,r.now end
        if call("TASK::GET_NAVMESH_ROUTE_RESULT","h->u32",u.handle)==2 then
            leg.blocked=leg.blocked or r.now
        else
            leg.blocked=nil
        end
        local blocked=(leg.blocked and r.now-leg.blocked>=1) or r.now-leg.changed>=4 or r.now-leg.start>=10
        -- A clear in-range contact may interrupt the walk. A false LOS
        -- read is common even in the open. Return to native pursuit near
        -- contact range, leaving actual sight and firing to Rockstar.
        if distance<=stop or blocked or (arrived and f.finalApproach) then
            if hiddenRifle and not blocked and not f.last and not f.finalApproach then f.dryContact=true end
            if f.gun then
                trace(r,u,if blocked then "approach blocked" elseif distance<=stop then "approach contact" else "approach arrived")
            end
            f.progress,f.separation=r.now,distance
            return false
        end
        if not arrived then
            u.checkCombat=r.now+0.45
            return true
        end
    elseif f.finalApproach then return false
    elseif (u.retries or 0)<1 then
        -- A first native task can run its full 12 s without closing or
        -- firing. Avoid a second idle cycle only after ten quiet seconds
        -- on this contact, counted from the latest sign of activity.
        if r.now-math.max(f.progress,f.last or f.start)<10 then return false end
    elseif r.now-f.progress<5 then return false end
    if distance<=start or (f.steps or 0)>=3 or math.abs(u.pos.z-v.pos.z)>8 then return false end
    -- Let one side close the remaining gap. Two simultaneous 11 m
    -- approaches would take a pair from 55 m to ~33 m in a single leg.
    if v.target==u and v.fire and v.fire.finalApproach and v.fire.approach then return false end
    local h=u.handle
    if call("PED::IS_PED_ON_FOOT","h->b",h)~=true
        or call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)~=string.rep("\0",16)
        or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false
        or call("PED::IS_PED_SHOOTING","h->b",h)~=false
        or call("PED::IS_PED_INCAPACITATED","h->b",h)~=false
        or call("PED::_IS_INCAPACITATED","h,b,b->b",h,false,false)~=false then return false end
    -- Cap terrain probes as well as walks. Never pull collision focus
    -- away from the player or snap to a different floor or distant path.
    if #r.units>10 and r.now<(r.nextApproach or 0) then return false end
    r.nextApproach=r.now+0.2
    f.steps=(f.steps or 0)+1
    local fraction=math.min(18,distance-goal)/distance
    local p={x=u.pos.x+(v.pos.x-u.pos.x)*fraction,y=u.pos.y+(v.pos.y-u.pos.y)*fraction,z=u.pos.z}
    local floor=I.ground(p,2)
    local q=floor and I.destination(nil,floor,false)
    if not q or I.near(q,1,1.3) or I.near(q,2,1.8) then
        if f.gun then trace(r,u,"approach unavailable") end
        return false
    end
    I.walk(u,q,false)
    if closer then f.finalApproach=true end
    f.approach={point=q,anchor=u.pos,start=r.now,changed=r.now}
    u.checkCombat=r.now+0.45
    if f.gun then trace(r,u,string.format("approach %d leg=%.1f",f.steps,math.sqrt(I.distance2(u.pos,q)))) end
    return true
end

local function retryCombat(r,u,old,active,state,sight)
    u.retries=(u.retries or 0)+1
    attack(r,u,old)
    u.checkCombat=r.now+math.min(8,3+u.retries*0.75)
    if u.fire.gun then trace(r,u,"retry") end
    if u.retries==1 or u.retries==3 then
        vise.log(string.format("[RTS AI] Retry #%d -> #%d combat=%s weapon=%s sight=%s",
            u.id,old.id,tostring(active),state or "ready",tostring(sight)))
    end
end

-- A close, visible first contact can cross the whole squad before the
-- usual three-second review. Require two separate negative combat reads
-- before one early retry. Normal backoff still owns all later attempts.
local function confirmOpening(r,u,f)
    local old=u.target
    f.probe=nil
    if f.issued~=f.start or r.now-f.start>=3 or f.last or f.spent or f.fired or u.outSince or old.outSince
        or u.manual or u.inside or u.holding or u.holstered or u.street or u.rampage
        or u.move or u.ride or not r.fighting or not r.automatic or f.handle~=old.handle
        or deferred(r,u,old) or I.distance2(u.pos,old.pos)>10^2 or math.abs(u.pos.z-old.pos.z)>8
        or not I.live(u) or not I.live(old) or not visible(u,old)
        or call("PED::IS_PED_IN_COMBAT","h,h->b",u.handle,old.handle)~=false
        or I.fireBusy(u,r.now) or not I.drawn(u) then return end
    if not f.dropped then
        f.dropped,f.probe=true,r.now+0.5
    elseif not policeConflict(r,u,old) then
        retryCombat(r,u,old,false,"ready",true)
    end
end

-- Extra recovery is optional. Missing target or posture reads must
-- never issue a task, force a rotation, or reset a live field.
local function safeFooting(h)
    if call("PED::IS_PED_ON_FOOT","h->b",h)~=true then return "footing" end
    if call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)~=string.rep("\0",16)
        or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false then return "vehicle" end
    local down=call("PED::IS_PED_INCAPACITATED","h->b",h)
    if down~=false then return if down then "down" else "down-unknown" end
    local wounded=call("PED::_IS_INCAPACITATED","h,b,b->b",h,false,false)
    if wounded~=false then return if wounded then "wounded" else "wounded-unknown" end
    local dying=call("PED::_IS_PED_DYING","h->b",h)
    if dying~=false then return if dying then "dying" else "dying-unknown" end
    return true
end

local function readyToRespond(u,v,active,blind,p)
    local h=u.handle
    if active then
        local native=call("PED::GET_CURRENT_TARGET_FOR_PED","h->h",h)
        -- An active flag can outlive the native target. Two explicit
        -- empty reads may release a hidden focus. Never infer emptiness
        -- from nil, a read error or a different native target.
        if native~=v.handle then
            if not blind or native~=string.rep("\0",16) then return "target" end
            if not p.empty then return "empty" end
        end
    end
    local reserve=u.ammo and call("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",h,u.ammo)
    if not reserve or reserve<=0 or reserve~=u.fire.reserve then return "ammo" end
    if call("PED::IS_PED_SHOOTING","h->b",h)~=false or call("PED::IS_PED_RELOADING","h->b",h)~=false
        or call("PED::IS_PED_RAGDOLL","h->b",h)~=false then return "busy" end
    return safeFooting(h)
end

-- A repeated pursuit can leave two armed pedestrians rooted behind
-- cover. Try one short, verified change of angle per contact. Do not pull
-- collision focus, cross a floor or let the two opponents walk together.
local function lateralPoint(u,v,distance)
    -- Ped coordinates are around a metre above the pavement. Measure
    -- elevation change between two verified surfaces, not from the torso.
    local here=I.loaded(nil,u.pos) and I.ground(u.pos,1.5)
    if not here then return nil,"source" end
    local dx,dy=(v.pos.x-u.pos.x)/distance,(v.pos.y-u.pos.y)/distance
    local side=if u.id%2==0 then 3.6 else -3.6
    local reason
    for _,offset in {side,-side} do
        local p={x=here.x+dx*0.6-dy*offset,y=here.y+dy*0.6+dx*offset,z=here.z}
        local floor=I.loaded(nil,p) and I.ground(p,0.85)
        if not floor then reason="surface" continue end
        local q=I.destination(nil,floor,false,true)
        if not q then reason="nav" continue end
        if math.abs(q.z-here.z)>1 or I.distance2(here,q)>4.5^2 then reason="offset" continue end
        -- A nav correction can shift across a kerb, drop or waterline.
        local surface=I.ground(q,0.8)
        if not surface or math.abs(surface.z-here.z)>0.85 then reason="snap" continue end
        if I.near(q,1,1.3) or I.near(q,2,1.8) then reason="occupied" continue end
        return q
    end
    return nil,reason
end

local function changeAngle(r,u,v,f,p,distance)
    if r.now<(r.nextApproach or 0) or (v.target==u and v.fire and v.fire.approach)
        or policeConflict(r,u,v) then return end
    local read,native=pcall(call,"PED::GET_CURRENT_TARGET_FOR_PED","h->h",u.handle)
    if not read or (native~=v.handle and native~=string.rep("\0",16)) then
        p.confirmed=nil
        return
    end
    if p.confirmed~=native or r.now-p.confirmedAt>2 then
        p.confirmed,p.confirmedAt=native,r.now
        return
    end
    r.nextApproach=r.now+0.25
    f.triedAngle=true
    local ok,q,reason=pcall(lateralPoint,u,v,math.sqrt(distance))
    if not ok or not q then
        if f.gun then trace(r,u,"sidestep unavailable "..(reason or "read")) end
        return
    end
    I.walk(u,q,false)
    f.approach={lateral=true,point=q,anchor=u.pos,start=r.now}
    f.response=nil
    u.checkCombat=r.now+0.25
    vise.log(string.format("[RTS AI] Sidestep #%d -> #%d leg=%.1f t=%.2f",
        u.id,v.id,math.sqrt(I.distance2(u.pos,q)),r.now))
end

-- The native walk has no timeout. Check it even if the peer is no
-- longer targetable. Stop and replacement tasks already discard this leg.
local function watchAngle(r,u,leg)
    local f,v=u.fire,u.target
    if r.now<u.checkCombat or u.ride or u.vehicleWait or u.equipping or u.outSince then return end
    u.checkCombat=r.now+0.25
    if not I.live(u) or I.fireBusy(u,r.now) then return end
    local h=u.handle
    local ok,ready=pcall(safeFooting,h)
    if not ok or ready~=true then return end
    if not r.fighting or not r.automatic or not enemyOf(r,u,v) or v.outSince
        or v.handle~=f.handle or v.id~=f.peer or not table.find(r.units,v)
        or not I.live(v) or deferred(r,u,v) or u.discipline or policeConflict(r,u,v) then
        if u.manual and u.order and u.order.kind=="Attack" then Orders.clear(u) end
        I.hold(u)
        return
    end
    local sight=visible(u,v)
    local age=r.now-leg.start
    local arrived=I.distance2(u.pos,leg.point)<1.1^2
    local failed=age>=3 or (age>=0.75 and call("TASK::GET_NAVMESH_ROUTE_RESULT","h->u32",h)==2)
    if not sight and not arrived and not failed then return end
    vise.log(string.format("[RTS AI] Sidestep #%d -> #%d %s moved=%.1f t=%.2f",
        u.id,v.id,if sight then "sight" elseif arrived then "arrived" else "ended",
        math.sqrt(I.distance2(u.pos,leg.anchor)),r.now))
    if f.activity and f.activity>=leg.start then
        -- The engine has already taken control of the soldier.
        f.approach=nil
    else
        retryCombat(r,u,v,false,"quiet",sight)
    end
end

-- A long pursuit can exhaust the task's retry timer before first sight.
-- Recheck a dropped, now-visible contact on two separate observations.
-- An explicit focus stays authoritative while visible. Allow an alternative
-- only after a sustained blind pause or recent damage and fresh verification.
local function response(r,u)
    local f,v=u.fire,u.target
    if not f or r.now<(f.nextResponse or 0) then return end
    f.nextResponse=r.now+0.55
    local hurt=f.hurt and r.now-f.hurt<=3
    local manual=u.manual and u.order and u.order.kind=="Attack" and Orders.valid(u)
    if not r.fighting or not r.automatic or r.cleaning or not v or v.outSince or u.outSince
        or f.handle~=v.handle or f.peer~=v.id or f.approach or f.probe
        or u.ride or u.vehicleWait or u.street or u.rampage or u.responder or v.responder
        or u.holstered or u.equipping or u.inside or u.holding or u.discipline or u.move
        or Orders.paused(u) or (u.manual and not manual) or (u.order and not manual and u.order.kind~="Attack Move")
        or deferred(r,u,v) or not enemyOf(r,u,v)
        or math.abs(u.pos.z-v.pos.z)>8 or not f.issued then
        f.response=nil
        return
    end
    local now=r.now
    local distance=I.distance2(u.pos,v.pos)
    local range=contactRange(u)
    local elapsed=now-math.max(f.issued,f.last or f.start)
    if (not manual and (distance>range^2 or ((r.liveCount or #r.units)>10 and not hurt)))
        or elapsed<0.55 or (f.last and now-f.last<1) then
        f.response=nil
        return
    end
    local read,seen=pcall(call,"ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",u.handle,v.handle,false,false)
    local checked,active=pcall(call,"PED::IS_PED_IN_COMBAT","h,h->b",u.handle,v.handle)
    local p=f.response
    if not read or not checked or (seen~=false and seen~=true) or (active~=false and active~=true) then f.response=nil return end
    if not p or p.seen~=seen or (seen and p.active~=active) or now-p.at>1.4 or p.activity~=f.last then
        f.response={at=now,start=now,seen=seen,active=active,anchor=u.pos,activity=f.last}
        return
    end
    p.at=now
    local steady=I.distance2(p.anchor,u.pos)<=0.8^2 and math.abs(p.anchor.z-u.pos.z)<0.6
    if not steady then p.anchor,p.still=u.pos,now end
    local stalled=steady and now-(p.still or p.start)>=1.05
    local blind=not seen and manual and (stalled or hurt)
        and now-p.start>=(if hurt then 0.5 else 1.05) and elapsed>=(if hurt then 1.1 else 2)
        and now>=(f.nextAlternative or 0)
    -- A lost first contact needs the same response as a dropped explicit
    -- Attack. Never interrupt an active turn or a burst to meet a timer.
    local opening=seen and not f.activity and not f.last
    local delay=if opening and u.advance and r.tuning then r.tuning.retry/1000 else 1.1
    local dropped=not active and now-p.start>=0.5 and elapsed>=(if manual or hurt then 1.1 elseif opening then delay else 2.35)
    local silent=active and stalled and now-p.start>=(if hurt then 1.55 else 4.5)
        and (hurt or manual or (f.activity and not u.order)) and elapsed>=(if hurt then 2 else 5)
    local recover=seen and distance<=range^2 and (dropped or silent)
        and (not f.recovered or (f.activity and f.activity>f.recovered))
    local angle=not seen and not f.triedAngle and (manual or not u.order) and not u.advance
        and distance>=8^2 and distance<=35^2 and math.abs(u.pos.z-v.pos.z)<3
        and stalled and now-(p.still or p.start)>=2 and now-(f.last or f.start)>=5
        and elapsed>=2 and (not active or elapsed>=5) and (f.activity or (u.retries or 0)>=1)
        and now>=(f.nextAlternative or 0)
    if not blind and not recover and not angle then return end
    -- Share the expensive ownership checks and alternative scans across
    -- dense frames without starving the two cheap observations above.
    if #r.units>10 and r.responseAt==now then f.nextResponse=now+0.12 return end
    r.responseAt=now
    f.nextAlternative=now+1.1
    if not table.find(r.units,v) or not I.live(u) or not I.live(v) or not I.drawn(u) or I.fireBusy(u,now)
        or not f.reserve or f.reserve<=0 then f.response=nil return end
    local ok,ready=pcall(readyToRespond,u,v,active,blind,p)
    if ok and ready=="empty" then p.empty=true return end
    if not ok or ready~=true then
        if r.trace and recover and not f.blockedResponse then
            f.blockedResponse=true
            vise.log(string.format("[RTS AI] Response blocked #%d -> #%d t=%.2f active=%s check=%s",
                u.id,v.id,now,tostring(active),if ok then tostring(ready) else "read"))
        end
        f.response=nil
        return
    end
    if blind or angle then
        local other=contact(r,u,range,v)
        if other then
            if manual then Orders.clear(u) u.manual=nil end
            vise.log(string.format("[RTS AI] Visible fallback #%d from #%d to #%d t=%.2f unseen=%.2f hurt=%s",
                u.id,v.id,other.id,now,now-p.start,tostring(hurt==true)))
            attack(r,u,other,true)
        elseif angle then
            changeAngle(r,u,v,f,p,distance)
        end
    elseif not policeConflict(r,u,v) then
        f.recovered,f.response=now,nil
        vise.log(string.format("[RTS AI] Response #%d -> #%d t=%.2f active=%s quiet=%.2f",
            u.id,v.id,now,tostring(active),elapsed))
        retryCombat(r,u,v,active,"ready",true)
    end
end

local function reviewFire(r,u)
    local old=u.target
    u.checkCombat=r.now+2.5
    if u.outSince or not I.live(u) or not I.live(old) then return end
    local fixed=u.inside~=nil or u.holding==true or u.discipline=="returnfire"
    if fixed and (old.outSince or not visible(u,old) or I.distance2(u.pos,old.pos)>(contactRange(u)+10)^2) then
        -- Hold and Garrison never follow a target out of sight or range.
        I.hold(u)
        u.nextWatch=r.now+0.45
        return
    end
    local state=I.fireCheck(u,r.now)
    local f=u.fire
    firstFire(r,u,f and f.fired)
    if f and f.separation then
        local d=math.sqrt(I.distance2(u.pos,old.pos))
        -- Pacing back and forth around the same cover is not net closure.
        if d<f.separation-1.5 then f.progress,f.separation=r.now,d end
        local leg=f.approach
        if leg and state~="quiet" then
            -- The engine can holster during a run. A redraw or its
            -- cooldown isn't a new leg. Actual shots, ammo loss, reload
            -- and knockdown all set f.last and take priority immediately.
            local drawing=state=="redraw" or (state=="busy" and f.redraw and r.now-f.redraw<4)
            if drawing and (not f.last or f.last<leg.start) and r.now-leg.start<10 then
                u.checkCombat=r.now+0.5
                return
            end
            f.approach=nil
        end
    end
    if state=="busy" or state=="missing" then return end
    if state=="redraw" then u.checkCombat=r.now+1 return end
    local active=call("PED::IS_PED_IN_COMBAT","h,h->b",u.handle,old.handle)
    if active~=false and f then f.approach=nil end
    if active==false and f and not f.fired and not f.spent and policeConflict(r,u,old) then
        if call("PED::IS_PED_ON_FOOT","h->b",u.handle)==true
            and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",u.handle,false)==string.rep("\0",16)
            and call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",u.handle)==false then
            I.hold(u)
        end
        return
    end
    if active and state~="quiet" and not old.outSince then return end
    local sight=fixed or (not old.outSince and visible(u,old))
    -- Give a visible, still-active attempt time to aim. Previously every
    -- review after 4.5 s could interrupt the same dry contact or switch it
    -- to an equally good neighbour, even immediately after a retry.
    local elapsed=if f then r.now-math.max(f.issued or f.start,f.last or f.start) else 0
    local aiming=active and sight and f and elapsed<9
    -- A substantially closer, visible threat can interrupt a dry attempt.
    -- This uses the existing review cadence. Keep aim time and the original
    -- task if no qualifying opponent is found, even after repeated scans.
    local closeOnly=not fixed and not u.manual and not u.responder and not u.rampage
        and sight and I.distance2(u.pos,old.pos)>18^2
        and ((aiming and elapsed>=4.5) or (active==false and state~="quiet" and elapsed>=2.5))
    if aiming and not closeOnly then return end
    if not u.manual and not u.responder and (closeOnly or not sight or state=="quiet") then
        local other=contact(r,u,if closeOnly then 10 else contactRange(u),old)
        if other and (not sight or math.sqrt(I.distance2(u.pos,other.pos))+3<math.sqrt(I.distance2(u.pos,old.pos))) then
            attack(r,u,other,true)
            if u.advance then u.advance.seen=r.now end
            vise.log(string.format("[RTS AI] New contact #%d -> #%d",u.id,other.id))
            return
        end
    end
    if aiming or old.outSince or (u.advance and not sight) then return end
    if active==false and state=="quiet" and f and f.separation and not fixed and not u.manual and not u.advance
        and not u.move and not u.ride and not u.street and not u.rampage and not u.responder and not old.responder
        and not u.holstered and approach(r,u,sight) then return end
    -- A false combat result occurs briefly during cover transitions. Retry
    -- only a dropped task or a prolonged dry spell with a clear sightline.
    if active==false or (state=="quiet" and sight) then
        retryCombat(r,u,old,active,state,sight)
    end
end


-- A knockdown alone is not a lethal injury. Require recent combat HP
-- loss and two corroborated samples on the same tracked actor.
local emptyInstigator=string.rep("\0",16)
local function lethalDown(r,u,dying)
    if not (r.tuning or I.defaults).lethal or not r.fighting or r.cleaning or u.responder
        or u.ride or u.vehicleWait or u.street or u.equipping or u.hp<=0 or not u.claimed
        or not u.combatLoss or r.now-u.combatLoss>5 or u.finishedDown then return end
    local h=u.handle
    local fatal=dying==true and call("PED::IS_PED_FATALLY_INJURED","h->b",h)==true
    if not fatal and not (u.hp<=100 and call("PED::IS_PED_INCAPACITATED","h->b",h)==true
        and call("PED::_IS_INCAPACITATED","h,b,b->b",h,false,false)==true) then return end
    if call("PED::IS_PED_SHOOTING","h->b",h)~=false or call("ENTITY::IS_ENTITY_UPRIGHT","h,f32->b",h,30)~=false
        or not u.group or u.group~=r.groups[Factions.groupIndex(u)] or not table.find(r.units,u)
        or not I.live(u) or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false
        or call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)~=emptyInstigator then return end
    local prev=u.downCheck
    if not prev or r.now-prev.at>1.3 or prev.handle~=h or prev.id~=u.id or prev.model~=u.model then
        return {at=r.now,id=u.id,model=u.model,handle=h}
    end
    -- No player credit, no invincibility bypass, no repeated damage.
    -- Only a subsequent engine death read can retire this record.
    u.finishedDown=true
    call("ENTITY::SET_ENTITY_HEALTH","h,i32,h,b,b->",h,0,emptyInstigator,true,false)
    vise.log(string.format("[RTS AI] Lethal down requested #%d hp=%d",u.id,u.hp))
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
    if before and u.hp<before then
        if r.fighting then u.combatLoss=r.now end
        if u.fire and u.target and u.fire.handle==u.target.handle then u.fire.hurt=r.now end
        if not u.damaged or (u.fire and not u.fire.hitLogged) then
            if u.fire then u.fire.hitLogged=true end
            vise.log(string.format("[RTS Units] Hit #%d HP %d -> %d t=%.2f",u.id,before,u.hp,r.now))
            u.damaged=true
        end
        if r.automatic and #r.units<=10 then
            for _,shooter in r.units do
                local f=shooter.fire
                if shooter.target==u and f and f.gun and not f.damage and alive(shooter) and not shooter.ride and not shooter.vehicleWait then
                    f.damage=r.now
                    trace(r,shooter,string.format("targetHP=%d->%d",before,u.hp))
                end
            end
        end
    end
    if call("ENTITY::IS_ENTITY_DEAD","h->b",h)==true then
        u.dead,u.selected=true,false
        R.note(r,"Fallen #"..u.id)
        return
    end
    -- Wounded peds can stop fighting long before the engine reports death.
    -- Keep the handle until the engine confirms death and cleanup runs.
    if (u.hp<u.maxHp or u.outSince) and r.now>=(u.checkInjury or 0) then
        u.checkInjury=r.now+0.5
        if r.automatic then
            -- IS_PED_INCAPACITATED also fires for brief knockdowns above
            -- 100 HP. Keep the unit on the field and targetable until the
            -- engine confirms death. Suppress retasking only while dying.
            local dying=call("PED::_IS_PED_DYING","h->b",h)
            if u.combatLoss then
                local ok,pending=pcall(lethalDown,r,u,dying)
                u.downCheck=if ok then pending else nil
                if not ok and not u.downError then
                    u.downError=true
                    vise.log("[RTS AI] Down check unavailable #"..u.id)
                end
            end
            if dying==true then u.outSince=u.outSince or r.now
            elseif dying==false then u.outSince=nil end
        else
            local reason=unable(h)
            if reason then
                u.outSince=u.outSince or r.now
                if r.now-u.outSince>=0.8 then
                    u.dead,u.selected,u.incapacitated=true,false,true
                    u.revisit=r.now+0.5
                    R.note(r,string.format("Incapacitated #%d (%s, %d HP)",u.id,reason,u.hp))
                    return
                end
            else
                u.outSince=nil
            end
        end
    end
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert(math.abs(x)<100000 and math.abs(y)<100000 and math.abs(z)<100000,"Bad unit coordinates")
    u.pos={x=x,y=y,z=z}
    -- Travel outside the original view does not delete either army.
    -- Revalidate the handle and ownership before every further order.
    if u.vehicleWait and r.now<u.audit then return end
    if r.now>=(u.audit or 0) then
        local state,why=I.identity(u)
        if why=="vehicle" then
            -- GTA can report occupancy long after an unload. Never claim
            -- that car or task a ped in an unverified seat. Keep observing
            -- this handle while the rest of the field continues normally.
            if not u.ride and not u.vehicleWait then
                u.vehicleWait=r.now
                vise.log("[RTS Units] Waiting for verified footing #"..u.id)
            end
            u.audit=r.now+0.25
            return
        end
        assert(state=="owned","Unit identity changed #"..u.id.." "..tostring(why or state))
        if u.vehicleWait then
            vise.log(string.format("[RTS Units] Verified on foot #%d after %.2fs",u.id,r.now-u.vehicleWait))
            u.vehicleWait=nil
        end
        u.audit=r.now+1
    end
    if u.order and u.order.area and not Area.guard(r,u.order.area,enemyOf,visible) then return end
    -- Stop at the boundary before any retry, detour or queued leg can
    -- issue a fresh task. Never interrupt an unknown seat or a casualty.
    if not (u.ride or u.vehicleWait or u.equipping or u.outSince) then
        if u.order and u.order.seek and T.expired(r,u) then
            if I.live(u) then I.hold(u) end
            Orders.finish(u)
            R.note(r,"Seek ended #"..u.id)
        elseif u.target and (u.discipline or (u.order and u.order.seek)) and not enemyOf(r,u,u.target)
            and I.live(u) then
            I.hold(u)
        end
    end
    if r.automatic and u.holstered and not u.ride and not u.equipping and (not u.move or u.advance)
        and r.now>=(u.drawCheck or 0) then
        u.drawCheck=r.now+2
        -- GTA can draw the gun on leaving a restricted area. Confirm it
        -- while advancing without handing out ammunition during a walk.
        if I.live(u) and (u.move or I.arm(u)) and I.drawn(u) then u.holstered=nil end
    end
    local targeting=(r.fighting or u.responder or (u.target and u.target.responder))
        and not u.equipping and enemyOf(r,u,u.target)
    if targeting or u.street then
        local first=not u.shot or (u.rampage and not u.reported)
        if (first or r.automatic) and r.now>=(u.sampleShot or 0) then
            local opening=targeting and u.fire and u.fire.gun and not u.fire.first
            u.sampleShot=r.now+(if opening or (u.rampage and not u.reported) then 0.1 else 0.34)
            local shot=call("PED::IS_PED_SHOOTING","h->b",h)==true
            if not shot and targeting and u.fire and (opening or (u.fire.peer and not u.fire.spent)) then
                I.sampleAmmo(u,r.now)
            end
            if opening then firstFire(r,u,shot) end
            if shot then
                u.shot=true
                if targeting and u.target.defense then T.shot(r,u) end
                I.shot(u,r.now)
                if u.rampage and r.rampage then
                    u.reported=true
                    r.rampage.shotAt=r.rampage.shotAt or r.now
                end
                if first and (not u.fire or not u.fire.peer) then
                    vise.log("[RTS Units] Firing #"..u.id.." side "..u.side)
                end
            end
        end
    end
    -- Keep ordinary shot observation and Return Fire evidence during a walk.
    local leg=u.fire and u.fire.approach
    if leg and leg.lateral then
        watchAngle(r,u,leg)
        return
    end
    if targeting and u.fire and u.fire.probe and r.now>=u.fire.probe and r.now<u.checkCombat then
        confirmOpening(r,u,u.fire)
    end
    if targeting and r.automatic then response(r,u) end
    if targeting and r.now>=u.checkCombat then
        if r.automatic then
            reviewFire(r,u)
        else
            u.checkCombat=r.now+3
            if call("PED::IS_PED_IN_COMBAT","h,h->b",h,u.target.handle)==false and not u.outSince then
                if I.live(u) and I.live(u.target) then
                    u.retries=(u.retries or 0)+1
                    -- Avoid continually restarting a native cover or aiming task.
                    I.attack(u,u.target,r.now)
                    u.checkCombat=r.now+math.min(10,3+u.retries*1.25)
                    if u.retries==1 or u.retries==3 then
                        vise.log(string.format("[RTS Units] Combat retry #%d (%d HP) -> #%d (%d HP) flee=%s gun=%s",
                            u.id,u.hp,u.target.id,u.target.hp,tostring(call("PED::IS_PED_FLEEING","h->b",h)),tostring(I.drawn(u))))
                    end
                end
            end
        end
    end
    -- Observe the first two seconds after settling from the existing
    -- staggered position reads. A task request alone cannot verify Stop.
    local order=u.order
    if order and order.sampleAt and r.now>=order.sampleAt then
        if not order.anchor then
            order.anchor,order.untilTime,order.drift,order.reads=u.pos,r.now+2,0,0
        end
        order.reads+=1
        order.drift=math.max(order.drift,I.distance2(u.pos,order.anchor))
        if r.now>=order.untilTime then
            vise.log(string.format("[RTS Orders] Stop #%d max displacement %.2f m samples %d",
                u.id,math.sqrt(order.drift),order.reads))
            order.sampleAt,order.anchor=nil,nil
        end
    end
    progress(r,u)
    if u.order and u.order.area then Area.step(r,u.order.area,contact,attack) end
end

-- A late Attack Move can coast past a visible peer while both native
-- combat tasks are still active. Wait only on the original task and leg
-- after observing a turn away. Facing can recover ahead of sight.
-- No turn, shot, pursuit or retry is issued.
local function turning(u,v,started)
    if call("PED::GET_CURRENT_TARGET_FOR_PED","h->h",u.handle)~=v.handle
        or call("PED::IS_PED_IN_COMBAT","h,h->b",u.handle,v.handle)~=true or not I.drawn(u) then return false end
    local x,y=call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",u.handle)
    local n=x*x+y*y
    return n>=0.64 and n<=1.11 and (started or x*(v.pos.x-u.pos.x)+y*(v.pos.y-u.pos.y)<0)
end

local function allowTurn(r,u,v,a,f)
    if f.opening~=a or f.issued~=f.start or r.now-f.start>=3.5 or f.last or f.spent or f.fired
        or not r.automatic or not r.fighting or u.discipline or u.rampage or u.manual or u.inside
        or u.move or u.holding or not Orders.valid(u) or u.order.kind~="Attack Move"
        or deferred(r,u,v) or not table.find(r.units,v) or math.abs(u.pos.z-v.pos.z)>2.5 then return false end
    local d=I.distance2(u.pos,v.pos)
    -- Enter only within 10 m. A running peer can leave that radius
    -- mid-turn. Reuse the normal 10 m retention margin without extending
    -- the original deadline or admitting a new target through lost sight.
    local limit=if f.turning then 20 else 10
    if d<1 or d>limit^2 then return false end
    local ok,waiting=pcall(turning,u,v,f.turning)
    return ok and waiting
end

-- Attack move owns a formation slot even when Rockstar replaces the
-- navigation task with combat. Check visibility only on staggered actor
-- updates. A short grace period lets targets duck behind cover.
local function advance(r,u)
    local a=u.advance
    if not a or not alive(u) or u.ride or u.vehicleWait or u.street or u.outSince or u.equipping or r.now<a.next then return end
    local scouting=u.order and u.order.kind=="Attack Move" and not u.order.seek
        and not u.inside and not u.discipline and not u.responder and not u.rampage
    local settings=r.tuning or I.defaults
    a.next=r.now+(if scouting then settings.scan/1000 else 0.32)+0.025*(u.id%5)
    if (r.fighting or (u.rampage and #r.responders>0)) and not u.holstered and u.discipline~="holdfire" then
        local function nearby(v,range)
            return enemyOf(r,u,v) and not v.outSince and math.abs(u.pos.z-v.pos.z)<=8
                and I.distance2(u.pos,v.pos)<=range^2
        end
        -- Let rifle users cover the advance from their longer stand-off
        -- distance. Retain another 10 m for an existing engagement.
        local range=contactRange(u)
        local opening
        if nearby(u.target,range+10) then
            local sight=call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",u.handle,u.target.handle,false,false)
            if sight==true then a.seen=r.now end
            if a.seen and r.now-a.seen<1.5 then return end
            -- Recheck even in dense fights without per-contact traces.
            -- Recent activity delays breaking contact, never authorizes
            -- shooting at a hidden unit or extending a cancelled order.
            if u.fire and u.fire.handle==u.target.handle and I.live(u) and I.live(u.target) then
                if I.fireBusy(u,r.now) then return end
                if sight==false and u.fire.opening==a then opening=u.fire end
            end
        end
        -- Look ahead inside the existing 10 m retention band. Keep the
        -- normal thresholds for pursuit, guard, area and restrictive orders.
        local target=contact(r,u,if scouting then range+settings.extra else range)
        if target and I.live(u) then
            a.seen,u.retries,u.manual=r.now,0,nil
            attack(r,u,target,true)
            vise.log(string.format("[RTS Units] Attack move #%d engage #%d",u.id,target.id))
            return
        end
        -- A visible replacement still takes priority over a lost contact.
        if opening and allowTurn(r,u,u.target,a,opening) then
            if r.trace and opening.gun and not opening.turning then trace(r,u,"turn-wait") end
            opening.turning=true
            return
        end
    end
    if u.move or not I.live(u) then return end
    if not I.loaded(r.center,a.point) then
        I.hold(u)
        Orders.finish(u)
        R.note(r,"Terrain still loading")
        return
    end
    I.move(u,a.point,r.now,a.pace)
    u.advance,a.seen=a,nil
    vise.log("[RTS Units] Attack move resume #"..u.id)
end

local function auto(r)
    local totals=Factions.totals(r)
    -- Casualties remain owned for cleanup but no longer need combat reads.
    r.liveCount=totals[1]+totals[2]+totals[3]+totals[4]
    if not Factions.hasEnemies(r,totals,r.contenders) then
        if r.automatic then
            for _,u in r.units do
                if u.incapacitated and r.contenders[u.side] then return end
            end
        end
        halt(r)
        return
    end
    -- Issue once per acquisition. Rockstar owns pathing, aim, cover and fire.
    local dispatch=if #r.units<=10 then 10 else 6
    local checked,pressure={},{}
    for _,u in r.units do
        if alive(u) and u.target and alive(u.target) then pressure[u.target]=(pressure[u.target] or 0)+1 end
    end
    local function valid(u)
        if checked[u]==nil then checked[u]=I.live(u) end
        return checked[u]
    end
    for _,u in r.units do
        if u.discipline=="holdfire" or (u.order and (u.order.seek or u.order.area)) or not r.contenders[u.side] or not alive(u) or Orders.paused(u) or u.outSince or u.ride or u.vehicleWait or u.equipping or u.holstered or u.move or u.advance or u.street
            or (enemyOf(r,u,u.target) and not u.target.outSince) then continue end
        local target,sight,distance=nil,nil,math.huge
        local retiring=u.order and u.order.kind=="Attack"
        if retiring and not (u.manual and u.target and u.target.outSince) then Orders.clear(u) end
        if u.inside or u.holding or u.discipline=="returnfire" then
            if r.now<(u.nextWatch or 0) then continue end
            u.nextWatch=r.now+0.65
            target,sight=contact(r,u,contactRange(u),nil,pressure,valid)
        else
            -- Prefer a clear firing lane over chasing a nearer hidden enemy.
            -- Mobile auto combat can still approach more distant opponents.
            if r.automatic then target,sight=contact(r,u,contactRange(u),nil,pressure,valid) end
            if not target then
                for _,v in r.units do
                    if enemyOf(r,u,v) and not deferred(r,u,v) and not v.outSince then
                        local d=math.sqrt(I.distance2(u.pos,v.pos))+(pressure[v] or 0)*4.5
                        if d<distance and valid(v) then target,distance=v,d end
                    end
                end
            end
        end
        if target and valid(u) then
            dispatch-=1
            if not sight and policeConflict(r,u,target) then
                if dispatch==0 then break end
                continue
            end
            if u.target and u.target~=target then
                vise.log("[RTS Units] Retarget #"..u.id.." -> #"..target.id)
            end
            if retiring then Orders.clear(u) end
            u.retries,u.manual=0,nil
            pressure[target]=(pressure[target] or 0)+1
            attack(r,u,target,sight)
            if dispatch==0 then break end
        elseif u.target and (u.target.ride or u.target.vehicleWait) and valid(u) then
            -- A target can start boarding while still alive. Cancel that
            -- stale task even when there is no other eligible foot target.
            I.hold(u)
        end
    end
end

function Battle.tick(r,project,moved,bodies)
    if r.cleaning then return end
    -- Stagger reads over several ticks. Refresh projection immediately on pan.
    local n=#r.units
    local budget=math.min(6,math.ceil(n/5))
    local start=r.cursor or 0
    for i=1,n do
        local index=(start+i-1)%n+1
        local u=r.units[index]
        if not u.ready or (u.dead and not u.incapacitated) then continue end
        local refresh=false
        if u.incapacitated then
            if budget>0 and r.now>=u.revisit then
                recheck(r,u)
                r.cursor=index
                budget-=1
                refresh=true
            end
        elseif not u.pos or (budget>0 and r.now>=u.nextRead) then
            refresh=true
            -- Discard a stale route before progress, detours or contact
            -- recovery can turn it into another native task.
            if u.order and not Orders.valid(u) then
                Orders.clear(u)
                u.move,u.target,u.manual,u.fire,u.street=nil,nil,nil,nil,nil
            end
            observe(r,u)
            if r.cleaning then return end
            if u.dead then
                Orders.clear(u)
            else
                nextLeg(r,u)
                if u.advance then advance(r,u) end
            end
            u.nextRead=r.now+0.1
            r.cursor=index
            budget-=1
        end
        if project and (alive(u) or u.incapacitated) and (moved or refresh) then
            u.baseX,u.baseY=nil,nil
            -- Projectors add 0.8 m to the actor origin. Offset twice that
            -- amount to put the badge at the boots. Keep a second endpoint
            -- for clicking the body at close range and shallow angles.
            local ok,x,y=pcall(project,{x=u.pos.x,y=u.pos.y,z=u.pos.z-1.65})
            if ok and x and x>=0 and x<=1 and y>=0 and y<=1 then
                u.x,u.y=x,y
                if bodies and not u.ride then
                    local valid,fx,fy=pcall(project,u.pos)
                    if valid and fx and fy and math.abs(fx-x)<0.5 and math.abs(fy-y)<0.8 then u.baseX,u.baseY=fx,fy end
                end
            else
                u.x,u.y=nil,nil
            end
        end
    end
    if r.automatic then
        if r.policyChanged then
            r.policyChanged=nil
            if r.fighting then
                I.relationships(r.groups,true,r)
                for _,u in r.units do
                    if u.defense then u.defense={} end
                    if u.target and not u.ride and alive(u) and not enemyOf(r,u,u.target) and I.live(u) then I.hold(u) end
                end
            end
        end
        -- Let matched presets finish placing both lines before opening fire.
        -- Live reinforcements join without disturbing existing engagements.
        if not r.fighting and not r.staging and Factions.hasEnemies(r) then begin(r) end
    end
    for _,u in r.responders or {} do
        if not u.ready or u.dead then continue end
        local due=not u.pos or r.now>=u.nextRead
        if due then observe(r,u) u.nextRead=r.now+0.17 end
        if project and alive(u) and (due or moved) then
            u.x,u.y=project({x=u.pos.x,y=u.pos.y,z=u.pos.z-1.65})
        end
    end
    if r.rampage or (r.responders and #r.responders>0) then Response.tick(r) end
    Area.tick(r)
    if r.fighting then auto(r) end
    if r.trace then Trace.tick(r) end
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

function Battle.draw(r,mode,row,w,h,ui,diagnostics,clean,altitude)
    local totals=Factions.totals(r)
    local blue,red,selected=totals[1],totals[2],0
    for _,u in r.units do if u.selected and alive(u) then selected+=1 end end
    local label=if mode==5 then "Green" elseif mode==6 then "Violet"
        elseif mode==1 then "Blue" elseif mode==2 then "Red" else "Select"
    local extra=if totals[3]+totals[4]>0 then string.format("   Green %d   Violet %d",totals[3],totals[4]) else ""
    row(8,"1 Blue  2 Red  3 Select   4 3v3  5 5v5  6 10v10",true)
    row(9,string.format("%s   Blue %d   Red %d%s   Selected %d",label,blue,red,extra,selected))
    row(10,(if r.fighting then "LIVE" else "Setup")..(if r.automatic then "  Auto  BS reset  " else "  Space battle  BS reset  ")..r.status,true)
    local screen={}
    if clean or r.cleaning then return screen,blue,red,selected,totals end
    local budget=if ui.budget then ui.budget() else math.huge
    local population=blue+red+totals[3]+totals[4]
    if not diagnostics then
        local hits,cars=Markers.draw(r,ui,w,h,altitude,budget,Motor.selected)
        return hits,blue,red,selected,totals,cars
    end
    -- Retain the B-mode diagnostic test of raw primitives and projections.
    local detail=population<=math.floor(budget/3)
    local drawn=0
    for _,u in r.units do
        if not alive(u) or not u.x or (u.ride and u.ride.phase~="boarding") then continue end
        if budget<=0 then break end
        table.insert(screen,{u=u.x,v=u.y,unit=u,baseX=u.baseX,baseY=u.baseY})
        drawn+=1
        local x,y=u.x*w,u.y*h
        local red,green,blue=1,0.26,0.2
        if u.side==1 then red,green,blue=0.15,0.6,1
        elseif u.side==3 then red,green,blue=0.36,0.86,0.33
        elseif u.side==4 then red,green,blue=0.72,0.46,1 end
        local health=math.clamp(u.hp/math.max(1,u.maxHp),0,1)
        if not ui.budget or population<=15 then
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
            if detail or (health<0.9 and budget>population-drawn+1) then
                ui.draw_rect(x-20*k,y+16*k,40*k,7*k,0.02,0.03,0.05,0.92)
                ui.draw_rect(x-18*k,y+18*k,36*k*health,3*k,red,green,blue,1)
                budget-=2
            end
        end
    end
    local cars={}
    for _,v in r.vehicles do if v.ready and v.box then table.insert(cars,v.box) end end
    return screen,blue,red,selected,totals,cars
end

return Battle
