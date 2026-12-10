-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- UI smoke test with mock widgets: slash commands, dialogue compass, prompt, journal, settings.
test("ui: panels and slash commands", function()
	local env=dofile("tests/mock_ui.lua")({"Data.lua","Core.lua","Medallion.lua","UI.lua"})
	local ns,sent,click=env.ns,env.sent,env.click
	local dialogue=ImmerseMeEncounters_Dialogue
	local prompt=ImmerseMeEncounters_Medallion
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
	eq(prompt:IsShown(),true,"demo opens the medallion")
	eq(#sent,1,"demo never sends")
	SlashCmdList.IMMERSEMEENCOUNTERS("journal"); eq(journal:IsShown(),true,"journal opens")
	SlashCmdList.IMMERSEMEENCOUNTERS("settings"); eq(settings:IsShown(),true,"settings opens")
	click(settings,"Prompts: On"); eq(ns.db.enabled,false,"settings updates db")
	ns:HideMedallion()
	click(settings,"Preview encounter"); eq(prompt:IsShown(),true,"settings demo")
	eq(#sent,1,"demo does not send")
	ns:OnCombat(); eq(journal:IsShown(),false,"combat hides journal")
end)

test("journal: shows a returned blessing", function()
	local env = dofile("tests/mock_ui.lua")({ "Data.lua", "Core.lua", "Medallion.lua", "UI.lua" })
	env.myClass = "PALADIN"
	local e = env.ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	e.status, e.returned = "responded", "Blessing of Kings"
	SlashCmdList.IMMERSEMEENCOUNTERS("journal")
	local found
	for _, w in ipairs(env.widgets) do
		local v = rawget(w, "value")
		if type(v) == "string" and v:find("Blessed · Kings", 1, true) then found = v end
	end
	ok(found, "journal line names the return")
end)
