local Scenario,File=require("scenario"),require("scenario_file")
local function example()
    return {version=1,name="West checkpoint",sides=2,
        objectives={{side=1,mode="Capture",center={x=0,y=20,z=5},radius=6,goal=12,limit=30,required=1}},
        zones={{side=1,center={x=27,y=27,z=5},radius=10,yaw=0}},
        waves={{objective=1,zone=1,count=2,role="Security",gun="K17",trigger="elapsed",seconds=1}}}
end

local function tick(s,n)
    for _=1,n do step(1) Scenario.tick(s,r) end
    return s.status
end

do
    local config=example()
    local copy=assert(File.decode(config))
    config.objectives[1].center.x=55 config.zones[1].center.x=44 config.waves[1].count=4
    assert(copy.objectives[1].center.x==0 and copy.zones[1].center.x==27 and copy.waves[1].count==2)
    local o,z,w=copy.objectives[1],copy.zones[1],copy.waves[1]
    for _,entry in {{copy,"version",2},{copy,"name"," "},{copy,"extra",3},{copy,"sides",5},
        {copy,"objectives",{}},{copy,"waves",{[2]=w}},{copy,"zones",{}},{o,"side",4},{o,"required",0},
        {o,"required",1.5},{o.center,"x",0/0},{o,"progress",3},{z,"radius",math.huge},{z,"side",3},
        {z,"yaw",4},{z.center,"handle","private"},{w,"seconds",-1},{w,"trigger","unknown"},
        {w,"zone",2},{w,"objective",2},{w,"count",6},{w,"gun","Future"},{w,"role","Unknown"}} do
        local t,k,value=table.unpack(entry)
        local old=t[k]
        t[k]=value
        assert(not File.decode(copy),k)
        t[k]=old
    end
    assert(File.decode(copy))
    print("PASS P4 scenario codec freezes validated definitions and refuses unknown fields, references, versions, nonfinite points and missing equipment")
end

do
    local data={squads={version=2}}
    local writes=0
    local api={get=function(k) return data[k] end,
        keys=function() return if data[File.key] then {File.key,"squads"} else {"squads"} end,
        set=function(k,v)
            assert(k==File.key and k~="squads")
            data[k]=v writes+=1
            return true
        end}
    local store=assert(File.open(api))
    local config=example()
    assert(File.save(store,config))
    config.name="Changed"
    local fresh,restored=File.open(api)
    assert(restored.name=="West checkpoint" and restored.waves[1].role=="Security")
    restored.name="Next"
    assert(File.save(fresh,restored) and not File.save(store,config))
    assert(data[File.key].name=="Next" and writes==2 and data.squads.version==2)
    data[File.key].version=2
    assert(not File.open(api) and not File.save(fresh,config) and writes==2)
    data[File.key]=nil
    local broken=assert(File.open(api))
    api.set=function() return true end
    assert(not File.save(broken,config) and broken.locked)
    api.keys=function() return {File.key} end
    assert(not File.open(api))
    api.get=function() error("offline") end
    assert(not File.open(api))
    print("PASS P4 injected save/load round-trip protects squad data, rejects stale writers and locks on unknown or failed readback")
end

do
    local u,v=field(2,1)
    place(u,0) place(v,15)
    local config=example()
    config.objectives[1].required=2
    local s=assert(Scenario.start(r,origin,config))
    local a=s.areas[1]
    assert(tick(s,6)=="active" and a.zone=="short" and a.progress==0 and a.present==1)
    local count=fake.issued
    O.replace(u,"Stop")
    local stop=u.order
    tick(s,40)
    assert(s.waves[1].status=="ready" and s.waves[1].ready==2 and not origin.layout and not R.busy(r),s.waves[1].status)
    assert(u.order==stop and O.valid(u) and #r.units==4)
    local reinforcements=r.units[3]
    place(reinforcements,1) tick(s,10)
    assert(a.zone=="owned" and a.present==2 and a.progress>0)
    local old=reinforcements.handle
    reinforcements.handle=u.handle
    Scenario.tick(s,r)
    assert(a.zone=="unknown" and a.progress==0)
    reinforcements.handle=old
    tick(s,125)
    assert(s.status=="complete" and not s.field and not s.first and not s.origin)
    assert(Scenario.cancel(s)=="complete" and fake.issued==count+2)
    clear()
    print("PASS P4 elapsed reinforcements use tracked roster placement exactly once, preserve existing Stop and require real sampled presence for a quorum")
end

for _,trigger in {"hostile","contested","progress","complete"} do
    local u,v=field(2,1)
    place(u,0) place(v,15)
    local c=example()
    local w=c.waves[1]
    w.trigger,w.seconds=trigger,if trigger=="progress" then 1 else nil
    if trigger=="complete" then
        c.objectives[2]=table.clone(c.objectives[1])
        c.objectives[1].goal=1
    end
    local s=assert(Scenario.start(r,origin,c))
    tick(s,5)
    assert(s.waves[1].status=="waiting")
    if trigger=="hostile" then place(u,12) place(v,0)
    elseif trigger=="contested" then place(v,1) end
    local other={}
    origin.layout=other
    tick(s,12)
    assert(origin.layout==other and s.waves[1].status=="queued" and not r.placement,trigger)
    origin.layout=nil
    tick(s,32)
    assert(s.waves[1].status=="ready" and #r.units==4,trigger)
    if trigger=="complete" then
        assert(s.status=="active" and s.areas[1].status=="complete")
        tick(s,90)
        assert(s.status=="complete")
    end
    Scenario.cancel(s)
    clear()
end
print("PASS P4 contest, takeover, progress and prerequisite completion queue behind player placement and require all objectives for victory")

for _,case in {"side","boundary","steep","water","blocked","loading","partial"} do
    local u,v=field(2,1)
    place(u,0) place(v,15)
    local c=example()
    local z=c.zones[1]
    if case=="side" then
        assert(not Scenario.permits(z,2,z.center))
        z.side=2
    elseif case=="boundary" then
        assert(Scenario.permits(z,1,{x=35.5,y=27,z=5}) and not Scenario.permits(z,1,{x=35.6,y=27,z=5}))
        assert(not Scenario.permits(z,1,{x=27,y=27,z=6.5}))
    elseif case=="steep" then fake.nz=0.2
    elseif case=="water" then world.water=7
    elseif case=="blocked" then fake.occupied=2
    elseif case=="loading" then fake.loaded=false z.center.x=75
    elseif case=="partial" then z.radius=4 c.waves[1].count=5 end
    local s=assert(Scenario.start(r,origin,c))
    local count=fake.issued
    tick(s,70)
    local wave=s.waves[1]
    if case=="side" or case=="boundary" then
        assert(wave.status=="ready" and r.units[3].side==z.side)
    elseif case=="partial" then
        assert(wave.status=="partial" and wave.ready==3,case.." "..wave.status)
    else assert(wave.status=="blocked" and fake.issued==count,case.." "..wave.status) end
    for index=3,#r.units do
        local unit=r.units[index]
        assert(Scenario.permits(z,unit.side,unit.pos))
    end
    fake.nz,world.water,fake.occupied,fake.loaded=nil,nil,nil,true
    Scenario.cancel(s)
    clear()
end
print("PASS P4 zone side, radial and height bounds, unsafe surfaces, missing collision, vehicles and partial formation retries")

for _,case in {"cancel","reset","replaced","deadline"} do
    local u,v=field(2,1)
    place(u,0) place(v,15)
    local c=example()
    c.waves[1].seconds=0
    if case=="deadline" then c.objectives[1].goal=1 end
    fake.pending=true
    local s=assert(Scenario.start(r,origin,c))
    tick(s,6)
    assert(s.plan and #r.jobs==2 and next(fake.requests))
    if case=="cancel" then Scenario.cancel(s)
    elseif case=="reset" then R.reset(r) Scenario.tick(s,r)
    elseif case=="replaced" then
        local replacement={}
        origin.layout=replacement Scenario.tick(s,r)
        assert(origin.layout==replacement)
        origin.layout=nil
    else tick(s,6) end
    assert(s.status==(if case=="deadline" then "complete" else "cancelled"))
    assert(not origin.layout and not s.plan and s.waves[1].status=="cancelled")
    fake.pending=nil
    for _=1,10 do R.tick(r,origin,0.1) end
    assert(not R.busy(r) and not next(fake.requests) and fake.issued==fake.releases)
    assert(#r.units==(if case=="reset" then 0 else 2),case)
    clear()
end
print("PASS P4 cancellation, reset, competing placement and scenario victory drain late requests through the existing cleanup ledger")
do
    local u,v=field(2,1)
    place(u,0) place(v,15)
    local c=example()
    c.waves,c.zones=nil,nil
    local s=assert(Scenario.start(r,origin,c))
    assert(not Scenario.start(r,origin,c))
    local area=s.areas[1]
    tick(s,6) assert(area.progress>0)
    r.now+=0.6 Scenario.tick(s,r)
    r.now+=0.6 Scenario.tick(s,r)
    assert(area.zone=="unknown" and area.progress==0)
    tick(s,3) assert(area.zone=="owned")
    local prior=O.replace(u,"Stop")
    prior.handle="stale"
    Scenario.tick(s,r)
    assert(area.zone=="unknown")
    O.clear(u)
    r.scenario={}
    assert(Scenario.tick(s,r)=="cancelled" and r.scenario~=nil)
    r.scenario=nil
    clear()
    print("PASS P4 stale positions, invalid order bindings and wrong scenario ownership cannot score or replace a session")
end

for _,result in {"complete","timeout","lost"} do
    local u,v=field(2,1)
    place(u,0) place(v,15)
    local c=example()
    c.objectives[1].goal=1
    local w=c.waves[1]
    w.trigger,w.seconds="complete",nil
    if result~="complete" then
        c.objectives[1].mode="Defend"
        c.objectives[1].limit=if result=="timeout" then 2 else 10
        place(u,15) place(v,0)
    end
    local issued=fake.issued
    local s=assert(Scenario.start(r,origin,c))
    assert(tick(s,40)==result and not r.scenario and s.waves[1].status=="cancelled")
    assert(fake.issued==issued and not origin.layout and not R.busy(r))
    clear()
end
print("PASS P4 winning, losing and timeout take precedence over final-objective reinforcements")

do
    local u,v=field(41,1)
    place(u,0) place(v,15)
    local c=example()
    local count=fake.issued
    local s=assert(Scenario.start(r,origin,c))
    tick(s,15)
    assert(s.waves[1].status=="capacity" and fake.issued==count)
    Scenario.cancel(s)
    clear()
    print("PASS P4 a full 40-member team refuses reinforcements without reserving any placement or tracked requests")
end
fake.ground,fake.loaded=ground,loaded
