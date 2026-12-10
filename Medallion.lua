-- ImmerseMe: Encounters. The encounter toast: the Encounters emblem in a compass ring beside the
-- quest objectives tracker, with a leather ribbon that unfurls towards the middle of the screen to
-- say who blessed you, with what, and how to answer. The buttons are always there; hovering pauses
-- the countdown. Anchored to UIParent; reads only the client's ObjectiveTrackerFrame edges.
local _, ns = ...
local MEDIA = "Interface\\AddOns\\ImmerseMe_Encounters\\Media\\"
-- Spec tokens (docs/encounters-spec.md, section 2).
local BRONZE = {.443,.345,.216}
local GOLD, LINEN = {.847,.729,.478}, {.698,.643,.533}
local IVORY, SAGE = {.945,.878,.690}, {.576,.698,.604}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t "
local GAP, VERB_GAP = 6, 4        -- between buttons; between the name and "blessed you"
local VERB = "blessed you"
local M = ns.medallion
local TAIL, TUCK = 11, 9          -- swallowtail width; how far the ribbon tucks under the medallion
local AIR = 10                    -- breathing room between the text and either end of the ribbon
local INSET = TUCK + 5 + AIR      -- the medallion's side: the tuck, the ring's overhang, then air
-- Ribbon width around the widest line: INSET on the medallion's side, the tail and air on the other.
local PAD = INSET + TAIL + AIR
-- Line tops and the button row's bottom, from the ribbon's edges (ribbonHeight 68).
local NAME_Y, SPELL_Y, BUTTONS_Y = -11, -28, 10
local BUTTON_HEIGHT, BUTTON_PAD = 16, 16
local FADE_IN = 0.25              -- the medallion appears before the ribbon unfurls

local f = CreateFrame("Frame", "ImmerseMeEncounters_Medallion", UIParent)
f:SetSize(M.size, M.size)
f:SetFrameStrata("MEDIUM")
f:SetScale(M.scale)               -- every size below is at 1:1; the whole toast scales together
f:EnableMouse(true)
f:Hide()
f.hovered, f.width, f.target, f.t, f.error, f.ribbonHeight = false, 0, 0, 0, false, M.ribbonHeight
f.unlocked = false
f.pick, f.rowUsable, f.answeredTop, f.returnDone = false, false, false, false
-- returnFar: a visible giver is out of range now; returnMissed: the game just refused the cast
-- as out of range. Both only change the row's words; the button stays armed to try again.
f.returnFar, f.returnMissed, f.rangeT = false, false, 0

-- The ribbon sits below the medallion's art, so it is a child at a lower level than `disc`.
local ribbon = CreateFrame("Frame", nil, f)
ribbon:SetFrameLevel(f:GetFrameLevel() + 1)
ribbon:SetHeight(M.ribbonHeight)
if ribbon.SetClipsChildren then ribbon:SetClipsChildren(true) end
local tail = ribbon:CreateTexture(nil, "ARTWORK")
tail:SetTexture(MEDIA .. "ribbon_tail")
tail:SetWidth(TAIL)
local ribbonBody = ribbon:CreateTexture(nil, "BACKGROUND")
ribbonBody:SetTexture(MEDIA .. "ribbon_body")
local function band()
    local t = ribbon:CreateTexture(nil, "BORDER")
    t:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 1)
    t:SetHeight(1)
    return t
end
local edgeTop, edgeBottom = band(), band()
-- Anchors that depend on the ribbon's direction are set in applyDirection.
local function line(font, color)
    local fs = ribbon:CreateFontString(nil, "OVERLAY", font)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetShadowOffset(1, -1)
    return fs
end
-- Line 1: "Aeloria blessed you"; line 2: the spell; line 3: the buttons.
local name = line("GameFontNormal", IVORY)
local verb = ribbon:CreateFontString(nil, "OVERLAY", "GameFontNormal")
verb:SetPoint("LEFT", name, "RIGHT", VERB_GAP, 0)
verb:SetText(VERB)
verb:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
verb:SetShadowOffset(1, -1)
local spell = line("GameFontHighlightSmall", LINEN)
local timer = ribbon:CreateTexture(nil, "OVERLAY")
timer:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], .6)
timer:SetHeight(1)

local disc = CreateFrame("Frame", nil, f)
disc:SetFrameLevel(f:GetFrameLevel() + 3)
disc:SetAllPoints(f)
local icon = disc:CreateTexture(nil, "ARTWORK")
icon:SetSize(24, 24)
icon:SetPoint("CENTER")
icon:SetTexture(MEDIA .. "medallion_emblem")
local ring = disc:CreateTexture(nil, "OVERLAY")
ring:SetTexture(MEDIA .. "medallion_ring")
ring:SetSize(40, 40)
ring:SetPoint("CENTER")
local count = disc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
count:SetPoint("TOP", disc, "BOTTOM", 0, -4)
count:SetTextColor(LINEN[1], LINEN[2], LINEN[3])
count:Hide()

-- The answer buttons along the bottom of the ribbon.
local buttons = CreateFrame("Frame", nil, ribbon)
buttons:SetSize(1, BUTTON_HEIGHT)
buttons:Hide()
-- Once answered, the buttons give way to this sage line, in the same place.
local answer = line("GameFontNormalSmall", SAGE)
answer:Hide()
f.answer = answer

-- Hearthbound buttons, as in UI.lua's panels: gold words on bronze relief, ivory on hover.
local ACTIONS = {
    { action = "THANK", label = "Thank", color = GOLD },
    { action = "BOW", label = "Bow", color = GOLD },
    { action = "whisper", label = "Whisper", color = GOLD },
}
local respond, showTooltip   -- defined below
-- Full text width. A FontString with a set width reports at most that width, so measure unbounded.
local function measure(fs)
    if fs.GetUnboundedStringWidth then return fs:GetUnboundedStringWidth() end
    fs:SetWidth(0)
    return fs:GetStringWidth()
end
local function paint(b, hovered)
    if b.SetBackdropColor then
        if hovered then b:SetBackdropColor(.42, .31, .18, 1) else b:SetBackdropColor(.23, .18, .12, 1) end
        if hovered then b:SetBackdropBorderColor(.75, .57, .30, 1) else b:SetBackdropBorderColor(.57, .43, .25, 1) end
    end
    local c = hovered and IVORY or b.color
    b.text:SetTextColor(c[1], c[2], c[3])
end
local list = {}
for i, a in ipairs(ACTIONS) do
    local b = CreateFrame("Button", nil, buttons, "BackdropTemplate")
    b:SetHeight(BUTTON_HEIGHT)
    b.action, b.color = a.action, a.color
    if b.SetBackdrop then
        b:SetBackdrop({ bgFile = MEDIA .. "button_surface", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(a.label)
    b.text:SetShadowOffset(1, -1)
    paint(b, false)
    -- The words say what they do; the toast's own tooltip stays up while pointing at them.
    b:SetScript("OnEnter", function(self) paint(self, true) end)
    b:SetScript("OnLeave", function(self) paint(self, false) end)
    b:SetScript("OnClick", function() respond(a.action) end)
    list[i] = b
end
-- Lays the buttons out left to right; re-run on every show, once fonts are certainly loaded.
local function layoutButtons()
    local x = 0
    for i, b in ipairs(list) do
        local w = measure(b.text) + BUTTON_PAD
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("LEFT", x, 0)
        x = x + w + (i < #list and GAP or 0)
    end
    f.buttonsWidth = x
    buttons:SetWidth(math.max(1, x))
end
layoutButtons()

-- Pass: a quiet × in the ribbon's top-right corner, apart from the answers (the usual place for
-- closing a window). Two thin strokes rather than a glyph, so it looks the same in every font.
local CLOSE, CLOSE_ROOM = 18, 22   -- the clickable square; room kept for it on the name line
local close = CreateFrame("Button", nil, ribbon)
close:SetSize(CLOSE, CLOSE)
close.action, close.strokes = "dismiss", {}
for i, angle in ipairs({ 45, -45 }) do
    local t = close:CreateTexture(nil, "OVERLAY")
    t:SetSize(10, 2)
    t:SetPoint("CENTER")
    t:SetColorTexture(1, 1, 1, 1)
    if t.SetRotation then t:SetRotation(math.rad(angle)) end
    close.strokes[i] = t
end
local function paintClose(hovered)
    local c = hovered and IVORY or LINEN
    for _, t in ipairs(close.strokes) do t:SetVertexColor(c[1], c[2], c[3], hovered and 1 or .7) end
end
paintClose(false)
close:SetScript("OnEnter", function() paintClose(true) end)
close:SetScript("OnLeave", function() paintClose(false) end)
close:SetScript("OnClick", function() respond("dismiss") end)

f.close = close

-- Return the blessing: a fourth row under a thin rule, "[icon] Return Kings", shown only when the
-- player knows a buff that fits the giver. It finishes on its own: thanking leaves it up, and
-- casting turns it into "✓ Blessed Aeloria". The secure button that casts lies over it.
local ROW, ICON = M.returnRow, 14
local returnRow = CreateFrame("Button", nil, ribbon)
returnRow:SetHeight(ROW - 6)
returnRow:Hide()
returnRow.usable = true
local rule = returnRow:CreateTexture(nil, "BORDER")
rule:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], .8)
rule:SetHeight(1)
rule:SetPoint("BOTTOMLEFT", returnRow, "TOPLEFT", 0, 3)
rule:SetPoint("BOTTOMRIGHT", returnRow, "TOPRIGHT", 0, 3)
local rowIcon = returnRow:CreateTexture(nil, "ARTWORK")
rowIcon:SetSize(ICON, ICON)
rowIcon:SetPoint("LEFT")
local rowText = returnRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
rowText:SetJustifyH("LEFT")
rowText:SetWordWrap(false)
rowText:SetShadowOffset(1, -1)
returnRow.rule, returnRow.icon, returnRow.text = rule, rowIcon, rowText
f.returnRow = returnRow

local function myClass() return UnitClass and select(2, UnitClass("player")) end
local function rowWidth()
    return measure(rowText) + (rowIcon:IsShown() and ICON + 4 or 0)
end
-- Draws the row for f.pick: the offer (gold; linen when there is no mana) or, once cast, the
-- sage "✓ Blessed Aeloria" in the player's class verb.
local function paintRow()
    local p = f.pick
    if not p then returnRow:Hide(); return end
    rowText:ClearAllPoints()
    if f.returnDone then
        rowIcon:Hide()
        rowText:SetPoint("LEFT")
        rowText:SetText(CHECK .. (ns.returnVerb[myClass()] or "Blessed") .. " " .. ns.SafeText(ns.FullName(f.entry)))
        rowText:SetTextColor(SAGE[1], SAGE[2], SAGE[3])
    else
        local tex = ns.SpellTexture(p.spell)
        rowIcon:SetTexture(tex)
        rowIcon:SetShown(tex ~= nil)
        rowText:SetPoint("LEFT", tex and ICON + 4 or 0, 0)
        local label, dim = "Return " .. p.short, not f.rowUsable
        if f.returnMissed then label, dim = "Out of range — try again", true
        elseif f.returnFar then label, dim = p.short .. " · out of range", true end
        if rowIcon.SetDesaturated then rowIcon:SetDesaturated(dim) end
        rowText:SetText(label)
        local c = dim and LINEN or GOLD
        rowText:SetTextColor(c[1], c[2], c[3])
    end
    returnRow.usable = f.rowUsable
    returnRow:Show()
end
-- With the row up, the answer buttons sit one row higher.
local function anchorRows()
    buttons:ClearAllPoints()
    buttons:SetPoint("BOTTOMLEFT", f.inset, BUTTONS_Y + (f.pick and ROW or 0))
    answer:ClearAllPoints()
    answer:SetPoint("LEFT", buttons, "LEFT", 0, 0)
    returnRow:ClearAllPoints()
    returnRow:SetPoint("BOTTOMLEFT", f.inset, 6)
end
f.ribbon, f.tail, f.name, f.verb, f.spell, f.timer, f.icon, f.ring, f.count, f.disc, f.buttons =
    ribbon, tail, name, verb, spell, timer, icon, ring, count, disc, buttons

-- dir 1: the ribbon hangs off the medallion's right and unfurls right; -1: off its left, unfurling
-- left. The swallowtail is always at the far end; text starts after whichever end is on the left.
local function applyDirection(dir)
    f.dir = dir
    local right = dir == 1
    local inner, outer = right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT"
    f.inset = right and INSET or TAIL + AIR
    ribbon:ClearAllPoints()
    if right then ribbon:SetPoint("LEFT", f, "RIGHT", -TUCK, 0) else ribbon:SetPoint("RIGHT", f, "LEFT", TUCK, 0) end
    tail:ClearAllPoints(); tail:SetPoint("TOP" .. outer); tail:SetPoint("BOTTOM" .. outer)
    if right then tail:SetTexCoord(1, 0, 0, 1) else tail:SetTexCoord(0, 1, 0, 1) end
    ribbonBody:ClearAllPoints()
    ribbonBody:SetPoint("TOP" .. inner, ribbon, "TOP" .. inner)
    ribbonBody:SetPoint("BOTTOM" .. outer, tail, "BOTTOM" .. inner)
    for _, e in ipairs({ { edgeTop, "TOP" }, { edgeBottom, "BOTTOM" } }) do
        e[1]:ClearAllPoints()
        e[1]:SetPoint(e[2] .. inner, ribbon, e[2] .. inner)
        e[1]:SetPoint(e[2] .. outer, tail, e[2] .. inner)
    end
    name:ClearAllPoints(); name:SetPoint("TOPLEFT", f.inset, NAME_Y)
    spell:ClearAllPoints(); spell:SetPoint("TOPLEFT", f.inset, SPELL_Y)
    timer:ClearAllPoints(); timer:SetPoint("BOTTOMLEFT", f.inset, 3)
    anchorRows()
    -- The × sits level with the name, just inside the text area's right edge.
    close:ClearAllPoints()
    close:SetPoint("TOPRIGHT", ribbon, "TOPRIGHT", -((right and TAIL + AIR or INSET) - 6), -6)
    if f.setWidth then f.setWidth(f.width) end   -- the mouse area follows the new side
end

local function setWidth(w)
    w = w or 0
    f.width = w
    ribbon:SetWidth(math.max(1, w))
    local a = math.max(0, math.min(1, (w - PAD) / 20 + 1))
    name:SetAlpha(a); verb:SetAlpha(a); spell:SetAlpha(a); buttons:SetAlpha(a); close:SetAlpha(a); returnRow:SetAlpha(a); answer:SetAlpha(a)
    -- Mouse area: the medallion plus the ribbon beside it (the ribbon is taller than the disc).
    local over, reach = math.max(0, (f.ribbonHeight - M.size) / 2), math.max(0, w - TUCK)
    if f.SetHitRectInsets then
        if f.dir == 1 then f:SetHitRectInsets(0, -reach, -over, -over) else f:SetHitRectInsets(-reach, 0, -over, -over) end
    end
end

f.setWidth = setWidth

-- The client's objectives tracker edges in UIParent units, or nothing when it isn't there.
local function trackerEdges()
    local t = ObjectiveTrackerFrame
    if not t or not t:IsShown() then return end
    local l, r, top = t:GetLeft(), t:GetRight(), t:GetTop()
    if not (l and r and top) then return end
    local ts, us = t:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local k = (type(ts) == "number" and type(us) == "number" and us > 0) and ts / us or 1
    return l * k, r * k, top * k
end

-- Worked out afresh at every show, so moving the tracker in Edit Mode needs no reload.
-- A scaled frame reads its offsets in its own units: divide to stay where UIParent means.
function ns:LayoutMedallion()
    f:ClearAllPoints()
    local s = M.scale
    local x, y = self:ToastOffset()
    if x then   -- dragged with /ime move: unfurl towards the middle of the screen
        f:SetPoint("CENTER", UIParent, "BOTTOM", x / s, y / s)
        applyDirection(x < 0 and 1 or -1)
        return
    end
    local l, r, top = trackerEdges()
    if l then
        local cx, cy, dir = self.TrackerPlacement(l, r, top, UIParent:GetWidth())
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / s, cy / s)
        applyDirection(dir)
        return
    end
    f:SetPoint("CENTER", UIParent, "TOPRIGHT", M.fallbackX / s, M.fallbackY / s)
    applyDirection(-1)
end

function ns:RefreshMedallionCount()
    local n = self:Waiting(f.entry)
    count:SetText(tostring(n))
    count:SetShown(n > 0)
end

local function edges(color)
    edgeTop:SetColorTexture(color[1], color[2], color[3], 1)
    edgeBottom:SetColorTexture(color[1], color[2], color[3], 1)
end
f.edges = edges
local function ownsTooltip()
    if not GameTooltip then return false end
    if GameTooltip:IsOwned(f) then return true end
    if GameTooltip:IsOwned(close) or GameTooltip:IsOwned(returnRow) then return true end
    if ns.returnButton and GameTooltip:IsOwned(ns.returnButton) then return true end
    for _, b in ipairs(list) do if GameTooltip:IsOwned(b) then return true end end
    return false
end

-- Above the ribbon, pinned at its medallion end and growing away from the tracker.
local function anchorTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    if f.dir == 1 then GameTooltip:SetPoint("BOTTOMLEFT", ribbon, "TOPLEFT", 0, 4)
    else GameTooltip:SetPoint("BOTTOMRIGHT", ribbon, "TOPRIGHT", 0, 4) end
end
-- The return row's tooltip: the spell, and why it suits the giver ("Mage · uses mana").
local function rowTooltip(owner)
    local p, e = f.pick, f.entry
    if not p or not e or f.returnDone or not GameTooltip then return end
    anchorTooltip(owner)
    local id = ns.SpellID(p.spell)
    if id and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(id)
    else GameTooltip:AddLine(p.spell, GOLD[1], GOLD[2], GOLD[3]) end
    local class = e.demo and "MAGE" or e.class or ""
    GameTooltip:AddLine(class:sub(1, 1) .. class:sub(2):lower() .. " · " .. p.why, .5, .5, .5)
    if not f.rowUsable then GameTooltip:AddLine("Not enough mana.", IVORY[1], IVORY[2], IVORY[3]) end
    if e.demo then GameTooltip:AddLine("Preview: nothing is cast.", .5, .5, .5) end
    GameTooltip:Show()
end

function showTooltip()
    local e = f.entry
    if not e or not GameTooltip then return end
    anchorTooltip(f)
    GameTooltip:AddLine("A passing kindness", 1, .82, 0)
    GameTooltip:AddDoubleLine("From", ns.SafeText(ns.FullName(e)), .5, .5, .5, 1, 1, 1)
    local s = e.icon and ("|T" .. e.icon .. ":14|t " .. e.spell) or e.spell
    GameTooltip:AddDoubleLine("Blessing", s, .5, .5, .5, 1, 1, 1)
    if e.demo then GameTooltip:AddLine("Preview: nothing is sent.", .5, .5, .5) end
    if f.error then GameTooltip:AddLine(f.error, IVORY[1], IVORY[2], IVORY[3], true) end
    GameTooltip:Show()
end

-- Pointing anywhere at the toast pauses its countdown and shows the tooltip; nothing moves.
local function setHover(on)
    if on and f.state ~= "open" and f.state ~= "arriving" then return end
    f.hovered = on
    if on then
        -- Hovering while it fades brings it back: keep at least a fade's worth of time.
        f.untilTime = math.max(f.untilTime or 0, GetTime() + M.fadeOut)
        f:SetAlpha(1)
        showTooltip()
    elseif ownsTooltip() then GameTooltip:Hide() end
end
local function pointerOver()
    local over, reach = math.max(0, (f.ribbonHeight - M.size) / 2), math.max(0, f.width - TUCK)
    if f.dir == 1 then return f:IsMouseOver(over, -over, 0, reach) end
    return f:IsMouseOver(over, -over, -reach, 0)
end
f:SetScript("OnEnter", function() setHover(true) end)
-- Right-click anywhere on the toast passes, like the ×.
local function pass(button)
    if button == "RightButton" and (f.state == "open" or f.state == "arriving") then respond("dismiss") end
end
f:SetScript("OnMouseUp", function(_, button) pass(button) end)
f:SetScript("OnLeave", function() if not pointerOver() then setHover(false) end end)
-- Pointing at the return row (or the secure button over it) pauses the toast like the rest of it,
-- and explains the pick instead of the encounter.
function f.rowEnter(owner)
    setHover(true)
    if f.hovered then rowTooltip(owner or returnRow) end
end
function f.rowLeave()
    if pointerOver() then if f.hovered then showTooltip() end else setHover(false) end
end
returnRow:SetScript("OnEnter", function(self) f.rowEnter(self) end)
returnRow:SetScript("OnLeave", function() f.rowLeave() end)
returnRow:SetScript("OnMouseUp", function(_, button) pass(button) end)

-- The cast itself. An addon cannot cast on its own: a secure button does, on the player's click or
-- the "Return the blessing" key (Bindings.xml clicks it by name). It lies over the return row while
-- there is something to cast, and is parented to UIParent so hiding the toast never touches a
-- protected frame. Its attributes change only out of combat; the toast never shows in combat, and
-- PLAYER_REGEN_DISABLED (just before lockdown) disarms it.
local secure = CreateFrame("Button", "ImmerseMeEncounters_Return", UIParent, "SecureActionButtonTemplate")
-- Left button only (the key sends LeftButton), on either setting of "cast on key down".
-- A right-click passes, as anywhere else on the toast.
secure:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
secure:SetScript("OnMouseUp", function(_, button) pass(button) end)
secure:SetFrameStrata("MEDIUM")
secure:SetFrameLevel(f:GetFrameLevel() + 6)
secure:Hide()
ns.returnButton = secure
-- /ime debug: says what the button holds, when the pointer reaches it and when it is clicked.
local function trace(msg) if ns.debug then ns:Feedback("Return: " .. msg) end end
secure:SetScript("OnEnter", function(self) trace("pointer on the button"); f.rowEnter(self) end)
secure:SetScript("OnLeave", function() f.rowLeave() end)
-- Runs after the secure action: remember what was cast, so the landed spell can be matched.
secure:HookScript("OnClick", function(_, button, down)
    trace(("clicked %s %s, type %s"):format(tostring(button), down and "down" or "up", tostring(secure:GetAttribute("type"))))
    -- A key binding clicks even a hidden, unarmed button: only an armed click is a return.
    if f.pick and f.entry and secure:GetAttribute("type") then ns.pendingReturn = { entry = f.entry, spell = f.pick.spell, at = GetTime() } end
end)

-- "target" when the giver is your target. Only that token is stable until the click (and it is
-- re-armed on PLAYER_TARGET_CHANGED); mouseover and nameplate tokens change hands, so anyone else
-- goes through the name macro.
local function unitFor(guid)
    if type(guid) ~= "string" or not UnitGUID then return end
    local ok, g = pcall(UnitGUID, "target")
    if ok and g == guid then return "target" end
end

function ns:DisarmReturn()
    if self.InCombat() then return end
    if secure:GetAttribute("type") then trace("disarmed") end
    for _, k in ipairs({ "type", "spell", "unit", "macrotext" }) do secure:SetAttribute(k, nil) end
    secure:ClearAllPoints()
    secure:Hide()
end

-- Points the button at the giver: the spell on their unit, or a macro that targets them by name,
-- casts, and puts your target back. Disarmed whenever there is nothing the player can cast now.
function ns:ArmReturn()
    if self.InCombat() then return end
    local e, p = f.entry, f.pick
    if not (f:IsShown() and e and p and f.rowUsable and not f.returnDone and not e.demo) then
        self:DisarmReturn(); return
    end
    local unit = unitFor(e.guid)
    if unit then
        secure:SetAttribute("type", "spell")
        secure:SetAttribute("spell", p.spell)
        secure:SetAttribute("unit", unit)
        secure:SetAttribute("macrotext", nil)
    else
        secure:SetAttribute("type", "macro")
        secure:SetAttribute("macrotext", self.ReturnMacro(ns.FullName(e), e.name, p.spell, UnitExists and UnitExists("target") == true))
        secure:SetAttribute("spell", nil)
        secure:SetAttribute("unit", nil)
    end
    secure:ClearAllPoints()
    secure:SetAllPoints(returnRow)
    secure:Show()
    trace(unit and ("cast %s on %s"):format(p.spell, unit)
        or ("macro " .. tostring(secure:GetAttribute("macrotext")):gsub("\n", " ; ")))
end

-- The macro remembers whether you had a target: rebuild it when that changes.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
watcher:SetScript("OnEvent", function()
    if secure:IsShown() then ns:ArmReturn() end
end)

function respond(action)
    local e = f.entry
    if not e then return end
    if action == "dismiss" and f.answeredTop then
        -- Already answered; only the return row was left. Passing just folds it away.
        if ownsTooltip() then GameTooltip:Hide() end
        f.hovered, f.state, f.t = false, "folding", 0
        return
    end
    local ok, msg = ns:Respond(e, action)
    ns:Feedback(msg)
    local journal = ImmerseMeEncounters_Journal
    if journal and journal:IsShown() and ns.RefreshJournal then ns:RefreshJournal() end
    if not ok then f.error = msg; showTooltip(); return end
    f.error, f.hovered = false, false
    if ownsTooltip() then GameTooltip:Hide() end
    if action == "dismiss" then f.state, f.t = "folding", 0; return end
    -- The toast keeps its size: the buttons give way to one sage line, "✓ Thanked Aeloria", and the
    -- name, spell and return row stay where they are.
    buttons:Hide()
    f.answeredTop = true
    answer:SetText(CHECK .. ns.answered[action] .. " " .. ns.SafeText(ns.FullName(e)))
    answer:SetWidth(math.max(1, f.target - PAD))
    answer:Show()
    f:SetAlpha(1)
    -- The return still waits: keep counting down on the toast's own timer, paused while pointed at.
    if f.pick and not f.returnDone then
        if pointerOver() then setHover(true) end
        return
    end
    edges(SAGE)
    f.state, f.t = "answered", 0
end

function ns:HideMedallion()
    if f.unlocked then
        -- Hidden mid-drag (combat, an answer): end the move so the client doesn't keep or save it.
        f:StopMovingOrSizing()
        if f.SetUserPlaced then f:SetUserPlaced(false) end
    end
    f:Hide()
    f.entry, f.state, f.hovered, f.unlocked = nil, nil, false, false
    f:SetMovable(false)
    buttons:Hide()
    if ns.DisarmReturn then ns:DisarmReturn() end
    f.pick, f.answeredTop, f.returnDone, f.returnFar, f.returnMissed = false, false, false, false, false
    returnRow:Hide(); answer:Hide()
    if ownsTooltip() then GameTooltip:Hide() end
end

-- Shows `e` now (also for an explicit /ime reply or journal Reply); refuses only in combat.
function ns:ShowEncounter(e)
    if not e or self.InCombat() then return end
    self:LayoutMedallion()
    f.entry, f.state, f.t, f.error, f.hovered = e, "arriving", 0, false, false
    edges(BRONZE)
    f.untilTime = GetTime() + self.db.promptSeconds   -- display time counts from arrival
    f.answeredTop, f.returnDone, f.returnFar, f.returnMissed, f.rangeT = false, false, false, false, 0
    local pick, usable = self:ReturnFor(e)
    f.pick, f.rowUsable = pick or false, usable == true
    f.ribbonHeight = M.ribbonHeight + (f.pick and ROW or 0); ribbon:SetHeight(f.ribbonHeight)
    name:ClearAllPoints(); name:SetPoint("TOPLEFT", f.inset, NAME_Y)
    name:SetText(self.SafeText(self.FullName(e)))
    name:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
    spell:SetText(e.icon and ("|T" .. e.icon .. ":12|t " .. e.spell) or e.spell)
    name:Show(); verb:Show(); spell:Show()
    layoutButtons()
    buttons:Show(); close:Show(); answer:Hide()
    paintRow(); anchorRows()
    -- The widest line sets the width; a long name or spell is truncated to stay within ribbonMax.
    local room = M.ribbonMax - PAD
    local nameW, verbW, spellW = measure(name), measure(verb), measure(spell)
    f.target = math.min(M.ribbonMax, math.max(nameW + VERB_GAP + verbW + CLOSE_ROOM, spellW, f.buttonsWidth,
        f.pick and rowWidth() or 0) + PAD)
    returnRow:SetWidth(math.max(1, f.target - PAD))
    name:SetWidth(math.max(1, math.min(nameW + 2, room - VERB_GAP - verbW - CLOSE_ROOM)))
    spell:SetWidth(math.max(1, math.min(spellW + 2, room)))
    setWidth(0)
    disc:SetAlpha(0)
    f:SetAlpha(1)
    self:RefreshMedallionCount()
    f:Show()
    self:DisarmReturn()   -- armed once the ribbon is fully open (states.arriving)
end

-- The return landed (Core's UNIT_SPELLCAST_SUCCEEDED): the row says so; with the top already
-- answered as well, the toast holds a moment and folds.
function ns:OnReturned(e)
    if f.entry ~= e or not f:IsShown() or not f.pick or f.returnDone then return end
    f.returnDone = true
    if self.DisarmReturn then self:DisarmReturn() end
    if ownsTooltip() then GameTooltip:Hide() end
    paintRow()
    local need = math.min(M.ribbonMax, rowWidth() + PAD)
    if need > f.target then
        f.target = need
        returnRow:SetWidth(f.target - PAD)
        if f.state ~= "arriving" then setWidth(f.target) end
    end
    if f.answeredTop then edges(SAGE); f.state, f.t = "answered", 0 end
    local journal = ImmerseMeEncounters_Journal
    if journal and journal:IsShown() and self.RefreshJournal then self:RefreshJournal() end
end

-- The game refused the return as out of range: say so on the row; the button stays armed.
function ns:OnReturnFailed(e)
    if f.entry ~= e or not f:IsShown() or not f.pick or f.returnDone then return end
    f.returnMissed = true
    paintRow()
end

-- While the giver has a unit token (your target, a nameplate), read their range a few times a
-- second and grey the row while they are too far. Coming into range also clears a refusal.
local function checkRange()
    local e, p = f.entry, f.pick
    if not (e and p) or f.returnDone or e.demo then return end
    local u = ns.GiverToken(e.guid)
    local r = u and ns.SpellInRange(p.spell, u)
    local far, missed = r == false, f.returnMissed and r ~= true
    if far ~= f.returnFar or missed ~= f.returnMissed then
        f.returnFar, f.returnMissed = far, missed
        paintRow()
    end
end

-- An encounter was just recorded: show it if nothing else is up and it is a quiet moment.
function ns:OnEncounter(e)
    if not f:IsShown() and self:PopupAllowed() then self:ShowEncounter(e)
    elseif f:IsShown() then self:RefreshMedallionCount() end
    local journal = ImmerseMeEncounters_Journal
    if journal and journal:IsShown() and self.RefreshJournal then self:RefreshJournal() end
end

local function ease(p) return 1 - (1 - p) * (1 - p) end
local states = {}
function states.arriving(dt)
    f.t = f.t + dt
    disc:SetAlpha(math.min(1, f.t / FADE_IN))
    local p = math.max(0, math.min(1, (f.t - FADE_IN) / M.unfurl))
    setWidth(f.target * ease(p))
    if p >= 1 then f.state = "open"; ns:ArmReturn() end
end
function states.open(dt)
    if f.hovered or f.unlocked then f.untilTime = f.untilTime + dt end
    local left = f.untilTime - GetTime()
    if left <= 0 then ns:HideMedallion(); return end
    timer:SetWidth(math.max(1, (f.width - PAD) * math.min(1, left / ns.db.promptSeconds)))
    f:SetAlpha(math.min(1, left / M.fadeOut))
end
function states.answered(dt)
    f.t = f.t + dt
    if f.t >= M.answeredHold then f.state, f.t = "folding", 0 end
end
function states.folding(dt)
    if secure:IsShown() then ns:DisarmReturn() end   -- nothing clickable under a closing ribbon
    f.t = f.t + dt
    local p = math.min(1, f.t / M.fold)
    setWidth(f.target * (1 - p))
    if p >= 1 then ns:HideMedallion() end
end
f.states = states

-- /ime move: a preview toast with ivory edges that can be dragged; no countdown until locked.
-- Hiding the toast (locking, an answer, combat) always locks it again.
function ns:SetToastUnlocked(on)
    if not on then self:HideMedallion(); return true end
    if self.InCombat() then return false, "Try again after combat." end
    self:ShowEncounter(self:Record("Aeloria", "Power Word: Fortitude", nil, true))
    f.unlocked = true
    f:SetMovable(true)
    edges(IVORY)
    return true
end
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", function() if f.unlocked then f:StartMoving() end end)
f:SetScript("OnDragStop", function()
    if not f.unlocked then return end
    f:StopMovingOrSizing()
    if f.SetUserPlaced then f:SetUserPlaced(false) end   -- the saved variable owns the position
    local cx, cy = f:GetCenter()
    if cx and cy and ns.db then
        -- GetCenter is in the toast's scaled units; store UIParent units from its bottom centre.
        ns.db.positions.Toast = { cx * M.scale - UIParent:GetWidth() / 2, cy * M.scale }
        ns:LayoutMedallion()
    end
end)
f:SetScript("OnUpdate", function(_, dt)
    if f.hovered and not pointerOver() then setHover(false) end
    f.rangeT = f.rangeT + dt
    if f.rangeT >= 0.2 then f.rangeT = 0; checkRange() end
    local step = f.state and states[f.state]
    if step then step(dt) end
end)

ns:LayoutMedallion()
