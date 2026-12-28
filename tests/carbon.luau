-- Test the same presented rectangles used by Battle.hit and Motor.hit.
-- No actor mutation, handle probes or player/camera work on this path.
do
    local B,M=modules.rts_battle,modules.rts_transport
    local C,G=modules.rts_carbon,modules.rts_groups
    local f=modules.rts_roster.new()
    local countSize
    local tiles,counts,rects={},{},0
    local ui={
        tile=function(key,x,y,w,h)
            assert(modules.rts_symbols[key],key)
            table.insert(tiles,{key=key,x=x,y=y,w=w,h=h})
            return true
        end,
        draw_rect=function() rects+=1 end,
        draw_text_px=function(_,_,text,size) table.insert(counts,text) countSize=size return true end,
    }
    local group={id=1,side=1,isTeam=true}
    f.groups[1]=3
    for i=1,5 do
        local u={id=i,side=if i==5 then 2 else 1,hp=if i==3 then 49 else 100,maxHp=100,
            handle=string.format("%016d",i),model=3,claimed=true,group=3,ready=true,pos={},x=0.5,y=0.5,selected=i<3,
            baseX=0.5,baseY=0.57,team=if i<3 then group else nil}
        table.insert(f.units,u)
    end
    local car={id=6,transport=true,side=1,ready=true,pos={},u=0.5,v=0.5,seats={},aboard=0}
    car.box={vehicle=car,x=car.u,y=car.v,l=0.46,r=0.54,t=0.44,b=0.56}
    f.vehicles={car}
    local previous,squad,number
    for _,height in {19,34,125,240} do
        tiles,counts,rects={},{},0
        local before=calls
        local icons,_,_,_,_,vehicles=B.draw(f,nil,function() end,1280,720,ui,false,false,height)
        assert(before==calls and #icons==6 and #tiles==5 and #vehicles==1)
        assert(tiles[1].key=="mark1_0_car" and tiles[2].key=="mark1_1_team" and tiles[3].key=="mark1_0_5")
        assert(counts[1]=="0" and counts[2]=="2" and rects==2)
        assert(not previous or previous>=tiles[1].w)
        assert(tiles[3].w<=0.771*tiles[2].w and tiles[3].w<19)
        assert(math.abs(tiles[2].w/tiles[1].w-0.825*math.clamp(0.70-0.0005*math.max(0,height-50),0.61,0.70))<0.001)
        assert(not squad or (squad>tiles[2].w and number>countSize))
        assert(math.abs(countSize*44/13-tiles[2].w)<0.001)
        squad,number=tiles[2].w,countSize
        previous=tiles[1].w
        assert(M.hit({screen=icons,vehicles=vehicles,u=0.5,v=0.5,w=1280,h=720})==car)
        for _,hit in icons do
            if not hit.mark then continue end
            local mark=hit.mark
            assert(B.hit(icons,mark.u,mark.v,1280,720)==hit.unit)
            assert(not M.hit({screen=icons,vehicles=vehicles,u=mark.u,v=mark.v,w=1280,h=720}))
            assert(hit.unit.x==0.5 and hit.unit.y==0.5)
        end
        assert(not car.box.mark and car.box.b==0.56)
    end
    print("PASS presented marker hit targets, overlapping vehicle bodies, squad counts, health, zoom and unchanged projections")
    do
        local split=modules.rts_roster.new()
        for _,u in f.units do
            local single=table.clone(u)
            single.team=nil
            table.insert(split.units,single)
        end
        for _,size in {{1280,720},{1920,1080},{3440,1440}} do
            local w,h=size[1],size[2]
            local last
            for _,alt in {0.65,3,12,34,125,240} do
                tiles,counts,rects={},{},0
                local icons=B.draw(split,nil,function() end,w,h,ui,false,false,alt)
                assert(#icons==5 and #tiles==5 and #counts==0)
                for i,hit in icons do
                    local m=hit.mark
                    assert(B.hit(icons,m.u,m.v,w,h)==hit.unit)
                    assert(tiles[i].w/h<0.026 and (not last or tiles[i].w<=last))
                    if alt<=34 and last then assert(tiles[i].w==last) end
                end
                last=tiles[1].w
            end
        end
        print("PASS five overlapping split soldiers stay individually clickable with capped near-camera markers at three screen sizes")
    end
    do
        local f=modules.rts_roster.new()
        for i=1,96 do
            local selected=i>92
            table.insert(f.units,{id=i,side=if selected then 1 else 2,hp=100,maxHp=100,
                ready=true,pos={},x=0.1+((i-1)%12)*0.07,y=0.1+math.floor((i-1)/12)*0.10,selected=selected})
        end
        for i=1,6 do
            local v=table.clone(car)
            v.id=96+i v.selected=i==6
            v.box=table.clone(car.box)
            v.box.vehicle=v
            table.insert(f.vehicles,v)
        end
        ui.budget=function() return 88 end
        tiles,counts,rects={},{},0
        local hits,_,_,_,_,cars=B.draw(f,nil,function() end,1280,720,ui,false,false,34)
        assert(#hits==96 and #cars==6 and cars[6].mark)
        local n=0
        for _,hit in hits do
            if hit.unit.selected then assert(hit.mark,"prioritize active selection") end
            if hit.mark then n+=1 end
        end
        local pieces=#tiles+rects
        for _,count in counts do pieces+=#count end
        assert(pieces<=88 and n>=76,"respect the marker share while retaining every body hit, got "..pieces)
        ui.budget=nil
        print("PASS excess markers reserve the selected units and vehicle without discarding actor hit records")
    end
    local u=f.units[3]
    local ref={id=u.id,unit=u,model=u.model,handle=u.handle}
    f.controlGroups={[1]={[9]={ref}}}
    assert(#G.cards(f,1)==1 and #G.cards(f,2)==0)
    u.ready=false G.prune(f)
    assert(f.controlGroups and #G.cards(f,1)==0)
    u.ready=true u.dead=true G.prune(f)
    assert(not f.controlGroups)
    print("PASS temporarily unavailable shortcuts survive a missed read and confirmed death removes the empty badge")
    local printed={}
    local function cell(key)
        table.insert(printed,key)
        assert(modules.rts_symbols[key])
        return true
    end
    for _,atlas in {false,true} do
        for _,name in {"group","person","mark1_0_10","gr65","gb100","TEAM A 100"} do
            table.clear(printed)
            C.inter(cell,atlas,0,0,name,11,C.white,2,0)
            assert(#printed>1 and printed[1]:match("^gb%d+$"))
        end
        table.clear(printed)
        C.inter(cell,atlas,0,0,"All factions",10,C.white,1,0)
        assert(if atlas then #printed==1 and printed[1]=="~All factions" else #printed==11 and printed[1]=="gr65")
    end
    print("PASS Inter Regular and Bold use matched standalone glyphs and atlas words without confusing names with icons")
end
