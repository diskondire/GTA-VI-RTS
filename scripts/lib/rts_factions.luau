-- Editor-side diplomacy. Only the infantry bridge writes native relationships.
-- Values follow eAcquaintanceType on 1.0.2.1: respect, ignore and hate.
local Factions={names={"Blue","Red","Green","Violet"}}

local function valid(side)
    return type(side)=="number" and side>=1 and side<=4 and side%1==0
end

-- Store each pair once so the two directions cannot disagree.
local function pair(a,b)
    return if a<b then a*10+b else b*10+a
end

function Factions.get(r,a,b)
    if not valid(a) or not valid(b) then return 3 end
    if a==b then return 1 end
    local level=r.relations and r.relations[pair(a,b)]
    if level==nil then return 5 end
    return if level==1 or level==5 then level else 3
end

-- Legacy diagnostic sessions can still exercise explicit start/stop.
-- The ordinary F2 editor accepts live orders and reinforcements.
function Factions.locked(r)
    return r.fighting and not r.automatic
end

function Factions.set(r,a,b,level)
    if Factions.locked(r) or r.cleaning or not valid(a) or not valid(b) or a==b then return false end
    if level~=1 and level~=3 and level~=5 then return false end
    r.relations=r.relations or {}
    r.relations[pair(a,b)]=level
    return true
end

-- Factions 1..4, free fire 5..8, responding officers 9, Rampage 10..13.
-- Every private group respects all variants of its own faction.
function Factions.groupIndex(u)
    return u.side+(if u.rampage then 9 elseif u.freeFire then 4 else 0)
end
function Factions.side(index)
    return if index>=10 then index-9 else (index-1)%4+1
end
function Factions.level(r,a,b)
    if a==9 or b==9 then
        return if a==b then 1 elseif math.max(a,b)>=10 then 5 else 3
    end
    local one,two=Factions.side(a),Factions.side(b)
    if one==two then return 1 end
    if a>4 then return 5 end
    return Factions.get(r,one,two)
end

function Factions.hostile(r,u,side)
    return side~=u.side and (u.freeFire==true or Factions.get(r,u.side,side)==5)
end

function Factions.alive(u)
    return u.ready and not u.dead and not u.gone and u.pos~=nil
end

function Factions.totals(r)
    local totals={0,0,0,0}
    for _,u in r.units do
        if Factions.alive(u) and totals[u.side] then totals[u.side]+=1 end
    end
    return totals
end

-- A battle needs a surviving hostile pair. Optionally collect the participants
-- once at the start so neutral observers never decide the result.
function Factions.hasEnemies(r,totals,participants)
    totals=totals or Factions.totals(r)
    local found=false
    local aggressive={}
    for _,u in r.units or {} do
        if u.freeFire and Factions.alive(u) then aggressive[u.side]=true end
    end
    for a=1,3 do
        if totals[a]==0 then continue end
        for b=a+1,4 do
            if totals[b]>0 and (aggressive[a] or aggressive[b] or Factions.get(r,a,b)==5) then
                if not participants then return true end
                participants[a],participants[b]=true,true
                found=true
            end
        end
    end
    return found
end

return Factions
