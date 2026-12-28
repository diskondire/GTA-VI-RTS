-- Shared field helpers in combat_field.luau.
for _,case in {{0,5},{30,35},{58,60},{60,60},{90,90},{-1},{101},{35,nil,"fault"},{35,nil,"ignore"},{35,39,-1},{35,nil,-2},{35,nil,1},{59,nil,-1},{45,50}} do
    fake.baseAccuracy=case[1]
    fake.accuracyFault=case[3]=="fault"
    fake.ignoreAccuracy=case[3]=="ignore"
    fake.accuracyDelta=if type(case[3])=="number" then case[3] else nil
    local u,v,a,b=field(2,1)
    place(u,0) place(v,35)
    B.target(r,{u},v)
    step(80)
    for _,p in {u,v} do
        check("accuracy readback",p.accuracy,case[2])
        local writes=if case[3]=="ignore" or fake.accuracyDelta or (case[2] and case[2]>case[1]) then 1 else 0
        check("accuracy writes",actor(p.handle).accuracyWrites or 0,writes)
    end
    clear()
end
fake.baseAccuracy,fake.accuracyFault,fake.ignoreAccuracy=nil,nil,nil
print("PASS accuracy boost is bounded, preserves higher defaults and requires readback on both sides")

for _,range in {42,50,65} do
    local u,v,a,b=field(2,1)
    r.tuning=table.clone(require("rts_infantry").defaults)
    assert(r.tuning.extra==0)
    r.tuning.extra=8
    u.contact=range
    place(u,0) place(v,range+9)
    O.replace(v,"Stop")
    issue(u,80,"Attack Move")
    step(9)
    assert(not u.target and u.move)
    place(v,range+7) b.hidden=true
    step(9)
    assert(not u.target and u.move)
    b.hidden=nil
    step(9)
    assert(u.target==v and u.advance and not u.move)
    assert(B.stop(r)==1)
    step(9)
    assert(not u.target and not u.advance)
    clear()
end
print("PASS Attack Move looks eight metres farther with LOS and Stop checks")

do
    local I=require("rts_infantry")
    local u,v,a,b=field(6,3)
    place(u,0) place(v,48)
    for i=2,6 do
        if i>2 then place(r.units[i],95+i) end
        O.replace(r.units[i],"Stop")
    end
    local cfg=table.clone(I.defaults)
    cfg.bonus=100 assert(not I.apply(r,cfg))
    cfg.bonus=15 cfg.extra=0 cfg.scan=200
    assert(I.apply(r,cfg) and not I.apply(r,cfg))
    cfg.extra=10
    local foreign=r.units[3]
    local saved=foreign.id
    foreign.id=1000
    I.tuneTick(r)
    assert(u.accuracy==45 and v.accuracy==45 and r.tuneJob and r.tuning.extra==0)
    I.tuneTick(r) I.tuneTick(r) I.tuneTick(r)
    foreign.id=saved
    assert(foreign.accuracy==35 and not r.tuneJob and r.tuneReport:find("5/6",1,true))
    issue(u,80,"Attack Move")
    step(9) assert(not u.target and u.move)
    local savedOrder=u.order
    local writes=a.accuracyWrites
    assert(I.apply(r,cfg))
    step(10)
    assert(u.order==savedOrder and u.target==v and a.accuracyWrites==writes)
    assert(I.apply(r,I.defaults))
    step(6)
    assert(u.accuracy==35 and u.target==v and u.order==savedOrder)
    assert(I.apply(r,cfg))
    clear()
    assert(not r.tuneJob and not I.apply({cleaning=true},cfg))
end
print("PASS live tuning is bounded, rejects stale identities and preserves Attack Move through changes and reset")

for _,case in {"injury","dying","stumble","transient","immune","standing","fire","disabled","full","high","entering","nohit"} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,32)
    O.replace(v,"Stop")
    B.target(r,{u},v)
    step(5)
    if case=="disabled" then
        r.tuning=table.clone(require("rts_infantry").defaults)
        r.tuning.lethal=false
    end
    a.hp=if case=="full" then 150 elseif case=="high" then 120 else 67
    if case=="nohit" then u.hp=a.hp end
    a.wounded=case~="stumble" and case~="dying"
    a.down=case~="dying"
    a.fatal,a.dying=case=="dying",case=="dying"
    a.upright,a.firing,a.immune=case=="standing",case=="fire",case=="immune"
    a.entering=case=="entering"
    step(3)
    assert(not a.lethalCalls)
    if case=="transient" then a.wounded,a.down=false,false end
    step(24)
    local finish=case=="dying" or case=="injury"
    check("lethal down "..case,a.lethalCalls or 0,if finish or case=="immune" then 1 else 0)
    assert((u.dead==true)==finish)
    a.entering=false
    clear()
end
print("PASS lethal downs require corroboration, damage and on-foot control, never infer death from a rejected request")

-- The last two Red survivors had already fired in another wave. Move
-- through the real order path before the explicit long-range assignment.
for _,hz in {10,30,60} do
    local u,v,a,b=field(if hz==30 then 16 else 7,2)
    local officer,backup=r.units[3],r.units[4]
    local c=actor(officer.handle)
    place(u,-185) place(v,20) place(officer,23) place(backup,-181)
    for i=5,#r.units do place(r.units[i],-195) end
    for _,p in r.units do O.replace(p,"Stop") p.selected=p.side==2 end
    v.role,officer.role,u.role=3,2,6
    b.upright,c.upright=true,true
    step(hz,1/hz)
    assert(B.stop(r)==2)
    issue(v,16,"Move") issue(officer,19,"Move")
    place(v,16) place(officer,19)
    step(hz,1/hz)
    B.target(r,{v,officer},u)
    b.observed,c.observed=u.handle,u.handle
    v.shot,v.spent,officer.shot,officer.spent=true,true,true,true
    a.hidden=true
    step(hz*3,1/hz)
    assert(v.manual and officer.manual and v.target==u and officer.target==u)
    -- A threat advancing into view must be verified before breaking focus.
    place(backup,-60) step(hz,1/hz)
    assert(v.manual and officer.manual)
    place(backup,-10) b.hp-=10
    step(hz*3,1/hz)
    check("stale manual after approach "..hz,v.target==backup and not v.manual and not v.order,true)
    assert(officer.target==backup and not officer.manual and not officer.order)
    assert(not v.fire.spent and not v.fire.fired and not officer.fire.spent)
    local logStart=#logs
    b.ammo-=1 c.firing=true
    step(hz,1/hz)
    local function count(text)
        local n=0
        for i=logStart+1,#logs do if logs[i]:find(text,1,true) then n+=1 end end
        return n
    end
    assert(count("Ammo #2 side 2")==1 and count("Firing #3 side 2")==1,"prior wave hid evidence")
    assert(B.stop(r)==2)
    c.firing=false
    step(hz*2,1/hz)
    assert(not officer.target and not v.target)
    clear()
end
print("PASS returning Red pair recovers from a hidden explicit focus after Stop and Move at 10/30/60 Hz")


-- Verify the full controller, including the ordinary backoff after recovery.
for _,case in {"blind","sighted","law","firing","ammo","reload","fall","wounded","entering","vehicle",
    "not-foot","turn","wrong","gone","fault","dead","stop","move","neutral","now-safe","dying","rising"} do
    local u,v,a,b=field(3,2)
    local other=r.units[3]
    local c=actor(other.handle)
    place(u,0) place(v,32) place(other,12)
    O.replace(v,"Stop") O.replace(other,"Stop")
    a.upright,a.observed=true,v.handle
    B.target(r,{u},v)
    b.hidden=case~="sighted"
    if case=="law" then u.role,other.role,a.nativeAlly,c.nativeAlly=2,3,true,true
    elseif case=="firing" then a.firing=true
    elseif case=="reload" then a.reloading=true
    elseif case=="fall" then a.ragdoll=true
    elseif case=="wounded" then a.wounded=true
    elseif case=="entering" then a.entering=true
    elseif case=="vehicle" then a.inside=string.rep("V",16)
    elseif case=="not-foot" then a.upright=false
    elseif case=="wrong" then a.observed=other.handle
    elseif case=="gone" then a.observed=nil
    elseif case=="fault" then a.targetFault=true
    elseif case=="dead" then c.hp=0
    elseif case=="dying" then a.dying=true a.hp=99
    elseif case=="rising" then a.down=true
    elseif case=="neutral" then assert(F.set(r,1,2,3)) r.policyChanged=true end
    local tasks=fake.attacks
    for i=1,45 do
        if i==12 then
            if case=="stop" then assert(B.stop(r)==1)
            elseif case=="move" then issue(u,16,"Move")
            elseif case=="now-safe" then b.hidden=false end
        end
        if case=="ammo" and i%3==0 then a.ammo-=1 end
        if case=="turn" then a.y+=0.28 end
        step(1)
    end
    if case=="blind" or case=="gone" then assert(u.target==other and not u.manual and fake.attacks==tasks+1)
    elseif case=="move" or case=="stop" or case=="neutral" then assert(not u.target,case)
    else assert(u.target==v and u.manual and fake.attacks==tasks,case) end
    a.entering,a.inside,a.targetFault=false,nil,nil
    clear()
end
print("PASS FF manual focus survives cover gaps, movement, uncertain reads, injury, protected peers and active fire")

for _,case in {"drop","recover","moving","miss","burst","hit","late","refresh","empty","cooldown"} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,36)
    a.upright,a.observed=true,v.handle
    O.replace(v,"Stop")
    B.target(r,{u},v)
    local f=u.fire
    if case=="drop" or case=="recover" or case=="late" or case=="cooldown" then a.order="dropped" end
    if case=="miss" then a.observed=nil end
    if case=="empty" then a.ammo=0 end
    if case=="hit" then a.hp=126 end
    local n=if case=="drop" or case=="recover" then 21 elseif case=="hit" then 28 else 64
    for i=1,n do
        if case=="recover" and i==9 then a.order="attack" end
        if case=="moving" then a.x+=0.2 end
        if case=="burst" then a.firing=i%3==0 end
        if case=="late" then b.hidden=i<20 end
        if case=="cooldown" then a.order="dropped" end
        step(1)
    end
    assert(f==u.fire and u.manual and u.target==v,case)
    local expect=case=="drop" or case=="hit" or case=="refresh" or case=="cooldown" or case=="late"
    if case=="late" then assert(f.recovered and f.recovered-f.start>=2.45) end
    check("response "..case,f.recovered~=nil,expect)
    if expect then
        assert(not u.shot and not f.spent and not f.fired,case)
        assert(u.retries<=2,case)
    end
    clear()
end
print("PASS response probe respects burst, ammunition, approach, observation and retry limits")

-- #144 had already fired and lost native combat with clear sight.
-- Confirm one recovery after a burst, with no new order or ammo grant.
for _,hz in {10,30,60} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,203) O.replace(v,"Stop")
    u.contact=require("rts_loadout").guns[2].contact -- PD-90 at 47 m, outside the K17 band.
    a.upright,a.observed=true,v.handle
    B.target(r,{u},v)
    local f=u.fire
    b.hidden=true
    step(2*hz,1/hz)
    for i=1,12 do place(v,203-i*13) step(hz,1/hz) end
    b.hidden=false a.ammo-=18
    step(hz,1/hz)
    assert(f.spent and f.activity and f==u.fire)
    -- Isolate the early response path from the routine backoff review.
    u.checkCombat=r.now+6
    a.order="dropped" a.hp=104
    local dropped=r.now
    step(math.ceil(2.45*hz),1/hz)
    print("INFO #144 "..hz.."Hz recovery after "..tostring(f.issued-dropped).."s")
    assert(f==u.fire and u.manual and f.recovered and f.recovered>dropped and f.issued>dropped and f.issued-dropped<=2.45 and a.order=="attack")
    check("same target after loss",a.target,v.handle)
    local tasks=fake.attacks
    a.firing=true
    step(3*hz,1/hz)
    assert(fake.attacks==tasks and f.fired and f.activity>f.issued)
    clear()
end
print("PASS response probe recovers clear-sight loss after earlier shooting and HP loss without interrupting renewed fire")

for _,hz in {10,30,60} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,29)
    a.upright,a.observed=true,v.handle
    O.replace(v,"Stop")
    issue(u,65,"Attack Move")
    for _=1,hz do step(1,1/hz) if u.fire then break end end
    local f=assert(u.fire)
    a.order="dropped"
    local start=r.now
    step(2*hz,1/hz)
    assert(f.recovered and f.recovered-start<=2 and u.advance and a.order=="attack")
    assert(not f.fired and not f.spent)
    clear()
end
print("PASS visible dropped initial Attack Move task recovers within 2 s at 10/30/60 Hz without assuming a shot")

-- Casualties are still tracked until Field clear. The last two must
-- get the same response checks as a small battle, including after a burst.
for _,hz in {10,30,60} do
    local u,v,a,b=field(18,9)
    place(u,0) place(v,21)
    for i=2,#r.units do
        local p=r.units[i]
        O.replace(p,"Stop")
        if i>2 then actor(p.handle).hp=0 end
    end
    a.upright,a.observed=true,v.handle
    step(2*hz,1/hz)
    assert(r.liveCount==2 and #r.units==18 and u.target==v and not u.manual)
    local f=u.fire
    a.ammo-=7
    step(hz,1/hz)
    assert(f.activity and f.spent)
    u.checkCombat=r.now+12
    local tasks=fake.attacks
    step(hz*7,1/hz)
    assert(f.recovered and f.recovered-f.activity>=5 and fake.attacks==tasks+1)
    a.firing=true
    step(hz*4,1/hz)
    assert(fake.attacks==tasks+1 and f.fired)
    clear()
end
print("PASS post-casualty clear automatic contact gets one bounded response at 10/30/60 Hz")

-- Recreate the stable, blind intervals after the first burst in trace 40.
-- Observe actual native walk requests and their retirement, not just flags.
for _,case in {"sight","arrive","block","timeout","stop","move","repeat","replace","dying","dead","neutral","vehicle-read",
    "blind auto","dropped","fault","foreign","firing","reload","fall","moving","rise","entering","injured",
    "ammo","close","far","step","collision","ped","car","snap","snap-height","snap-missing","snap-safe",
    "nav","slope","water","no-ground","alternative"} do
    local u,v,a,b=field(3,2)
    local third=r.units[3]
    local c=actor(third.handle)
    place(u,0) place(v,if case=="close" then 6 elseif case=="far" then 38 else 21) place(third,30)
    O.replace(v,"Stop") O.replace(third,"Stop")
    a.upright,a.observed=true,v.handle
    B.target(r,{u},v)
    if case=="blind auto" then O.clear(u) u.manual=nil end
    local f=u.fire
    a.ammo-=20
    c.hidden=true
    step(6)
    assert(f.spent and f.activity)
    b.hidden=true
    local moves=fake.moves
    if case=="fault" then a.targetFault=true
    elseif case=="foreign" then a.observed=third.handle
    elseif case=="dropped" then a.observed=nil
    elseif case=="firing" then a.firing=true
    elseif case=="reload" then a.reloading=true
    elseif case=="fall" then a.ragdoll=true
    elseif case=="rise" then a.down=true
    elseif case=="entering" then a.entering=true
    elseif case=="injured" then a.wounded=true
    elseif case=="step" then fake.elevation=function(x) return if x==0 then 5 else 6.2 end
    elseif case=="arrive" then fake.ground=4 -- actor origin at 5, pavement at 4
    elseif case=="ped" then fake.occupied=1
    elseif case=="car" then fake.occupied=2
    elseif case=="snap" then fake.snap=1.9
    elseif case=="snap-height" or case=="snap-missing" or case=="snap-safe" then
        -- The proposal at x=0.6 is safe. The returned path at x=1.8 is
        -- within the 1.5 m snap radius but can be on different ground.
        fake.snap=1.2
        fake.elevation=function(x)
            if x<=1 or case=="snap-safe" then return 5 end
            return if case=="snap-height" then -3 else nil
        end
    elseif case=="nav" then fake.noMesh=true
    elseif case=="slope" then fake.nz=0.4
    elseif case=="no-ground" then fake.ground=nil
    elseif case=="collision" then fake.loaded=false
    elseif case=="water" then world.water=6
    elseif case=="alternative" then c.hidden=false end
    for i=1,155 do
        if case=="dropped" then a.order="dropped" end
        if case=="ammo" and i%4==0 then a.ammo-=1 end
        if case=="moving" then a.y+=0.21 end
        step(1)
        if f.approach and f.approach.lateral then break end
    end
    fake.elevation,fake.occupied,fake.snap,fake.noMesh,fake.nz,fake.ground,fake.loaded,world.water=nil,nil,nil,nil,nil,5,true,nil
    a.targetFault,a.entering=false,false
    local eligible=table.find({"sight","arrive","block","timeout","stop","move","repeat","replace","dying","dead","neutral",
        "blind auto","dropped","snap-safe","vehicle-read"},case)
    if not eligible then
        if case=="nav" or case=="snap" or case=="snap-height" or case=="snap-missing" then
            assert(f.triedAngle and not f.approach,"expected a rejected footpath "..case)
        end
        check("no step "..case,fake.moves,moves)
        if case=="alternative" then assert(u.target==third) end
    else
        assert(f.approach and f.approach.lateral and a.order=="move" and fake.moves==moves+1,case)
        assert(u.target==v and math.abs(a.goal.y-20)>3)
        if case=="snap-safe" then assert(math.abs(a.goal.x-1.8)<0.01)
        else assert(a.goal.x<1) end
        local started=r.now
        if case=="stop" then assert(B.stop(r)==1)
        elseif case=="move" then issue(u,-18,"Move")
        elseif case=="repeat" then B.target(r,{u},v) assert(a.order=="attack")
        elseif case=="replace" then B.target(r,{u},third)
        elseif case=="neutral" then assert(F.set(r,1,2,3)) r.policyChanged=true
        elseif case=="dying" or case=="dead" then
            c.dying,c.hp,third.outSince=true,90,r.now
            b.dying,b.hp,v.outSince=true,if case=="dying" then 89 else 0,r.now
        elseif case=="block" then fake.route=2
        elseif case=="vehicle-read" then
            -- IS_PED_ON_FOOT and IS_PED_IN_ANY_VEHICLE disagree with the
            -- vehicle handle. Restored sight alone cannot release the walk.
            local attacks=fake.attacks
            a.inside,b.hidden=string.rep("V",16),false
            step(12)
            assert(fake.attacks==attacks and a.order=="move" and f.approach,"vehicle read during sidestep")
            a.inside=nil
        elseif case=="sight" then b.hidden=false
        elseif case=="arrive" then assert(a.goal.z==4) a.x,a.y=a.goal.x,a.goal.y end
        step(if case=="sight" or case=="arrive" then 6 elseif case=="block" then 16 else 37)
        fake.route=nil
        if case=="move" then assert(a.order=="move" and a.goal.x<0 and not u.target)
        elseif case=="stop" or case=="dying" or case=="dead" or case=="neutral" then
            assert(a.order~="move" and not u.target,case)
        elseif case=="replace" then assert(u.target==third and a.target==third.handle)
        else
            assert(f==u.fire and not f.approach and f.issued>=started and a.order=="attack",case)
            assert(u.target==v and a.target==v.handle)
            b.hidden=true
            step(130)
            assert(fake.moves==moves+1,"repeated step "..case)
        end
    end
    clear()
end
print("PASS blind stationary attack changes angle once, verifies ground, interrupts and retires the native walk")

-- The walk may overlap a native burst. A matched observed shot must open
-- Return fire even if the shooter is still being watched for arrival.
for _,case in {"matched","foreign","ammo"} do
    local T=require("rts_tactics")
    local u,v,a,b=field(2,1)
    place(u,0) place(v,21)
    v.selected=true
    assert(T.cycle(r,{v})=="Hold fire" and T.cycle(r,{v})=="Return fire")
    v.selected=false
    a.upright,a.observed=true,v.handle
    B.target(r,{u},v)
    local f=u.fire
    a.ammo-=20
    step(6)
    assert(f.spent and not next(v.defense))
    b.hidden=true
    for _=1,155 do
        step(1)
        if f.approach and f.approach.lateral then break end
    end
    assert(f.approach and f.approach.lateral and a.order=="move")
    if case=="ammo" then a.ammo-=1
    else
        if case=="foreign" then a.observed=string.rep("X",16) end
        a.firing=true
    end
    step(12)
    assert(f.approach and f.approach.lateral,"test burst must overlap the walk")
    if case=="matched" then assert(f.fired and T.allowed(r,v,u) and v.target==u)
    else assert(not next(v.defense) and not v.target,case) end
    a.firing=false
    clear()
end
print("PASS Return fire observes a matched shot during a sidestep and ignores unmatched shots and ammo alone")

-- Saturate the response scheduler. Every officer sees a verified backup
-- after the original long pursuit, even with a low-frequency field tick.
for _,hz in {10,30,60} do
    local u,v,a,b=field(34,17)
    place(u,190) a.hidden=true
    local squad={}
    for _,p in r.units do
        if p.side==2 then
            place(p,0) table.insert(squad,p)
            local ped=actor(p.handle)
            ped.upright,ped.observed=true,u.handle
        else
            O.replace(p,"Stop")
            place(p,190)
        end
    end
    B.target(r,squad,u)
    step(hz*2,1/hz)
    for _,p in squad do assert(p.target==u and p.manual) end
    local alt=r.units[19]
    place(alt,24)
    step(hz*6,1/hz)
    for _,p in squad do
        assert(p.target==alt and not p.manual,"starved #"..p.id.." at "..hz)
    end
    clear()
end
print("PASS FF manual response scheduling reaches 17/17 hidden assignments in 34-actor replay at 10/30/60 Hz")

-- At a late visible contact both soldiers can coast past, face away
-- and lose sight while each still reports combat with the assigned peer.
-- Only the original opening gets time to turn. Do not simulate a shot.
for _,hz in {10,30,60} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,4)
    issue(u,30,"Attack Move") issue(u,40,"Move",true)
    issue(v,-18,"Attack Move")
    for _=1,math.ceil(hz*1.5) do
        step(1,1/hz)
        if u.target==v and v.target==u then break end
    end
    assert(u.target==v and v.target==u and u.advance and v.advance,"initial contacts at "..hz)
    local first,second,attacks,moves=u.fire,v.fire,fake.attacks,fake.moves
    a.observed,b.observed=v.handle,u.handle
    a.fx,a.fy,b.fx,b.fy=1,0,-1,0
    place(u,5) place(v,0)
    a.hidden,b.hidden=true,true
    step(math.ceil(hz*2.1),1/hz)
    check("turn window "..hz,u.fire==first and v.fire==second and not u.move and not v.move,true)
    check("turn task writes "..hz,fake.moves+fake.attacks,moves+attacks)
    assert(#u.order.legs==2)
    a.fx,b.fx=-1,1
    a.hidden,b.hidden=false,false
    step(math.ceil(hz*1.5),1/hz)
    assert(u.target==v and v.target==u and fake.attacks==attacks)
    b.hp=0
    step(hz,1/hz)
    assert(u.move and u.move.point.x==30 and u.advance)
    a.x=30
    step(hz,1/hz)
    assert(u.move and u.move.point.x==40)
    clear()
end
print("PASS a verified close Attack Move turn can recover without new tasks or losing its queue at 10, 30 and 60 Hz")

for _,case in {"expiry","cancel","replace","neutral","death","fault","unknown","wrong","dropped","forward",
    "invalid","far","high","patrol","other","redraw","cycle","reissue","new-leg","old-shot","far-start"} do
    local u,v,a,b=field(if case=="other" then 3 else 2,if case=="other" then 2 else 1)
    local alt=r.units[3]
    place(u,0) place(v,if case=="far-start" then 12 else 4)
    if alt then place(alt,14) actor(alt.handle).hidden=true end
    issue(u,30,if case=="patrol" then "Patrol" else "Attack Move")
    for _=1,14 do step(1) if u.target==v then break end end
    assert(u.target==v and u.advance,case)
    local f=u.fire
    a.observed,a.fx,a.fy=v.handle,-1,0
    b.hidden=true
    if case=="expiry" or case=="cancel" or case=="replace" or case=="cycle" or case=="neutral" or case=="death" then
        step(22)
        assert(u.target==v and not u.move and u.fire==f,case)
        if case=="cancel" then assert(B.stop(r)==1)
        elseif case=="replace" then issue(u,45,"Move")
        elseif case=="cycle" then assert(require("rts_tactics").cycle(r,{u}))
        elseif case=="neutral" then assert(F.set(r,1,2,3)) r.policyChanged=true
        elseif case=="death" then b.hp=0 end
    elseif case=="fault" then a.targetFault=true
    elseif case=="unknown" then a.observed=nil
    elseif case=="wrong" then a.observed=u.handle
    elseif case=="dropped" then a.order=nil
    elseif case=="forward" then a.fx=1
    elseif case=="invalid" then a.fx=0
    elseif case=="far" then place(v,12)
    elseif case=="high" then b.z=8.5
    elseif case=="other" then actor(alt.handle).hidden=false
    elseif case=="redraw" then a.gun=0
    elseif case=="reissue" then f.issued=f.start+0.1
    elseif case=="new-leg" then u.advance=table.clone(u.advance)
    elseif case=="old-shot" then f.fired=true
    elseif case=="far-start" then place(v,4) end
    step(if case=="expiry" then 21 elseif case=="cancel" or case=="replace" or case=="neutral"
        or case=="cycle" or case=="death" then 8 else 24)
    if case=="cancel" then assert(not u.target and u.order.kind=="Stop" and not u.move)
    elseif case=="replace" then assert(not u.target and u.move.point.x==45 and not u.advance)
    elseif case=="other" then assert(u.target==alt and u.advance)
    elseif case=="cycle" then assert(u.discipline=="holdfire" and not u.target)
    elseif case=="neutral" or case=="death" then assert(not u.target)
    else assert(not u.target and u.move and u.move.point.x==30,case) end
    clear()
end
print("PASS the opening turn expires and yields to evidence changes, replacements, other contacts and safety gates")

do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,4)
    assert(F.set(r,1,2,3)) r.policyChanged=true
    issue(u,30,"Attack Move") issue(v,-18,"Attack Move")
    step(7)
    assert(not r.fighting and u.move and v.move and not u.target and not v.target)
    u.advance.next,v.advance.next=r.now+0.4,r.now+0.4
    assert(F.set(r,1,2,5)) r.policyChanged=true
    step(1,0.02)
    assert(r.fighting and u.advance.next<=r.now and v.advance.next<=r.now,"new hostility scan")
    step(7,0.02)
    assert(u.target==v and v.target==u)
    clear()
    print("PASS late hostility discards stale travel scan timers without bypassing the observation budget")
end

do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,4)
    issue(u,30,"Attack Move")
    for _=1,12 do step(1) if u.target==v then break end end
    assert(u.target==v)
    a.observed,a.fx,a.fy,b.hidden=v.handle,-1,0,true
    local f,attacks=u.fire,fake.attacks
    step(22)
    assert(u.target==v and not u.move)
    -- A positive facing dot can lead the actual sightline by one scan.
    a.fx,a.fy=0.36,0.93
    step(6)
    assert(u.target==v and not u.move and u.fire==f and fake.attacks==attacks,"mid-turn sight lag")
    a.observed=nil
    step(6)
    assert(u.move and not u.target)
    clear()
    print("PASS the original close combat task survives a mid-turn sight lag but yields on losing its verified peer")
end

-- A runner opened within 4 m, but crossed the original 10 m boundary
-- before the defender completed the turn. Retention cannot start at range.
for _,case in {"regain","expire","outside","mismatch","stop"} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,3.5)
    issue(u,30,"Attack Move")
    for _=1,12 do step(1) if u.target==v then break end end
    a.observed,a.fx,a.fy,b.hidden=v.handle,-1,0,true
    local f,attacks=u.fire,fake.attacks
    place(v,7.9)
    step(22)
    assert(u.target==v and f.turning and not u.move)
    place(v,if case=="outside" then 20.2 else 12.5)
    if case=="mismatch" then a.observed=nil end
    if case=="stop" then assert(B.stop(r)==1) end
    a.fx,a.fy=0.65,0.76
    step(6)
    if case=="regain" or case=="expire" then
        assert(u.target==v and u.fire==f and not u.move,"turn retention "..case)
        if case=="regain" then b.hidden=false end
        step(14)
        if case=="regain" then assert(u.target==v and u.fire==f and not u.move)
        else assert(not u.target and u.move and u.move.point.x==30) end
    elseif case=="stop" then assert(u.order.kind=="Stop" and not u.move and not u.target)
    else assert(not u.target and u.move and u.move.point.x==30,case) end
    assert(fake.attacks==attacks)
    clear()
end
print("PASS only a confirmed close turn may retain a running peer for the original bounded interval")

-- Three occluded contacts on each side outrank the front soldier.
-- Only supply forward progress while the real controller requests a walk.
for _,hz in {10,30,60} do
    local u,v,a,b=field(8,4)
    place(u,0) place(v,12,26)
    for i=3,8 do
        local p=r.units[i]
        actor(p.handle).hidden=true
        O.replace(p,"Stop")
        place(p,6,(if i<=5 then 19 else 25)+i%3)
    end
    issue(u,30,"Attack Move")
    issue(v,-18,"Attack Move")
    local at
    for i=1,3*hz do
        if u.move then a.x+=4/hz end
        if v.move then b.x-=4/hz end
        step(1,1/hz)
        if u.target==v and v.target==u then at=at or i/hz end
    end
    check("bilateral visible fourth "..hz.."Hz",at~=nil and at<=1.5,true)
    check("walk-past "..hz.."Hz",a.x>b.x,false)
    check("both routes retained",u.advance~=nil and v.advance~=nil,true)
    assert(a.sightChecks<=27 and b.sightChecks<=27)
    clear()
end
print("PASS opposing Attack Move routes interrupt before a crossing despite three hidden candidates at 10, 30 and 60 Hz")

for _,kind in {"Hold","Attack Move"} do
    local u,_,a=field(11,10)
    place(u,0)
    for i=2,11 do
        local p=r.units[i]
        place(p,i*2)
        actor(p.handle).hidden=i<11
        O.replace(p,"Stop")
    end
    if kind=="Hold" then assert(B.hold(r)==1) else issue(u,40,kind) end
    local peak=0
    for i=1,90 do
        local old=a.sightChecks or 0
        step(1)
        peak=math.max(peak,(a.sightChecks or 0)-old)
    end
    check(kind.." tenth visible candidate",u.target==r.units[11],true)
    assert(peak<=3 and (kind~="Hold" or not u.move))
    clear()
end
print("PASS later visible candidates rotate through bounded three-LOS scans for Hold and Attack Move")

for _,kind in {"Attack Move","Patrol","Move"} do
    local u,v,a,b=field(2,1)
    step(5)
    a.firing=true
    step(4)
    local fire,moves,attacks=u.fire,fake.moves,fake.attacks
    assert(fire and fire.fired)
    issue(u,32,kind)
    if kind=="Move" then
        assert(u.move and not u.advance and not u.fire)
    else
        issue(u,42,"Move",true)
        step(7)
        check(kind.." walking interruptions",fake.moves-moves,0)
        check(kind.." reissues",fake.attacks-attacks,0)
        check(kind.." continuous fire record",u.fire==fire,true)
        assert(u.advance and #u.order.legs==2 and u.target==v)
        a.firing=false b.hp=0 step(9)
        assert(u.move and u.move.point.x==32 and u.advance and not u.target)
        a.x,a.y=32,20 step(13)
        assert(u.move and u.move.point.x==42)
    end
    clear()
end
print("PASS a fresh attacking route retains an active firefight and both queued destinations while ordinary Move cancels")

for _,n in {2,11} do
    for _,event in {"shot","ammo","reload","ragdoll","idle"} do
        local u,v,a,b=field(n,1)
        issue(u,35,"Attack Move")
        step(10)
        assert(u.target==v and u.advance and not u.move)
        local fire=u.fire
        b.hidden=true
        for i=1,26 do
            if event=="shot" then a.firing=true
            elseif event=="ammo" and i%3==1 then a.ammo-=1
            elseif event=="reload" then a.reloading=true
            elseif event=="ragdoll" then a.ragdoll=true end
            step(1)
        end
        check("lost LOS "..n.." "..event,u.target==v and u.fire==fire,event~="idle")
        a.firing,a.reloading,a.ragdoll=nil,nil,nil
        step(24)
        assert(u.move and u.move.point.x==35 and not u.target and u.advance)
        clear()
    end
end
print("PASS fresh shooting, reserve loss, reload and ragdoll protect a contact, idle occlusion resumes in small and dense fields")

do
    local u,v,a,b=field(3,2)
    local alt=r.units[3]
    place(u,0) place(v,5) place(alt,10)
    issue(u,32,"Attack Move")
    step(8)
    assert(u.target==v)
    a.firing,b.hidden=true,true
    step(26)
    check("mid-burst retarget",u.target==v,true)
    a.firing=false
    step(18)
    assert(u.target==alt and u.advance)
    B.target(r,{u},v)
    assert(u.manual and not u.advance and u.target==v)
    clear()
    print("PASS brief occlusion cannot switch a firing soldier to a second opponent, explicit targeting still wins")
end

do
    local u,v,a=field(2,1)
    u.holstered=true
    fake.noDraw=true
    a.ammo=41
    issue(u,40,"Attack Move")
    step(9)
    assert(u.holstered and not u.target)
    fake.noDraw=nil
    step(24)
    check("confirmed draw during attack move",not u.holstered and u.target==v,true)
    assert(a.ammo==41)
    clear()
    print("PASS stale holster flag clears only on confirmed draw during advance without awarding ammunition")
end

do
    local u,v,a,b=field(2,1)
    local gun=require("rts_loadout").guns[3]
    u.weapon,u.gun,u.contact=gun.hash,3,gun.contact
    a.gun,a.ammo,a.refuseRange=gun.hash,gun.ammo,true
    place(u,0) place(v,50)
    step(4)
    assert(not u.fireRange and u.target==v and not u.fire.steps)
    a.refuseRange=nil
    for i=1,90 do a.order="dropped" step(1) end
    check("verified range after transient failure",u.fireRange,75)
    assert(a.ammo==gun.ammo and not u.move)
    clear()
    print("PASS failed rifle distance readback can recover on a later native combat task without a new approach")
end

for _,pair in {{2,3},{13,14},{15,16}} do
    local u,v,a,b=field(2,1)
    u.role,v.role=pair[1],pair[2]
    a.upright,b.upright=true,true
    step(6)
    assert(u.target==v)
    a.nativeAlly,b.nativeAlly=true,true
    a.reloading=true
    a.order="dropped"
    step(30)
    assert(u.target==v and u.fire.last and not u.fire.spent)
    a.reloading=nil
    step(38)
    check("law conflict after reload",not u.target and a.order=="hold",true)
    clear()
end
print("PASS reload cannot exempt a dropped Police/SWAT, traffic/beach or airport/tactical pair from the existing guard")

do
    local u,v,a=field(2,1)
    step(4)
    B.target(r,{u},v)
    step(11)
    local tasks=fake.attacks
    B.target(r,{u},v)
    assert(tasks==fake.attacks)
    a.order="dropped"
    a.reloading=true
    B.target(r,{u},v)
    assert(tasks==fake.attacks)
    a.reloading=false
    step(11)
    B.target(r,{u},v)
    check("explicit re-focus of dropped task",fake.attacks-tasks,1)
    a.order="dropped"
    for _=1,8 do B.target(r,{u},v) end
    check("bounded repeated clicks",fake.attacks-tasks,1)
    assert(u.manual and u.target==v)
    clear()
    print("PASS explicit re-focus recovers a dropped manual task without interrupting reload or spamming attacks")
end
-- At short range a dropped combat task can outlive the entire encounter.
-- Report when it was reissued, without treating the mock response as a shot.
for _,hz in {10,30,60} do
    local u,v,a=field(2,1)
    place(u,0) place(v,6)
    a.fx,a.fy=1,0
    local Trace=require("rts_telemetry")
    Trace.toggle(r)
    local from=#logs
    issue(u,28,"Attack Move")
    local dt=1/hz
    for _=1,hz do step(1,dt) if u.target==v then break end end
    local fire=assert(u.fire)
    a.order="dropped"
    step(4*hz,dt)
    local inactive=0
    for i=from+1,#logs do
        if logs[i]:find("incident ",1,true) and logs[i]:find(" id=1 ",1,true) and logs[i]:find("kind=inactive",1,true) then inactive+=1 end
    end
    local delay=fire.issued-fire.start
    print(string.format("INFO close %dHz confirmed inactive -> repeat task %.2fs, inactivity flags %d",hz,delay,inactive))
    check("close drop recovery "..hz,delay>=1 and delay<=1.8 and inactive==0,true)
    assert(u.fire==fire and not u.shot and not fire.spent and not fire.fired and u.retries==1)
    clear()
end
print("PASS FF sustained visible close-range drops get one bounded reissue and no fabricated shooting")

for _,case in {"transient","blocked","reload","firing","ragdoll","ammo","far","neutral","cancel","death","vehicle"} do
    local u,v,a,b=field(2,1)
    place(u,0) place(v,if case=="far" then 24 else 6)
    issue(u,30,"Attack Move")
    step(6)
    assert(u.target==v and u.advance)
    local fire=u.fire
    a.order="dropped"
    step(4)
    if case=="transient" then a.order="attack"
    elseif case=="blocked" then b.hidden=true
    elseif case=="reload" then a.reloading=true
    elseif case=="firing" then a.firing=true
    elseif case=="ragdoll" then a.ragdoll=true
    elseif case=="ammo" then a.ammo-=1
    elseif case=="neutral" then assert(F.set(r,1,2,3)) r.policyChanged=true
    elseif case=="cancel" then assert(B.stop(r)==1)
    elseif case=="death" then b.hp=0
    elseif case=="vehicle" then v.vehicleWait=r.now b.seated=true end
    step(13)
    assert(fire.issued==fire.start,case)
    if case=="cancel" then assert(u.order.kind=="Stop" and not u.target and not u.move) end
    if case=="vehicle" then b.seated=false v.vehicleWait=nil end
    clear()
end
print("PASS FF temporary drops, active shots, recent ammo, reload, cover, distant, cancelled and ineligible contacts are protected")

do
    local u,v,a=field(2,1)
    place(u,0) place(v,6)
    issue(u,30,"Attack Move")
    step(5)
    local fire=assert(u.fire)
    for _=1,150 do a.order="dropped" step(1) end
    assert(u.fire==fire and u.retries<=4 and not fire.approach and not u.shot)
    clear()
    print("PASS FF persistently refused contact backs off without new walks or per-frame attacks")
end
-- A stuck, distant contact can mask a much nearer opponent. A valid
-- active task still needs aim time. Never steal a manual target or burst.
for _,case in {"dry","dropped","ammo","firing","reload","manual","hidden","peer","neutral","law"} do
    local u,v,a,b=field(3,2)
    local near=r.units[3]
    local c=actor(near.handle)
    place(u,0) place(v,28) place(near,60)
    O.replace(v,"Stop") O.replace(near,"Stop")
    issue(u,35,"Attack Move")
    step(10)
    assert(u.target==v and u.advance)
    if case=="manual" then B.target(r,{u},v) end
    if case=="neutral" then
        -- Uniform team diplomacy is changed as a single transaction.
        assert(F.set(r,1,2,3)) r.policyChanged=true
    elseif case=="law" then
        u.role,near.role,a.nativeAlly,c.nativeAlly=2,3,true,true
    end
    place(near,if case=="peer" then 24 else 6)
    if case=="dropped" then a.order="dropped"
    elseif case=="hidden" then c.hidden=true
    elseif case=="firing" then a.firing=true
    elseif case=="reload" then a.reloading=true end
    -- Include a full staggered observation after the first 3 s review
    -- or the second 2.5 s recheck. Do not depend on a boundary tick.
    for i=1,if case=="dropped" then 32 else 62 do
        if case=="ammo" and i%5==0 then a.ammo-=1 end
        step(1)
    end
    if case=="neutral" then assert(not u.target)
    elseif case=="dry" or case=="dropped" then
        check("closer visible "..case,u.target==near,true)
        assert(u.advance and not u.move)
    else
        assert(u.target==v and (u.retries or 0)==0,case)
    end
    clear()
end
print("PASS FF silent distant contact yields to close visible threats without switching active fire or manual focus")

-- Run the same dense fight twice with real automatic updates. The optional
-- observer may only add reads and its own logs. It must never change tasks.
local function dense(enabled)
    local Trace=require("rts_telemetry")
    local u=field(80,40)
    for i,p in r.units do
        local side=if p.side==1 then -1 else 1
        local row=if i==1 then 0 elseif i<=41 then i-2 else i-41
        place(p,side*(3+math.floor(row/8)*2),10+(row%8)*2)
        actor(p.handle).firing=i%3==0
    end
    if enabled then Trace.toggle(r) end
    local calls,writes,moves,attacks=fake.unitsCalls,fake.writes,fake.moves,fake.attacks
    local maxCalls=0
    for tick=1,600 do
        if tick==31 then
            for i,p in r.units do
                if i%7==0 and i%3~=0 then actor(p.handle).order="dropped" end
            end
        elseif tick==150 then
            for i,p in r.units do
                if i%4==0 then actor(p.handle).ammo-=1 end
            end
        end
        local before=fake.unitsCalls
        step(1,1/60)
        maxCalls=math.max(maxCalls,fake.unitsCalls-before)
    end
    local states={}
    for i,p in r.units do
        assert(p.target and p.target.side~=p.side and not p.dead)
        table.insert(states,string.format("%d/%d/%s",p.target.id,p.retries or 0,tostring(p.shot)))
    end
    local mean=(fake.unitsCalls-calls)/600
    local probes=if enabled then r.trace.samples else 0
    local tasks=fake.attacks-attacks
    print(string.format("INFO FF automatic close 40v40 trace %s, %.2f actor calls/tick, peak %d, %d samples, %d combat tasks",
        tostring(enabled),mean,maxCalls,probes,tasks))
    local result=string.format("%d:%d:%d:",fake.writes-writes,fake.moves-moves,tasks)..table.concat(states,",")
    clear()
    return result,mean,maxCalls
end
do
    local off,avg,peak=dense(false)
    local on,extra,high=dense(true)
    assert(off==on,"diagnostics changed tasks or combat observations")
    assert(avg<65 and extra-avg<=14 and high<=peak+40)
    print("PASS FF 40v40 paired replay preserves every dispatch count, target, retry, shot and write total with telemetry")
end
fake.ground,fake.loaded=ground,loaded
