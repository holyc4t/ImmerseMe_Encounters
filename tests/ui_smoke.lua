-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- UI smoke test with mock widgets: slash commands, dialogue compass, prompt, journal, settings.
test("ui: panels and slash commands", function()
	local env=dofile("tests/mock_ui.lua")({"Data.lua","Core.lua","UI.lua"})
	local ns,sent,click=env.ns,env.sent,env.click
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
