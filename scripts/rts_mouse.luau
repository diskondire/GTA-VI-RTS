-- GTA VI RTS | infantry experiment 03 | VISE 1.0.0, GTA VI 1.0.2.1
-- F2 toggles. End exits. Game mutations stay on the script thread.
local call = vise.native.call
local Terrain = require("rts_terrain")
local Roster = require("rts_roster")
local Battle = require("rts_battle")
local field = Roster.new()
local overlay = vise.ui
local ui = overlay
-- Frame generation can disable the in-process overlay. VISE's bundled
-- sprite backend runs exclusively on script ticks, in 1080-high UI units.
local hasKit,kit=pcall(require,"ui_kit_draw")
local sprites={}
local function color(r,g,b,a) return {r*255,g*255,b*255,a} end
function sprites.viewport_size() return kit.width(),kit.height() end
function sprites.draw_rect(x,y,w,h,r,g,b,a)
    kit.rect(x,y,w,h,color(r,g,b,a))
end
function sprites.draw_rect_outline(x,y,w,h,r,g,b,a,_,weight)
    kit.frame(x,y,w,h,weight,color(r,g,b,a))
end
function sprites.draw_line(x,y,x2,y2,r,g,b,a,weight)
    kit.line(x,y,x2,y2,weight,color(r,g,b,a))
end
function sprites.draw_text(x,y,label,r,g,b,a)
    kit.text(label,x,y,{size=17,color=color(r,g,b,a),max_width=398})
end
local function spriteScreen()
    local w,h=buffer.create(8),buffer.create(8)
    call("GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION","buf,buf->",w,h)
    local width,height=buffer.readi32(w,0),buffer.readi32(h,0)
    assert(width>=320 and height>=200 and width<=16384 and height<=16384,"Invalid screen size")
    kit.set_screen(width,height)
end
local function chooseHud()
    ui=overlay
    if overlay.available() then return true end
    if not hasKit then return false end
    spriteScreen()
    kit.begin_frame(0)
    kit.end_frame()
    if kit.backend()~="game" then return false end
    ui=sprites
    return true
end
local down = vise.input.is_key_down
local hash = vise.joaat
local cameraType = hash("DEFAULT_SCRIPTED_CAMERA")
local lookX, lookY = hash("INPUT_LOOK_LR"), hash("INPUT_LOOK_UD")
local sources = {"AUTO", "UNBOUND", "NORMAL", "PAD", "KEYS"}
local mode, gain, flip = 1, 1, 1
local deltaLook = false
local session = nil
local pending = nil
local pitch = math.rad(-72)
local terrain = Terrain.new(pitch)
local function projectUnit(p)
    return Terrain.unit(terrain,p)
end
local MAX_ATTEMPTS = 4
local restore, releaseGuard = false, false
local previous = {}
local function pressed(key)
    local held, was = down(key), previous[key]
    previous[key] = held
    return held and not was, held
end

local function axis(plus, minus)
    return (if down(plus) then 1 else 0) - (if down(minus) then 1 else 0)
end

local function log(message)
    vise.log("[RTS Mouse] " .. message)
end

-- The runner may consume raw motion without populating either look axis.
-- The optional VISE plugin supplies relative motion, never keyboard or clicks.
local function requestMouse(active)
    if vise.events.emit then pcall(vise.events.emit,"rts03.pointer.active",active) end
end

vise.events.on("rts03.pointer.delta",function(delta)
    local s=session
    if not s or mode~=1 or type(delta)~="table" then return end
    local dx,dy=delta.dx,delta.dy
    if type(dx)~="number" or type(dy)~="number"
        or not (math.abs(dx)<=8192 and math.abs(dy)<=8192) then return end
    if not s.connected then log("GameInput connected") s.connected=true end
    s.rawX+=dx
    s.rawY+=dy
end)

-- The trainer leaves LOOK_LR/UD readable while suppressing gameplay actions.
local controls, mouseControls = {}, {}
for _, name in {"ATTACK", "ATTACK2", "AIM", "MELEE_ATTACK_LIGHT", "MELEE_ATTACK_HEAVY"} do
    table.insert(mouseControls, hash("INPUT_" .. name))
end
for _, name in {
    "MOVE_LR", "MOVE_UD", "MOVE_UP_ONLY", "MOVE_DOWN_ONLY", "MOVE_LEFT_ONLY",
    "MOVE_RIGHT_ONLY", "RELOAD", "COVER", "CONTEXT", "ENTER", "JUMP", "SPRINT", "DUCK",
} do
    table.insert(controls, hash("INPUT_" .. name))
end

local function suppress(list)
    for _, control in list do
        call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, true)
    end
end

local function summary(s)
    return string.format("peak U %.4f/%.4f N %.4f/%.4f pad %.4f/%.4f | L %d R %d drags %d",
        s.upx, s.upy, s.npx, s.npy, s.ppx, s.ppy, s.lefts, s.rights, s.drags)
end

-- Recheck ownership on EVERY attempt. An unknown answer must never cause a
-- global camera switch. Keep the handle until it is confirmed gone.
local function releaseCamera(cam)
    local exists = call("CAMERA::DOES_CAM_EXIST", "i32->b", cam)
    if exists ~= true then return exists == false end
    local ours = call("CAMERA::IS_CAM_RENDERING", "i32->b", cam)
    if ours == true then
        call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->",
            false, false, 0, true, false, 0)
        ours = call("CAMERA::IS_CAM_RENDERING", "i32->b", cam)
    end
    if ours ~= false then return false end
    call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, false)
    call("CAMERA::DESTROY_CAM", "i32,b->", cam, false)
    return call("CAMERA::DOES_CAM_EXIST", "i32->b", cam) == false
end

local function retryCleanup()
    local p = pending
    if not p or p.attempts >= MAX_ATTEMPTS then return end
    p.attempts += 1
    local ok, result = pcall(releaseCamera, p.cam)
    if ok and result then
        pending = nil
        log("OFF " .. p.reason .. " | cleanup attempts " .. p.attempts)
    elseif p.attempts == MAX_ATTEMPTS then
        log("WARNING: camera cleanup pending. Tap End to retry")
    elseif p.attempts == 1 then
        log("Retrying camera cleanup: " .. tostring(result))
    end
end

local function stop(reason)
    local s = session
    if not s then return end
    session = nil
    requestMouse(false)
    Terrain.clear(terrain)
    releaseGuard = down(1) or down(2)
    pending = {cam = s.cam, reason = reason, attempts = 0}
    log(sources[mode] .. " last " .. s.source .. " | " .. summary(s))
    retryCleanup()
    Roster.reset(field)
    Roster.drain(field,0)
end

local function playable(ped)
    return vise.native.handle_valid(ped)
        and not call("ENTITY::IS_ENTITY_DEAD", "h->b", ped)
        and not call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, true,false,false)
        and not call("CAMERA::IS_SCREEN_FADED_OUT", "->b")
end

-- North up. Keep the aim point centered when changing altitude.
local function cameraPosition(s)
    return s.x + s.east, s.y + s.north - s.height / math.tan(-pitch), s.z + s.height
end

local function start()
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not playable(ped) or not call("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b") then
        log("Start on foot in normal gameplay with other cameras off")
        return
    end
    if not chooseHud() then
        log("No HUD bridge available")
        return
    end
    local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    local s = {
        ped = ped, x = x, y = y, z = z, east = 0, north = 0, height = 34,
        u = 0.5, v = 0.5, aspect = 16/9, left = down(1), right = down(2),
        lefts = 0, rights = 0, drags = 0, ping = 0, source = "WAIT",
        ux = 0, uy = 0, nx = 0, ny = 0, px = 0, py = 0,
        upx = 0, upy = 0, npx = 0, npy = 0, ppx = 0, ppy = 0,
        age = 0, hudGap = 0, screen = {}, rawX=0, rawY=0, renew=0,
    }
    local cx, cy, cz = cameraPosition(s)
    local cam = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32",
        cameraType, cx, cy, cz, pitch, 0, 0, 50, true, 2)
    if type(cam) ~= "number" or cam < 0 then
        log("Camera creation refused")
        return
    end
    s.cam = cam
    session = s
    suppress(mouseControls)
    -- A nonnegative ID (including zero) still needs an existence check.
    if not call("CAMERA::DOES_CAM_EXIST", "i32->b", cam) then
        session = nil
        log("Camera creation refused")
        return
    end
    call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
    suppress(controls)
    call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
    log("ON " .. sources[mode] .. (if ui==sprites then " | game sprites" else " | overlay") .. " | F2 or End to exit")
end

local function pan(s, dt)
    local dx, dy = axis(0x44, 0x41), axis(0x57, 0x53) -- D/A, W/S
    local zoom = axis(0x22, 0x21) -- PgDn/PgUp
    if pressed(0x24) then -- Home
        s.east, s.north, s.height = 0, 0, 34
        s.u, s.v, s.dragU, s.ping = 0.5, 0.5, nil, 0
    elseif dx ~= 0 or dy ~= 0 or zoom ~= 0 then
        s.height = math.clamp(s.height + zoom * 22 * dt, 16, 60)
        local step = dt * s.height * 0.58 / math.sqrt(math.max(1, dx*dx + dy*dy))
        local x, y = s.east + dx * step, s.north + dy * step
        local scale = math.max(1, math.sqrt(x*x + y*y) / 45)
        s.east, s.north = x / scale, y / scale
    else
        return
    end
    local x, y, z = cameraPosition(s)
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", s.cam, x, y, z, false)
    return true
end

local function sample(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return math.clamp(value, -1, 1)
end

local function look(name, key)
    local ok, value = pcall(call, name, "i32,u32->f32", 0, key)
    return if ok then sample(value) else nil
end

local function filtered(value, deadzone)
    return if math.abs(value) > deadzone then value else 0
end

-- Keep both axes from one source. Retain the current source through near ties
-- so duplicate look and virtual stick signals cannot alternate every frame.
local function strength(s, index, x, y)
    return math.max(math.abs(x), math.abs(y)) * (if s.pick == index then 1.2 else 1)
end

local function pointer(s, dt)
    local mx,my=s.rawX,s.rawY
    s.rawX,s.rawY=0,0
    if mode==1 then
        if s.age>=s.renew then
            s.renew=s.age+0.6
            requestMouse(true)
        end
        if mx~=0 or my~=0 then
            if not s.movedMouse then log("GameInput movement received") s.movedMouse=true end
            s.source,s.pick="MOUSE",nil
            local scale=gain/1080
            s.u=math.clamp(s.u+mx*scale/s.aspect,0,1)
            s.v=math.clamp(s.v+my*scale*flip,0,1)
            s.mouseUntil=s.age+0.1
            return
        end
        -- Give the physical keyboard priority over a runner mapping the
        -- same keys to a stick. This fallback always works in AUTO.
        local dx,dy=axis(0x4C,0x4A),axis(0x4B,0x49)
        if dx~=0 or dy~=0 then
            local distance=gain*dt*(if down(0x10) then 0.12 else 0.65)
            s.source,s.pick="KEYS",nil
            s.u=math.clamp(s.u+dx*distance/s.aspect,0,1)
            s.v=math.clamp(s.v+dy*distance*flip,0,1)
            return
        end
        if s.mouseUntil and s.age<s.mouseUntil then return end
    end
    local ux = look("PAD::GET_CONTROL_UNBOUND_NORMAL", lookX)
    local uy = look("PAD::GET_CONTROL_UNBOUND_NORMAL", lookY)
    local nx = look("PAD::GET_CONTROL_NORMAL", lookX)
    local ny = look("PAD::GET_CONTROL_NORMAL", lookY)
    s.failedU, s.failedN = not (ux and uy), not (nx and ny)
    s.ux, s.uy, s.nx, s.ny = ux or 0, uy or 0, nx or 0, ny or 0
    s.px = sample(vise.input.pad_axis("RX")) or 0
    s.py = -(sample(vise.input.pad_axis("RY")) or 0) -- pad Y is positive up
    s.upx, s.upy = math.max(s.upx, math.abs(s.ux)), math.max(s.upy, math.abs(s.uy))
    s.npx, s.npy = math.max(s.npx, math.abs(s.nx)), math.max(s.npy, math.abs(s.ny))
    s.ppx, s.ppy = math.max(s.ppx, math.abs(s.px)), math.max(s.ppy, math.abs(s.py))
    local lookDeadzone = 0.01
    ux, uy = filtered(s.ux, lookDeadzone), filtered(s.uy, lookDeadzone)
    nx, ny = filtered(s.nx, lookDeadzone), filtered(s.ny, lookDeadzone)
    local px, py = filtered(s.px, 0.04), filtered(s.py, 0.04)
    local pick = mode
    if mode == 1 then
        local best = strength(s, 2, ux, uy)
        pick = 2
        local normal = strength(s, 3, nx, ny)
        if normal > best then best, pick = normal, 3 end
        if strength(s, 4, px, py) > best then pick = 4 end
    end
    local dx, dy = 0, 0
    if pick == 2 then dx, dy = ux, uy
    elseif pick == 3 then dx, dy = nx, ny
    elseif pick == 4 then dx, dy = px, py
    elseif pick == 5 then dx, dy = axis(0x4C, 0x4A), axis(0x4B, 0x49) end -- L/J, K/I
    if dx == 0 and dy == 0 then s.pick = nil return end
    s.pick, s.source = pick, sources[pick]
    -- A relative displacement already includes time. Match RATE at 60 Hz.
    local step = if deltaLook and pick <= 3 then 1/60 else dt
    local distance = gain * step * 1.35
    s.u = math.clamp(s.u + dx * distance / s.aspect, 0, 1)
    s.v = math.clamp(s.v + dy * distance * flip, 0, 1)
end

-- Shared button state prevents counting a press twice when both callbacks see it.
local function clicks(s)
    local left, right = down(1), down(2)
    if left and not s.left then
        s.dragU, s.dragV = s.displayU or s.u, s.displayV or s.v
        s.dragSide = s.spawn
        s.lefts += 1
    elseif not left and s.dragU then
        local u,v=s.displayU or s.u,s.displayV or s.v
        local drag=math.max(math.abs(s.dragU-u)*s.aspect,math.abs(s.dragV-v))>0.006
        if drag then
            s.drags += 1
        end
        if s.displayU then
            s.pickLeft={x0=s.dragU,y0=s.dragV,u=u,v=v,w=s.viewportWidth,h=s.viewportHeight,
                screen=s.screen,drag=drag,side=s.dragSide}
        end
        s.dragU = nil
    end
    if right and not s.right then
        s.rights += 1
        -- Snapshot the pointer the player saw, including HUD-only presses.
        if s.displayU then
            s.click = {u=s.displayU, v=s.displayV, w=s.viewportWidth, h=s.viewportHeight,
                screen=s.screen}
            s.ping, s.pingU, s.pingV = 0.25, s.displayU, s.displayV
        end
    end
    s.left, s.right = left, right
end

local function commands(s)
    local reset=pressed(0x08) -- Backspace
    local fight=pressed(0x20) -- Space
    if reset or field.cleaning then
        if reset then Roster.reset(field) end
        s.spawn,s.pickLeft,s.click,s.dragU,s.ping=nil,nil,nil,nil,0
        Terrain.clear(terrain)
        return
    end
    if fight then
        if not field.fighting and ((terrain.probe and terrain.probe.side and not terrain.probe.discard)
            or (terrain.queued and terrain.queued.side) or (s.pickLeft and s.pickLeft.side)) then
            field.status="Wait for spawn"
            return
        end
        s.spawn,s.pickLeft,s.click,s.dragU=nil,nil,nil,nil
        Terrain.clear(terrain)
        Battle.toggle(field)
        return
    end
    local left=s.pickLeft
    s.pickLeft=nil
    if left then
        if left.side and not left.drag and not field.fighting then
            if not s.click then s.click=left end
        else
            Battle.select(field,left)
            log((if left.drag then "Box" else "Click").." selected "..#Battle.squad(field))
        end
    end
    local c=s.click
    if c and not c.side then
        c.squad=Battle.squad(field)
        if #c.squad>0 then
            local target=Battle.hit(c.screen,c.u,c.v,c.w,c.h)
            if target then
                Terrain.clear(terrain)
                Battle.target(field,c.squad,target)
                s.click=nil
                if field.fighting then s.spawn=nil end
            end
        end
    end
end

local function tick(dt)
    local toggle = pressed(0x71) -- F2
    local exit, endHeld = pressed(0x23)
    if not vise.native.available() then
        if session then restore = true end
        return
    end
    local s = session
    dt = math.clamp(dt, 0, 0.1)
    -- A cancelled query can outlive the camera. Drain without issuing another.
    if not s and terrain.probe then Terrain.tick(terrain,nil,nil,dt) end
    -- Block fire before every possible exit, even player loss or a failed query.
    if s or releaseGuard then
        suppress(mouseControls)
        if releaseGuard then releaseGuard = down(1) or down(2) end
    end
    if not s and field.cleaning then
        if exit or toggle then Roster.reset(field) end
        Roster.drain(field,dt)
    end
    if pending then
        if restore or exit or toggle then pending.attempts = 0 end
        restore = false
        retryCleanup()
        return
    end
    if restore or endHeld or (toggle and s) then
        restore = false
        stop("exit")
        return
    end
    if not s then
        if toggle and not releaseGuard and not field.cleaning then start() end
        return
    end
    s.age += dt
    s.hudGap += dt
    if s.hudGap > 2 then stop("HUD not drawing") return end
    if not call("CAMERA::DOES_CAM_EXIST", "i32->b", s.cam)
        or (s.age > 0.5 and not call("CAMERA::IS_CAM_RENDERING", "i32->b", s.cam)) then
        stop("camera lost")
        return
    end
    if call("PLAYER::PLAYER_PED_ID", "->h") ~= s.ped or not playable(s.ped) then
        stop("player changed or unavailable")
        return
    end
    suppress(controls)
    if pressed(0x4D) then -- M
        mode = mode % #sources + 1
        requestMouse(false)
        s.renew,s.rawX,s.rawY=0,0,0
        s.pick, s.source = nil, "WAIT"
        log("mode " .. sources[mode] .. " | " .. summary(s))
    end
    if pressed(0x54) then -- T
        deltaLook = not deltaLook
        log(if deltaLook then "Look timing DELTA" else "Look timing RATE")
    end
    if pressed(0x59) then flip = -flip end -- Y
    if pressed(0xBB) then gain = math.min(32, gain * 2) end
    if pressed(0xBD) then gain = math.max(0.125, gain / 2) end
    s.ping = math.max(0, s.ping - dt)
    if pressed(0x31) and not field.fighting then s.spawn=1 end
    if pressed(0x32) and not field.fighting then s.spawn=2 end
    if pressed(0x33) then s.spawn=nil end
    pointer(s, dt)
    clicks(s)
    commands(s)
    if pressed(0x2E) then -- Delete
        s.click, s.ping = nil, 0
        Terrain.clear(terrain)
    end
    -- Capture the world ray before this tick changes the camera pose.
    if s.click and not call("CAMERA::IS_CAM_RENDERING", "i32->b", s.cam) then
        s.click = nil
        Terrain.clear(terrain)
        terrain.status = "Waiting for camera"
    end
    local point=Terrain.tick(terrain, s.ped, s.click, dt)
    s.click = nil
    if point then Battle.point(field,s,point) end
    Roster.tick(field,s,dt)
    local moved=pan(s, dt)
    Terrain.reproject(terrain)
    Battle.tick(field,projectUnit,moved)
end

local function drawDestination(t,w,h)
    if not t.u then return end
    local x,y = t.u*w,t.v*h
    local r = math.clamp(h/70,12,30)
    -- A hollow green diamond keeps the exact surface point visible.
    local function diamond(red,green,blue,weight)
        ui.draw_line(x,y-r,x+r,y,red,green,blue,1,weight)
        ui.draw_line(x+r,y,x,y+r,red,green,blue,1,weight)
        ui.draw_line(x,y+r,x-r,y,red,green,blue,1,weight)
        ui.draw_line(x-r,y,x,y-r,red,green,blue,1,weight)
    end
    diamond(0.01,0.08,0.06,5)
    diamond(0.48,1,0.43,2)
    ui.draw_rect(x-2,y-2,4,4,0.48,1,0.43,1)
end

-- Overlay callbacks draw only. The game-sprite path calls this on script ticks.
local function draw(s)
    clicks(s)
    local w, h = ui.viewport_size()
    if w < 1 or h < 1 then return end
    s.aspect = w/h
    s.displayU, s.displayV, s.viewportWidth, s.viewportHeight = s.u, s.v, w, h
    local x, y = s.u*w, s.v*h
    local a, b = math.floor(w*0.026), math.floor(h*0.065)
    ui.draw_rect(a, b, 422, if ui==sprites then 121 else 211, 0.023, 0.047, 0.058, 0.91, 5)
    ui.draw_rect(a, b+7, 3, 22, 0.4, 1, 0.77, 1)
    local function row(i, label, highlight)
        -- Each sprite glyph consumes part of the shared game draw budget.
        if ui==sprites then
            if i>=2 and i<=6 then return end
            if i>=7 then i-=5 end
        end
        ui.draw_text(a+14, b+9+i*18, label, if highlight then 0.48 else 0.88, 1, 0.88, 1)
    end
    row(0, string.format("RTS / INFANTRY 03    %dm    F2 / END  Exit", math.floor(s.height)), true)
    row(1, string.format("M  %-7s   Last %-7s  %.3gx  Y %s", sources[mode], s.source, gain,
        if flip == 1 then "+" else "-"))
    row(2, string.format("U %+.4f %+.4f   N %+.4f %+.4f", s.ux, s.uy, s.nx, s.ny))
    row(3, string.format("Pad %+.3f %+.3f    L %d   R %d   Drag %d", s.px, s.py, s.lefts, s.rights, s.drags))
    row(4, string.format("Peak   U %.4f   N %.4f   Pad %.4f",
        math.max(s.upx,s.upy), math.max(s.npx,s.npy), math.max(s.ppx,s.ppy)))
    row(5, "WASD pan    PgUp/Dn zoom    Home reset")
    row(6, if s.failedU or s.failedN then
        "Input call failed:" .. (if s.failedU then " U" else "") .. (if s.failedN then " N" else "")
        else "T " .. (if deltaLook then "DELTA" else "RATE") .. "   -/+ speed   Y invert   IJKL keys", true)
    row(7,terrain.status,true)
    drawDestination(terrain,w,h)
    s.screen=Battle.draw(field,s.spawn,row,w,h,ui)
    if s.dragU then
        local x0, y0 = s.dragU*w, s.dragV*h
        local l, t, width, height = math.min(x0,x), math.min(y0,y), math.abs(x0-x), math.abs(y0-y)
        ui.draw_rect(l,t,width,height, 0.25,1,0.7,0.12)
        ui.draw_rect_outline(l,t,width,height, 0.4,1,0.76,1,0,1.5)
    end
    if s.ping > 0 then
        local r = 7 + (0.7-s.ping)*26
        ui.draw_rect_outline(s.pingU*w-r,s.pingV*h-r,2*r,2*r, 1,0.73,0.27,s.ping/0.7,r,2)
    end
    local size = math.clamp(h/90, 9, 24)
    local function cross(r,g,blue,thickness)
        ui.draw_line(x-size,y,x+size,y,r,g,blue,1,thickness)
        ui.draw_line(x,y-size,x,y+size,r,g,blue,1,thickness)
    end
    cross(0.02,0.05,0.06,5)
    if s.right then cross(1,0.73,0.27,2)
    elseif s.left then cross(0.4,1,0.76,2)
    else cross(1,1,1,2) end
    s.hudGap = 0
end

local function drawHud()
    if not session and field.cleaning then
        pcall(ui.draw_text,24,72,"RTS units - "..field.status,1,0.72,0.28,1)
    end
    if pending and pending.attempts >= MAX_ATTEMPTS then
        pcall(ui.draw_text, 24, 48, "RTS camera cleanup pending. Tap End to retry.", 1, 0.72, 0.28, 1)
    end
    if not session or restore then return end
    local ok, err = pcall(draw, session)
    if not ok then
        restore = true
        session.hudError = tostring(err)
    end
end
overlay.on_hud(function()
    if ui==overlay then drawHud() end
end)
local function update(dt)
    tick(dt)
    if ui~=sprites or restore or not (session or pending or field.cleaning) or not vise.native.available() then return end
    if session and session.age>=(session.resizeAt or 1) then
        spriteScreen()
        session.resizeAt=session.age+1
    end
    kit.begin_frame(dt)
    if not kit.state.skipped then
        assert(kit.backend()=="game","Game HUD unavailable")
        local faults=kit.state.faults
        drawHud()
        if session then
            assert(kit.state.faults==faults and kit.count()>0,"Game HUD draw failed")
        end
    end
    kit.end_frame()
end
vise.events.on("vise.mods.restore_all", function() restore = true end)
vise.on_unload(function(reason)
    if reason == "shutdown" then return end
    if session or releaseGuard then pcall(suppress, mouseControls) end
    stop(reason)
    if field.cleaning then
        Roster.reset(field)
        Roster.drain(field,0)
        if field.cleaning then log("WARNING: outstanding units or spawn on "..reason) end
    end
    -- No future tick on this instance after removal or hot reload.
    if pending then
        pending.attempts = 0
        retryCleanup()
        if pending then log("WARNING: camera cleanup incomplete on " .. reason) end
    end
end)
vise.on_tick(function(dt)
    if session and session.hudError then log("HUD error " .. session.hudError) end
    local ok, err = pcall(update, dt)
    if not ok then
        log("error " .. tostring(err))
        stop("tick error")
        if releaseGuard then pcall(suppress, mouseControls) end
    end
end)
log("03 ready | F2 on foot | GameInput + IJKL | End exit")
