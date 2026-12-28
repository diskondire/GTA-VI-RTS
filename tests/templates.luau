do
    local C=modules.rts_catalogue
    local function storage(squads)
        local db={squads=squads,preferences={untouched=true}}
        local api={writes=0}
        function api.get(key)
            assert(key=="squads")
            return db[key]
        end
        function api.set(key,value)
            api.writes+=1
            assert(key=="squads" and value~=nil)
            db[key]=value
            return true
        end
        return api,db
    end

    local function draft(slot,name)
        return {slot=slot,name=name,count=3,formation="Wedge",members={
            {role=8,gun=4},{role=3,gun=2,armor=25},{role=2,gun=1,armor=0},
        }}
    end

    do
        local api,db=storage()
        local store=C.open(api)
        local c=C.new(store)
        assert(not next(c.saved) and api.writes==0 and not store.warning and c.store==store)
        c.side=4 C.browse(c,2,3)
        local d=draft(9,"  Air 9 ")
        assert(C.squadName(c,d)=="  Air 9 " and C.save(c,d))
        local saved=c.saved[9]
        assert(saved[2]=="Air 9" and saved[1]=="saved9" and not c.saved[1] and c.side==4 and c.collection==1)
        local file=db.squads
        assert(api.writes==1 and db.preferences.untouched and file.version==2 and not file.slots.Alpha)
        local team=file.slots.India
        assert(team.formation=="Wedge" and team.name=="Air 9" and #team.members==3 and not team.side)
        assert(team.members[1].role=="Trail ranger" and team.members[1].gun=="Duke 556" and team.members[1].armor=="Stock")
        assert(team.members[2].armor==25 and team.members[3].armor==0)
        d.members[2].role=12
        assert(team.members[2].role=="SWAT" and saved.composition.members[2].role==3)

        -- Simulate a fresh VM. Reopening F2 shares the shelf, reopening storage
        -- decodes a new shelf. Neither operation writes the library.
        assert(C.new(store).saved==c.saved)
        c=C.new(C.open(api))
        assert(not c.store.warning and c.saved[9]~=saved and api.writes==1)
        C.browse(c,2,2,nil,true)
        c.index=#C.templates+9
        for _,query in {"AIR9","India","Duke556","Wedge","PD90"} do
            c.query=query
            local rows,selected=C.rows(c,{})
            assert(#rows==1 and rows[1]==selected and selected.name=="Air 9")
        end
        d=C.draft(c,{gun=1})
        assert(d.slot==9 and C.squadName(c,d)=="Air 9" and d.formation=="Wedge" and d.count==3)
        assert(d.members[1].armor==nil and d.members[3].armor==0)
        c.matchup[2]=c.index
        local kits=C.battleKits(c,2,{gun=1})
        d.name,d.members[1].role="Watch 4",2
        assert(C.save(c,d))
        assert(kits[1].role==8 and C.battleKits(c,2,{})[1].role==2 and file.slots.India.name=="Air 9")
        local options=C.lineups(c,2)
        assert(options[#options][2]=="Watch 4" and options[#options][3])
        print("PASS named squads survive a fresh storage read with sparse slots, stock and zero armor, independent kits and stable lineup IDs")
    end

    do
        local api,db=storage()
        local c=C.new(C.open(api))
        for i,label in C.slots do
            local d=draft(i,string.format("TEAM %02d",i))
            d.count,d.formation=5,C.formations[(i-1)%4+1]
            for j=1,5 do
                d.members[j]={role=(i*5+j)%24+1,gun=(i*5+j)%6+1,armor=(j-1)*25}
            end
            assert(C.save(c,d))
            assert(db.squads.slots[label].name==d.name)
            assert(c.offset==math.max(0,math.ceil((i-6)/2)*2) and c.index==#C.templates+i)
        end
        assert(#C.slots==9 and #C.lineups(c,1)==27)
        local function nodes(t,depth)
            assert(depth<=8)
            if type(t)~="table" then return 1 end
            local count,array,object=1,0,0
            for k,v in t do
                if type(k)=="number" then array+=1 else object+=1 end
                count+=nodes(v,depth+1)
            end
            assert(array==0 or object==0 and array==#t)
            return count
        end
        assert(nodes(db.squads,0)<=1024)
        local again=C.new(C.open(api))
        assert(api.writes==9 and not again.store.warning)
        for i=1,9 do
            local before,after=c.saved[i].composition,again.saved[i].composition
            assert(before.name==after.name and before.formation==after.formation)
            for j=1,5 do
                local a,b=before.members[j],after.members[j]
                assert(a.role==b.role and a.gun==b.gun and a.armor==b.armor)
            end
        end
        print("PASS full nine-slot shelf fits VISE table shape and node limits, reveals each saved row and round-trips every kit")
    end

    do
        local api,db=storage()
        local c=C.new(C.open(api))
        assert(C.save(c,draft(1,"Cold Fire")))
        local original=db.squads
        for _,name in {"cold  FIRE","Alpha","LOADOUT","line\nbreak","Too many letters","U-1","X!","~r~RED","\0",false,1,{}} do
            local ok,why=C.save(c,draft(2,name))
            assert(not ok and (why=="Invalid name" or why=="Name in use"))
        end
        for _,change in {{"role",0},{"role",3.5},{"armor",true},{"armor",10},{"armor",101},{"gun","1"},{"gun",0/0}} do
            local d=draft(2)
            d.members[2][change[1]]=change[2]
            assert(not C.save(c,d))
        end
        assert(not C.save(c,nil) and not C.save(c,{}) and not C.save(c,draft(10)))
        assert(api.writes==1 and db.squads==original and not c.saved[2])
        assert(C.save(c,draft(2,"  ")) and c.saved[2][2]=="Bravo")
        assert(C.save(c,draft(1)) and c.saved[1][2]=="Cold Fire")
        assert(C.save(c,draft(1,"")) and c.saved[1][2]=="Alpha")
        print("PASS template validation rejects conflicting names, invalid characters and malformed kits before storage")
    end

    do
        local legacy={version=1,slots={Charlie={formation="Line",members=draft(3).members}}}
        local api,db=storage(legacy)
        local c=C.new(C.open(api))
        assert(c.saved[3][2]=="Charlie" and not c.saved[1] and api.writes==0 and not c.store.warning)
        local save=api.set
        api.set=function() return false end
        assert(not C.save(c,draft(1)) and db.squads==legacy and not c.saved[1])
        api.set=save
        assert(C.save(c,draft(1)))
        local data=db.squads.slots.Charlie
        assert(db.squads.version==2 and data.name=="Charlie" and data.formation=="Line")
        assert(data.members[1].role=="Trail ranger" and data.members[1].armor=="Stock")
        assert(data.members[3].armor==0 and legacy.version==1 and legacy.slots.Charlie.members[1].role==8)
        assert(C.open(api).squads[3].composition.members[2].gun==2)
        print("PASS v1 three-slot import converts only on a successful explicit save, preserving earlier recipes")
    end

    do
        local good={name="Spears",formation="Block",members={
            {role="Police",gun="K17",armor=0},{role="SWAT",gun="PD-90",armor="Stock"}}}
        local function protected(raw,partial)
            local api,db=storage(raw)
            local c=C.new(C.open(api))
            assert(c.store.warning and c.store.readonly)
            assert(not C.save(c,draft(2)) and db.squads==raw and api.writes==0)
            if partial then
                assert(c.saved[1][2]=="Spears" and not c.saved[2] and not c.saved[3])
                c.matchup[1]=#C.templates+1
                assert(C.battleKits(c,1,{})[2].role==3)
            end
        end
        for _,raw in {false,"bad",{},1,{version="2",slots={}},{version=3,slots={Alpha=good}},
            {version=2,slots=false},{version=2,slots={},extra=true},{version=1,slots={India=good}}} do
            protected(raw)
        end
        for _,bad in {42,false,{},good,{name="Other",formation="Circle",members=good.members},
            {name="Other",formation="Line",extra=true,members=good.members},
            {name="Other",formation="Line",members={[1]=good.members[1],[3]=good.members[2]}},
            {name="Other",formation="Line",members={{role="Police",gun="K17"},good.members[2]}},
            {name="Other",formation="Line",members={{role="Gone",gun="K17",armor=0},good.members[2]}},
            {name="Other",formation="Line",members={{role="Police",gun="K17",armor=0,side=1},good.members[2]}}} do
            protected({version=2,slots={Alpha=good,Charlie=bad}},true)
        end
        protected({version=2,slots={Alpha=good,Unknown=good}},true)
        local missing=C.new(C.open(nil))
        assert(not C.save(missing,draft(1)))
        local null=C.new(C.open({get=function() return nil end,keys=function() return {"squads"} end}))
        assert(null.store.warning=="Check squad data")
        print("PASS corrupt, null, unknown and unsupported templates remain read-only while valid siblings stay usable")
    end

    do
        local api,db=storage()
        local save,read=api.set,api.get
        local c=C.new(C.open(api))
        assert(C.save(c,draft(1,"Original")))
        local first,original=c.saved[1],db.squads
        local replacement=draft(1,"Updated")
        api.get=function() error("read denied") end
        assert(C.open(api).warning=="Storage unavailable" and not C.save(c,replacement))
        api.get=read
        for _,action in {function() error("write denied") end,function() return false end,function() end} do
            api.set=action
            local ok,why=C.save(c,replacement)
            assert(not ok and why=="Save failed" and c.saved[1]==first and db.squads==original)
        end
        api.set=save
        assert(C.save(c,replacement) and not c.store.warning)
        db.squads.slots.Alpha.name="Elsewhere"
        assert(not C.save(c,draft(2)) and c.store.warning=="Squads changed" and api.writes==2)
        assert(c.saved[1][2]=="Updated" and db.squads.slots.Alpha.name=="Elsewhere")
        local fresh=C.new(C.open(api))
        api.set=function() return true end
        assert(not C.save(fresh,replacement) and fresh.store.readonly and fresh.saved[1][2]=="Elsewhere")
        print("PASS storage read, write, readback and concurrent-edit failures preserve the previous shelf")
    end

    local E,Hud=modules.rts_editor,modules.rts_hud
    local function builder(api)
        local r=modules.rts_roster.new()
        local s={u=0.5,v=0.5}
        Hud.init(s,C.open(api))
        C.browse(s.catalog,2,1,nil,true)
        local function use(action) E.action(s,r,{},action) end
        local function typeName(text)
            use("draftName")
            for i=1,#text do E.nameKey(s,text:byte(i)) end
        end
        return s,r,use,typeName
    end

    do
        local api,db=storage()
        local s,r,use,typeName=builder(api)
        local c=s.catalog
        assert(C.save(c,draft(8,"Sky 8")) and C.save(c,draft(5,"Spear 5")))
        local old=c.saved[5]
        E.open(s,r,{},"builder")
        local e=s.edit
        local d=e.draft
        assert(d.slot==5)
        use("saveSquad") assert(e.replace==old)
        use("draftName")
        assert(not e.replace and s.typing=="name" and e.nameSelected and e.nameText=="Spear 5")
        use(nil) E.nameKey(s,0xBC) E.nameKey(s,0xBE)
        assert(e.nameSelected and s.typing=="name" and c.query=="")
        E.nameKey(s,65) E.nameKey(s,27)
        assert(not s.typing and s.edit==e and not d.name and C.squadName(c,d)=="Spear 5")
        typeName("TEAM 1234567890")
        assert(e.nameText=="TEAM 1234567" and #e.nameText==C.nameLimit)
        E.nameKey(s,8) E.nameKey(s,13)
        assert(not s.typing and d.name=="TEAM 123456" and s.edit==e and api.writes==2)
        use("saveSquad") use("draftNext")
        assert(d.slot==8 and d.name=="TEAM 123456" and not e.replace)
        use("draftNext") use("draftSlot1") -- Ignore disabled or off-page actions.
        assert(d.slot==8)
        use("draftPrev") use("saveSquad") use("draftSlot5")
        assert(d.slot==5 and not e.replace)
        typeName("SKY 8") use("saveSquad")
        assert(e.replace==old and not s.typing and c.saved[5]==old)
        use("saveSquad")
        assert(e.notice=="Name in use" and not e.replace and c.saved[5]==old and api.writes==2)
        typeName("NEW FIVE") use("draftGun3")
        assert(not s.typing and not e.notice and d.name=="NEW FIVE")
        local write=api.set
        api.set=function() return false end
        use("saveSquad") use("saveSquad")
        assert(e.notice=="Save failed" and not e.replace and c.saved[5]==old and api.writes==2)
        api.set=write
        use("saveSquad")
        assert(e.replace==old and api.writes==2)
        assert(C.save(c,draft(5,"Changed")))
        use("saveSquad") -- Confirm the new occupant again.
        assert(e.replace==c.saved[5] and e.replace~=old and api.writes==3)
        use("saveSquad")
        assert(not s.edit and api.writes==4 and r.status=="Squad saved")
        assert(db.squads.slots.Echo.name=="NEW FIVE" and db.squads.slots.Echo.members[1].gun=="FRA")
        assert(db.squads.slots.Hotel.name=="Sky 8" and c.side==1)
        print("PASS squad name entry, cancellation, length, duplicate and failed saves, paging and exact replacement confirmation")
    end

    do
        local api,db=storage()
        local s,r,use,typeName=builder(api)
        assert(C.save(s.catalog,draft(1,"Custom")))
        E.open(s,r,{},"builder")
        use("draftName") E.nameKey(s,8) E.nameKey(s,13)
        assert(s.edit.draft.name=="" and not s.typing)
        use("saveSquad") use("saveSquad")
        assert(db.squads.slots.Alpha.name=="Alpha")
        for _,exit in {"closeEdit","cleaning","locked","layout"} do
            E.open(s,r,{},"builder")
            typeName("UNSAVED")
            r.cleaning,r.fighting,s.layout=exit=="cleaning",exit=="locked",exit=="layout"
            use(if exit=="closeEdit" then exit else nil)
            assert(not s.edit and not s.typing and api.writes==2)
            r.cleaning,r.fighting,s.layout=nil,false,nil
        end
        print("PASS default slot name restoration and modal input release on cancellation, cleanup, lock and layout")
    end

    do
        local labels={}
        local ui={draw_rect=function() end,budget=function() return 80 end}
        function ui.draw_text_px(x,y,t,size,_,_,_,_,_,align)
            local word=modules.rts_symbols[t]
            local width=if word then word[3]*size/29 else #t*size
            labels[t]={left=x-align*width/2,right=x+(2-align)*width/2,y=y+size/2}
        end
        for _,screen in {{1280,720},{1024,768},{3440,1440}} do
            local w,h=screen[1],screen[2]
            local s,r,use,typeName=builder(storage())
            E.open(s,r,{},"builder")
            use("draftSize5")
            local function check(t,id)
                local label=assert(labels[t],t)
                for _,x in {label.left,label.right} do
                    assert(Hud.hit(s,x/w,label.y/h)==id,"Builder hit mismatch for "..t)
                end
            end
            for page=1,3 do
                local first=(page-1)*3+1
                assert(s.edit.draft.slot==first)
                table.clear(labels)
                Hud.draw(ui,s,r,{},w,h,0,0,0)
                check("BACK",if page==1 then 0 else "draftPrev")
                check("NEXT",if page==3 then 0 else "draftNext")
                check("SAVE","saveSquad")
                for i,label in C.slots do
                    if i>first and i<first+3 then check(label,"draftSlot"..i)
                    elseif i==first then check(label,"draftName")
                    else assert(not labels[label]) end
                end
                if page<3 then use("draftNext") end
            end
            typeName("WWWWWWWWWWWW")
            Hud.draw(ui,s,r,{},w,h,0,0,0)
            local text="WWWWWWWWWWWW_"
            check(text,"draftName") check("12/12","draftName")
            assert(labels[text].right<labels["12/12"].left)
            local api,db=storage({version=9,slots={}})
            s,r,use=builder(api)
            E.open(s,r,{},"builder")
            Hud.draw(ui,s,r,{},w,h,0,0,0)
            check("SAVE",0)
            assert(labels["Read only"] and labels["Newer squad data"])
            use("saveSquad")
            assert(s.edit and api.writes==0 and db.squads.version==9)
        end
        print("PASS three builder pages, custom name and counter boundaries, read-only save guard across three viewport shapes")
    end
end
