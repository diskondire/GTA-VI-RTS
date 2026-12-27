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
for i=1,25 do frame(0.1) end
assert(camera.x==55, "camera did not reach pan boundary")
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
    local depth=(world.z + world.slope*camera.x-camera.z)/(s+c*up-world.slope*right)
    local x=camera.x+right*depth
    return x,camera.y+(c-s*up)*depth,world.z+world.slope*x
end
local saved=camera
local count,maxMetres,maxPixels=0,0,0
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
                    world.z=12-slope*camera.x
                    for _,u in {0.09,0.3,0.5,0.78,0.91} do
                        for _,v in {0.12,0.5,0.88} do
                            local x,y,z=expected(u,v)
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
camera=saved
w,h=1920,1080
world.z,world.slope,world.fov,world.offset,world.horizontal,world.floatInputs=5,0,50,0,false,false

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
