-- Pure state transitions. No game process or file I/O.
local player,other=string.rep("p",16),string.rep("z",16)
local s={ped=player,x=10,y=20,z=10,cam=1}
local field={units={},responders={},vehicles={}}
local function distance2(a,b) return (a.x-b.x)^2+(a.y-b.y)^2 end
local I={
    distance2=distance2,ground=function(q) return {x=q.x,y=q.y,z=if q.x>0 then 9 else 2} end,
    destination=function(_,q) return q end,near=function() return false end
}
local scout={track=function(state) state.ownsFocus=true end}
local function require(name)
    return if name=="rts_infantry" then I elseif name=="rts_scout" then scout else {busy=function() return false end}
end
local p,read,undoError
local function reset()
    p={id=player,pos={10,20,10},alpha=255,can=true,heading=0.5,writes=0,loaded=true,eye={1796,125,68}}
    s.ownsFocus=nil
    read={
        ["PLAYER::PLAYER_PED_ID"]=player, ["ENTITY::DOES_ENTITY_EXIST"]=true,
        ["ENTITY::IS_ENTITY_A_PED"]=true, ["PED::IS_PED_A_PLAYER"]=true,
        ["ENTITY::GET_ENTITY_MODEL"]="0x0000000000000002", ["ENTITY::IS_ENTITY_DEAD"]=false,
        ["PED::IS_PED_IN_ANY_VEHICLE"]=false, ["PED::IS_PED_GETTING_INTO_A_VEHICLE"]=false,
        ["ENTITY::IS_ENTITY_ATTACHED"]=false, ["ENTITY::GET_ENTITY_COLLISION_DISABLED"]=false,
        ["PED::IS_PED_RAGDOLL"]=false, ["PLAYER::GET_PLAYER_WANTED_LEVEL"]=0,
        ["ENTITY::GET_ENTITY_HEALTH"]=130, ["STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS"]=false,
        ["STREAMING::IS_LOAD_SCENE_ACTIVE"]=false, ["ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY"]=true,
        ["ENTITY::IS_ENTITY_WAITING_FOR_WORLD_COLLISION"]=false, ["ENTITY::_IS_ENTITY_FROZEN"]=false,
        ["PED::IS_PED_ON_FOOT"]=true, ["PED::IS_PED_FALLING"]=false,
        ["ENTITY::IS_ENTITY_VISIBLE"]=true, ["STREAMING::_IS_FOCUS_SET"]=false,
        ["PATH::IS_POINT_ON_ROAD"]=false
    }
end
local function call(n,sig,h,a,b,c,d,e,f,g)
    if read[n]~=nil or n=="ENTITY::GET_ENTITY_COLLISION_DISABLED" then return read[n] end
    if n=="INTERIOR::GET_INTERIOR_AT_COORDS" then return 17 end
    if n=="INTERIOR::GET_INTERIOR_FROM_COLLISION" then return 23 end
    if n=="INTERIOR::IS_VALID_INTERIOR" or n=="INTERIOR::IS_INTERIOR_READY" then return true end
    if n=="INTERIOR::GET_INTERIOR_FROM_ENTITY" then return if p.pos[1]<0 then 23 else 0 end
    if n=="ITEMSETS::CREATE_ITEMSET" then return 7 end
    if n=="ITEMSETS::DESTROY_ITEMSET" then assert(h==7) return end
    if n=="ENTITY::_GET_ENTITIES_NEAR_POINT" then return end
    if n=="ITEMSETS::GET_ITEMSET_SIZE" then return 0 end
    if n=="ENTITY::GET_ENTITY_COORDS" then return table.unpack(p.pos) end
    if n=="ENTITY::GET_ENTITY_VELOCITY" then return 0,0,0 end
    if n=="ENTITY::GET_ENTITY_HEADING" then return p.heading end
    if n=="ENTITY::GET_ENTITY_ALPHA" then return p.alpha end
    if n=="ENTITY::GET_ENTITY_CAN_BE_DAMAGED" then return p.can end
    if n=="ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION" then return if h<0 then not p.cold else p.loaded end
    if n=="CAMERA::SET_CAM_ROT" then return end
    if n=="CAMERA::SET_CAM_COORD" then p.eye={a,b,c} return end
    if n=="CAMERA::GET_FINAL_RENDERED_CAM_COORD" then return table.unpack(p.eye) end
    if n=="SHAPETEST::START_SHAPE_TEST_CAPSULE" then return 74 end
    if n=="SHAPETEST::GET_SHAPE_TEST_RESULT" then buffer.writei32(a,0,if p.wall then 1 else 0) return 2 end
    if n=="STREAMING::SET_FOCUS_POS_AND_VEL" or n=="STREAMING::REQUEST_COLLISION_AT_COORD" then
        assert(h==10 and a==20 and b==10)
        p.homeRequested=true
        return
    end
    assert(h==player and read["PLAYER::PLAYER_PED_ID"]==player)
    p.writes+=1
    if n=="ENTITY::SET_ENTITY_CAN_BE_DAMAGED" then p.can=a
    elseif n=="ENTITY::SET_ENTITY_ALPHA" then
        if undoError and a==255 then undoError=nil error("restore write fault") end
        p.alpha=a
        if p.fail then p.fail=nil error("partial apply") end
    elseif n=="ENTITY::SET_ENTITY_HEADING" then p.heading=a
    elseif n=="ENTITY::SET_ENTITY_VELOCITY" then assert(a==0 and b==0 and c==0)
    elseif n=="ENTITY::SET_ENTITY_COORDS_NO_OFFSET" then
        assert(sig=="h,v3,b,b,b,f32->" and d==false and e==false and f==false and g==0)
        p.pos={a,b,c}
    else error("unapproved native "..n) end
end
local vise={native={call=call,handle_valid=function(h) return h==player end},log=function(line)
    if string.find(line,"A room") then p.census=line end
end}
local trial=(function()
-- RESEARCH TRIAL
end)()
local function frames(count)
    for _=1,count do if trial.tick(s,field,0.1) then trial.cancel("complete",s.ownsFocus) end end
end
local function restored()
    assert(not trial.busy() and p.alpha==255 and p.can and p.pos[1]==10 and p.pos[2]==20 and p.pos[3]==10)
end
reset()
field.units[1]={}
trial.arm(s,field)
assert(not trial.busy() and p.writes==0)
field.units[1]=nil
read["PED::IS_PED_IN_ANY_VEHICLE"]=true
trial.arm(s,field)
assert(not trial.busy() and p.writes==0)
read["PED::IS_PED_IN_ANY_VEHICLE"]=false
field.cleaning=true
trial.arm(s,field)
assert(not trial.busy() and p.writes==0)
field.cleaning=false
p.fail=true
assert(not pcall(trial.arm,s,field) and trial.busy())
trial.cancel("partial") frames(10) restored()
print("PASS airport refuses occupied field and reverses partial protection")

reset() trial.arm(s,field) frames(85)
assert(p.pos[1]==10 and p.alpha==0 and not p.can)
assert(p.census and string.find(p.census,"17/23 sampled 23 ready true"))
frames(40)
assert(p.pos[1]<-2300 and p.pos[1]==p.eye[1] and p.alpha==0 and not p.can)
local start=p.pos[1]
local moved=false
for _=1,145 do
    frames(1)
    assert(p.pos[1]==p.eye[1] and p.pos[2]==p.eye[2] and p.pos[3]==p.eye[3])
    if math.abs(p.pos[1]-start)>0.35 then moved=true end
end
assert(moved)
frames(100) restored()
print("PASS airport matched hold, follow and verified return")

reset() p.wall=true trial.arm(s,field)
assert(not pcall(frames,130) and p.pos[1]==10)
trial.cancel("wall",true) frames(10) restored()
reset() p.cold=true trial.arm(s,field)
assert(not pcall(frames,100) and p.pos[1]==10)
trial.cancel("cold",true) frames(10) restored()
print("PASS airport blocks occupied capsules and cold views")

reset() trial.arm(s,field) frames(130)
local writes=p.writes
read["PLAYER::PLAYER_PED_ID"]=other
assert(not pcall(frames,1))
trial.cancel("changed",true)
assert(not pcall(frames,1) and p.writes==writes)
read["PLAYER::PLAYER_PED_ID"]=player
p.loaded=false frames(21)
assert(p.pos[1]<-2300 and not p.can and p.alpha==0)
p.loaded=true undoError=true
assert(not pcall(frames,9))
frames(10) restored()
print("PASS airport rejects wrong player, waits for home collision, retries restoration")

reset() trial.arm(s,field) frames(130)
p.cold=true
local ok,why=pcall(frames,1)
assert(not ok) trial.error(why)
frames(10) restored()
reset() p.can=false trial.arm(s,field) frames(130)
trial.unload() assert(not trial.busy() and not p.can and p.alpha==255 and p.pos[1]==10)
print("PASS airport aborts on collision loss and preserves preexisting protection")
