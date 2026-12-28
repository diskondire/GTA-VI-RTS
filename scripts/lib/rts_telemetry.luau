-- Optional field diagnostics. Only called on the script thread. Snapshot
-- reads never stand in for the ownership checks that authorize gameplay.
local F=require("rts_factions")
local I=require("rts_infantry")
local Orders=require("rts_orders")
local T=require("rts_tactics")
local call=vise.native.call
local Trace={}
local empty=string.rep("\0",16)
local function emit(message)
    local line="[RTS Trace] "..message
    if #line>255 then return false end
    return pcall(vise.log,line)
end

-- User-armed, bounded post diagnostics. Keep these separate from the
-- combat sample stream and report only decisions already made by the order.
function Trace.area(r,id,event,result)
    local t=r.trace
    if not t or r.cleaning or (t.areaEvents or 0)>=128 then return end
    t.areaEvents=(t.areaEvents or 0)+1
    pcall(vise.log,string.format("[RTS Area] t=%.2f #%d %s %s",r.now,id,event,result))
end

function Trace.stop(r,reason)
    local t=r.trace
    if not t then return end
    r.trace=nil
    emit(string.format("end t=%.2f samples=%d incidents=%d skipped=%d reason=%s",
        r.now,t.samples,t.incidents,t.skipped,reason))
end

function Trace.toggle(r)
    if r.trace then Trace.stop(r,"toggle") return end
    if r.cleaning or not r.automatic then return end
    if emit(string.format("start v=1 t=%.2f",r.now)) then
        r.trace={profiles={},tracks={},cursor=0,next=r.now,samples=0,incidents=0,skipped=0}
    end
end

-- A missing/failed read is unknown, never a negative observation.
local function read(name,sig,...)
    local ok,a,b,c=pcall(call,name,sig,...)
    if ok then return a,b,c end
    return nil
end
local function number(n)
    if type(n)=="number" and math.abs(n)<100000 then return n end
end
local function coord(u)
    local x,y,z=read("ENTITY::GET_ENTITY_COORDS","h,b->v3",u.handle,true)
    if number(x) and number(y) and number(z) then return {x=x,y=y,z=z} end
end
local function ready(r,u)
    return F.alive(u) and not (u.outSince or u.ride or u.vehicleWait or u.responder or u.equipping)
        and u.claimed and u.group and u.group==r.groups[F.groupIndex(u)]
end
local function owned(u)
    -- I.identity marks a vanished handle gone. Keep that side effect local.
    return vise.native.handle_valid(u.handle) and I.live(table.clone(u))
end

-- Compare the assigned opponent when available. A moving soldier without a
-- target still needs an independent peer, especially during a walk-past.
local function opponent(r,u)
    local track=r.trace.tracks[u]
    local last=track and track.rows[#track.rows]
    local recent,blocked
    if last and not u.target and last.target==0 and r.now-last.t<=1.2 then
        -- Spend a later probe on a different opponent after obstruction.
        -- Stay with a confirmed close peer while it passes.
        recent=last.los and last.peer
        if last.los==false then
            blocked={}
            for i=#track.rows,1,-1 do
                local row=track.rows[i]
                if row.los~=false or row.target~=0 or r.now-row.t>1.5 then break end
                blocked[row.peer]=true
            end
        end
    end
    local peer,best,fallback,nearest=nil,math.huge,nil,math.huge
    for _,v in r.units do
        if v==u or not ready(r,v) or not F.hostile(r,u,v.side) then continue end
        if v==u.target then return v end
        if math.abs(u.pos.z-v.pos.z)>8 then continue end
        local d=I.distance2(u.pos,v.pos)
        if recent==v.id and d<=10^2 then return v end
        if d<nearest then fallback,nearest=v,d end
        if d<best and not (blocked and blocked[v.id]) then peer,best=v,d end
    end
    return peer or fallback
end

local function snapshot(r,u)
    if not owned(u) then return end
    local h=u.handle
    local pos=coord(u)
    if not pos then return end
    local v=opponent(r,u)
    if v and not owned(v) then return end
    local order=u.order
    local kind=if order then order.kind:gsub(" ","") elseif u.inside then "Garrison" else "Auto"
    -- owned() matched the actual model and relationship group. Use the
    -- catalogue indices only, never a raw model or actor handle.
    local role=I.roles[u.role]
    local s={t=r.now,id=u.id,side=u.side,p=pos,kind=kind,moving=u.move~=nil,gun=u.gun or 1,
        role=role and u.role,variant=role and table.find(role.models,u.model),
        mode=if u.discipline=="holdfire" then "H" elseif u.discipline=="returnfire" then "R" else "W",
        target=if not u.target then 0 elseif u.target==v then v.id else nil,
        hp=number(read("ENTITY::GET_ENTITY_HEALTH","h->i32",h)),
        speed=number(read("ENTITY::GET_ENTITY_SPEED","h->f32",h)),
        shot=read("PED::IS_PED_SHOOTING","h->b",h),
        reload=read("PED::IS_PED_RELOADING","h->b",h),
        down=read("PED::IS_PED_RAGDOLL","h->b",h)}
    local x,y=read("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",h)
    if number(x) and number(y) then
        local n=math.sqrt(x*x+y*y)
        if n>0.001 then s.x,s.y=x/n,y/n end
    end
    local ok,drawn=pcall(I.drawn,u)
    if ok then s.drawn=drawn end
    if u.ammo then
        local ammo=number(read("WEAPON::GET_PED_AMMO_BY_TYPE","h,u32->i32",h,u.ammo))
        if ammo and ammo>=0 then s.ammo=ammo end
    end
    -- Never query a handle returned by the engine. Report only a match
    -- against the verified peer, an explicitly empty handle or unknown.
    local native=read("PED::GET_CURRENT_TARGET_FOR_PED","h->h",h)
    if native==empty then s.native=0 elseif v and native==v.handle then s.native=v.id end
    if not v then return s end
    s.peer=v.id
    -- Compare only locally validated peers, never serialize their handles.
    s.peerHandle,s.peerSide=v.handle,v.side
    s.q=coord(v)
    if not s.q then return s end
    local dx,dy,dz=s.q.x-pos.x,s.q.y-pos.y,s.q.z-pos.z
    local xy=math.sqrt(dx*dx+dy*dy)
    s.d=math.sqrt(xy*xy+dz*dz)
    if xy>0.001 and s.x then s.face=(dx*s.x+dy*s.y)/xy end
    s.los=read("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",h,v.handle,false,false)
    s.combat=read("PED::IS_PED_IN_COMBAT","h,h->b",h,v.handle)
    local law=(u.role==2 or u.role==3) and (v.role==2 or v.role==3)
    local eligible=not law or read("PED::_IS_FRIENDLY_WITH_PED","h,h,b,b->b",h,v.handle,false,false)==false
    s.permitted=T.allowed(r,u,v)==true
    s.watch=eligible and s.permitted and s.target~=nil and not (u.street or u.rampage or Orders.paused(u)) and
        (not order or Orders.valid(u)) and (not s.moving or u.advance~=nil)
        and math.abs(dz)<=8 and xy<=(if u.inside then 45 else u.contact or I.pistolContact)
    s.advance=u.advance~=nil
    return s
end

-- Compact keys keep even large street coordinates under VISE's byte limit.
local function flag(b)
    return if b==true then "1" elseif b==false then "0" else "?"
end
local function xyz(p)
    return if p then string.format("%.1f,%.1f,%.1f",p.x,p.y,p.z) else "?"
end
local function dec(n)
    return if n then string.format("%.2f",n) else "?"
end
local function write(s)
    return emit(string.format("sample t=%.2f id=%d s=%d p=%s f=%s v=%s hp=%s o=%s m=%s a=%s n=%s b=%s q=%s d=%s c=%s l=%s k=%s w=%d g=%s ammo=%s x=%s y=%s z=%s e=%s j=%s r=%s i=%s",
        s.t,s.id,s.side,xyz(s.p),if s.x then dec(s.x)..","..dec(s.y) else "?",dec(s.speed),tostring(s.hp or "?"),
        s.kind,flag(s.moving),tostring(s.target or "?"),tostring(s.native or "?"),tostring(s.peer or 0),xyz(s.q),dec(s.d),
        dec(s.face),flag(s.los),flag(s.combat),s.gun,flag(s.drawn),tostring(s.ammo or "?"),flag(s.shot),flag(s.reload),flag(s.down),s.mode,flag(s.permitted),tostring(s.role or "?"),tostring(s.variant or "?")))
end

-- Look back through contiguous samples of one order only. No time evidence
-- is inferred across a sampling gap, changed weapon or unknown observation.
local function quiet(s)
    return s.watch and s.shot==false and s.reload==false and s.down==false
        and s.drawn==true and s.ammo and s.ammo>0
end

-- A damaged soldier can be alive but incapacitated. Only probe a quiet,
-- stationary candidate and require known negatives. A held position behind
-- cover is intentional. A mobile attack stalled without sight is of interest.
local function standing(u,s)
    if not quiet(s) or s.moving or s.kind=="Move" or u.holstered
        or not s.hp or s.hp<=0 or not s.speed or s.speed<0 or s.speed>0.35
        or s.los==nil or s.combat==nil or s.native==nil then return false end
    if not s.los and (s.target~=s.peer or (s.kind~="Attack" and not s.advance)) then return false end
    return read("PED::_IS_PED_DYING","h->b",u.handle)==false
        and read("PED::IS_PED_INCAPACITATED","h->b",u.handle)==false
        and read("PED::_IS_INCAPACITATED","h,b,b->b",u.handle,false,false)==false
end

-- Compare adjacent HP reads, then wait for an observed opportunity to
-- respond. The peer is a comparison only. HP loss cannot identify an attacker.
local function response(history,s)
    if not s.still then return end
    local newer,since=s,nil
    local dropped=s.combat==false and s.target==s.peer
    for i=#history,1,-1 do
        local a=history[i]
        if not a.still or a.peer~=s.peer or a.peerHandle~=s.peerHandle or a.peerSide~=s.peerSide
            or a.target~=s.target or a.ammo~=s.ammo or newer.t-a.t>0.65 or s.t-a.t>5
            or I.distance2(s.p,a.p)>0.6^2 or math.abs(s.p.z-a.p.z)>0.5 then break end
        if a.hp>newer.hp and s.t-newer.t>=1.5 then return "hurtquiet",newer.t end
        if a.combat~=false then dropped=false end
        if dropped and not since and s.t-a.t>=2 then since=a.t end
        newer=a
    end
    if since then return "stationary",since end
end
local function crossed(a,b)
    local x,y=a.q.x-a.p.x,a.q.y-a.p.y
    local dx,dy=b.q.x-b.p.x,b.q.y-b.p.y
    return x*x+y*y>=1 and dx*dx+dy*dy>=1 and x*dx+y*dy<0
end
-- A close native engagement can lose both sight and facing before
-- either side fires. This is a diagnostic candidate, not proof of a miss.
local function turnedAway(a)
    return a.los==false and a.face and a.face<0 and a.target==a.peer and a.native==a.peer
        and a.combat==true and not a.moving
end

-- Native combat can remain active through an entire silent turn. Separate
-- that pre-hit pattern from a surviving actor's opportunity to respond.
-- Reuse the recorded state, including the injury check on stationary actors.
local function activeSilence(history,s)
    if not s.engaged then return end
    local away=turnedAway(s)
    if away then
        if s.d>20 then return end
    elseif not s.los or s.face<0.5 or s.speed>3.5 then return end
    local newer,start,turning,clear=s,s.t,true,0
    local lastSight,mobile=s.t,s.speed>0.35
    for i=#history,1,-1 do
        local a=history[i]
        if not a.engaged or a.peer~=s.peer or a.peerHandle~=s.peerHandle or a.peerSide~=s.peerSide
            or a.ammo~=s.ammo or newer.t-a.t>0.65 or s.t-a.t>5 then return end
        if away then
            if a.d>25 or a.hp~=s.hp then return end
            if turning and turnedAway(a) then
                start=a.t
            else
                if s.t-start<1 then return end
                turning=false
                clear=if a.los and a.face>=0.5 then clear+1 else 0
                if clear>=2 and s.t-a.t>=2.5 then return "silentturn",a.t end
            end
        else
            -- Allow a brief sight flicker while the body is moving in a
            -- native fight. Require two seconds after the most recent hit.
            if a.hp~=s.hp then
                if a.hp>s.hp and mobile and s.t-newer.t>=2 and newer.los and newer.face>=0.5 then
                    return "hurtquiet",newer.t
                end
                return
            end
            if a.speed>3.5 or lastSight-a.t>0.9 then return end
            if a.los and a.face>=0.5 then lastSight=a.t end
            mobile=mobile or a.speed>0.35
        end
        newer=a
    end
end
local function facingLoss(history,s)
    if not s.advance or s.kind~="AttackMove" or s.mode~="W" or s.d>10 or not turnedAway(s) then return end
    local start,newer,opening=s.t,s.t,false
    for i=#history,1,-1 do
        local a=history[i]
        if not quiet(a) or a.peer~=s.peer or not a.advance or a.d>10 or a.ammo~=s.ammo
            or newer-a.t>0.55 or s.t-a.t>3.5 or a.los==nil or not a.face then return end
        newer=a.t
        if not opening and turnedAway(a) then
            start=a.t
            continue
        end
        -- The body can turn away while LOS still reports true. Require
        -- a full second of uninterrupted loss, then find the earlier
        -- forward sight without bridging an unknown read or task change.
        if s.t-start<1 then return end
        if a.los and a.face>=0 and (a.target==s.peer or (a.moving and a.target==0)) then return start end
        if a.target~=s.peer or a.native~=s.peer or a.combat~=true or a.moving then return end
        opening=true
    end
end

local function detect(history,s)
    local prev=history[#history]
    if not prev or not s.watch or not prev.watch then return end
    if s.advance and s.moving and not prev.moving and prev.target==s.peer and prev.peer==s.peer
        and prev.advance and s.t-prev.t<=0.75 and s.combat==false and s.shot==false and s.los~=nil
        and (prev.shot or prev.reload or (prev.combat and s.los)) then
        return "interruption",prev.t
    end
    if not quiet(s) then return end
    local kind,since=response(history,s)
    if kind=="hurtquiet" or (kind and s.kind=="Attack") then return kind,since end
    local active,opening=activeSilence(history,s)
    if active then return active,opening end
    local lost=facingLoss(history,s)
    if lost then return "turnaway",lost end
    local silent=s.los and s.combat==false
    local dry=s.los and s.combat==true and s.target==s.peer
    local facing=s.face and s.face>=0.5
    local last,other,switches=s.target,nil,0
    local nearest=s.d
    for i=#history,1,-1 do
        local a=history[i]
        if not quiet(a) or a.ammo~=s.ammo or s.t-a.t>5 then break end
        -- A -> B -> A -> B without measured fire. Do not count a sequence
        -- of distinct targets or a dropped contact as alternating targets.
        if last and last~=0 and a.target~=last then
            if not a.target or a.target==0 or (other and other~=a.target) then last=nil
            else
                switches+=1
                last,other=a.target,last
                if switches>=3 then return "oscillation",a.t end
            end
        end
        if a.peer~=s.peer or a.los~=true or a.combat~=false then silent=false end
        if a.peer~=s.peer or a.los~=true or a.combat~=true or a.target~=a.peer then dry=false end
        if not a.face or a.face<0.5 then facing=false end
        if dry and facing and s.t-a.t>=4.5 then return "dry",a.t end
        if silent then
            nearest=math.min(nearest,a.d)
            if nearest<=10 and s.d>=nearest+0.5 and crossed(a,s) then
                if s.advance and s.kind=="AttackMove" and s.moving and a.moving
                    and (s.p.x-a.p.x)*(a.q.x-a.p.x)+(s.p.y-a.p.y)*(a.q.y-a.p.y)>0
                    and I.distance2(s.p,a.p)>=4 then
                    return "overrun",a.t
                end
                return "missed",a.t
            end
            if facing and s.t-a.t>=2 then return "inactive",a.t end
        end
    end
    return kind,since
end

local function track(t,u,s)
    local h=t.tracks[u]
    if not h or h.leg~=Orders.current(u.order) or h.id~=s.id or h.handle~=u.handle or h.side~=u.side or h.weapon~=u.weapon
        or h.order~=u.order or h.mode~=s.mode or h.kind~=s.kind or s.t-h.time>1.2 then
        h={leg=Orders.current(u.order),id=s.id,handle=u.handle,side=u.side,weapon=u.weapon,order=u.order,mode=s.mode,kind=s.kind,rows={},cooldown={}}
        t.tracks[u]=h
    end
    local rows=h.rows
    -- A burst or reload may fall between our slower samples. Break the
    -- quiet interval on a newer observation by the normal battle loop.
    if h.time and u.fire and u.fire.last and u.fire.last>h.time then table.clear(rows) end
    s.still=standing(u,s)
    s.engaged=quiet(s) and s.mode=="W" and (s.kind=="Attack" or s.kind=="Auto")
        and not s.moving and not u.holstered and s.target==s.peer and s.native==s.peer
        and s.combat==true and s.hp and s.hp>0 and s.los~=nil and s.face and s.speed
        and (s.still or s.speed>0.35)
    local kind,since=detect(rows,s)
    if kind and s.t>=(h.cooldown[kind] or 0) then
        h.cooldown[kind]=s.t+6
        if emit(string.format("incident t=%.2f id=%d peer=%d kind=%s since=%.2f",s.t,s.id,s.peer,kind,since)) then
            t.incidents+=1
        end
    end
    -- A five-second rolling window, with faster sampling near a crossing
    -- or a silent visible contact. Never let a single soldier own a tick.
    h.time=s.t
    if kind or (s.watch and (s.d<=10 or (s.los and s.combat==false))) then h.hot=s.t+1 end
    h.due=s.t+(if h.hot and h.hot>s.t then 0.16 else 0.4)
    while #rows>0 and (s.t-rows[1].t>5 or #rows>=32) do table.remove(rows,1) end
    table.insert(rows,s)
end

-- The broad pass always gets at least half the probes. On alternate
-- slots prefer a selection, then one short follow-up on a silent contact.
local function choose(r,t,priority)
    local n=#r.units
    local cursor=if priority then t.selected or 0 else t.cursor
    local follow
    for i=1,n do
        local index=(cursor+i-1)%n+1
        local u=r.units[index]
        if not ready(r,u) then
            -- A brief injury or equipment change must break silence even
            -- when that actor recovers before the next scheduled sample.
            t.tracks[u]=nil
            continue
        end
        local h=t.tracks[u]
        if h and r.now<h.due then continue end
        if not priority or u.selected then return index end
        if u==t.follow then follow=index end
    end
    return follow
end

local function sample(r,t)
    if t.battle~=r.contenders then
        t.battle,t.follow=r.contenders,nil
        table.clear(t.tracks)
    end
    if not r.fighting or r.staging or r.now<t.next then return end
    if t.follow and (r.now>=t.untilTime or not ready(r,t.follow)) then t.follow=nil end
    local index
    if #r.units>10 and t.priority then index=choose(r,t,true) end
    if index then t.selected,t.priority=index,false
    else
        index=choose(r,t,false)
        if not index then return end
        t.cursor,t.priority=index,true
    end
    t.next=r.now+0.04
    local u=r.units[index]
    local s=snapshot(r,u)
    if s and write(s) then
        t.samples+=1
        if not t.profiles[u] then
            -- Sample the game classification once after the identity check.
            -- Personality is an opaque number. It never selects a task.
            t.profiles[u]=true
            local value=read("PED::_GET_PED_PERSONALITY","h->u32",u.handle)
            local cop=read("PED::_IS_PED_A_COP","h->b",u.handle)
            local known=type(value)=="number" and value>=0 and value<=4294967295 and value%1==0
            emit(string.format("profile t=%.2f id=%d role=%s variant=%s personality=%s cop=%s",
                r.now,u.id,tostring(s.role or "?"),tostring(s.variant or "?"),
                if known then string.format("%.0f",value) else "?",flag(cop)))
        end
        track(t,u,s)
        if #r.units>10 and not t.follow and quiet(s) and (s.los or (s.advance and s.d<=10)) and s.combat==false then
            t.follow,t.untilTime=u,r.now+5
        end
    else
        t.tracks[u]=nil
        t.skipped+=1
    end
    if t.samples+t.skipped>=4800 then Trace.stop(r,"limit") end
end

function Trace.tick(r)
    if not r.trace or r.cleaning then return end
    -- Never abort the editor tick or issue recovery tasks on sensor failure.
    if not pcall(sample,r,r.trace) then Trace.stop(r,"fault") end
end

return Trace
