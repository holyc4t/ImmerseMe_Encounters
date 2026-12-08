-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- The encounter medallion with mock widgets: arrival, placement, fading, hover, responses, combat.
local MockUI = dofile("tests/mock_ui.lua")
local FILES = { "Data.lua", "Core.lua", "Medallion.lua", "UI.lua" }

test("medallion: an encounter unfurls the ribbon and fades into the journal", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	eq(m:IsShown(), false, "hidden at start")
	local e = env.ns:Record("Aeloria", "Power Word: Fortitude", 135987, false, "Player-1-1")
	eq(m:IsShown(), true, "shown"); eq(m.entry, e, "this entry")
	eq(m.name.value, "Aeloria", "name on the ribbon")
	eq(m.icon.texture, 135987, "spell icon")
	eq(m.point[2], Minimap, "anchored to the minimap")
	env.tick(0.3); ok(m.ribbon.width > 0 and m.ribbon.width < 6 * 7 + 26, "unfurling")
	env.tick(0.6); eq(m.ribbon.width, 6 * 7 + 26, "fully open: name width + 26 px padding")
	env.tick(14); eq(m:IsShown(), false, "faded after promptSeconds")
	eq(e.status, "new", "still answerable"); eq(#env.sent, 0, "nothing sent")
end)

test("medallion: re-anchors when the minimap changes size", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local x1 = m.point[4]
	Minimap.width = 280; Minimap.scripts.OnSizeChanged(Minimap)
	ok(math.abs(m.point[4] - 2 * x1) < 0.01, "moved out with the bigger minimap")
end)

test("medallion: long names cap the ribbon at 180 px", function()
	local env = MockUI(FILES)
	env.ns:Record(string.rep("W", 40), "Fortitude", nil, false, "Player-1-1")
	env.tick(1); eq(ImmerseMeEncounters_Medallion.ribbon.width, 180, "capped")
end)

test("medallion: silent in dungeons, but an explicit reply still shows", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.instance = "party"
	local e = env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1")
	eq(m:IsShown(), false, "no automatic popup"); eq(env.ns:Latest(), e, "in the journal")
	SlashCmdList.IMMERSEMEENCOUNTERS("reply")
	eq(m:IsShown(), true, "shown on request")
end)

test("medallion: waiting count on the ring", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("A", "Fortitude", nil, false, "Player-1-1")
	eq(m.count:IsShown(), false, "none waiting")
	env.ns:Record("B", "Fortitude", nil, false, "Player-1-2")
	eq(m.name.value, "A", "first stays"); eq(m.count.value, "1", "one waiting behind it")
end)
