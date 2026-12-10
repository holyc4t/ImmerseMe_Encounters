-- Original compact fantasy panels using client-supplied fonts and icons.
local _, ns = ...
local MEDIA = "Interface\\AddOns\\ImmerseMe_Encounters\\Media\\"
BINDING_HEADER_IMMERSEME_ENCOUNTERS = "ImmerseMe: Encounters"
BINDING_NAME_IME_DIALOGUE = "Open dialogue compass"
BINDING_NAME_IME_RECENT = "Open encounter journal"
BINDING_NAME_IME_RESPOND = "Show latest unanswered encounter"
_G["BINDING_NAME_CLICK ImmerseMeEncounters_Return:LeftButton"] = "Return the blessing"
local gold, muted, pale = {0.87,0.73,0.44}, {0.65,0.59,0.48}, {0.95,0.89,0.76}
local function tint(f,c) f:SetTextColor(c[1],c[2],c[3]) end
local function text(parent, font, value, color)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormal")
    f:SetText(value or ""); tint(f,color or pale); return f
end
local function skin(frame, r,g,b,a)
    frame:SetBackdrop({bgFile=MEDIA .. (r and "button_surface" or "leather"),
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=13,
        insets={left=3,right=3,top=3,bottom=3}})
    frame:SetBackdropColor(r or 1,g or 1,b or 1,a or .98)
    frame:SetBackdropBorderColor(.57,.43,.25,1)
end
local function rule(frame, x,y,w)
    local line=frame:CreateTexture(nil,"ARTWORK")
    line:SetTexture(MEDIA .. "divider"); line:SetSize(w,6); line:SetPoint("TOPLEFT",x,y+3)
end
local function button(parent,label,w,h,action)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(w,h); skin(b,.23,.18,.12,1)
    local t=text(b,"GameFontNormalSmall",label,gold); t:SetPoint("CENTER")
    b.label=t
    b.selected,b.hovered,b.pressed=false,false,false
    function b:Paint()
        if self.pressed then
            self:SetBackdropColor(.19,.14,.09,1)
        elseif self.hovered then
            self:SetBackdropColor(.42,.31,.18,1)
        elseif self.selected then
            self:SetBackdropColor(.32,.25,.13,1)
        else
            self:SetBackdropColor(.23,.18,.12,1)
        end
        if self.selected then self:SetBackdropBorderColor(.92,.72,.39,1)
        elseif self.hovered then self:SetBackdropBorderColor(.75,.57,.30,1)
        else self:SetBackdropBorderColor(.57,.43,.25,1) end
        tint(t,(self.hovered or self.selected) and pale or gold)
    end
    b:SetScript("OnEnter",function(self) self.hovered=true; self:Paint() end)
    b:SetScript("OnLeave",function(self) self.hovered=false; self.pressed=false; self:Paint() end)
    b:SetScript("OnMouseDown",function(self) self.pressed=true; self:Paint() end)
    b:SetScript("OnMouseUp",function(self) self.pressed=false; self:Paint() end)
    b:SetScript("OnClick",action)
    return b
end
local function panel(key,w,h,point,x,y,title,subtitle)
    local f=CreateFrame("Frame","ImmerseMeEncounters_"..key,UIParent,"BackdropTemplate")
    f:SetSize(w,h); f:SetPoint(point,UIParent,point,x,y); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); skin(f)
    for _,spec in ipairs({
        {"TOPLEFT", 0,1,0,1}, {"TOPRIGHT", 1,0,0,1},
        {"BOTTOMLEFT", 0,1,1,0}, {"BOTTOMRIGHT", 1,0,1,0},
    }) do
        local corner=f:CreateTexture(nil,"ARTWORK")
        corner:SetTexture(MEDIA .. "corner"); corner:SetSize(22,22)
        corner:SetTexCoord(spec[2],spec[3],spec[4],spec[5]); corner:SetPoint(spec[1])
    end
    local heading=text(f,"GameFontNormalLarge",title,gold); heading:SetPoint("TOPLEFT",24,-14)
    local sub=text(f,"GameFontHighlightSmall",subtitle,muted); sub:SetPoint("TOPLEFT",24,-36)
    rule(f,15,-54,w-30)
    local close=button(f,"X",23,23,function() f:Hide() end); close:SetPoint("TOPRIGHT",-9,-9)
    local drag=CreateFrame("Frame",nil,f)
    drag:SetPoint("TOPLEFT",9,-4); drag:SetSize(w-44,47); drag:EnableMouse(true); drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() f:StartMoving() end)
    drag:SetScript("OnDragStop",function()
        f:StopMovingOrSizing()
        local cx,cy=f:GetCenter(); local ux,uy=UIParent:GetCenter()
        if cx and ux and ns.db then
            local fs,us=f:GetEffectiveScale(),UIParent:GetEffectiveScale()
            local ratio=(type(fs)=="number" and type(us)=="number" and us>0) and fs/us or 1
            ns.db.positions[key]={cx*ratio-ux,cy*ratio-uy}
        end
    end)
    local function fitViewport()
        local uw,uh=UIParent:GetWidth(),UIParent:GetHeight()
        if type(uw)=="number" and type(uh)=="number" and uw>0 and uh>0 then
            local scale=math.min(1,math.max(.25,(uw-24)/w),math.max(.25,(uh-24)/h))
            f:SetScale(scale)
            return scale
        end
        return 1
    end
    f:SetScript("OnShow",function()
        local scale=fitViewport()
        if f.appliedPosition and f.appliedScale==scale then return end
        f.appliedPosition=true; f.appliedScale=scale
        local pos=ns.db and ns.db.positions[key]
        if type(pos)=="table" and type(pos[1])=="number" and type(pos[2])=="number" then
            f:ClearAllPoints(); f:SetPoint("CENTER",UIParent,"CENTER",pos[1]/scale,pos[2]/scale)
        end
    end)
    tinsert(UISpecialFrames,f:GetName())
    f:Hide(); return f
end
local function age(e)
    local s=math.max(0,math.floor(GetTime()-e.at))
    return s<60 and (s.."s ago") or (math.floor(s/60).."m ago")
end
function ns:ShowFeedback(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffc5a76aEncounters:|r "..msg) end
end
local journal,dialogue,settings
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
local ring=dialogue:CreateTexture(nil,"BACKGROUND",nil,1); ring:SetTexture("Interface\\AddOns\\ImmerseMe_Encounters\\Media\\compass"); ring:SetSize(158,158); ring:SetPoint("CENTER",0,5); ring:SetVertexColor(1,1,1,.82)
local center=dialogue:CreateTexture(nil,"ARTWORK"); center:SetTexture(MEDIA .. "medallion_emblem"); center:SetSize(26,26); center:SetPoint("CENTER",0,5)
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
        b.selected=id==selected; b:Paint()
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
    row:SetSize(328,56); row:SetPoint("TOPLEFT",16,-63-(i-1)*59); skin(row,.27,.22,.15,.92)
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
            row.who:SetText((e.demo and "[Preview] " or "")..ns.SafeText(ns.FullName(e)).."  -  "..age(e))
            row.detail:SetText(e.spell.."  /  "..e.status..(e.returned and ("  /  "..ns:ReturnLabel(e.returned)) or ""))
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
    ns:HideMedallion(); dialogue:Hide(); journal:Hide(); settings:Hide()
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
    elseif msg=="move" then
        local locking=ImmerseMeEncounters_Medallion.unlocked
        local ok,why=ns:SetToastUnlocked(not locking)
        if not ok then ns:Feedback(why)
        elseif locking then ns:Feedback("Toast locked.")
        else ns:Feedback("Drag the toast, then /ime move again to lock it.") end
    elseif msg=="reset" then
        ns.db.positions={}; ns:LayoutMedallion()
        ns:Feedback("Toast back in place; panel positions reset after /reload.")
    elseif msg=="help" then
        ns:Feedback("/ime - dialogue | /ime journal | /ime reply | /ime settings | /ime demo | /ime status | /ime debug | /ime move | /ime reset")
    elseif msg=="" then ImmerseMeEncounters_ToggleDialogue()
    else ns:Feedback("Unknown command. Try /ime help.") end
end





