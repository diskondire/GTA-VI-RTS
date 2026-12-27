-- Independent synthetic pinhole camera, analytic sloping plane and delayed LOS.
local world = {pitch=math.rad(-72), yaw=0, fov=50, z=0, slope=0, delay=0, starts=0, polls=0}
local terrainNatives = {}
local scalar=buffer.create(4)
local function f32(value)
    buffer.writef32(scalar,0,value)
    return buffer.readf32(scalar,0)
end
local function signature(actual, expected)
    if actual ~= expected then unexpected=true error("wrong signature "..actual) end
end
terrainNatives["CAMERA::GET_FINAL_RENDERED_CAM_COORD"] = function(sig)
    signature(sig,"->v3")
    return camera.x,camera.y,if world.badCamera then 0/0 else camera.z
end
terrainNatives["GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD"] = function(sig,x,y,z,bx,by)
    signature(sig,"v3,buf,buf->b")
    if world.blind then return false end
    if world.floatInputs then
        x,y,z=f32(x),f32(y),f32(z)
    end
    local c,s = math.cos(world.pitch), math.sin(world.pitch)
    local dx,dy,dz = x-camera.x,y-camera.y,z-camera.z
    -- Undo camera yaw in the horizontal plane before the pitch transform.
    local a,b = math.cos(world.yaw),math.sin(world.yaw)
    dx,dy = a*dx+b*dy,a*dy-b*dx
    local depth = dy*c+dz*s
    if depth<=0 then return false end
    local half = depth*math.tan(math.rad(world.fov/2))
    if world.horizontal then half*=h/w end
    local u = 0.5 + (world.offset or 0) + dx*h/(2*w*half)
    local v = 0.5 - (dz*c-dy*s)/(2*half)
    if world.flat then u,v=0.5,0.5 end
    if world.warp then u += dx*dx*0.001 end
    if u<0 or v<0 or u>1 or v>1 then return false end
    buffer.writef32(bx,0,u) buffer.writef32(by,0,v)
    return true
end
terrainNatives["SHAPETEST::START_SHAPE_TEST_LOS_PROBE"] = function(sig,x,y,z,ex,ey,ez,flags,ped,opts)
    signature(sig,"v3,v3,i32,h,i32->i32")
    if flags~=-1 or ped~=player or opts~=4 then unexpected=true end
    if world.refuse then return 0 end
    world.starts+=1
    local dx,dy,dz=ex-x,ey-y,ez-z
    local k=(world.z+world.slope*x-z)/(dz-world.slope*dx)
    world.result={x=x+k*dx,y=y+k*dy,z=z+k*dz,miss=k<0 or k>1,delay=world.delay}
    return world.starts
end
local function write3(b,x,y,z)
    buffer.writef32(b,0,x) buffer.writef32(b,4,y) buffer.writef32(b,8,z)
end
terrainNatives["SHAPETEST::GET_SHAPE_TEST_RESULT"] = function(sig,id,hit,xyz,normal,entity,last)
    signature(sig,"i32,buf,buf,buf,buf,b->u32")
    if id~=world.starts or last~=false then unexpected=true end
    world.polls+=1
    local p=world.result
    if p.delay>0 then p.delay-=1 return 1 end
    if world.expired then return 0 end
    if world.miss or p.miss then return 2 end
    buffer.writei32(hit,0,1)
    if not world.skipPosition then write3(xyz,p.x+(world.errorX or 0),p.y,p.z) end
    local scale=1/math.sqrt(1+world.slope^2)
    if world.wall then write3(normal,1,0,0)
    elseif not world.skipNormal then write3(normal,-world.slope*scale,0,scale) end
    if world.entity then buffer.writei32(entity,0,42) end
    return 2
end
terrainNatives["WATER::GET_WATER_HEIGHT_NO_WAVES"] = function(sig,x,y,z,out)
    signature(sig,"v3,buf->b")
    if world.water and z>=world.water then buffer.writef32(out,0,world.water) return true end
    return false
end
