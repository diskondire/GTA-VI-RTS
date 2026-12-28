do
    local Trial=require("passenger_auto")
    r=R.new()
    r.automatic=true
    local van,body=create(3)
    local d,p,q=soldier(1,15,18),soldier(1,15,14),soldier(2,32,20)
    local a,b=actor(p.handle),actor(q.handle)
    assert(M.board(r,van,{d,p},R.note))
    assert(not Trial.arm(r,van,p,q))
    enter(d,van) enter(p,van) step(5)
    local function arm()
        local t,why=Trial.arm(r,van,p,q)
        assert(t,why)
        return t
    end
    local function sample(t)
        r.now+=0.21
        return Trial.sample(r,t)
    end
    local writes,attacks,drives,enters,exits=fake.writes,fake.attacks,fake.drives,fake.enters,fake.exits
    local t=arm()
    local first=t.samples[1]
    assert(first.candidate and not first.firing and first.target=="none" and first.used==0)
    assert(not Trial.sample(r,t) and #t.samples==1)
    a.observed=q.handle
    local s=assert(sample(t))
    assert(s.target=="match" and not s.firing and s.used==0)
    a.firing=true a.ammo-=2 a.observed=string.rep("?",16)
    s=assert(sample(t))
    assert(s.firing and s.used==2 and s.target=="unknown")
    a.observed=nil a.firing=false b.hidden=true
    s=assert(sample(t))
    assert(not s.clear and not s.candidate and not s.firing and s.used==0)
    b.hidden=nil
    r.now=t.start+5
    assert(not Trial.sample(r,t) and #t.samples==4)
    assert(not Trial.arm(r,van,d,q) and not Trial.arm(r,van,p,d))
    print("PASS P3 stationary passenger observer separates LOS, matching target, shooting and reserve use, expires at five seconds")

    local function refuse(record,key,value)
        local old=record[key]
        local session=arm()
        record[key]=value
        assert(not sample(session),tostring(key))
        record[key]=old
        assert(not sample(session) and #session.samples==1)
    end
    refuse(p,"discipline","holdfire")
    refuse(p,"discipline","returnfire")
    refuse(p,"rampage",true)
    refuse(p,"ride",table.clone(p.ride))
    refuse(d,"order",table.clone(d.order))
    refuse(p,"gun",2)
    refuse(p,"claimed",false)
    refuse(q,"role",2)
    refuse(q,"side",1)
    refuse(q,"dead",true)
    refuse(b,"owned",false)
    refuse(b,"x",80)
    refuse(body,"speed",0.1)
    refuse(body,"x",body.x+0.3)
    refuse(body.seats,-1,p.handle)
    refuse(body.seats,p.ride.seat,d.handle)
    refuse(body.seats,3,q.handle)
    refuse(van,"borrowed",true)
    refuse(van,"pending",{})
    refuse(van,"suspended",true)
    refuse(r,"cleaning",true)
    refuse(fake,"noDraw",true)
    local failed=arm()
    fault="PED::GET_CURRENT_TARGET_FOR_PED"
    assert(not sample(failed) and failed.closed=="read")
    fault=""
    assert(fake.writes==writes and fake.attacks==attacks and fake.drives==drives
        and fake.enters==enters and fake.exits==exits and fake.sets==0)
    local stopped=arm()
    assert(M.stop(r,van))
    assert(not Trial.sample(r,stopped) and stopped.closed=="transport")
    step(10)
    local exiting=arm()
    M.unload(r,van,R.note)
    assert(not sample(exiting))
    leave(d) leave(p) step(6)
    assert(not p.ride and not d.ride)
    R.reset(r) step(10) empty()
    r=R.new()
    print("PASS P3 stationary observer refuses changed crew, ownership, policy, motion and failed reads, writes nothing and ends on Stop or unload")
end
