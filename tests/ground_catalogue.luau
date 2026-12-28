local Ground=require("ground_catalogue")
local C,M=require("rts_catalogue"),require("rts_transport")
local calls=fake.unitsCalls
local all=Ground.rows("All factions")
local ids,variants={},0
assert(#all==15)
for _,row in all do
    assert(not ids[row.model] and #row.model==18 and row.model:match("^0x[0-9A-F]+$"))
    ids[row.model]=row.key
    if row.preset then
        assert(row.preset>0 and row.preset<=4294967295 and row.preset%1==0)
        variants+=1
    end
    if row.key=="shuttle" then
        assert(row.supported and Ground.spawnModel(row.key)==M.model)
    else
        row.supported=true
        assert(not Ground.spawnModel(row.key) and not Ground.spawnModel(row.model))
    end
end
assert(variants==5 and not Ground.spawnModel("unknown") and not Ground.spawnModel("Shuttle"))
assert(#Ground.rows("missing")==0 and #Ground.rows("SWAT")==2)
for _,collection in C.collections do
    local rows=Ground.rows(collection.name)
    assert(rows[1].supported and #rows>=2)
    for i=2,#rows do assert(not rows[i].supported) end
end
assert(#Ground.rows("Police")==5 and Ground.rows("Police","RIOT")[1].faction=="SWAT")
assert(#Ground.rows("Police","primo")==0 and Ground.rows("Dealer","Primo")[1].faction=="Dealer")
assert(#Ground.rows("All factions","[")==0 and fake.unitsCalls==calls)
print("PASS P3 ground catalogue filters 15 distinct model IDs and five separate presets with only the original Shuttle deployable")
