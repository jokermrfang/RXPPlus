local _, P = ...
local log = C_QuestLog
local kinds = {accept=true, complete=true, turnin=true}
local previous, applied, hooked = {}, {}, {}
local cachedGuide, cachedSteps, cachedCount, accepts

function P.id(e)
    if not kinds[e.tag] or not tonumber(e.questId) then return end
    local id = math.abs(tonumber(e.questId))
    if id > 0 then return RXP.GetQuestId and RXP.GetQuestId(id, nil, true) or id end
end

function P.name(id)
    return (log.GetTitleForQuestID and log.GetTitleForQuestID(id)) or
        P.names[id] or ("任务 #" .. id)
end

function P.record(id, state, step)
    if not id or id <= 0 then return end
    local old = P.db[id]
    if old and old.state == state and old.step == step then return end
    P.db[id] = {state=state, step=step, at=time(), guide=RXP.currentGuideName}
end

function P.onQuest(id)
    return log.IsOnQuest(id) or (RXP.IsOnQuest and RXP.IsOnQuest(id))
end

function P.state(id)
    if P.onQuest(id) then
        if log.IsComplete(id) then return "可交付" end
        return "进行中"
    end
    if log.IsQuestFlaggedCompleted(id) then return "已交付" end
    local row = P.db[id]
    return row and row.state or "未接取"
end

function P.skip(id)
    if P.onQuest(id) or log.IsQuestFlaggedCompleted(id) then
        return P.say("任务已接取或已交付，未修改。")
    end
    P.record(id, "已跳过", RXPCData.currentStep)
    P.refresh()
end

function P.restore(id)
    if not P.db[id] or P.db[id].state ~= "已跳过" then return end
    P.db[id] = nil
    P.refresh()
end

-- Observe actual clicks only. RXP also checks boxes on normal completion.
local function trackClick(button)
    local e = button:GetParent().element
    if not e or e.tag ~= "accept" or e.optional or e.completed then return end
    local id = P.id(e)
    if not id or P.onQuest(id) or log.IsQuestFlaggedCompleted(id) then return end
    if button:GetChecked() then
        P.record(id, "已跳过", e.step and e.step.index or P.index)
        applied[e] = id
    elseif P.state(id) == "已跳过" then
        P.db[id], applied[e] = nil, nil
    end
end

local function indexGuide(guide)
    local steps = guide and guide.steps or {}
    if guide == cachedGuide and cachedSteps == steps and cachedCount == #steps then return end
    cachedGuide, cachedSteps, cachedCount, accepts = guide, steps, #steps, {}
    for i, step in ipairs(steps) do
        for _, e in ipairs(step.elements or {}) do
            if e.tag == "accept" then
                local id = P.id(e)
                if id then
                    accepts[id] = accepts[id] or {}
                    table.insert(accepts[id], {index=i, step=step})
                end
            end
        end
    end
end

function P.future(id)
    for _, a in ipairs(accepts[id] or {}) do
        if a.index > P.index and not a.step.completed then return true end
    end
end

local function missingReason(id)
    for _, a in ipairs(accepts[id] or {}) do
        if a.index < P.index then
            local max = tonumber(a.step.maxlevel)
            local settings = RXP.settings and RXP.settings.profile
            if max and settings and settings.enableXpStepSkipping and UnitLevel("player") > max then
                return "已超出接取步骤等级"
            end
            return "未接取 · 第" .. a.index .. "步"
        end
    end
    return "未接取"
end

-- Only suppress individual objectives that the player explicitly skipped.
-- Leave step advancement, other objectives and completion flags to RXP.
local function updateSkips(active)
    local changed
    for e, id in pairs(applied) do
        if not active[e] or P.state(id) ~= "已跳过" then
            if not e.completed then e.skip = nil end
            applied[e], changed = nil, true
        end
    end
    for e,id in pairs(active) do
        if not e.completed and not e.skip and not e.optional and P.state(id) == "已跳过" then
            e.skip, applied[e], changed = true, id, true
        end
    end
    if changed then
        RXP.updateSteps = true
        if RXP.UpdateMap then RXP.UpdateMap() end
    end
end

function P.scan()
    local guide = RXP.currentGuide
    indexGuide(guide)
    P.index = RXPCData.currentStep or 0
    P.wanted, P.targets, P.rows = {accept={},turnin={}}, {}, {}
    local pending, active, seen = {}, {}, {}
    for _, step in ipairs(RXP.RXPFrame.activeSteps or {}) do
        local relevant = false
        for _, e in ipairs(step.elements or {}) do
            local id = P.id(e)
            if id and not e.textOnly and not e.completed then
                active[e] = id
                local button = e.frame and e.frame.button
                if button and not hooked[button] then
                    button:HookScript("PostClick",trackClick)
                    hooked[button] = true
                end
                if e.title and e.title ~= "" then P.names[id] = e.title end
                local state = P.state(id)
                if state == "未接取" and e.tag ~= "accept" then state = missingReason(id) end
                if state ~= "已交付" and (not e.skip or applied[e] or state == "已跳过") then
                    if not seen[id] then
                        table.insert(P.rows, {id=id, state=state, tag=e.tag})
                        seen[id] = true
                    end
                    if state ~= "已跳过" then
                        if e.tag == "accept" and not P.onQuest(id) then
                            P.wanted.accept[id] = true
                            pending[id] = {step=step.index, guide=guide}
                            relevant = true
                        elseif e.tag == "turnin" and state == "可交付" then
                            P.wanted.turnin[id], relevant = true, true
                        end
                    end
                end
            end
        end
        if relevant then
            for _, e in ipairs(step.elements or {}) do
                for _, target in ipairs(e.targets or {}) do
                    P.targets[tostring(target)] = true
                end
            end
        end
    end
    for id, prior in pairs(previous) do
        if not pending[id] and prior.guide == guide and prior.step and P.index > prior.step
            and P.state(id) == "未接取" then
            P.record(id, "疑似漏接", prior.step)
        end
    end
    previous = pending
    updateSkips(active)
end
