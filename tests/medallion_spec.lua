-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Pure helpers behind the encounter medallion: placement, waiting count, when it may pop up.
local function setup()
	local ns, w = {}, { now = 100, combat = false }
	function GetTime() return w.now end
	function InCombatLockdown() return w.combat end
	function IsInInstance() return w.instance ~= nil, w.instance end
	issecretvalue = nil
	C_UnitAuras = { GetAuraDataByIndex = function() end }
	C_ChatInfo = {}
	function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end
	ImmerseMeEncountersDB = nil
	assert(loadfile("Data.lua"))("ImmerseMe_Encounters", ns)
	assert(loadfile("Core.lua"))("ImmerseMe_Encounters", ns)
	ns:InitDB()
	return ns, w
end

test("medallion: placement sits on the year arc's circle, lower left", function()
	local ns = setup()
	local x, y = ns:Placement(140)
	local R = 1.36 * 70
	ok(math.abs(x - R * math.cos(math.rad(236))) < 0.01 and x < 0, "left")
	ok(math.abs(y - R * math.sin(math.rad(236))) < 0.01 and y < 0, "below")
	ns.db.nudgeX, ns.db.nudgeY = 5, -3
	local x2, y2 = ns:Placement(140)
	eq({ math.floor(x2 - x + .5), math.floor(y2 - y + .5) }, { 5, -3 }, "nudge applied")
	local x3 = ns:Placement(280)
	ok(math.abs(x3 - 2 * x - 5) < 0.01, "scales with minimap width")
end)

test("medallion: waiting count excludes the shown entry and answered ones", function()
	local ns = setup()
	local a = ns:Record("A", "Fortitude", nil, false, "Player-1-1")
	ns:Record("B", "Fortitude", nil, false, "Player-1-2")
	ns:Record("C", "Fortitude", nil, false, "Player-1-3").status = "responded"
	eq(ns:Waiting(a), 1, "only B waits")
	eq(ns:Waiting(nil), 2, "nothing shown")
end)

test("medallion: no automatic popups in combat or in dungeons and raids", function()
	local ns, w = setup()
	eq(ns:PopupAllowed(), true, "open world")
	w.instance = "party"; eq(ns:PopupAllowed(), false, "dungeon")
	w.instance = "raid"; eq(ns:PopupAllowed(), false, "raid")
	w.instance = "pvp"; eq(ns:PopupAllowed(), true, "battleground is not silenced")
	w.instance = nil; w.combat = true; eq(ns:PopupAllowed(), false, "combat")
end)

test("medallion: nudge parsing and clamping", function()
	local ns = setup()
	eq({ ns.ParseNudge("nudge 4 -7") }, { 4, -7 }, "parsed")
	eq({ ns.ParseNudge("nudge 200 -90") }, { 60, -60 }, "clamped")
	eq(ns.ParseNudge("nudge x"), nil, "rejected")
	ImmerseMeEncountersDB = { nudgeX = 999, nudgeY = "a" }; ns:InitDB()
	eq({ ns.db.nudgeX, ns.db.nudgeY }, { 60, 0 }, "saved values sanitised")
end)
