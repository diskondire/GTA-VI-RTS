do
    local C=modules.rts_catalogue
    local c=C.new()
    local kit={gun=2}
    for _,query in {"PD90","PD 90","PD-90"} do
        c.query=query
        local matches,chosen=C.rows(c,kit)
        assert(#matches==12 and chosen==matches[1] and chosen.gun=="PD-90" and c.query==query)
    end
    C.browse(c,2,2) -- Police groups, including secondary weapons
    kit.gun=1
    c.query="PD90"
    local matches,chosen=C.rows(c,kit)
    assert(#matches==2 and not chosen and matches[1].index==11 and matches[2].index==12)
    c.index=12
    c.query="DUKE556"
    matches,chosen=C.rows(c,kit)
    assert(#matches==2 and chosen==matches[1] and chosen.name=="Raid team (5)" and matches[2].index==14)
    C.browse(c,2,3) -- The escort has a Duke. The street crew has a PD-90.
    c.query="DUKE 556"
    assert(#C.rows(c,kit)==1 and C.rows(c,kit)[1].index==17)
    c.query="PD90"
    assert(C.rows(c,kit)[1].index==13)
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
    assert(#C.rows(c,kit)==15)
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
    r.units[1]={ready=true,pos={},side=1,role=1,gun=4,advance=true,selected=true}
    for _,screen in {{1280,720},{1024,768},{3440,1440}} do
        local w,h=screen[1],screen[2]
        local k=math.min(h/1080,w/1520)
        local s={u=0.5,v=0.5}
        Hud.init(s)
        s.catalog.side=4
        s.kits[4]={gun=4,armor=100,role=1}
        local icons,labels={},{[0]={},[1]={},[2]={}}
        local ui={draw_rect=function() end,budget=function() return 80 end}
        function ui.badge(key,x,y,size)
            -- Vehicles and More use separate copies of the same chevron.
            icons[key]=icons[key] or {}
            table.insert(icons[key],{x=x,y=y,edge=x+size/2})
            return true
        end
        function ui.draw_text_px(x,y,label,size,_,_,_,_,_,align)
            local word=symbols[label]
            if not word then return end
            local width=word[3]*size/29
            local left=x-align*width/2
            local key=if label=="Duke 556" and x<w/2 then "inspector" else label
            labels[align][key]={left=left,right=left+width,y=(y+size/2)/h}
        end
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        local function hit(label,id)
            for _,x in {label.left,label.right} do
                assert(Hud.hit(s,x/w,label.y)==id,"label crosses a hit boundary for "..tostring(id))
            end
        end
        for _,check in {{"MOVE","move",32},{"ATTACK MOVE","target","advance"},{"HOLD","hold","hold"},
            {"GARRISON","building",19},{"FOLLOW","follow",31},{"VEHICLES","collapse","cars"},{"MORE","collapse","more"}} do
            local label=labels[1][check[1]]
            local found=false
            for _,icon in icons[check[2]] do
                if Hud.hit(s,icon.x/w,icon.y/h)==check[3] then
                    assert(label.left>=icon.edge+3*k,"icon overlap for "..check[1])
                    found=true
                end
            end
            assert(found,"missing icon for "..check[1])
            hit(label,check[3])
        end
        local left=labels[0]
        assert(left.inspector.right<labels[2]["ATTACK MOVE"].left)
        assert(left["Duke 556"].right<left["100%"].left)
        assert(left["PLACE ON:"].right<left.VIOLET.left)
        hit(left.VIOLET,"destination")
        hit(left["M   GTA MAP"],0)
        s.displayU,s.displayV=887*k/w,30*k/h
        assert(Hud.wheel(s,1))
        s.gps=true
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1]["TELEPORT TO WAYPOINT"],21)
        modules.rts_catalogue.browse(s.catalog,2)
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1].PRESETS,"presets") hit(labels[1].BUILD,"build")
        modules.rts_editor.open(s,r,{},"builder")
        s.edit.draft.count=5
        Hud.draw(ui,s,r,{},w,h,1,0,1)
        hit(labels[1]["Park ranger"],"draftRole7")
        hit(labels[1]["Crew guard"],"draftRole12")
        hit(labels[1]["Duke 556"],"draftGun4")
        hit(labels[1]["100%"],"draftArmor5")
        hit(labels[1]["Charlie"],"draftSlot3")
        hit(labels[1]["Column"],"draftShape3")
        hit(labels[1].SAVE,"saveSquad")
        assert(Hud.hit(s,0.05,0.05)=="closeEdit" and not s.drawnDrawer)
    end
    print("PASS compact dock and catalogue text bounds, GTA map hint consumes input, GPS remains clickable")
end
