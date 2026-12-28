-- Combat regressions use independent position, LOS, native engagement,
-- ammo and shooting observations. A requested task never simulates a hit.
local B,R,O,F=require("rts_battle"),require("rts_roster"),require("rts_orders"),require("rts_factions")
local origin={x=10,y=20,z=5}
local ground,loaded=fake.ground,fake.loaded
fake.ground,fake.loaded=5,true
local r
local function step(n,dt)
    for _=1,n do R.tick(r,origin,dt or 0.1) B.tick(r,nil,false) end
    assert(not unexpected and not r.cleaning and fake.sets==0)
end
local function field(n,red)
    r=R.new()
    r.staging,r.automatic=true,true
    for i=1,n do
        R.enqueue(r,if i==1 or i>1+red then 1 else 2,{x=12+3*math.floor((i-1)/8),y=8+3*(i%8),z=5})
    end
    step(10*n)
    assert(#r.units==n and not R.busy(r),r.status)
    r.staging=nil
    local u,v=r.units[1],r.units[2]
    u.selected=true
    return u,v,actor(u.handle),actor(v.handle)
end
local function clear()
    R.reset(r)
    for _=1,8 do R.tick(r,origin,0.1) end
    assert(not r.cleaning and not next(r.groups) and not next(fake.actors) and fake.issued==fake.releases)
end
local function place(u,x,y)
    local a=actor(u.handle)
    a.x,a.y=x,y or 20
    u.pos={x=a.x,y=a.y,z=5}
end
local function issue(u,x,kind,append)
    local count,why=B.point(r,origin,{squad={u},x=x,y=if x<0 then 26 else 20,z=5,attackMove=kind=="Attack Move",
        patrol=kind=="Patrol",append=append})
    assert(count==1,why or r.status)
end
local function check(label,observed,wanted)
    assert(observed==wanted,label.." expected "..tostring(wanted)..", observed "..tostring(observed))
end
