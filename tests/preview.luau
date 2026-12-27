do
    local P=require("rts_preview")
    local slots={{-2.25,0},{0,0},{2.25,0},{-1.125,-2.25},{1.125,-2.25}}
    for i,slot in slots do
        for tries,extra in {0,2.25,-2.25,4.5,-4.5,6.75,-6.75} do
            local x,y=P.offset(0,i,tries-1)
            assert(x==slot[1] and y==slot[2]+extra)
            local a,b=P.offset(math.pi/2,i,tries-1)
            assert(math.abs(a+y)<1e-6 and math.abs(b-x)<1e-6)
        end
    end
    local savedCamera,savedW,savedH=camera,w,h
    local oldPitch,oldYaw,oldFov=world.pitch,world.yaw,world.fov
    local oldOffset,oldHorizontal=world.offset,world.horizontal
    local starts,polls=world.starts,world.polls
    local s={u=0.56,v=0.46,height=34}
    local t=Terrain.new(math.rad(-72))
    local tint={0.3,0.5,0.9}
    local function draw()
        local marks={}
        local before=calls
        local function icon(key,x,y,size,c)
            assert(c==tint and size>0 and x>0 and x<w and y>0 and y<h)
            table.insert(marks,{key=key,x=x,y=y})
        end
        P.draw({w=w,h=h,icon=icon},s,tint)
        assert(calls==before and #marks<=12)
        return marks
    end
    for _,viewport in {{1920,1080,50,false},{2560,1440,63,true}} do
        w,h=viewport[1],viewport[2]
        world.fov,world.horizontal,world.offset=viewport[3],viewport[4],0.012
        s.viewportWidth,s.viewportHeight=w,h
        for k,angle in {0,1.35,math.pi} do
            s.height,s.yaw,s.pitch=({34,16,57})[k],angle,math.rad(-72+10*k)
            world.pitch,world.yaw,t.pitch,t.yaw=s.pitch,angle,s.pitch,angle
            local c,d=math.cos(s.pitch),math.sin(s.pitch)
            local a,b=math.cos(angle),math.sin(angle)
            camera={x=32,y=57,z=s.height*d/math.sin(math.rad(-72))}
            local before=calls
            P.tick(s,t,1/60,5,false)
            assert(calls-before==(if k==1 then 4 else 0),"preview calibration budget")
            local marks=draw()
            assert(#marks==10)
            -- Intersect a known synthetic lens with z=0, then compare each
            -- projected slot with a separate mock-engine projection.
            local half=math.tan(math.rad(world.fov/2))*(if world.horizontal then h/w else 1)
            local right,up=2*half*(s.u-0.5-world.offset)*w/h,2*half*(0.5-s.v)
            local depth=-camera.z/(d+c*up)
            local x=camera.x+depth*(a*right-b*(c-d*up))
            local y=camera.y+depth*(b*right+a*(c-d*up))
            for i,slot in slots do
                local u,v=Terrain.unit(t,{x=x+a*slot[1]-b*slot[2],y=y+b*slot[1]+a*slot[2],z=0})
                local mark=marks[2*i-1]
                assert(mark.key=="ring" and marks[2*i].key=="person")
                assert(math.abs(u*w-mark.x)<0.1 and math.abs(v*h-mark.y)<0.1,"group preview drifted")
            end
        end
    end
    local before=calls
    P.tick(s,t,1/60,3,false)
    assert(#draw()==6)
    P.tick(s,t,1/60,1,false)
    local one=draw()
    assert(#one==2 and one[2].key=="person" and one[1].x==s.u*w and one[1].y==s.v*h)
    P.tick(s,t,1/60,1,true)
    assert(draw()[2].key=="transport")
    s.regions={{0.55,0.4,0.8,0.6,0}}
    assert(#draw()==0)
    s.regions=nil
    s.u+=0.1
    assert(#draw()==0)
    P.tick(s,t,1/60,0)
    assert(not s.preview and #draw()==0)
    P.tick(nil,t,1/60,0)
    assert(calls==before and world.starts==starts and world.polls==polls)
    -- Screen readback can be unavailable for the first frame after a jump.
    -- Never leave old slots on screen or hammer the failed projection.
    local blind=world.blind
    world.blind,s.previewLens=true,nil
    P.tick(s,t,1/60,3,false)
    assert(not s.preview and calls>before)
    before=calls
    for _=1,10 do P.tick(s,t,1/60,3,false) end
    assert(calls==before and not s.preview)
    world.blind=blind
    P.tick(s,t,0.1,3,false)
    assert(#draw()==6)
    s.mapWarning="LOADING TERRAIN"
    P.tick(s,t,1/60,3,false)
    assert(not s.preview)
    assert(not t.point and not t.probe and not t.queued)
    camera,w,h=savedCamera,savedW,savedH
    world.pitch,world.yaw,world.fov=oldPitch,oldYaw,oldFov
    world.offset,world.horizontal=oldOffset,oldHorizontal
    print("PASS exact spawn slots, approximate ground preview, calibrated rotation, UI suppression and no extra LOS")
end
