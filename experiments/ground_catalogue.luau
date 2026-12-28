-- GTA VI 1.0.2.1. Verified identifiers only, not verified spawn recipes.
-- Model keys and string u64s come from the VISE catalogue, checked with
-- ViseHelpers.model_hash64. Presets are a separate unsigned 32-bit field.
-- The faction associations are proposed filters, independent of command side.
local Motor=require("rts_transport")
local Ground={}
local models={
    shuttle="0xC38702A78B32861B", -- vise-validate: model-hash
    stanierg2="0xBF0A70C52349C98F", -- vise-validate: model-hash
    buffalo6="0x006FB8715D528CAE", -- vise-validate: model-hash
    granger="0x1226EFAFEE3CCE80", -- vise-validate: model-hash
    riot="0x0BB9FDEFC4BDE3DB", -- vise-validate: model-hash
    stockade="0xBD6121AD56729DC4", -- vise-validate: model-hash
    speedo="0xFBE64412FD712CE6", -- vise-validate: model-hash
    primo="0x334A71C4C0F2E29E", -- vise-validate: model-hash
    cavalcade3="0xE10EC77986103679", -- vise-validate: model-hash
    sandking_4dr="0x5414B212485DF7C9", -- vise-validate: model-hash
    kamacho="0x42DC813EB4C33611", -- vise-validate: model-hash
    rancher="0xFDC2384703533C75", -- vise-validate: model-hash
    mesa="0xBFB1B6CF400D352A", -- vise-validate: model-hash
    bison="0x81BDC927EE9C8D03", -- vise-validate: model-hash
    bobcatxl="0x5003005B5D442414", -- vise-validate: model-hash
}
local catalogue={
    {"Shared","shuttle","Vapid Shuttle"},
    {"Police","stanierg2","Police Stanier G2 1",0x8BDE041C},
    {"Police","buffalo6","Police Buffalo 1",0x845C4327},
    {"Police","granger","Police Granger",0xF6263CCA},
    {"SWAT","riot","Police Riot 1",0x0948AC66},
    {"Security","stockade","Gruppe Sechs Stockade",0x526BC3A0},
    {"Security","speedo","Vapid Speedo"},
    {"Mafia","primo","Albany Primo"},
    {"Mafia","cavalcade3","Albany Cavalcade XL"},
    {"Dealer","primo","Albany Primo"},
    {"Cartel","sandking_4dr","Vapid Sandking XL"},
    {"Cartel","kamacho","Canis Kamacho"},
    {"Rangers","rancher","Declasse Rancher"},
    {"Rangers","mesa","Canis Mesa"},
    {"Kingfishers","bison","Bravado Bison"},
    {"Kingfishers","bobcatxl","Declasse Bobcat XL"},
}

-- Police includes SWAT in the existing browser. A dedicated SWAT filter
-- is also available for the planning harness. No live roster is accepted.
function Ground.rows(filter,query)
    local result={}
    local known=filter=="All factions"
    for _,item in catalogue do if item[1]==filter then known=true break end end
    if not known then return result end
    local seen={}
    for _,item in catalogue do
        local faction,key,label,preset=table.unpack(item)
        if seen[key] or (filter~="All factions" and faction~="Shared" and filter~=faction
            and not (filter=="Police" and faction=="SWAT")) then continue end
        if query and not string.find(string.lower(faction.." "..key.." "..label),string.lower(query),1,true) then continue end
        seen[key]=true
        table.insert(result,{key=key,label=label,model=models[key],preset=preset,faction=faction,
            supported=key=="shuttle" and models[key]==Motor.model})
    end
    return result
end

-- No candidate can bypass the existing tracked vehicle allowlist.
function Ground.spawnModel(key)
    if key=="shuttle" and models.shuttle==Motor.model then return Motor.model end
end

return Ground
