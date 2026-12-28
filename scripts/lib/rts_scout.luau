-- Keep streaming focus near the editor, including while units are deployed.
-- The player remains at the actual gameplay position.
local Scout={}
-- Only camera destinations. Always resample streamed terrain even at a site
-- that has worked before. Pins live in this F2 session and never touch GPS.
Scout.sites={
    {name="WEST LAWN",x=-5393.4,y=3493.4,z=66.8},
    {name="NORTH FIELD",x=-5584.05,y=4623.88,z=7.39},
    {name="MOTEL",x=-5334.55,y=3499.60,z=66.6},
    {name="MEADOW",x=-1948.56,y=1493.6,z=5.7},
}
function Scout.pin(s)
    local p=if s.scout then s.collision else {x=s.x+s.east,y=s.y+s.north,z=s.focusZ or s.z}
    if not p or (s.scout and (p.x-s.x-s.east)^2+(p.y-s.y-s.north)^2>0.5^2) then
        return "Wait for loaded ground"
    end
    s.pin={x=p.x,y=p.y,z=p.z}
    return "Location pinned"
end
local call=vise.native.call
local function log(text) vise.log("[RTS Scout] "..text) end
local retrySeconds=2.4
local function free()
    return call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b")==false
        and call("STREAMING::IS_LOAD_SCENE_ACTIVE","->b")==false
end

local function focus(x,y,z)
    call("STREAMING::SET_FOCUS_POS_AND_VEL","v3,v3->",x,y,z,0,0,0)
    call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",x,y,z)
end

local function unpin(s)
    if s.terminalPin then
        call("INTERIOR::UNPIN_INTERIOR","i32->",s.terminalPin)
        s.terminalPin=nil
    end
end
local function leaveTerminal(s)
    unpin(s)
    s.terminal=nil
end

local function launch(s,x,y)
    leaveTerminal(s)
    s.scout=true
    s.roomView,s.surfaceZ,s.travelSet=nil,nil,nil
    s.streamX,s.streamZ,s.groundTarget,s.mapWarning=nil,nil,nil,nil
    s.streamCheck,s.retryFocus,s.requestAt=nil,nil,nil
    s.floorHint,s.orderFocus=nil,nil
    s.lastX,s.lastY,s.since,s.lastGround=nil,nil,nil,nil
    s.origin=s.origin or {x=s.x,y=s.y,z=s.z}
    s.east,s.north=x-s.x,y-s.y
    s.pitch,s.yaw,s.height=math.rad(-72),0,65
    s.focusZ=math.clamp(s.focusZ or s.z,3,1200)
    s.scroll,s.u,s.v=0,0.5,0.5
    s.mapMoved,s.samples,s.nextFocus,s.collision=true,0,0,nil
    s.mapMessage="LOADING TERRAIN"
end

function Scout.waypoint()
    if call("MAP::IS_WAYPOINT_ACTIVE","->b")~=true then return nil,"Set a map waypoint first" end
    local x,y,z=call("MAP::_GET_WAYPOINT_COORDS","->v3")
    if type(x)~="number" or type(y)~="number" or not (math.abs(x)<100000 and math.abs(y)<100000) then
        return nil,"No waypoint"
    end
    return {x=x,y=y,z=65,floor=if type(z)=="number" and z~=0 and z>-200 and z<999 then z else nil}
end

function Scout.start(s,waypoint,site)
    local x,y=s.x+s.east,s.y+s.north
    local hint
    if site then
        x,y=site.x,site.y
        hint=site.floor or (if site.z~=65 then site.z else nil)
    elseif waypoint then
        local p,why=Scout.waypoint()
        if not p then return why end
        x,y,hint=p.x,p.y,p.floor
    end
    if not free() then return "Streaming busy" end
    if not s.ownsFocus and call("STREAMING::_IS_FOCUS_SET","->b")~=false then return "Focus already in use" end
    if not (math.abs(x)<100000 and math.abs(y)<100000) then return "Invalid coordinates" end
    launch(s,x,y)
    if hint then s.floorHint={x=x,y=y,z=hint} end
    if site then s.focusZ=site.z elseif waypoint then s.focusZ=65 end
    log(string.format("Search %.1f %.1f",x,y))
end

function Scout.release(s)
    leaveTerminal(s)
    if s.ownsFocus then
        call("STREAMING::CLEAR_FOCUS","->")
        if call("STREAMING::_IS_FOCUS_SET","->b")~=false then return false end
        s.ownsFocus=nil
        log("Focus cleared")
    end
    return true
end

-- Site shortcuts and N only change the view. An actual editor command
-- can leave the survey view in place without a separate confirmation.
function Scout.resume(s)
    if not s.scout then return end
    s.scout,s.lastX,s.collision=nil,nil,nil
    s.streamX,s.streamY,s.streamAt=nil,nil,0
    s.autoGround,s.mapMoved=not s.freeCamera,true
end

function Scout.home(s)
    if not s.origin then return end
    assert(Scout.release(s),"Streaming focus pending")
    s.x,s.y,s.z=s.origin.x,s.origin.y,s.origin.z
    s.origin,s.scout,s.mapMoved,s.collision,s.remote,s.retryFocus=nil,nil,nil,nil,nil,nil
    s.focusZ,s.autoGround,s.streamStart=nil,nil,nil
    s.surfaceZ,s.roomView,s.travelSet=nil,nil,nil
    s.streamX,s.streamY,s.groundTarget,s.mapWarning,s.streamAt=nil,nil,nil,nil,nil
    s.streamCheck,s.streamZ,s.requestAt=nil,nil,nil
    s.floorHint,s.orderFocus=nil,nil
end

local function ground(x,y,ceiling)
    local z,n=buffer.create(16),buffer.create(16)
    buffer.fill(z,0,255)
    if not call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",x,y,ceiling or 1000,z,n) then return end
    local h=buffer.readf32(z,0)
    if not (h>-200 and h<999) then return end
    return h,buffer.readf32(n,8)
end

-- An overhead probe can return a roof or an overpass, even while the
-- camera and the troops are at street level. Follow a recently verified
-- local floor first. Never use free-flight eye altitude as a surface.
local function localGround(s,x,y)
    local p=s.floorHint
    if p and (x-p.x)^2+(y-p.y)^2<=55^2 then
        -- A four metre probe alone can climb one deck of a multistorey
        -- garage on every pan. Search just above the street first.
        local z,n=ground(x,y,p.z+1.4)
        if z and math.abs(z-p.z)<=2 then return z,n end
        z,n=ground(x,y,p.z+4)
        if z and math.abs(z-p.z)<=4 then return z,n end
        if not z then
            p.missing=p.missing or s.age
            if s.age-p.missing<0.7 then return end
        end
    end
    return ground(x,y)
end

local function remember(s,x,y,z)
    s.floorHint={x=x,y=y,z=z}
end

-- A streamed river bed passes the ground and collision checks as well.
-- Use the same water probe before showing Ready and at the final click.
local function submerged(x,y,h)
    local water=buffer.create(16)
    return call("WATER::GET_WATER_HEIGHT_NO_WAVES","v3,buf->b",x,y,math.max(0,h+0.9)+40,water)
        and buffer.readf32(water,0)>=h-0.05
end

-- Every retry borrows the camera's existing focus briefly. Coalesce group
-- requests so five simultaneously loading slots cannot fight over focus.
local function refresh(s,p)
    if s.age<(s.requestAt or 0) or not free() then return end
    -- A validated ray can land well beyond the virtual camera target at
    -- shallow pitch. Bound to the actual pick range plus formation offsets.
    if (s.x+s.east-p.x)^2+(s.y+s.north-p.y)^2>830^2 then return end
    s.orderFocus=nil
    focus(p.x,p.y,p.z+0.9)
    s.retryFocus,s.requestAt=true,s.age+0.14
    return true
end

function Scout.transient(why)
    return why=="Terrain still loading" or why=="Ground not loaded"
end

-- A distant street may have no shape at all yet. The intersection with
-- the last known elevation is ONLY a streaming hint. A fresh native ray
-- must still pass every check, including world position and occupancy.
function Scout.retryRay(s,ray)
    if not s or not s.ownsFocus or ray.floor or ray.parked or ray.dz> -0.1 or
        not (ray.side or (ray.squad and #ray.squad>0)) or (ray.attempts or 0)>=2 then return false end
    local z=if s.floorHint then s.floorHint.z elseif s.surfaceZ then s.surfaceZ-0.9 else nil
    if not z then return false end
    local along=(z-ray.z)/ray.dz
    if not (along>0.25 and along<=800) then return false end
    local p={x=ray.x+along*ray.dx,y=ray.y+along*ray.dy,z=z}
    if (s.x+s.east-p.x)^2+(s.y+s.north-p.y)^2<55^2
        or call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",p.x,p.y,z+0.9)==true then return false end
    ray.started=ray.started or s.age
    if s.age-ray.started>retrySeconds-0.4 then return false end
    if not refresh(s,p) then return false end
    ray.attempts=(ray.attempts or 0)+1
    ray.retryAt=s.age+0.2
    s.requestAt=s.age+0.35
    log(string.format("Surface retry %d at estimated %.1f %.1f %.1f",ray.attempts,p.x,p.y,p.z))
    return true
end

-- The centre and its formation slots share one deadline. A successful
-- centre sample never clears that budget or grants a slot permission.
function Scout.retryMove(s,p,slot)
    if not s.ownsFocus or not slot then return false end
    p.started=p.started or s.age
    if s.age-p.started>=retrySeconds then return false end
    p.retryAt=s.age+0.15
    refresh(s,slot)
    return true
end

-- On a long oblique pick, immediately restoring the virtual camera anchor
-- can unload the street before creation or the first step. Give a recovered
-- order a short stationary window. Panning, reset and travel take priority.
function Scout.confirm(s,p,recovered)
    if not s.ownsFocus then return end
    local x,y=s.x+s.east,s.y+s.north
    local d=(x-p.x)^2+(y-p.y)^2
    if d<=55^2 and s.streamZ and math.abs(s.streamZ-p.z-0.9)>2 then
        s.streamX,s.streamZ,s.streamAt=nil,p.z+0.9,0
    end
    if s.orderFocus and (s.orderFocus.x-p.x)^2+(s.orderFocus.y-p.y)^2>55^2 then
        s.orderFocus=nil
    end
    if recovered and d>80^2 and free() then
        focus(p.x,p.y,p.z+0.9)
        s.orderFocus={x=p.x,y=p.y,z=p.z+0.9,eyeX=x,eyeY=y,expires=s.age+15,check=s.age+1}
        s.retryFocus=true
        log(string.format("Following recovered destination %.1f %.1f",p.x,p.y))
    end
end

-- A ray can hit loaded ground and the clicked centre can be resident,
-- while the subsequent model load or a neighbouring nav slot loses it.
-- Spend one shared budget for this deployment, never 2.4 s per attempt.
function Scout.retrySlot(s,job,reason,missing)
    if not s.ownsFocus or job.responder or not job.point.manual or not Scout.transient(reason) then return false end
    local plan=if job.slot then job.slot.plan else job
    if not plan.waitUntil then
        plan.waitUntil=s.age+retrySeconds
        log(string.format("Placement waiting at %.1f %.1f - %s",job.point.x,job.point.y,reason))
    end
    if s.age>=plan.waitUntil then
        if not plan.expired then log("Placement collision budget expired") plan.expired=true end
        return false
    end
    job.waiting=true
    refresh(s,missing or job.point)
    return true
end

-- At the airport a near-horizontal free camera can have its orbit target
-- far beyond check-in. Ground there (or the roof) cannot certify the room
-- around the eye. Keep this narrow until other interiors have field data.
local function terminal(s,x,y,z)
    local old=s.terminal
    if not (x and s.freeCamera and not s.tracking and (x+2320.12)^2+(y+809.17)^2<95^2
        and z>3 and z<21) then
        if old then
            leaveTerminal(s)
            s.streamAt,s.streamX,s.streamCheck,s.mapWarning=0,nil,nil,nil
        end
        return false
    end
    if old and s.age<old.nextCheck then return true end
    if old and old.x and s.age<old.idle and (x-old.x)^2+(y-old.y)^2+(z-old.z)^2<1 then return true end
    if not free() or (not s.ownsFocus and call("STREAMING::_IS_FOCUS_SET","->b")~=false) then
        s.mapWarning="STREAMING BUSY"
        s.terminal={nextCheck=s.age+0.5}
        return true
    end
    local moved=not old or not old.x or (x-old.x)^2+(y-old.y)^2+(z-old.z)^2>=1
    s.origin=s.origin or {x=s.x,y=s.y,z=s.z}
    s.ownsFocus=true
    local refreshEye=moved or call("STREAMING::_IS_FOCUS_SET","->b")~=true
    if refreshEye then focus(x,y,z) end
    -- Coordinate volumes overlap here. Only pin a collision-identified
    -- interior. A coordinate-only match can be an unrelated cold room.
    local room=call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x,y,z)
    if room>0 and not call("INTERIOR::IS_VALID_INTERIOR","i32->b",room) then room=0 end
    if s.terminalPin and s.terminalPin~=room then unpin(s) end
    local cold=room>0 and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)==false
    if cold and not s.terminalPin then
        call("INTERIOR::PIN_INTERIOR_IN_MEMORY","i32->",room)
        s.terminalPin=room
    end
    local loaded=call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",x,y,z)==true
    if (cold or not loaded) and not refreshEye then focus(x,y,z) end
    if not old or old.room~=room or old.cold~=cold then
        log(string.format("Terminal eye %.1f %.1f %.1f interior %d cold %s",x,y,z,room,tostring(cold)))
    end
    s.mapWarning=if cold or not loaded then "LOADING TERRAIN" else nil
    s.terminal={x=x,y=y,z=z,room=room,cold=cold,nextCheck=s.age+0.15,idle=s.age+(if s.mapWarning then 0.4 else 1)}
    return true
end

-- WASD needs no mode switch. A stationary remote field can silently lose
-- residency. Check it once a second, without polling the local player or
-- continually rewriting focus when the cached ground is still resident.
function Scout.track(s,dt,eyeX,eyeY,eyeZ)
    if s.scout or s.awaitGround then return end
    local f=s.orderFocus
    if f then
        if s.age<f.expires and s.ownsFocus and (s.x+s.east-f.eyeX)^2+(s.y+s.north-f.eyeY)^2<8^2 then
            if s.age>=f.check then
                f.check=s.age+1
                if free() and (call("STREAMING::_IS_FOCUS_SET","->b")~=true
                    or call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",f.x,f.y,f.z)~=true) then
                    focus(f.x,f.y,f.z)
                end
            end
            return
        end
        s.orderFocus=nil
    end
    if s.retryFocus then
        if s.requestAt and s.age<s.requestAt then return end
        -- The stream cache describes the view, not the temporary click.
        -- Refresh even on a stationary camera after cancellation/expiry.
        s.streamX,s.streamAt,s.retryFocus=nil,0,nil
        if s.terminal then s.terminal.x,s.terminal.nextCheck=nil,0 end
    end
    if terminal(s,eyeX,eyeY,eyeZ) then return end
    if s.groundTarget and not s.tracking and not s.freeCamera then
        local z=s.focusZ or s.z
        local delta=s.groundTarget-z
        s.focusZ=z+delta*(1-math.exp(-9*dt))
        if math.abs(delta)<0.04 then s.focusZ,s.groundTarget=s.groundTarget,nil end
        s.mapMoved=true
    end
    if s.age<(s.streamAt or 0) then return end
    if not s.ownsFocus and s.east^2+s.north^2<22^2 then
        s.mapWarning=nil
        return
    end
    local x,y=s.x+s.east,s.y+s.north
    if not (math.abs(x)<100000 and math.abs(y)<100000) then s.mapWarning="NO WORLD DATA" return end
    local moved=not s.streamX or (s.streamX-x)^2+(s.streamY-y)^2>=2^2
    if not moved and not s.mapWarning then
        if s.age<(s.streamCheck or 0) then return end
        s.streamCheck=s.age+1
        local z=s.streamZ or s.surfaceZ or s.z
        if call("STREAMING::_IS_FOCUS_SET","->b")==true
            and call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",x,y,z)==true then return end
        log(string.format("Idle focus or collision lost at %.1f %.1f %.1f",x,y,z))
        s.streamStart,s.mapWarning=s.age,"LOADING TERRAIN"
    end
    s.streamAt=s.age+0.12
    if not free() or (not s.ownsFocus and call("STREAMING::_IS_FOCUS_SET","->b")~=false) then
        s.streamAt,s.mapWarning=s.age+0.5,"STREAMING BUSY"
        return
    end
    if moved then s.streamStart=s.age end
    -- Camera height changes and free look must not push a stationary
    -- street focus up to a rooftop or into the air after a retry.
    local z=s.streamZ or s.surfaceZ or s.focusZ or s.z
    local wait=s.age-(s.streamStart or s.age)
    if wait>1.5 and s.mapWarning=="LOADING TERRAIN" then
        z=({10,80,250})[1+math.floor(wait/1.5)%3]
    end
    s.origin=s.origin or {x=s.x,y=s.y,z=s.z}
    if not s.ownsFocus then log("Free travel") end
    s.ownsFocus=true
    s.streamX,s.streamY=x,y
    focus(x,y,z)
    local height=localGround(s,x,y)
    if height and call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",x,y,height+0.9) then
        if not moved and s.mapWarning=="LOADING TERRAIN" then
            log(string.format("Camera ground restored after %.2fs",wait))
        end
        -- The last successful read may have used the previous cell's
        -- height or a search band. Actually move focus before caching it.
        if math.abs(height+0.9-z)>0.25 then focus(x,y,height+0.9) end
        remember(s,x,y,height)
        s.streamZ,s.streamCheck=height+0.9,s.age+1
        s.mapWarning=nil
        -- Ground belongs to placement and door probes. Free flight never
        -- changes altitude when a hill, roof or unloaded cell passes below.
        s.surfaceZ=height+0.9
        if s.autoGround and not s.freeCamera and not s.tracking then s.groundTarget=s.surfaceZ end
    else
        s.mapWarning="LOADING TERRAIN"
        if wait>2 then s.streamAt=s.age+0.45 end
    end
end

-- A remote cell can lose collision *after* the successful travel samples,
-- even with an idle camera. A ray hit is not evidence of resident collision.
-- Retry only a deliberate world command, only while we own streaming focus.
-- Keep its original world point, never relocate an actor or alter the camera.
function Scout.destination(s,p)
    if not p or p.parked then return true end
    if p.moveBatch then
        if not s.ownsFocus or s.age-p.started>=retrySeconds then
            log(string.format("Formation expired with %d/%d accepted",#p.moveBatch.assigned,p.moveBatch.total))
            p.moveBatch=nil
            return nil
        end
        return s.age>=p.retryAt
    end
    if p.started and (not s.ownsFocus or s.age-p.started>=retrySeconds) then
        log(string.format("Collision unavailable - order expired at %.1f %.1f %.1f",p.x,p.y,p.z))
        return nil
    end
    if not s.ownsFocus then return true end
    local z=p.z+0.9
    local function resident()
        return call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",p.x,p.y,z)==true
    end
    if p.retryAt and s.age<p.retryAt then return false end
    if resident() then
        if p.started then log(string.format("Collision recovered after %.2fs",s.age-p.started)) end
        remember(s,p.x,p.y,p.z)
        Scout.confirm(s,p,p.started)
        return true
    end
    if not p.started then
        p.started=s.age
        log(string.format("Destination collision absent - requesting ground %.1f %.1f %.1f",p.x,p.y,p.z))
    end
    p.retryAt=s.age+0.15
    refresh(s,p)
    return false
end

function Scout.update(s)
    if not s.scout or s.age<s.nextFocus then return end
    s.nextFocus=s.age+0.11
    local x,y=s.x+s.east,s.y+s.north
    if not free() or (not s.ownsFocus and call("STREAMING::_IS_FOCUS_SET","->b")~=false) then
        s.collision,s.samples,s.mapMessage=nil,0,"STREAMING BUSY"
        return
    end
    local moved=not s.lastX or (x-s.lastX)^2+(y-s.lastY)^2>0.5^2
    if moved then
        s.samples,s.collision,s.since=0,nil,s.age
        s.lastX,s.lastY=x,y
    end
    local start=s.since or s.age
    local band=math.floor((s.age-start)/1.5)
    local z=s.focusZ or s.z
    if band>0 and s.samples==0 then z=({40,8,140})[1+(band-1)%3] end
    if moved or not s.ownsFocus or s.samples<3 then
        s.ownsFocus=true
        focus(x,y,z)
    end
    local h,nz=localGround(s,x,y)
    local ready=h and call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",x,y,h+0.9)
    if h and ready then
        if s.lastGround and math.abs(h-s.lastGround)>0.45 then s.samples=0 end
        s.lastGround=h
        s.samples+=1
        if s.samples<=3 and math.abs(z-h-0.9)>0.25 then focus(x,y,h+0.9) end
        remember(s,x,y,h)
        s.surfaceZ=h+0.9
        if not s.freeCamera or (not s.travelSet and s.samples>=3) then
            if math.abs(s.surfaceZ-(s.focusZ or s.z))>0.1 then
                s.focusZ=s.surfaceZ
                s.mapMoved=true
            end
            s.travelSet=true
        end
        if s.samples>=3 and s.age-start>=0.2 and nz>=0.71 then
            if submerged(x,y,h) then
                s.collision,s.mapMessage,s.nextFocus=nil,"WATER    MOVE TO LAND",s.age+0.45
                return
            end
            if not s.collision then
                log(string.format("Ground %.2f %.2f %.2f after %.2fs",x,y,h,s.age-start))
            end
            s.collision={x=x,y=y,z=h+0.9}
            s.mapMessage="GROUND READY"
            s.nextFocus=s.age+0.45
            return
        end
    else
        s.samples=0
    end
    s.collision=nil
    s.mapMessage=if h and nz<0.71 then "STEEP GROUND" elseif s.age-start>7 then "NO GROUND    MOVE OR HOME" else "LOADING TERRAIN"
end

function Scout.anchor(s)
    local p=s.collision
    if not p or (p.x-s.x-s.east)^2+(p.y-s.y-s.north)^2>0.6^2 or not free() then return false end
    local h,nz=localGround(s,p.x,p.y)
    if not h or not (nz>=0.71) or math.abs(h+0.9-p.z)>0.5 or not call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION","v3->b",p.x,p.y,p.z) then return false end
    if submerged(p.x,p.y,h) then return false end
    s.x,s.y,s.z=p.x,p.y,p.z
    s.east,s.north,s.height,s.focusZ=0,0,34,nil
    s.surfaceZ,s.roomView=p.z,nil
    s.pitch,s.yaw,s.scroll,s.mapMoved=math.rad(-72),0,0,true
    s.scout,s.remote,s.lastX=nil,true,nil
    s.streamX,s.streamY,s.streamAt,s.mapWarning=p.x,p.y,0,nil
    s.streamZ=p.z
    focus(p.x,p.y,p.z)
    log(string.format("Field %.2f %.2f %.2f distance %.0f m",p.x,p.y,p.z,
        math.sqrt((p.x-s.origin.x)^2+(p.y-s.origin.y)^2)))
    return true
end

return Scout
