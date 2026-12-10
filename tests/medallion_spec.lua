-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Pure helpers behind the encounter toast: position, waiting count, when it may pop up.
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

test("toast: default offset, saved offset, junk ignored", function()
	local ns = setup()
	eq({ ns:ToastOffset() }, { -190, 165 }, "default left of centre, above the bars")
	ns.db.positions.Toast = { -120, 210 }; eq({ ns:ToastOffset() }, { -120, 210 }, "saved")
	ns.db.positions.Toast = { "a", 3 }; eq({ ns:ToastOffset() }, { -190, 165 }, "junk falls back")
	ImmerseMeEncountersDB = { nudgeX = 40, nudgeY = 9 }; ns:InitDB()
	eq({ ns:ToastOffset() }, { -190, 165 }, "old nudge values are ignored")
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
