-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- UI smoke test with mock widgets: slash commands, dialogue compass, prompt, journal, settings.
test("ui: panels and slash commands", function()
	local widgets={}
	local methods={}
	function methods:SetScript(key,fn) self.scripts[key]=fn end
	function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
	function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
	function methods:SetText(v) self.value=v end
	function methods:GetText() return self.value or "" end
	function methods:GetName() return self.name end
	function methods:GetCenter() return 500,400 end
	function methods:Show() self.visible=true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
	function methods:Hide() self.visible=false end
	function methods:IsShown() return self.visible end
	function methods:Click() if self.scripts.OnClick then self.scripts.OnClick(self) end end
	function CreateFrame(kind,name,parent,template)
	    local w=setmetatable({kind=kind,name=name,parent=parent,template=template,scripts={},visible=true},{__index=function(_,key) return methods[key] or function() end end})
	    if name then _G[name]=w end
	    widgets[#widgets+1]=w; return w
	end
	UIParent=CreateFrame("Frame","UIParent")
	UISpecialFrames={}; SlashCmdList={}; tinsert=table.insert
	DEFAULT_CHAT_FRAME={AddMessage=function() end}
	function GetTime() return 100 end
	function InCombatLockdown() return false end
	function IsInRaid() return false end
	function IsInGroup() return false end
	function issecretvalue() return false end
	C_UnitAuras={GetAuraDataByIndex=function() end}
	local sent={}
	C_ChatInfo={
	    InChatMessagingLockdown=function() return false end,
	    SendChatMessage=function(msg,ch,_,target) sent[#sent+1]={msg,ch,target} end,
	    PerformEmote=function() error("Demo must not send") end
	}
	local ns={}
	for _,file in ipairs({"Data.lua","Core.lua","UI.lua"}) do assert(loadfile(file))("ImmerseMe_Encounters",ns) end
	ns:InitDB()
	local function click(parent,label)
	    for _,w in ipairs(widgets) do
	        if w.kind=="Button" and w.parent==parent and type(w.label)=="table" and w.label.value==label then w:Click(); return end
	    end
	    error("button not found: "..label)
	end
	local dialogue=ImmerseMeEncounters_Dialogue
	local prompt=ImmerseMeEncounters_Prompt
	local journal=ImmerseMeEncounters_Journal
	local settings=ImmerseMeEncounters_Settings
	eq(dialogue:IsShown(),false,"dialogue initially hidden")
	SlashCmdList.IMMERSEMEENCOUNTERS("")
	eq(dialogue:IsShown(),true,"slash opens dialogue")
	click(dialogue,"Mana"); eq(#sent,0,"select does not send")
	click(dialogue,"Speak"); eq(#sent,1,"speak transmits")
	eq(sent[1][1],"I need a moment to recover mana.","correct phrase")
	eq(sent[1][2],"SAY","auto solo channel")
	eq(dialogue:IsShown(),false,"dialogue closes")
	SlashCmdList.IMMERSEMEENCOUNTERS("demo")
	eq(prompt:IsShown(),true,"demo opens")
	click(prompt,"Thank")
	eq(#sent,1,"demo never sends"); eq(prompt:IsShown(),false,"demo dismissed")
	SlashCmdList.IMMERSEMEENCOUNTERS("journal"); eq(journal:IsShown(),true,"journal opens")
	SlashCmdList.IMMERSEMEENCOUNTERS("settings"); eq(settings:IsShown(),true,"settings opens")
	click(settings,"Prompts: On"); eq(ns.db.enabled,false,"settings updates db")
	click(settings,"Preview encounter"); eq(prompt:IsShown(),true,"settings demo")
	click(prompt,"Whisper"); eq(#sent,1,"demo whisper does not send")
	ns:OnCombat(); eq(journal:IsShown(),false,"combat hides journal")
end)
