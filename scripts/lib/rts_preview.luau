-- Read-only placement hint. Only the actual click probes streamed terrain.
local Terrain=require("rts_terrain")
local Preview={}

-- One-based slot, zero-based retry. Both staging and preview use this layout.
function Preview.offset(yaw,index,tries,count,formation)
    local i=index-1
    local across=(i%3-1)*2.25+(if i>=3 then 1.125 else 0)
    local back=if i>=3 then 2.25 else 0
    -- Preserve existing three/five-person layouts. Centre pairs and
    -- four-person blocks, and orient custom formations with the camera.
    if count then
        local right=index-(count+1)/2
        if formation=="Line" then across,back=right*2.25,0
        elseif formation=="Column" then across,back=0,right*2.25
        elseif formation=="Wedge" then
            across=right*2.25
            back=(math.floor(math.abs(right))-math.floor((count-1)/2)/2)*2.25
        elseif count==2 or count==4 then
            across=(i%2-0.5)*2.25
            back=(math.floor(i/2)-(count-2)/4)*2.25
        end
    end
    if tries>0 then
        local shift=(if tries%2==1 then -1 else 1)*2.25*math.ceil(tries/2)
        if formation=="Column" then across+=shift
        elseif count==4 and (not formation or formation=="Block") then
            -- Move outwards to avoid reserving the other row's slot.
            if tries%2==1 then back+=(if i<2 then -1 else 1)*math.abs(shift)
            else across+=(if i%2==0 then -1 else 1)*math.abs(shift) end
        else back+=shift end
    end
    local a,b=math.cos(yaw),math.sin(yaw)
    return a*across+b*back,b*across-a*back
end

-- Keep only the lens calibration. Camera rotation, translation and dolly
-- change the scene every frame but leave these coefficients unchanged.
local function lens(t,w,h)
    local x,_,_,_,_,_,_,depth,offset,u,v,m11,m12,m21,m22,det=Terrain.projectionPlane(t)
    if not x then return end
    local k=depth/offset
    return {w=w,h=h,u=u,v=v,xx=m11*k,xy=m12*k,yx=m21*k,yy=m22*k,det=det*k*k}
end

local base=-math.sin(math.rad(-72))
function Preview.tick(s,t,dt,n,van,formation)
    if not s then return end
    s.preview=nil
    if not n or n<=0 or n>5 or s.layout or s.mapWarning then return end
    local w,h=s.viewportWidth,s.viewportHeight
    if not w or not h then return end
    local p={u=s.u,v=s.v,van=van}
    if n==1 then
        p[1]={u=s.u,v=s.v}
        s.preview=p
        return
    end
    local l=s.previewLens
    if not l or l.w~=w or l.h~=h then
        s.previewWait=(s.previewWait or 0)-dt
        if s.previewWait>0 then return end
        local ok,value=pcall(lens,t,w,h)
        if not ok or not value then s.previewWait=0.25 return end
        l=value
        s.previewLens=l
    end

    -- Intersect the pointer with a horizontal plane through the orbit
    -- target, in camera-relative metres. The real layout aims 0.8 m above
    -- the first hit, then validates each individual placement through LOS.
    local c,d=math.cos(s.pitch),math.sin(s.pitch)
    local du,dv=s.u-l.u,s.v-l.v
    local right=(du*l.yy-dv*l.xy)/l.det
    local up=(dv*l.xx-du*l.yx)/l.det
    local down=-d-up*c
    if down<0.01 then return end
    local arm=math.min(s.height/base,(if s.scout then 100 else 65)/c)
    local rise=-arm*d
    if s.freeCamera then
        -- Free look rotates around the eye, not a fixed ground target.
        local floor=(s.roomView and s.focusZ) or s.surfaceZ or s.z
        rise=(s.focusZ or s.z)-floor-s.height*d/base
    end
    local depth=rise/down
    if depth<0.25 or depth*math.sqrt(1+right*right+up*up)>800 then return end
    for i=1,n do
        -- The layout rotates with the camera. Its zero-yaw offsets are
        -- therefore already expressed in camera right / forward axes.
        local dx,dy=Preview.offset(0,i,0,n,formation)
        local z=depth+dy*c+0.8*d
        if z<=0.2 then continue end
        local r=(right*depth+dx)/z
        local a=(up*depth-dy*d+0.8*c)/z
        local u,v=l.u+l.xx*r+l.xy*a,l.v+l.yx*r+l.yy*a
        if u>=0 and u<=1 and v>=0 and v<=1 then
            table.insert(p,{u=u,v=v})
        end
    end
    s.preview=p
end

local function covered(areas,u,v,rx,ry)
    if not areas then return false end
    for _,a in areas do
        if u+rx>=a[1] and v+ry>=a[2] and u-rx<=a[3] and v-ry<=a[4] then return true end
    end
    return false
end

-- Draw under the panels. Rings mark the expected contact points, with
-- silhouettes above so the cursor does not obscure an individual spawn.
function Preview.draw(g,s,color)
    local p=s.preview
    if not p or not color or p.u~=s.u or p.v~=s.v or covered(s.regions,p.u,p.v,0,0) then return end
    local size=if p.van then 56 elseif #p==1 then 48 else math.clamp(1100/s.height,13,32)
    for i=1,#p do
        local m=p[i]
        local x,y=m.u*g.w,m.v*g.h
        if x<size/2 or x>g.w-size/2 or y<size*1.2 or y>g.h-size/2 then continue end
        if covered(s.regions,m.u,m.v-size*0.4/g.h,size*0.5/g.w,size*0.85/g.h) then continue end
        g.icon("ring",x,y,size,color,"+")
        g.icon(if p.van then "transport" else "person",x,y-size*0.69,size,color,if p.van then "V" else "I")
    end
end

return Preview
