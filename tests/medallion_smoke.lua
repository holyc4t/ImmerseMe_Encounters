-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- The encounter toast with mock widgets: arrival, placement, fading, hover, responses, combat.
local MockUI = dofile("tests/mock_ui.lua")
local FILES = { "Data.lua", "Core.lua", "Medallion.lua", "UI.lua" }

test("medallion: an encounter unfurls the ribbon and fades into the journal", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	eq(m:IsShown(), false, "hidden at start")
	local e = env.ns:Record("Aeloria", "Power Word: Fortitude", 135987, false, "Player-1-1")
	eq(m:IsShown(), true, "shown"); eq(m.entry, e, "this entry")
	eq(m.name.value, "Aeloria", "name on the ribbon")
	eq(m.verb.value, "blessed you", "says why it appeared")
	ok(tostring(m.icon.texture):find("medallion_emblem$"), "the Encounters emblem, not the spell icon")
	eq(m.point[2], UIParent, "anchored to the screen, not the minimap"); eq(m.point[3], "TOPRIGHT", "no tracker: fallback")
	eq(m.scale, 1.15, "a little bigger than 1:1")
	ok(math.abs(m.point[4] * m.scale + 328) < 0.01 and math.abs(m.point[5] * m.scale + 323) < 0.01, "offsets compensate the scale")
	eq(m.spell.value, "|T135987:12|t Power Word: Fortitude", "spell on the second line")
	-- widest line (name + gap + "blessed you", spell, button row) + padding (ring, tail), capped
	local full = math.min(260, math.max(6 * 7 + 4 + 6 * 11 + 22, 6 * #m.spell.value, m.buttonsWidth) + 45)
	env.tick(0.3); ok(m.ribbon.width > 0 and m.ribbon.width < full, "unfurling")
	env.tick(0.6); eq(m.ribbon.width, full, "fully open")
	eq(m.buttons:IsShown(), true, "buttons without hover")
	env.hover(m, true)
	ok(table.concat(GameTooltip.lines, "|"):find("|T135987:", 1, true), "spell icon in the tooltip")
	env.hover(m, false)
	env.tick(14); eq(m:IsShown(), false, "faded after promptSeconds")
	eq(e.status, "new", "still answerable"); eq(#env.sent, 0, "nothing sent")
end)

test("medallion: long names cap the ribbon at 260 px", function()
	local env = MockUI(FILES)
	env.ns:Record(string.rep("W", 40), "Fortitude", nil, false, "Player-1-1")
	env.tick(1); eq(ImmerseMeEncounters_Medallion.ribbon.width, 260, "capped")
end)

test("toast: the button row always fits inside ribbonMax", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record(string.rep("W", 40), "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	ok(m.buttonsWidth + 45 <= env.ns.medallion.ribbonMax, "room for every button")
	eq(m.buttons:IsShown(), true, "shown")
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

test("medallion: hover pauses the timer and keeps the buttons", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Aeloria", "Power Word: Fortitude", nil, false, "Player-1-1"); env.tick(1)
	env.hover(m, true)
	eq(m.buttons:IsShown(), true, "buttons"); eq(m.name:IsShown(), true, "name stays")
	ok(table.concat(GameTooltip.lines, "|"):find("A passing kindness"), "tooltip header")
	ok(table.concat(GameTooltip.lines, "|"):find("Power Word: Fortitude"), "spell in tooltip")
	env.tick(30); eq(m:IsShown(), true, "timer paused while hovered")
	env.hover(m, false); eq(m.buttons:IsShown(), true, "buttons stay")
end)

test("medallion: Thank answers, turns sage, folds", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local e = env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	env.units.target = "Player-1-1" -- MockUI's UnitGUID reads env.units
	env.hover(m, true); env.press("THANK")
	eq(env.sent[1], { "THANK", "Aeloria" }, "emote sent"); eq(e.status, "responded", "answered")
	eq(m.state, "answered", "answered state"); ok(m.answer.value:find("Thanked Aeloria", 1, true), "label")
	eq(m.answer:IsShown(), true, "in place of the buttons"); eq(m.buttons:IsShown(), false, "buttons gone")
	eq(m.name.value, "Aeloria", "name stays"); eq(m.spell:IsShown(), true, "spell stays")
	eq(m.ribbonHeight, 68, "same height"); eq(m.ribbon.width, m.target, "same width")
	env.tick(2.1); eq(m.state, "folding", "folds after 2 s"); env.tick(0.5); eq(m:IsShown(), false, "gone")
end)

test("medallion: a refusal keeps it open and explains in the tooltip", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local e = env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	env.units.target = "Player-1-1"; env.invisible = true -- known, out of sight
	env.hover(m, true); env.press("BOW")
	eq(e.status, "new", "pending"); eq(m.state, "open", "still open")
	ok(table.concat(GameTooltip.lines, "|"):find("out of sight"), "reason in tooltip")
end)

test("medallion: Pass folds at once; demo never sends", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	SlashCmdList.IMMERSEMEENCOUNTERS("demo"); env.tick(1)
	env.hover(m, true); env.press("whisper"); eq(#env.sent, 0, "demo silent")
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1") -- arrives while demo is answered
	env.tick(3); eq(m:IsShown(), false, "demo folded, new one not auto-shown")
	eq(env.ns:Latest().name, "Aeloria", "new one waits in the journal")
	SlashCmdList.IMMERSEMEENCOUNTERS("reply"); env.tick(1); env.hover(m, true); env.press("dismiss")
	eq(m.state, "folding", "pass folds now"); eq(env.ns.history[1].status, "dismissed", "dismissed")
end)

test("medallion: combat mid-hover hides everything and nothing comes back by itself", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(0.3)
	env.hover(m, true); env.combat = true; env.ns:OnCombat()
	eq(m:IsShown(), false, "hidden"); eq(rawget(m, "entry"), nil, "cleared")
	env.combat = false; env.tick(5); eq(m:IsShown(), false, "not back after combat")
end)

test("toast: /ime move unlocks, drag saves, reset restores", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	SlashCmdList.IMMERSEMEENCOUNTERS("move")
	eq(m.unlocked, true, "unlocked"); eq(m:IsShown(), true, "demo shown to drag")
	env.tick(60); eq(m:IsShown(), true, "no timeout while unlocked")
	m.scripts.OnDragStop(m)  -- mock GetCenter = 500,400; UIParent width 1024
	eq(env.ns.db.positions.Toast, { 500 * 1.15 - 512, 400 * 1.15 }, "saved, from the bottom centre")
	SlashCmdList.IMMERSEMEENCOUNTERS("move"); eq(m.unlocked, false, "locked"); eq(m:IsShown(), false, "hidden")
	SlashCmdList.IMMERSEMEENCOUNTERS("reset")
	eq(env.ns.db.positions.Toast, nil, "cleared"); eq(m.point[3], "TOPRIGHT", "default again")
end)

test("toast: no unlocking in combat; combat re-locks", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.combat = true; SlashCmdList.IMMERSEMEENCOUNTERS("move"); eq(m.unlocked, false, "refused")
	env.combat = false; SlashCmdList.IMMERSEMEENCOUNTERS("move"); eq(m.unlocked, true, "unlocked")
	env.combat = true; env.ns:OnCombat(); eq(m.unlocked, false, "re-locked"); eq(m:IsShown(), false, "hidden")
end)

test("medallion: hover shows worded buttons; a preview is marked in the tooltip only", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	SlashCmdList.IMMERSEMEENCOUNTERS("demo"); env.tick(1)
	eq(m.name.value, "Aeloria", "plain name on the ribbon")
	env.hover(m, true)
	local labels = {}
	for _, w in ipairs(env.widgets) do
		if w.kind == "Button" and w.action and w.parent == m.buttons then labels[#labels + 1] = w.text.value end
	end
	eq(labels, { "Thank", "Bow", "Whisper" }, "three answers, not spell icons")
	ok(table.concat(GameTooltip.lines, "|"):find("Preview"), "preview noted in the tooltip")
	ok(m.ribbon.width >= m.buttonsWidth + 45, "ribbon widens to fit the buttons")
end)

test("review: a second encounter measures its name afresh (no truncation from the last one)", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Bo", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	env.ns:HideMedallion()
	env.ns:ShowEncounter(env.ns:Record("Aeloriaaaaaaaaaaaaaa", "Fortitude", nil, false, "Player-1-2")); env.tick(1)
	eq(m.ribbon.width, 6 * 20 + 4 + 6 * 11 + 22 + 45, "full width for the longer name, plus room for the ×")
end)

test("review: hovering while it unfurls still widens the ribbon for the buttons", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Bo", "Fortitude", nil, false, "Player-1-1"); env.tick(0.3)
	env.hover(m, true); env.tick(1)
	ok(m.ribbon.width >= m.buttonsWidth + 45, "room for every button")
end)

test("review: hovering while it fades brings it back to full strength", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(13.5)
	ok(m.alpha < 1, "fading"); env.hover(m, true); env.tick(0.1)
	eq(m.alpha, 1, "opaque while hovered")
end)

test("review: previews are not counted as waiting encounters", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	SlashCmdList.IMMERSEMEENCOUNTERS("demo"); SlashCmdList.IMMERSEMEENCOUNTERS("demo")
	env.ns:HideMedallion()
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1")
	eq(m.count:IsShown(), false, "no phantom count")
end)

test("medallion: pointing at a button keeps the main tooltip, no extra hint", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Aeloria", "Power Word: Fortitude", nil, false, "Player-1-1"); env.tick(1)
	env.hover(m, true)
	for _, w in ipairs(env.widgets) do
		if w.kind == "Button" and w.action == "whisper" then env.hover(w, true); env.hover(w, false) end
	end
	ok(GameTooltip.owner == m, "still the medallion tooltip")
	ok(not table.concat(GameTooltip.lines, "|"):find("your thanks"), "no button hint")
	ok(not table.concat(GameTooltip.lines, "|"):find("x to pass"), "no hint line")
end)

test("review: combat mid-drag stops the move and leaves nothing user-placed", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local stopped, placed = false, nil
	m.StopMovingOrSizing = function() stopped = true end
	m.SetUserPlaced = function(_, v) placed = v end
	SlashCmdList.IMMERSEMEENCOUNTERS("move"); m.scripts.OnDragStart(m)
	env.combat = true; env.ns:OnCombat()
	eq(stopped, true, "move stopped"); eq(placed, false, "not user-placed")
end)

-- A stand-in for the client's ObjectiveTrackerFrame with fixed edges (UIParent is 2133 wide here).
local function tracker(left, right, top, shown, scale)
	UIParent.width = 2133
	local t = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
	t.GetLeft = function() return left end
	t.GetRight = function() return right end
	t.GetTop = function() return top end
	t.GetEffectiveScale = function() return scale or 1 end
	UIParent.GetEffectiveScale = function() return 1 end
	if shown == false then t:Hide() end
	return t
end

test("toast: beside a tracker on the right, unfurling left", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	tracker(1828, 2088, 899)
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	local x, y = env.ns.TrackerPlacement(1828, 2088, 899, 2133)
	eq({ m.point[1], m.point[2], m.point[3] }, { "CENTER", UIParent, "BOTTOMLEFT" }, "anchored from the bottom left")
	ok(math.abs(m.point[4] * m.scale - x) < .01 and math.abs(m.point[5] * m.scale - y) < .01, "next to the tracker")
	eq(m.dir, -1, "ribbon unfurls left"); eq(m.ribbon.point[1], "RIGHT", "ribbon hangs off the medallion's left")
end)

test("toast: a tracker on the left mirrors it", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	tracker(40, 300, 899)
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	eq(m.dir, 1, "ribbon unfurls right"); eq(m.ribbon.point[1], "LEFT", "ribbon off the medallion's right")
end)

test("toast: follows the tracker when Edit Mode moves it", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local t = tracker(1828, 2088, 899)
	env.ns:Record("A", "Fortitude", nil, false, "Player-1-1"); env.tick(1); env.ns:HideMedallion()
	t.GetTop = function() return 600 end
	env.ns:Record("B", "Fortitude", nil, false, "Player-1-2"); env.tick(1)
	ok(math.abs(m.point[5] * m.scale - (600 - 38)) < .01, "moved down with it")
end)

test("toast: a hidden tracker falls back under the minimap", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	tracker(1828, 2088, 899, false)
	env.ns:Record("A", "Fortitude", nil, false, "Player-1-1")
	eq(m.point[3], "TOPRIGHT", "fallback"); eq(m.dir, -1, "unfurls left")
end)

test("toast: a scaled tracker's edges are converted to UIParent units", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	tracker(2000, 2300, 1000, true, 0.8)
	env.ns:Record("A", "Fortitude", nil, false, "Player-1-1")
	local x, y = env.ns.TrackerPlacement(1600, 1840, 800, 2133)
	ok(math.abs(m.point[4] * m.scale - x) < .01 and math.abs(m.point[5] * m.scale - y) < .01, "converted")
end)

test("toast: a dragged position wins and picks the direction by screen half", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	tracker(1828, 2088, 899)
	env.ns.db.positions.Toast = { -400, 300 }
	env.ns:Record("A", "Fortitude", nil, false, "Player-1-1")
	eq(m.point[3], "BOTTOM", "saved anchor"); eq(m.dir, 1, "left half unfurls right")
	env.ns:HideMedallion(); env.ns.db.positions.Toast = { 400, 300 }
	env.ns:Record("B", "Fortitude", nil, false, "Player-1-2")
	eq(m.dir, -1, "right half unfurls left")
end)

test("review: dragging across the middle moves the mouse area with the ribbon", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local insets
	m.SetHitRectInsets = function(_, l, r) insets = { l, r } end
	SlashCmdList.IMMERSEMEENCOUNTERS("move"); env.tick(1)
	eq(m.dir, -1, "fallback unfurls left"); ok(insets[1] < 0 and insets[2] == 0, "mouse area on the left")
	m.GetCenter = function() return 100, 400 end   -- dropped on the left half
	m.scripts.OnDragStop(m)
	eq(m.dir, 1, "now unfurls right"); ok(insets[1] == 0 and insets[2] < 0, "mouse area followed to the right")
end)

test("toast: pass is a quiet × in the ribbon's top-right corner", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local e = env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	eq(m.close.action, "dismiss", "the × passes"); ok(m.close.parent == m.ribbon, "not in the answers row")
	eq({ m.close.point[1], m.close.point[3] }, { "TOPRIGHT", "TOPRIGHT" }, "top-right corner"); ok(m.close.point[2] == m.ribbon, "top-right corner")
	m.close:Click()
	eq(m.state, "folding", "folds"); eq(e.status, "dismissed", "passed")
end)

test("toast: right-click anywhere passes; left-click does nothing", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	local e = env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	m.scripts.OnMouseUp(m, "LeftButton"); eq(m.state, "open", "left click ignored")
	m.scripts.OnMouseUp(m, "RightButton"); eq(e.status, "dismissed", "right click passes")
end)

test("toast: the tooltip grows away from the tracker, never over it", function()
	local env = MockUI(FILES)
	local m = ImmerseMeEncounters_Medallion
	env.ns:Record("Aeloria", "Fortitude", nil, false, "Player-1-1"); env.tick(1)
	env.hover(m, true)
	eq(m.dir, -1, "fallback: tracker side on the right")
	eq({ GameTooltip.point[1], GameTooltip.point[3] }, { "BOTTOMRIGHT", "TOPRIGHT" }, "pinned at the medallion end, growing left"); ok(GameTooltip.point[2] == m.ribbon, "pinned at the medallion end, growing left")
	env.hover(m, false); env.ns:HideMedallion()
	env.ns.db.positions.Toast = { -400, 300 }   -- left half: unfurls right
	env.ns:Record("B", "Fortitude", nil, false, "Player-1-2"); env.tick(1); env.hover(m, true)
	eq({ GameTooltip.point[1], GameTooltip.point[3] }, { "BOTTOMLEFT", "TOPLEFT" }, "pinned at the medallion end, growing right"); ok(GameTooltip.point[2] == m.ribbon, "pinned at the medallion end, growing right")
end)

-- Return the blessing: a fourth row when the player knows a buff that fits the giver.
local function paladin(env, giver)
	env.myClass, env.spells = "PALADIN", { ["Blessing of Kings"] = true }
	GetPlayerInfoByGUID = function() return "Mage", giver or "MAGE" end
	local e = env.ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	env.tick(1)
	return ImmerseMeEncounters_Medallion, e
end

test("return row: shown under the buttons when a buff fits", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	eq(m.returnRow:IsShown(), true, "row shown")
	ok(m.returnRow.text.value:find("Return Kings", 1, true), "label")
	eq(m.ribbonHeight, 68 + 24, "one row taller")
	ok(m.buttons.point[3] > 10, "buttons moved up for the row")
	ok(m.ribbon.width >= 6 * #m.returnRow.text.value + 45, "wide enough for the row")
end)

test("return row: absent when nothing fits", function()
	local env = MockUI(FILES)
	env.myClass, env.spells = "MAGE", { ["Arcane Intellect"] = true }
	GetPlayerInfoByGUID = function() return "Rogue", "ROGUE" end
	env.ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1"); env.tick(1)
	local m = ImmerseMeEncounters_Medallion
	eq(m.returnRow:IsShown(), false, "no row"); eq(m.ribbonHeight, 68, "today's height")
	eq(m.buttons.point[3], 10, "buttons where they were")
end)

test("return row: stays after Thank, fades on the normal timer", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	local w, h = m.ribbon.width, m.ribbonHeight
	env.press("THANK")
	ok(m.answer.value:find("Thanked Aeloria", 1, true), "top answered")
	eq(m.buttons:IsShown(), false, "answers replaced")
	eq(m.ribbon.width, w, "same width"); eq(m.ribbonHeight, h, "same height")
	eq(m.returnRow:IsShown(), true, "row stays")
	env.tick(3); eq(m:IsShown(), true, "not folded after the hold")
	env.tick(14); eq(m:IsShown(), false, "faded on the normal timer")
end)

test("return row: cast first, then Thank, folds", function()
	local env = MockUI(FILES)
	local m, e = paladin(env)
	env.ns:OnReturned(e)
	ok(m.returnRow.text.value:find("Blessed Aeloria", 1, true), "class verb")
	eq(m.buttons:IsShown(), true, "Thank still there")
	env.press("THANK")
	env.tick(3); eq(m:IsShown(), false, "both done: folded")
end)

test("return row: right-click after Thank folds without an error", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	env.press("THANK")
	m.scripts.OnMouseUp(m, "RightButton")
	eq(m.error, false, "no error")
	env.tick(1); eq(m:IsShown(), false, "folded")
end)

test("return row: greyed without mana", function()
	local env = MockUI(FILES)
	env.noMana = true
	local m = paladin(env)
	eq(m.returnRow:IsShown(), true, "shown"); eq(m.returnRow.usable, false, "greyed")
end)

test("return row: tooltip says why", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	m.mouse = true -- the row lies inside the toast's area
	env.hover(m.returnRow, true)
	local lines = table.concat(GameTooltip.lines, "|")
	ok(lines:find("Blessing of Kings", 1, true), "spell"); ok(lines:find("Mage · helps every class", 1, true), "why")
	env.tick(30); eq(m:IsShown(), true, "hovering the row pauses the timer")
end)

-- The secure button over the return row: what a click or the key would cast.
local function attrs() return rawget(ImmerseMeEncounters_Return, "attrs") or {} end

test("return button: armed as a macro for a stranger", function()
	local env = MockUI(FILES)
	paladin(env)
	eq(attrs().type, "macro", "macro")
	eq(attrs().macrotext, "/cleartarget\n/target [noexists] Aeloria\n/cast [@target,exists] Blessing of Kings\n/cleartarget", "target, cast, clear")
	eq(ImmerseMeEncounters_Return:IsShown(), true, "over the row")
end)

test("return button: restores the target, rebuilt on target change", function()
	local env = MockUI(FILES)
	paladin(env)
	env.hasTarget = true
	env.fire("PLAYER_TARGET_CHANGED")
	ok(attrs().macrotext:find("/targetlasttarget$"), "back to the last target")
end)

test("return button: casts on the unit when there is one", function()
	local env = MockUI(FILES)
	env.units.target = "Player-1-1"
	paladin(env)
	eq(attrs().type, "spell"); eq(attrs().spell, "Blessing of Kings"); eq(attrs().unit, "target")
	eq(attrs().macrotext, nil, "no macro")
end)

test("return button: disarmed when combat starts", function()
	local env = MockUI(FILES)
	paladin(env)
	env.fire("PLAYER_REGEN_DISABLED")   -- fires just before lockdown
	eq(attrs().type, nil, "nothing to cast"); eq(ImmerseMeEncounters_Return:IsShown(), false, "hidden")
end)

test("return button: never changes attributes in combat", function()
	local env = MockUI(FILES)
	paladin(env)
	env.combat = true
	env.ns:DisarmReturn()
	eq(attrs().type, "macro", "left alone in combat")
end)

test("return button: no type after the toast folds", function()
	local env = MockUI(FILES)
	paladin(env)
	env.tick(20)
	eq(ImmerseMeEncounters_Medallion:IsShown(), false, "faded")
	eq(attrs().type, nil, "the key does nothing")
end)

test("return button: no type without mana, after the cast, or for a demo", function()
	local env = MockUI(FILES)
	env.noMana = true
	paladin(env); eq(attrs().type, nil, "no mana")
	env = MockUI(FILES)
	local m, e = paladin(env)
	env.ns:OnReturned(e); eq(attrs().type, nil, "already returned")
	env = MockUI(FILES)
	env.myClass, env.spells = "PALADIN", { ["Blessing of Kings"] = true }
	SlashCmdList.IMMERSEMEENCOUNTERS("demo"); env.tick(1)
	eq(ImmerseMeEncounters_Medallion.returnRow:IsShown(), true, "preview row")
	eq(attrs().type, nil, "a preview casts nothing")
end)

test("return button: a click marks the return pending, the cast lands", function()
	local env = MockUI(FILES)
	local m, e = paladin(env)
	ImmerseMeEncounters_Return:Click()
	eq(env.ns.pendingReturn.spell, "Blessing of Kings", "pending")
	env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", "Blessing of Kings")
	eq(e.returned, "Blessing of Kings", "returned")
	ok(m.returnRow.text.value:find("Blessed Aeloria", 1, true), "the row says so")
end)

test("bindings: the key clicks the return button", function()
	MockUI(FILES)
	local fh = assert(io.open("Bindings.xml")); local xml = fh:read("*a"); fh:close()
	ok(xml:find('name="CLICK ImmerseMeEncounters_Return:LeftButton"', 1, true), "binding")
	eq(_G["BINDING_NAME_CLICK ImmerseMeEncounters_Return:LeftButton"], "Return the blessing")
end)

test("return button: a giver under the mouse or on a nameplate still gets the name macro", function()
	local env = MockUI(FILES)
	UnitTokenFromGUID = function() return "nameplate3" end
	env.units.mouseover, env.units.nameplate3 = "Player-1-1", "Player-1-1"
	paladin(env)
	eq(attrs().type, "macro", "no token that can change hands before the click")
end)

test("return button: only the left button casts; right-click passes", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	eq(ImmerseMeEncounters_Return.clicks, { "LeftButtonUp", "LeftButtonDown" }, "left button only")
	ImmerseMeEncounters_Return.scripts.OnMouseUp(ImmerseMeEncounters_Return, "RightButton")
	env.tick(1); eq(m:IsShown(), false, "passed")
end)

test("return row: right-click on the unarmed row passes too", function()
	local env = MockUI(FILES)
	env.noMana = true
	local m = paladin(env)
	m.returnRow.scripts.OnMouseUp(m.returnRow, "RightButton")
	env.tick(1); eq(m:IsShown(), false, "passed")
end)

test("return button: /ime debug traces arming, pointer and click", function()
	local env = MockUI(FILES)
	local said = {}
	DEFAULT_CHAT_FRAME = { AddMessage = function(_, t) said[#said + 1] = t end }
	env.ns.debug = true
	paladin(env)
	env.hover(ImmerseMeEncounters_Return, true)
	ImmerseMeEncounters_Return.scripts.OnClick(ImmerseMeEncounters_Return, "LeftButton", false)
	local all = table.concat(said, "|")
	ok(all:find("macro /cleartarget ; /target [noexists] Aeloria", 1, true), "armed: " .. all)
	ok(all:find("pointer on the button", 1, true), "pointer")
	ok(all:find("clicked LeftButton up, type macro", 1, true), "click")
end)

test("return button: targets the full two-part name; the toast shows it", function()
	local env = MockUI(FILES)
	env.myClass, env.spells = "PALADIN", { ["Blessing of Kings"] = true }
	GetPlayerInfoByGUID = function() return "Mage", "MAGE" end
	env.ns:Record("Enyrea", "Arcane Intellect", nil, false, "Player-1-1", "Enyrea Moondew"); env.tick(1)
	ok(attrs().macrotext:find("/targetexact Enyrea Moondew\n/target [noexists] Enyrea\n", 1, true), "full name, then the first")
	ok(not attrs().macrotext:find("-", 1, true), "never a dash")
	eq(ImmerseMeEncounters_Medallion.name.value, "Enyrea Moondew", "on the toast")
	env.press("THANK")
	eq(env.sent[1], { "THANK", "Enyrea" }, "the emote keeps the first name")
	ok(ImmerseMeEncounters_Medallion.answer.value:find("Thanked Enyrea Moondew", 1, true), "answer line")
end)

test("return row: greys out live while a visible giver is out of range", function()
	local env = MockUI(FILES)
	UnitTokenFromGUID = function() return "nameplate3" end
	env.units.nameplate3 = "Player-1-1"
	env.inRange = 0
	local m = paladin(env)
	env.tick(0.5)
	ok(m.returnRow.text.value:find("Kings · out of range", 1, true), "out of range: " .. m.returnRow.text.value)
	eq(m.returnRow.text.color, { .698, .643, .533 }, "linen")
	eq(attrs().type, "macro", "still clickable, the cast uses the name")
	env.inRange = 1; env.tick(0.5)
	ok(m.returnRow.text.value:find("Return Kings", 1, true), "back in range")
end)

test("return row: says so after the game refuses a stranger as out of range", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	ImmerseMeEncounters_Return:Click()
	env.fire("UI_ERROR_MESSAGE", 51, "Out of range.")
	ok(m.returnRow.text.value:find("Out of range — try again", 1, true), "explained: " .. m.returnRow.text.value)
	eq(attrs().type, "macro", "still armed to try again")
	ImmerseMeEncounters_Return:Click()
	env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", "Blessing of Kings")
	ok(m.returnRow.text.value:find("Blessed Aeloria", 1, true), "then it lands")
end)

-- Follow-up minors.
test("return button: the key with nothing armed leaves nothing pending", function()
	local env = MockUI(FILES)
	env.myClass, env.spells = "PALADIN", { ["Blessing of Kings"] = true }
	SlashCmdList.IMMERSEMEENCOUNTERS("demo"); env.tick(1)
	ImmerseMeEncounters_Return:Click()
	eq(env.ns.pendingReturn, nil, "a demo click is no return")
end)

test("return button: armed only once the ribbon is open, gone as it folds", function()
	local env = MockUI(FILES)
	env.myClass, env.spells = "PALADIN", { ["Blessing of Kings"] = true }
	GetPlayerInfoByGUID = function() return "Mage", "MAGE" end
	env.ns:Record("Aeloria", "Arcane Intellect", nil, false, "Player-1-1")
	env.tick(0.3)
	eq(attrs().type, nil, "not while unfurling"); eq(ImmerseMeEncounters_Return:IsShown(), false, "hidden")
	env.tick(1); eq(attrs().type, "macro", "open: armed")
	local m = ImmerseMeEncounters_Medallion
	m.scripts.OnMouseUp(m, "RightButton")
	env.tick(0.05)
	eq(attrs().type, nil, "folding: disarmed"); eq(ImmerseMeEncounters_Return:IsShown(), false, "hidden")
end)

test("return row: hovering still pauses the timer after Thank", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	env.hover(m, true)
	env.press("THANK")
	env.tick(30); eq(m:IsShown(), true, "paused while the pointer stays on it")
end)

test("return row: the tooltip is the spell's own, plus why", function()
	local env = MockUI(FILES)
	local m = paladin(env)
	C_Spell = { GetSpellInfo = function(s) if s == "Blessing of Kings" then return { spellID = 20217 } end end }
	m.mouse = true
	env.hover(m.returnRow, true)
	local lines = table.concat(GameTooltip.lines, "|")
	ok(lines:find("spell:20217", 1, true), "spell tooltip: " .. lines)
	ok(lines:find("Mage · helps every class", 1, true), "why")
	C_Spell = nil
end)
