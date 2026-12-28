do
    local C=modules.rts_catalogue
    local c=C.new()
    local kit={gun=2}
    for _,query in {"PD90","PD 90","PD-90"} do
        c.query=query
        local matches,chosen=C.rows(c,kit)
        assert(#matches==24 and chosen==matches[1] and chosen.gun=="PD-90" and c.query==query)
    end
    local all={}
    for _,row in C.rows(c,kit) do
        assert(not all[row.role])
        all[row.role]=true
    end
    for faction,pair in {[3]={17,18},[4]={19,20},[5]={21,22},[6]={23,24}} do
        C.browse(c,1,faction)
        local found={}
        for _,row in C.rows(c,kit) do
            if row.role>=17 then found[row.role]=true end
        end
        for role=17,24 do
            assert(all[role] and (found[role]==true)==(table.find(pair,role)~=nil))
        end
    end
    print("PASS all eight added appearances stay in their own personnel filter and All factions")
    C.browse(c,2,2) -- Police groups, including secondary weapons
    kit.gun=1
    c.query="PD90"
    local matches,chosen=C.rows(c,kit)
    assert(#matches==5 and not chosen and matches[1].index==11 and matches[2].index==12)
    c.index=12
    c.query="DUKE556"
    matches,chosen=C.rows(c,kit)
    assert(#matches==3 and chosen==matches[1] and chosen.name=="SWAT raid (5)" and matches[2].index==27 and matches[3].index==14)
    C.browse(c,2,3) -- The escort has a Duke. The street crew has a PD-90.
    c.query="DUKE 556"
    assert(#C.rows(c,kit)==1 and C.rows(c,kit)[1].index==17)
    c.query="PD90"
    matches=C.rows(c,kit)
    assert(#matches==2 and matches[1].index==17 and matches[2].index==13)
    c.query="STREET CREW"
    assert(#C.rows(c,kit)==1 and C.rows(c,kit)[1].index==13)
    C.browse(c,3)
    c.query="5V5"
    assert(#C.rows(c,kit)==1 and C.rows(c,kit)[1].index==6)
    print("PASS catalogue finds spaced and hyphenated weapons, preserves faction filters and exact choices")
end

do
    local C,P=modules.rts_catalogue,modules.rts_preview
    local shelf={}
    local c,kit=C.new(shelf),{gun=1,armor=0}
    C.browse(c,2,1)
    assert(#C.rows(c,kit)==19)
    c.index=11
    local d=C.draft(c,kit)
    assert(d.count==3 and d.members[2].role==3 and d.members[2].armor==25)
    d.members[2].role=12
    assert(C.templates[11].composition.members[2].role==3)
    d.count=6 assert(not C.save(c,d))
    d.count=3 d.members[3].gun=7 assert(not C.save(c,d))
    d.members[3].gun=6 d.members[3].armor=15 assert(not C.save(c,d))
    d.members[3].armor=0 d.formation="Wedge"
    d.slot=3 assert(C.save(c,d))
    d.members[3].gun=1
    assert(c.saved[3].composition.members[3].gun==6 and not c.saved[1])
    c=C.new(shelf)
    C.browse(c,2,8,nil,true)
    c.query="GOODWIN"
    local rows,chosen=C.rows(c,kit)
    assert(#rows==1 and rows[1].name=="Charlie" and not chosen)
    c.index=rows[1].index
    d=C.draft(c,kit)
    assert(d.slot==3 and d.members[3].armor==0 and d.formation=="Wedge")
    C.browse(c,nil,3)
    assert(#C.rows(c,kit)==0 and c.library)
    assert(C.save(c,d) and c.collection==1 and c.side==1)
    assert(not next(C.new().saved))
    print("PASS saved squad slot gaps, selection, copy isolation, validation and secondary faction or weapon filtering")
    for _,shape in C.formations do
        for count=2,5 do
            for i=1,count do
                local x,y=P.offset(0,i,0,count,shape)
                local a,b=P.offset(math.pi/2,i,0,count,shape)
                assert(math.abs(a+y)<1e-6 and math.abs(b-x)<1e-6)
                if shape=="Line" then assert(y==0) end
                if shape=="Column" then assert(x==0) end
                for retry=0,6 do
                    local u,v=P.offset(0,i,retry,count,shape)
                    assert((u-x)^2+(v-y)^2<=6.75^2)
                    for j=1,count do
                        if j==i and retry==0 then continue end
                        local dx,dy=P.offset(0,j,0,count,shape)
                        assert((u-dx)^2+(v-dy)^2>=1.1^2)
                    end
                end
            end
        end
    end
    print("PASS two to five member layouts, yaw rotation, bounded retries and distinct initial formation slots")
end

-- Check the real command and catalogue geometry against the sprite atlas.
do
    local Hud,symbols=modules.rts_hud,modules.rts_symbols
    for _,key in {"ALL TEAMS","Teams updated","Engage hostile teams only","Attacks other RTS teams, including allies","All factions","FACTION"} do
        assert(symbols[key],"Separate team and faction labels missing from the atlas: "..key)
    end
    local r=modules.rts_roster.new()
    r.automatic,r.sides=true,4
    r.groups[1]=301
    r.units[1]={ready=true,pos={},side=1,role=1,gun=4,advance=true,selected=true,claimed=true,group=301}
    local C=modules.rts_carbon
    for _,screen in {{1280,720},{1024,768},{1920,1080},{3440,1440}} do
        local w,h=screen[1],screen[2]
        local k=math.min(h/720,w/1100)
        local s={u=0.5,v=0.5}
        Hud.init(s)
        s.catalog.side=4
        s.kits[4]={gun=4,armor=100,role=1}
        local tiles,labels={},{[0]={},[1]={},[2]={}}
        local ui={draw_rect=function() end,budget=function() return 80 end,badge=function() return true end}
        function ui.tile(key,x,y,width,height)
            assert(symbols[key],key)
            tiles[key]={x=x,y=y,w=width,h=height}
            return true
        end
        function ui.draw_text_px(x,y,label,size,_,_,_,_,weight,align)
            local width=C.measure(label,size,weight==1)
            local left=x-align*width/2
            assert(left>0 and left+width<=w and y>=0 and y+size<h,label)
            labels[align][label]={left=left,right=left+width,y=(y+size/2)/h}
        end
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        local function hit(label,id)
            for _,x in {label.left,label.right} do
                assert(Hud.hit(s,x/w,label.y)==id,"label crosses a hit boundary for "..tostring(id))
            end
        end
        for _,result in {"Blue wins","Red wins","Green wins","Violet wins","Alliance wins","Draw"} do
            r.result,r.status,r.noticeUntil=result,result,r.now+2
            Hud.draw(ui,s,r,{},w,h,1,0,1)
            assert(not labels[1][result] and not labels[0][result] and not Hud.hit(s,0.5,80/720))
        end
        r.result=nil
        for _,message in {"Group deployed","Search incomplete","Fallen #12","Red selected"} do
            r.status=message
            Hud.draw(ui,s,r,{},w,h,1,0,1)
            assert(not labels[0][message] and not labels[1][message])
        end
        r.status="Blocked slots - deployed 2/4"
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        assert(labels[0][r.status])
        r.status,r.noticeUntil="Ready",nil
        local origin=tiles.cmd_advance_idle
        for i,check in {{"advance_idle","advance"},{"stop_idle","stop"},{"hold_idle","hold"},{"patrol_idle","patrol"},
            {"garrison_idle",19},{"seek_idle","seek"},{"follow_idle",31},{"formation_off",0},{"cars_idle","cars"},
            {"fire_idle","fire"},{"group_idle","assignGroup"},{"split_off",0}} do
            local rect=assert(tiles["cmd_"..check[1]],check[1])
            assert(math.abs(rect.w/k-53)<0.001 and math.abs(rect.h/k-36)<0.001)
            assert(math.abs((rect.x-origin.x)/k-(i-1)%4*55)<0.001)
            assert(math.abs((rect.y-origin.y)/k-math.floor((i-1)/4)*38)<0.001)
            for _,f in {0.01,0.5,0.99} do
                assert(Hud.hit(s,(rect.x+rect.w*f)/w,(rect.y+rect.h*f)/h)==check[2])
            end
        end
        local first=r.units[1]
        for _,mode in {"holdfire","returnfire","mixedfire"} do
            first.discipline=if mode=="mixedfire" then "holdfire" else mode
            if mode=="mixedfire" then
                r.units[2]=table.clone(first)
                r.units[2].discipline=nil
            end
            table.clear(tiles)
            Hud.draw(ui,s,r,{},w,h,1,0,1)
            local button=assert(tiles["cmd_"..mode.."_idle"])
            assert(tiles.cmd_seek_off and not tiles.cmd_seek_idle)
            assert(Hud.hit(s,(button.x+button.w/2)/w,(button.y+button.h/2)/h)=="fire")
        end
        first.discipline,r.units[2]=nil,nil
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        k=h*0.396/416
        assert(math.abs((s.drawnDrawer[3]-s.drawnDrawer[1])*w/k-310)<0.001)
        assert(math.abs(s.drawnDrawer[1]*w/k-12)<0.001 and math.abs((1-s.drawnDrawer[4])*h/k-12)<0.001)
        local left=labels[0]
        assert(left["Duke 556"].right<left["100%"].left)
        hit(left.VIOLET,"destination")
        hit(left.MENU,"menu") hit(left.MAP,"map") hit(left.TEAMS,"teams")
        s.displayU,s.displayV=242*h/720/w,30/720
        assert(Hud.wheel(s,1))
        s.gps=true
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        assert(not labels[1].WAYPOINT and not labels[1].RECENTER)
        modules.rts_catalogue.browse(s.catalog,2)
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1].PRESETS,"presets") hit(labels[1].BUILD,"build")
        modules.rts_editor.open(s,r,{},"builder")
        s.edit.draft.count=5
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1]["Park ranger"],"draftRole7")
        s.edit.looks=2
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1]["Crew guard"],"draftRole12")
        s.edit.looks=3
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1]["Dealer guard"],"draftRole24")
        hit(labels[1]["Duke 556"],"draftGun4")
        hit(labels[1]["100%"],"draftArmor5")
        hit(labels[1]["Charlie"],"draftSlot3")
        hit(labels[1]["Column"],"draftShape3")
        hit(labels[1].SAVE,"saveSquad")
        assert(Hud.hit(s,0.05,0.05)=="closeEdit" and not s.drawnDrawer)
    end
    print("PASS Carbon anchors, 4x3 order cells, disabled regions, catalogue text bounds, GPS and editor hit targets")
end
