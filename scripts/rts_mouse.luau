-- GTA VI RTS | infantry experiment 03 | VISE 1.0.0, GTA VI 1.0.2.1
-- F2 toggles. End exits. Game mutations stay on the script thread.
local call = vise.native.call
local Terrain = require("rts_terrain")
local Roster = require("rts_roster")
local Infantry=require("rts_infantry")
local Motor=require("rts_transport")
local Entry = require("rts_entry")
local Battle = require("rts_battle")
local Area=require("rts_area")
local Trace=require("rts_telemetry")
local Groups=require("rts_groups")
local Orders=require("rts_orders")
local Scout = require("rts_scout")
local Map=require("rts_map")
local Preview=require("rts_preview")
local Factions=require("rts_factions")
local Catalogue=require("rts_catalogue")
local Editor=require("rts_editor")
local Hud = require("rts_hud")
local Trial=require("rts_airport_trial")
local field = Roster.new()
-- The VISE overlay takes whole paths. Only the game renderer accepts
-- atlas UVs. Both paths use the same Inter glyphs, art and coordinates.
local Carbon=require("rts_carbon")
local overlay=setmetatable({}, {__index=vise.ui})
local untinted={255,255,255,1}
local function color(r,g,b,a) return {r*255,g*255,b*255,a} end
if vise.ui.draw_image then
    local function image(key,x,y,w,h,tint)
        local c=tint or untinted
        return vise.ui.draw_image("lib/rts_icons/"..key..".png",x,y,w,h,
            c[1]/255,c[2]/255,c[3]/255,c[4])==true
    end
    overlay.tile=image
    function overlay.badge(key,x,y,size,tint)
        return image(key,x-size/2,y-size/2,size,size,tint)
    end
    function overlay.draw_text_px(x,y,label,size,r,g,b,a,weight,align)
        return Carbon.inter(image,false,x,y,label,size,color(r,g,b,a),weight,align)
    end
    function overlay.draw_text(x,y,label,r,g,b,a)
        if not overlay.draw_text_px(x,y,label,17,r,g,b,a,1,0) then
            vise.ui.draw_text(x,y,label,r,g,b,a)
        end
    end
end
local ui = overlay
-- Frame generation can disable the in-process overlay. VISE's bundled
-- sprite backend runs exclusively on script ticks, in 1080-high UI units.
local hasKit,kit=pcall(require,"ui_kit_draw")
local sprites={}
local symbols=require("rts_symbols")
local atlas,chart,panels
function sprites.chart(x,y,w,h,uv)
    if not chart then return false end
    kit.image(chart,x,y,w,h,{255,255,255,1},uv)
    return true
end
local function symbol(key,x,y,width,height,tint)
    local e=symbols[key]
    local texture=if key:sub(1,2)=="p_" then panels else atlas
    if not e or not texture then return false end
    if not e.uv then e.uv={e[1]/2048,e[2]/2048,(e[1]+e[3])/2048,(e[2]+e[4])/2048} end
    kit.image(texture,x,y,width,height,tint or untinted,e.uv)
    return true
end
function sprites.badge(key,x,y,size,tint)
    return symbol(key,x-size/2,y-size/2,size,size,tint or {255,255,255,1})
end
function sprites.budget()
    return if atlas then sprites.markerLimit or 118 else 42
end
sprites.tile=symbol
sprites.plate=symbol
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
function sprites.draw_text_px(x,y,label,size,r,g,b,a,weight,align)
    if not atlas then return false end
    return Carbon.inter(symbol,true,x,y,label,size,color(r,g,b,a),weight,align)
end
function sprites.draw_text(x,y,label,r,g,b,a)
    if not sprites.draw_text_px(x,y,label,17,r,g,b,a,1,0) then
        kit.text(label,x,y,{size=17,color=color(r,g,b,a),max_width=398})
    end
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
    if kit.picture and kit.image then
        atlas=kit.picture("lib/rts_symbols.png","rts05_carbon2")
        panels=kit.picture("lib/rts_panels.png","rts05_panels1")
        chart=kit.picture("lib/rts_chart.png","rts03_chart2")
    end
    kit.begin_frame(0)
    kit.end_frame()
    if kit.backend()~="game" then return false end
    ui=sprites
    return true
end
local physical = vise.input.is_key_down
local hash = vise.joaat
local cameraType = hash("DEFAULT_SCRIPTED_CAMERA")
local lookX, lookY = hash("INPUT_LOOK_LR"), hash("INPUT_LOOK_UD")
local sources = {"AUTO", "UNBOUND", "NORMAL", "PAD", "KEYS"}
local mode, gain, flip = 1, 1, 1
local deltaLook = false
local session = nil
local savedSquads=Catalogue.open(vise.storage)
-- A focused catalogue consumes keyboard input until each held key is
-- physically released. F2 and End are deliberately outside this gate.
local function down(key)
    local s=session
    if s and key>=8 and key~=0x71 and key~=0x23 and (((s.menu or s.help) and key~=27 and key~=0x48 and key~=0x10) or (s.popup and key~=27) or s.typing or (s.edit and key~=27) or (s.keys and s.keys[key])) then return false end
    return physical(key)
end
local pending = nil
local pitch = math.rad(-72)
local terrain = Terrain.new(pitch,Scout.retryRay)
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
    local wheel=delta.wheel
    -- A device switch can jump the absolute counter by dozens of detents.
    -- Drop that one discontinuity instead of flinging the view to a limit.
    if type(wheel)=="number" and wheel~=0 and math.abs(wheel)<=2400 then
        if not s.wheelSeen then log("Wheel received "..wheel) s.wheelSeen=true end
        if not Hud.wheel(s,wheel/120) then
            s.scroll=math.clamp(s.scroll+wheel/120,-18,18)
        end
    end
end)

-- The trainer leaves LOOK_LR/UD readable while suppressing gameplay actions.
local controls, mouseControls = {}, {}
for _, name in {"ATTACK", "ATTACK2", "AIM", "MELEE_ATTACK_LIGHT", "MELEE_ATTACK_HEAVY"} do
    table.insert(mouseControls, hash("INPUT_" .. name))
end
for _, name in {
    "MOVE_LR", "MOVE_UD", "MOVE_UP_ONLY", "MOVE_DOWN_ONLY", "MOVE_LEFT_ONLY",
    "MOVE_RIGHT_ONLY", "RELOAD", "COVER", "CONTEXT", "ENTER", "JUMP", "SPRINT", "DUCK",
    "WEAPON_WHEEL_NEXT", "WEAPON_WHEEL_PREV", "SELECT_NEXT_WEAPON", "SELECT_PREV_WEAPON",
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
    if Trial.busy() then return end
    local p = pending
    if not p or p.attempts >= MAX_ATTEMPTS then return end
    p.attempts += 1
    local ok, result = pcall(releaseCamera, p.cam)
    local restored,clear=pcall(Scout.release,p)
    if ok and result and restored and clear then
        pending = nil
        log("OFF " .. p.reason .. " | cleanup attempts " .. p.attempts)
    elseif p.attempts == MAX_ATTEMPTS then
        log("WARNING: camera cleanup pending. Tap End to retry")
    elseif p.attempts == 1 then
        log("Retrying camera cleanup: " .. tostring(result))
    end
end

local function stop(reason,manualRetry)
    local s = session
    if not s then return end
    Trial.cancel(reason,s.ownsFocus)
    session = nil
    requestMouse(false)
    Terrain.clear(terrain)
    releaseGuard = down(1) or down(2)
    pending = {cam = s.cam, ownsFocus=s.ownsFocus, terminalPin=s.terminalPin, reason = reason, attempts = 0}
    log(sources[mode] .. " last " .. s.source .. " | " .. summary(s))
    -- Give remote actors a deletion pass while their area is still loaded.
    -- Camera and player streaming must recover even if a deletion throws.
    local ok,err=pcall(function()
        Roster.reset(field,manualRetry)
        Roster.drain(field,0)
    end)
    retryCleanup()
    if not ok then log("Field cleanup error "..tostring(err)) end
end

local function playable(ped)
    return vise.native.handle_valid(ped)
        and not call("ENTITY::IS_ENTITY_DEAD", "h->b", ped)
        and not call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, true,false,false)
        and not call("CAMERA::IS_SCREEN_FADED_OUT", "->b")
end

-- Store a virtual target for placement, travel and scripted follow.
-- Manual look compensates its rotation below to keep the eye stationary.
local function cameraPosition(s)
    local length=s.height/-math.sin(pitch)
    if not s.freeCamera then length=math.min(length,(if s.scout then 100 else 65)/math.cos(s.pitch)) end
    local arm=length*math.cos(s.pitch)
    local high=if s.pitch==pitch then s.height else -length*math.sin(s.pitch)
    return s.x+s.east+arm*math.sin(s.yaw),s.y+s.north-arm*math.cos(s.yaw),(s.focusZ or s.z)+high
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
    if not down(0x42) then mode,gain,flip=1,1,1 end
    local s = {
        airport=down(0x11) and down(0x10) and not down(0x42),
        debug=down(0x42),freeCamera=not down(0x42),help=false,pages={1,1,1,1},sites=Scout.sites,
        yaw=0,pitch=pitch,orbitX=0,orbitY=0,
        ped = ped, x = x, y = y, z = z, east = 0, north = 0, height = 34,
        u = 0.5, v = 0.5, aspect = 16/9, left = down(1), right = down(2),
        lefts = 0, rights = 0, drags = 0, ping = 0, source = "WAIT",
        ux = 0, uy = 0, nx = 0, ny = 0, px = 0, py = 0,
        upx = 0, upy = 0, npx = 0, npy = 0, ppx = 0, ppy = 0,
        age = 0, scroll=0, hudGap = 0, screen = {}, rawX=0, rawY=0, renew=0,
    }
    -- Only the B-held diagnostic harness can stage a manual start.
    -- Switching display overlays later never changes simulation policy.
    field.automatic=not s.debug
    field.sides,field.relations=2,{}
    Hud.init(s,savedSquads)
    -- A held shortcut across F2 is not a new command.
    for key=0x30,0x39 do previous[key]=physical(key) end
    previous[0x58],previous[0x5A]=physical(0x58),physical(0x5A)
    previous[0x42]=s.debug
    terrain.pitch,terrain.yaw=pitch,0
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

-- Shift+C follows the selection or slowly orbits a whole encounter. A pan,
-- refocus or reset always gives the editor back direct control.
local function follow(s,dt,toggle)
    if toggle then
        s.tracking=not s.tracking
        if s.tracking then
            s.height=math.min(s.height,if #field.units>=30 then 28 elseif #field.units>10 then 22 else 17)
            if s.pitch<math.rad(-52) then s.pitch=math.rad(-36) end
            s.mapMoved=true
            s.spawn,s.scroll,s.button,s.dragU=nil,0,nil,nil
        end
        log(if s.tracking then "Follow enabled" else "Follow released")
    end
    if not s.tracking then return 0 end
    local x,y,z,selected=Battle.center(field)
    if not x then s.tracking=nil return 0 end
    local t=1-math.exp(-(if selected then 5 else 2.1)*dt)
    s.east+=(x-s.x-s.east)*t
    s.north+=(y-s.y-s.north)*t
    local from=s.focusZ or s.z
    s.focusZ=from+(z+0.25-from)*t
    s.mapMoved=true
    return if selected then 0 else dt*math.rad(5)
end

-- C frames the confirmed occupants of one interior. A second C restores
-- the precise pose from before entering, even if the selection has changed.
local function focusSelection(s)
    local prev=s.roomView
    if prev then
        s.east,s.north,s.focusZ=prev.east,prev.north,prev.z
        s.yaw,s.pitch,s.height=prev.yaw,prev.pitch,prev.height
        s.roomView,s.u,s.v=nil,0.5,0.5
        log("Room view restored")
        return true
    end
    local squad=Battle.squad(field)
    local p=terrain.point
    local inside,n
    for _,v in field.vehicles do
        if Motor.selected(v) and v.pos then p=v.pos break end
    end
    if #squad>0 then
        for _,u in squad do
            if u.inside and not u.ride then inside=u break end
        end
        p,n={x=0,y=0,z=0},0
        for _,u in squad do
            if inside and (u.ride or u.inside~=inside.inside or math.abs(u.pos.z-inside.pos.z)>2.5) then continue end
            p.x+=u.pos.x p.y+=u.pos.y p.z+=u.pos.z
            n+=1
        end
        p.x,p.y,p.z=p.x/n,p.y/n,p.z/n
    end
    if not p then return false end
    if inside then
        s.roomView={east=s.east,north=s.north,z=s.focusZ,yaw=s.yaw,pitch=s.pitch,height=s.height}
        s.height,s.pitch,s.yaw=if n>1 then 2.65 else 2,math.rad(-20),inside.insideYaw or s.yaw
        log("Room view "..n.." inside "..inside.inside)
    elseif s.freeCamera and s.pitch>math.rad(-12) then
        s.pitch=math.rad(-24)
    end
    s.east,s.north,s.focusZ=p.x-s.x,p.y-s.y,p.z+(if inside then 0.12 else 0.65)
    s.u,s.v=0.5,0.5
    return true
end

-- Wheel travel is proportional at squad scale and limited to 5.6 m
-- per notch above 80 m. The inverse transform keeps opposite steps equal
-- even when a single detent is delivered in several high-resolution events.
local function wheelHeight(height,notches)
    local u=height/80
    local t=(if u>1 then u-1 else math.log(u))+0.07*notches
    return 80*(if t>0 then 1+t else math.exp(t))
end

-- Start short adjustments at half speed. Release stops immediately.
-- Average the linear acceleration over the frame for consistent taps.
local function panSpeed(s,dx,dy,dt)
    if dx==0 and dy==0 then s.ramp=0 return 0 end
    if (s.panX or 0)*dx+(s.panY or 0)*dy<=0 then s.ramp=0 end
    s.panX,s.panY=dx,dy
    local duration=0.24
    if down(0x10) then
        s.ramp=duration
        return math.min(405,math.max(20,s.height)*2.86)
    end
    local remaining=duration-(s.ramp or 0)
    local nextRemaining=math.max(0,remaining-dt)
    s.ramp=duration-nextRemaining
    local gain=1-(remaining^2-nextRemaining^2)/(4*duration*math.max(0.00001,dt))
    return gain*math.clamp(s.height*0.30,1.6,21)
end

local function pan(s, dt)
    if s.map then s.ramp=0 return false end
    local dx, dy = axis(0x44, 0x41), axis(0x57, 0x53) -- D/A, W/S
    local zoom = axis(0x22, 0x21) -- PgDn/PgUp
    local yaw=-s.orbitX*0.0035
    local tilt=axis(0x46,0x52)*dt*1.05-s.orbitY*0.0035
    s.orbitX,s.orbitY=0,0
    local reset,focus=pressed(0x24) or s.home,pressed(0x43)
    s.home=nil
    local toggle=(focus and down(0x10)) or s.toggleTrack
    focus=(focus and not toggle) or s.focus
    s.focus,s.toggleTrack=nil,nil
    if reset or s.focusDoor or toggle then s.roomView=nil end
    if reset or focus or s.focusDoor or toggle or (s.freeCamera and (dx~=0 or dy~=0 or zoom~=0
        or yaw~=0 or tilt~=0 or s.scroll~=0)) then Scout.resume(s) end
    if reset or focus or s.focusDoor or s.scout or s.layout or field.cleaning or dx~=0 or dy~=0 or s.scroll~=0 or #field.units==0 then
        s.tracking=nil
    elseif toggle or s.tracking then
        local orbit=follow(s,dt,toggle)
        if yaw==0 then yaw=orbit end
    end
    if reset or focus or s.focusDoor or (dx==0 and dy==0) then s.ramp=0 end
    local wheel=s.scroll*(1-math.exp(-22*dt))
    s.scroll-=wheel
    if math.abs(s.scroll)<0.01 then wheel+=s.scroll s.scroll=0 end
    if s.freeCamera or reset or focus or s.focusDoor or s.tracking then
        s.autoGround,s.groundTarget=nil,nil
    elseif dx~=0 or dy~=0 or wheel~=0 then s.autoGround=true end
    Scout.track(s,dt,cameraPosition(s))
    Scout.update(s)
    local rotate=reset or yaw~=0 or tilt~=0 or s.mapMoved
    s.mapMoved=nil
    if s.focusDoor and not reset then
        local d=s.focusDoor
        s.east,s.north,s.height=d.x-s.x,d.y-s.y,17
        s.focusZ,s.yaw,s.pitch=d.z+0.5,0,pitch
        s.u,s.v,s.scroll=0.5,0.5,0
        rotate=true
    end
    s.focusDoor=nil
    if reset then -- Home
        if #field.units==0 and not Roster.busy(field) and not s.layout and not field.cleaning and not (field.vehicles and #field.vehicles>0) then
            Scout.home(s)
            Entry.clear(field)
        end
        s.streamAt,s.groundTarget,s.scroll,s.surfaceZ=0,nil,0,s.z
        s.east, s.north, s.height = 0, 0, 34
        s.yaw,s.pitch,s.focusZ=0,pitch,nil
        s.u, s.v, s.dragU, s.ping = 0.5, 0.5, nil, 0
    elseif dx~=0 or dy~=0 or zoom~=0 or wheel~=0 or rotate or focus then
        if focus and focusSelection(s) then
            s.scroll,wheel,rotate=0,0,true
        end
        local look=s.freeCamera and not s.tracking and not focus and (yaw~=0 or tilt~=0)
        local cx,cy,cz
        if look then cx,cy,cz=cameraPosition(s) end
        s.yaw=(s.yaw+yaw)%(2*math.pi)
        s.pitch=if s.freeCamera then math.clamp(s.pitch+tilt,math.rad(-89),math.rad(79))
            else math.clamp(s.pitch+tilt,math.rad(-88),math.rad(-20))
        if look then
            local x,y,z=cameraPosition(s)
            s.east+=cx-x
            s.north+=cy-y
            s.focusZ=(s.focusZ or s.z)+cz-z
        end
        if zoom~=0 then s.height=math.clamp(s.height+zoom*22*dt,if s.freeCamera then 0.65 else 16,if s.freeCamera then 240 else 60) end
        if wheel~=0 then
            -- Move the eye vertically, even with a tilted view or off-centre
            -- pointer. Keep the height used for pan speed and marker scale.
            local px,py,pz=cameraPosition(s)
            local old=s.height
            local ceiling=if s.scout or s.freeCamera then 240 else math.min(180,65*-math.sin(pitch)/math.cos(s.pitch))
            s.height=math.clamp(wheelHeight(old,wheel),if s.freeCamera then 0.65 else math.min(3.5,old),ceiling)
            local x,y,z=cameraPosition(s)
            s.east+=px-x
            s.north+=py-y
            if s.pitch~=pitch then s.focusZ=(s.focusZ or s.z)+(s.height-old)+(pz-z) end
        end
        local speed=panSpeed(s,dx,dy,dt)
        local step=dt*speed/math.sqrt(math.max(1,dx*dx+dy*dy))
        local a,b=math.cos(s.yaw),math.sin(s.yaw)
        local x,y=s.east+(dx*a-dy*b)*step,s.north+(dy*a+dx*b)*step
        if s.scout and (dx~=0 or dy~=0) then s.nextFocus=math.min(s.nextFocus,s.age+0.05) end
        if math.abs(s.x+x)<100000 and math.abs(s.y+y)<100000 then s.east,s.north=x,y end
    else
        return
    end
    if not s.freeCamera and not reset and not s.scout and s.height<16 and (dx~=0 or dy~=0 or not s.focusZ) then
        local b,n=buffer.create(8),buffer.create(16)
        if call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",s.x+s.east,s.y+s.north,(s.focusZ or s.z)+4,b,n) then
            local ground=buffer.readf32(b,0)
            if math.abs(ground-(s.focusZ or s.z))<=4 then s.focusZ=ground+0.9 end
        end
    end
    local x, y, z = cameraPosition(s)
    s.eyeZ=z
    if rotate then
        call("CAMERA::SET_CAM_ROT","i32,v3,i32,b->",s.cam,s.pitch,0,s.yaw,2,false)
        terrain.pitch,terrain.yaw=s.pitch,s.yaw
    end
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
            if down(4) then
                if not s.blockMiddle then s.orbitX,s.orbitY=mx,my end
                return
            end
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
    -- The runner also maps IJKL to the right stick. A filtered character
    -- must not move the pointer via an alternate input source.
    if s.typing or ((s.keys or s.edit or s.popup) and
        (physical(0x49) or physical(0x4A) or physical(0x4B) or physical(0x4C))) then return end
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
    if s.map then
        local a=Hud.hit(s,s.displayU,s.displayV) or 0
        if left and not s.left then
            s.button=a
            if a=="mapJump" then Map.press(s) end
        elseif s.button~=nil then
            if s.button=="mapJump" then
                local point=Map.drag(s,not left)
                if point and a==s.button then s.action,s.map.jump="mapJump",point end
            elseif not left and a==s.button and a~=0 then s.action=a end
            if not left then s.button=nil end
        end
        if right and not s.right then s.action="closeMap" end
        s.left,s.right=left,right
        return
    end
    if s.hide and not s.debug then
        -- Film view has no markers or cursor. Do not give blind orders.
        s.left,s.right,s.button,s.dragU,s.pickLeft,s.click=left,right,nil,nil,nil,nil
        return
    end
    local button=if not s.debug then Hud.hit(s,s.displayU,s.displayV) else nil
    -- A blocking hit (zero) captures just like a button. Resolve on
    -- release against the same actor or control, never a new row index.
    if s.typing and button==nil then button="blur" end
    if left and not s.left then
        s.button=button
        if button=="catalogScroll" then Hud.scrollDrawer(s,true) end
        if s.lastBadge and button~=s.lastBadge.refs then s.lastBadge=nil end
        s.badgeCtrl=type(button)=="table" and down(0x11)
        if not button then
            s.dragU,s.dragV=s.displayU or s.u,s.displayV or s.v
            s.dragSide,s.dragAdd=s.spawn,down(0x10)
            s.dragKit=s.spawn and table.clone(Catalogue.kit(s.catalog,s.kits[s.side]))
            if s.dragKit and s.fromDrawer and s.catalog.tab==2 then s.dragKit.role=s.catalog.role end
        end
        s.lefts += 1
    elseif s.button=="catalogScroll" then
        Hud.scrollDrawer(s,false)
        if not left then s.button,s.barGrab=nil,nil end
    elseif not left and s.button~=nil then
        if button==s.button and button~=0 then s.action=button end
        s.button=nil
    elseif not left and s.dragU then
        local u,v=s.displayU or s.u,s.displayV or s.v
        local drag=math.max(math.abs(s.dragU-u)*s.aspect,math.abs(s.dragV-v))>0.006
        if drag then
            s.drags += 1
        end
        if s.displayU and button==nil then
            s.pickLeft={x0=s.dragU,y0=s.dragV,u=u,v=v,w=s.viewportWidth,h=s.viewportHeight,
                screen=s.screen,vehicles=s.vehicleScreen,drag=drag,side=s.dragSide,add=s.dragAdd,recipe=s.dragKit}
        end
        s.dragU = nil
    end
    if right and not s.right and s.popup then
        s.action="dismiss"
        s.click,s.pickLeft,s.button,s.dragU=nil,nil,nil,nil
    elseif right and not s.right and (s.menu or s.help) then
        s.action="closeMenu"
        s.click,s.pickLeft,s.button,s.dragU=nil,nil,nil,nil
    elseif right and not s.right and (s.spawn or s.pointOrder or s.edit or s.typing) then
        s.action=if s.edit then "closeEdit" elseif s.spawn or s.pointOrder then 3 else "blur"
        s.click,s.pickLeft,s.button,s.dragU=nil,nil,nil,nil
    elseif right and not s.right and button==nil and s.button==nil and (not s.dragU or s.debug) then
        s.rights += 1
        -- Snapshot the pointer the player saw, including HUD-only presses.
        if s.displayU then
            s.click = {u=s.displayU, v=s.displayV, w=s.viewportWidth, h=s.viewportHeight,
                screen=s.screen,vehicles=s.vehicleScreen,add=down(0x10)}
            s.ping, s.pingU, s.pingV = 0.25, s.displayU, s.displayV
        end
    end
    s.left, s.right = left, right
end

-- Stage through the ordinary terrain and tracked creation paths. Try nearby
-- ranks for a blocked slot. Never slide a unit to another block.
local function stage(s,n,sides,catalog)
    sides=sides or 2
    if field.cleaning or field.fighting or Roster.busy(field) or #field.units>0 or #field.vehicles>0 then
        Roster.note(field,"Reset first")
        return
    end
    Terrain.clear(terrain)
    s.spawn,s.click,s.pickLeft,s.dragU=nil,nil,nil,nil
    -- At the Starlet Motel, the courtyard prevents NPCs drawing weapons.
    -- The lawn west of the building is reachable without moving the player.
    local dx,dy=-5393.4-s.x,3493.4-s.y
    local x,y=s.x+s.east,s.y+s.north
    if not s.remote and dx*dx+dy*dy<=36^2 and math.abs(s.z-66.8)<4 and s.east==0 and s.north==0 then
        s.east,s.north,s.height=dx,dy,if n>=30 then 44 elseif n>10 then 36 elseif n==10 then 30 else 26
        x,y=s.x+dx,s.y+dy
        local cx,cy,cz=cameraPosition(s)
        call("CAMERA::SET_CAM_COORD","i32,v3,b->",s.cam,cx,cy,cz,false)
    elseif not s.remote and s.east*s.east+s.north*s.north<10^2 then
        y+=7
    end
    s.roomView=nil
    if s.freeCamera then s.focusZ=s.surfaceZ or s.z end
    if (s.origin or s.freeCamera) and (s.height<34 or s.height>54 or n>=30 or s.pitch~=pitch) then
        s.pitch,s.height,s.scroll,s.mapMoved=pitch,if n>=30 then 44 else 34,0,true
    end
    if sides>2 then s.pitch,s.height,s.scroll,s.mapMoved=pitch,46,0,true end
    local kits={}
    for i=1,sides do kits[i]=Catalogue.battleKits(catalog,i,s.kits[i]) end
    s.layout={x=x,y=y,z=s.focusZ or s.z,n=n,index=1,tries=0,spare={0,0,0,0},settle=s.age+0.15,factions=sides,kits=kits}
    local size=if sides==2 then n.."v"..n else sides.." x "..n
    Roster.note(field,string.format("Staging %s at %.1f %.1f",size,x,y))
end

-- Reserve the edges of the formation for obstructed ground. Failed slots
-- advance a per-team cursor so no whole platoon queues at the same obstacle.
local function formation(plan,side,i)
    if plan.n<=10 then
        local rank=math.floor(i/5)
        local row=i%5-(math.min(5,plan.n)-1)/2
        if plan.tries<3 then
            return ({4.6,2.5,6.7})[plan.tries+1]+rank*2.45,row*2.35+rank*0.85
        end
        -- An entire rank can be obscured by a tree or overhead structure.
        -- Try the outer rows on both flanks before asking for manual help.
        local wing=if plan.tries%2==1 then 1 else -1
        return 2.65+math.floor((plan.tries-3)/2)*2.35,wing*(math.min(5,plan.n)+1)*1.18
    end
    local files=if plan.n>=30 then 10 else 7
    local column=math.floor(i/files)
    if plan.tries==0 then
        local row=i%files-(math.min(files,plan.n-column*files)-1)/2
        return (if plan.n==40 then 2.85 else 4.2)+column*(if plan.n==40 then 1.86 else 2.06),
            row*2.15+(column%2)*0.42
    end
    local slot=plan.spare[side]
    plan.spare[side]+=1
    local wing=if math.floor(slot/4)%2==0 then -1 else 1
    return 2.7+(slot%4)*1.91,wing*((files+1)*1.075+math.floor(slot/8)*2.05)
end

local function placeNext(s)
    local plan=s.layout
    if not plan or s.age<plan.settle or not s.viewportWidth or terrain.probe or terrain.queued then return end
    if plan.group then
        local click,made=Roster.groupStep(field,plan,Preview.offset)
        s.click=click
        if not made then return end
        s.layout=nil
        local tag=if #made>=2 then Battle.group(field,false,made) else made[1]
        if tag and tag.isTeam then tag.name=plan.name end
        local assigned,reason=Groups.deployed(field,made)
        if not plan.repeatPlace then
            Battle.roster(field,tag)
            s.spawn,s.placeIndex,s.menu,s.fromDrawer=nil,nil,nil,nil
            s.teamPage=nil
            Terrain.clear(terrain)
        end
        Roster.note(field,if not assigned and reason then "Deployed - "..reason
            elseif #made==plan.n and plan.verifiedKits<plan.n then
            string.format("Deployed %d - kits verified %d/%d",plan.n,plan.verifiedKits,plan.n)
            elseif #made==plan.n then "Group deployed" elseif plan.skipped then
            string.format("Blocked slots - deployed %d/%d",#made,plan.n)
            else "Deployment under fire - "..#made.." remain")
        return
    end
    if Roster.busy(field) then return end
    -- A preset requested straight after a jump may arrive before the first
    -- collision sample. Keep its horizontal target fixed while the view settles.
    if plan.index==1 and not plan.pending and plan.tries==0 and s.origin then
        if s.mapWarning or (s.groundTarget and math.abs(s.groundTarget-(s.focusZ or s.z))>0.5) then
            if s.age-plan.settle>6 then
                s.layout=nil
                Roster.note(field,"Ground unavailable - reposition")
            end
            return
        end
        plan.z=s.surfaceZ or s.focusZ or s.z
    end
    if plan.pending then
        plan.pending=false
        if #field.units>=plan.index then
            plan.tries=0
            plan.index+=1
        elseif plan.tries>=(if plan.n>10 then 9 else 7) then
            s.layout=nil
            Roster.note(field,"Blocked - finish with 1 / 2")
            return
        end
    end
    if plan.index>plan.n*plan.factions then
        s.layout=nil
        Roster.note(field,if field.automatic then "Squads ready" else "Squads ready - Space")
        return
    end
    local side=(plan.index-1)%plan.factions+1
    local dx,dy
    if plan.factions>2 then
        local i=math.floor((plan.index-1)/plan.factions)
        local theta=math.pi*2*(side-1)/plan.factions
        local radius=8.5+math.floor(i/5)*2.5+(plan.tries%3)*2.2
        local slot=(i%5-(math.min(plan.n,5)-1)/2)*2.32
        if plan.tries>=3 then slot=(if plan.tries%2==0 then -1 else 1)*(6+math.floor((plan.tries-3)/2)*2.2) end
        dx,dy=math.cos(theta)*radius-math.sin(theta)*slot,math.sin(theta)*radius+math.cos(theta)*slot
    else
        local gap,offset=formation(plan,side,math.floor((plan.index-1)/2))
        dx,dy=if side==1 then -gap else gap,offset
    end
    local u,v=projectUnit({x=plan.x+dx,y=plan.y+dy,z=plan.z-0.8})
    if not u or u<0 or u>1 or v<0 or v>1 then
        s.layout=nil
        Roster.note(field,"View lost - finish with 1 / 2")
        return
    end
    local kits=plan.kits[side]
    local member=math.floor((plan.index-1)/plan.factions)%#kits+1
    s.click={side=Roster.code(side,false),u=u,v=v,w=s.viewportWidth,h=s.viewportHeight,screen=s.screen,
        recipe=kits[member]}
    plan.pending=true
    plan.tries+=1
end

-- VISE's virtual-key bridge has no text event. Restrict the small filter
-- to catalogue characters, and only sample these keys while it has focus.
local letters={8,13,27,32,0xBC,0xBE}
for i=48,57 do table.insert(letters,i) end
for i=65,90 do table.insert(letters,i) end
-- Suppress shortcuts held across dismissal, including an editor closed
-- automatically when its selected troops change. End and F2 always work.
local extraKeys={0x10,0x11,0x21,0x22,0x24,0x2E,0xBB,0xBD}
local function latchHeld(s)
    local held={}
    for _,key in letters do if physical(key) then held[key]=true end end
    for _,key in extraKeys do if physical(key) then held[key]=true end end
    s.keys=held
end
local escapeControls={}
local textControls={0x0F39B3D4} -- Radar mode in the installed VISE UI kit.
for _,name in {"FRONTEND_PAUSE","FRONTEND_PAUSE_ALTERNATE","FRONTEND_CANCEL","GAME_MENU_CANCEL","GAME_MENU_OPTION"} do
    table.insert(escapeControls,hash("INPUT_"..name))
end
for _,name in {"FRONTEND_ACCEPT","GAME_MENU_ACCEPT","OPEN_WHEEL_MENU","CHARACTER_WHEEL","SELECT_WEAPON",
    "PHONE","CELLPHONE_CANCEL","HUD_SPECIAL","SPECIAL_ABILITY","NEXT_CAMERA","LOOK_BEHIND","CONTEXT_Y"} do
    table.insert(textControls,hash("INPUT_"..name))
end
-- On the native keyboard runner M opens GTA's map. Reserve that
-- action before the next keystroke while entering text or editing.
local mapControls={0x0F39B3D4,0xE8342FF2}
for _,name in {"MAP","OPEN_MAP","FRONTEND_MAP","GAME_MENU_MAP"} do
    table.insert(mapControls,hash("INPUT_"..name))
end
local function blockMenu(list)
    for _,id in list do
        call("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,true)
        call("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",2,id,true)
    end
end
local function keyboard(s)
    local capture=s.popup or s.map or s.typing or s.spawn or s.pointOrder or s.edit or s.menu or s.help
    if not capture and not s.debug then
        for _,u in field.units do if u.selected then capture=true break end end
        if not capture then
            for _,v in field.vehicles do if v.selected then capture=true break end end
        end
    end
    if capture or s.escHeld then
        blockMenu(escapeControls)
        s.escHeld=physical(27)
    end
    if s.debug or s.typing or s.edit or s.popup or s.menu or s.help or (s.keys and s.keys[0x4D]) then
        blockMenu(mapControls)
    end
    if s.typing or s.keys then
        blockMenu(textControls)
        local c=s.catalog
        local keys=s.keys
        for key in keys do if not physical(key) then keys[key]=nil end end
        if s.typing then
            local naming=s.typing=="name"
            for _,key in letters do
                if keys[key] or not physical(key) then continue end
                keys[key]=true
                if naming then Editor.nameKey(s,key) continue end
                if key==27 then s.action=if s.spawn or s.pointOrder then 3 else "blur"
                elseif key==13 then s.action="blur"
                elseif key==8 then c.query=string.sub(c.query,1,-2)
                elseif key<128 and #c.query<17 then c.query..=string.char(key) end
                c.offset=0
            end
        elseif next(keys)==nil then s.keys=nil end
    end
    if pressed(27) and capture then
        s.action=if s.popup then "dismiss" elseif s.map then "closeMap" elseif s.edit then "closeEdit"
            elseif s.menu or s.help then "closeMenu" elseif s.spawn or s.pointOrder then 3 else "deselect"
    end
    if not physical(4) then s.blockMiddle=nil
    elseif s.blockMiddle==nil then
        s.blockMiddle=s.typing or s.map~=nil or s.edit~=nil or s.menu~=nil or s.help or (not s.debug and Hud.hit(s,s.displayU,s.displayV)~=nil)
    end
end

local function releasePress(s)
    s.button,s.dragU,s.pickLeft,s.click,s.action=nil,nil,nil,nil,nil
    s.left,s.right=physical(1),physical(2)
end

local function modeChange(s,keepSearch)
    s.carSearch,s.popup,s.areaAim=nil,nil,nil
    if not keepSearch and field.search and field.search.order then Entry.clear(field) end
    releasePress(s)
    if s.layout and s.layout.group then s.layout=nil end
    if not s.layout then s.awaitGround=nil Terrain.clear(terrain) end
    s.spawn,s.placeIndex,s.pointOrder,s.ping,s.typing,s.edit=nil,nil,nil,0,nil,nil
    s.crewVan,s.pickNotice,s.lastPick,s.fromDrawer=nil,nil,nil,nil
end

local function place(s,index,side,fromDrawer)
    if s.layout and not s.layout.group or field.cleaning or Factions.locked(field) then return end
    modeChange(s)
    local c=s.catalog
    s.tracking,s.hide,s.menu,s.help=nil,false,nil,false
    s.placeIndex,s.side,s.spawn=index,side,Roster.code(side,index==4)
    s.fromDrawer=fromDrawer
    if not fromDrawer then
        Catalogue.browse(c,1,nil,index==4)
        if index==1 then Catalogue.role(c,s.kits[side].role) end
    end
    c.index,c.side=index,side
end

local function editSelection(s,kind)
    if s.layout then return end
    modeChange(s)
    s.menu,s.help=nil,false
    Editor.open(s,field,Hud.selection(field),kind)
end

local function board(s,v,squad)
    if not v or not table.find(field.vehicles,v) or not v.ready or v.gone then
        Roster.note(field,"Shuttle unavailable")
        return
    end
    if Motor.board(field,v,squad,Roster.note) then Battle.roster(field,v) end
end

-- Team switches are explicit. The destination chip cycles independently so
-- reinforcements can be placed without losing an existing command selection.
local function destination(s,side)
    local c=s.catalog
    local armed=s.spawn and s.fromDrawer and c.tab==2 and s.placeIndex
    if c.tab==2 and not c.library and not c.groupKit then
        c.groupKit=table.clone(s.kits[c.side])
    end
    modeChange(s)
    c.side=side
    if armed then place(s,armed,side,true) end
end

local function switchTeam(s,side)
    if field.cleaning or s.layout or side>field.sides then return end
    destination(s,side)
    s.commandSide=side
    Battle.roster(field,side)
    s.rosterBank=if side>2 then 3 else 1
    Roster.note(field,Factions.names[side].." selected")
end

-- Sample each digit exactly once. A modified press can never become a
-- placement or preset on the frame the modifier is released.
local function fieldKeys(s)
    local digit
    for i=0,9 do if pressed(0x30+i) and not digit then digit=i end end
    local stop,patrol=pressed(0x58),pressed(0x5A)
    s.digit=nil
    if s.map or s.edit or s.popup or s.typing or s.action or (s.hide and not s.debug)
        or field.cleaning then return end
    local ctrl,shift=down(0x11),down(0x10)
    if digit and (physical(0x11) or physical(0x10)) then
        if digit==0 or s.debug or s.layout or s.help or s.menu or not field.automatic
            or not (ctrl or shift) or s.button or s.dragU then return end
        local side=Hud.selection(field).side or s.commandSide
        local op=if ctrl and shift then Groups.clear elseif ctrl then Groups.assign else Groups.recall
        local ok,message=op(field,side,digit)
        if ok then
            s.commandSide=side
            if op==Groups.recall then
                modeChange(s)
                s.rosterBank=if side>2 then 3 else 1
            end
        end
        Roster.note(field,message)
    elseif digit then
        s.digit=digit
        if digit==1 or digit==2 then
            -- Change only the destination in Groups. Preserve the current
            -- preset or saved card, including immediate left-click placement.
            if s.catalog.tab==2 then
                if not s.layout and not Factions.locked(field) and not s.button and not s.dragU then
                    destination(s,digit)
                end
            else
                place(s,1,digit)
            end
        elseif digit==3 then modeChange(s) end
    elseif (stop or patrol) and field.automatic and not (s.debug or s.layout or s.help or s.menu or s.spawn)
        and not s.button and not s.dragU and not ctrl then
        local q=Hud.selection(field)
        if #q.troops>0 and (stop or (q.foot>0 and not q.seated and not field.equip)) then
            s.action=if stop then "stop" else "patrol"
        end
    end
end

local function shortcut(s,a)
    local q=Hud.selection(field)
    local side=q.side or s.commandSide
    if field.cleaning or s.layout or not field.automatic then return end
    if a=="assignGroup" or a=="splitGroup" then
        if not q.side or #q.troops==0 then return end
        local _,message
        if a=="splitGroup" then
            _,message=Groups.split(field,side)
            if q.grouped then
                Battle.group(field,true,q.troops)
                return
            end
        else
            local slot=Groups.free(field,side)
            if not slot then Roster.note(field,"No free control groups") return end
            _,message=Groups.assign(field,side,slot)
        end
        Roster.note(field,message)
        return
    end
    local bank=field.controlGroups and field.controlGroups[side]
    if not bank then return end
    for i,refs in bank do
        if refs~=a then continue end
        local save=s.badgeCtrl
        local ok,message=(if save then Groups.assign else Groups.recall)(field,side,i)
        local previous=s.lastBadge
        s.lastBadge=nil
        if ok and not save then
            modeChange(s)
            s.commandSide=side
            s.rosterBank=if side>2 then 3 else 1
            if previous and previous.refs==refs and s.age-previous.time<0.5 then
                s.tracking,s.focus=nil,true
            else s.lastBadge={refs=refs,time=s.age} end
        end
        Roster.note(field,message)
        return
    end
end

local function configureBattle(s,a)
    local c=s.catalog
    if s.layout or c.tab~=3 then return end
    if a=="configure" then
        local _,item=Catalogue.modules(c)
        if not item then return end
        modeChange(s)
        s.menu=if item.module==1 then "quick" else "custom"
        s.battleSides=if s.menu=="custom" then field.sides else 2
        if item.size then c.index=item.size end
    elseif s.menu=="custom" and a~="deploy" then
        s.battleSides=tonumber(a:sub(-1))
    elseif a=="deploy" and (s.menu=="custom" or s.menu=="quick") then
        local custom=s.menu=="custom"
        local sides=if custom then s.battleSides else 2
        local template=Catalogue.template(c,c.index)
        if not template or not template[5] or (sides>2 and template[4]>10) then return end
        if field.cleaning or field.fighting or #field.units+#field.vehicles>0 or Roster.busy(field) then
            Roster.note(field,"Clear field first")
            return
        end
        modeChange(s)
        Scout.resume(s)
        if custom and field.sides~=sides then
            field.sides,field.result,field.policyChanged=sides,nil,true
            c.side,s.commandSide=math.min(c.side,sides),math.min(s.commandSide,sides)
            s.rosterBank=1
        end
        s.menu=nil
        stage(s,template[4],sides,if custom then c else nil)
        return
    end
    if s.battleSides and s.battleSides>2 and c.index>7 then c.index=5 end
end

local function tuning(s,a)
    if field.cleaning or s.layout then return end
    if a=="combat" then
        if s.menu=="combat" then s.menu=nil return end
        s.menu,s.help,s.tuneHint="combat",false,nil
        s.tuneDraft=table.clone(field.tuning or Infantry.defaults)
        return
    end
    if s.menu~="combat" or not s.tuneDraft then return end
    local draft=s.tuneDraft
    local slot=a:sub(-1)
    s.tuneHint=nil
    if a=="tuneApply" then
        if not Infantry.apply(field,draft) then s.tuneHint="Finish deployment or equipment changes before applying" end
    elseif a=="tuneLethal" then
        draft.lethal=not draft.lethal
        s.tuneHint="Press Apply to confirm"
    elseif a=="tuneReset" then
        s.tuneDraft=table.clone(Infantry.defaults)
        s.tuneHint="Defaults selected. Press Apply to use them."
    elseif a=="tuneSaveA" or a=="tuneSaveB" then
        field.tuneSlots=field.tuneSlots or {}
        field.tuneSlots[slot]=table.clone(draft)
        s.tuneHint="Saved "..slot.." for this script session"
    elseif a=="tuneLoadA" or a=="tuneLoadB" then
        if field.tuneSlots and field.tuneSlots[slot] then
            s.tuneDraft=table.clone(field.tuneSlots[slot])
            s.tuneHint="Loaded "..slot..". Press Apply to use it."
        end
    else
        local i=tonumber(slot)
        local spec=i and Infantry.knobs[i]
        if not spec then return end
        local delta=if a=="tuneUp"..i then spec[5] elseif a=="tuneDown"..i then -spec[5] else 0
        draft[spec[1]]=math.clamp(draft[spec[1]]+delta,spec[3],spec[4])
        s.tuneHint="Pending changes. Press Apply to use them."
    end
end

local function uiAction(s,a)
    local c=s.catalog
    s.popup=nil
    if a~="search" then s.typing=nil end
    if a=="combat" or (type(a)=="string" and a:sub(1,4)=="tune") then tuning(s,a)
    elseif a=="units" then
        s.drawer=not s.drawer
        s.menu,s.help=nil,false
    elseif a=="dismiss" then releasePress(s)
    elseif a=="assignGroup" or a=="splitGroup" or (type(a)=="table" and a[1] and a[1].unit) then
        shortcut(s,a)
    elseif a=="module1" or a=="module2" then
        if s.layout or c.tab~=3 then return end
        for _,row in Catalogue.modules(c) do
            if row.action==a then c.module=row.module break end
        end
    elseif a=="configure" or a=="deploy" or (type(a)=="string" and a:match("^battleSides[234]$")) then
        configureBattle(s,a)
    elseif type(a)=="string" and a:match("^army[1234]$") then
        if s.layout or s.menu~="custom" or tonumber(a:sub(5))>s.battleSides then return end
        s.popup=a
    elseif type(a)=="string" and a:match("^lineup[1234]_%d+$") then
        local side,index=a:match("^lineup([1234])_(%d+)$")
        if s.layout or s.menu~="custom" or tonumber(side)>s.battleSides then return end
        for _,choice in Catalogue.lineups(c,tonumber(side)) do
            if a==choice[1] then
                c.matchup[tonumber(side)]=tonumber(index)
                break
            end
        end
    elseif a=="areaFace" or a=="areaFixed" or a=="areaRoom" then
        local q=Hud.selection(field)
        if not s.posts or not q.canArea or (a=="areaRoom" and #q.troops<2) then return end
        local key=if a=="areaFace" then "face" elseif a=="areaFixed" then "fixed" else "garrison"
        s.posts[key]=not s.posts[key]
        s.popup="area"
    elseif a=="area" or a=="areaDefend" or a=="areaSecure" then
        if s.layout then return end
        local q=Hud.selection(field)
        modeChange(s)
        if not q.canArea then return end
        if a=="area" then s.popup,s.posts=a,{} return end
        s.areaAim=Area.aim(field,q.troops,a=="areaSecure",s.posts)
        s.posts=nil
        if s.areaAim then s.pointOrder=if s.areaAim.secure then "SECURE AREA" else "ESTABLISH DEFENCE" end
    elseif a=="cars" then
        if s.layout then return end
        modeChange(s)
        s.popup=a
    elseif a=="search" then
        if s.layout then return end
        modeChange(s)
        s.typing,s.keys=true,{}
        for _,key in letters do if physical(key) then s.keys[key]=true end end
        s.scroll=0
    elseif a=="presets" or a=="saved" then
        if s.layout or c.tab~=2 then return end
        modeChange(s)
        Catalogue.navigate(c,s.kits[c.side],2,nil,nil,a=="saved")
    elseif a=="build" then
        if c.tab==2 and not field.cleaning and not Factions.locked(field) then editSelection(s,"builder") end
    elseif a=="clearSearch" then c.query,c.offset,c.scroll="",0,0
    elseif a=="blur" then releasePress(s)
    elseif a=="cycle" or type(a)=="string" and a:match("^side[1234]$") then
        local current=Hud.selection(field).side or s.commandSide
        switchTeam(s,if a=="cycle" then current%field.sides+1 else tonumber(a:sub(5)))
    elseif a=="destination" then
        if not s.layout and not field.cleaning then destination(s,c.side%field.sides+1) end
    elseif type(a)=="string" and (a:match("^tab[123]$") or a:match("^collection%d+$")
        or a=="personnel" or a=="vehicles") then
        if s.layout then return end
        modeChange(s)
        local tab=tonumber(a:match("^tab(%d)$"))
        local collection=tonumber(a:match("^collection(%d+)$"))
        local vehicles=if a=="vehicles" then true elseif a=="personnel" then false else nil
        Catalogue.navigate(c,s.kits[c.side],tab,collection,vehicles)
    elseif type(a)=="string" and (a:match("^role%d+$") or a:match("^pick%d+$")) then
        if s.layout then return end
        if c.tab==3 then
            if s.menu~="quick" and s.menu~="custom" then return end
            -- The module search selected a workflow. It must not hide sizes
            -- inside the resulting dialog (for example after typing QUICK).
            local index=tonumber(a:match("^pick(%d+)$"))
            local item=index and Catalogue.template(c,index)
            if item and item[5] and (s.battleSides==2 or item[4]<=10) then c.index=index end
            return
        end
        for _,item in Catalogue.rows(c,s.kits[c.side]) do
            if item.action==a then
                modeChange(s)
                c.index,c.role=item.index,item.role or c.role
                if item.role then c.groupKit=nil end
                if c.tab==2 and not field.cleaning and not Factions.locked(field) then
                    place(s,c.index,c.side,true)
                end
                break
            end
        end
    elseif a=="placeChoice" then
        if s.layout or field.cleaning or Factions.locked(field) or c.tab==3 then return end
        local _,item=Catalogue.rows(c,s.kits[c.side])
        if not item then return end
        if c.index==1 then s.kits[c.side].role=c.role end
        place(s,c.index,c.side,true)
    elseif a=="fire" then
        if not s.layout and Hud.selection(field).canFire then
            modeChange(s)
            Battle.cycle(field)
        end
    elseif a=="hold" or a=="stop" then
        if not s.layout and not field.cleaning then
            modeChange(s)
            if a=="stop" then Battle.stop(field) else Battle.hold(field) end
        end
    elseif a=="formation" then
        editSelection(s)
        if s.edit then s.edit.open="FORMATION" end
    elseif a=="kit" or a=="factions" then
        local resume=a=="kit" and s.fromDrawer and s.spawn
        editSelection(s,a)
        if resume and s.edit then s.edit.resumePlacement=true end
    elseif a=="bank" then s.rosterBank=if s.rosterBank==3 then 1 else 3
    elseif a=="next3" or a=="next4" then
        local side=tonumber(a:sub(5))
        s.pages[side]=s.pages[side]%math.max(1,math.ceil(#Hud.list(field,side)/Hud.pageSize))+1
    elseif a=="teamNext" then s.teamPage=(s.teamPage or 1)%math.max(1,s.teamPages or 1)+1
    elseif a=="menu" or a=="teams" or a=="developer" then
        s.menu=if s.menu==a then nil else a
        s.help=false
    elseif a=="roster" then s.menu="teams"
    elseif a=="diagnostics" then
        modeChange(s)
        s.menu,s.hide,s.debug,s.regions=nil,false,true,nil
    elseif a=="home" then s.home,s.menu=true,nil
    elseif a=="closeMenu" then s.help,s.menu=false,nil
    elseif a=="exit" then stop("menu") return "exited"
    elseif a=="cancelStage" then s.layout=nil modeChange(s)
    elseif a=="edit" then editSelection(s)
    elseif a=="deselect" then
        s.commandSide=Hud.selection(field).side or s.commandSide
        if not s.spawn and not s.layout then modeChange(s) end
        Battle.roster(field,nil)
    elseif a==3 then modeChange(s)
    elseif a=="crew" then
        local q=Hud.selection(field)
        modeChange(s)
        if q.vans==1 and not Factions.locked(field) then
            s.crewVan,s.pointOrder=q.van,"PICK CREW"
        end
    elseif a=="boardDirect" then
        local q=Hud.selection(field)
        local v=q.van
        modeChange(s)
        board(s,v,q.troops)
    elseif (a=="nearDriver" or a=="nearEmpty") and s.pointOrder=="HIJACK" then
        s.carSearch={squad=Battle.squad(field),driver=a=="nearDriver",next=s.age,deadline=s.age+10}
    elseif a==32 or a=="advance" or a=="seek" or a=="patrol" or a=="board" or a=="attack" or a=="parked" or a=="hijack" then
        local q=Hud.selection(field)
        modeChange(s)
        if #q.troops>0 then
            if a=="seek" and (not q.canSeek or s.layout) then return end
            if (a=="advance" or a=="patrol") and (q.foot==0 or q.seated or field.equip) then return end
            s.pointOrder=if a=="advance" then "ATTACK MOVE" elseif a=="attack" then "ATTACK" elseif a=="board" then "BOARD" elseif a=="parked" then "PARKED CAR"
                elseif a=="patrol" then "PATROL" elseif a=="seek" then "SEEK"
                elseif a=="hijack" then "HIJACK"
                elseif q.vans>0 and q.foot==0 then "DRIVE" else "MOVE"
        end
    else return a end
end

-- A short, explicitly armed search is useful for traffic that has not
-- yet stopped. Cancel as soon as the original selection changes.
local function nearbyOrder(s)
    local search=s.carSearch
    if not search then return end
    if s.pointOrder~="HIJACK" or field.cleaning or s.map or s.edit or s.hide or s.typing then s.carSearch=nil return end
    if s.age<search.next then return end
    search.next=s.age+0.65
    local squad=Battle.squad(field)
    if #squad~=#search.squad or #squad==0 then modeChange(s) return end
    for i,u in squad do if u~=search.squad[i] then modeChange(s) return end end
    local v,committed=Motor.nearest(field,squad,search.driver,Roster.note)
    if v then
        modeChange(s)
        Battle.roster(field,v)
    elseif committed or not search.driver or s.age>=search.deadline then
        modeChange(s)
        if not committed then Roster.note(field,if search.driver then "No stopped driver nearby" else "No empty car nearby") end
    end
end

-- The chart is modal for input only. Native AI keeps running. Never let
-- the closing click, a held shortcut or a stale depth ray become an order.
local function travel(s,action,dt)
    if not s.map then
        if s.layout or field.cleaning or Roster.busy(field) then Roster.note(field,"Wait for placement") return end
        modeChange(s)
        s.focusDoor,s.hide=nil,false
        Entry.clear(field)
        Map.open(s)
        return
    end
    Map.navigation(s)
    if not action and pressed(0x4F) and not s.button then action="mapWaypoint" end
    if not action then
        Map.pan(s,dt,axis(0x44,0x41),axis(0x57,0x53))
        return
    end
    if action=="overview" then Map.open(s) return end
    if action=="mapJump" then
        s.map.mark,s.map.jump=s.map.jump,nil
        return
    end
    if action=="selectGPS" then s.map.mark=nil return end
    if action=="mapSave" then
        s.map.notice,s.map.untilTime=Scout.pin(s),s.age+2
        Roster.note(field,s.map.notice)
        return
    end
    if action=="mapScout" and not (field.cleaning or Roster.busy(field)) then
        if s.scout then Roster.note(field,if Scout.anchor(s) then "Field set" else "Find loaded dry ground")
        else
            local reason=Scout.start(s,false)
            if reason then s.map.notice,s.map.untilTime=reason,s.age+2 return end
        end
        action="closeMap"
    end
    local waypoint=action=="mapWaypoint"
    local site=if waypoint then s.map.mark else Map.site(s,action)
    if site or waypoint then
        if field.cleaning or Roster.busy(field) then return end
        local reason=Scout.start(s,waypoint and not site,site)
        if reason then s.map.notice,s.map.untilTime=reason,s.age+2 Roster.note(field,reason) Map.navigation(s,true) return end
    elseif action~="closeMap" then return end
    s.map,s.drawnMap,s.redrawUnits=nil,nil,true
    modeChange(s)
    latchHeld(s)
end

local function commands(s,dt)
    local action=s.action
    s.action=nil
    local probe=terrain.queued or terrain.probe or (terrain.follow and terrain.follow[1])
    local event=s.pickLeft or s.click
    -- Shift on a marker still adjusts the selection. Shift on bare ground
    -- with a selection captures a waypoint, even while the first ray waits.
    local extending=event and event.add and not event.side and not event.drag and not s.crewVan
        and not Motor.hit(event) and not Battle.hit(event.screen,event.u,event.v,event.w,event.h)
        and #Battle.squad(field)>0
    if extending and s.pickLeft and not s.pointOrder then
        s.click,s.pickLeft=event,nil
        event.explicit="MOVE"
    end
    local preserve=action=="units" or (action=="deselect" and s.spawn)
        or action=="assignGroup" or action=="splitGroup" or action=="menu" or action=="closeMenu"
        or action=="combat" or (type(action)=="string" and action:sub(1,4)=="tune")
    if not s.layout and (s.awaitGround or (probe and (probe.side or (probe.squad and #probe.squad>0))))
        and ((event and not extending) or (action~=nil and not preserve) or down(0x24)) then
        s.awaitGround=nil
        Terrain.clear(terrain)
    end
    if field.search and field.search.order and (s.pickLeft or s.click
        or (action~=nil and action~=19 and not preserve)) then Entry.clear(field) end
    if action~=nil then
        releasePress(s)
        if s.popup or s.typing or s.menu or s.help then latchHeld(s) end
    end
    if s.edit then
        local updated=s.edit.kind=="kit" and action=="apply"
        local resume=updated and s.edit.resumePlacement
        Editor.action(s,field,Hud.selection(field),action)
        if action=="draftName" and s.typing=="name" then latchHeld(s) end
        if not s.edit then
            latchHeld(s)
            if updated then
                local c=s.catalog
                local _,chosen=Catalogue.rows(c,s.kits[c.side])
                if not chosen then c.query,c.offset,c.scroll="",0,0 end
                if resume then place(s,c.index,c.side,true) end
            end
        end
        return
    end
    if s.map or action=="map" then travel(s,action,dt) return end
    if action~=nil then
        action=uiAction(s,action)
        if action=="exited" then return end
    end
    local small,full,large=s.digit==4,s.digit==5,s.digit==6
    local massive,thirty,forty=s.digit==7,s.digit==8,s.digit==9
    thirty,forty=thirty or action==17,forty or action==18
    local scout,waypoint=pressed(0x4E) or action==20,pressed(0x4F) or action==21
    local van,unload=s.digit==0,pressed(0x55) or action==24
    local group=pressed(0x47)
    local enter=(group and down(0x11)) or action==19
    if group and not enter then
        if not s.layout then
            modeChange(s)
            Battle.group(field,down(0x10))
            s.teamPage=nil
        end
        return
    end
    local reset=pressed(0x08) -- Backspace
    local fight=pressed(0x20) and not field.automatic
    reset=reset or action==8
    small,full,large=small or action==4,full or action==5,large or action==6
    if van then place(s,4,s.catalog.side) end
    if action==9 then modeChange(s) s.hide=not s.hide s.menu=nil end
    if action==16 then s.help=not s.help s.menu=nil end
    if action==15 or action==31 then s.menu=nil end
    if action==15 then s.focus=true end
    if action==31 then modeChange(s) s.toggleTrack=true end
    if action==13 or action==14 then
        local side=action-12
        local n=#Hud.list(field,side)
        s.pages[side]=s.pages[side]%math.max(1,math.ceil(n/Hud.pageSize))+1
    end
    if type(action)=="table" or action==10 or action==11 or action=="all3" or action=="all4" then
        local exact=type(action)=="table"
        local choice=if exact then action elseif type(action)=="string" then tonumber(action:sub(4)) else action-9
        if exact and action.isTeam then
            local active=false
            for _,u in field.units do if u.team==action and u.ready and not u.dead then active=true break end end
            if not active then return end
        elseif exact and (action.gone or action.dead or not action.ready or not table.find(if action.transport then field.vehicles else field.units,action)) then return end
        if s.crewVan then
            local v=s.crewVan
            Battle.roster(field,choice)
            local troops=Battle.squad(field)
            Battle.roster(field,v)
            modeChange(s)
            board(s,v,troops)
            return
        end
        if s.spawn or s.pointOrder then modeChange(s) end
        Battle.roster(field,choice)
        s.menu=nil
        log("Roster selected "..#Battle.squad(field))
    end
    if reset or field.cleaning then
        s.orderFocus=nil
        s.pages,s.teamPage,s.rosterBank={1,1,1,1},nil,1
        if reset then
            if s.roomView then focusSelection(s) s.mapMoved=true end
            Roster.reset(field)
        end
        s.layout,s.menu=nil,nil
        modeChange(s)
        return
    end
    local site=type(action)=="number" and action>=25 and action<=30
    if scout or waypoint or site then
        if Roster.busy(field) or s.layout then
            Roster.note(field,"Wait for placement")
            return
        end
        if action==29 then Roster.note(field,Scout.pin(s)) return end
        if action==30 and not s.pin then Roster.note(field,"Pin a location first") return end
        modeChange(s)
        s.focusDoor=nil
        Entry.clear(field)
        Terrain.clear(terrain)
        if s.scout and scout then
            Roster.note(field,if Scout.anchor(s) then "Field set" else "Find loaded dry ground")
        else
            local target=if action==30 then s.pin elseif site then s.sites[action-24] else nil
            Roster.note(field,Scout.start(s,waypoint,target) or "Fly with WASD")
        end
        return
    end
    if type(action)=="string" and action:match("^multi%d+$") and field.sides>2 and not s.layout then
        modeChange(s)
        Scout.resume(s)
        s.menu=nil
        stage(s,tonumber(action:sub(6)),field.sides)
        return
    end
    if s.spawn or s.pickLeft or s.click or s.pointOrder or fight or small or full or large or massive
        or action==12 or thirty or forty or enter or unload then
        Scout.resume(s)
    end
    if unload then
        if not s.layout then modeChange(s) end
        local squad=Battle.squad(field)
        for _,v in field.vehicles do
            for _,u in v.seats do
                if #squad==0 or u.selected then Motor.unload(field,v,Roster.note) break end
            end
        end
        return
    end
    if not s.layout and (small or full or large or massive or action==12 or thirty or forty) then
        s.menu=nil
        stage(s,if forty then 40 elseif thirty then 30 elseif massive or action==12 then 20 elseif large then 10 elseif full then 5 else 3)
    end
    if s.layout then
        s.pickLeft,s.click,s.dragU=nil,nil,nil
        if not s.layout.group then s.spawn=nil end
        placeNext(s)
        return
    end
    if enter then
        modeChange(s,true)
        s.menu=nil
        if Factions.locked(field) then return end
        if field.search and not field.search.auto then Entry.clear(field) Roster.note(field,"Search cancelled")
        elseif field.door then Entry.order(field,s,Battle.squad(field),Roster.note,action==19)
        else
            local squad=Battle.squad(field)
            Entry.find(field,s,Roster.note,nil,if action==19 and #squad>0 then squad else nil)
        end
        return
    end
    if fight then
        if not field.fighting and ((terrain.probe and terrain.probe.side and not terrain.probe.discard)
            or (terrain.queued and terrain.queued.side) or (s.pickLeft and s.pickLeft.side)) then
            field.status="Wait for spawn"
            return
        end
        modeChange(s)
        Battle.toggle(field)
        return
    end
    local left=s.pickLeft
    s.pickLeft=nil
    if left then
        if s.crewVan then
            local v=s.crewVan
            local troops={}
            left.vehicles,left.onlySide,left.add={},v.side,false
            Battle.select(field,left)
            for _,u in Battle.squad(field) do
                if not u.ride and u.side==v.side then table.insert(troops,u) end
            end
            Battle.roster(field,v)
            if #troops>0 then
                modeChange(s)
                board(s,v,troops)
            else Roster.note(field,"Pick matching infantry") end
            return
        end
        if s.pointOrder then
            if left.drag then return end
            s.carSearch=nil
            left.side,left.explicit=nil,s.pointOrder
            if s.areaAim then left.areaAim,left.add=s.areaAim,false end
            s.click=left
        elseif left.side then
            if not left.drag and not Factions.locked(field) and not s.click then
                if Motor.hit(left) or Battle.hit(left.screen,left.u,left.v,left.w,left.h) then
                    Roster.note(field,"Choose clear ground")
                else
                    s.groupClick=Roster.clock(field)
                    s.click=left
                end
            end
        else
            local van=Motor.hit(left)
            local unit=if left.drag then nil else Battle.hit(left.screen,left.u,left.v,left.w,left.h)
            -- Plain left clicks only select. Empty ground clears the
            -- current selection without allocating a terrain ray.
            local target=van or (unit and (unit.team or unit))
            local previous=s.lastPick
            s.lastPick=nil
            local same=if van then Motor.selected(van) else unit and unit.selected
                and (if unit.team then Hud.selection(field).team==unit.team else #Battle.squad(field)==1)
            local vanSelected=Battle.select(field,left)
            if target and not left.drag and not left.add and not s.debug then
                if same and previous and previous.target==target and s.age-previous.time<0.5
                    and ((left.u-previous.u)*left.w)^2+((left.v-previous.v)*left.h)^2<=(0.024*left.h)^2 then
                    editSelection(s)
                else s.lastPick={target=target,time=s.age,u=left.u,v=left.v} end
            end
            if vanSelected then
                s.spawn=nil
                Roster.note(field,if next(vanSelected.seats) then "RMB on clear road to drive" else "Pick crew or RMB with troops")
            end
            s.pointOrder=nil
            log((if left.drag then "Box" else "Click").." selected "..#Battle.squad(field)
                ..(if vanSelected then " including van #"..vanSelected.id else ""))
        end
    end
    local c=s.click
    if c and not c.side then
        c.squad=Battle.squad(field)
        local vanAt=Motor.hit(c)
        local enemy=Battle.hit(c.screen,c.u,c.v,c.w,c.h)
        if c.explicit then
            local first=c.squad[1]
            if not first then s.pointOrder,s.click=nil,nil return end
            if c.explicit=="ATTACK" then
                s.click=nil
                if not enemy or enemy.dead or enemy.side==first.side or not table.find(field.units,enemy) then
                    Roster.note(field,"Choose a live enemy")
                    return
                end
                s.pointOrder=nil
                Battle.target(field,c.squad,enemy)
                return
            elseif c.explicit=="BOARD" then
                if not vanAt or vanAt.side~=first.side then s.click=nil Roster.note(field,"Choose a friendly shuttle") return end
            else
                if vanAt or enemy then s.click=nil Roster.note(field,"Choose clear ground") return end
                if not c.areaAim then s.pointOrder=nil end
                return -- Move / Drive only request a terrain ray.
            end
        end
        s.pointOrder=nil
        if vanAt then
            if not table.find(field.vehicles,vanAt) then s.click=nil return end
            local boarders=false
            for _,u in c.squad do
                if not u.ride and u.side==vanAt.side then boarders=true break end
            end
            if #c.squad==0 or (Motor.selected(vanAt) and not boarders) then
                Battle.roster(field,vanAt)
                Roster.note(field,if next(vanAt.seats) then "RMB on clear road to drive" else "Select troops and RMB van")
            elseif boarders then board(s,vanAt,c.squad)
            else Roster.note(field,"Choose a friendly shuttle") end
            s.click,s.spawn=nil,nil
            return
        end
        local d=field.door
        if d and d.u and not Factions.locked(field) and ((c.u-d.u)*c.w)^2+((c.v-d.v)*c.h)^2<=(0.021*c.h)^2 then
            Entry.order(field,s,c.squad,Roster.note)
            s.click=nil
            return
        end
        if #c.squad>0 then
            local target=enemy
            if target and table.find(field.units,target) then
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
        if exit or toggle then Roster.reset(field,exit and not restore) end
        field.now+=dt
        Roster.drain(field,dt)
    end
    if pending then
        if restore or exit or toggle then pending.attempts = 0 end
        restore = false
        retryCleanup()
        return
    end
    if restore or endHeld or (toggle and s) then
        -- Only a new End press can request another verified exit for a stuck crew.
        local manualRetry=exit and not restore and field.cleaning
        restore = false
        stop("exit",manualRetry)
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
    if Trial.busy() then return end
    if s.airport then
        if s.age<0.9 then return end
        s.airport=nil
        if not (terrain.probe or terrain.queued or s.click or s.pickLeft) then Trial.arm(s,field) end
        if not Trial.busy() then stop("exit") end
        return
    end
    keyboard(s)
    if not s.map and not s.edit and pressed(0x42) then
        if down(0x11) and down(0x10) then
            if not (s.help or s.menu or s.popup or s.typing or s.debug) then Trace.toggle(field) end
        else
            modeChange(s)
            s.debug=not s.debug
            s.regions=nil
        end
    end
    -- M remains native. Offer the GPS action on return, without opening
    -- another screen or moving the camera when a destination changes.
    if not (s.map or s.debug or s.edit or s.typing or s.hide) then Map.navigation(s) end
    if not s.map and not s.edit and pressed(0x48) then
        releasePress(s)
        local captured=s.menu or s.help
        if down(0x10) then
            modeChange(s)
            s.hide,s.debug,s.help=not s.hide,false,false
        else
            s.help,s.hide=not s.help,false
        end
        s.menu=nil
        if captured then latchHeld(s) end
    end
    local chartKey=pressed(if s.debug then 0x4D else 0x54)
    if chartKey and s.debug then -- M, diagnostic input source only
        mode = mode % #sources + 1
        requestMouse(false)
        s.renew,s.rawX,s.rawY,s.scroll=0,0,0,0
        s.pick, s.source = nil, "WAIT"
        log("mode " .. sources[mode] .. " | " .. summary(s))
    end
    if s.debug and pressed(0x54) then -- T
        deltaLook = not deltaLook
        log(if deltaLook then "Look timing DELTA" else "Look timing RATE")
    end
    if pressed(0x59) and s.debug then flip = -flip end -- Y
    if pressed(0xBB) then gain = math.min(32, gain * 2) end
    if pressed(0xBD) then gain = math.max(0.125, gain / 2) end
    s.ping = math.max(0, s.ping - dt)
    if not s.map and not s.edit and not (s.hide and not s.debug) then
        -- Tab is LB and Alt is right stick on the installed runner. Keep
        -- number keys available for direct placement and battle presets.
        local prev,nextSide=pressed(0xBC),pressed(0xBE)
        if not s.debug and not s.action and (prev or nextSide) then
            local current=Hud.selection(field).side or s.commandSide
            switchTeam(s,(current-1+(if prev then -1 else 1))%field.sides+1)
        end
    end
    fieldKeys(s)
    pointer(s, dt)
    clicks(s)
    if chartKey and not (s.edit or s.debug or s.typing) then s.action=if s.map then "closeMap" else "map" end
    if s.action=="map" or not (s.hide and not s.debug) then commands(s,dt) end
    if not session then return end
    if s.areaAim and (not s.pointOrder or not Area.current(field,s.areaAim)) then modeChange(s) end
    if (s.popup=="cars" and not Hud.selection(field).side)
        or (s.popup=="area" and not Hud.selection(field).canArea) then latchHeld(s) s.popup=nil end
    if s.carSearch then nearbyOrder(s) end
    if s.crewVan then
        if not s.crewVan.ready or s.crewVan.gone or not table.find(field.vehicles,s.crewVan) then modeChange(s) end
    elseif s.pointOrder and #Battle.squad(field)==0 then modeChange(s) end
    if not s.map and not s.edit and pressed(0x2E) then -- Delete
        s.layout,s.pointOrder,s.areaAim=nil,nil,nil
        s.awaitGround=nil
        Entry.clear(field)
        s.click, s.ping = nil, 0
        Terrain.clear(terrain)
    end
    -- Capture the world ray before this tick changes the camera pose.
    if s.click and not call("CAMERA::IS_CAM_RENDERING", "i32->b", s.cam) then
        s.click = nil
        Terrain.clear(terrain)
        terrain.status = "Waiting for camera"
    end
    if field.cleaning then s.awaitGround=nil end
    local checking=(terrain.probe and not terrain.probe.cover) or s.click
    local point=Terrain.tick(terrain, s.ped, s.click, dt, s)
    if terrain.rejected then
        Roster.note(field,terrain.rejected)
        terrain.rejected=nil
    end
    if checking and not terrain.probe and not terrain.queued then
        s.pickNotice=if not point and terrain.status~="RMB mark   Delete clear" then s.age+2.25 else nil
        if s.pickNotice and not s.layout then log("Pick rejected - "..terrain.status) end
    end
    s.click = nil
    -- Terrain.clear(), a fresh click or a changed selection invalidates
    -- any deferred command. Do not hold the queue on a streaming failure.
    if s.awaitGround and s.awaitGround~=terrain.point then s.awaitGround=nil end
    point=point or s.awaitGround
    if point and not s.layout and (point.side or (point.squad and #point.squad>0)) then
        local ready=Scout.destination(s,point)
        if ready==false then
            s.awaitGround=point
            point=nil
        else
            s.awaitGround=nil
            if not ready then
                point=nil
                Terrain.clear(terrain)
                Roster.note(field,"Ground unavailable - retry")
            end
        end
    end
    if point then
        local item=s.placeIndex and Catalogue.template(s.catalog,s.placeIndex)
        if point.areaAim then
            local a=point.areaAim
            if a~=s.areaAim or not Area.current(field,a) then
                modeChange(s)
                Roster.note(field,"Selection changed")
            elseif not a.center then
                a.center={x=point.x,y=point.y,z=point.z}
                a.yaw=point.yaw or s.yaw
            else
                local radius=math.sqrt((point.x-a.center.x)^2+(point.y-a.center.y)^2)
                local plan,why=Area.issue(field,a,a.center,radius,a.yaw)
                modeChange(s)
                if not plan then Roster.note(field,why) end
            end
        elseif point.parked then
            local valid=point.refs~=nil
            for _,u in point.squad do
                if not valid or not Orders.matches(point.refs,u) then valid=false break end
            end
            if valid then
                local v=Motor.borrow(field,point.squad,point,Roster.note)
                if v then Battle.roster(field,v) end
            else Roster.note(field,"Selection changed") end
            Terrain.clear(terrain)
        elseif point.side and not s.layout and item and item[4]>1 then
            if not Roster.busy(field) then
                s.layout={group=true,name=Catalogue.groupName(s.catalog,s.placeIndex),clicked=s.groupClick,side=s.side,recipe=point.recipe,members=item.composition and item.composition.members,
                    formation=item.composition and item.composition.formation,
                    n=item[4],base=#field.units,x=point.x,y=point.y,
                    z=point.z+0.8,yaw=s.yaw,index=1,tries=0,settle=s.age,repeatPlace=point.add}
                Roster.note(field,"Deploying group")
            else Roster.note(field,"Wait for placement") end
        else
            point.manual=point.side~=nil and (not s.layout or s.layout.group)
            local _,_,waiting=Battle.point(field,s,point)
            if waiting then s.awaitGround=point end
            if point.side and s.fromDrawer and not point.add and not s.layout then modeChange(s) end
        end
    end
    field.staging=s.layout~=nil
    Roster.tick(field,s,dt)
    if field.cleaning and s.layout then
        s.layout=nil
        modeChange(s)
    end
    if field.controlGroups and (not s.pruneAt or s.age>=s.pruneAt) then
        Groups.prune(field)
        s.pruneAt=s.age+0.25
    end
    Motor.tick(field,s,Roster.note)
    Entry.survey(field,s)
    Entry.tick(field,s,Roster.note)
    local moved=pan(s, dt)
    local template=s.spawn and s.placeIndex and Catalogue.template(s.catalog,s.placeIndex)
    local preview=template and not (s.debug or s.map or s.edit or s.menu or s.help or s.hide or s.typing or s.layout or s.dragU or Hud.hit(s,s.u,s.v))
    Preview.tick(s,terrain,dt,if preview then template[4] else 0,s.placeIndex==4,
        template and template.composition and template.composition.formation)
    local clean=s.map or (s.hide and not s.debug)
    if clean then
        s.redrawUnits=true
        Battle.tick(field,nil,false)
        return
    end
    moved=moved or s.redrawUnits
    s.redrawUnits=nil
    local d=field.door
    if d and (moved or not d.recheck or d.recheck>=s.age) then
        d.u,d.v=projectUnit(d)
        if moved or not d.recheck then d.recheck=s.age+0.12 end
    end
    for _,v in field.vehicles do
        -- Native projection can lag one frame behind a long camera jump.
        -- Refresh once after the last change, even for a parked van.
        if v.ready and v.pos and (moved or v.dirty or v.reproject) then
            Motor.project(v,projectUnit)
            v.reproject=moved or v.dirty
            v.dirty=false
        end
    end
    Terrain.reproject(terrain)
    -- During camera motion a validated perspective frame replaces one
    -- engine projection per unit. A failed check uses the exact native.
    local projector=projectUnit
    if moved and #field.units>=14 and s.viewportWidth and not field.cleaning then
        local ok,project=pcall(Terrain.batch,terrain,s.viewportWidth,s.viewportHeight)
        if ok and project then
            projector=project
            if not s.batchSeen then log("Batch projection active") s.batchSeen=true end
        end
    end
    Battle.tick(field,projector,moved,s.height<28 or s.pitch>math.rad(-48))
    local aim=s.areaAim
    if aim and aim.center and s.viewportWidth then
        local ok,radius,ring=pcall(Terrain.ring,terrain,{u=s.u,v=s.v,w=s.viewportWidth,h=s.viewportHeight},aim.center)
        if ok then aim.radius,aim.ring=radius,ring else aim.radius,aim.ring=nil,nil end
    elseif not (s.layout or s.spawn or s.pointOrder or s.awaitGround or s.dragU or s.map or s.edit) then
        Area.probe(field,terrain,s.ped,Terrain.cover)
    end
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
    diamond(0.047,0.051,0.055,5)
    diamond(0.45,0.79,0.55,2)
    ui.draw_rect(x-2,y-2,4,4,0.45,0.79,0.55,1)
end

-- Overlay callbacks draw only. The game-sprite path calls this on script ticks.
local function draw(s)
    clicks(s)
    local w, h = ui.viewport_size()
    if w < 1 or h < 1 then return end
    s.aspect = w/h
    s.displayU, s.displayV, s.viewportWidth, s.viewportHeight = s.u, s.v, w, h
    local x, y = s.u*w, s.v*h
    local row=function() end
    if s.debug then
    local a, b = math.floor(w*0.026), math.floor(h*0.065)
    ui.draw_rect(a, b, 422, if ui==sprites then 121 else 211, 0.106, 0.114, 0.125, 0.97, 5)
    ui.draw_rect(a, b+7, 3, 22, 0.82, 0.85, 0.87, 1)
    row=function(i, label, highlight)
        -- Each sprite glyph consumes part of the shared game draw budget.
        if ui==sprites then
            if i>=2 and i<=6 then return end
            if i>=7 then i-=5 end
        end
        local tint=if highlight then Carbon.white else Carbon.dim
        ui.draw_text(a+14,b+9+i*18,label,tint[1],tint[2],tint[3],1)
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
    end
    local modal=s.menu=="combat" or (s.menu and s.popup~=nil) or (s.edit and s.edit.kind=="builder")
    local clean=s.map or modal or (s.hide and not s.debug)
    if not clean and (s.debug or not terrain.point or not terrain.point.side) then drawDestination(terrain,w,h) end
    local blues,reds,selected,totals
    if ui==sprites then
        sprites.markerLimit=if s.debug or s.hide or not s.drawer then 118 elseif #field.units>50 then 88 else 98
        if s.areaAim or s.popup=="area" then sprites.markerLimit=math.max(40,sprites.markerLimit-32) end
    end
    s.screen,blues,reds,selected,totals,s.vehicleScreen=Battle.draw(field,s.spawn,row,w,h,ui,s.debug,clean,s.height)
    s.vehicleScreen=s.vehicleScreen or {}
    if not s.debug then Hud.draw(ui,s,field,terrain,w,h,blues,reds,selected,totals) end
    if clean and not s.map and not modal then s.hudGap=0 return end
    local aim=s.areaAim
    if aim and aim.ring and not (clean or s.menu or s.help or s.hide) then
        local c=if aim.radius>=10 and aim.radius<=25 then Carbon.health else Carbon.warning
        for i,pt in aim.ring do
            if ui==sprites and #field.units>50 and i%2==0 then continue end
            ui.draw_rect(pt[1]*w-2,pt[2]*h-2,4,4,c[1],c[2],c[3],0.85)
        end
    end
    if s.dragU then
        local x0, y0 = s.dragU*w, s.dragV*h
        local l, t, width, height = math.min(x0,x), math.min(y0,y), math.abs(x0-x), math.abs(y0-y)
        ui.draw_rect(l,t,width,height, 0.82,0.85,0.87,0.12)
        ui.draw_rect_outline(l,t,width,height, 0.82,0.85,0.87,1,0,1.5)
    end
    if s.ping > 0 then
        local r = 7 + (0.7-s.ping)*26
        ui.draw_rect_outline(s.pingU*w-r,s.pingV*h-r,2*r,2*r, 0.47,0.75,1,s.ping/0.7,r,2)
    end
    local size = math.clamp(h/90, 9, 24)
    local function cross(r,g,blue,thickness)
        ui.draw_line(x-size,y,x+size,y,r,g,blue,1,thickness)
        ui.draw_line(x,y-size,x,y+size,r,g,blue,1,thickness)
    end
    cross(0.047,0.051,0.055,5)
    if (s.spawn or s.pointOrder) and not s.debug and not Hud.hit(s,s.u,s.v) then
        local c=if s.spawn then Carbon.marks[s.side] else Carbon.accent
        if ui.badge then ui.badge(if s.spawn then "placecursor" else "target",x,y,size*3.4,{c[1]*255,c[2]*255,c[3]*255,1})
        else ui.draw_rect_outline(x-size*1.4,y-size*1.4,size*2.8,size*2.8,c[1],c[2],c[3],1,1,2) end
    end
    local c=if s.right then Carbon.warning elseif s.left then Carbon.health elseif s.spawn then Carbon.marks[s.side] else Carbon.white
    cross(c[1],c[2],c[3],if s.spawn and not (s.right or s.left) then 3 else 2)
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
            -- Shift+H intentionally emits no pieces. Still require a completed
            -- draw callback every frame and unchanged native fault count.
            local hidden=session.hide and not (session.debug or session.map or session.edit) and session.hudGap==0
            assert(kit.state.faults==faults and (kit.count()>0 or hidden),"Game HUD draw failed")
        end
    end
    kit.end_frame()
end
vise.events.on("vise.mods.restore_all", function() restore = true end)
vise.on_unload(function(reason)
    if reason == "shutdown" then return end
    if session or releaseGuard then pcall(suppress, mouseControls) end
    stop(reason)
    Trial.unload()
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
    if Trial.busy() and vise.native.available() then
        local ok,done=pcall(Trial.tick,session,field,dt)
        if not ok then Trial.error(done) stop("trial guard")
        elseif done then stop("exit") end
    end
end)
log("03 ready | terminal eye + census | Ctrl Shift F2 from gameplay")
