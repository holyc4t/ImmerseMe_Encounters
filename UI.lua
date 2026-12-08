-- Original compact fantasy panels using client-supplied fonts and icons.
local _, ns = ...
BINDING_HEADER_IMMERSEME_ENCOUNTERS = "ImmerseMe: Encounters"
BINDING_NAME_IME_DIALOGUE = "Open dialogue compass"
BINDING_NAME_IME_RECENT = "Open encounter journal"
BINDING_NAME_IME_RESPOND = "Show latest unanswered encounter"
local gold, muted, pale = {0.87,0.73,0.44}, {0.65,0.59,0.48}, {0.95,0.89,0.76}
local function tint(f,c) f:SetTextColor(c[1],c[2],c[3]) end
local function text(parent, font, value, color)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormal")
    f:SetText(value or ""); tint(f,color or pale); return f
end
local function skin(frame, r,g,b,a)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=13,
        insets={left=3,right=3,top=3,bottom=3}})
    frame:SetBackdropColor(r or .075,g or .065,b or .047,a or .97)
    frame:SetBackdropBorderColor(.57,.43,.25,1)
end
local function rule(frame, x,y,w)
    local line=frame:CreateTexture(nil,"ARTWORK")
    line:SetColorTexture(.51,.39,.23,.65); line:SetSize(w,1); line:SetPoint("TOPLEFT",x,y)
end
local function button(parent,label,w,h,action)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(w,h); skin(b,.15,.105,.065,1)
    local t=text(b,"GameFontNormalSmall",label,gold); t:SetPoint("CENTER")
    b.label=t
    b:SetScript("OnEnter",function(self)
        self:SetBackdropColor(.29,.20,.10,1); tint(t,pale)
    end)
    b:SetScript("OnLeave",function(self)
        self:SetBackdropColor(.15,.105,.065,1); tint(t,gold)
    end)
    b:SetScript("OnClick",action)
    return b
end
local function panel(key,w,h,point,x,y,title,subtitle)
    local f=CreateFrame("Frame","ImmerseMeEncounters_"..key,UIParent,"BackdropTemplate")
    f:SetSize(w,h); f:SetPoint(point,UIParent,point,x,y); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); skin(f)
    local heading=text(f,"GameFontNormalLarge",title,gold); heading:SetPoint("TOPLEFT",18,-14)
    local sub=text(f,"GameFontHighlightSmall",subtitle,muted); sub:SetPoint("TOPLEFT",19,-36)
    rule(f,15,-54,w-30)
    local close=button(f,"X",23,23,function() f:Hide() end); close:SetPoint("TOPRIGHT",-9,-9)
    local drag=CreateFrame("Frame",nil,f)
    drag:SetPoint("TOPLEFT",9,-4); drag:SetSize(w-44,47); drag:EnableMouse(true); drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() f:StartMoving() end)
    drag:SetScript("OnDragStop",function()
        f:StopMovingOrSizing()
        local cx,cy=f:GetCenter(); local ux,uy=UIParent:GetCenter()
        if cx and ux and ns.db then ns.db.positions[key]={cx-ux,cy-uy} end
    end)
    f:SetScript("OnShow",function()
        if f.appliedPosition then return end
        f.appliedPosition=true
        local pos=ns.db and ns.db.positions[key]
        if type(pos)=="table" and type(pos[1])=="number" and type(pos[2])=="number" then
            f:ClearAllPoints(); f:SetPoint("CENTER",UIParent,"CENTER",pos[1],pos[2])
        end
    end)
    tinsert(UISpecialFrames,f:GetName())
    f:Hide(); return f
end
local function age(e)
    local s=math.max(0,math.floor(GetTime()-e.at))
    return s<60 and (s.."s ago") or (math.floor(s/60).."m ago")
end
local feedback
function ns:ShowFeedback(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffc5a76aEncounters:|r "..msg) end
end
local prompt=panel("Prompt",340,154,"RIGHT",-75,40,"A passing kindness","A moment worth acknowledging")
local icon=prompt:CreateTexture(nil,"ARTWORK"); icon:SetSize(40,40); icon:SetPoint("TOPLEFT",18,-64)
local name=text(prompt,"GameFontNormal","",pale); name:SetPoint("TOPLEFT",68,-64)
name:SetWidth(248); name:SetJustifyH("LEFT"); name:SetWordWrap(false)
local spell=text(prompt,"GameFontHighlightSmall","",muted); spell:SetPoint("TOPLEFT",68,-83)
spell:SetWidth(248); spell:SetJustifyH("LEFT"); spell:SetWordWrap(false)
local timer=prompt:CreateTexture(nil,"ARTWORK"); timer:SetColorTexture(.70,.51,.25,.85); timer:SetSize(306,2); timer:SetPoint("BOTTOMLEFT",17,8)
local journal,dialogue,settings
local function respond(entry, action)
    local ok,msg=ns:Respond(entry,action)
    ns:Feedback(msg)
    if ok and prompt.entry==entry then prompt:Hide(); prompt.entry=nil end
    if journal and journal:IsShown() then ns:RefreshJournal() end
end
for i,item in ipairs({{"Thank","THANK"},{"Bow","BOW"},{"Whisper","whisper"},{"Pass","dismiss"}}) do
    local b=button(prompt,item[1],74,24,function() respond(prompt.entry,item[2]) end)
    b:SetPoint("BOTTOMLEFT",17+(i-1)*77,18)
end
function ns:ShowEncounter(e)
    if not e or self.InCombat() then return end
    prompt.entry=e; prompt.untilTime=GetTime()+self.db.promptSeconds
    name:SetText(e.demo and ("[Preview] "..e.name) or ns.SafeText(e.name))
    spell:SetText(e.spell); icon:SetTexture(e.icon or "Interface\\Icons\\Spell_Holy_WordFortitude")
    timer:SetWidth(306); prompt:SetAlpha(1); prompt:Show()
end
function ns:OnEncounter(e)
    if not prompt:IsShown() then self:ShowEncounter(e) end
    if journal and journal:IsShown() then self:RefreshJournal() end
end
prompt:SetScript("OnUpdate",function(f)
    local left=f.untilTime-GetTime()
    if left<=0 then f:Hide(); f.entry=nil; return end
    timer:SetWidth(math.max(1,306*left/ns.db.promptSeconds))
    f:SetAlpha(math.min(1,left/1.5))
end)
-- Dialogue compass. Choosing a phrase previews it; a separate click sends it.
dialogue=panel("Dialogue",356,342,"CENTER",0,50,"Dialogue compass","Choose your words, then speak.")
local selected
local channel=button(dialogue,"Auto",94,25,function()
    local order={"auto","SAY","PARTY","RAID"}
    for i,v in ipairs(order) do if ns.db.channel==v then ns.db.channel=order[i%#order+1]; break end end
    ns:RefreshDialogue()
end)
channel:SetPoint("TOP",0,-67)
local tone=button(dialogue,"Natural",105,25,function()
    for i,v in ipairs(ns.tones) do if ns.db.tone==v then ns.db.tone=ns.tones[i%#ns.tones+1]; break end end
    ns:RefreshDialogue()
end)
tone:SetPoint("TOPLEFT",15,-67)
local openSettings=button(dialogue,"Settings",77,25,function() dialogue:Hide(); settings:Show(); ns:RefreshSettings() end)
openSettings:SetPoint("TOPRIGHT",-15,-67)
local ring=dialogue:CreateTexture(nil,"BACKGROUND",nil,1); ring:SetTexture("Interface\\AddOns\\ImmerseMe_Encounters\\Media\\compass"); ring:SetSize(206,206); ring:SetPoint("CENTER",0,-4); ring:SetVertexColor(1,1,1,.9)
local center=text(dialogue,"GameFontNormal","SPEAK",gold); center:SetPoint("CENTER",0,-4)
local selections={}
for i,item in ipairs(ns.dialogue) do
    local b=button(dialogue,item.label,72,27,function() selected=item.id; ns:RefreshDialogue() end)
    local glyph=b:CreateTexture(nil,"ARTWORK"); glyph:SetSize(15,15); glyph:SetPoint("LEFT",6,0)
    glyph:SetTexture("Interface\\Icons\\"..item.icon)
    b.label:ClearAllPoints(); b.label:SetPoint("CENTER",7,0)
    local angle=(i-1)*math.pi/4
    b:SetPoint("CENTER",math.sin(angle)*120,math.cos(angle)*65-4)
    selections[item.id]=b
end
local preview=text(dialogue,"GameFontHighlightSmall","Choose a phrase.",pale)
preview:SetPoint("BOTTOM",0,57); preview:SetWidth(318); preview:SetHeight(36); preview:SetJustifyH("CENTER")
local send=button(dialogue,"Speak",120,29,function()
    if not selected then ns:Feedback("Choose a phrase first."); return end
    local ok,msg=ns:SendText(ns:Phrase(selected),ns:Channel())
    ns:Feedback(msg)
    if ok then dialogue:Hide(); selected=nil end
end)
send:SetPoint("BOTTOM",0,17)
function ns:RefreshDialogue()
    tone.label:SetText(self.toneLabels[self.db.tone])
    channel.label:SetText(self.db.channel=="auto" and ("Auto: "..self:Channel()) or self.db.channel)
    preview:SetText(selected and self:Phrase(selected) or "Choose a phrase.")
    for id,b in pairs(selections) do
        b.label:SetText((function()
            for _,item in ipairs(ns.dialogue) do if item.id==id then return item.label end end
        end)())
        if id==selected then
            tint(b.label,pale); b:SetBackdropBorderColor(.92,.72,.39,1)
        else
            tint(b.label,gold); b:SetBackdropBorderColor(.57,.43,.25,1)
        end
    end
end
-- Session-only journal with paging and explicit recipient selection.
journal=panel("Journal",360,340,"CENTER",0,0,"Encounter journal","Faces along the journey")
local page,rows=1,{}
local pageLabel=text(journal,"GameFontHighlightSmall","",muted); pageLabel:SetPoint("BOTTOM",0,20)
local back=button(journal,"Previous",78,24,function() page=math.max(1,page-1); ns:RefreshJournal() end); back:SetPoint("BOTTOMLEFT",16,14)
local nextPage=button(journal,"Next",78,24,function() page=page+1; ns:RefreshJournal() end); nextPage:SetPoint("BOTTOMRIGHT",-16,14)
local empty=text(journal,"GameFontHighlight","No encounters yet.",muted); empty:SetPoint("CENTER")
for i=1,4 do
    local row=CreateFrame("Frame",nil,journal,"BackdropTemplate")
    row:SetSize(328,56); row:SetPoint("TOPLEFT",16,-63-(i-1)*59); skin(row,.11,.09,.06,.75)
    row.who=text(row,"GameFontNormal","",gold); row.who:SetPoint("TOPLEFT",10,-8)
    row.who:SetWidth(236); row.who:SetJustifyH("LEFT"); row.who:SetWordWrap(false)
    row.detail=text(row,"GameFontHighlightSmall","",muted); row.detail:SetPoint("TOPLEFT",10,-27)
    row.detail:SetWidth(236); row.detail:SetJustifyH("LEFT"); row.detail:SetWordWrap(false)
    row.open=button(row,"Reply",64,25,function() if row.entry and row.entry.status=="new" then ns:ShowEncounter(row.entry) end end)
    row.open:SetPoint("RIGHT",-7,0)
    rows[i]=row
end
function ns:RefreshJournal()
    self:Prune()
    local maxPage=math.max(1,math.ceil(#self.history/4)); page=math.min(page,maxPage)
    pageLabel:SetText(page.." / "..maxPage)
    if #self.history==0 then empty:Show() else empty:Hide() end
    for i,row in ipairs(rows) do
        local e=self.history[(page-1)*4+i]
        row.entry=e
        if e then
            row.who:SetText((e.demo and "[Preview] " or "")..ns.SafeText(e.name).."  -  "..age(e))
            row.detail:SetText(e.spell.."  /  "..e.status)
            if e.status=="new" then row.open:Show() else row.open:Hide() end
            row:Show()
        else row:Hide() end
    end
end
-- Compact settings with per-character phrase editing; no dependencies.
settings=panel("Settings",372,342,"CENTER",0,0,"Encounters settings","Personalize how your character speaks.")
local prompts=button(settings,"",164,25,function() ns.db.enabled=not ns.db.enabled; ns:Scan(true); ns:RefreshSettings() end)
prompts:SetPoint("TOPLEFT",15,-67)
local group=button(settings,"",164,25,function() ns.db.includeGroup=not ns.db.includeGroup; ns:Scan(true); ns:RefreshSettings() end)
group:SetPoint("TOPRIGHT",-15,-67)
local duration=button(settings,"",164,25,function()
    local v=ns.db.minDuration; ns.db.minDuration=v<300 and 300 or v<600 and 600 or v<900 and 900 or 60; ns:RefreshSettings()
end); duration:SetPoint("TOPLEFT",15,-100)
local linger=button(settings,"",164,25,function()
    local v=ns.db.promptSeconds; ns.db.promptSeconds=v<14 and 14 or v<20 and 20 or v<30 and 30 or 8; ns:RefreshSettings()
end); linger:SetPoint("TOPRIGHT",-15,-100)
rule(settings,15,-136,342)
local phraseTone=button(settings,"",164,25,function()
    for i,v in ipairs(ns.tones) do if ns.db.tone==v then ns.db.tone=ns.tones[i%#ns.tones+1]; break end end
    ns:RefreshSettings()
end); phraseTone:SetPoint("TOPLEFT",15,-150)
local phraseIndex=1
local phraseIDs={"whisper"}; for _,item in ipairs(ns.dialogue) do phraseIDs[#phraseIDs+1]=item.id end
local phraseChoice=button(settings,"",164,25,function() phraseIndex=phraseIndex%#phraseIDs+1; ns:RefreshSettings() end)
phraseChoice:SetPoint("TOPRIGHT",-15,-150)
local hint=text(settings,"GameFontHighlightSmall","Edit the selected phrase, then Save or Reset.",muted); hint:SetPoint("TOPLEFT",16,-187)
local edit=CreateFrame("EditBox",nil,settings,"InputBoxTemplate"); edit:SetSize(332,30); edit:SetPoint("TOPLEFT",19,-208); edit:SetAutoFocus(false); edit:SetMaxLetters(255); edit:SetFontObject("ChatFontNormal")
edit:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
local save=button(settings,"Save phrase",104,25,function()
    local value=edit:GetText()
    if #value<1 or #value>255 or value:find("[|%c]") then ns:Feedback("Use plain text, up to 255 bytes."); return end
    ns.db.phrases[ns.db.tone..":"..phraseIDs[phraseIndex]]=value; edit:ClearFocus(); ns:RefreshSettings(); ns:Feedback("Phrase saved.")
end); save:SetPoint("TOPLEFT",15,-246)
local reset=button(settings,"Reset phrase",104,25,function()
    ns.db.phrases[ns.db.tone..":"..phraseIDs[phraseIndex]]=nil; edit:ClearFocus(); ns:RefreshSettings()
end); reset:SetPoint("TOPRIGHT",-15,-246)
local demo=button(settings,"Preview encounter",164,25,function()
    settings:Hide(); local e=ns:Record("Aeloria","Power Word: Fortitude",nil,true); ns:ShowEncounter(e)
end); demo:SetPoint("BOTTOMLEFT",15,15)
local closeSettings=button(settings,"Back to dialogue",164,25,function() settings:Hide(); dialogue:Show(); ns:RefreshDialogue() end); closeSettings:SetPoint("BOTTOMRIGHT",-15,15)
function ns:RefreshSettings()
    prompts.label:SetText("Prompts: "..(self.db.enabled and "On" or "Off"))
    group.label:SetText("Group buffs: "..(self.db.includeGroup and "On" or "Off"))
    duration.label:SetText("Buff >= "..math.floor(self.db.minDuration/60).." min")
    linger.label:SetText("Display: "..self.db.promptSeconds.."s")
    phraseTone.label:SetText(self.toneLabels[self.db.tone])
    phraseChoice.label:SetText("Phrase: "..phraseIDs[phraseIndex])
    edit:SetText(self:Phrase(phraseIDs[phraseIndex]) or ""); edit:SetCursorPosition(0); edit:ClearFocus()
end
local function toggle(f,refresh)
    if not ns.db then return end
    if f:IsShown() then f:Hide(); return end
    if ns.InCombat() then ns:Feedback("Available outside combat."); return end
    f:Show(); refresh(ns)
end
function ImmerseMeEncounters_ToggleDialogue() toggle(dialogue,ns.RefreshDialogue) end
function ImmerseMeEncounters_ToggleJournal() toggle(journal,ns.RefreshJournal) end
function ImmerseMeEncounters_ShowRecent()
    if not ns.db then return end
    local e=ns:Latest(); if e then ns:ShowEncounter(e) else ns:Feedback("No unanswered encounters.") end
end
function ns:OnCombat()
    prompt:Hide(); prompt.entry=nil; dialogue:Hide(); journal:Hide(); settings:Hide()
end
SLASH_IMMERSEMEENCOUNTERS1="/ime"
SLASH_IMMERSEMEENCOUNTERS2="/encounters"
SlashCmdList.IMMERSEMEENCOUNTERS=function(msg)
    if not ns.db then return end
    msg=(msg or ""):lower():match("^%s*(.-)%s*$")
    if msg=="journal" then ImmerseMeEncounters_ToggleJournal()
    elseif msg=="reply" then ImmerseMeEncounters_ShowRecent()
    elseif msg=="settings" then toggle(settings,ns.RefreshSettings)
    elseif msg=="demo" and not ns.InCombat() then
        local e=ns:Record("Aeloria","Power Word: Fortitude",nil,true); ns:ShowEncounter(e)
    elseif msg=="status" then ns:Status()
    elseif msg=="debug" then ns.debug=not ns.debug; ns:Feedback("Buff diagnostics "..(ns.debug and "ON" or "OFF"))
    elseif msg=="reset" then
        ns.db.positions={}; ns:Feedback("Positions reset after /reload.")
    elseif msg=="help" then
        ns:Feedback("/ime - dialogue | /ime journal | /ime reply | /ime settings | /ime demo | /ime status | /ime debug | /ime reset")
    elseif msg=="" then ImmerseMeEncounters_ToggleDialogue()
    else ns:Feedback("Unknown command. Try /ime help.") end
end





