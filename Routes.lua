local _, P = ...
local lines, dots, tips = {}, {}, {}
local used, count, lastAlert = 0, 0, {}
local pins, hbd
local special = {jumps={"跳",1,.76,.1}, falls={"落",1,.3,.25}, lifts={"梯",.4,.8,1}}

local function point(map, x, y, kind, world)
    if count >= 128 then return end
    count = count+1
    local f = dots[count]
    if not f then
        f = CreateFrame("Frame",nil,UIParent)
        f.dot = f:CreateTexture(nil,"OVERLAY")
        f.dot:SetAllPoints()
        f.label = f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        f.label:SetPoint("CENTER")
        dots[count] = f
    end
    if kind then
        f:SetSize(16,16)
        f.dot:SetColorTexture(.02,.03,.05,.93)
        f.label:SetText(kind[1])
        f.label:SetTextColor(kind[2],kind[3],kind[4])
    else
        f:SetSize(4,4)
        f.label:SetText("")
        f.dot:SetColorTexture(.1,1,.68,1)
    end
    if world then
        pins:AddWorldMapIconWorld(P,f,map,x,y,HBD_PINS_WORLDMAP_SHOW_CONTINENT)
    else
        pins:AddMinimapIconWorld(P,f,map,x,y,false)
    end
end

local function segment(canvas, zone, a, b)
    if used>=400 then return end
    local x,y = hbd:GetZoneCoordinatesFromWorld(a.x,a.y,zone)
    local u,v = hbd:GetZoneCoordinatesFromWorld(b.x,b.y,zone)
    if not x or not u then return end
    used = used+1
    local l = lines[used] or canvas:CreateLine(nil,"OVERLAY")
    lines[used] = l
    l:SetColorTexture(.12,1,.68,.95)
    l:SetThickness(3)
    l:SetStartPoint("TOPLEFT",canvas,x*canvas:GetWidth(),-y*canvas:GetHeight())
    l:SetEndPoint("TOPLEFT",canvas,u*canvas:GetWidth(),-v*canvas:GetHeight())
    l:Show()
end

local function walk(leg, zone, canvas, px, py)
    local points = leg.points or {}
    for key, style in pairs(special) do
        for _, p in ipairs(leg[key] or {}) do
            point(leg.map,p.x,p.y,style,true)
            point(leg.map,p.x,p.y,style,false)
            local dist = math.sqrt((px-p.x)^2+(py-p.y)^2)
            if dist < 32 then
                local token = key..math.floor(p.x)..","..math.floor(p.y)
                if not lastAlert[token] or GetTime()-lastAlert[token]>30 then
                    lastAlert[token] = GetTime()
                    P.say(("附近 %d 码 · %s"):format(math.floor(dist+.5),tips[key]))
                end
            end
        end
    end
    for i=2,#points do
        local a,b = points[i-1], points[i]
        if canvas then segment(canvas,zone,a,b) end
        local dx,dy = b.x-a.x,b.y-a.y
        local len = math.sqrt(dx*dx+dy*dy)
        if len>0 and count<128 then
            local near = ((px-a.x)*dx+(py-a.y)*dy)/len
            for d=math.max(0,near-165),math.min(len,near+165),7 do
                local x,y = a.x+dx*d/len,a.y+dy*d/len
                if (px-x)^2+(py-y)^2<165^2 then point(leg.map,x,y) end
            end
        end
    end
end

tips = {jumps="跳跃点",falls="落差较大，留意血量",lifts="电梯"}
function P.routes()
    if not LibStub then return end
    pins = pins or LibStub("HereBeDragons-Pins-2.0",true)
    hbd = hbd or LibStub("HereBeDragons-2.0",true)
    if not pins or not hbd then return end
    if count>0 then
        pins:RemoveAllMinimapIcons(P)
        pins:RemoveAllWorldMapIcons(P)
    end
    for i=1,used do lines[i]:Hide() end
    used,count = 0,0
    if RXPPlusDB.noRoute or not PathlabAPI or not PathlabAPI.GetRoute then return end
    local route = PathlabAPI.GetRoute()
    if not route then return end
    local px, py, map = hbd:GetPlayerWorldPosition()
    if not px then return end
    local zone = WorldMapFrame:IsShown() and WorldMapFrame:GetMapID()
    local _,_,instance
    if zone then _,_,instance = hbd:GetWorldCoordinatesFromZone(.5,.5,zone) end
    local canvas = instance==map and WorldMapFrame:GetCanvas()
    for _, leg in ipairs(route) do
        if leg.map==map and leg.kind=="walk" then walk(leg,zone,canvas,px,py) end
    end
end
