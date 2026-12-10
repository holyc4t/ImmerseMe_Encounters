-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Returning a buff: which one fits the giver, the macro that casts it on a stranger.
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
local function knows(...) local s = {}; for _, n in ipairs({ ... }) do s[n] = true end; return function(n) return s[n] == true end end

test("return: paladin gives a mage Kings when known", function()
	local ns = setup()
	eq(ns.PickReturn("PALADIN", "MAGE", "Arcane Intellect", knows("Blessing of Kings", "Blessing of Might")).spell, "Blessing of Kings")
end)
test("return: paladin without Kings gives a mage Wisdom, never Might", function()
	local ns = setup()
	eq(ns.PickReturn("PALADIN", "MAGE", "Arcane Intellect", knows("Blessing of Wisdom", "Blessing of Might")).spell, "Blessing of Wisdom")
	eq(ns.PickReturn("PALADIN", "MAGE", "Arcane Intellect", knows("Blessing of Might")), nil)
end)
test("return: paladin gives a warrior Might, a hunter Wisdom", function()
	local ns = setup()
	eq(ns.PickReturn("PALADIN", "WARRIOR", "x", knows("Blessing of Wisdom", "Blessing of Might")).spell, "Blessing of Might")
	eq(ns.PickReturn("PALADIN", "HUNTER", "x", knows("Blessing of Wisdom", "Blessing of Might")).spell, "Blessing of Wisdom")
end)
test("return: never offers back the buff they gave", function()
	local ns = setup()
	eq(ns.PickReturn("PALADIN", "PALADIN", "Blessing of Kings", knows("Blessing of Kings", "Blessing of Wisdom")).spell, "Blessing of Wisdom")
end)
test("return: mage gives a rogue nothing", function()
	local ns = setup()
	eq(ns.PickReturn("MAGE", "ROGUE", "x", knows("Arcane Intellect")), nil)
end)
test("return: no buff classes and unknown giver class give nothing", function()
	local ns = setup()
	eq(ns.PickReturn("WARRIOR", "MAGE", "x", knows()), nil)
	eq(ns.PickReturn("PRIEST", nil, "x", knows("Power Word: Fortitude")), nil)
end)
test("return: macro targets, casts, restores", function()
	local ns = setup()
	eq(ns.ReturnMacro("Aeloria", "Blessing of Kings", true), "/targetexact Aeloria\n/cast Blessing of Kings\n/targetlasttarget")
	eq(ns.ReturnMacro("Aeloria", "Blessing of Kings", false), "/targetexact Aeloria\n/cast Blessing of Kings\n/cleartarget")
end)
test("return: every class has a verb", function()
	local ns = setup()
	for class in pairs(ns.returns) do ok(type(ns.returnVerb[class]) == "string", class) end
end)
