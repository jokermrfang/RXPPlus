local _, P = ...
P.labels, P.names, P.fold = {}, {}, true
local frame = CreateFrame("Frame")
local offered, npc, ready = {}, nil, false
local accepted = {}
function P.say(text) print("|cff52e8bbRXP+|r  "..text) end

function P.refresh()
    if not ready or not RXP or not RXP.RXPFrame or not RXPCData then return end
    P.scan()
    P.display()
end

local function offer(id,title)
    if not id then return end
    P.names[id] = title
    if P.wanted.accept[id] then offered[id] = P.index end
end

local function open(event)
    P.refresh()
    if not P.wanted then return end
    npc = UnitName("npc") or "当前 NPC"
    if event=="GOSSIP_SHOW" then
        for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do offer(q.questID,q.title) end
    elseif event=="QUEST_GREETING" then
        for i=1,GetNumAvailableQuests() do offer(select(5,GetAvailableQuestInfo(i)),GetAvailableTitle(i)) end
    else
        offer(GetQuestID(),GetTitleText())
    end
end

local function close()
    if not next(offered) then return end
    local snapshot, name, started = offered, npc, GetTime()
    offered = {}
    C_Timer.After(.7,function()
        local missing = {}
        for id, step in pairs(snapshot) do
            if not offered[id] and (not accepted[id] or accepted[id]<started)
                and not P.onQuest(id) and not C_QuestLog.IsQuestFlaggedCompleted(id)
                and P.state(id)~="已跳过" then
                table.insert(missing,P.name(id).." (#"..id..")")
                P.record(id,"疑似漏接",step)
            end
        end
        if #missing>0 then
            local _, n = C_QuestLog.GetNumQuestLogEntries()
            local full = n and n>=C_QuestLog.GetMaxNumQuestsCanAccept()
            P.say(name.." 尚未接取 "..table.concat(missing,"、")..(full and " · 任务日志已满" or ""))
        end
    end)
end

local function eventHandler(_,event,a,b)
    if event=="PLAYER_LOGIN" then
        RXPPlusDB = RXPPlusDB or {}
        RXPPlusDB.history = RXPPlusDB.history or {}
        P.db, ready = RXPPlusDB.history, true
        P.refresh()
        C_Timer.NewTicker(.4,P.refresh)
        C_Timer.NewTicker(1,P.routes)
        return
    end
    if not ready then return end
    if event=="GOSSIP_SHOW" or event=="QUEST_GREETING" or event=="QUEST_DETAIL" then
        open(event)
    elseif event=="GOSSIP_CLOSED" or event=="QUEST_FINISHED" then
        close()
    elseif event=="QUEST_ACCEPTED" then
        local id = type(b)=="number" and b or a
        offered[id] = nil
        accepted[id] = GetTime()
        P.record(id,"已接取",P.index)
    elseif event=="QUEST_TURNED_IN" then
        P.record(a,"已交付",P.index)
    elseif event=="QUEST_REMOVED" then
        C_Timer.After(.6,function()
            if not P.onQuest(a) and P.state(a)~="已交付" and P.state(a)~="已跳过" then
                P.record(a,"已移出日志",P.index)
            end
        end)
    elseif event=="NAME_PLATE_UNIT_ADDED" or event=="NAME_PLATE_UNIT_REMOVED" then
        if P.targets then P.plate(a,event=="NAME_PLATE_UNIT_REMOVED") end
    end
end

for _, name in ipairs({"PLAYER_LOGIN","GOSSIP_SHOW","GOSSIP_CLOSED","QUEST_GREETING",
    "QUEST_DETAIL","QUEST_FINISHED","QUEST_ACCEPTED","QUEST_TURNED_IN","QUEST_REMOVED",
    "NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED"}) do
    frame:RegisterEvent(name)
end
frame:SetScript("OnEvent",eventHandler)

SLASH_RXPPLUS1 = "/rxpp"
SlashCmdList.RXPPLUS = function(text)
    local cmd,id = text:match("^%s*(%S*)%s*(%d*)%s*$")
    id = tonumber(id)
    if cmd=="skip" and id and id>0 then P.skip(id)
    elseif cmd=="restore" and id and id>0 then P.restore(id)
    elseif cmd=="panel" then RXPPlusDB.hidden = not RXPPlusDB.hidden P.refresh()
    elseif cmd=="route" then
        RXPPlusDB.noRoute = not RXPPlusDB.noRoute
        P.routes()
        P.say(RXPPlusDB.noRoute and "路线已关闭" or "路线已开启，需要 PathLab")
    elseif cmd=="history" then
        local n=0
        for q,r in pairs(P.db) do
            if r.state=="已跳过" or r.state=="疑似漏接" or r.state=="已移出日志" then
                P.say(("%s #%d · %s · %s 第%s步"):format(P.name(q),q,r.state,r.guide or "",r.step or "?"))
                n=n+1
            end
        end
        if n==0 then P.say("暂无跳过或漏接记录") end
    else
        P.say("/rxpp panel 显隐面板  |  route 切换路线  |  history 查看记录")
        P.say("/rxpp skip 任务ID 跳过  |  restore 任务ID 恢复")
    end
end
