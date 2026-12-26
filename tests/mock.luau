-- No VISE runtime required. Simulate rendered frames separately from script ticks.
local keys, logs, axes, blocked = {}, {}, {}, {}
local player, vehicle, dead = 1, false, false
local camera, rendering, creates, destroys, offCalls = nil, nil, 0, 0, 0
local ready, overlay, refusal, fault, drawFault = true, true, false, "", false
local tick, hud, unload, restore
local cx, cy, w, h, rows, outlines = nil, nil, 1920, 1080, {}, {}
local inHud, calls, unexpected = false, 0, false
local function mock(name, sig, ...)
    calls += 1
    if inHud or not ready then unexpected = true error("wrong thread or offline") end
    if name == fault then error("simulated failure") end
    local a,b,c,d,e,f,g,i,j,k = ...
    if name == "PLAYER::PLAYER_PED_ID" then return player end
    if name == "ENTITY::IS_ENTITY_DEAD" then return dead end
    if name == "PED::IS_PED_IN_ANY_VEHICLE" then return vehicle end
    if name == "ENTITY::GET_ENTITY_COORDS" then return 10,20,5 end
    if name == "CAMERA::IS_GAMEPLAY_CAM_RENDERING" then return rendering == nil end
    if name == "CAMERA::IS_SCREEN_FADED_OUT" then return false end
    if name == "CAMERA::CREATE_CAMERA_WITH_PARAMS" then
        if refusal then return 0 end
        assert(sig == "u32,v3,v3,f32,b,i32->i32" and e == math.rad(-72) and k == 2)
        creates += 1
        camera = {x=b,y=c,z=d}
        return 81
    end
    if name == "CAMERA::DOES_CAM_EXIST" then return camera ~= nil end
    if name == "CAMERA::IS_CAM_RENDERING" then return rendering == a end
    if name == "CAMERA::SET_CAM_ACTIVE" then assert(a == 81) return end
    if name == "CAMERA::SET_CAM_COORD" then camera = {x=b,y=c,z=d} return end
    if name == "CAMERA::RENDER_SCRIPT_CAMS" then
        if not a then offCalls += 1 end
        rendering = if a then 81 else nil
        return
    end
    if name == "CAMERA::DESTROY_CAM" then
        assert(a == 81 and camera)
        camera = nil
        destroys += 1
        return
    end
    if name == "PAD::DISABLE_CONTROL_ACTION" then blocked[b] = c return end
    if name == "PAD::GET_CONTROL_UNBOUND_NORMAL" or name == "PAD::GET_CONTROL_NORMAL" then
        assert(sig == "i32,u32->f32" and a == 0)
        local pair = axes[name] or {0,0}
        return if b == "INPUT_LOOK_LR" then pair[1] else pair[2]
    end
    unexpected = true
    error("Unexpected native " .. name)
end
local vise = {
    native = {call=mock, available=function() return ready end, handle_valid=function(p) return p > 0 end},
    input = {is_key_down=function(k) return keys[k] == true end, pad_axis=function(k) return axes[k] or 0 end},
    joaat=function(s) return s end, log=function(s) table.insert(logs, s) end,
    on_tick=function(fn) tick=fn end, on_unload=function(fn) unload=fn end,
    events={on=function(name,fn) assert(name=="vise.mods.restore_all") restore=fn end},
    ui={
        available=function() return overlay end,
        on_hud=function(fn) hud=fn end,
        viewport_size=function() if drawFault then error("HUD failure") end return w,h end,
        draw_rect=function() end,
        draw_text=function(_,_,str) table.insert(rows,str) end,
        draw_rect_outline=function(x,y,width,height) table.insert(outlines,{x,y,width,height}) end,
        draw_line=function(x,y,x1,y1) cx,cy = (x+x1)/2,(y+y1)/2 end,
    }
}
do
-- SCRIPT UNDER TEST
end

local function frame(dt, skipDraw)
    rows, outlines, blocked, cx, cy = {}, {}, {}, nil, nil
    tick(dt or 1/60)
    if not skipDraw then inHud = true hud() inHud = false end
    assert(not unexpected)
end
local function tap(key)
    keys[key]=true frame()
    keys[key]=false frame()
end
local F7, END, HOME, M = 0x76, 0x23, 0x24, 0x4D
local U, N = "PAD::GET_CONTROL_UNBOUND_NORMAL", "PAD::GET_CONTROL_NORMAL"
local function active()
    assert(camera and rendering == 81 and cx and #rows == 7, logs[#logs])
    assert(blocked.INPUT_ATTACK and blocked.INPUT_AIM and not blocked.INPUT_LOOK_LR)
end
local function stopped()
    assert(not camera and not rendering and not cx and creates==destroys)
end
frame()
assert(calls==0)
vehicle=true tap(F7) vehicle=false
dead=true tap(F7) dead=false
overlay=false tap(F7) overlay=true
refusal=true tap(F7) refusal=false
rendering=42 tap(F7) assert(rendering==42 and creates==0) rendering=nil
ready=false tap(F7) ready=true
print("PASS idle, unavailable, on-foot, overlay and camera guards")
keys[F7]=true frame() frame() keys[F7]=false frame()
active()
assert(cx==960 and cy==540 and camera.z==39 and creates==1)
axes[U]={0.5,0.25} axes[N]={-1,-1} frame()
assert(cx>960 and cy>540 and rows[2]:find("UNBOUND"))
axes[U]=nil tap(HOME)
assert(cx<960 and cy<540 and rows[2]:find("NORMAL"))
fault=U frame() assert(rows[7]:find("failed") and rows[2]:find("NORMAL")) fault=""
axes[N]=nil axes.RY=0.3 tap(HOME)
assert(cy<540 and rows[2]:find("PAD"))
axes.RY=nil tap(HOME)
for _=1,4 do tap(M) end
keys[0x4C]=true keys[0x4B]=true frame()
assert(cx>960 and cy>540 and rows[2]:find("KEYS"))
keys[0x4C]=false keys[0x4B]=false tap(M) tap(HOME)
w,h=3440,1440 frame() assert(cx==1720 and cy==720)
tap(0x59) tap(0xBB) axes[U]={1,1} frame()
assert(math.abs(cx-1720-64.8)<0.01 and cy<720)
for _=1,80 do frame() end
assert(cx==w and cy==0)
axes[U]=nil tap(0x59) tap(0xBD) tap(HOME)
print("PASS source priority, fallback, input diagnostics, keyboard, scaling, inversion and clamping")
keys[1]=true frame() axes[U]={-1,-1} frame()
assert(#outlines==1 and outlines[1][3]>0 and outlines[1][4]>0)
keys[1]=false axes[U]=nil frame() tap(2)
assert(rows[4]:find("L 1   R 1   Drag 1") and #outlines==1)
keys[0x44]=true keys[0x22]=true
for _=1,200 do frame() end
assert(camera.x==55 and camera.z==65)
keys[0x44]=false keys[0x22]=false tap(HOME)
assert(camera.x==10 and camera.z==39 and cx==1720)
keys[1]=true tap(END) stopped() assert(blocked.INPUT_ATTACK and not blocked.INPUT_MOVE_LR)
keys[1]=false frame() frame() assert(next(blocked)==nil)
print("PASS reverse drag, ping, pan and altitude bounds, reset, held button exit")
tap(F7) tap(F7) stopped()
tap(F7) restore() frame() stopped()
tap(F7) player=2 frame() stopped()
tap(F7) unload("reload") frame() stopped()
tap(F7) unload("removed") frame() stopped()
tap(F7) ready=false frame() ready=true frame() stopped()
tap(F7) drawFault=true frame() drawFault=false frame() stopped()
tap(F7) for _=1,44 do frame(0.05,true) end stopped()
tap(F7) fault="CAMERA::SET_CAM_COORD" tap(HOME) fault="" stopped()
fault="CAMERA::SET_CAM_ACTIVE" tap(F7) fault="" stopped()
tap(F7) local before=offCalls rendering=99
for _=1,40 do frame() end
assert(rendering==99 and offCalls==before and not camera and creates==destroys)
rendering=nil
tap(F7) local n=calls unload("shutdown") assert(n==calls)
print("PASS toggle, restore bus, player swap, reload, removal, native/HUD faults, camera takeover and shutdown")
