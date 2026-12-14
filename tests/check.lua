-- Lightweight fixtures for the Forever UI and RXP data models.
local P, held, done, later, messages = {}, {}, {}, {}, {}
local function noop() end
local widget = {}
function widget:Show() self.visible=true end
function widget:Hide() self.visible=false end
function widget:SetScript(k,v) self[k]=v end
function widget:SetText(t) self.text=t end
function widget:SetColorTexture(r,g,b) self.rgb={r,g,b} end
function widget:CreateTexture() self.fill=CreateFrame() return self.fill end
function widget:CreateLine() return CreateFrame() end
widget.CreateFontString=widget.CreateLine
widget.HookScript=widget.SetScript
function CreateFrame()
    return setmetatable({},{__index=function(_,k)
        if widget[k] then return widget[k] end
        if k:match("^Set") or k:match("^Register") or k=="HookScript" then return noop end
    end})
end
C_QuestLog={
    IsOnQuest=function(id) return held[id]~=nil end,
    IsComplete=function(id) return held[id]==true end,
    IsQuestFlaggedCompleted=function(id) return done[id] end,
    GetNumQuestLogEntries=function() return 11,10 end,
    GetMaxNumQuestsCanAccept=function() return 10 end,
}
C_Timer={NewTicker=noop,After=function(_,cb) table.insert(later,cb) end}
function UnitName() return "任务发布者" end
function UnitLevel() return 15 end
function time() return 100 end
function GetTime() return 42 end
local function flush()
    for _,cb in ipairs(later) do cb() end
    later={}
end
local a,b,c={tag="accept",questId=1},{tag="accept",questId=2},{tag="accept",questId=3}
local one={index=1,elements={a,b,{tag="target",targets={"任务发布者"}}}}
local two={index=2,elements={c}}
local t,u={tag="turnin",questId=1},{tag="turnin",questId=2}
local three={index=3,elements={t,u}}
local check=CreateFrame()
a.frame={button=check,element=a}
function check:GetParent() return a.frame end
function check:GetChecked() return self.checked end
RXP={currentGuide={steps={one,two,three}},RXPFrame={activeSteps={one}},settings={profile={enableXpStepSkipping=true}}}
RXPCData={currentStep=1}
SlashCmdList={}
local frame
local create=CreateFrame
for file in io.lines("RXPPlus.toc") do
    if file:match("%.lua$") then
        if file=="Events.lua" then
            CreateFrame=function() frame=create() return frame end
        end
        assert(loadfile(file))("RXPPlus",P)
        CreateFrame=create
    end
end
local function event(...) frame:OnEvent(...) end
P.say=function(t) table.insert(messages,t) end
event("PLAYER_LOGIN")
assert(P.wanted.accept[1] and P.wanted.accept[2] and not P.wanted.accept[3])
assert(P.future(3) and P.targets["任务发布者"])
local buttons, offers = {},{}
for i=1,4 do
    offers[i]={questID=i,title="同名"}
    buttons[i]=create()
    buttons[i].elementData={info=offers[i],availableQuestButton=true}
end
GossipFrame={GreetingPanel={IsVisible=function() return true end, ScrollBox={GetFrames=function() return buttons end}}}
C_GossipInfo={GetAvailableQuests=function() return offers end}
event("GOSSIP_SHOW")
assert(buttons[1].fill.rgb[2]==.88 and buttons[2].fill.visible)
assert(buttons[3].fill.rgb[3]==1 and not buttons[4].fill)
buttons[2].elementData=buttons[4].elementData
P.highlight()
assert(not buttons[2].fill.visible)
event("GOSSIP_CLOSED")
function GetQuestID() return 1 end
function GetTitleText() return "同名" end
event("QUEST_DETAIL")
held[1]=false
event("QUEST_ACCEPTED",1)
event("QUEST_FINISHED")
flush()
assert(#messages==1 and messages[1]:find("#2") and messages[1]:find("已满") and not messages[1]:find("#1"))
assert(P.state(2)=="疑似漏接" and not b.skip)
held[1]=nil
check.checked=true
check:PostClick()
P.refresh()
assert(a.skip and not b.skip and P.state(1)=="已跳过")
check.checked=false
a.skip=nil
check:PostClick()
assert(P.state(1)=="未接取")
SlashCmdList.RXPPLUS("skip 2")
assert(b.skip and not a.skip)
RXPCData.currentStep=3
RXP.RXPFrame.activeSteps={three}
held[1]=true
P.refresh()
assert(u.skip and not t.skip and P.wanted.turnin[1])
local active=create()
active.isActive=1
function active:GetID() return 5 end
function GetActiveQuestID(i) assert(i==5) return 1 end
QuestFrameGreetingPanel={IsVisible=function() return true end,titleButtonPool={
    EnumerateActive=function() return next,{[active]=true},nil end}}
P.highlight()
assert(active.fill.rgb[2]==.88)
SlashCmdList.RXPPLUS("restore 2")
assert(not u.skip and not t.skip)
held[1]=nil
event("QUEST_REMOVED",1)
event("QUEST_TURNED_IN",1)
done[1]=true
flush()
assert(P.db[1].state=="已交付")
two.maxlevel=10
three.elements[3]={tag="turnin",questId=3}
P.refresh()
assert(P.rows[#P.rows].state=="已超出接取步骤等级" and not three.elements[3].skip)
event("QUEST_ACCEPTED",20,2)
assert(P.db[2].state=="已接取")
event("QUEST_REMOVED",2)
flush()
assert(P.db[2].state=="已移出日志")
local pins,drawn=0,0
local hbd={
    GetPlayerWorldPosition=function() return 1,1,0 end,
    GetWorldCoordinatesFromZone=function() return 1,1,0 end,
    GetZoneCoordinatesFromWorld=function(_,x,y) return x/100,y/100 end,
    AddWorldMapIconWorld=function() pins=pins+1 end,
    AddMinimapIconWorld=function() pins=pins+1 end,
    RemoveAllMinimapIcons=function() pins=0 end,RemoveAllWorldMapIcons=noop,
}
function LibStub() return hbd end
local canvas={GetWidth=function() return 800 end,GetHeight=function() return 600 end,
    CreateLine=function() drawn=drawn+1 return create() end}
WorldMapFrame={IsShown=function() return true end,GetMapID=function() return 37 end,GetCanvas=function() return canvas end}
local segment={{x=1,y=1},{x=30,y=30}}
PathlabAPI={GetRoute=function() return {
    {map=0,kind="ride",points=segment},{map=1,kind="walk",points=segment},
    {map=0,kind="walk",points=segment,jumps={{x=8,y=8}}}
} end}
P.routes()
assert(pins>2 and drawn==1 and messages[#messages]:find("跳跃点"))
local n=#messages
P.routes()
assert(#messages==n and drawn==1)
PathlabAPI=nil
P.routes()
assert(pins==0)
print("PASS: quest matching, UI recycling, alerts, skip/restore, event ordering, route rendering")
