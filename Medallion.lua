-- ImmerseMe: Encounters. The encounter medallion: the spell icon in a compass ring at the left
-- end of the minimap's lower edge, with a swallowtail ribbon that unfurls left to name the caster.
-- Anchored to Minimap only; reads no other addon's frames.
local _, ns = ...
local MEDIA = "Interface\\AddOns\\ImmerseMe_Encounters\\Media\\"
-- Spec tokens (docs/encounters-spec.md, section 2).
local LEATHER, RAISED, BRONZE = {.094,.090,.071}, {.153,.133,.094}, {.443,.345,.216}
local GOLD, LINEN = {.847,.729,.478}, {.698,.643,.533}
local IVORY, SAGE = {.945,.878,.690}, {.576,.698,.604}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t "
local BUTTON, GAP = 18, 3
local M = ns.medallion
local TAIL, TUCK = 11, 9          -- swallowtail width; how far the ribbon tucks under the medallion
local PAD = 26                    -- ribbon width around the name: notch + tuck + breathing room
local FADE_IN = 0.25              -- the medallion appears before the ribbon unfurls

local f = CreateFrame("Frame", "ImmerseMeEncounters_Medallion", Minimap)
f:SetSize(M.size, M.size)
f:SetFrameStrata("MEDIUM")
f:SetFrameLevel(Minimap:GetFrameLevel() + 12)
f:EnableMouse(true)
f:Hide()
f.hovered, f.width, f.target, f.t, f.error = false, 0, 0, 0, false

-- The ribbon sits below the medallion's art, so it is a child at a lower level than `disc`.
local ribbon = CreateFrame("Frame", nil, f)
ribbon:SetFrameLevel(f:GetFrameLevel() + 1)
ribbon:SetPoint("RIGHT", f, "LEFT", TUCK, 0)
ribbon:SetHeight(M.ribbonHeight)
if ribbon.SetClipsChildren then ribbon:SetClipsChildren(true) end
local tail = ribbon:CreateTexture(nil, "ARTWORK")
tail:SetTexture(MEDIA .. "ribbon_tail")
tail:SetSize(TAIL, M.ribbonHeight)
tail:SetPoint("LEFT")
local function band(layer, color, top)
    local t = ribbon:CreateTexture(nil, layer)
    t:SetColorTexture(color[1], color[2], color[3], 1)
    t:SetPoint(top and "TOPLEFT" or "BOTTOMLEFT", tail, top and "TOPRIGHT" or "BOTTOMRIGHT")
    t:SetPoint(top and "TOPRIGHT" or "BOTTOMRIGHT", ribbon, top and "TOPRIGHT" or "BOTTOMRIGHT")
    return t
end
local upper, lower = band("BACKGROUND", RAISED, true), band("BACKGROUND", LEATHER, false)
upper:SetHeight(M.ribbonHeight / 2); lower:SetHeight(M.ribbonHeight / 2)
local edgeTop, edgeBottom = band("BORDER", BRONZE, true), band("BORDER", BRONZE, false)
edgeTop:SetHeight(1); edgeBottom:SetHeight(1)
local name = ribbon:CreateFontString(nil, "OVERLAY", "GameFontNormal")
name:SetPoint("LEFT", TAIL + 3, 0)
name:SetJustifyH("LEFT")
name:SetWordWrap(false)
name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
name:SetShadowOffset(1, -1)
local timer = ribbon:CreateTexture(nil, "OVERLAY")
timer:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], .6)
timer:SetHeight(1)
timer:SetPoint("BOTTOMLEFT", TAIL, 1)

local disc = CreateFrame("Frame", nil, f)
disc:SetFrameLevel(f:GetFrameLevel() + 3)
disc:SetAllPoints(f)
local icon = disc:CreateTexture(nil, "ARTWORK")
icon:SetSize(24, 24)
icon:SetPoint("CENTER")
icon:SetTexCoord(.08, .92, .08, .92)
if icon.SetMask then icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
local ring = disc:CreateTexture(nil, "OVERLAY")
ring:SetTexture(MEDIA .. "medallion_ring")
ring:SetSize(40, 40)
ring:SetPoint("CENTER")
local count = disc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
count:SetPoint("TOP", disc, "BOTTOM", 0, 2)
count:SetTextColor(LINEN[1], LINEN[2], LINEN[3])
count:Hide()

-- The response buttons replace the name while the medallion is hovered.
local buttons = CreateFrame("Frame", nil, ribbon)
buttons:SetPoint("LEFT", TAIL + 2, 0)
buttons:SetSize(1, M.ribbonHeight)
buttons:Hide()

local ACTIONS = {
    { action = "THANK", icon = "Interface\\Icons\\Spell_Holy_PrayerOfHealing", tip = "Thank %s" },
    { action = "BOW", icon = "Interface\\Icons\\Ability_Warrior_BattleShout", tip = "Bow to %s" },
    { action = "whisper", icon = "Interface\\Icons\\INV_Letter_15", tip = "Whisper %s" },
    { action = "dismiss", tip = "Pass" },
}
local BUTTONS_WIDTH = #ACTIONS * (BUTTON + GAP)
buttons:SetWidth(BUTTONS_WIDTH)
local respond, showTooltip   -- defined below
local list = {}
for i, a in ipairs(ACTIONS) do
    local b = CreateFrame("Button", nil, buttons)
    b:SetSize(BUTTON, BUTTON)
    b:SetPoint("LEFT", (i - 1) * (BUTTON + GAP), 0)
    b.action = a.action
    if a.icon then
        b.rim = b:CreateTexture(nil, "BACKGROUND")
        b.rim:SetAllPoints()
        b.rim:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 1)
        local fill = b:CreateTexture(nil, "BORDER")
        fill:SetPoint("TOPLEFT", 1, -1); fill:SetPoint("BOTTOMRIGHT", -1, 1)
        fill:SetColorTexture(RAISED[1], RAISED[2], RAISED[3], 1)
        local glyph = b:CreateTexture(nil, "ARTWORK")
        glyph:SetPoint("TOPLEFT", 1, -1); glyph:SetPoint("BOTTOMRIGHT", -1, 1)
        glyph:SetTexture(a.icon)
        glyph:SetTexCoord(.08, .92, .08, .92)
    else
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.text:SetPoint("CENTER")
        b.text:SetText("x")
        b.text:SetTextColor(LINEN[1], LINEN[2], LINEN[3])
    end
    b:SetScript("OnEnter", function(self)
        if self.rim then self.rim:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1) end
        if self.text then self.text:SetTextColor(IVORY[1], IVORY[2], IVORY[3]) end
        if GameTooltip and f.entry then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(a.tip:format(ns.SafeText(f.entry.name)), 1, .82, 0)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        if self.rim then self.rim:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 1) end
        if self.text then self.text:SetTextColor(LINEN[1], LINEN[2], LINEN[3]) end
        if f.hovered then showTooltip() elseif GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function() respond(a.action) end)
    list[i] = b
end

f.ribbon, f.tail, f.name, f.timer, f.icon, f.ring, f.count, f.disc, f.buttons =
    ribbon, tail, name, timer, icon, ring, count, disc, buttons

local function setWidth(w)
    f.width = w
    ribbon:SetWidth(math.max(1, w))
    name:SetAlpha(math.max(0, math.min(1, (w - PAD) / 20 + 1)))
    -- Mouse area: the medallion plus the ribbon to its left.
    if f.SetHitRectInsets then f:SetHitRectInsets(-(w - TUCK), 0, 0, 0) end
end

function ns:LayoutMedallion()
    f:ClearAllPoints()
    f:SetPoint("CENTER", Minimap, "CENTER", self:Placement(Minimap:GetWidth()))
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
local function ownsTooltip()
    if not GameTooltip then return false end
    if GameTooltip:IsOwned(f) then return true end
    for _, b in ipairs(list) do if GameTooltip:IsOwned(b) then return true end end
    return false
end

function showTooltip()
    local e = f.entry
    if not e or not GameTooltip then return end
    GameTooltip:SetOwner(f, "ANCHOR_LEFT")
    GameTooltip:AddLine("A passing kindness", 1, .82, 0)
    GameTooltip:AddDoubleLine("From", ns.SafeText(e.name), .5, .5, .5, 1, 1, 1)
    GameTooltip:AddDoubleLine("Blessing", e.spell, .5, .5, .5, 1, 1, 1)
    if e.demo then GameTooltip:AddLine("Preview: nothing is sent.", .5, .5, .5) end
    if f.error then GameTooltip:AddLine(f.error, IVORY[1], IVORY[2], IVORY[3], true) end
    GameTooltip:AddLine("Thank, Bow or Whisper; x to pass.", .5, .5, .5)
    GameTooltip:Show()
end

-- The name gives way to the buttons while the pointer is over the medallion or its ribbon.
local function setHover(on)
    if on and f.state ~= "open" and f.state ~= "arriving" then return end
    f.hovered = on
    buttons:SetShown(on)
    name:SetShown(not on)
    if f.state == "open" then setWidth(on and math.max(f.target, BUTTONS_WIDTH + PAD) or f.target) end
    if on then showTooltip() elseif ownsTooltip() then GameTooltip:Hide() end
end
local function pointerOver()
    return f:IsMouseOver(0, 0, -(f.width - TUCK), 0)
end
f:SetScript("OnEnter", function() setHover(true) end)
f:SetScript("OnLeave", function() if not pointerOver() then setHover(false) end end)

function respond(action)
    local e = f.entry
    if not e then return end
    local ok, msg = ns:Respond(e, action)
    ns:Feedback(msg)
    local journal = ImmerseMeEncounters_Journal
    if journal and journal:IsShown() and ns.RefreshJournal then ns:RefreshJournal() end
    if not ok then f.error = msg; showTooltip(); return end
    f.error, f.hovered = false, false
    buttons:Hide()
    if ownsTooltip() then GameTooltip:Hide() end
    name:Show()
    if action == "dismiss" then f.state, f.t = "folding", 0; return end
    name:SetText(CHECK .. ns.answered[action])
    name:SetTextColor(SAGE[1], SAGE[2], SAGE[3])
    edges(SAGE)
    f.target = math.min(M.ribbonMax, name:GetStringWidth() + PAD)
    name:SetWidth(f.target - PAD + 8)
    setWidth(f.target)
    f.state, f.t = "answered", 0
end

function ns:HideMedallion()
    f:Hide()
    f.entry, f.state, f.hovered = nil, nil, false
    buttons:Hide()
    if ownsTooltip() then GameTooltip:Hide() end
end

-- Shows `e` now (also for an explicit /ime reply or journal Reply); refuses only in combat.
function ns:ShowEncounter(e)
    if not e or self.InCombat() then return end
    self:LayoutMedallion()
    f.entry, f.state, f.t, f.error, f.hovered = e, "arriving", 0, false, false
    edges(BRONZE)
    f.untilTime = GetTime() + self.db.promptSeconds   -- display time counts from arrival
    icon:SetTexture(e.icon or "Interface\\Icons\\Spell_Holy_WordFortitude")
    name:SetText(e.demo and (self.SafeText(e.name) .. " (preview)") or self.SafeText(e.name))
    name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    name:Show()
    buttons:Hide()
    f.target = math.min(M.ribbonMax, name:GetStringWidth() + PAD)
    name:SetWidth(f.target - PAD + 8)
    setWidth(0)
    disc:SetAlpha(0)
    f:SetAlpha(1)
    self:RefreshMedallionCount()
    f:Show()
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
    if p >= 1 then f.state = "open" end
end
function states.open(dt)
    if f.hovered then f.untilTime = f.untilTime + dt end
    local left = f.untilTime - GetTime()
    if left <= 0 then ns:HideMedallion(); return end
    timer:SetWidth(math.max(1, (f.width - TAIL - TUCK - 2) * left / ns.db.promptSeconds))
    f:SetAlpha(math.min(1, left / M.fadeOut))
end
function states.answered(dt)
    f.t = f.t + dt
    if f.t >= M.answeredHold then f.state, f.t = "folding", 0 end
end
function states.folding(dt)
    f.t = f.t + dt
    local p = math.min(1, f.t / M.fold)
    setWidth(f.target * (1 - p))
    if p >= 1 then ns:HideMedallion() end
end
f.states = states
f:SetScript("OnUpdate", function(_, dt)
    if f.hovered and not pointerOver() then setHover(false) end
    local step = f.state and states[f.state]
    if step then step(dt) end
end)

Minimap:HookScript("OnSizeChanged", function() ns:LayoutMedallion() end)
ns:LayoutMedallion()
