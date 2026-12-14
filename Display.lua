local _, P = ...
local marks, plates = {}, {}
local green = {0.14, 0.88, 0.35}
local blue = {0.16, 0.58, 1}
local grey = {0.55, 0.55, 0.55}

local function mark(button, id, kind)
    if not id then return end
    local color
    if P.state(id) == "已跳过" then color = grey
    elseif P.wanted[kind][id] then color = green
    elseif kind == "accept" and P.future(id) then color = blue end
    if not color then return end
    local m = marks[button]
    if not m then
        m = {fill=button:CreateTexture(nil, "BACKGROUND"), edge=button:CreateTexture(nil, "OVERLAY")}
        m.fill:SetAllPoints(button)
        m.edge:SetWidth(4)
        m.edge:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 0)
        m.edge:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", -4, 0)
        marks[button] = m
    end
    m.fill:SetColorTexture(color[1], color[2], color[3], .28)
    m.edge:SetColorTexture(color[1], color[2], color[3], 1)
    m.fill:Show()
    m.edge:Show()
end

function P.highlight()
    for _, m in pairs(marks) do m.fill:Hide() m.edge:Hide() end
    local panel = GossipFrame and GossipFrame.GreetingPanel
    if panel and panel:IsVisible() and panel.ScrollBox then
        for _, b in ipairs(panel.ScrollBox:GetFrames() or {}) do
            local d = b.GetElementData and b:GetElementData() or b.elementData
            if d and d.info then
                if d.availableQuestButton then mark(b,d.info.questID,"accept")
                elseif d.activeQuestButton then mark(b,d.info.questID,"turnin") end
            end
        end
    end
    local q = QuestFrameGreetingPanel
    if q and q:IsVisible() and q.titleButtonPool then
        for b in q.titleButtonPool:EnumerateActive() do
            local i = b:GetID()
            if b.isActive == 1 then
                mark(b, GetActiveQuestID(i), "turnin")
            else
                mark(b, select(5, GetAvailableQuestInfo(i)), "accept")
            end
        end
    end
end

function P.plate(unit, remove)
    local label = plates[unit]
    if label then label:Hide() end
    if remove then plates[unit] = nil return end
    plates[unit] = label or false
    if not C_NamePlate or not UnitExists(unit) or UnitIsPlayer(unit) then return end
    local guid = UnitGUID(unit)
    local id = guid and select(6, strsplit("-", guid))
    if not P.targets[id] and not P.targets[UnitName(unit)] then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or plate:IsForbidden() then return end
    label = P.labels[plate]
    if not label then
        label = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("BOTTOM", plate, "TOP", 0, 3)
        label:SetText("|cff62ff99◆ RXP|r")
        P.labels[plate] = label
    end
    label:Show()
    plates[unit] = label
end

local function clickRow(self, button)
    if not self.id then return end
    if button == "RightButton" then
        if P.state(self.id) == "已跳过" then P.restore(self.id)
        else P.skip(self.id) end
    end
end

local function createPanel()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(292, 50)
    f:SetPoint("RIGHT", UIParent, "RIGHT", -45, 40)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.025,.047,.07,.89)
    local header = CreateFrame("Button", nil, f)
    header:SetPoint("TOPLEFT")
    header:SetSize(292,28)
    header:SetNormalFontObject(GameFontNormal)
    header:SetScript("OnClick", function()
        P.fold = not P.fold
        P.display()
    end)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    f.header, f.buttons = header, {}
    P.panel = f
end

local labels = {accept="接", complete="做", turnin="交"}
local function render(f, i, row)
    local b = f.buttons[i]
    if not b then
        b = CreateFrame("Button",nil,f)
        b:SetPoint("TOPLEFT",10,-28-(i-1)*24)
        b:SetSize(272,24)
        b:RegisterForClicks("RightButtonUp")
        b:SetScript("OnClick",clickRow)
        b:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight")
        b.title = b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        b.title:SetPoint("LEFT")
        b.title:SetWidth(150)
        b.title:SetJustifyH("LEFT")
        b.title:SetWordWrap(false)
        b.status = b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        b.status:SetPoint("RIGHT")
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:SetText(P.name(self.id) .. "  #" .. self.id)
            local r = P.db[self.id]
            if r and r.step then GameTooltip:AddLine((r.guide or "") .. " · 第" .. r.step .. "步") end
            if P.state(self.id) == "已跳过" then GameTooltip:AddLine("右键恢复提醒，不回退攻略")
            elseif not P.onQuest(self.id) then GameTooltip:AddLine("右键跳过该任务及后续同 ID 目标") end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        f.buttons[i] = b
    end
    b.id = row.id
    b.title:SetText(labels[row.tag] .. "  " .. P.name(row.id))
    local color = row.state=="已跳过" and "999999" or
        (row.state=="可交付" or (row.state=="未接取" and row.tag=="accept")) and "55edaa" or "ffc164"
    b.status:SetText("|cff"..color..row.state.."|r")
    b:Show()
end

function P.display()
    P.highlight()
    for unit in pairs(plates) do P.plate(unit) end
    if not P.panel then createPanel() end
    local f = P.panel
    local n, skipped = 0, 0
    for _, row in ipairs(P.rows) do
        if row.state=="已跳过" then skipped=skipped+1 end
        if not P.fold or row.state ~= "已跳过" then
            n=n+1
            render(f,n,row)
        end
    end
    for i=n+1,#f.buttons do f.buttons[i]:Hide() end
    f.header:SetText("RXP+   第 "..P.index.." 步     已跳过 "..skipped..(P.fold and "  +" or "  −"))
    f:SetHeight(n*24+34)
    f:SetShown(not RXPPlusDB.hidden and #P.rows>0)
end
