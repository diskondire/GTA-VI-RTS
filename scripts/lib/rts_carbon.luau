-- Carbon's only coordinate transform. The play surface uses the reference
-- CSS units. Existing larger editors keep their own 1080-high working area.
local symbols=require("rts_symbols")
local Carbon={}
local function rgb(r,g,b) return {r/255,g/255,b/255} end
Carbon.bg=rgb(12,13,14)
Carbon.panel=rgb(27,29,32)
Carbon.raised=rgb(38,41,44)
Carbon.control=rgb(20,22,25)
Carbon.hover=rgb(52,56,60)
Carbon.border=rgb(78,83,89)
Carbon.white=rgb(240,241,242)
Carbon.dim=rgb(183,188,194)
Carbon.accent=rgb(210,216,222)
Carbon.active=rgb(55,61,67)
Carbon.surface=rgb(21,25,29)
Carbon.marks={rgb(54,184,238),rgb(240,107,108),rgb(114,201,141),rgb(179,154,238)}
Carbon.health=rgb(160,200,149)
Carbon.warning=rgb(237,194,124)

function Carbon.mix(a,b,f)
    return {a[1]+(b[1]-a[1])*f,a[2]+(b[2]-a[2])*f,a[3]+(b[3]-a[3])*f}
end

-- Advances in hundredths of an 18px em. Names and live readbacks are
-- composed from the same two Inter faces as the cached captions. Never
-- treat a squad called "group" or "person" as a named icon.
local function wordKey(label,regular)
    local key=if regular then "~"..label else label
    local e=symbols[key]
    if e and e[5] and not key:match("^g[br]%d+$") then return key end
end

local glyphs={{},{}}
for i,prefix in {"gb","gr"} do
    for code=32,126 do glyphs[i][code]=prefix..code end
end
local function glyph(face,label,i)
    return face[string.byte(label,i)] or face[63]
end

function Carbon.measure(t,size,regular)
    local key=wordKey(t,regular)
    if key then return symbols[key][5]*size/1800 end
    local face=glyphs[if regular then 2 else 1]
    local total=0
    for i=1,#t do total+=symbols[glyph(face,t,i)][5] end
    return total*size/1800
end

-- The sprite renderer supports UVs. The overlay only supports complete
-- PNGs. Static atlas words cost one game sprite regardless of length.
function Carbon.inter(cell,atlas,x,y,label,size,tint,weight,align)
    local regular=weight==1
    local scale=size/18
    local key=atlas and wordKey(label,regular)
    x-=(align or 0)*Carbon.measure(label,size,regular)/2+2*scale
    y-=scale
    if key then
        local e=symbols[key]
        return cell(key,x,y,e[3]*scale,e[4]*scale,tint)
    end
    local face=glyphs[if regular then 2 else 1]
    for i=1,#label do
        local name=glyph(face,label,i)
        local e=symbols[name]
        if string.byte(label,i)~=32 and not cell(name,x,y,e[3]*scale,e[4]*scale,tint) then return false end
        x+=e[5]*scale/100
    end
    return true
end

local function fit(t,size,max,regular)
    local width=Carbon.measure(t,size,regular)
    if width<=max then return t,size end
    local adjusted=math.max(size*0.84,size*max/width)
    if width*adjusted<=max*size+0.01 then return t,adjusted end
    while #t>0 and Carbon.measure(t.."...",adjusted,regular)>max do t=t:sub(1,-2) end
    return t.."...",adjusted
end

-- Prefer a word break. User names can be a single 12-character word.
function Carbon.wrap(t,size,width,regular)
    if Carbon.measure(t,size,regular)<=width then return t end
    local split,blank=1,nil
    for i=1,#t do
        if t:sub(i,i)==" " then blank=i end
        if Carbon.measure(t:sub(1,i),size,regular)>width then break end
        split=i
    end
    if blank and blank>1 then return t:sub(1,blank-1),t:sub(blank+1) end
    return t:sub(1,split),t:sub(split+1)
end

function Carbon.canvas(ui,s,w,h,large,drawer)
    local k=if drawer then math.min(h*0.396/416,w/1100) elseif large then math.min(h/1080,w/1520) else math.min(h/720,w/1100)
    local W,H=w/k,h/k
    local g={k=k,w=W,h=H,areas={},ui=ui}
    local mx,my=s.u*W,s.v*H
    function g.hit(x,y,ww,hh,id)
        local a={x/W,y/H,(x+ww)/W,(y+hh)/H,id or 0}
        table.insert(g.areas,a)
        return mx>=x and mx<=x+ww and my>=y and my<=y+hh,a
    end
    function g.box(x,y,ww,hh,c,a)
        if ww<=0 or hh<=0 then return end
        ui.draw_rect(x*k,y*k,ww*k,hh*k,c[1],c[2],c[3],a or 1)
    end
    function g.text(t,x,y,size,c,align,max,regular)
        local a=align or 1
        if max then t,size=fit(t,size,max,regular) end
        if ui.draw_text_px and ui.draw_text_px(x*k,y*k,t,size*k,c[1],c[2],c[3],1,if regular then 1 else 2,a)~=false then return end
        ui.draw_text((x-a*Carbon.measure(t,size,regular)/2)*k,y*k,t,c[1],c[2],c[3],1)
    end
    function g.plate(key,x,y,ww,hh)
        return ui.plate and ui.plate("p_"..key,x*k,y*k,ww*k,hh*k)
    end
    function g.over(x,y,ww,hh)
        return mx>=x and mx<=x+ww and my>=y and my<=y+hh
    end
    function g.tile(key,x,y,ww,hh)
        return ui.tile and ui.tile(key,x*k,y*k,ww*k,hh*k)
    end
    function g.icon(key,x,y,size,c,fallback)
        if ui.badge and ui.badge(key,x*k,y*k,size*k,{c[1]*255,c[2]*255,c[3]*255,1}) then return end
        if fallback then g.text(fallback,x,y-size*0.45,size*0.75,c) end
    end
    function g.frame(x,y,ww,hh,fill,line)
        g.box(x,y,ww,hh,line or Carbon.border)
        g.box(x+1,y+1,ww-2,hh-2,fill or Carbon.control)
    end
    function g.card(x,y,ww,hh)
        local _,a=g.hit(x,y,ww,hh)
        g.frame(x,y,ww,hh,Carbon.panel)
        return a
    end
    function g.btn(id,x,y,ww,hh,name,active,icon,size)
        local hot=g.hit(x,y,ww,hh,id) and id~=0
        local c=if id==0 then Carbon.dim else Carbon.white
        local fill=if active then Carbon.active elseif hot then Carbon.hover else Carbon.control
        g.frame(x,y,ww,hh,fill,if active or hot then Carbon.accent else Carbon.border)
        local font=size or (if large then 19 else 10)
        local space=0
        if icon then
            local dim=math.min(hh-6,font*1.45)
            space=dim+font*0.5
            local full=math.min(ww-8,Carbon.measure(name,font)+space)
            g.icon(icon,x+(ww-full+dim)/2,y+hh/2,dim,c)
        end
        g.text(name,x+(ww+space)/2,y+(hh-font*1.22)*0.5,font,c,1,ww-8-space)
        return hot
    end
    return g
end

return Carbon
