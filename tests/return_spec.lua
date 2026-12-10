-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Returning a buff: which one fits the giver, the macro that casts it on a stranger.
local function setup()
	local ns, w = {}, { now = 100, combat = false }
	function GetTime() return w.now end
	function InCombatLockdown() return w.combat end
	function IsInInstance() return w.instance ~= nil, w.instance end
	issecretvalue = nil
	UnitClass, GetSpellInfo, IsUsableSpell, GetPlayerInfoByGUID, C_Spell, IsPlayerSpell, IsSpellInRange = nil, nil, nil, nil, nil, nil, nil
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
	eq(ns.ReturnMacro("Aeloria", "Aeloria", "Blessing of Kings", true), "/cleartarget\n/target [noexists] Aeloria\n/cast [@target,exists] Blessing of Kings\n/targetlasttarget")
	eq(ns.ReturnMacro("Aeloria", "Aeloria", "Blessing of Kings", false), "/cleartarget\n/target [noexists] Aeloria\n/cast [@target,exists] Blessing of Kings\n/cleartarget")
	-- Both names first, then the first name the way /thank finds them. Never a "-".
	eq(ns.ReturnMacro("Enyrea Moondew", "Enyrea", "Blessing of Kings", false),
		"/cleartarget\n/targetexact Enyrea Moondew\n/target [noexists] Enyrea\n/cast [@target,exists] Blessing of Kings\n/cleartarget")
end)
test("return: every class has a verb", function()
	local ns = setup()
	for class in pairs(ns.returns) do ok(type(ns.returnVerb[class]) == "string", class) end
end)

-- In-game wiring: the giver's class, the player's spells, the cast that landed.
local function game(w)
	w.myClass, w.spells, w.noMana = "PALADIN", { ["Blessing of Kings"] = true }, false
	function UnitClass() return "Paladin", w.myClass end
	function GetSpellInfo(s) if type(s) == "string" and w.spells[s] then return s end end
	function IsUsableSpell(s) return w.spells[s] and not w.noMana, w.noMana end
	GetPlayerInfoByGUID = function() return "Mage", "MAGE" end
	UnitTokenFromGUID, UnitGUID, UnitIsVisible = nil, nil, nil
end

test("return: records the giver's class", function()
	local ns, w = setup(); game(w)
	eq(ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1").class, "MAGE", "from the GUID")
	GetPlayerInfoByGUID = nil
	eq(ns:Record("Brannor", "Arcane Intellect", nil, false, "Player-1-2").class, nil, "unknown without the API")
	GetPlayerInfoByGUID = function() error("boom") end
	eq(ns:Record("Corin", "Arcane Intellect", nil, false, "Player-1-3").class, nil, "an API error is no class")
end)
test("return: ReturnFor picks for the player's class", function()
	local ns, w = setup(); game(w)
	local e = ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	local pick, usable = ns:ReturnFor(e)
	eq(pick.spell, "Blessing of Kings", "Kings"); eq(usable, true, "usable")
	w.noMana = true; eq(select(2, ns:ReturnFor(e)), false, "greyed without mana")
	w.myClass = "WARRIOR"; eq(ns:ReturnFor(e), nil, "nothing to give")
end)
test("return: a demo counts as a mage giver", function()
	local ns, w = setup(); game(w)
	eq(ns:ReturnFor(ns:Record("Aeloria", "Power Word: Fortitude", nil, true)).spell, "Blessing of Kings")
end)
test("return: nothing in combat, out of sight, after returning or passing", function()
	local ns, w = setup(); game(w)
	local e = ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	w.combat = true; eq(ns:ReturnFor(e), nil, "combat"); w.combat = false
	UnitTokenFromGUID = function() return "target" end
	UnitIsVisible = function() return false end
	eq(ns:ReturnFor(e), nil, "out of sight")
	UnitTokenFromGUID, UnitIsVisible = nil, nil
	e.returned = "Blessing of Kings"; eq(ns:ReturnFor(e), nil, "already returned"); e.returned = nil
	e.status = "dismissed"; eq(ns:ReturnFor(e), nil, "passed")
end)
test("return: a matching cast within 5 s marks it returned", function()
	local ns, w = setup(); game(w)
	local e = ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	ns.pendingReturn = { entry = e, spell = "Blessing of Kings", at = w.now }
	eq(ns:ReturnCast("Blessing of Might"), nil, "another spell")
	eq(ns:ReturnCast("Blessing of Kings"), e, "landed"); eq(e.returned, "Blessing of Kings")
	eq(ns.pendingReturn, nil, "no longer pending")
	local f = ns:Record("Brannor", "Arcane Intellect", nil, false, "Player-1-2")
	ns.pendingReturn = { entry = f, spell = "Blessing of Kings", at = w.now }
	w.now = w.now + 6
	eq(ns:ReturnCast("Blessing of Kings"), nil, "too late"); eq(f.returned, nil)
end)

-- Forever has no GetSpellInfo: only C_Spell (spell info as a table, names only for known spells).
local function modern(w)
	game(w)
	GetSpellInfo, IsUsableSpell = nil, nil
	C_Spell = {
		GetSpellInfo = function(s) if w.spells[s] then return { name = s, spellID = 19740 } end end,
		GetSpellName = function(id) return id == 19740 and "Blessing of Might" or nil end,
		IsSpellUsable = function(s) return w.spells[s] and not w.noMana, w.noMana end,
	}
	IsPlayerSpell = function(id) return id == 19740 end
end

test("return: C_Spell only, as on Forever", function()
	local ns, w = setup(); modern(w)
	w.spells = { ["Blessing of Might"] = true }
	GetPlayerInfoByGUID = function() return "Warrior", "WARRIOR" end
	local e = ns:Record("Aeloria", "Battle Shout", nil, false, "Player-1-1")
	local pick, usable = ns:ReturnFor(e)
	eq(pick and pick.spell, "Blessing of Might", "known through C_Spell"); eq(usable, true, "usable")
	w.noMana = true; eq(select(2, ns:ReturnFor(e)), false, "no mana through C_Spell")
	IsPlayerSpell = function() return false end
	eq(ns:ReturnFor(e), nil, "a spell the player doesn't have")
	C_Spell, IsPlayerSpell = nil, nil
end)

test("return: the landed cast is named from its spell ID through C_Spell", function()
	local ns, w = setup(); modern(w)
	eq(ns.SpellName(19740), "Blessing of Might")
	C_Spell = nil
end)

-- Forever characters have two names; the name APIs give the surname as a "-Suffix" or as realm.
local function stranger(w, full, realm)
	function UnitIsPlayer() return true end
	function UnitIsUnit() return false end
	function UnitInParty() return nil end
	function UnitInRaid() return nil end
	function UnitGUID(u) return u == "target" and "Player-1-9" or nil end
	function UnitFullName() return full, realm end
	local auras = {}
	C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
	return function()
		auras[#auras + 1] = { auraInstanceID = #auras + 1, sourceUnit = "target", duration = 1800,
			expirationTime = w.now + 1800, name = "Arcane Intellect", icon = 1 }
	end
end

test("names: both names kept for targeting and reading, the first for emotes", function()
	local ns, w = setup()
	local buff = stranger(w, "Enyrea-Moondew")
	ns:Scan(true); buff(); ns:Scan(false)
	local e = ns:Latest()
	eq(e.name, "Enyrea", "emotes use the first name"); eq(e.fullName, "Enyrea Moondew", "both names")
	eq(ns.FullName(e), "Enyrea Moondew")
end)

test("names: a surname given as the realm", function()
	local ns, w = setup()
	local buff = stranger(w, "Enyrea", "Moondew")
	ns:Scan(true); buff(); ns:Scan(false)
	eq(ns:Latest().fullName, "Enyrea Moondew")
end)

test("names: one name stays one name", function()
	local ns, w = setup()
	local buff = stranger(w, "Enyrea")
	ns:Scan(true); buff(); ns:Scan(false)
	eq(ns.FullName(ns:Latest()), "Enyrea")
end)

test("range: a spell's range on a unit, through C_Spell or the old call", function()
	local ns = setup()
	C_Spell = { IsSpellInRange = function(_, u) if u == "near" then return true elseif u == "far" then return false end end }
	eq(ns.SpellInRange("Blessing of Kings", "near"), true); eq(ns.SpellInRange("Blessing of Kings", "far"), false)
	eq(ns.SpellInRange("Blessing of Kings", "none"), nil, "unknown")
	C_Spell = nil
	IsSpellInRange = function(_, u) return u == "near" and 1 or 0 end
	eq(ns.SpellInRange("Blessing of Kings", "near"), true); eq(ns.SpellInRange("Blessing of Kings", "far"), false)
	IsSpellInRange = nil
	eq(ns.SpellInRange("Blessing of Kings", "near"), nil, "no API")
end)

test("range: an out-of-range refusal right after the click is the return's", function()
	local ns, w = setup(); game(w)
	local e = ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	local failed
	function ns:OnReturnFailed(entry) failed = entry end
	ns.pendingReturn = { entry = e, spell = "Blessing of Kings", at = w.now }
	eq(ns:ReturnRefused("Out of range."), e, "refused"); eq(failed, nil, "hook is the event's job")
	eq(ns.pendingReturn, nil, "no longer pending")
	ns.pendingReturn = { entry = e, spell = "Blessing of Kings", at = w.now }
	eq(ns:ReturnRefused("Not enough mana"), nil, "another error")
	w.now = w.now + 6
	eq(ns:ReturnRefused("Out of range."), nil, "too late")
end)
