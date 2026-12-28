-- Exercise the real roster, infantry identity checks and vehicle manifest.
do
    local G,B,R=require("rts_groups"),require("rts_battle"),require("rts_roster")
    local I,M,F=require("rts_infantry"),require("rts_transport"),require("rts_factions")
    local origin={x=10,y=20,z=5}
    local r=R.new()
    r.automatic,r.sides=true,4
    local ground=fake.ground
    fake.ground=5
    local function step(n)
        for _=1,n do
            R.tick(r,origin,0.1)
            if not r.cleaning then M.tick(r,origin,R.note) end
        end
        assert(not unexpected)
    end
    local function soldier(side,x)
        R.enqueue(r,R.code(side,false),{x=x,y=15,z=5})
        step(10)
        local u=assert(r.units[#r.units])
        assert(u.ready and u.side==side and u.claimed and not R.busy(r))
        local a=actor(u.handle)
        u.pos={x=a.x,y=a.y,z=a.z}
        return u
    end
    local function check(action,side,index,expected)
        local writes,orders,drives,exits=fake.writes,fake.moves+fake.attacks,fake.drives,fake.exits
        local ok,note=action(r,side,index)
        assert(ok==expected and type(note)=="string" and #note>0,tostring(note))
        assert(fake.writes==writes and fake.moves+fake.attacks==orders and fake.drives==drives
            and fake.exits==exits and not unexpected,"Control group issued an order")
        return note
    end
    local a,b,c,d=soldier(1,15),soldier(1,17.5),soldier(1,20),soldier(1,22.5)
    local red,green,violet=soldier(2,25),soldier(3,27.5),soldier(4,30)
    B.roster(r,a)
    for _,key in {{0,1},{5,1},{1,10},{1,0},{2.5,1},{1,1.5},{1,"1"},{1,0/0}} do
        for _,action in {G.assign,G.recall,G.clear} do check(action,key[1],key[2],false) end
    end
    assert(a.selected and not r.controlGroups)
    check(G.recall,1,1,false)
    local representatives={a,red,green,violet}
    for side,u in representatives do
        B.roster(r,u)
        for i=1,9 do check(G.assign,side,i,true) end
    end
    for side,u in representatives do
        assert(#r.controlGroups[side]==9)
        for i=1,9 do
            check(G.recall,side,i,true)
            assert(u.selected and #B.squad(r)==1)
        end
    end
    check(G.clear,1,9,true)
    check(G.clear,1,9,false)
    check(G.recall,1,9,false)
    assert(violet.selected)
    check(G.recall,2,9,true)
    assert(red.selected)
    r.sides=2
    check(G.recall,3,9,false)
    r.sides=4
    check(G.reset,nil,nil,true)
    assert(not r.controlGroups and red.selected)
    print("PASS nine control slots per active team, independent clearing, invalid indices and no native writes")

    assert(F.set(r,1,2,1)) -- Allies still own different units.
    B.roster(r,a) b.selected=true
    local original=B.group(r,false)
    check(G.assign,1,1,true)
    local slot=r.controlGroups[1][1]
    red.selected=true
    check(G.assign,1,1,false)
    check(G.assign,2,1,false)
    assert(r.controlGroups[1][1]==slot and red.selected and b.selected)
    B.roster(r,nil) check(G.assign,1,1,false)
    local replacement=B.group(r,false,{a,c})
    assert(replacement~=original and a.team==c.team and not b.team)
    assert(I.firePolicy(r,{a},true,false) and I.firePolicy(r,{b},true,true))
    I.move(red,{x=25,y=22,z=5},r.now)
    local move=red.move
    B.roster(r,red)
    check(G.recall,1,1,true)
    assert(a.selected and b.selected and not c.selected and not red.selected and #B.squad(r)==2)
    assert(red.move==move and actor(red.handle).order=="move")
    assert(a.team==replacement and a.freeFire and b.rampage and a.group==r.groups[5] and b.group==r.groups[10])
    assert(F.get(r,1,2)==1 and a.side==1 and red.side==2)
    actor(a.handle).hp=0
    local status=check(G.recall,1,1,true)
    assert(status:find("1/2") and b.selected and #B.squad(r)==1 and not a.selected)
    actor(a.handle).hp=150
    B.roster(r,c) check(G.assign,1,1,true)
    assert(#r.controlGroups[1][1]==1 and r.controlGroups[1][1]~=slot)
    print("PASS assignment is atomic, exact selection survives regrouping and engagement changes, allied orders continue")

    B.roster(r,red)
    local raw=actor(c.handle)
    local function blocked()
        check(G.recall,1,1,false)
        assert(red.selected and #B.squad(r)==1 and red.move==move)
    end
    for _,change in {{c,"side",2},{c,"id",c.id+100},{c,"handle",a.handle},{c,"model",a.model.."x"},
        {c,"responder",true},{c,"claimed",false},{c,"claimed",1},{c,"ready",false},{c,"gone",true},{c,"dead",true},
        {c,"vehicleWait",true},{c,"group",r.groups[2]},{raw,"owned",false},{raw,"mission",false},
        {raw,"player",true},{raw,"model","changed"},{raw,"group",r.groups[2]},
        {raw,"inside",string.rep("F",16)},{raw,"seated",true},{raw,"entering",true}} do
        local t,k=change[1],change[2]
        local old=t[k]
        t[k]=change[3] blocked() t[k]=old
    end
    fault="ENTITY::GET_ENTITY_MODEL" blocked() fault=""
    local at=table.find(r.units,c)
    r.units[at]=table.clone(c) blocked() -- A reused handle and serial cannot replace the saved record.
    r.units[at]=c
    table.insert(r.units,table.clone(c)) blocked() table.remove(r.units)
    r.responders[1]={handle=c.handle,id=900} blocked()
    r.responders[1]={handle=string.rep("Y",16),id=c.id} blocked()
    r.responders[1]=nil
    r.cleaning=true
    blocked() check(G.assign,2,1,false) check(G.clear,1,1,false)
    r.cleaning=false
    check(G.recall,1,1,true)
    assert(c.selected and #B.squad(r)==1)
    print("PASS control group rejects stale records, handle reuse, conflicting ownership, seat uncertainty and failed native reads")

    local function enter(u,v)
        local body,car=actor(u.handle),actor(v.handle)
        local seat=body.boarding.seat
        assert(body.boarding.handle==v.handle and not car.seats[seat])
        car.seats[seat]=u.handle
        body.seated,body.inside,body.seat,body.boarding=true,v.handle,seat,nil
        body.x,body.y,body.z=car.x,car.y,car.z
    end
    local function unload(v)
        M.unload(r,v,R.note) step(5)
        for i,u in v.seats do
            local body,car=actor(u.handle),actor(v.handle)
            assert(body.leaving and body.seat==i and car.seats[i]==u.handle)
            car.seats[i]=nil
            body.seated,body.inside,body.seat,body.leaving=false,nil,nil,nil
            body.x=car.x+3
        end
        step(6)
        assert(not next(v.seats))
    end
    R.enqueue(r,3,{x=21,y=20,z=5}) step(10)
    local v=assert(r.vehicles[1])
    local car=actor(v.handle)
    B.roster(r,v) check(G.assign,1,2,false)
    a.selected=true check(G.assign,1,2,false) -- No empty vehicle shortcuts.
    B.roster(r,a) b.selected=true check(G.assign,1,2,true)
    assert(M.board(r,v,{a,b},R.note))
    B.roster(r,v) check(G.assign,1,3,false)
    enter(a,v) enter(b,v) step(5)
    B.roster(r,v)
    check(G.recall,1,2,false)
    assert(v.selected and a.selected and b.selected)
    local ride=b.ride
    b.ride=true check(G.assign,1,3,false) b.ride=ride
    B.roster(r,red)
    check(G.recall,1,2,false) -- A foot shortcut cannot gain vehicle commands.
    assert(red.selected and not M.selected(v))
    for _,u in {b,a} do B.roster(r,u) check(G.assign,1,3,false) end
    B.roster(r,v) check(G.assign,1,3,true)
    c.selected=true check(G.assign,1,4,true)
    B.roster(r,red) check(G.recall,1,3,true)
    assert(a.selected and b.selected and #B.squad(r)==2 and M.selected(v) and not v.selected)
    B.roster(r,red)
    local function noCrew()
        check(G.recall,1,3,false)
        assert(red.selected and #B.squad(r)==1 and not v.selected and not a.selected and not b.selected)
    end
    for _,change in {{v,"id",v.id+1},{v,"side",2},{v,"claimed",false},{v,"suspended",1},{v,"settling",1},
        {v,"seats",false},{v.seats,6,true},{v.seats,6,{selected=true}},
        {v,"unload",true},{car,"owned",false},{car,"hp",0},{car,"passengerDelta",1},
        {a,"ride",table.clone(a.ride)},{b.ride,"phase","leaving"},{a.ride,"seat",0},
        {car.seats,-1,b.handle},{car.seats,6,string.rep("F",16)}} do
        local t,k=change[1],change[2]
        local old=t[k]
        t[k]=change[3] noCrew() t[k]=old
    end
    fault="VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS" noCrew() fault=""
    assert(M.board(r,v,{d},R.note)) enter(d,v) step(5)
    noCrew()
    check(G.recall,1,4,true)
    assert(c.selected and #B.squad(r)==1 and not M.selected(v))
    unload(v)
    check(G.recall,1,3,true)
    assert(#B.squad(r)==2 and a.selected and b.selected and not M.selected(v))
    assert(M.board(r,v,{a},R.note)) enter(a,v) step(5)
    B.roster(r,v) check(G.assign,1,5,true)
    B.roster(r,red) check(G.recall,1,5,true)
    assert(a.selected and #B.squad(r)==1 and M.selected(v))
    unload(v)
    print("PASS complete verified crew recalls, passenger-only and changed manifests rejected, dismount restores independent foot recall")

    local h=string.rep("C",16)
    local street={vehicle=true,street=true,x=27,y=20,z=5,model=fake.streetModel,hp=800,
        seats={},capacity=3,owned=false,mission=false,story=false,scripted=false,speed=0,engine=false,
        lock=1,drivable=true,parked=true,free=true}
    fake.actors[h]=street
    local car2=assert(M.borrow(r,{a,b},{vehicle=h,x=27,y=20,z=5},R.note))
    enter(a,car2) enter(b,car2) step(5)
    B.roster(r,red)
    check(G.recall,1,3,false)
    B.roster(r,car2) check(G.assign,1,6,true)
    B.roster(r,red)
    fake.lastCar=h check(G.recall,1,6,false) fake.lastCar=nil
    assert(red.selected and not M.selected(car2))
    check(G.recall,1,6,true)
    assert(a.selected and b.selected and M.selected(car2) and not car2.claimed)
    unload(car2)
    R.reset(r) assert(not r.controlGroups) step(10)
    assert(not r.cleaning and r.status=="Field clear" and #r.units==0 and #r.vehicles==0)
    assert(fake.actors[h]==street and not street.mission and not street.owned and not street.engine)
    fake.actors[h]=nil
    fake.ground=ground
    assert(not next(fake.actors) and not next(fake.groups) and not next(fake.requests) and fake.issued==fake.releases)
    print("PASS control groups never transfer to a different ride, borrow ownership or survive the start of roster cleanup")
end
