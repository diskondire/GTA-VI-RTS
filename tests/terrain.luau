-- Integration checks exercise the actual mouse script and HUD callbacks.
w,h=1920,1080
world.z=5
tap(F2) active()
local function marked()
    assert(world.marker and rows[8]:find("XYZ"), rows[8])
end
local function rejected(reason)
    assert(not world.marker and rows[8]:find(reason,1,true),rows[8].." expected "..reason)
end
tap(2)
marked()
assert(math.abs(world.marker.x-w/2)<1 and math.abs(world.marker.y-h/2)<1)
local starts=world.starts
fault="GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD"
frame() rejected("Projection failed")
fault="" frame() marked()
keys[0x44]=true frame(0.1)
marked()
assert(camera.z==39 and rows[1]:find("34m"), "viewport height overwrote camera altitude")
assert(world.marker.x < w/2-1, "marker lagged the first pan frame")
for i=1,61 do frame(0.1) end -- precision pan at 34 m takes longer to cross 50 m
assert(camera.x>60 and fake.focus, "camera did not cross the former pan boundary")
keys[0x44]=false
rejected("Offscreen")
tap(HOME) marked()
assert(world.starts==starts,"panning retraced the click")
axes[U]={1,0} frame(0.1) axes[U]=nil
local pointerX=cx
keys[2]=true renderOnly() keys[2]=false renderOnly()
assert(world.starts==starts)
keys[0x21]=true frame(0.1) keys[0x21]=false frame()
marked()
assert(world.starts==starts+1 and world.marker.x>pointerX+1, "zoom changed the stored ray")
tap(0x2E) rejected("RMB")
tap(HOME)
print("PASS terrain marker follows pan, zoom and offscreen return, HUD-only click, Delete")

-- Compare with a closed-form camera / plane intersection. No calls to the
-- production projector contribute to the expected XYZ.
local function expected(u,v)
    local pitch=world.pitch
    local c,s=math.cos(pitch),math.sin(pitch)
    local half=math.tan(math.rad(world.fov/2))*(if world.horizontal then h/w else 1)
    local right,up=(u-0.5-world.offset)*2*half*w/h,(0.5-v)*2*half
    local a,b=math.cos(world.yaw),math.sin(world.yaw)
    local dx,dy=a*right-b*(c-s*up),b*right+a*(c-s*up)
    local depth=(world.z + world.slope*camera.x-camera.z)/(s+c*up-world.slope*dx)
    local x=camera.x+dx*depth
    return x,camera.y+dy*depth,world.z+world.slope*x
end
local saved=camera
local count,maxMetres,maxPixels=0,0,0
local worstMarker=0
local t=Terrain.new(world.pitch)
world.floatInputs=true
for _,size in {{1280,960},{1920,1080},{3440,1440},{5120,1440}} do
    w,h=size[1],size[2]
    for _,fov in {35,50,65} do
        world.fov=fov
        for _,horizontal in {true,false} do
            world.horizontal=horizontal
            world.offset=if horizontal then 0.015 else -0.01
            for _,height in {16,34,60} do
                camera={x=1890.25,y=-3240.5,z=height+12}
                for _,slope in {-0.12,0,0.12} do
                    world.slope=slope
                    local batch=assert(Terrain.batch(t,w,h),"no frame projection")
                    world.z=12-slope*camera.x
                    for _,u in {0.09,0.3,0.5,0.78,0.91} do
                        for _,v in {0.12,0.5,0.88} do
                            local x,y,z=expected(u,v)
                            local p={x=x,y=y,z=z-0.8}
                            local mu,mv=Terrain.unit(t,p)
                            local before=calls
                            local bu,bv=batch(p)
                            assert(calls==before,"unexpected per-marker native call")
                            worstMarker=math.max(worstMarker,math.sqrt(((mu-bu)*w)^2+((mv-bv)*h)^2))
                            Terrain.tick(t,player,{u=u,v=v,w=w,h=h},1/60)
                            assert(not t.point and t.probe, t.status)
                            Terrain.tick(t,player,nil,1/60)
                            Terrain.reproject(t)
                            local pt=t.point
                            assert(pt and t.u and t.v,t.status)
                            maxMetres=math.max(maxMetres, math.sqrt((pt.x-x)^2+(pt.y-y)^2+(pt.z-z)^2))
                            maxPixels=math.max(maxPixels, math.sqrt(((t.u-u)*w)^2+((t.v-v)*h)^2))
                            count+=1
                        end
                    end
                end
            end
        end
    end
end
assert(count==3240 and maxMetres<0.03 and maxPixels<1, tostring(maxMetres).."m "..maxPixels.."px")
print(string.format("PASS %d synthetic terrain picks, maximum error %.5f m / %.4f px",count,maxMetres,maxPixels))
assert(worstMarker<1.5,worstMarker)
world.warp=true assert(not Terrain.batch(t,w,h)) world.warp=false
world.blind=true assert(not Terrain.batch(t,w,h)) world.blind=false
print(string.format("PASS %d calibrated unit projections, maximum %.4f px, distortion fallback",count,worstMarker))

do
    local oldPitch=world.pitch
    local comparisons=0
    local worst=0
    w,h=2560,1440
    world.horizontal=false world.fov=50 world.offset=0
    for _,degrees in {-88,-72,-45,-20} do
        world.pitch=math.rad(degrees)
        for yaw=0,345,15 do
            world.yaw=math.rad(yaw)
            camera={x=-9064.2,y=9764.03,z=26}
            t.pitch,t.yaw=world.pitch,world.yaw
            local before=calls
            local batch=assert(Terrain.batch(t,w,h))
            assert(calls-before==6,"batch cost changed")
            local s,c=math.sin(t.pitch),math.cos(t.pitch)
            local a,b=math.cos(t.yaw),math.sin(t.yaw)
            for i=1,80 do
                local d=10+i/2
                local dx=(i%10-4.5)*d*0.157
                local up=(math.floor((i-1)/10)-3.5)*d*0.117
                local f=d*c-up*s
                local p={x=camera.x-f*b+dx*a,y=camera.y+f*a+dx*b,z=camera.z+d*s+up*c-0.8}
                local x,y=Terrain.unit(t,p)
                local u,v=batch(p)
                assert(x and u)
                worst=math.max(worst,math.sqrt(((u-x)*w)^2+((v-y)*h)^2))
                comparisons+=1
            end
        end
    end
    assert(worst<2,worst)
    world.pitch,world.yaw=oldPitch,0
    t.pitch,t.yaw=oldPitch,0
    print(string.format("PASS %d rotating 80-unit marker checks, maximum %.4f px, 6 bridge calls per frame",comparisons,worst))
end
camera=saved
w,h=1920,1080
world.z,world.slope,world.fov,world.offset,world.horizontal,world.floatInputs=5,0,50,0,false,false

do
    local function hold(key,n)
        keys[key]=true
        for _=1,n do frame(0.1) end
        keys[key]=false
    end
    local function checkRay(x,y,z)
        local p=world.result
        assert((p.x-x)^2+(p.y-y)^2+(p.z-z)^2<0.03^2,"rotated ray missed expected ground")
    end
    local function checkScreen(x,y)
        marked()
        assert((world.marker.x-x)^2+(world.marker.y-y)^2<1,"rotated marker missed displayed cursor")
    end
    local function pick()
        local x,y,z=expected(cx/w,cy/h)
        tap(2)
        checkRay(x,y,z)
        checkScreen(cx,cy)
    end
    local function centered()
        local x,y,z=expected(0.5,0.5)
        assert((x-10)^2+(y-20)^2+(z-5)^2<0.01^2,"orbit or zoom shifted the aim point")
    end
    local function turn(dx)
        keys[4]=true
        motion({dx=dx,dy=0})
        frame(0.1)
        keys[4]=false
        frame(0.1)
    end
    turn(-449)
    assert(math.sin(world.yaw)>0.98,"middle drag should face west")
    centered()
    local function panCheck(key,x,y)
        local ox,oy=camera.x,camera.y
        hold(key,1)
        local dx,dy=camera.x-ox,camera.y-oy
        assert(dx*x+dy*y>0 and math.abs(dx*y-dy*x)<0.001,"pan lost the displayed heading")
    end
    local a,b=math.cos(world.yaw),math.sin(world.yaw)
    panCheck(0x57,-b,a) -- W
    panCheck(0x53,b,-a) -- S
    panCheck(0x44,a,b) -- D
    panCheck(0x41,-a,-b) -- A
    centered()
    turn(180)
    assert(math.cos(world.yaw)>0.25 and math.sin(world.yaw)>0.25,"opposite drag should reverse yaw")
    hold(0x46,3) -- F
    assert(world.pitch>math.rad(-72) and world.pitch<0,"F should tilt toward the horizon")
    centered()
    axes[U]={0.84,-0.53} frame(0.1) axes[U]=nil
    assert(cx>w/2+40 and cy<h/2-30)
    world.slope,world.z=0.08,4.2 -- plane passes through the orbit centre
    pick()
    local px,py,pz=expected(cx/w,cy/h)
    local initialPitch=world.pitch
    world.delay=2
    keys[2]=true renderOnly() keys[2]=false renderOnly()
    keys[4],keys[0x52]=true,true -- turn on the same tick that submits the ray
    motion({dx=-45,dy=0})
    frame(0.1)
    keys[4],keys[0x52]=false,false
    assert(world.pitch<initialPitch,"R should tilt toward overhead")
    checkRay(px,py,pz)
    for _=1,3 do frame() end
    marked()
    local mx,my,mz=expected(world.marker.x/w,world.marker.y/h)
    assert((mx-px)^2+(my-py)^2+(mz-pz)^2<0.03^2,"delayed pick drifted during orbit")
    world.delay=0
    pick()
    world.slope,world.z=0,5
    tap(HOME)
    assert(world.yaw==0 and world.pitch==math.rad(-72) and camera.z==39 and cx==w/2 and cy==h/2)
    centered()
    print("PASS diagnostic middle-drag orbit, R/F tilt, camera-relative WASD, sloped off-centre picks and delayed reprojection")

    hold(0x21,20)
    assert(camera.z==21,"Page Up should stop 16 m above origin")
    local eyeX,eyeY=camera.x,camera.y
    motion({dx=0,dy=0,wheel=-1080})
    for _=1,5 do frame(0.1) end
    local closeZ=camera.z
    assert(closeZ>5 and closeZ<21,"wheel should move closer than Page Up")
    assert(math.abs(camera.x-eyeX)+math.abs(camera.y-eyeY)<0.001)
    local tx,ty=expected(0.5,0.5)
    turn(135)
    local rx,ry=expected(0.5,0.5)
    assert(math.abs(tx-rx)+math.abs(ty-ry)<0.001,"orbit shifted the new aim point")
    eyeX,eyeY=camera.x,camera.y
    axes[U]={-0.6,0.75} frame(0.1) axes[U]=nil
    assert(cx<w/2-40 and cy>h/2+30)
    pick()
    motion({dx=w/2-cx,dy=h/2-cy,wheel=360})
    for _=1,5 do frame(0.1) end
    assert(camera.z>closeZ,"reverse wheel should increase camera distance")
    assert(math.abs(camera.x-eyeX)+math.abs(camera.y-eyeY)<0.001,"wheel shifted the rotated eye")
    pick()
    tap(HOME) tap(0x2E)
    assert(world.yaw==0 and world.pitch==math.rad(-72) and camera.z==39)
    centered()
    print("PASS Page Up floor, wheel close zoom, rotated near-ground picks and Home recovery")
end

world.delay=5
starts=world.starts
tap(2) rejected("Checking")
keys[0x44]=true frame(0.1) keys[0x44]=false
for i=1,5 do frame() end
marked()
assert(world.marker.x<w/2-1 and world.starts==starts+1)
tap(HOME)
starts=world.starts
world.delay=8
tap(2)
axes[U]={1,0} frame(0.1) axes[U]=nil
tap(2)
axes[U]={1,0} frame(0.1) axes[U]=nil
local expectedX=cx
world.delay=0
tap(2)
for i=1,2 do frame() assert(not world.marker) end
frame() marked()
assert(math.abs(world.marker.x-expectedX)<1 and world.starts==starts+2)
world.delay=3 tap(2) tap(0x2E)
for i=1,5 do frame() rejected("RMB") end
world.delay=0 tap(HOME)
print("PASS delayed hit keeps click-time ray, latest of three clicks wins, clear drains old result")

for _,case in {
    {"refuse",true,"refused"},{"expired",true,"expired"},{"miss",true,"No surface"},
    {"blind",true,"Projection unavailable"},{"badCamera",true,"Projection unavailable"},
    {"flat",true,"Projection unavailable"},{"entity",true,"Entity in the way"},
    {"wall",true,"too steep"},{"slope",1.5,"too steep"},
    {"water",5,"Water"},{"water",17,"Water"},{"skipNormal",true,"Invalid normal"},
    {"skipPosition",true,"Invalid surface"},{"errorX",0/0,"Invalid surface"},
    {"errorX",0.5,"outside ray"},
} do
    tap(2) marked()
    world[case[1]]=case[2]
    tap(2) rejected(case[3])
    world[case[1]]=if case[1]=="slope" then 0 else nil
end
world.water=3 tap(2) marked() world.water=nil
axes[U]={1,0} frame(0.1) axes[U]=nil
world.warp=true tap(2) rejected("Projection unavailable") world.warp=nil
tap(HOME)
print("PASS refused, expired, missing, distorted, steep, entity, water, stale and invalid surface data")

for _,native in {"CAMERA::GET_FINAL_RENDERED_CAM_COORD","GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD",
    "SHAPETEST::START_SHAPE_TEST_LOS_PROBE","SHAPETEST::GET_SHAPE_TEST_RESULT","WATER::GET_WATER_HEIGHT_NO_WAVES"} do
    fault=native tap(2) rejected("Terrain unavailable") active()
    fault="" tap(2) marked()
end
world.delay=100 tap(2)
for _=1,16 do frame(0.1) end
rejected("timeout")
local polls=world.polls
frame() assert(world.polls==polls)
world.delay=0 tap(2) marked()
print("PASS timeout and native faults leave camera usable and allow another pick")

polls,starts=world.polls,world.starts
world.delay=5 tap(2)
tap(END) stopped()
world.delay=0 tap(F2)
for i=1,8 do frame() rejected("RMB") end
assert(world.polls==polls+6 and world.starts==starts+1,"old probe was abandoned or restarted")
tap(2) marked()
tap(END) stopped()
assert(not unexpected)
print("PASS pending results cannot cross camera sessions")
