-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Thank/Bow must reach the recorded caster, never fall back to "everyone".
local function setup()
	local ns, w = {}, { now = 100, sent = {}, units = {}, visible = {}, casters = {}, known = {}, group = {} }
	-- w.casters: auraInstanceID -> caster GUID; w.known: GUID -> { name, realm }
	-- w.units: unit token -> { guid, name, realm }
	function GetTime() return w.now end
	function InCombatLockdown() return false end
	issecretvalue = nil
	UnitTokenFromGUID = nil
	function GetNormalizedRealmName() return "Forever" end
	function UnitIsPlayer() return true end
	function UnitIsUnit(u, v) return u == v end
	function UnitInParty() return nil end
	function UnitInRaid() return nil end
	function UnitGUID(u) return w.units[u] and w.units[u][1] end
	function UnitFullName(u) if w.units[u] then return w.units[u][2], w.units[u][3] end end
	function UnitName(u) if w.units[u] then return w.units[u][2], w.units[u][3] end end
	function UnitIsVisible(u) return w.units[u] ~= nil and w.visible[u] ~= false end
	function IsInGroup() return false end
	function IsInRaid() return false end
	C_UnitAuras = {
		GetAuraDataByIndex = function() end,
		GetAuraCasterGUID = function(unit, id) if unit == "player" then return w.casters[id] end end,
	}
	function UnitNameFromGUID(g) if w.known[g] then return w.known[g][1], w.known[g][2] end end
	function IsGUIDInGroup(g) return w.group[g] == true end
	GetPlayerInfoByGUID = nil
	C_ChatInfo = {
		InChatMessagingLockdown = function() return false end,
		SendChatMessage = function(msg, ch, _, target) w.sent[#w.sent + 1] = { msg, ch, target } end,
		PerformEmote = function(emote, name) w.sent[#w.sent + 1] = { emote, name }; return false end, -- not restricted
	}
	function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end
	assert(loadfile("Data.lua"))("ImmerseMe_Encounters", ns)
	assert(loadfile("Core.lua"))("ImmerseMe_Encounters", ns)
	ns:InitDB()
	ns.seen, ns.baselined = {}, true
	function w.buff(id, unit)
		ns:ProcessAuraUpdate({ addedAuras = { {
			auraInstanceID = id, sourceUnit = unit, duration = 1800, expirationTime = w.now + 1800,
			name = "Fortitude", isHelpful = true,
		} } })
		return ns:Latest()
	end
	return ns, w
end

test("emote: thanks the caster by name while they are in sight", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0001", "Aeloria", nil }
	local e = w.buff(1, "target")
	eq(e.guid, "Player-1-0001", "caster GUID recorded")
	eq(ns:Respond(e, "THANK"), true, "emote submitted")
	eq(w.sent, { { "THANK", "Aeloria" } }, "directed at the caster")
end)

test("emote: caster known to be out of sight sends nothing and stays pending", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0001", "Aeloria", nil }
	local e = w.buff(1, "target")
	w.visible.target = false -- still targeted, but walked out of view
	local okay, msg = ns:Respond(e, "THANK")
	eq(okay, false, "refused")
	eq(#w.sent, 0, "no untargeted emote")
	eq(e.status, "new", "still answerable")
	ok(msg:find("Aeloria") and msg:find("Whisper"), "explains and offers Whisper: " .. tostring(msg))
	eq(ns:Respond(e, "whisper"), true, "whisper still works")
	eq(w.sent[1][3], "Aeloria", "whisper to the caster")
end)

test("emote: known but not visible (distant group member) is out of sight", function()
	local ns, w = setup()
	ns.db.includeGroup = true
	w.units.party1 = { "Player-1-0002", "Brannor", nil }
	local e = w.buff(2, "party1")
	w.visible.party1 = false
	eq(ns:Respond(e, "BOW"), false, "refused")
	eq(#w.sent, 0, "nothing sent")
end)

test("emote: finds the caster again under another unit token", function()
	local ns, w = setup()
	w.units.mouseover = { "Player-1-0003", "Lorien", nil }
	local e = w.buff(3, "mouseover")
	w.units.mouseover = nil
	w.units.nameplate7 = { "Player-1-0003", "Lorien", nil }
	eq(ns:Respond(e, "BOW"), true, "found via nameplate")
	eq(w.sent[1], { "BOW", "Lorien" }, "directed")
end)

test("emote: prefers UnitTokenFromGUID when the client has it", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0004", "Mira", nil }
	local e = w.buff(4, "target")
	w.units.target = nil
	w.units.softfriend = { "Player-1-0004", "Mira", nil }
	UnitTokenFromGUID = function(g) if g == "Player-1-0004" then return "softfriend" end end
	eq(ns:Respond(e, "THANK"), true, "found")
end)

test("emote: name suffix is always dropped (Forever has no realms)", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0005", "Thalia", "Forever" }
	local e = w.buff(5, "target")
	eq(e.name, "Thalia", "suffix dropped")
	w.units.focus = { "Player-2-0006", "Doran", "Elsewhere" }
	local f = w.buff(6, "focus")
	eq(f.name, "Doran", "other suffix dropped too")
	eq(ns:Respond(e, "THANK"), true, "thank own-realm caster")
	eq(w.sent[1], { "THANK", "Thalia" }, "bare name")
end)

test("emote: demo never looks for a unit or sends", function()
	local ns, w = setup()
	local e = ns:Record("Aeloria", "Power Word: Fortitude", nil, true)
	eq(ns:Respond(e, "THANK"), true, "preview ok")
	eq(#w.sent, 0, "nothing sent")
end)

test("emote: caster with no unit token is thanked by name", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0001", "Aeloria", nil }
	local e = w.buff(1, "target")
	w.units.target = nil -- you clicked something else; they are just standing there
	eq(ns:Respond(e, "THANK"), true, "emote by name, like typing /thank Aeloria")
	eq(w.sent[1], { "THANK", "Aeloria" }, "directed")
end)

test("caster: stranger with no unit token found through GetAuraCasterGUID", function()
	local ns, w = setup()
	w.casters[7] = "Player-1-0007"; w.known["Player-1-0007"] = { "Selwyn", nil }
	local e = w.buff(7, nil)
	ok(e, "encounter recorded")
	eq(e.name, "Selwyn", "name from GUID")
	eq(e.guid, "Player-1-0007", "GUID kept")
	eq(ns:Respond(e, "THANK"), true, "thanked")
	eq(w.sent[1], { "THANK", "Selwyn" }, "directed")
end)

test("caster: GUID path applies self, group and realm rules", function()
	local ns, w = setup()
	w.units.player = { "Player-1-0000", "Me", nil }
	w.casters[1] = "Player-1-0000"
	eq(w.buff(1, nil), nil, "own buff ignored")
	eq(ns.diagnostics.reasons["self buff"], 1, "self diagnosed")
	w.casters[2] = "Player-1-0002"; w.known["Player-1-0002"] = { "Brannor", nil }; w.group["Player-1-0002"] = true
	eq(w.buff(2, nil), nil, "group buff ignored by default")
	ns.db.includeGroup = true
	w.buff(3, nil) -- no caster GUID for aura 3
	eq(ns.diagnostics.reasons["caster unavailable"], 1, "no GUID is still unavailable")
	w.casters[4] = "Player-1-0002"
	eq(w.buff(4, nil).name, "Brannor", "group buff when enabled")
	w.casters[5] = "Player-2-0005"; w.known["Player-2-0005"] = { "Doran", "Elsewhere" }
	eq(w.buff(5, nil).name, "Doran", "suffix dropped on the GUID path")
	local before = #ns.history
	w.casters[6] = "Creature-0-1"
	w.buff(6, nil)
	eq(#ns.history, before, "NPC ignored")
	eq(ns.diagnostics.reasons["caster not a readable player"], 1, "NPC diagnosed")
end)

test("login/zone: old buffs re-announced under new IDs do not prompt", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0001", "Aeloria", nil }
	-- Cast 20 minutes ago, 10 minutes left; arrives as "added" after a loading screen.
	local old = { auraInstanceID = 900, sourceUnit = "target", duration = 1800, expirationTime = w.now + 600,
		name = "Fortitude", isHelpful = true }
	ns:ProcessAuraUpdate({ addedAuras = { old } })
	eq(#ns.history, 0, "no encounter for an old buff (added)")
	eq(ns.diagnostics.reasons["old buff"], 1, "diagnosed")
	-- Same through a full rescan with unknown IDs.
	C_UnitAuras.GetAuraDataByIndex = function(_, i) if i == 1 then return old end end
	old.auraInstanceID = 901
	ns:Scan(false)
	eq(#ns.history, 0, "no encounter for an old buff (scan)")
	-- A fresh cast still counts.
	eq(w.buff(902, "target").name, "Aeloria", "fresh buff prompts")
end)

test("login/zone: unreadable cast time is skipped, never guessed", function()
	local ns, w = setup()
	w.units.target = { "Player-1-0001", "Aeloria", nil }
	ns:ProcessAuraUpdate({ addedAuras = { { auraInstanceID = 1, sourceUnit = "target", duration = 1800,
		name = "Fortitude", isHelpful = true } } })
	eq(#ns.history, 0, "skipped")
	eq(ns.diagnostics.reasons["cast time unavailable"], 1, "diagnosed")
end)
