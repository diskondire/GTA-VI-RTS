-- Drive the actual presented hit map rather than a second set of layout
-- coordinates. One test-only observer reads the same state passed to draw.
do
    keys[0x42]=nil
    local Hud=modules.rts_hud
    local draw=Hud.draw
    local session,r,t
    Hud.draw=function(ui,s,field,terrain,...)
        session,r,t=s,field,terrain
        draw(ui,s,field,terrain,...)
    end
    local function frames(n)
        for _=1,n do frame(0.1) end
    end
    local function has(label)
        if table.find(rows,label) then return true end
        local i=table.find({"MENU","UNITS","MAP","TEAMS"},label)
        local key=if i then "p_nav"..i.."_" else "p_tab"..label.."_"
        for _,item in rows do if item:sub(1,#key)==key then return true end end
        return false
    end
    local function available(id)
        for _,a in session.regions do if a[5]==id then return true end end
        return false
    end
    local function region(id,last)
        local match
        for _,a in session.regions do
            if a[5]==id then
                match=a
                if not last then break end
            end
        end
        return assert(match,"missing control "..tostring(id).." / "..table.concat(rows," | "))
    end
    local function move(u,v)
        motion({dx=(u-session.u)*session.aspect*1080,dy=(v-session.v)*1080})
        frame()
        assert(math.abs(session.displayU-u)<0.0001 and math.abs(session.displayV-v)<0.0001)
    end
    local function at(id,last)
        local a=region(id,last)
        move((a[1]+a[3])*0.5,(a[2]+a[4])*0.5)
        assert(Hud.hit(session,session.displayU,session.displayV)==id,"blocked "..tostring(id))
    end
    local function use(id,last) at(id,last) tap(1) end
    local function choose(index,role)
        local c=session.catalog
        local tab=if index==2 or index==3 or index>10 then 2 elseif index>=5 then 3 else 1
        if c.tab~=tab then use("tab"..tab) end
        if tab==1 and c.vehicles~=(index==4) then use(if index==4 then "vehicles" else "personnel") end
        local row=1
        if tab~=3 then
            local items=modules.rts_catalogue.rows(c,session.kits[c.side])
            for i,item in items do
                if item.index==index and (not role or item.role==role) then row=i break end
            end
        end
        if tab==3 then use("module1") use("configure") end
        local page=modules.rts_catalogue.pageSize
        if tab~=3 and (row>c.offset+page or row<=c.offset) then
            at("catalogScroll")
            local steps=math.ceil((row-c.offset-page)/2)
            if row<=c.offset then steps=math.floor((row-c.offset-1)/2) end
            motion({dx=0,dy=0,wheel=-120*steps}) frames(3)
        end
        use(if role and role>1 then "role"..role else "pick"..index)
        assert(c.index==index and (not role or role==c.role))
        if tab==2 then assert(session.spawn and session.placeIndex==index)
        else
            assert(not session.spawn)
            if tab==1 then use("placeChoice") end
        end
    end
    local function click(u,v,right) move(u,v) tap(if right then 2 else 1) end
    local function reset()
        tap(8) frames(12)
        assert(not next(fake.actors) and not next(fake.requests) and not r.cleaning,r.status)
    end
    local function both(key)
        keys[16]=true tap(key) keys[16]=nil frame()
    end
    local function noClock()
        for _,label in rows do assert(not label:find("%d%d:%d%d"),"unexpected clock") end
    end

    for _,engine in {false,true} do
        overlay=engine
        for _,size in {{1280,720},{1920,1080},{2560,1440},{3440,1440}} do
            w,h=size[1],size[2]
            tap(F2) frames(2)
            assert(has("MENU") and has("MAP") and has("TEAMS") and not has("BATTLES") and not has("LOCATIONS") and has("UNITS") and not has("COMMAND") and not has("PLACE"))
            use("menu") assert(has("EXIT RTS")) use("menu") assert(not session.menu and not has("EXIT RTS"))
            assert(not has("SETUP") and not has("LIVE"))
            use("combat") assert(has("COMBAT TUNING"))
            use("tuneLethal") use("tuneUp1") use("tuneSaveA") use("tuneReset")
            assert(session.tuneDraft.bonus==5)
            use("tuneLoadA") assert(session.tuneDraft.bonus==10)
            use("tuneApply") frames(3)
            assert(r.tuning.bonus==10 and not r.tuning.lethal and not r.tuneJob)
            use("tuneLethal")
            use("tuneDown1") assert(r.tuning.bonus==10)
            use("tuneApply") frames(3) use("combat")
            assert(r.tuning.bonus==5 and not session.menu)
            local bounds=session.drawnDrawer
            assert(math.abs((bounds[3]-bounds[1])*w/h*416/0.396-310)<0.001)
            assert(not Hud.hit(session,0.5,0.5))
            for _,a in session.regions do
                assert(a[1]>=0 and a[2]>=0 and a[3]<=1 and a[4]<=1 and a[1]<a[3] and a[2]<a[4])
            end
            noClock()
            tap(M) assert(not session.map and not blocked.INPUT_MAP)
            tap(0x54) assert(session.map and has("TACTICAL MAP"))
            tap(M) assert(session.map and not blocked.INPUT_MAP)
            assert(overlay or has("survey"))
            for _,a in session.regions do assert(a[1]>=0 and a[2]>=0 and a[3]<=1 and a[4]<=1) end
            tap(27) assert(not session.map and not session.spawn)
            use("units") assert(not session.drawnDrawer and not has("Search units"))
            use("units") assert(session.drawnDrawer)
            use("side2") choose(4)
            assert(session.spawn==4 and has("CANCEL") and not has("PLACE UNIT") and not has("PLACE GROUP"))
            use(3,true) assert(not session.spawn)
            use("menu") use(16) assert(has("CONTROLS"))
            keys[0x35]=true frames(2) tap(0x48) frames(2)
            assert(not session.layout and not session.help,"closing Controls must keep a held preset captured")
            keys[0x35]=nil frame()
            tap(END) stopped()
        end
    end
    print("PASS real editor layout, modes and help on both backends at 720p, 1080p, 1440p and ultrawide")
    overlay=false w,h=1920,1080
    tap(F2) frames(2)
    local c=session.catalog
    assert(has("CATALOGUE") and has("PERSONNEL") and has("VEHICLES"))
    use("collection2")
    assert(has("Police") and has("SWAT") and not available("pick1") and available("role2") and not session.spawn)
    use("tab2") assert(has("SWAT raid (5)") and not has("Mixed gang (5)"))
    do
        local C=modules.rts_catalogue
        local blue,red=session.kits[1],session.kits[2]
        blue.gun,blue.armor=3,45
        choose(3)
        use("side2")
        assert(session.commandSide==2 and c.side==2 and session.spawn==2 and session.placeIndex==3 and c.role==2)
        local draft=C.draft(c,red)
        assert(draft.count==5 and draft.members[1].role==2 and draft.members[1].gun==3 and draft.members[1].armor==45)
        assert(red.gun==1 and not red.armor and red.role==1)
        tap(0xBC)
        assert(c.side==1 and session.spawn==1 and session.placeIndex==3)
        use("collection3")
        assert(not session.spawn and c.role==4 and c.index==3)
        choose(2)
        use("collection2")
        assert(not session.spawn and c.index==3 and c.role==2)
        choose(27)
        local offset=c.offset
        assert(offset>0)
        tap(0x32)
        assert(c.tab==2 and c.collection==2 and c.side==2 and c.offset==offset and session.spawn==2 and session.placeIndex==27)
        tap(0x31)
        assert(c.tab==2 and c.side==1 and session.spawn==1 and session.placeIndex==27)
        use("side2")
        assert(c.offset==offset and session.spawn==2 and session.placeIndex==27)
        use("side1")
        use("collection3")
        assert(c.index==2 and not session.spawn)
        use("collection2")
        assert(c.index==27 and c.offset==offset and not session.spawn)
        blue.gun,blue.armor=1,nil
        print("PASS armed groups retain loadout and placement across teams, separate faction shelves restore safely")
    end
    use("collection3")
    assert(not has("SWAT raid (5)") and has("Mixed gang (5)") and c.side==1)
    use("tab3") assert(has("Quick Battle") and has("Custom Battle") and not has("All factions") and not session.layout)
    use("tab1") use("collection1")
    assert(not session.spawn and c.side==1 and not next(fake.actors))
    do
        local held={0x35,0x31,0xBC,0x2E,0x21,0x22}
        local z=camera.z
        use("teams") use("factions")
        for _,key in held do keys[key]=true end
        frames(3) use("closeEdit",true) frames(5)
        assert(not session.edit and not session.spawn and not session.layout and c.side==1 and camera.z==z)
        for _,key in held do assert(session.keys[key]) keys[key]=nil end
        frames(2)
        use("teams") use("factions") keys[0xBE]=true frames(2) use("apply") frames(2)
        assert(c.side==1 and not session.edit)
        keys[0xBE]=nil frame()
        use("search")
        frames(3)
        local u,v=session.u,session.v
        axes.RY,keys[0x4B]=0.9,true
        frames(3) tap(13) frames(3)
        assert(session.u==u and session.v==v and c.query=="K" and not session.typing)
        axes.RY,keys[0x4B]=nil,nil
        frame() use("clearSearch")
        use("search")
        for _,key in {83,87,65,84} do tap(key) end
        tap(13) use("role3") use("placeChoice") assert(session.spawn and c.query=="SWAT")
        use("kit") use("dropAPPEARANCE") use("model4") use("apply")
        assert(c.role==4 and c.query=="" and session.spawn and region("destination"))
        tap(27) choose(1,1) tap(27)
        print("PASS held editor shortcuts, stick-mapped typing and armed placement after a filtered template change")
    end
    local heldZ,startZ=camera.z,fake.issued
    use("tab3") use("module2") use("configure") use("army1")
    move(0.18,0.31) motion({wheel=-120,dx=0,dy=0}) frames(3)
    tap(0xBE)
    assert(session.popup and c.side==1 and camera.z==heldZ)
    tap(2)
    assert(not session.popup and not t.probe and not t.point)
    use("army1") click(0.16,0.44)
    assert(not session.popup and not t.probe and not t.point and fake.issued==startZ)
    use("closeMenu",true) use("tab1")
    use("search") tap(0xBC) assert(c.query=="" and c.side==1)
    tap(13) tap(0xBE) assert(c.side==2 and not session.spawn)
    tap(0xBC) assert(c.side==1 and not session.spawn)
    print("PASS faction browsing, module isolation, keyboard and popup dismissal consume clicks and wheel")
    at("pick1")
    local old=camera.z
    motion({dx=0,dy=0,wheel=-120}) frames(4)
    assert(c.offset==2 and has("3-8 / 24") and camera.z==old)
    motion({dx=0,dy=0,wheel=360}) frames(4) assert(c.offset==0 and camera.z==old)
    do
        local bar=region("catalogScroll")
        local u=(bar[1]+bar[3])/2
        assert(has("1-6 / 24") and available("role2") and not available("role3"))
        click(u,bar[4]-0.001)
        assert(c.offset==18 and available("role12") and has("19-24 / 24"))
        move(u,bar[4]-0.01) keys[1]=true frames(2)
        move(0.56,bar[2]-0.05) frames(2)
        keys[1]=false frames(4)
        assert(c.offset==0 and camera.z==old and not session.button and not t.probe and not session.spawn)
        use("collection2")
        assert(available("role16") and not available("catalogScroll"))
        use("collection1")
        print("PASS six catalogue cards, thumb drag outside the panel, range, wheel and track jump without camera or world input")
    end
    move(0.5,0.5) motion({dx=0,dy=0,wheel=-120}) frames(5)
    local function scroll(delta)
        motion({dx=0,dy=0,wheel=delta}) frames(5)
    end
    assert(old-camera.z>2.2 and old-camera.z<2.5,"normal wheel step should be about 2.3 m")
    scroll(120)
    assert(math.abs(camera.z-old)<0.001)
    scroll(-30) scroll(-90) scroll(120)
    assert(math.abs(camera.z-old)<0.001,"high-resolution wheel events failed to cancel")
    scroll(1800)
    local farZ=camera.z
    assert(farZ>85)
    scroll(120)
    assert(math.abs(camera.z-farZ-5.6)<0.001,"survey wheel jump")
    scroll(-120) scroll(-1800)
    assert(math.abs(camera.z-old)<0.001,"wheel reversed through the speed limit")
    scroll(-2160) scroll(-2160)
    local nearZ=camera.z
    scroll(-120)
    assert(nearZ-camera.z>0.1 and nearZ-camera.z<0.2,"close zoom missed the fine adjustment")
    scroll(-2160) scroll(-2160)
    assert(math.abs(session.height-0.65)<0.001)
    for _=1,8 do scroll(2160) end
    assert(session.height==240,"survey view no longer reachable")
    tap(HOME)
    print("PASS fine wheel elevation, reversible partial steps, close view, survey cap and full flight range")
    local function travel(n,diagonal,shift)
        local x,y=camera.x,camera.y
        keys[0x44],keys[0x57],keys[0x10]=true,diagonal,shift
        for _=1,n do frame(1/n) end
        keys[0x44],keys[0x57],keys[0x10]=nil,nil,nil
        local ex,ey=camera.x,camera.y
        frames(2)
        assert(camera.x==ex and camera.y==ey,"camera drift on release")
        tap(HOME)
        return math.sqrt((ex-x)^2+(ey-y)^2)
    end
    local normal=travel(10,false,false)
    assert(math.abs(normal-9.588)<0.001,"ordinary WASD should ease into 10.2 m/s")
    assert(math.abs(normal-travel(60,true,false))<0.001,"frame rate or diagonal speed changed")
    assert(math.abs(travel(30,false,true)-97.24)<0.001,"Shift should run at full speed throughout")
    local shiftStart=camera.x
    keys[0x44],keys[0x10]=true,true
    frame(0.1)
    assert(math.abs(camera.x-shiftStart-9.724)<0.001,"Shift took more than one frame to reach top speed")
    local shiftEnd=camera.x
    keys[0x10]=nil frame(0.1)
    assert(math.abs(camera.x-shiftEnd-1.02)<0.001,"releasing Shift did not immediately return to normal")
    keys[0x44]=nil tap(HOME)
    local x=camera.x
    keys[0x44]=true frame(0.1) keys[0x44]=nil frame()
    assert(camera.x-x>0.6 and camera.x-x<0.66,"short tap too fast")
    tap(HOME)
    print("PASS precise WASD taps, immediate stop, diagonal normalization, frame-independent pan and immediate Shift travel")
    fake.loaded,fake.ground=true,28
    keys[0x44]=true frames(54) keys[0x44]=nil frames(6)
    assert(fake.focus and session.surfaceZ>28 and camera.z==old)
    local x0,y0=camera.x,camera.y
    local heading=session.yaw
    tap(0x5A) tap(0x58)
    assert(session.yaw==heading and camera.z==old)
    keys[4]=true motion({dx=260,dy=0}) frame() keys[4]=nil frame()
    assert(session.yaw~=heading)
    keys[0x46]=true frames(16)
    keys[0x46]=nil frames(2)
    assert(session.pitch>0 and math.abs(camera.x-x0)<0.001 and math.abs(camera.y-y0)<0.001 and math.abs(camera.z-old)<0.001)
    fake.ground=74
    local yaw0,pitch0=session.yaw,session.pitch
    local fixedZ=camera.z
    for _,key in {0x45,0x51,0xDB,0xDD} do
        keys[key]=true frames(5) keys[key]=nil frames(5)
        assert(camera.z==fixedZ)
    end
    scroll(-360)
    assert(camera.z<old-5 and math.abs(camera.x-x0)<0.001)
    local lowered=camera.z
    keys[0x57]=true frames(8) keys[0x57]=nil frames(4)
    assert(camera.z==lowered and session.surfaceZ>74)
    local x1,y1=camera.x,camera.y
    scroll(360)
    assert(math.abs(camera.x-x1)<0.001 and math.abs(camera.y-y1)<0.001 and session.yaw==yaw0 and session.pitch==pitch0)
    assert(math.abs(camera.z-old)<0.001)
    tap(HOME) frames(2)
    fake.loaded,fake.ground=nil,nil
    assert(camera.z==old and not fake.focus)
    print("PASS unbound Z/X, mouse rotation about a fixed eye, wheel elevation with Q/E free and no terrain or roof lift")
    local X,Y=camera.x,camera.y
    use("search")
    tap(0x57) tap(0x55) tap(0x20) tap(0x32) tap(8)
    assert(c.query=="WU " and session.typing and not session.spawn and camera.x==X and camera.y==Y)
    assert(has("No matching units") and not r.fighting and not r.cleaning)
    tap(0x4D)
    assert(c.query=="WU M" and not session.map and blocked.INPUT_MAP and blocked.INPUT_FRONTEND_MAP)
    tap(0x54) assert(c.query=="WU MT" and not session.map)
    keys[0x4D]=true frame() assert(blocked.INPUT_MAP and blocked.INPUT_FRONTEND_PAUSE_ALTERNATE)
    tap(13) frames(2) assert(blocked.INPUT_MAP)
    keys[0x4D]=nil frame()
    use("search") tap(8) tap(8) tap(8)
    tap(8) tap(8) tap(8) tap(0x4B) tap(0x31) tap(0x37)
    assert(c.query=="K17" and not has("Groups") and not session.layout)
    keys[0x31]=true frame() tap(13) frames(2)
    assert(not session.spawn and not session.typing)
    keys[0x31]=nil frame() use("clearSearch")
    assert(c.query=="")
    use("search") click(0.45,0.43) assert(not session.typing and not t.point and not next(fake.actors))
    print("PASS search, held-key release, category filtering, panel capture and world elevation")

    do
        assert(not r.trace)
        keys[0x11],keys[0x10],keys[0x42]=true,true,true
        frames(3)
        assert(r.trace and not session.debug and not session.layout)
        keys[0x42]=nil frame()
        tap(0x42)
        assert(not r.trace and not session.debug)
        use("search") tap(0x42)
        assert(c.query=="B" and not r.trace and not session.debug)
        keys[0x11],keys[0x10]=nil,nil
        tap(13) use("clearSearch")
        tap(0x42) assert(session.debug and not r.trace)
        tap(0x42) assert(not session.debug and not r.trace)
        print("PASS combat trace chord is opt-in, edge triggered, captured during typing and independent of B diagnostics")
    end

    -- UI-originated drags (including blocking area zero) must stay captured.
    local start=fake.issued
    local d=session.drawnDrawer
    local edge=d[1]+0.002
    assert(Hud.hit(session,edge,0.80)==0)
    tap(0x31)
    move(edge,0.80) keys[1]=true frame() move(0.36,0.45) keys[1]=false frames(8)
    assert(not t.point and fake.issued==start and session.spawn==1 and not session.dragU)
    at("side2") keys[1]=true frame() move(0.41,0.42) keys[1]=false frames(5)
    assert(c.side==1 and not t.point)
    click(0.49,0.38,true) frames(5)
    assert(not session.spawn and not t.point and not t.probe and fake.issued==start)
    use("side2") choose(1) assert(session.spawn==2) tap(27)
    assert(not session.spawn and not t.point)
    choose(1) use("units")
    assert(not session.drawer and session.spawn==2 and fake.issued==start)
    use("units") assert(session.drawer and session.spawn==2 and c.side==2)
    world.delay=6 click(0.36,0.42) assert(t.probe)
    tap(27) frames(10) world.delay=0
    assert(not t.probe and not session.spawn and not t.point and fake.issued==start)
    tap(0x31) move(0.39,0.43) keys[1]=true frame() tap(0x33)
    keys[1]=false frames(6) assert(fake.issued==start)
    print("PASS modal clicks, zero blockers, captured drags, Esc/RMB cancel, stale release and discarded terrain work")

    fake.loaded=true fake.ground=5
    tap(0x31) use("map") assert(not session.spawn and session.map)
    local oldX,oldY,oldZ=camera.x,camera.y,camera.z
    at("mapJump")
    motion({dx=0,dy=0,wheel=240}) frames(2)
    assert(session.map.z>2 and camera.z==oldZ)
    local l=session.map.x
    keys[1]=true frame() move(0.55,0.54) keys[1]=nil frame()
    assert(session.map.x~=l and not fake.focus)
    keys[0x57]=true tap(0x31) tap(0x35) tap(8) frames(5)
    assert(session.map and not session.spawn and not session.layout and not r.cleaning)
    assert(camera.x==oldX and camera.y==oldY and camera.z==oldZ)
    tap(2) frames(2) keys[0x57]=nil frame()
    assert(not session.map and not fake.focus and camera.y==oldY)
    tap(0x54) use("mapJump") frames(10)
    assert(session.map.mark and has("TELEPORT TO WAYPOINT") and not fake.focus and camera.z==oldZ)
    assert(math.abs(session.map.mark.x+2722)<0.5)
    use("selectGPS") assert(not session.map.mark and session.map.waypoint)
    use("mapJump") use("mapWaypoint") frames(10)
    assert(not session.map and fake.focus and math.abs(fake.focus.x+2722)<0.5 and math.abs(fake.focus.y-1084)<0.5)
    tap(HOME) frames(2) tap(0x54) use("region9") frames(10)
    assert(fake.focus and math.abs(fake.focus.x+5280.29)<0.5 and session.scout)
    tap(HOME) frames(2) assert(not fake.focus)
    print("PASS tactical map projection, travel, zoom, pan, cancel and held-key capture")

    do
        local extra=0
        local key="STREAMING::REQUEST_COLLISION_AT_COORD"
        local request=actorNatives[key]
        actorNatives[key]=function(sig,x,y,z)
            assert(sig=="v3->" and fake.focus and fake.focus.x==x and fake.focus.y==y and fake.focus.z==z)
            if math.abs(x-session.x-session.east)>0.5 then extra+=1 end
        end
        tap(0x54) use("region5") frames(10)
        tap(0x31) frames(2)
        fake.loaded=false
        local issued=fake.issued
        click(0.45,0.45) frames(6)
        assert(session.awaitGround and extra>=1 and fake.issued==issued)
        tap(27) fake.loaded=true frames(9)
        assert(not session.awaitGround and fake.issued==issued)
        assert(math.abs(fake.focus.x-session.x-session.east)<0.1)
        tap(0x31) fake.loaded=false click(0.45,0.45) frames(4)
        assert(session.awaitGround)
        tap(HOME) fake.loaded=true frames(8)
        assert(not fake.focus and not session.awaitGround and fake.issued==issued)
        tap(0x54) use("region5") frames(10)
        extra=0
        tap(0x31) fake.loaded=false click(0.45,0.45) frames(31)
        assert(not session.awaitGround and fake.issued==issued and extra<23 and not modules.rts_roster.busy(r))
        click(0.45,0.45) frames(4)
        assert(session.awaitGround)
        fake.loaded=true frames(14)
        assert(#r.units==1 and r.units[1].ready)
        tap(0x33)
        modules.rts_battle.roster(r,1)
        local before=fake.moves
        fake.loaded=false click(0.55,0.46,true) frames(5)
        assert(session.awaitGround and fake.moves==before)
        local pending=session.awaitGround
        keys[16]=true click(0.70,0.61,true) keys[16]=nil
        assert(t.follow and #t.follow==1 and session.awaitGround==pending and fake.moves==before)
        fake.loaded=true frames(9)
        assert(fake.moves==before+1 and not session.awaitGround)
        assert(not t.follow and #r.units[1].order.legs==2)
        print("PASS Shift retains the first order during missing collision and appends after recovery")
        world.delay=8
        click(0.51,0.52,true) click(0.42,0.46) frames(12)
        assert(#modules.rts_battle.squad(r)==0 and fake.moves==before+1)
        world.delay=0
        modules.rts_battle.roster(r,1)
        fake.loaded=false click(0.54,0.44,true) frames(4)
        assert(session.awaitGround)
        reset() fake.loaded=true frames(4)
        assert(not session.awaitGround and fake.moves==before+1 and fake.issued==issued+1)
        tap(HOME) frames(2)
        actorNatives[key]=request
        print("PASS remote collision loss after travel, cancellation, bounded timeout, spawn, move and reset")
    end
    do
        -- A ready click can lose collision during model streaming. Neither
        -- the centre nor the slots get to bypass the second ground gate.
        tap(0x54) use("region5") frames(10)
        tap(0x31) frames(5)
        local x,y,z=fake.focus.x,fake.focus.y,fake.focus.z
        fake.focus=nil
        frames(13)
        assert(fake.focus and fake.focus.x==x and fake.focus.y==y and fake.focus.z==z)
        local issued=fake.issued
        fake.loading=true
        click(0.46,0.46) frames(5)
        assert(r.job and not r.job.request and r.job.point.manual)
        fake.loading,fake.loaded=false,false
        frames(6)
        assert(r.job.waiting and fake.issued==issued and not r.cleaning)
        fake.loaded=true frames(14)
        assert(not r.job and fake.issued==issued+1 and #r.units==1 and r.units[1].ready)
        reset()
        fake.loading=true
        choose(3) click(0.46,0.45) frames(13)
        assert(r.placement and #r.jobs>1)
        fake.loading,fake.loaded=false,false
        frames(8)
        assert(r.placement.waitUntil and fake.issued==issued+1)
        fake.loaded=true frames(36)
        assert(not session.layout and #r.units==5 and fake.issued==issued+6)
        reset()
        fake.loading=true
        choose(2) click(0.46,0.45) frames(10)
        fake.loading,fake.loaded=false,false
        frames(6)
        local plan=assert(r.placement)
        local deadline=assert(plan.waitUntil)
        frames(25)
        assert(plan.expired and plan.waitUntil==deadline and fake.issued==issued+6)
        reset() fake.loaded=true frames(4)
        tap(HOME) frames(3)
        assert(not fake.focus and not session.retryFocus)
        print("PASS idle remote focus recovery, model-load collision loss, shared squad retry deadline and reset")
    end
    -- Synthetic city surfaces and native reads driven through the editor.
    do
        local check="ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION"
        local ground="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"
        local request="STREAMING::REQUEST_COLLISION_AT_COORD"
        local saved=actorNatives[check]
        local oldGround=actorNatives[ground]
        local oldRequest=actorNatives[request]
        local oldZ,oldFloor,oldLoaded=world.z,fake.ground,fake.loaded
        fake.loaded=true
        fake.ground,world.z=1.22,1.22
        local function travel()
            tap(0x4F) frames(25)
            assert(session.scout and session.collision)
        end
        local function done()
            actorNatives[ground],actorNatives[check],actorNatives[request]=oldGround,saved,oldRequest
            reset() tap(HOME) frames(5)
            assert(not r.cleaning and not fake.focus and not session.awaitGround and not next(fake.requests))
        end
        local function street()
            return fake.focus and math.abs(fake.focus.z-2.12)<0.05
        end

        use("tab1") -- These probes use plain 1 for a single soldier.
        -- Survey and idle recovery must write confirmed surface Z to the
        -- native focus, not just update the local record and dismiss warnings.
        travel()
        assert(street())
        tap(0x31) frames(12)
        fake.loaded=false frames(33)
        fake.loaded=true frames(24)
        assert(street() and not session.mapWarning)
        done()

        -- A stationary street becomes the lower of two loaded floors during
        -- panning. The next ordinary command also executes from street level.
        travel()
        tap(0x31) frames(12)
        actorNatives[ground]=function(sig,x,y,z,b,n)
            signature(sig,"v3,buf,buf->b")
            buffer.writef32(b,0,if z>70 then 70 else 1.22)
            write3(n,0,0,1)
            return true
        end
        actorNatives[check]=function(sig,x,y,z)
            return z>60 or (fake.focus and fake.focus.z<10)
        end
        keys[0x44]=true frames(10) keys[0x44]=nil frames(14)
        assert(street())
        click(0.55,0.46) frames(25)
        assert(street() and #r.units==1 and r.units[1].ready)
        done()

        -- Centre remains loaded, but each of the four actual formation
        -- slots briefly rejects. Recheck without a second click or extra walk.
        travel()
        choose(3) click(0.46,0.46) frames(50)
        assert(#r.units==5 and #modules.rts_battle.squad(r)==5)
        r.units[5].selected=false
        local rejected=0
        actorNatives[check]=function(sig,x,y,z)
            if t.point and t.point.squad and #t.point.squad>0 then
                local d=(t.point.x-x)^2+(t.point.y-y)^2
                if d>0.01 and d<=4 then rejected+=1 return false end
            end
            return true
        end
        local before=fake.moves
        click(0.55,0.46,true) frames(3)
        assert(rejected>=1 and fake.moves==before)
        actorNatives[check]=saved
        frames(24)
        assert(fake.moves==before+4 and not r.units[5].move)
        done()

        use("tab1")
        -- An oblique camera invalidates a distance assumption about the
        -- virtual anchor. Loading HUD feedback needs a real request or an
        -- immediate explanatory refusal. The expected fix here sends a
        -- bounded request on deliberate terrain clicks only.
        travel()
        tap(0x31) frames(12)
        keys[4]=true
        motion({dx=0,dy=-289})
        frames(3) keys[4]=false
        frames(10)
        local requests,seen=0,false
        actorNatives[check]=function(sig,x,y,z)
            return (session.x+session.east-x)^2+(session.y+session.north-y)^2<=120^2
        end
        actorNatives[request]=function(sig,x,y,z)
            if (session.x+session.east-x)^2+(session.y+session.north-y)^2>160^2 then requests+=1 end
        end
        local issued=fake.issued
        click(0.5,0.5) frames(4)
        if t.point then seen=(t.point.x-session.x-session.east)^2+(t.point.y-session.y-session.north)^2>160^2 end
        frames(32)
        assert(seen and fake.issued==issued and not session.awaitGround)
        assert(requests>0 and requests<23)
        done()
        world.z,fake.ground,fake.loaded=oldZ,oldFloor,oldLoaded
        print("PASS survey and recovered focus height, street below roof, formation slot loss and oblique focus")
    end
    -- Additional tests for cases where a high overhead surface exists from
    -- the first GPS sample. A valid GPS altitude is only a search hint.
    do
        local ground="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"
        local wp="MAP::_GET_WAYPOINT_COORDS"
        local oldGround,oldWp=actorNatives[ground],actorNatives[wp]
        local oldZ,oldFloor,oldLoaded=world.z,fake.ground,fake.loaded
        local function check(label)
            local ok=fake.focus and math.abs(fake.focus.z-2.12)<0.05 and math.abs(session.surfaceZ-2.12)<0.05
            assert(ok,label)
        end
        local function done()
            actorNatives[ground],actorNatives[wp]=oldGround,oldWp
            reset() tap(HOME) frames(5)
            assert(not fake.focus and not session.awaitGround and not r.cleaning and not next(fake.requests))
        end
        local function travel(gpsZ)
            actorNatives[ground]=function(sig,x,y,z,b,n)
                signature(sig,"v3,buf,buf->b")
                buffer.writef32(b,0,if z>70 then 70 else 1.22)
                write3(n,0,0,1)
                return true
            end
            actorNatives[wp]=function(sig)
                signature(sig,"->v3")
                return 1796.16,146.60,gpsZ
            end
            fake.ground,world.z,fake.loaded=1.22,1.22,true
            tap(0x4F) frames(25)
            assert(session.scout and session.collision)
        end
        travel(2.12)
        check("street GPS under roof")
        done()
        travel(0)
        tap(0x31) click(0.5,0.5) frames(20)
        assert(#r.units==1 and r.units[1].ready)
        check("confirmed street placement after unknown GPS height")
        done()
        fake.ground,world.z=1.22,1.22
        tap(0x4F) frames(25)
        tap(0x4E) frames(3)
        assert(session.remote)
        tap(0x31) frames(12)
        local before=fake.issued
        fake.loading=true
        click(0.55,0.46) frames(5)
        assert(r.job)
        fake.loaded=false fake.loading=false
        frames(12)
        assert(fake.issued==before and r.job and r.job.waiting)
        fake.loaded=true frames(14)
        assert(fake.issued==before+1 and #r.units==1 and r.units[1].ready)
        done()
        world.z,fake.ground,fake.loaded=oldZ,oldFloor,oldLoaded
        print("PASS GPS under roof, street click after unknown GPS height, remote N collision loss")
    end
    -- The valid safe coordinate lies across a cell edge from the resident
    -- click. A stream request on the correct side of the edge restores it.
    do
        local check="ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION"
        local request="STREAMING::REQUEST_COLLISION_AT_COORD"
        local oldCheck,oldRequest=actorNatives[check],actorNatives[request]
        local oldSnap,oldLoaded,oldG=fake.snap,fake.loaded,fake.ground
        fake.loaded,fake.ground=true,world.z
        tap(0x4F) frames(25)
        tap(0x31) frames(12)
        local before=fake.issued
        fake.loading=true
        click(0.55,0.46) frames(5)
        assert(r.job)
        local x,y=r.job.point.x,r.job.point.y
        fake.snap=1.25
        local incoming,rejected,wrong=0,0,0
        actorNatives[check]=function(sig,px,py,pz)
            signature(sig,"v3->b")
            if (px-x-1.25)^2+(py-y)^2<0.1^2 and incoming==0 then rejected+=1 return false end
            return true
        end
        actorNatives[request]=function(sig,px,py,pz)
            signature(sig,"v3->")
            if (px-x-1.25)^2+(py-y)^2<0.1^2 then incoming+=1 end
            if (px-x)^2+(py-y)^2<0.1^2 then wrong+=1 end
            oldRequest(sig,px,py,pz)
        end
        fake.loading=false frames(38)
        assert(rejected>=1 and incoming>=1 and fake.issued==before+1 and #r.units==1 and r.units[1].ready and wrong==0)
        print("PASS creation retry requests the rejected navigation snap and validates the original click")
        actorNatives[check],actorNatives[request],fake.snap=oldCheck,oldRequest,oldSnap
        reset() tap(HOME) frames(5)
        fake.loaded,fake.ground=oldLoaded,oldG
        assert(not fake.focus and not session.awaitGround)
    end
    do
        local oldZ,oldFloor,oldLoaded=world.z,fake.ground,fake.loaded
        local function recovered()
            fake.ground,world.z,fake.loaded=1.22,1.22,true
            tap(0x4F) frames(25)
            tap(0x31) frames(12)
            keys[4]=true motion({dx=0,dy=-289})
            frames(3) keys[4]=false
            frames(10)
            fake.loaded=false
            click(0.5,0.5) frames(4)
            assert(session.awaitGround)
            fake.loaded=true frames(16)
            assert(#r.units==1 and session.orderFocus and fake.focus)
            return fake.focus.x,fake.focus.y
        end
        local function done()
            reset() tap(HOME) frames(5)
            assert(not fake.focus and not next(fake.requests) and not session.orderFocus)
        end
        local x,y=recovered()
        fake.focus=nil
        frames(18)
        local ok=fake.focus and (fake.focus.x-x)^2+(fake.focus.y-y)^2<1
        assert(ok)
        done()
        x,y=recovered()
        tap(0x31) frames(4)
        fake.loaded=false
        click(0.33,0.6) frames(4)
        assert(session.awaitGround)
        local bx,by=fake.focus.x,fake.focus.y
        assert((bx-x)^2+(by-y)^2>55^2)
        tap(27) fake.loaded=true frames(15)
        assert(not session.awaitGround)
        local moved=(fake.focus.x-bx)^2+(fake.focus.y-by)^2>1
        assert(moved and not session.orderFocus)
        done()
        world.z,fake.ground,fake.loaded=oldZ,oldFloor,oldLoaded
        print("PASS oblique order focus lost or superseded during stationary hold")
    end
    do
        local ground="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"
        local old=actorNatives[ground]
        local oldFloor,oldZ,oldLoaded=fake.ground,world.z,fake.loaded
        fake.loaded=true
        fake.ground,world.z=1.22,1.22
        tap(0x4F) frames(25)
        tap(0x31) frames(12)
        assert(math.abs(fake.focus.z-2.12)<0.05)
        actorNatives[ground]=function(sig,x,y,z,b,n)
            signature(sig,"v3,buf,buf->b")
            local i=math.min(6,math.floor((z-1.22)/3.2))
            if i<0 then return false end
            buffer.writef32(b,0,1.22+i*3.2)
            write3(n,0,0,1)
            return true
        end
        keys[0x44]=true frames(18) keys[0x44]=nil frames(14)
        local ok=math.abs(fake.focus.z-2.12)<0.05
        assert(ok)
        actorNatives[ground]=old
        reset() tap(HOME) frames(5)
        fake.ground,world.z,fake.loaded=oldFloor,oldZ,oldLoaded
    end
    do
        local ground="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"
        local old=actorNatives[ground]
        local oldFloor,oldZ,oldLoaded=fake.ground,world.z,fake.loaded
        fake.loaded=true
        fake.ground,world.z=1.22,1.22
        tap(0x4F) frames(25)
        tap(0x31) frames(12)
        assert(math.abs(fake.focus.z-2.12)<0.05)
        local loaded=false
        actorNatives[ground]=function(sig,x,y,z,b,n)
            signature(sig,"v3,buf,buf->b")
            if z<=70 and not loaded then return false end
            buffer.writef32(b,0,if z>70 then 70 else 1.22)
            write3(n,0,0,1)
            return true
        end
        keys[0x44]=true frames(5) keys[0x44]=nil
        loaded=true frames(24)
        local ok=math.abs(fake.focus.z-2.12)<0.05
        assert(ok)
        actorNatives[ground]=old
        reset() tap(HOME) frames(5)
        fake.ground,world.z,fake.loaded=oldFloor,oldZ,oldLoaded
    end
    do
        local scout=modules.rts_scout
        local prior,loaded,door,cold=fake.focus,fake.loaded,fake.streamDoor,fake.unloaded
        local s={age=0,x=0,y=0,z=0,east=-2300,north=-745,freeCamera=true}
        local function eye(age,z)
            s.age=age
            scout.track(s,0.1,-2320,-809,z or 11)
        end
        fake.focus,fake.loaded,fake.streamDoor,fake.unloaded={x=50},true,true,true
        eye(0)
        assert(not s.ownsFocus and not fake.pin and fake.focus.x==50)
        local lookup="INTERIOR::GET_INTERIOR_FROM_COLLISION"
        local oldLookup=actorNatives[lookup]
        fake.focus=nil
        eye(0.6)
        assert(not fake.pin and s.terminal.room==0)
        actorNatives[lookup]=function(sig) signature(sig,"v3->i32") return 10 end
        fake.streamDoor=true
        eye(1,13)
        eye(1.16)
        assert(fake.pin==10 and fake.focus.x==-2320 and fake.focus.y==-809 and fake.focus.z==11 and s.mapWarning)
        local first=fake.focus
        eye(1.2)
        assert(first==fake.focus)
        fake.unloaded=false
        eye(1.61)
        assert(not s.mapWarning and first==fake.focus)
        fake.focus=nil
        eye(2.7)
        assert(fake.focus.z==11 and fake.pin==10)
        eye(3,15)
        assert(fake.focus.z==15)
        s.retryFocus,s.requestAt=true,4
        fake.focus={x=-2100}
        eye(3.5)
        assert(fake.focus.x==-2100)
        eye(4)
        assert(fake.focus.x==-2320 and fake.focus.z==11)
        eye(5,55)
        assert(not s.terminal and not fake.pin and fake.focus.x==s.east)
        eye(6)
        assert(not fake.pin and s.terminal and fake.focus.z==11)
        fake.unloaded=true
        eye(7.2)
        assert(fake.pin==10)
        assert(scout.release(s) and not fake.pin and not fake.focus)
        actorNatives[lookup]=oldLookup
        fake.focus,fake.loaded,fake.streamDoor,fake.unloaded=prior,loaded,door,cold
        print("PASS terminal eye height, foreign focus, cold pin, idle loss, retry, overhead and release")
    end
    print("PASS street focus below multiple garage decks and a temporarily unloaded road beneath a roof")
    do
        local loaded,floor=fake.loaded,fake.ground
        fake.loaded,fake.ground=true,world.z
        tap(0x4F) frames(25)
        tap(0x31) frames(12)
        keys[4]=true motion({dx=0,dy=-289})
        frames(3) keys[4]=false frames(10)
        local before=fake.issued
        local function miss()
            world.miss,fake.loaded=true,false
            click(0.5,0.5)
            if t.probe and not t.probe.attempts then frames(1) end
            assert(t.queued and t.queued.attempts==1 and fake.issued==before,
                t.status.." / "..tostring(session.spawn).." / "..tostring(session.age))
        end
        miss()
        local ray=t.queued
        local x,y=world.result.x,world.result.y
        world.miss,fake.loaded=nil,true
        keys[0x44]=true frames(4) keys[0x44]=nil frames(20)
        assert(#r.units==1 and fake.issued==before+1 and r.units[1].ready)
        assert(math.abs(r.units[1].pos.x-x)<0.1 and math.abs(r.units[1].pos.y-y)<0.1)
        assert(ray.attempts==1 and not t.probe and not t.queued)
        reset()
        tap(0x31) frames(4)
        before=fake.issued
        miss()
        frames(35)
        assert(not t.probe and not t.queued and fake.issued==before and not session.orderFocus)
        fake.loaded=true frames(7)
        miss()
        tap(27) world.miss,fake.loaded=nil,true frames(10)
        assert(not t.probe and not t.queued and fake.issued==before)
        tap(0x31) frames(5)
        miss()
        world.miss,fake.loaded,world.wall=nil,true,true frames(10)
        assert(fake.issued==before and not t.point and not session.orderFocus)
        world.wall=nil
        reset() tap(HOME) frames(5)
        fake.loaded,fake.ground=loaded,floor
        print("PASS missing distant surfaces recast the exact ray with bounded expiry, cancellation and full hit validation")
    end
    do
        -- Only the cold half should dispatch on refresh. Replacing the
        -- order or resetting the field must invalidate the pending slots.
        local check="ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION"
        local saved,oldLoaded,oldG=actorNatives[check],fake.loaded,fake.ground
        fake.loaded,fake.ground=true,world.z
        tap(0x4F) frames(25)
        choose(3) click(0.46,0.46) frames(50)
        assert(#r.units==5)
        r.units[5].selected=false
        local function half()
            actorNatives[check]=function(sig,x,y,z)
                return not (t.point and t.point.squad and #t.point.squad>0 and x>t.point.x+0.5 and x<t.point.x+1.5)
            end
        end
        half()
        local moves=fake.moves
        click(0.55,0.46,true) frames(4)
        assert(session.awaitGround and #session.awaitGround.moveBatch.pending==2 and fake.moves==moves+2)
        actorNatives[check]=saved
        frames(8)
        assert(not session.awaitGround and fake.moves==moves+4)
        half()
        click(0.42,0.41,true) frames(4)
        assert(session.awaitGround and fake.moves==moves+6)
        actorNatives[check]=saved
        click(0.6,0.5,true) frames(9)
        assert(fake.moves==moves+10 and not session.awaitGround)
        half()
        click(0.43,0.4,true) frames(5)
        assert(session.awaitGround and fake.moves==moves+12)
        r.units[2].selected=false
        actorNatives[check]=saved frames(5)
        assert(fake.moves==moves+13 and not session.awaitGround)
        r.units[2].selected=true
        half()
        click(0.51,0.37,true) frames(5)
        assert(session.awaitGround and fake.moves==moves+15)
        reset() actorNatives[check]=saved frames(15)
        assert(not session.awaitGround and fake.moves==moves+15 and #r.units==0)
        tap(HOME) frames(5)
        fake.loaded,fake.ground=oldLoaded,oldG
        print("PASS partial formation retries dispatch once, drop stale selections and cancel on replacement and reset")
    end
    tap(0x54) frames(6)
    assert(session.map.waypoint and not fake.focus and has("M   GTA MAP"))
    use("region5")
    frames(8)
    assert(fake.focus and math.abs(fake.focus.x+1102.213)<0.01 and not session.map)
    tap(HOME) frames(2)
    tap(0x54) tap(0x4F) frames(8)
    assert(fake.focus and fake.focus.x==-2000 and fake.focus.y==800 and not session.map)
    tap(HOME) frames(2)
    local coords=actorNatives["MAP::_GET_WAYPOINT_COORDS"]
    actorNatives["MAP::_GET_WAYPOINT_COORDS"]=function() return nil end
    tap(0x54) frames(5)
    assert(not session.map.waypoint and not fake.focus)
    actorNatives["MAP::_GET_WAYPOINT_COORDS"]=coords
    frames(6)
    assert(session.map.waypoint and not fake.focus)
    use("mapWaypoint",true) frames(8)
    assert(fake.focus and fake.focus.x==-2000 and not session.map)
    tap(HOME) frames(2)
    print("PASS live map waypoint refresh, invalid coordinate, label, button and O from the travel view")
    assert(session.gps and not has("WAYPOINT") and not available(21) and not has("RECENTER"))
    actorNatives["MAP::_GET_WAYPOINT_COORDS"]=function() return nil end
    frames(10)
    assert(not session.gps and not has("TELEPORT TO WAYPOINT"))
    tap(0x54) use("mapJump")
    assert(session.map.mark and not session.gps)
    actorNatives["MAP::_GET_WAYPOINT_COORDS"]=coords
    frames(8)
    assert(not session.map.mark and session.map.waypoint and not fake.focus)
    tap(27) assert(not fake.focus)
    print("PASS two-step chart travel and GTA GPS change, toolbar teleport and removal")
    use("map") assert(has("NORTH FIELD") and has("LOCATIONS"))
    use("quick2") frames(10)
    assert(fake.focus and fake.focus.y>4600 and session.scout)
    use("map") use("mapSave") assert(session.pin and session.map and has("GO TO PIN"))
    use("mapScout") frames(3) assert(not session.scout and math.abs(camera.x+5584.05)<0.1)
    tap(HOME) frames(2) assert(not fake.focus and camera.x==10)
    use("map") use("mapPin") frames(8) assert(fake.focus and fake.focus.y>4600)
    tap(HOME) frames(2)
    fake.loaded=nil fake.ground=nil
    assert(not next(fake.actors) and not fake.focus and not session.map)
    print("PASS location buttons, pin, return and restoration of streaming focus")
    choose(3) assert(session.spawn==1 and session.placeIndex==3)
    move(0.38,0.41) frames(3)
    assert(session.preview and #session.preview==5 and not t.probe and #r.units==0)
    click(0.38,0.41) frames(95)
    assert(#r.units==5 and not session.layout and not session.spawn,r.status)
    local team=assert(r.units[1].team)
    assert(r.controlGroups and #r.controlGroups[1][1]==5 and available(r.controlGroups[1][1]))
    assert(available("area") and not available("home"))
    assert(math.abs(session.drawnDrawer[4]-session.drawnDrawer[2]-0.396)<0.001)
    for _,u in r.units do assert(u.side==1 and u.ready and u.selected and u.team==team) end
    local member=r.units[1]
    local rx,ry,rz=camera.x,camera.y,camera.z
    for i=1,4 do r.units[i].inside,r.units[i].insideYaw=10,0 end
    frames(2) use("menu") assert(has("ROOM VIEW"))
    use(15) frames(3)
    assert(session.roomView and camera.z>member.pos.z and camera.z<member.pos.z+1.5)
    use("menu") assert(has("OVERHEAD")) use("menu")
    keys[0x57]=true frames(5) keys[0x57]=nil
    tap(0x43) frames(2)
    assert(camera.x==rx and camera.y==ry and camera.z==rz and not session.roomView)
    for _,u in r.units do u.inside,u.insideYaw=nil,nil end
    frames(2)
    print("PASS room view for partial squad, low eye, manual travel and exact C return")
    local groupCount=0
    for _,label in rows do if label=="mark1_1_team" then groupCount+=1 end end
    assert(groupCount==1 and not has("mark1_1_10"))
    tap(27) assert(not Hud.selection(r).side)
    click(member.x,member.y) assert(Hud.selection(r).team==team)
    use("splitGroup")
    assert(not r.controlGroups and not available("splitGroup") and available("area"))
    for _,u in r.units do assert(not u.team and u.selected) end
    click(member.x,member.y) assert(#Hud.selection(r).troops==1)
    keys[16]=true click(r.units[2].x,r.units[2].y) keys[16]=nil frame()
    assert(#Hud.selection(r).troops==2)
    tap(0x47)
    local pair=assert(member.team)
    assert(pair~=team and r.units[2].team==pair and not r.units[3].team)
    tap(27) assert(not Hud.selection(r).side)
    local prevMoves=fake.moves
    click(member.x,member.y) click(0.64,0.65) frames(5)
    assert(not Hud.selection(r).side and fake.moves==prevMoves and not t.probe)
    click(member.x,member.y) click(0.49,0.55,true) frames(6)
    assert(fake.moves==prevMoves+2 and #Hud.selection(r).troops==2)
    assert(member.move and r.units[2].move and not r.units[3].move)
    print("PASS plain LMB deselects without a ray, RMB moves the full squad")
    do
        local function shortcut(i,save,recall)
            keys[17],keys[16]=save,recall
            keys[48+i]=true frame()
            keys[17],keys[16]=nil,nil
            frames(2)
            keys[48+i]=nil frame()
            assert(not session.spawn and not session.layout)
        end
        local saved=member.order
        shortcut(1,true)
        shortcut(9,true)
        assert(#r.controlGroups[1][1]==2 and #r.controlGroups[1][9]==2,r.status)
        tap(27) shortcut(1,false,true)
        assert(member.selected and r.units[2].selected and not r.units[3].selected and member.order==saved)
        tap(0xBE) shortcut(1,false,true)
        assert(not member.selected and session.commandSide==2 and c.side==2 and r.status=="Red 1 empty",r.status)
        tap(0xBC) shortcut(9,false,true)
        assert(#Hud.selection(r).troops==2 and member.selected and member.order==saved)
        shortcut(9,true,true)
        assert(not r.controlGroups[1][9] and r.controlGroups[1][1] and member.order==saved)
        use("search") shortcut(1,true) tap(0x58) tap(0x5A)
        assert(c.query=="1XZ" and member.order==saved and not session.pointOrder)
        tap(13) use("clearSearch")
        print("PASS keyboard group banks, clear, held-digit release, team switch and catalogue capture preserve orders")
        do
            local refs=r.controlGroups[1][1]
            assert(available(refs))
            local Groups=modules.rts_groups
            local first=Groups.cards(r,1)[1]
            assert(first.picked and first.count==2 and first.index==1 and first.icon=="group")
            -- A visibility toggle never consumes an independent placement.
            use("tab1") use("placeChoice")
            assert(session.spawn==1)
            use("deselect")
            assert(session.spawn==1 and not Hud.selection(r).side and not available("edit") and not available("stop"))
            assert(has("cmd_fire_off") and has("cmd_seek_off") and not available("assignGroup"))
            use("units",true) assert(not session.drawer and session.spawn)
            use("units") tap(27)
            use(refs)
            assert(Hud.selection(r).team==pair and member.order==saved)
            use(refs)
            assert(not session.lastBadge and math.abs(session.u-0.5)<0.01 and math.abs(session.v-0.5)<0.01)
            tap(HOME) frames(3)
            use("assignGroup")
            assert(r.controlGroups[1][2] and member.team==pair and r.units[2].team==pair)
            use(member)
            assert(#Hud.selection(r).troops==1 and member.selected)
            keys[17]=true use(r.controlGroups[1][2]) keys[17]=nil frame()
            assert(#r.controlGroups[1][2]==1 and #refs==2 and member.team==pair)
            use("splitGroup")
            assert(not r.controlGroups[1][2] and #r.controlGroups[1][1]==1 and not available(refs))
            assert(r.controlGroups[1][1][1].unit==r.units[2] and not member.team and member.selected)
            assert(not available("splitGroup") and member.order==saved)
            use(r.controlGroups[1][1])
            assert(not member.selected and r.units[2].selected and not r.units[2].team)
            use("splitGroup") assert(not r.controlGroups and r.units[2].selected)
            member.selected=true
            frames(2) tap(0x47)
            pair=assert(member.team)
            use("teams") use(pair) use("assignGroup")
            local prior=r.controlGroups[1][1]
            use("side2") assert(not available(prior) and not available("deselect"))
            use("side1") assert(available(prior))
            -- Replacing a slot between press and release invalidates the click.
            at(prior) keys[1]=true frame()
            assert(Groups.assign(r,1,1))
            frame() keys[1]=false frame()
            assert(not available(prior) and #Hud.selection(r).troops==5 and not session.lastBadge)
            use("teams") use(pair)
            shortcut(1,true)
            assert(#Hud.selection(r).troops==2 and #r.controlGroups[1][1]==2)
            use("advance") use("deselect")
            assert(not session.pointOrder and not Hud.selection(r).side and member.order==saved)
            shortcut(1,false,true)
            assert(member.selected and member.order==saved and member.team==pair)
            print("PASS active-team shields, guarded release, replace, partial Split, recall, focus, disabled orders and placement-safe deselection")
        end
        -- Give the deliberately stationary mock a fresh Move after the
        -- extra shield clicks, outside the original order's stall timer.
        click(0.49,0.55,true) frames(5)
        saved=member.order
        assert(saved.kind=="Move" and member.move)
        tap(0x5A) assert(session.pointOrder=="PATROL")
        use("units") assert(session.pointOrder=="PATROL" and not session.drawer)
        use("units") assert(session.drawer and session.pointOrder=="PATROL")
        click(0.63,0.35) frames(4)
        assert(member.order==saved and r.status:find("Check patrol start"),r.status)
        fake.ground=world.z
        tap(0x5A) click(0.63,0.35) frames(4)
        assert(member.order.home and #member.order.legs==1 and not session.pointOrder,r.status)
        local n=fake.moves
        keys[16]=true click(0.53,0.69) keys[16]=nil frames(4)
        assert(#member.order.legs==2 and member.order.legs[2].attack and fake.moves==n,r.status)
        use("stop")
        assert(not member.advance and not member.move and member.order.kind=="Stop" and has("STOPPED"))
        use("patrol") tap(27) assert(not session.pointOrder and member.selected)
        world.delay=9
        click(0.32,0.62,true)
        keys[16]=true click(0.52,0.40,true) click(0.65,0.64,true) keys[16]=nil
        assert(t.probe and t.follow and #t.follow==2 and fake.moves==n)
        world.delay=0
        keys[0x44]=true frames(6) keys[0x44]=nil frames(5)
        local route=member.order.legs
        assert(not t.follow and #route==3 and fake.moves==n+2,r.status)
        assert(route[1].point.x<route[2].point.x and route[2].point.x<route[3].point.x)
        assert(math.abs(route[3].point.x-route[2].point.x)<12)
        world.delay=8
        keys[16]=true click(0.72,0.38,true) click(0.33,0.65,true) keys[16]=nil
        assert(t.probe and t.follow)
        tap(0x58) world.delay=0 frames(11)
        assert(member.order.kind=="Stop" and not member.move and not t.probe and not t.follow and fake.moves==n+2)
        fake.ground=nil
        tap(HOME) frames(3)
        print("PASS Patrol, Shift ground clicks, rapid camera-relative input, menu and keyboard Stop drain pending rays")
    end
    do
        local old=member.order
        assert(available("fire") and available("seek"))
        use("fire")
        assert(member.discipline=="holdfire" and r.units[2].discipline=="holdfire" and not r.units[3].discipline)
        assert(not available("seek") and member.order==old and has("cmd_seek_off"))
        use("fire") assert(member.discipline=="returnfire" and not available("seek"))
        use("fire") assert(not member.discipline and available("seek") and member.order==old)
        use("seek") assert(session.pointOrder=="SEEK")
        tap(2) assert(not session.pointOrder and member.order==old)
        use("seek") click(0.55,0.37) frames(5)
        assert(member.order.seek and r.units[2].order.seek and not session.pointOrder,r.status)
        assert(member.advance and member.order.kind=="Seek" and member.order.seek.center.x~=r.units[2].order.seek.center.x)
        use("fire") assert(member.order.kind=="Stop" and not member.advance and not member.move)
        use("fire") use("fire")
        print("PASS Carbon Fire and Seek clicks respect selection, cancel, formation, colour states and Stop")
    end
    do
        local old=member.order
        use("area") assert(available("areaDefend") and available("areaSecure"))
        assert(available("areaFace") and available("areaFixed") and available("areaRoom"))
        use("areaFace") use("areaRoom") use("areaFixed")
        assert(session.popup=="area" and member.order==old)
        use("areaDefend") click(0.39,0.37) frames(5)
        assert(session.areaAim.face and session.areaAim.fixed and session.areaAim.garrison and not session.posts)
        assert(session.areaAim.center and session.areaAim.ring and member.order==old)
        tap(2) assert(not session.areaAim and member.order==old)
        use("area") use("areaDefend")
        assert(not session.areaAim.face and not session.areaAim.fixed and not session.areaAim.garrison)
        world.delay=6
        click(0.39,0.37)
        assert(t.probe and t.probe.areaAim)
        tap(27) frames(8)
        assert(not session.areaAim and not t.probe and member.order==old)
        world.delay=0
        use("area") use("areaDefend")
        click(0.38,0.37) frames(4)
        click(0.40,0.37) frames(5)
        assert(not session.areaAim and member.order==old and r.status=="Use 10-25 m",r.status)
        use("fire") use("area")
        assert(available("areaDefend") and not available("areaSecure"))
        tap(27) use("fire") use("fire")
        fake.ground=world.z
        use("area") use("areaSecure") click(0.36,0.37) frames(5)
        assert(session.areaAim and session.areaAim.center,r.status)
        move(0.74,0.37) frames(2)
        local edge=0.36+0.38*12/session.areaAim.radius
        assert(edge<0.98,edge)
        click(edge,0.37) frames(6)
        assert(member.order.area and r.units[2].order.area and not session.pointOrder,r.status)
        tap(0x58) frames(4)
        assert(member.order.kind=="Stop" and not r.areas and not t.probe)
        fake.ground=nil
        print("PASS P4 Carbon Area menu, radius preview, aim cancellation, Fire Cycle permission and keyboard Stop")
    end
    use("advance") assert(session.pointOrder=="ATTACK MOVE")
    tap(2) assert(not session.pointOrder and member.selected)
    use("advance") click(0.55,0.37) frames(5)
    assert(member.advance and r.units[2].advance and not r.units[3].advance and not session.pointOrder)
    assert(member.advance.point.x~=r.units[2].advance.point.x)
    click(0.54,0.65,true) frames(5)
    assert(member.move and not member.advance and not r.units[2].advance)
    use("hold")
    assert(member.holding and r.units[2].holding and not r.units[3].holding and not member.move)
    use("edit") keys[8]=true frames(2) use("closeEdit",true) frames(3)
    assert(not session.edit and not r.cleaning and r.units[1]==member and member.selected)
    keys[8]=nil frame()
    use("edit") keys[8]=true frames(2)
    member.selected=false frames(3)
    assert(not session.edit and not r.cleaning and r.units[1]==member and session.keys[8])
    keys[8]=nil member.selected=true frame()
    print("PASS held Backspace on manual and automatic editor dismissal leaves field intact")
    local issuedCount,movedCount=fake.issued,fake.moves
    use("tab1") use("collection2")
    use("role3")
    assert(not session.spawn and member.selected and member.holding and member.team==pair)
    assert(c.side==1 and member.side==1 and session.kits[1].role==1)
    use("collection1")
    use("cars") click(0.42,0.5,true) frames(4)
    assert(not session.popup and member.selected and fake.issued==issuedCount and fake.moves==movedCount)
    use("formation") assert(session.edit.open=="FORMATION")
    tap(27) tap(27)
    click(0.51,0.57,true) frames(5)
    assert(member.move and not member.holding and not r.units[2].holding)
    print("PASS selected Hold, browse without transfer or spawn, formation menu and contextual Move release")
    print("PASS squad Attack Move button, cancel, async ground pick, independent slots and Move override")
    tap(27) use("teams") use(pair)
    assert(#Hud.selection(r).troops==2)
    click(0.52,0.64,true) frames(5)
    assert(member.move and r.units[2].move and not r.units[3].move)
    both(0x47) use("side1") tap(0x47)
    assert(Hud.selection(r).team and #Hud.selection(r).troops==5)
    print("PASS direct group deployment, squad chips, G and Shift G, additive selection and shared move orders")
    use("side1")
    assert(#Hud.selection(r).troops==5 and has("SQUAD ORDERS"))
    local unit=r.units[3]
    use("teams") use(unit)
    assert(unit.selected and #Hud.selection(r).troops==1)
    use("destination") choose(1) assert(unit.selected and session.spawn==2)
    click(0.62,0.41,true) frames(4)
    assert(unit.selected and not unit.move and not t.point and not session.spawn)
    use("edit") use("dropFORMATION")
    local before=fake.moves
    click(0.7,0.53) assert(session.edit and not session.edit.open and fake.moves==before)
    use("dropSPEED") tap(27) assert(session.edit and not session.edit.open)
    use("dropFORMATION") use("setLine") use("dropSPEED") use("setWalk") use("apply")
    assert(unit.formation=="Line" and unit.pace=="Walk" and not unit.move)
    click(0.52,0.68,true) frames(6)
    assert(not session.pointOrder and unit.move,r.status)
    choose(1) click(0.60,0.43) frames(14) assert(not session.spawn)
    assert(#r.units==6 and r.units[6].side==2)
    local hostile=r.units[6]
    local count=fake.attacks
    do
        click(0.51,0.66,true) frames(5)
        assert(unit.move and unit.order.kind=="Move" and #unit.order.legs==1)
        local route=unit.order
        local queuedU,queuedV=0.71,0.34
        assert(not modules.rts_battle.hit(session.screen,queuedU,queuedV,session.viewportWidth,session.viewportHeight),"queue test hit a displayed action marker")
        keys[16]=true click(queuedU,queuedV) keys[16]=nil frames(5)
        assert(unit.selected and unit.order==route and #route.legs==2 and not route.legs[2].attack,r.status)
        click(hostile.x,hostile.y,true) frames(2)
        assert(unit.manual and unit.target==hostile and unit.order.kind=="Attack" and not unit.move)
        assert(not r.units[1].manual and not session.pointOrder and not t.probe)
        print("PASS contextual ground Move, Shift+LMB queue, hostile RMB Attack and exact selection")
    end
    assert(fake.attacks>count and unit.manual and unit.target==hostile and r.fighting and not has("LIVE") and not has("HOLD BATTLE"))
    tap(0x20) frames(2) assert(r.fighting and not has("RESUME BATTLE"))
    choose(1) click(0.58,0.61) frames(16) assert(not session.spawn)
    assert(#r.units==7 and r.units[7].target and r.fighting,"live reinforcements")
    use("teams") use("factions") use("pair123") use("apply") frames(2)
    assert(not r.fighting and not r.units[7].target)
    use("teams") use("factions") use("pair125") use("apply") frames(2)
    assert(r.fighting and r.units[7].target)
    print("PASS automatic engagement, space cannot hold, live reinforcements and live diplomacy")
    use("teams") use(unit)
    assert(unit.selected)
    use("teams") at(unit)
    keys[1]=true frame()
    actor(unit.handle).hp=0
    frames(10) keys[1]=false frame()
    assert(unit.dead and not Hud.selection(r).side and not has("EDIT"),"stale row selected a replacement")
    use("closeMenu",true)
    reset()
    print("PASS one-sided groups, exact selected actor, dead selections, contextual Move, dropdown capture and targeted attack")

    fake.ground=5
    use("side1") choose(4) click(0.64,0.51) frames(11) assert(not session.spawn)
    local van=assert(r.vehicles[1],r.status)
    click(van.u,van.v)
    assert(has("VEHICLE ORDERS") and has("EDIT"))
    click(van.u,van.v)
    assert(has("EDIT SHUTTLE"))
    use("dropDRIVING") use("setCautious") use("apply")
    assert(van.cautious)
    tap(0x31) click(0.38,0.49) frames(17) tap(0x33)
    local driver=assert(r.units[1],r.status)
    click(driver.x,driver.y) use("cars") use("board") click(van.u,van.v) frames(2)
    assert(driver.ride and driver.selected and region("cars"))
    assert(has("Boarding    /    RMB to queue drive"))
    use("cars") assert(has("DRIVE") and has("UNLOAD"))
    assert(region(15)[4]<(720-174)/720,"vehicle popup covers the dock header")
    tap(27)
    assert(driver.ride and driver.selected)
    click(0.69,0.27) frames(4)
    assert(not van.pending and not driver.selected and not van.selected)
    use("side1") click(0.69,0.27,true) frames(4)
    assert(van.pending and has("Waiting for crew    /    U to cancel"))
    local a,car=actor(driver.handle),actor(van.handle)
    car.seats[-1]=driver.handle
    a.seated,a.inside,a.seat=true,van.handle,-1
    a.boarding=nil
    a.x,a.y,a.z=car.x,car.y,car.z
    frames(6) assert(van.trip and not van.pending,r.status)
    tap(0x55) frames(5) assert(a.leaving,"U must still unload")
    car.seats[-1]=nil
    a.seated,a.inside,a.seat,a.leaving=false,nil,nil,nil
    frames(5)
    assert(not driver.ride and session.drawer)
    reset()
    fake.ground=nil
    print("PASS vehicle inspector, board and drive controls, delayed driver and preserved U unload")

    for i=1,#modules.rts_infantry.roles do
        use("side1") choose(1,i)
        assert(session.spawn==1 and session.kits[1].role==i and not has("PLACE UNIT"))
        if i==3 then use("kit") use("apply") assert(session.spawn==1) end
        keys[16]=true click(0.42,0.42) keys[16]=nil frames(15)
        assert(session.spawn and r.units[1].role==i)
        click(0.60,0.46) frames(16)
        assert(not session.spawn and #r.units==2 and r.units[2].role==i)
        reset()
    end
    print("PASS direct catalogue deployment across every infantry role, template return and Shift repeat")
    do
        local R,L=modules.rts_roster,modules.rts_loadout
        local enqueue,resolve=R.enqueue,vise.native.resolve
        local requests={}
        R.enqueue=function(field,code,p)
            table.insert(requests,table.clone(p.recipe))
            enqueue(field,code,p)
        end
        -- This editor run deliberately has no weapon grant extension.
        -- The dedicated inventory tests verify grants and native readbacks.
        vise.native.resolve=function() return nil end
        local original=session.kits[1]
        fake.loaded=true
        use("tab1") assert(not has("SWAT raid (5)"))
        use("tab2")
        for i,team in L.compositions do
            table.clear(requests)
            choose(10+i)
            assert(has(team.detail) and session.spawn==1 and not has("LOADOUT"))
            move(0.38,0.41) frames(3)
            assert(session.preview and #session.preview==#team.members)
            click(0.38,0.41) frames(2)
            assert(session.layout)
            local target=session.layout.x
            keys[0x44],keys[0x10]=true,true frames(10)
            keys[0x44],keys[0x10]=nil,nil frames(105)
            assert(camera.x-target>75 and #r.units==#team.members and #requests==#team.members,
                string.format("%s at %.1f delta %.1f z %.1f made %d requested %d",team.name,target,camera.x-target,session.height,#r.units,#requests))
            local tag=assert(r.units[1].team)
            for j,m in team.members do
                local u=r.units[j]
                assert(u.role==m.role and u.side==1 and u.selected and u.team==tag)
                assert(requests[j].gun==m.gun and requests[j].armor==m.armor)
                assert(math.abs(u.pos.x-target)<3 and session.kits[1]==original)
            end
            reset() tap(HOME)
        end
        print("PASS mixed loadouts, preview, world-anchored deployment during fast flight, grouping and reset")
        choose(11) tap(0x32)
        assert(session.catalog.tab==2 and session.catalog.side==2 and session.placeIndex==11)
        click(0.38,0.41) frames(100)
        assert(#r.units==3 and not session.spawn)
        for j,u in r.units do assert(u.side==2 and u.role==L.compositions[1].members[j].role) end
        reset() tap(HOME) tap(0x31)
        assert(session.catalog.tab==2 and session.catalog.side==1 and not session.spawn)
        choose(27) tap(27)
        print("PASS Blue group card, plain 2, left click deploys the complete preset on Red and plain 1 keeps Groups")
        use("saved") assert(has("No saved squads"))
        use("build") use("draftSize5") use("draftMember5") use("draftSize2")
        assert(session.edit.draft.at==2)
        tap(27) assert(not session.edit and not next(session.catalog.saved))
        use("presets") assert(session.catalog.index==27 and session.catalog.offset>0 and not session.spawn)
        choose(11) assert(session.spawn)
        use("destination") assert(session.spawn==2 and session.placeIndex==11)
        use("destination") assert(session.spawn==1)
        use("build")
        assert(not session.spawn and has("SQUAD BUILDER"))
        local before=fake.issued
        use("draftLooks3") use("draftRole24")
        assert(session.edit.draft.members[1].role==24 and not available("draftRole8"))
        use("draftMember2") assert(available("draftRole8"))
        use("draftMember1") assert(available("draftRole24"))
        use("draftLooks1")
        use("draftSize4") use("draftRole8") use("draftGun4") use("draftArmor1")
        use("draftMember4") use("draftLooks2") use("draftRole12") use("draftGun6") use("draftArmor5")
        use("draftShape4") use("saveSquad")
        local shelf=session.catalog.saved
        local alpha=assert(shelf[1])
        assert(not session.edit and session.catalog.library and session.catalog.side==1 and has("Alpha"))
        assert(not session.spawn and fake.issued==before and not next(fake.actors))
        assert(alpha.composition.members[1].armor==0 and alpha.composition.members[4].armor==100)
        assert(L.compositions[1].members[1].role==2 and session.kits[1]==original)
        use("build") use("draftRole2") use("saveSquad")
        assert(session.edit.replace and has("REPLACE") and shelf[1]==alpha)
        use("draftGun1") assert(not session.edit.replace)
        use("saveSquad") click(0.04,0.35)
        assert(not session.edit and shelf[1]==alpha and not t.probe and fake.issued==before)
        use("build") use("draftSlot2") use("draftSize2") use("draftShape3") use("saveSquad")
        assert(shelf[2][4]==2 and shelf[2].composition.formation=="Column")
        use("build") use("draftShape2") use("saveSquad") use("saveSquad")
        assert(shelf[2].composition.formation=="Line" and shelf[1]==alpha)
        do
            local C=modules.rts_catalogue
            local disk=assert(vise.storage.get("squads"))
            assert(disk.version==2 and disk.slots.Alpha.members[1].armor==0 and not disk.slots.India)
            use("build") use("draftNext") use("draftNext") use("draftSlot9")
            keys[0x39]=true use("draftName") frames(2)
            assert(session.typing=="name" and session.edit.nameSelected)
            keys[0x39]=nil frame()
            tap(0x58) tap(27)
            assert(not session.typing and session.edit and not session.edit.draft.name)
            use("draftName")
            for _,key in {0x5A,0x58,0x20,0x31,0x39,8,0x34} do tap(key) end
            tap(13)
            assert(session.edit.draft.name=="ZX 14" and not session.typing and not session.layout)
            assert(session.catalog.query=="" and fake.issued==before and not session.spawn)
            use("saveSquad")
            local loaded=C.new(C.open(vise.storage))
            assert(loaded.saved[9][2]=="ZX 14" and loaded.saved[9]~=shelf[9] and not disk.slots.India)
            assert(vise.storage.get("unrelated")=="keep" and not r.controlGroups)
            print("PASS named builder keyboard focus, sparse slot, key release and storage readback through the runtime")
        end
        use("pick"..(#modules.rts_catalogue.templates+1))
        table.clear(requests)
        assert(session.spawn and session.placeIndex==#modules.rts_catalogue.templates+1)
        tap(0x32)
        assert(session.catalog.library and session.catalog.tab==2 and session.spawn==2 and session.placeIndex==#modules.rts_catalogue.templates+1)
        tap(0x31)
        assert(session.spawn==1 and session.catalog.library)
        move(0.38,0.41) frames(3)
        assert(#session.preview==4 and session.preview[1].v>session.preview[2].v)
        click(0.38,0.41) frames(105)
        assert(#r.units==4 and #requests==4)
        assert(r.status=="Deployed 4 - kits verified 1/4",r.status)
        for i,m in alpha.composition.members do
            local u=r.units[i]
            assert(u.formation=="Wedge" and u.role==m.role and u.team==r.units[1].team)
            assert(requests[i].gun==m.gun and requests[i].armor==m.armor)
        end
        use("build") use("draftRole1") use("saveSquad") use("saveSquad")
        assert(r.units[1].role==8 and shelf[1].composition.members[1].role==1)
        reset() tap(HOME)
        assert(session.catalog.saved==shelf)
        use("presets")
        print("PASS squad builder rows, cancellation, replace protection, saved reuse, preview, live isolation and formation")
        choose(11) click(0.38,0.41)
        for _=1,8 do if session.layout then break end frame(0.1) end
        assert(session.layout)
        world.entity=true
        for _=1,35 do if session.layout.index==2 then break end frame(0.1) end
        assert(session.layout.skipped==1)
        world.entity=false frames(85)
        assert(not session.layout and #r.units==2 and r.units[1].role==3 and r.units[2].role==2)
        assert(r.units[1].team and r.units[1].team==r.units[2].team and r.units[1].selected)
        reset() tap(HOME)
        local C=modules.rts_catalogue
        local selectedSide=session.commandSide
        use("tab3") use("module2") use("configure") use("army2")
        local z=camera.z
        motion({wheel=-120,dx=0,dy=0}) frames(3) click(0.16,0.6)
        assert(not session.popup and not session.layout and not t.probe and camera.z==z)
        use("army1") use("lineup1_"..(#C.templates+2))
        use("army2") use("lineup2_21")
        assert(has("Bravo") and has("Ranger patrol (4)") and has("Kits repeat to fill each team"))
        assert(not next(fake.actors) and not session.layout and session.commandSide==selectedSide)
        local sequence=C.battleKits(session.catalog,1,session.kits[1])
        local enemy=C.battleKits(session.catalog,2,session.kits[2])
        assert(#sequence==2 and #enemy==4 and sequence[1]~=shelf[2].composition.members[1])
        table.clear(requests)
        use("pick6") use("deploy")
        assert(session.layout and session.layout.n==5)
        frames(165)
        assert(#r.units==10 and #requests==10,r.status)
        for i=1,10 do
            local side=(i-1)%2+1
            local list=if side==1 then sequence else enemy
            local m=list[math.floor((i-1)/2)%#list+1]
            assert(r.units[i].role==m.role and r.units[i].side==side)
            assert(requests[i].gun==m.gun and requests[i].armor==m.armor)
        end
        use("configure")
        assert(has("Clear field first") and session.kits[1]==original)
        use("closeMenu",true)
        reset() tap(HOME)
        tap(0x34) frames(112)
        assert(#r.units==6 and r.units[1].role==original.role and r.units[2].role==session.kits[2].role)
        reset() tap(HOME)
        use("configure") use("army1") use("lineup1_1") use("army2") use("lineup2_1") use("closeMenu",true)
        use("tab1")
        print("PASS module lineup selection, saved versus stock rotation, empty field guard and shortcut isolation")
        fake.loaded=nil
        R.enqueue,vise.native.resolve=enqueue,resolve
        print("PASS blocked first slot leaves remaining members together with their own assigned roles")
    end
    use("teams") use("factions") use("count4") use("pair131") use("pair243")
    assert(r.sides==2 and session.edit)
    use("apply")
    local F=modules.rts_factions
    assert(r.sides==4 and F.get(r,1,3)==1 and F.get(r,2,4)==3)
    use("side1") tap(0xBC) assert(c.side==4 and session.commandSide==4)
    tap(0xBE) assert(c.side==1 and session.commandSide==1)
    use("cycle") assert(c.side==2)
    use("side3") choose(1,4) use("kit") use("dropLOADOUT") use("setAssault") use("dropPRIMARY") use("setM350")
    assert(session.edit.gun==5 and session.edit.armor==50)
    use("closeEdit",true)
    assert(session.kits[3].role==4 and session.kits[3].gun==1)
    choose(2) click(0.55,0.46) frames(80)
    assert(#r.units==3 and r.units[1].side==3 and r.units[1].role==4 and r.units[1].team)
    use("side3") use("edit")
    local moves=fake.moves
    use("dropFORMATION") use("setWedge")
    assert(fake.moves>moves and session.edit and r.units[1].formation=="Wedge","no immediate reform")
    use("dropENGAGEMENT") use("setFree fire") use("apply")
    assert(r.units[1].freeFire and r.units[1].group==307)
    use("cars") use("hijack") assert(session.pointOrder=="HIJACK")
    use("nearDriver") frames(3)
    assert(session.carSearch and has("Finding a stopped driver"))
    tap(27) assert(not session.carSearch and not session.pointOrder and #r.vehicles==0)
    use("cars") use("hijack") use("nearDriver") frames(115)
    assert(not session.carSearch and not session.pointOrder and #r.vehicles==0 and not t.probe)
    use("cars") use("hijack") use("nearEmpty")
    assert(not session.carSearch and not session.pointOrder and not t.probe)
    print("PASS nearby traffic order is explicit, cancellable and bounded without world clicks")
    use("cars") use("parked") assert(session.pointOrder=="PARKED CAR")
    tap(2) assert(not session.pointOrder and #r.vehicles==0)
    use("teams") if session.rosterBank==1 then use("bank") end use(r.units[3])
    assert(r.units[3].selected and #Hud.selection(r).troops==1)
    reset()
    use("tab3") use("module2") use("configure") use("pick5") use("deploy") frames(245)
    local totals=F.totals(r)
    assert(#r.units==12 and totals[3]==3 and totals[4]==3,r.status)
    use("side4") assert(#Hud.selection(r).troops==3)
    frames(3)
    assert(r.fighting and not has("LIVE"))
    reset()
    use("teams") use("factions") use("count2") use("apply") use("side1")
    assert(r.sides==2)
    print("PASS faction setup, model catalogue, immediate Wedge, free fire, four-way staging and paged side roster")

    do
        local C=modules.rts_catalogue
        use("tab3") use("module1")
        use("search")
        for _,key in {81,85,73,67,75} do tap(key) end
        tap(13) assert(available("module1") and not available("module2"))
        use("configure")
        for i,size in C.sizes do
            use("pick"..(i+4)) use("deploy")
            assert(session.layout and session.layout.n==size and session.layout.factions==2)
            use("cancelStage")
            assert(not session.layout and #r.units==0 and not session.spawn and not t.probe)
            if i<#C.sizes then use("configure") end
        end
        use("clearSearch") use("module2") use("configure")
        for sides=2,4 do
            use("battleSides"..sides)
            assert(session.battleSides==sides and (available("pick10")== (sides==2)))
            for side=1,sides do
                use("army"..side) use("lineup"..side.."_"..(10+side))
            end
            for i,size in C.sizes do
                if size>10 and sides>2 then break end
                use("pick"..(i+4)) use("deploy")
                local layout=assert(session.layout)
                assert(layout.n==size and layout.factions==sides and r.sides==sides)
                for side=1,sides do
                    local copy=C.templates[10+side].composition.members
                    assert(layout.kits[side]~=copy and layout.kits[side][1].role==copy[1].role)
                end
                use("cancelStage") assert(not session.layout and #r.units==0 and not t.probe)
                use("configure")
            end
        end
        for side=1,4 do use("army"..side) use("lineup"..side.."_1") end
        use("closeMenu",true)
        use("teams") use("factions") use("count2") use("apply") use("tab1")
        assert(r.sides==2 and c.side==1 and not session.layout and not session.spawn)
        print("PASS Quick and Custom Battle size parity, module search, all four lineups, cancellation before spawning and side bounds")
    end
    choose(6)
    assert(not session.layout and not session.spawn)
    use("deploy") frames(140)
    assert(#r.units==10)
    use("tab1")
    assert(#r.units==10 and has("5"),r.status)
    local cost=kit.n
    both(0x43)
    local orbitX=camera.x
    frames(6) assert(math.abs(camera.x-orbitX)>0.05 and camera.z<39 and session.tracking)
    both(0x48) frames(2)
    assert(not has("MENU") and kit.n==0 and #session.screen==0 and #session.regions==0,kit.n)
    local issued=fake.issued
    tap(1) tap(2) frames(6) assert(not world.marker and fake.issued==issued)
    both(0x48) frames(2) assert(has("MENU"))
    tap(HOME) frames(4)
    assert(camera.z==39 and camera.x==10)
    use("side1") frames(20)
    assert(#Hud.selection(r).troops==5 and has("SQUAD ORDERS"))
    print("INFO default 5v5 sprites "..cost.." / selected "..kit.n)
    use(31) frames(8)
    local trackX=camera.x
    frames(16)
    assert(trackX<10 and math.abs(camera.x-trackX)<0.8,"squad tracking did not converge")
    keys[0x44]=true frames(5) keys[0x44]=nil
    local held=camera.x
    frames(5)
    assert(camera.x==held,"pan must cancel tracking")
    tap(HOME) frames(2)
    print("PASS cinematic orbit, clean view mouse suppression, selected follow, WASD and Home release")
    assert(r.fighting and not has("LIVE"))
    tap(0x20) frames(18) assert(r.fighting and not has("LIVE"))
    use("menu") use(8) frames(8)
    for _,n in {20,40} do
        kit.peak=0
        use("menu") use("developer") use(if n==20 then 12 else 18) frames(n*23)
        assert(#r.units==2*n and has(tostring(n)),r.status)
        use("combat") frames(2)
        print("INFO combat panel "..kit.n)
        assert(kit.n<=360,kit.n)
        use("combat")
        use("teams") assert(has("1/"..n/5))
        use(13) assert(has("2/"..n/5)) use("closeMenu",true)
        use("side1") frames(20)
        assert(#Hud.selection(r).troops==n)
        print("INFO selected "..n.."v"..n.." drawer and paged roster "..kit.n)
        -- The worst case includes a damage bar on every available badge,
        -- selected roster rows, long feedback and a drag rectangle.
        local ratio={}
        for _,u in r.units do
            local a=actor(u.handle)
            ratio[u]=a.hp
            a.hp=math.floor(u.maxHp*0.70)
        end
        frames(19)
        r.status="Vehicle identity lost - reset"
        r.noticeUntil=r.now+0.5
        move(0.32,0.31) keys[1]=true frame() move(0.66,0.74)
        print("INFO "..n.."v"..n.." damaged actors with all panels and drag "..kit.n)
        keys[1]=false frame()
        for u,hp in ratio do actor(u.handle).hp=hp end
        frames(18) use("side1")
        use("units") frames(3) assert(not session.drawer)
        use("units") tap(0x48) assert(has("CONTROLS")) tap(0x48)
        use("edit") use("closeEdit",true)
        use("tab1") use("kit") use("dropAPPEARANCE")
        print("INFO "..n.."v"..n.." appearance list "..kit.n)
        assert(kit.n<=360 and available("model24"),kit.n)
        use("model24") use("closeEdit",true)
        use("tab2") use("saved") assert(has("Alpha") and has("Bravo"))
        use("build") use("draftSize5") frames(2)
        print("INFO "..n.."v"..n.." squad builder "..kit.n)
        assert(kit.n<=360 and has("SQUAD BUILDER"))
        use("draftLooks3")
        for i=1,5 do use("draftMember"..i) use("draftLooks3") use("draftRole23") end
        print("INFO "..n.."v"..n.." expanded roles "..kit.n)
        assert(kit.n<=360 and available("draftRole24"),kit.n)
        use("closeEdit",true) use("tab3")
        use("module2") use("configure") use("army2") frames(2)
        print("INFO "..n.."v"..n.." module menu "..kit.n)
        assert(has("Kingfishers (3)") and kit.n<=360)
        tap(27) use("closeMenu",true) use("tab1")
        if n==40 then
            local C=modules.rts_catalogue
            local original=session.catalog
            local full=C.new()
            C.browse(full,2)
            session.catalog=full
            for i=1,#C.slots do
                local d=C.draft(full,session.kits[1])
                d.name,d.slot="WWWWWWWWWWW"..i,i
                assert(C.save(full,d))
            end
            frames(2)
            assert(has("WWWWWWWWWWW9") and kit.n<=360,kit.n)
            use("tab3") use("module2") use("configure") use("army2") frames(2)
            assert(has("WWWWWWWWWWW9") and has("Tactical team (4)") and kit.n<=360,kit.n)
            tap(27) use("closeMenu",true) use("tab2") use("saved")
            use("side1")
            for i=1,9 do
                keys[17]=true tap(48+i) keys[17]=nil frame()
                assert(r.controlGroups[1][i] and region(r.controlGroups[1][i]))
            end
            do
                local q=Hud.selection(r)
                assert(q.canFire and q.canSeek and #q.troops==40)
                use("fire") assert(kit.n<=360 and not available("seek"))
                use("fire") assert(kit.n<=360 and not available("seek"))
                use("fire") assert(kit.n<=360 and available("seek"))
                use("seek") assert(kit.n<=360 and session.pointOrder=="SEEK")
                tap(27)
                assert(not session.pointOrder)
                print("PASS P2B Carbon Fire and Seek stay inside the 40v40 sprite budget with nine control groups")
                assert(not available("area"))
                for j,u in q.troops do u.selected=j<=5 end
                frames(3) use("area")
                use("areaFace") use("areaRoom") use("areaFixed")
                local popup=kit.n
                assert(available("areaDefend") and popup<=360)
                use("areaDefend")
                assert(session.areaAim and kit.n<=360)
                session.areaAim.center=table.clone(q.troops[1].pos)
                move(0.57,0.43) frames(4)
                assert(session.areaAim.ring and kit.n<=360)
                print("INFO P4 40v40 Carbon Area popup "..popup.." and radius preview "..kit.n)
                tap(27)
                assert(not session.areaAim)
                use("side1")
                print("PASS P4 five-member Area popup and radius preview in dense 40v40 preserve existing HUD and groups")
            end
            use("presets")
            at("catalogScroll")
            for step=0,7 do
                if step>0 then motion({dx=0,dy=0,wheel=-120}) frames(2) end
                assert(kit.n<=360,"preset row "..step.." costs "..kit.n)
            end
            assert(full.offset==14 and has("15-19 / 19"))
            use("saved")
            r.status="Blocked slots - deployed 12/40"
            r.noticeUntil=r.now+1.2
            move(0.31,0.30) keys[1]=true frame() move(0.66,0.74)
            print("INFO Carbon 40v40, nine shields, long saved names, notice and drag "..kit.n)
            assert(kit.n<=360,kit.n)
            keys[1]=false frame()
            use("tab3") use("module2") use("configure")
            for side=1,2 do
                use("army"..side)
                local last="lineup"..side.."_"..(#C.templates+9)
                local item=region(last)
                assert(item[2]>0 and item[4]<1 and kit.n<=360,kit.n)
                use(last)
                assert(full.matchup[side]==#C.templates+9)
            end
            use("closeMenu",true)
            session.catalog=original
            frames(2)
            print("PASS both complete nine-slot lineups stay reachable on the game sprite backend during 40v40")
        end
        both(0x48) frames(24)
        assert(session.hide and not has("MENU") and kit.n==0 and not session.tracking)
        assert(#session.screen==0 and #session.vehicleScreen==0 and #session.regions==0)
        local before=fake.issued
        tap(0x32) tap(1) tap(2) frames(3)
        assert(kit.n==0 and not session.spawn and fake.issued==before)
        both(0x48) frames(2) assert(has("MENU") and #session.screen>0)
        use("menu") use(9) frames(2)
        assert(session.hide and kit.n==0)
        tap(0x54) frames(2)
        assert(session.map and not session.hide)
        tap(27) frames(2) assert(not session.map and has("MENU"))
        print("PASS Shift+H hides all game badges, totals and hits in free flight, map and editor return safely")
        frames(16)
        noClock()
        assert(r.fighting and not has("LIVE"))
        print("INFO "..n.."v"..n.." sprite peak "..kit.peak)
        assert(kit.peak<=360,kit.peak)
        reset()
    end
    tap(END) stopped()
    overlay=true
    Hud.draw=draw
    print("PASS real sprite editor paging, presets, selection, help and 40v40 frame budget")
end
