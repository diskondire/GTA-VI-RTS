-- Experiment 02. All projection and collision work runs on the script tick.
local Terrain = {}
local Orders=require("rts_orders")
local call = vise.native.call
local RANGE, TIMEOUT = 800, 1.5
local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function project(t, x, y, z)
    -- Poison reused float outputs so a partial native write cannot replay a hit.
    buffer.fill(t.bx,0,255)
    buffer.fill(t.by,0,255)
    local on = call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b",
        x, y, z, t.bx, t.by)
    if not on then return nil end
    local u, v = buffer.readf32(t.bx, 0), buffer.readf32(t.by, 0)
    if finite(u) and finite(v) then return u, v end
    return nil
end

-- Use the last displayed pitch and yaw with zero roll. Project three points on a
-- plane perpendicular to the view. Invert their screen basis, including any
-- viewport offset. This avoids assuming a vertical FOV or a 16:9 viewport.
local function projectionPlane(t)
    local x, y, z = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
    if not (finite(x) and finite(y) and finite(z)) then return nil end
    local c, s = math.cos(t.pitch), math.sin(t.pitch)
    local a,b = math.cos(t.yaw or 0),math.sin(t.yaw or 0)
    -- A wider basis reduces loss of precision at large world coordinates.
    local depth, offset = 40, 2
    local fx,fy,fz=x-depth*c*b,y+depth*c*a,z+depth*s
    local function basis(right,up)
        return project(t,fx+right*a+up*s*b,fy+right*b-up*s*a,fz+up*c)
    end
    local u, v = project(t,fx,fy,fz)
    local ru, rv = basis(offset,0)
    local tu, tv = basis(0,offset)
    if not (u and ru and tu) then return nil end
    local m11,m12,m21,m22 = ru-u, tu-u, rv-v, tv-v
    local det = m11*m22 - m12*m21
    if math.abs(det) < 1e-6 then return nil end
    return x,y,z,c,s,a,b,depth,offset,u,v,m11,m12,m21,m22,det,basis
end

Terrain.projectionPlane=projectionPlane

local function rayFor(t, click)
    local x,y,z,c,s,a,b,depth,offset,u,v,m11,m12,m21,m22,det,basis=projectionPlane(t)
    if not x then return nil end
    local du, dv = click.u-u, click.v-v
    local right = offset*(du*m22 - dv*m12)/det
    local up = offset*(dv*m11 - du*m21)/det
    -- Cross-check inside the viewport, including for clicks on its boundary.
    local cu, cv = basis(0.9*right,0.9*up)
    if not cu or math.abs(cu-u-0.9*du)*click.w > 2 or math.abs(cv-v-0.9*dv)*click.h > 2 then
        return nil
    end
    local length = math.sqrt(depth*depth + right*right + up*up)
    local forward=depth*c-up*s
    local dx,dy,dz=(right*a-forward*b)/length,(right*b+forward*a)/length,(depth*s+up*c)/length
    if not finite(dz) or dz >= -0.01 then return nil end
    return {x=x,y=y,z=z, dx=dx,dy=dy,dz=dz}
end

-- Slide the camera to preserve the point under the cursor during a dolly.
-- This reuses the projection basis without issuing a shape test.
function Terrain.zoomOffset(t,click,dx,dy,dz)
    local ray=rayFor(t,click)
    if not ray or ray.dz > -0.28 then return 0,0 end
    return dz*ray.dx/ray.dz-dx,dz*ray.dy/ray.dz-dy
end

-- A level-plane preview only. Both actual clicks still require terrain rays.
function Terrain.ring(t,click,center)
    local r=rayFor(t,click)
    if not r or r.z<=center.z then return end
    local length=(center.z-r.z)/r.dz
    local x,y=r.x+length*r.dx-center.x,r.y+length*r.dy-center.y
    local radius=math.sqrt(x*x+y*y)
    local ring={}
    for i=1,12 do
        local angle=i*math.pi/6
        local u,v=project(t,center.x+math.cos(angle)*radius,center.y+math.sin(angle)*radius,center.z)
        if u and u>=0 and u<=1 and v>=0 and v<=1 then table.insert(ring,{u,v}) end
    end
    return radius,ring
end

-- Share the picker's single handle. A new click marks the background read
-- for discard and is serviced first, without changing the last marked point.
function Terrain.cover(t,ped,request)
    if t.probe or t.queued or t.follow then return false end
    local p=request.ray
    local ok,id=pcall(call,"SHAPETEST::START_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",
        p.x,p.y,p.z,p.ex,p.ey,p.z,-1,ped,4)
    if not ok or not finite(id) or id<=0 then return false end
    p.id,p.age,p.cover=id,0,request
    t.probe=p
    return true
end

local function read3(b)
    return buffer.readf32(b,0), buffer.readf32(b,4), buffer.readf32(b,8)
end

local function validate(t, ray)
    if buffer.readi32(t.hit,0) == 0 then return nil, "No surface" end
    local hit=buffer.tostring(t.entity)
    local vehicle
    if vise.native.handle_valid(hit) then
        if not ray.parked or call("ENTITY::IS_ENTITY_A_VEHICLE","h->b",hit)~=true then return nil,"Entity in the way" end
        vehicle=hit
    end
    local x,y,z = read3(t.position)
    local nx,ny,nz = read3(t.normal)
    if not (finite(x) and finite(y) and finite(z) and finite(nx) and finite(ny) and finite(nz)) then
        return nil, "Invalid surface"
    end
    local normalLength = math.sqrt(nx*nx + ny*ny + nz*nz)
    if normalLength < 0.9 or normalLength > 1.1 then return nil, "Invalid normal" end
    if not vehicle and nz/normalLength < math.cos(math.rad(45)) then return nil, "Surface too steep" end
    -- Confirm this hit belongs to the original click, even after a camera pan.
    local rx,ry,rz = x-ray.x, y-ray.y, z-ray.z
    local along = rx*ray.dx + ry*ray.dy + rz*ray.dz
    local miss2 = (rx-along*ray.dx)^2 + (ry-along*ray.dy)^2 + (rz-along*ray.dz)^2
    if along < 0.25 or along > (ray.range or RANGE)+0.01 or miss2 > 0.1^2 then
        return nil, "Hit outside ray"
    end
    if ray.floor and math.abs(z-ray.floor)>1.2 then return nil,"Wrong floor" end
    -- As in the VISE trainer, retry above deep water if the low query misses.
    for _,refZ in {z+3, math.max(z,0)+40} do
        buffer.fill(t.water,0,255)
        if call("WATER::GET_WATER_HEIGHT_NO_WAVES", "v3,buf->b", x,y,refZ,t.water) then
            local surface = buffer.readf32(t.water,0)
            if not finite(surface) or surface >= z-0.05 then return nil, "Water" end
            break
        end
    end
    return {x=x,y=y,z=z,parked=ray.parked,vehicle=vehicle}, "Marked"
end

function Terrain.new(pitch,retryRay)
    return {
        retryRay=retryRay,
        pitch=pitch, status="RMB mark   Delete clear",
        bx=buffer.create(8), by=buffer.create(8), hit=buffer.create(16),
        position=buffer.create(16), normal=buffer.create(16),
        entity=buffer.create(16), water=buffer.create(16),
    }
end

-- Only one shape test is live. Replacement or cancellation drains that
-- test and discards any Shift-clicks still waiting for it.
function Terrain.clear(t)
    t.follow,t.rejected=nil,nil
    t.queued, t.point, t.u, t.v = nil, nil, nil, nil
    if t.probe then t.probe.discard = true end
    t.status = "RMB mark   Delete clear"
end

local function poll(t, dt, s)
    local p = t.probe
    p.age += dt
    buffer.fill(t.entity,0,0)
    buffer.fill(t.hit,0,0)
    buffer.fill(t.position,0,255)
    buffer.fill(t.normal,0,0)
    local status = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32",
        p.id,t.hit,t.position,t.normal,t.entity,false)
    if status == 1 and p.age < TIMEOUT then return end
    t.probe = nil
    if p.discard then return end
    if p.cover then
        if status==2 and p.age<TIMEOUT then
            if buffer.readi32(t.hit,0)==0 then p.cover.result="open"
            elseif buffer.tostring(t.entity)==string.rep("\0",16) then
                local x,y,z=read3(t.position)
                local nx,ny,nz=read3(t.normal)
                local dx,dy=p.ex-p.x,p.ey-p.y
                local k=((x-p.x)*dx+(y-p.y)*dy)/(dx*dx+dy*dy)
                local miss=(x-p.x-k*dx)^2+(y-p.y-k*dy)^2
                local d=(x-p.x)^2+(y-p.y)^2
                local length=nx*nx+ny*ny+nz*nz
                if length>0.9 and length<1.1 and math.abs(nz)<0.5 and math.abs(z-p.z)<0.15
                    and k>=0 and k<=1 and miss<=0.1^2 and d>=0.5^2 and d<=9 then p.cover.result="wall" end
            end
        end
        return
    end
    if p.age >= TIMEOUT or status ~= 2 then
        t.status = if p.age >= TIMEOUT then "Probe timeout" else "Probe expired"
        return
    end
    t.point,t.status = validate(t,p)
    if not t.point and t.status=="No surface" and t.retryRay and t.retryRay(s,p) then
        t.queued,t.status=p,"Loading destination"
        return
    end
    if t.point then
        t.point.started=p.started
        t.point.side,t.point.squad,t.point.add,t.point.recipe=p.side,p.squad,p.add,p.recipe
        t.point.attackMove,t.point.hijack=p.attackMove,p.hijack
        t.point.patrol,t.point.append,t.point.seek=p.patrol,p.append,p.seek
        t.point.refs,t.point.yaw,t.point.areaAim=p.refs,p.yaw,p.areaAim
        vise.log(string.format("[RTS Terrain] destination %.3f %.3f %.3f",t.point.x,t.point.y,t.point.z))
    end
end

local function capture(t,click)
    -- Group placement already chose the floor. Each slot still needs
    -- its own short vertical check at the original world coordinates.
    local slot,ray=click.groupSlot,nil
    if slot and click.side and finite(slot.x) and finite(slot.y) and finite(slot.z) then
        ray={x=slot.x,y=slot.y,z=slot.z+1.65,dx=0,dy=0,dz=-1,range=3.0,floor=slot.z}
    elseif not slot then
        ray=rayFor(t,click)
    end
    if not ray then return end
    ray.side,ray.squad,ray.add,ray.recipe=click.side,click.squad,click.add,click.recipe
    ray.hijack=click.explicit=="HIJACK"
    ray.parked=ray.hijack or click.explicit=="PARKED CAR"
    ray.attackMove=click.explicit=="ATTACK MOVE"
    ray.patrol=click.explicit=="PATROL"
    ray.seek=click.explicit=="SEEK"
    ray.areaAim=click.areaAim
    if click.squad and #click.squad>0 then
        ray.refs,ray.yaw=Orders.capture(click.squad),t.yaw
        ray.append=click.add==true and not (ray.parked or ray.patrol or ray.seek or ray.areaAim)
    end
    return ray
end

local function update(t, ped, click, dt, s)
    local waiting=s and s.awaitGround
    if click then
        local ray=capture(t,click)
        local current=waiting or t.queued or (t.probe and not t.probe.discard and t.probe) or (t.follow and t.follow[1])
        if click.add and click.squad and #click.squad>0 and current and current.refs
            and not current.parked and (not ray or ray.append) then
            -- Freeze the new ray now, before a camera pan can change it.
            if not ray then t.rejected="Projection unavailable"
            elseif t.follow and #t.follow>=Orders.limit-1 then t.rejected="Route full"
            else
                t.follow=t.follow or {}
                table.insert(t.follow,ray)
            end
        else
            Terrain.clear(t)
            t.queued=ray
            t.status=if ray then "Checking surface" else "Projection unavailable"
        end
    end
    if not waiting and not t.probe and not t.queued and t.follow then
        t.queued=table.remove(t.follow,1)
        if #t.follow==0 then t.follow=nil end
        t.point,t.u,t.v,t.status=nil,nil,nil,"Checking surface"
    end
    if t.probe then poll(t,dt,s) end
    if not t.probe and t.queued then
        local r = t.queued
        if r.retryAt and s and s.age<r.retryAt then return end
        t.queued = nil
        local distance=r.range or RANGE
        local id = call("SHAPETEST::START_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
            r.x+0.25*r.dx, r.y+0.25*r.dy, r.z+0.25*r.dz,
            r.x+distance*r.dx, r.y+distance*r.dy, r.z+distance*r.dz, -1,ped,4)
        if not finite(id) or id == 0 or id == -1 then
            t.status = "Probe refused"
        else
            r.id, r.age = id, 0
            t.probe = r
        end
    end
end

function Terrain.tick(t, ped, click, dt, s)
    if not click and not t.probe and not t.queued and not t.follow then return end
    local prior=t.point
    local ok, err = pcall(update,t,ped,click,dt,s)
    if not ok then
        Terrain.clear(t)
        t.probe = nil
        t.status = "Terrain unavailable - see log"
        vise.log("[RTS Terrain] " .. tostring(err))
    end
    if t.point~=prior then return t.point end
end

-- For a moving camera, project the whole roster from the same calibrated
-- plane. Verify two points at different depths to catch rendered-camera
-- lag, non-linear projection and FOV changes. Never use this for picking.
function Terrain.batch(t,w,h)
    local x,y,z,c,s,a,b,depth,offset,u,v,m11,m12,m21,m22,det=projectionPlane(t)
    if not x then return end
    local factor=depth/offset
    local function marker(p)
        local dx,dy,dz=p.x-x,p.y-y,p.z+0.8-z
        local forward=dy*a-dx*b
        local d=forward*c+dz*s
        if d<0.2 then return end
        local right=(dx*a+dy*b)*factor/d
        local up=(dz*c-forward*s)*factor/d
        local px,py=u+m11*right+m12*up,v+m21*right+m22*up
        if px>=0 and px<=1 and py>=0 and py<=1 then return px,py end
    end
    local function matches(d,du,dv)
        local r=offset*(du*m22-dv*m12)/det*d/depth
        local up=offset*(dv*m11-du*m21)/det*d/depth
        local f=d*c-up*s
        local px,py=project(t,x+r*a-f*b,y+r*b+f*a,z+d*s+up*c)
        return px and math.abs(px-u-du)*w<1 and math.abs(py-v-dv)*h<1
    end
    if matches(18,-0.31,0.24) and matches(62,0.27,-0.34) then return marker end
end

function Terrain.unit(t,p)
    return project(t,p.x,p.y,p.z+0.8)
end

-- Reproject only after the camera has been moved. If a point temporarily
-- leaves the viewport, keep its world coordinates for the return pan.
function Terrain.reproject(t)
    local pt = t.point
    if not pt then return end
    local ok,u,v = pcall(project,t,pt.x,pt.y,pt.z)
    local visible = ok and u and u >= 0 and u <= 1 and v >= 0 and v <= 1
    if visible then t.u,t.v = u,v else t.u,t.v = nil,nil end
    local label = if visible then "XYZ" elseif ok then "Offscreen" else "Projection failed"
    if pt.label ~= label then
        pt.label = label
        t.status = string.format("%s  %.1f  %.1f  %.1f", label,pt.x,pt.y,pt.z)
    end
end

return Terrain
