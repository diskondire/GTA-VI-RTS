-- No VISE runtime required. Simulate rendered frames separately from script ticks.
local keys, logs, axes, blocked = {}, {}, {}, {}
keys[0x42]=true -- Hold B through F2 to inspect the original diagnostic rows.
local player, vehicle, dead = 1, false, false
local camera, rendering, creates, destroys, offCalls = nil, nil, 0, 0, 0
local ready, overlay, refusal, fault, drawFault = true, true, false, "", false
local cameraId, ignoreRestore, ignoreDestroy = 81, false, false
local tick, hud, unload, restore, motion, lease
local cx, cy, w, h, rows, outlines = nil, nil, 1920, 1080, {}, {}
local inHud, calls, unexpected = false, 0, false
local icons,bars={},{}
-- TERRAIN MOCK
-- UNIT MOCK
local function mock(name, sig, ...)
    calls += 1
    if inHud or not ready then unexpected = true error("wrong thread or offline") end
    if name == fault then error("simulated failure") end
    local a,b,c,d,e,f,g,i,j,k = ...
    if name=="GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION" then
        signature(sig,"buf,buf->")
        buffer.writei32(a,0,w) buffer.writei32(b,0,h)
        return
    end
    if actorNatives[name] and not (a==player and (name=="ENTITY::GET_ENTITY_COORDS"
        or name=="ENTITY::IS_ENTITY_DEAD" or name=="PED::IS_PED_IN_ANY_VEHICLE")) then
        return actorNatives[name](sig,...)
    end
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
        world.pitch,world.yaw=e,g
        camera = {x=b,y=c,z=d}
        return cameraId
    end
    if name == "CAMERA::DOES_CAM_EXIST" then return camera ~= nil end
    if name == "CAMERA::IS_CAM_RENDERING" then return rendering == a end
    if name == "CAMERA::SET_CAM_ACTIVE" then assert(a == cameraId) return end
    if name == "CAMERA::SET_CAM_COORD" then camera = {x=b,y=c,z=d} return end
    if name == "CAMERA::SET_CAM_ROT" then
        assert(sig=="i32,v3,i32,b->" and a==cameraId and c==0 and e==2 and f==false)
        world.pitch,world.yaw=b,d
        return
    end
    if name == "CAMERA::RENDER_SCRIPT_CAMS" then
        if not a then offCalls += 1 end
        if not a and ignoreRestore then return end
        rendering = if a then cameraId else nil
        return
    end
    if name == "CAMERA::DESTROY_CAM" then
        if a ~= cameraId or not camera or rendering == a then unexpected=true error("unsafe destroy") end
        if ignoreDestroy then return end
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
    if terrainNatives[name] then return terrainNatives[name](sig, ...) end
    unexpected = true
    error("Unexpected native " .. name)
end
local vise = {
    native = {call=mock, available=function() return ready end, handle_valid=function(p)
        if type(p) == "string" then return #p==16 and p~=string.rep("\0",16) end
        return p > 0
    end},
    input = {is_key_down=function(k) return keys[k] == true end, pad_axis=function(k) return axes[k] or 0 end},
    joaat=function(s) return groupKeys[s] or s end, log=function(s) table.insert(logs, s) end,
    on_tick=function(fn) tick=fn end, on_unload=function(fn) unload=fn end,
    events={
        on=function(name,fn)
            if name=="rts03.pointer.delta" then motion=fn
            else assert(name=="vise.mods.restore_all") restore=fn end
        end,
        emit=function(name,value)
            assert(not inHud and name=="rts03.pointer.active")
            lease=value
        end,
    },
    ui={
        available=function() return overlay end,
        on_hud=function(fn) hud=fn end,
        viewport_size=function() if drawFault then error("HUD failure") end return w,h end,
        draw_rect=function(x,y,width,height,r,g,b)
            if width==4 and height==4 then world.marker={x=x+2,y=y+2} end
            if width==10 and height==10 then table.insert(icons,{x=x+5,y=y+5,r=r,b=b}) end
            if height==4 and width~=4 then table.insert(bars,width) end
        end,
        draw_text=function(_,_,str) table.insert(rows,str) end,
        draw_rect_outline=function(x,y,width,height) table.insert(outlines,{x,y,width,height}) end,
        draw_line=function(x,y,x1,y1) cx,cy = (x+x1)/2,(y+y1)/2 end,
    }
}
local modules={}
local kit={state={faults=0},mode="record"}
modules.ui_kit_draw=kit
function kit.backend() return kit.mode end
function kit.set_screen(x,y) kit.w=x*1080/y end
function kit.width() return kit.w end
function kit.height() return 1080 end
function kit.begin_frame() assert(not inHud) kit.n=0 end
function kit.end_frame() assert(not inHud) end
function kit.count() return kit.n end
function kit.rect(x,y,width,height)
    assert(not inHud)
    kit.n+=1
    vise.ui.draw_rect(x,y,width,height,1,1,1)
end
function kit.frame(x,y,width,height) kit.n+=4 assert(not inHud) vise.ui.draw_rect_outline(x,y,width,height) end
function kit.line(x,y,x2,y2) kit.n+=1 assert(not inHud) vise.ui.draw_line(x,y,x2,y2) end
function kit.text(label,x,y) kit.n+=#string.gsub(label," ","") assert(not inHud) vise.ui.draw_text(x,y,label) end
local function require(name)
    return assert(modules[name],name)
end
-- LIBRARIES
local Terrain = require("rts_terrain")
do
local pictures={}
for name,uv in modules.rts_symbols do pictures[uv[1]+uv[2]*2048]=name end
function kit.picture() return {} end
function kit.image(_,_,_,_,_,_,uv)
    assert(not inHud)
    kit.n+=1
    local word=pictures[uv[1]*2048+uv[2]*1024*2048]
    assert(word)
    table.insert(rows,word)
end
-- SCRIPT UNDER TEST
end

local function frame(dt, skipDraw)
    world.marker=nil
    icons,bars={},{}
    rows, outlines, blocked, cx, cy = {}, {}, {}, nil, nil
    tick(dt or 1/60)
    if not skipDraw then inHud = true hud() inHud = false end
    assert(not unexpected)
end
local function tap(key)
    keys[key]=true frame()
    keys[key]=false frame()
end
local F2, END, HOME, M = 0x71, 0x23, 0x24, 0x4D
local U, N = "PAD::GET_CONTROL_UNBOUND_NORMAL", "PAD::GET_CONTROL_NORMAL"
local function active()
    assert(camera and rendering == cameraId and cx and #rows == 11, logs[#logs])
    assert(blocked.INPUT_ATTACK and blocked.INPUT_AIM and not blocked.INPUT_LOOK_LR)
end
local function stopped()
    assert(not camera and not rendering and not cx and creates==destroys, logs[#logs])
end
frame()
assert(calls==0)
tap(0x76) stopped()
motion({dx=500,dy=500})
tap(F2) active()
assert(lease and cx==960 and cy==540)
motion({dx=80,dy=25}) motion({dx=20,dy=-15})
axes[U]={1,1} frame()
assert(math.abs(cx-1060)<0.01 and math.abs(cy-550)<0.01 and rows[2]:find("MOUSE"))
motion({dx=0/0,dy=1}) motion({dx=10000,dy=0}) frame()
assert(math.abs(cx-1060)<0.01 and math.abs(cy-550)<0.01)
axes[U]=nil keys[0x4A]=true frame() keys[0x4A]=false
assert(cx<1060 and rows[2]:find("KEYS"))
tap(END) stopped() assert(not lease)
creates,destroys,offCalls=0,0,0
print("PASS GameInput mouse lease, relative deltas, duplicate suppression, invalid events and AUTO keys")
vehicle=true tap(F2) vehicle=false
dead=true tap(F2) dead=false
overlay=false tap(F2) overlay=true
refusal=true tap(F2) refusal=false
rendering=42 tap(F2) assert(rendering==42 and creates==0) rendering=nil
ready=false tap(F2) ready=true
print("PASS idle, unavailable, on-foot, overlay and camera guards")
keys[F2]=true frame() frame() keys[F2]=false frame()
active()
assert(cx==960 and cy==540 and camera.z==39 and creates==1)
axes[U]={0.5,0.25} axes[N]={-0.5,-0.5} frame()
assert(cx>960 and cy>540 and rows[2]:find("UNBOUND"))
axes[N]={-0.55,-0.55} frame() assert(rows[2]:find("UNBOUND"))
axes[N]={-1,-1} frame() assert(rows[2]:find("NORMAL"))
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
print("PASS strongest source, near ties, fallback, keyboard, scaling, inversion and clamping")
axes[U]={0,0.002} axes[N]={0.5,0} frame()
assert(cx>1720 and cy==720 and rows[2]:find("NORMAL"))
axes[N]=nil axes.RX=0.035 tap(HOME)
assert(cx==1720 and cy==720)
axes.RX=nil axes[U]={1.2,0.002} frame()
assert(math.abs(cx-1720-32.4)<0.01 and cy==720)
axes[U]={math.huge,0/0} axes[N]={-0.25,0} frame()
assert(rows[7]:find("failed") and rows[2]:find("NORMAL"))
axes[U],axes[N]=nil,nil
tap(HOME)
print("PASS noise rejection, oversized axis saturation and invalid sample handling")

-- Model a constant stick deflection and equal total relative movement.
local function sweep(hz, relative)
    tap(HOME)
    axes[U]={if relative then 12/hz else 0.2,0}
    for _=1,hz do frame(1/hz) end
    axes[U]=nil
    assert(math.abs(cx-w/2-h*0.2*1.35)<0.01, "inconsistent displacement at "..hz)
end
for _, hz in {15,30,60,120,144} do sweep(hz,false) end
tap(0x54) assert(rows[7]:find("DELTA"))
for _, hz in {15,30,60,120,144} do sweep(hz,true) end
tap(HOME) axes.RX=0.25 frame(1/30)
assert(math.abs(cx-w/2-h*0.25*1.35/30)<0.01)
axes.RX=nil tap(0x54) tap(HOME)
print("PASS RATE and DELTA at 15/30/60/120/144 Hz, pad timing independent")
keys[1]=true frame() axes[U]={-1,-1} frame()
assert(#outlines==1 and outlines[1][3]>0 and outlines[1][4]>0)
keys[1]=false axes[U]=nil frame() tap(2)
assert(rows[4]:find("L 1   R 1   Drag 1") and #outlines==1)
local function renderOnly()
    inHud=true rows={} hud() inHud=false
    assert(not unexpected)
end
-- A full press and release seen by HUD only, then one held across both callbacks.
keys[1]=true keys[2]=true renderOnly() renderOnly()
keys[1]=false keys[2]=false renderOnly() frame()
assert(rows[4]:find("L 2   R 2   Drag 1"))
keys[1]=true keys[2]=true renderOnly() frame() frame()
keys[1]=false keys[2]=false frame()
assert(rows[4]:find("L 3   R 3   Drag 1"))
print("PASS between-tick clicks and no duplicate HUD or tick presses")
keys[0x44]=true keys[0x22]=true
for _=1,200 do frame() end
assert(camera.x>100 and camera.z==65 and fake.focus)
keys[0x44]=false keys[0x22]=false tap(HOME)
assert(camera.x==10 and camera.z==39 and cx==1720)
keys[1]=true tap(END) stopped() assert(blocked.INPUT_ATTACK and not blocked.INPUT_MOVE_LR)
keys[1]=false frame() frame() assert(next(blocked)==nil)
print("PASS reverse drag, ping, cross-map pan and altitude bounds, reset, held button exit")
tap(F2) tap(F2) stopped()
tap(F2) restore() frame() stopped()
tap(F2) player=2 frame() stopped()
tap(F2) unload("reload") frame() stopped()
tap(F2) unload("removed") frame() stopped()
tap(F2) ready=false frame() ready=true frame() stopped()
tap(F2) drawFault=true frame() drawFault=false frame() stopped()
tap(F2) for _=1,44 do frame(0.05,true) end stopped()
tap(F2) fault="CAMERA::SET_CAM_COORD" tap(HOME) fault="" stopped()
fault="CAMERA::SET_CAM_ACTIVE" tap(F2)
assert(camera and not rendering and not cx)
fault="" frame() stopped()
tap(F2) local before=offCalls rendering=99
for _=1,40 do frame() end
assert(rendering==99 and offCalls==before and not camera and creates==destroys)
rendering=nil
print("PASS toggle, restore bus, player swap, reload, removal, native/HUD faults and camera takeover")

local function verifyExit(trigger)
    tap(F2) active()
    keys[1],keys[2]=true,true
    trigger()
    stopped()
    assert(blocked.INPUT_ATTACK and blocked.INPUT_AIM)
    frame() assert(blocked.INPUT_ATTACK and not blocked.INPUT_MOVE_LR)
    keys[1]=false frame() assert(blocked.INPUT_AIM)
    keys[2]=false frame() frame() assert(next(blocked)==nil)
end
verifyExit(function() player+=1 frame() end)
verifyExit(function() vehicle=true frame() vehicle=false end)
verifyExit(function() restore() frame() end)
verifyExit(function() fault="CAMERA::SET_CAM_COORD" keys[HOME]=true frame() keys[HOME]=false fault="" end)
verifyExit(function()
    for _=1,44 do frame(0.05,true) if not camera then break end end
end)
print("PASS attack and aim suppressed on the exit tick and through final release")

cameraId=0 tap(F2) active() tap(END) stopped() cameraId=81
local ownerQuery="CAMERA::IS_CAM_RENDERING"
local restoreCall="CAMERA::RENDER_SCRIPT_CAMS"
tap(F2) before=offCalls rendering=99 fault=ownerQuery tap(END)
assert(camera and rendering==99 and offCalls==before)
fault="" frame() assert(not camera and rendering==99 and offCalls==before)
rendering=nil
tap(F2) before=offCalls fault=restoreCall tap(END)
assert(camera and rendering==81)
rendering=99 fault="" frame()
assert(not camera and rendering==99 and offCalls==before)
rendering=nil
print("PASS zero ID, unknown ownership and foreign camera takeover during retry")

for _, failure in {"CAMERA::DOES_CAM_EXIST",ownerQuery,restoreCall,
    "CAMERA::SET_CAM_ACTIVE","CAMERA::DESTROY_CAM"} do
    tap(F2) active() before=offCalls fault=failure tap(END)
    assert(camera and not cx)
    fault="" frame() stopped() assert(offCalls==before+1)
end
tap(F2) ignoreRestore=true tap(END)
assert(camera and rendering==81)
ignoreRestore=false frame() stopped()
tap(F2) ignoreDestroy=true tap(END)
assert(camera and not rendering)
ignoreDestroy=false frame() stopped()
tap(F2) fault=restoreCall tap(END)
for _=1,6 do frame() end
local idle=calls
frame() assert(calls==idle and rows[1]:find("pending"))
local count=creates
tap(F2) assert(creates==count and camera and not cx)
for _=1,6 do frame() end
fault="" tap(END) stopped()
print("PASS bounded camera cleanup, retry after native failure or no-op, lockout and manual recovery")
do
-- TERRAIN TESTS
end
do
-- UNIT TESTS
end
do
-- BATTLE TESTS
end
overlay=false kit.mode="game" w,h=2560,1440
tap(F2)
assert(camera and cx==960 and cy==540 and #rows==6 and rows[1]:find("F2"))
tap(2) assert(world.marker and rows[3]:find("XYZ"))
axes[U]={1,0} frame(0.1) axes[U]=nil
tap(0x31) tap(1)
for _=1,9 do frame(0.1) end
assert(#icons==1 and rows[5]:find("Blue 1"),rows[6])
kit.state.skipped=true
for _=1,25 do frame(0.1) end
stopped() assert(not next(fake.actors))
kit.state.skipped=false overlay=true
print("PASS F2 only, no-overlay game sprite HUD, pointer, terrain, unit, watchdog and cleanup")
-- Exercise the same regions drawn for the player using the GameInput path.
do
    keys[0x42]=nil
    overlay=false
    local function frames(n)
        for _=1,n do frame(0.1) end
    end
    local function click(x,y,right)
        motion({dx=x-cx,dy=y-cy}) frame()
        assert(math.abs(cx-x)<0.1 and math.abs(cy-y)<0.1)
        tap(if right then 2 else 1)
    end
    local function has(text)
        return table.find(rows,text)~=nil
    end
    tap(F2) frames(2)
    assert(has("CREATE") and has("CONTROLS"),table.concat(rows,"+"))
    fake.loaded=true fake.ground=5
    assert(has("LOCATIONS") and has("NORTH FIELD") and kit.n<340)
    tap(0x48) assert(has("0   Transport") and kit.n<350,kit.n)
    tap(0x48)
    click(146,743) frames(10)
    assert(fake.focus and fake.focus.y>4600 and has("SET FIELD"))
    click(90,922) frames(4)
    assert(table.concat(rows):find("Location pinned"))
    click(1740,752) frames(3)
    assert(has("SCOUT") and math.abs(camera.x+5584.05)<0.1)
    tap(HOME) frames(2)
    assert(not fake.focus and camera.x==10)
    click(215,922) frames(8)
    assert(fake.focus and fake.focus.y>4600)
    tap(HOME) frames(2)
    fake.loaded=nil fake.ground=nil
    assert(not next(fake.actors) and not fake.focus)
    print("PASS camera-only location buttons, pin, return, contextual help and panel budget")
    click(1700,153)
    click(1840,153,true)
    assert(not world.marker and not next(fake.actors))
    click(720,450) frames(10)
    assert(has("EDIT") and has("01"),table.concat(rows,"+"))
    click(110,155) frames(20)
    assert(table.concat(rows):find("01 SELECTED"))
    click(1800,591) frames(5)
    assert(not next(fake.actors))
    click(1830,318) frames(140)
    assert(has("EDIT") and has("05"))
    local cost=kit.n
    keys[0x10]=true tap(0x43) keys[0x10]=nil
    local orbitX=camera.x
    frames(6) assert(math.abs(camera.x-orbitX)>0.05 and camera.z<39 and has("FOLLOW CAM"))
    keys[0x10]=true tap(0x48) keys[0x10]=nil frames(2)
    assert(not has("CREATE") and kit.n<120,kit.n)
    local issued=fake.issued
    tap(1) tap(2) frames(6) assert(not world.marker and fake.issued==issued)
    keys[0x10]=true tap(0x48) keys[0x10]=nil frames(2) assert(has("CREATE"))
    tap(HOME) frames(4)
    assert(camera.z==39 and camera.x==10)
    click(110,117) frames(20)
    assert(table.concat(rows):find("05 SELECTED"))
    print("INFO default 5v5 sprites "..cost.." / selected "..kit.n)
    click(113,751) frames(8)
    local trackX=camera.x
    frames(16)
    assert(trackX<10 and math.abs(camera.x-trackX)<0.8,"squad tracking did not converge")
    keys[0x44]=true frames(5) keys[0x44]=nil
    local held=camera.x
    frames(5)
    assert(camera.x==held,"pan must cancel tracking")
    tap(HOME) frames(2)
    print("PASS cinematic orbit, clean view mouse suppression, selected follow, WASD and Home release")
    click(1750,530) frames(3)
    assert(has("HOLD"))
    click(1750,530) frames(18)
    assert(has("RESUME"))
    click(1750,591) frames(4)
    click(1830,380) frames(450)
    assert(has("20") and has("1/4"),table.concat(rows,"+"))
    click(246,118)
    assert(has("2/4"))
    click(110,116) frames(20)
    assert(table.concat(rows):find("20 SELECTED"))
    assert(kit.n<=340,kit.n)
    print("INFO default selected 20v20 sprites "..kit.n)
    keys[0x10]=true tap(0x48) keys[0x10]=nil
    assert(not has("CREATE"))
    click(960,1030)
    assert(has("CREATE"))
    tap(0x48) assert(has("CONTROLS"))
    tap(0x08) frames(5)
    assert(not next(fake.actors)) tap(END) stopped()
    overlay=true
    print("PASS sprite editor input, roster, paging, panel consumption, presets, battle and clean view")
end
tap(F2) local n=calls unload("shutdown") assert(n==calls)
print("PASS shutdown without native calls")
