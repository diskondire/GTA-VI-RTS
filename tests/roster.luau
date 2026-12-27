local R=require("rts_roster")
local origin={x=10,y=20,z=5}
local r=R.new()
local function step(n)
    for _=1,n do R.tick(r,origin,0.1) end
    assert(not unexpected and fake.sets==0)
end
local function empty()
    assert(not next(fake.requests) and not next(fake.models) and not next(fake.groups))
    assert(not next(fake.actors) and #r.units==0 and not r.cleaning and not R.busy(r))
end
local function add(side,x)
    R.enqueue(r,side,{x=x or 15,y=20,z=5})
end
fake.loading=true add(1) step(5)
assert(fake.issued==0 and next(fake.models))
fake.loading=false step(2) fake.delayGun=true step(5)
assert(#r.units==1 and not r.units[1].ready)
fake.delayGun=false step(3)
add(2,20) step(9)
assert(#r.units==2 and r.units[1].id~=r.units[2].id)
for i,u in r.units do
    local a=actor(u.handle)
    assert(u.ready and a.group==300+i and a.equipped and a.ammo==120 and a.order=="hold")
    assert(a.visible and a.alpha==255)
end
assert(fake.relations[301302]==3 and fake.relations[302301]==3 and fake.relations[301301]==1)
R.reset(r) step(1) empty()
print("PASS tracked handles, delayed streaming and equipment, isolated factions, confirmed delete")

local issued=fake.issued
for _,x in {10,56} do add(1,x) step(4) empty() end
for _,case in {{"snap",3},{"snap",0/0},{"occupied",1},{"occupied",2},{"noMesh",true},{"loading",true}} do
    fake[case[1]]=case[2]
    add(1) step(65)
    fake[case[1]]=nil
    empty()
end
assert(fake.issued==issued)
fake.groups[302]=true add(1) step(6)
assert(fake.groups[302] and not fake.groups[301] and fake.issued==issued)
fake.groups[302]=nil
for _,k in {"failed","refuse","delayGun"} do
    fake[k]=true add(1) step(65) fake[k]=nil
    R.reset(r) step(2) empty()
end
print("PASS occupied, out of bounds, bad nav, group collision, model and grant failures")

fake.ground,fake.snap,fake.groupReadMiss=5,8,true
add(1) step(9)
assert(r.units[1].ready and actor(r.units[1].handle).x==15)
R.reset(r) step(1) empty()
fake.snap,fake.noMesh,fake.groupReadMiss=nil,true,nil
for _,case in {{"ground",3},{"ground",0/0},{"nz",0.1},{"occupied",2}} do
    local key=case[1]
    local old=fake[key]
    fake[key]=case[2] add(1) step(6) empty()
    fake[key]=old
end
world.water=5 add(1) step(6) empty() world.water=nil
fake.noMesh,fake.ground=nil,nil
print("PASS precise ground fallback, height, slope, water and independent occupancy checks")

add(1) step(8)
fake.noDraw=true add(2,20) step(21) fake.noDraw=nil
assert(not R.busy(r) and #r.units==1 and r.units[1].ready and r.status:find("Cannot draw"))
R.reset(r) step(3) empty()
print("PASS restricted weapon draw rejects only the affected infantry and preserves prior units")

for _,timeout in {false,true} do
    fake.pending=true add(1) add(2,18) step(5)
    if timeout then step(110) else R.reset(r) end
    step(5)
    assert(r.cleaning and next(fake.requests) and not next(fake.actors))
    local n=fake.deleted
    fake.pending=false step(4) empty()
    assert(fake.deleted==n+1 and fake.issued==fake.releases)
end
print("PASS cancellation and timeout retain late exact results, cancel queued work and release IDs")

add(1) step(8)
local u=r.units[1]
local a=actor(u.handle)
local n=fake.deleted
for _,case in {{"group",999},{"model","other"},{"mission",false},{"owned",false},{"player",true},{"seated",true}} do
    local k=case[1]
    local saved=a[k]
    a[k]=case[2] R.reset(r) step(18)
    assert(r.cleaning and r.attempts==5 and fake.deleted==n)
    a[k]=saved
end
fake.ignoreDelete=true R.reset(r) step(18)
assert(r.cleaning and r.attempts==5 and fake.deleted==n)
fake.ignoreDelete=false R.reset(r) step(1) empty()
print("PASS identity, seating, ownership and deletion failures block unsafe cleanup and allow retry")

for _,case in {{"float",true},{"drift",15}} do
    fake[case[1]]=case[2] add(1) step(8) empty() fake[case[1]]=nil
end
add(1) step(8)
fake.pending=true add(2,21) step(4)
fake.ignoreDelete=true R.reset(r) step(25)
assert(r.attempts==5 and next(fake.requests))
fake.pending=false step(9)
assert(#r.units==2 and not next(fake.requests))
fake.ignoreDelete=false step(9) empty()
print("PASS refused grounding, displaced spawn and late result past a separate cleanup failure")
