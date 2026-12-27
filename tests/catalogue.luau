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
            icons[key]=x+size/2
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
            {"GARRISON","building",19},{"FOLLOW","follow",31},{"VEHICLES","collapse","cars"}} do
            local label=labels[1][check[1]]
            assert(label.left>=icons[check[2]]+3*k,"icon overlap for "..check[1])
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
    end
    print("PASS compact dock and catalogue text bounds, GTA map hint consumes input, GPS remains clickable")
end
