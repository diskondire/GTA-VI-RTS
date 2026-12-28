-- Proposed area rules consume cached field snapshots only. No time or
-- possession is derived from ordering a unit to enter the zone.
local Area=require("area_objective")
local function spec(mode)
    return {mode=mode,side=1,center={x=0,y=20,z=5},radius=10,goal=4,limit=16}
end
local function observe(a,seconds,n)
    local reads=fake.unitsCalls
    local status
    for _=1,n or 1 do
        r.now+=seconds
        -- Each explicit fixture observation includes a fresh position.
        for _,u in r.units do u.nextRead=r.now+0.1 end
        status=Area.tick(a,r)
    end
    assert(reads==fake.unitsCalls)
    return status
end

do
    local u,v=field(2,1)
    place(u,0) place(v,20)
    for _,value in {{"side",3},{"side",1.5},{"radius",0},{"radius",math.huge},{"goal",0},
        {"limit",2},{"limit",601},{"center",{x=0,y=20,z=0/0}},{"mode","Unknown"}} do
        local config=spec("Capture")
        config[value[1]]=value[2]
        assert(not Area.start(r,config))
    end
    r.staging=true
    assert(not Area.start(r,spec("Capture")))
    r.staging=nil
    local config=spec("Capture")
    local a=assert(Area.start(r,config))
    config.goal,config.center.x=1,500
    assert(observe(a,0)=="active" and a.zone=="owned")
    assert(observe(a,1,2)=="active" and math.abs(a.progress-2)<1e-6)
    place(v,10)
    observe(a,0.5)
    assert(a.zone=="contested" and a.progress==0)
    place(v,11) observe(a,0.5,3)
    assert(math.abs(a.progress-1)<1e-6)
    r.staging=true observe(a,0.5)
    assert(a.zone=="unknown" and a.progress==0)
    r.staging=nil observe(a,0.5,3)
    assert(math.abs(a.progress-1)<1e-6)
    observe(a,1.2) assert(a.progress==0)
    assert(observe(a,1,4)=="complete" and not a.field)
    assert(Area.cancel(a)=="complete" and observe(a,1)=="complete")
    clear()
    print("PASS P4 Capture requires consecutive uncontested observations and rejects invalid settings, gaps, late edits and staging")
end

for _,hz in {10,30,60} do
    local u,v=field(2,1)
    place(u,10) place(v,20)
    local config=spec("Capture")
    config.limit=config.goal
    local a=Area.start(r,config)
    observe(a,0)
    assert(observe(a,1/hz,hz*4)=="complete","boundary at "..hz.." Hz")
    clear()
end
print("PASS P4 Capture at the exact deadline is consistent at 10, 30 and 60 Hz")

do
    local u,v=field(2,1)
    R.enqueue(r,R.code(3,false),{x=21,y=13,z=5})
    R.enqueue(r,R.code(4,false),{x=24,y=13,z=5})
    step(24)
    local w,x=r.units[3],r.units[4]
    assert(w and x and r.sides==4)
    place(u,0) place(v,1) place(w,2) place(x,3)
    assert(F.set(r,1,2,3) and F.set(r,1,3,1))
    local a=Area.start(r,spec("Capture"))
    observe(a,0) assert(a.zone=="contested")
    x.pos.z=9
    observe(a,0.2) assert(a.zone=="owned")
    u.discipline="holdfire"
    observe(a,0.2) assert(a.zone=="owned")
    for _,entry in {{"ride",{}},{"dead",true},{"gone",true},{"responder",true},{"vehicleWait",1},
        {"inside","office"},{"outSince",1},{"incapacitated",true},{"ready",false}} do
        local prior=u[entry[1]]
        u[entry[1]]=entry[2]
        observe(a,0.1)
        assert(a.zone=="empty",entry[1])
        u[entry[1]]=prior
    end
    local prior=u.group
    u.group=777 observe(a,0.1) assert(a.zone=="unknown") u.group=prior
    u.pos.x=0/0 observe(a,0.1) assert(a.zone=="unknown") place(u,20)
    observe(a,0.1) assert(a.zone=="empty","allies cannot earn possession")
    place(x,3) observe(a,0.1) assert(a.zone=="hostile")
    Area.cancel(a)
    clear()
    print("PASS P4 all four teams use diplomacy, vertical separation, verified roster groups and eligible on-foot occupancy only")
end

for _,case in {"complete","lost","timeout","reset","cancel","field","clock"} do
    local u,v=field(2,1)
    place(u,0) place(v,13)
    local a=Area.start(r,spec("Defend"))
    observe(a,0) observe(a,1,2)
    place(v,4) observe(a,0.5,2)
    assert(a.zone=="contested" and math.abs(a.progress-2)<1e-6 and a.loss==0)
    place(u,15) observe(a,0.5,4)
    assert(a.zone=="hostile" and math.abs(a.progress-2)<1e-6 and math.abs(a.loss-1.5)<1e-6)
    if case=="complete" then
        place(u,0) place(v,13) observe(a,0.5,5)
        assert(a.status=="complete" and math.abs(a.progress-4)<1e-6 and a.loss==0)
    elseif case=="lost" then assert(observe(a,0.5,3)=="lost")
    elseif case=="timeout" then place(u,0) assert(observe(a,0.5,23)=="timeout")
    elseif case=="cancel" then assert(Area.cancel(a)=="cancelled")
    elseif case=="field" then assert(Area.tick(a,R.new())=="cancelled")
    elseif case=="clock" then assert(observe(a,-1)=="cancelled")
    else R.reset(r) assert(Area.tick(a,r)=="cancelled") end
    local result=a.status
    assert(not a.field and result~="active")
    clear()
    assert(Area.tick(a,r)==result)
end
print("PASS P4 Defend accumulates control, loses to sustained takeover, times out and cancels on reset, field change or clock reversal")
fake.ground,fake.loaded=ground,loaded
