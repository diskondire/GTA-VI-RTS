-- GTA VI RTS | mouse experiment 01 | VISE 1.0.0, GTA VI 1.0.2.1
-- F7 toggles. End exits. Only frame-scoped gameplay controls and our own camera.
local call = vise.native.call
local ui = vise.ui
local down = vise.input.is_key_down
local hash = vise.joaat
local cameraType = hash("DEFAULT_SCRIPTED_CAMERA")
local lookX, lookY = hash("INPUT_LOOK_LR"), hash("INPUT_LOOK_UD")
local sources = {"AUTO", "UNBOUND", "NORMAL", "PAD", "KEYS"}
local mode, gain, flip = 1, 1, 1
local session = nil
local restore, releaseGuard = false, false
local previous = {}
local function pressed(key)
    local held, was = down(key), previous[key]
    previous[key] = held
    return held and not was
end

local function axis(plus, minus)
    return (if down(plus) then 1 else 0) - (if down(minus) then 1 else 0)
end

local function log(message)
    vise.log("[RTS Mouse] " .. message)
end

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

local function stop(reason)
    local s = session
    if not s then return end
    session = nil
    releaseGuard = down(1) or down(2)
    local ok, exists = pcall(call, "CAMERA::DOES_CAM_EXIST", "i32->b", s.cam)
    if not ok or exists then
        -- Never switch off another script's rendering if it took over the view.
        local known, ours = pcall(call, "CAMERA::IS_CAM_RENDERING", "i32->b", s.cam)
        if s.render and (not known or ours) then
            local restored = pcall(call, "CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->",
                false, false, 0, true, false, 0)
            if not restored then log("WARNING: gameplay camera restore failed") end
        end
        pcall(call, "CAMERA::SET_CAM_ACTIVE", "i32,b->", s.cam, false)
        local destroyed = pcall(call, "CAMERA::DESTROY_CAM", "i32,b->", s.cam, false)
        if not destroyed then log("WARNING: camera destruction failed") end
    end
    log("OFF " .. reason .. " | " .. sources[mode] .. " last " .. s.source .. " | " .. summary(s))
end

local function playable(ped)
    return vise.native.handle_valid(ped)
        and not call("ENTITY::IS_ENTITY_DEAD", "h->b", ped)
        and not call("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", ped, true)
        and not call("CAMERA::IS_SCREEN_FADED_OUT", "->b")
end

-- North up. Keep the aim point centered when changing altitude.
local pitch = math.rad(-72)
local function cameraPosition(s)
    return s.x + s.east, s.y + s.north - s.height / math.tan(-pitch), s.z + s.height
end

local function start()
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not playable(ped) or not call("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b") then
        log("Start on foot in normal gameplay with other cameras off")
        return
    end
    if not ui.available() then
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
        age = 0, hudGap = 0, render = false,
    }
    local cx, cy, cz = cameraPosition(s)
    local cam = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32",
        cameraType, cx, cy, cz, pitch, 0, 0, 50, true, 2)
    if not cam or cam == 0 or cam == -1 then
        log("Camera creation refused")
        return
    end
    s.cam = cam
    session = s
    call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
    suppress(mouseControls)
    suppress(controls)
    s.render = true
    call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
    log("ON " .. sources[mode] .. " | F7 or End to exit")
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
end

local function sample(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) > 1.01 then return 0 end
    return value
end

local function look(name, key)
    local ok, value = pcall(call, name, "i32,u32->f32", 0, key)
    return if ok then sample(value) else nil
end

local function pointer(s, dt)
    local ux = look("PAD::GET_CONTROL_UNBOUND_NORMAL", lookX)
    local uy = look("PAD::GET_CONTROL_UNBOUND_NORMAL", lookY)
    local nx = look("PAD::GET_CONTROL_NORMAL", lookX)
    local ny = look("PAD::GET_CONTROL_NORMAL", lookY)
    s.failedU, s.failedN = not (ux and uy), not (nx and ny)
    s.ux, s.uy, s.nx, s.ny = ux or 0, uy or 0, nx or 0, ny or 0
    s.px = sample(vise.input.pad_axis("RX"))
    s.py = -sample(vise.input.pad_axis("RY")) -- pad Y is positive up
    s.upx, s.upy = math.max(s.upx, math.abs(s.ux)), math.max(s.upy, math.abs(s.uy))
    s.npx, s.npy = math.max(s.npx, math.abs(s.nx)), math.max(s.npy, math.abs(s.ny))
    s.ppx, s.ppy = math.max(s.ppx, math.abs(s.px)), math.max(s.ppy, math.abs(s.py))
    local pick = mode
    if mode == 1 then
        if math.max(math.abs(s.ux), math.abs(s.uy)) > 0.001 then pick = 2
        elseif math.max(math.abs(s.nx), math.abs(s.ny)) > 0.001 then pick = 3
        elseif math.max(math.abs(s.px), math.abs(s.py)) > 0.04 then pick = 4 end
    end
    local dx, dy = 0, 0
    if pick == 2 then dx, dy = s.ux, s.uy
    elseif pick == 3 then dx, dy = s.nx, s.ny
    elseif pick == 4 then dx, dy = s.px, s.py
    elseif pick == 5 then dx, dy = axis(0x4C, 0x4A), axis(0x4B, 0x49) end -- L/J, K/I
    if math.max(math.abs(dx), math.abs(dy)) <= 0.001 then return end
    s.source = sources[pick]
    local distance = gain * dt * 1.35
    s.u = math.clamp(s.u + dx * distance / s.aspect, 0, 1)
    s.v = math.clamp(s.v + dy * distance * flip, 0, 1)
end

local function clicks(s, dt)
    local left, right = down(1), down(2)
    s.ping = math.max(0, s.ping - dt)
    if left and not s.left then
        s.dragU, s.dragV = s.u, s.v
        s.lefts += 1
    elseif not left and s.dragU then
        if math.max(math.abs(s.dragU - s.u) * s.aspect, math.abs(s.dragV - s.v)) > 0.006 then
            s.drags += 1
        end
        s.dragU = nil
    end
    if right and not s.right then
        s.rights += 1
        s.ping, s.pingU, s.pingV = 0.7, s.u, s.v
    end
    s.left, s.right = left, right
end

local function tick(dt)
    local toggle, exit = pressed(0x76), down(0x23) -- F7, End
    if not vise.native.available() then
        if session then restore = true end
        return
    end
    local s = session
    if restore or exit or (toggle and s) then
        restore = false
        stop("exit")
        if releaseGuard then suppress(mouseControls) end
        return
    end
    if releaseGuard then
        -- Allow movement immediately, but don't turn an unfinished drag into a shot.
        releaseGuard = down(1) or down(2)
        suppress(mouseControls)
        return
    end
    if not s then
        if toggle then start() end
        return
    end
    dt = math.clamp(dt, 0, 0.05)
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
    suppress(mouseControls)
    suppress(controls)
    if pressed(0x4D) then -- M
        mode = mode % #sources + 1
        s.source = "WAIT"
        log("mode " .. sources[mode] .. " | " .. summary(s))
    end
    if pressed(0x59) then flip = -flip end -- Y
    if pressed(0xBB) then gain = math.min(32, gain * 2) end
    if pressed(0xBD) then gain = math.max(0.125, gain / 2) end
    pan(s, dt)
    pointer(s, dt)
    clicks(s, dt)
end

-- Render thread: only UI calls and normalized screen coordinates, never game natives.
local function draw(s)
    local w, h = ui.viewport_size()
    if w < 1 or h < 1 then return end
    s.aspect = w/h
    local x, y = s.u*w, s.v*h
    local a, b = math.floor(w*0.026), math.floor(h*0.065)
    ui.draw_rect(a, b, 382, 139, 0.023, 0.047, 0.058, 0.91, 5)
    ui.draw_rect(a, b+7, 3, 22, 0.4, 1, 0.77, 1)
    local function row(i, label, highlight)
        ui.draw_text(a+14, b+9+i*18, label, if highlight then 0.48 else 0.88, 1, 0.88, 1)
    end
    row(0, string.format("RTS  /  MOUSE 01       %dm       F7 / END  Exit", math.floor(s.height)), true)
    row(1, string.format("M  %-7s   Last %-7s  %.3gx  Y %s", sources[mode], s.source, gain,
        if flip == 1 then "+" else "-"))
    row(2, string.format("U %+.4f %+.4f   N %+.4f %+.4f", s.ux, s.uy, s.nx, s.ny))
    row(3, string.format("Pad %+.3f %+.3f    L %d   R %d   Drag %d", s.px, s.py, s.lefts, s.rights, s.drags))
    row(4, string.format("Peak   U %.4f   N %.4f   Pad %.4f",
        math.max(s.upx,s.upy), math.max(s.npx,s.npy), math.max(s.ppx,s.ppy)))
    row(5, "WASD pan    PgUp/Dn zoom    Home reset")
    row(6, if s.failedU or s.failedN then
        "Input call failed:" .. (if s.failedU then " U" else "") .. (if s.failedN then " N" else "")
        else "-/+ speed    Y invert    KEYS uses IJKL", true)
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

ui.on_hud(function()
    if not session or restore then return end
    local ok, err = pcall(draw, session)
    if not ok then
        restore = true
        session.hudError = tostring(err)
    end
end)
vise.events.on("vise.mods.restore_all", function() restore = true end)
vise.on_unload(function(reason)
    if reason ~= "shutdown" then stop(reason) end
end)
vise.on_tick(function(dt)
    if session and session.hudError then log("HUD error " .. session.hudError) end
    local ok, err = pcall(tick, dt)
    if not ok then
        log("error " .. tostring(err))
        stop("tick error")
    end
end)
log("Ready | F7 on foot to start | End to exit")
