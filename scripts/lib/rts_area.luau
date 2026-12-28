-- Player orders only. No dependency on scenario state, scoring or saved groups.
local O=require("rts_orders")
local I=require("rts_infantry")
local F=require("rts_factions")
local T=require("rts_tactics")
local R=require("rts_roster")
local E=require("rts_entry")
local P=require("rts_posts")
local Trace=require("rts_telemetry")
local A={limit=10}
local distance=I.distance2
local function point(p)
    return type(p)=="table" and type(p.x)=="number" and math.abs(p.x)<100000
        and type(p.y)=="number" and math.abs(p.y)<100000 and type(p.z)=="number" and math.abs(p.z)<10000
end

local function within(plan,p)
    return point(p) and distance(plan.center,p)<=plan.radius^2 and math.abs(p.z-plan.center.z)<=3
end

local function attached(m)
    local u=m.unit
    return u.order==m.order and u.order.area==m and O.valid(u) and u.group==m.group
        and u.side==m.plan.side and not u.dead and not u.gone
end

function A.eligible(r,u,secure)
    return T.ready(r,u) and not (u.freeFire or u.rampage or u.inside or u.incapacitated or u.holstered)
        and (not secure or not u.discipline) and (not u.order or O.valid(u))
end

-- Freeze intent before the first ray. Later callbacks must still own exactly
-- this selection and must not supersede a new order on the same actors.
function A.aim(r,units,secure,options)
    if #units<1 or #units>A.limit or not O.oneSide(units) then return end
    local refs=O.capture(units)
    local seen={}
    for _,u in units do
        if not A.eligible(r,u,secure) or not u.selected or not table.find(r.units,u)
            or not u.handle or seen[u.handle] then return end
        seen[u.handle]=true
        refs[u].order,refs[u].group=u.order,u.group
    end
    return {field=r,units=table.clone(units),refs=refs,secure=secure,side=units[1].side,
        face=options and options.face==true,fixed=options and options.fixed==true,
        garrison=#units>=2 and options and options.garrison==true}
end

function A.current(r,a)
    if not a or a.field~=r or r.cleaning or r.staging or not r.automatic or r.equip then return false end
    for _,u in r.units do
        if u.selected and F.alive(u) and not a.refs[u] then return false end
    end
    for _,u in a.units do
        local ref=a.refs[u]
        if not table.find(r.units,u) or not O.matches(a.refs,u) or ref.order~=u.order or ref.group~=u.group
            or not A.eligible(r,u,a.secure) then return false end
    end
    return true
end

local function reserved(r,plan,p,owner,replacing)
    local function conflict(other)
        if other.side~=plan.side then return false end
        for _,m in other.members do
            if m~=owner and not (other~=plan and replacing and replacing[m.unit]) and (not m.order or attached(m))
                and distance(p,m.post)<1.9^2 then return true end
        end
        return false
    end
    if replacing and conflict(plan) then return true end
    for _,other in r.areas or {} do if conflict(other) then return true end end
    return false
end

-- Validate the snapped point too. Terrain height alone does not prove a route.
local function checked(r,plan,p,u)
    if not within(plan,p) then return nil,"outside" end
    local q,why=I.destination(r.center,p,false)
    if not q then return nil,why or "destination" end
    if distance(q,p)>1.5^2 then return nil,"snap" end
    q,why=I.ground(q)
    if not q then return nil,why or "ground" end
    if not within(plan,q) then return nil,"outside after snap" end
    if not I.loaded(r.center,q) then return nil,"collision" end
    if I.near(q,2,1.3) then return nil,"vehicle clearance" end
    if distance(u.pos,q)>1.25^2 and I.near(q,1,0.95) then return nil,"ped clearance" end
    return q
end

local function offset(plan,angle,scale)
    local c=plan.center
    return {x=c.x+plan.radius*scale*math.cos(angle),y=c.y+plan.radius*scale*math.sin(angle),z=c.z}
end

local function assign(r,a,plan)
    local n=#a.units
    local pool=table.clone(a.units)
    for index=1,n do
        local angle=plan.yaw+math.pi/2+(index-1)*2*math.pi/n
        local seed=offset(plan,angle,if n==1 then 0 else 0.6)
        local best=1
        for j,u in pool do
            local b=pool[best]
            local d,prior=distance(seed,u.pos),distance(seed,b.pos)
            if d<prior or (d==prior and u.id<b.id) then best=j end
        end
        local u=table.remove(pool,best)
        local m={plan=plan,unit=u,group=u.group,angle=angle,origin=u.pos,sector=index,
            phase="Approach",seen=r.now,nextScan=0,work={}}
        for _,p in {seed,offset(plan,angle,0.39),offset(plan,angle+0.32,0.64)} do
            local q=checked(r,plan,p,u)
            if q and distance(q,u.pos)<=80^2 and not reserved(r,plan,q,nil,a.refs) then
                if not m.post then m.post=q
                elseif distance(q,m.post)>1.9^2 then m.spare=q break end
            end
        end
        if not m.post then return false end
        if a.secure then
            -- Alternate adjacent movers. The other members watch until the
            -- current wave reaches its checkpoints. One soldier visits both.
            for j,scale in {0.28,0.82} do
                local wave=(j-1)*2+1+(index-1)%2
                local p=offset(plan,angle+(if j==1 then -0.24 else 0.18),scale)
                table.insert(m.work,{wave=wave,point=p})
            end
        end
        table.insert(plan.members,m)
    end
    return true
end

function A.issue(r,a,c,radius,yaw)
    if not A.current(r,a) then return nil,"Selection changed" end
    if not point(c) or type(radius)~="number" or not (radius>=10 and radius<=25)
        or type(yaw)~="number" or not (math.abs(yaw)<10000) then return nil,"Use 10-25 m" end
    local floor=I.ground(c)
    if not floor or not I.loaded(r.center,floor) then return nil,"Check area ground" end
    local plan={field=r,center=floor,side=a.side,radius=radius,yaw=yaw,members={},
        phase=if a.secure then "Ingress" else "Defend",secure=a.secure,
        last=r.now,deadline=r.now+90,face=a.face,fixed=a.fixed,garrison=a.garrison}
    if not assign(r,a,plan) then return nil,"No clear posts within 80 m" end
    -- Validate the entire team before any task write. Each walk is checked
    -- again at dispatch on its own staggered observation.
    for _,m in plan.members do
        if not I.live(m.unit) then return nil,"Unit unavailable" end
    end
    r.areas=r.areas or {}
    table.insert(r.areas,plan)
    for _,m in plan.members do
        local u=m.unit
        I.hold(u)
        m.order=O.replace(u,if a.secure then "Secure" else "Defend")
        m.order.area=m
        if u.defense then u.defense={} end
    end
    R.note(r,(if a.secure then "Securing " else "Defending ")..math.floor(radius+0.5).." m")
    return plan
end

-- Apply the area constraint in addition to Fire Cycle, before contact ranking.
function A.permits(r,u,v)
    local m=u.order.area
    return attached(m) and m.plan.field==r and not m.crossing and not (u.freeFire or u.rampage or v.responder or v.inside
        or v.vehicleWait or v.outSince or v.incapacitated) and v.claimed and v.group
        and v.group==r.groups[F.groupIndex(v)] and F.get(r,u.side,v.side)==5
        and within(m.plan,u.pos) and within(m.plan,v.pos)
end

local function incomplete(p)
    if p.secure then p.phase="Incomplete" end
end

local function stop(r,m,reason)
    local u=m.unit
    if not attached(m) then return end
    incomplete(m.plan)
    if not (u.ride or u.vehicleWait or u.equipping or u.outSince) and I.live(u) then
        I.hold(u)
        O.replace(u,"Stop")
    else
        O.clear(u)
        u.move,u.target,u.fire=nil,nil,nil
    end
    R.note(r,if m.plan.secure then "Search incomplete" else reason)
end

local function at(u,q)
    return distance(u.pos,q)<1.25^2 and math.abs(u.pos.z-q.z)<2
end

-- Entry.check owns the room transition. Only a proven street-side failure
-- can resume the reserved outdoor post. Never infer an exit from a timeout.
function A.crossed(r,m,e,why)
    if not attached(m) or m.crossing~=e then return end
    local u=m.unit
    m.crossing=nil
    if why=="Entered" and within(m.plan,u.pos) then
        m.occupant,m.phase,u.holding=e,"Garrison",true
    else
        local ok,street=pcall(E.street,u)
        local d=e.door
        if why~="Check doorway" and ok and street and not u.inside and not e.crossed
            and (u.pos.x-d.x)*d.nx+(u.pos.y-d.y)*d.ny<=-1 and within(m.plan,u.pos) then
            m.phase,m.resume,u.holding="Return",r.now+0.65,true
            if m.plan.fixed and m.settle then m.settle.returned=true end
        else
            O.replace(u,"Stop")
            return "Check doorway"
        end
    end
end

-- Called only by Battle.progress. A combat interruption never consumes a leg.
function A.progress(r,m,arrived)
    if not attached(m) then return end
    if not arrived then
        if not m.leg and m.spare and not m.retry then
            m.retry,m.post,m.spare,m.cover,m.preferred=true,m.spare,nil,nil,nil
            m.phase="Return"
            return
        end
        stop(r,m,"Post blocked")
        return
    end
    if m.leg then
        m.leg.done=true
        m.leg=nil
        m.phase="Watch"
    else
        if not m.posted then m.coverUntil=r.now+8 end
        m.posted=true
        m.phase="Watch"
    end
    if m.plan.fixed and m.settle then m.settle.returned=true end
    m.unit.holding=true
    m.drift=nil
end

-- A generated search point borrows the centre's elevation. If the
-- ordinary height check rejects that estimate, follow the surface in
-- short samples. Do not move the checkpoint, relax the ground tolerance
-- or consume the leg. Sample once per actor observation, then run the
-- original destination, collision, occupancy and reservation checks.
local function searchPoint(r,m,leg)
    local p,q,u=m.plan,leg.point,m.unit
    local g=leg.grade
    if not g then
        local dest,why=checked(r,p,q,u)
        if dest or why~="Ground height mismatch" then return dest,why end
        local steps=math.ceil(math.sqrt(distance(p.center,q))/2.5)
        if steps<2 or steps>9 then return nil,why end
        g={i=0,n=steps,z=p.center.z,last=r.now}
        leg.grade=g
        Trace.area(r,u.id,"wave "..leg.wave,"checking grade")
    elseif r.now<g.last or r.now-g.last>0.6 then
        return nil,"stale grade"
    end
    local a=g.i/g.n
    local s={x=p.center.x+(q.x-p.center.x)*a,y=p.center.y+(q.y-p.center.y)*a,z=g.z}
    if not I.loaded(nil,s) then return nil,"collision" end
    local floor,why=I.ground(s)
    if not floor then return nil,why end
    if not within(p,floor) or not I.loaded(nil,floor) then return nil,"grade outside or unloaded" end
    if g.i<g.n then
        g.i,g.z,g.last=g.i+1,floor.z,r.now
        return nil,nil,true
    end
    leg.grade=nil
    return checked(r,p,{x=q.x,y=q.y,z=floor.z},u)
end

local function march(r,m,q,leg)
    local u=m.unit
    local dest,why,pending
    if leg then dest,why,pending=searchPoint(r,m,leg)
    else dest,why=checked(r,m.plan,q,u) end
    if pending then return end
    if not dest or reserved(r,m.plan,dest,m) then
        if r.trace then
            Trace.area(r,u.id,if leg then "wave "..leg.wave else "post",why or "reserved")
        end
        if leg then stop(r,m,"Search blocked") else A.progress(r,m,false) end
        return
    end
    m.leg=leg
    -- Keep the original anchor. A repeat navmesh snap must not walk the
    -- reservation across the circle one return at a time.
    if not leg and distance(dest,m.post)>=1.25^2 then A.progress(r,m,false) return end
    if not I.live(u) then return end
    if at(u,dest) then A.progress(r,m,true) return end
    I.move(u,dest,r.now,u.pace)
    m.phase=if leg then "Sweep" elseif m.posted then "Return" else "Approach"
end

-- On each fresh actor read, validate the current contact before the normal
-- fire review. No pursuit grace or close-ambush exception outside the circle.
function A.guard(r,m,eligible,visible)
    local p,u=m.plan,m.unit
    if u.order==m.order and O.valid(u) and u.claimed and u.group and (u.freeFire or u.rampage)
        and u.group==r.groups[F.groupIndex(u)]
        and not (u.ride or u.vehicleWait or u.equipping or u.outSince) and I.live(u) then
        -- A verified change of engagement group invalidates area authority.
        I.hold(u)
        O.replace(u,"Stop")
        incomplete(p)
        return false
    end
    if not attached(m) or p.field~=r or not r.automatic or u.ride or u.vehicleWait or (u.inside and not m.occupant)
        or u.group~=r.groups[F.groupIndex(u)] or not u.claimed then
        O.clear(u)
        u.move,u.target,u.fire=nil,nil,nil
        incomplete(p)
        return false
    end
    if u.outSince or u.equipping or u.incapacitated then return false end
    if p.phase=="Incomplete" or p.last>r.now or (p.secure and r.now>=p.deadline)
        or u.freeFire or u.rampage or (p.secure and u.discipline) then
        stop(r,m,"Area cancelled")
        return false
    end
    if m.crossing or m.occupant then
        local e=m.crossing or m.occupant
        local ok,valid=pcall(function()
            if not within(p,u.pos) then return false end
            if m.occupant then return E.occupant(u,e) end
            if not u.move or u.move.entry~=e then return false end
            if r.now<(e.checkAt or 0) then return true end
            e.checkAt=r.now+0.25
            return E.sameDoor(e.door)
        end)
        if not ok or not valid then
            if I.live(u) then
                I.hold(u)
                O.replace(u,"Stop")
                R.note(r,"Check doorway")
            end
            return false
        end
    end
    if not within(p,u.pos) then
        local a,b=m.origin,m.post
        local x,y=b.x-a.x,b.y-a.y
        local t=math.clamp(((u.pos.x-a.x)*x+(u.pos.y-a.y)*y)/math.max(1,x*x+y*y),0,1)
        if (m.posted and distance(u.pos,p.center)>(p.radius+5)^2)
            or (not m.posted and (u.pos.x-a.x-t*x)^2+(u.pos.y-a.y-t*y)^2>16^2) then
            stop(r,m,"Left area")
            return false
        end
    end
    m.seen=r.now
    local v=u.target
    if not v then return true end
    -- Keep geometry, order identity and diplomacy gates on every observation.
    -- Poll continued sight at contact cadence. Battle.reviewFire independently
    -- validates both live handles and sight before any retry or retarget.
    local valid=r.fighting and eligible(r,u,v) and u.fire and u.fire.handle==v.handle
        and table.find(r.units,v) and distance(u.pos,v.pos)<=(if u.inside then 45 else u.contact or I.pistolContact)^2
    if valid and r.now>=m.nextScan then
        m.nextScan=r.now+0.32+0.025*(u.id%5)
        valid=I.live(v) and visible(u,v)
    end
    if not valid then
        if not I.live(u) then return false end
        I.hold(u)
        m.resume=r.now+0.65
    end
    return true
end

function A.sighting(r,u)
    local member=u.order.area
    local p=member.plan
    if p.secure then for _,leg in member.work do leg.grade=nil end end
    p.threat=r.now
    p.quiet=nil
end

-- Reuse Battle.contact, including the native law conflict guard, and the
-- ordinary fire task. A member on watch never enters global mobile pursuit.
function A.step(r,m,contact,attack)
    local u,p=m.unit,m.plan
    if m.crossing or not attached(m) or m.seen~=r.now or p.phase=="Incomplete" then return end
    if u.target then A.sighting(r,u) return end
    if (not u.nextWatch or r.now>=u.nextWatch) and r.now>=m.nextScan and within(p,u.pos) and not u.holstered then
        m.nextScan=r.now+0.32+0.025*(u.id%5)
        m.watched=r.now
        if r.fighting and u.discipline~="holdfire" then
            local range=if u.inside then 45 else u.contact or I.pistolContact
            -- A visible hostile at the far edge can block the all-clear
            -- without extending this soldier's weapon range.
            local v=contact(r,u,if p.secure then math.max(range,2*p.radius) else range)
            if v and distance(u.pos,v.pos)<=range^2 and I.live(u) then
                u.holding=true
                A.sighting(r,u)
                attack(r,u,v,true)
                return
            end
        end
    end
    if m.occupant or u.move or (m.resume and r.now<m.resume) then return end
    if not m.posted then
        march(r,m,m.post)
    elseif p.phase=="Sweep" then
        for _,leg in m.work do
            if not leg.done and leg.wave<=p.wave then march(r,m,leg.point,leg) return end
        end
    elseif p.phase=="Defend" then
        if m.preferred and m.spare==m.preferred then
            m.preferred=nil
            if r.now<=m.coverUntil and (not p.threat or r.now-p.threat>2) and I.live(u) then
                local q=checked(r,p,m.spare,u)
                if q and distance(q,m.spare)<0.1^2 and not reserved(r,p,q,m) then
                    m.post,m.spare,m.phase,m.upgraded=q,m.post,"Return",true
                end
            end
        end
        if at(u,m.post) then
            m.phase,m.drift="Watch",nil
            if m.entryRequest then P.enter(r,m,attached,reserved) end
            if not m.crossing then P.settle(r,m) end
        elseif m.phase=="Return" or distance(u.pos,m.post)>3^2 or math.abs(u.pos.z-m.post.z)>=2 then
            m.drift=m.drift or r.now
            if m.phase=="Return" or r.now-m.drift>=1 then march(r,m,m.post) end
        else m.drift=nil end
    end
end

local function lost(r,p,m)
    if not m.unit.dead and not m.unit.gone then
        -- A deliberate replacement is not a casualty. Never commandeer its
        -- replacement or send the remaining squad to finish a cancelled sweep.
        incomplete(p)
        return
    end
    p.gapAt=r.now+2
    if not p.secure then return end
    for _,leg in m.work do
        if leg.done then continue end
        if leg.inherited then incomplete(p) return end
        local best
        for _,other in p.members do
            if attached(other) and (not best or distance(other.post,leg.point)<distance(best.post,leg.point)) then best=other end
        end
        if not best then incomplete(p) return end
        leg.inherited,leg.grade=true,nil
        table.insert(best.work,leg)
    end
end

-- Widen the neighbouring sectors. If a substantial gap remains, move one
-- idle neighbour toward its midpoint. Never move the last remaining guard
-- away from a good post or churn the entire formation.
local function rebalance(r,p)
    if not p.gapAt or r.now<p.gapAt or (p.threat and r.now-p.threat<2) then return end
    for _,m in p.members do if m.unit.target or m.unit.move or not m.posted then return end end
    p.gapAt=nil
    local tau,n=2*math.pi,#p.members
    local gap,chosen=0,nil
    for i,m in p.members do
        local arc=if n==1 then tau else (p.members[i%n+1].angle-m.angle)%tau
        m.arc=arc
        if arc>gap then gap,chosen=arc,m end
    end
    if n<2 or gap<tau/n*1.15 then return end
    local u=chosen.unit
    if not A.eligible(r,u,false) or not I.live(u) then return end
    local angle=chosen.angle+(gap-tau/n)*0.5
    local q=checked(r,p,offset(p,angle,0.6),u)
    if not q or reserved(r,p,q,chosen) or distance(q,chosen.post)<1.9^2 then return end
    chosen.angle,chosen.post,chosen.phase=angle,q,"Return"
    chosen.spare,chosen.cover,chosen.retry=nil,nil,nil
    p.shifts=(p.shifts or 0)+1
end

local function advance(r,p)
    if p.phase=="Defend" then rebalance(r,p) return end
    if p.phase=="Incomplete" then return end
    if r.now>=p.deadline then incomplete(p) return end
    local fresh=not (r.staging or r.equip)
    for _,m in p.members do
        if r.now-m.seen>1 or m.unit.outSince or m.unit.equipping or not within(p,m.unit.pos)
            or m.unit.target or m.unit.move or not m.posted then fresh=false break end
    end
    if not fresh then p.quiet=nil return end
    if p.phase=="Ingress" then
        p.phase,p.wave,p.deadline="Sweep",1,r.now+45
    elseif p.phase=="Sweep" then
        for _,m in p.members do
            for _,leg in m.work do if not leg.done and leg.wave<=p.wave then return end end
        end
        p.wave+=1
        if p.wave>4 then p.phase,p.observe="Observe",r.now end
    elseif p.phase=="Observe" then
        if p.threat and r.now-p.threat<1 then p.quiet=nil return end
        for _,m in p.members do
            if not m.watched or m.watched<p.observe or r.now-m.watched>1 then p.quiet=nil return end
        end
        p.quiet=p.quiet or r.now
        if r.now-p.quiet<5 then return end
        p.phase,p.secure,p.completed="Defend",false,r.now
        for _,m in p.members do
            m.coverUntil=r.now+8
            m.order.kind,m.phase="Defend","Return"
        end
        R.note(r,"Sweep complete - defending")
    end
end

function A.tick(r)
    if not r.areas or r.cleaning then return end
    for i=#r.areas,1,-1 do
        local p=r.areas[i]
        if r.now<p.last then p.phase="Incomplete" end
        if r.now-p.last>1 then p.quiet=nil end
        p.last=r.now
        for j=#p.members,1,-1 do
            local m=p.members[j]
            if not attached(m) or not table.find(r.units,m.unit) then
                table.remove(p.members,j)
                lost(r,p,m)
            end
        end
        if #p.members==0 then table.remove(r.areas,i) else advance(r,p) end
    end
    if #r.areas==0 then r.areas=nil end
end

-- Optional one-shot geometry ranking. One shared asynchronous ray, with
-- picker priority. Negative or missing evidence never upgrades a post.
local function ray(m,index)
    local p=if index<=3 then m.post else m.spare
    local phase=(index-1)%3
    local angle=m.angle+(if phase==2 then 0.42 else 0)
    local z=p.z+(if phase==0 then 0.75 else 1.6)
    local length=if phase==0 then 3 else 7
    return {x=p.x,y=p.y,z=z,ex=p.x+math.cos(angle)*length,ey=p.y+math.sin(angle)*length}
end

local function covered(c,i)
    return c[i]=="wall" and (c[i+1]=="open" or c[i+2]=="open")
end

-- Terrain owns the readback buffers. Only isolated, body-free obstructions
-- count. Seeing a silhouette here does not establish ballistic protection.
function A.probe(r,t,ped,start)
    local pending=r.areaProbe
    if pending then
        if pending.ray==t.probe and not pending.result then return end
        r.areaProbe=nil
        local m=pending.member
        if pending.route then P.result(r,pending,attached)
        elseif attached(m) and m.cover==pending.cache then
            local c=m.cover
            c[c.index]=pending.result or "unknown"
            c.index+=1
            if c.index>6 and r.now<=m.coverUntil and not m.unit.target and not m.retry
                and m.spare and covered(c,4) and not covered(c,1) and not reserved(r,m.plan,m.spare,m) then
                -- Use the alternate at the next settled, quiet observation.
                m.preferred=m.spare
            end
        end
    end
    if not r.areas or r.cleaning or r.staging or t.probe or t.queued or t.follow then return end
    for _=1,#r.areas do
        r.areaCursor=(r.areaCursor or 0)%#r.areas+1
        local p=r.areas[r.areaCursor]
        if p.phase~="Defend" then continue end
        if p.garrison and not p.scanned then
            local lane=P.probe(r,p,attached,within,reserved)
            if lane then
                if start(t,ped,lane) then r.areaProbe=lane else P.result(r,lane,attached) end
                return
            end
            if p.scanned then return end
        end
        for _,m in p.members do
            if not attached(m) or m.crossing or m.occupant or m.retry or not m.spare or m.unit.target or m.unit.move or m.unit.outSince or m.unit.equipping
                or not m.posted or r.now>m.coverUntil or not at(m.unit,m.post) then continue end
            m.cover=m.cover or {index=1}
            local c=m.cover
            if c.index>6 then continue end
            local request={member=m,cache=c,ray=ray(m,c.index)}
            if start(t,ped,request) then r.areaProbe=request else c.index=7 end
            return
        end
    end
end

return A
