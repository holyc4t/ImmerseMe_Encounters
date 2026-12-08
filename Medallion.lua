-- ImmerseMe: Encounters. The encounter medallion: the Encounters emblem in a compass ring at the
-- left end of the minimap's lower edge, with a swallowtail ribbon that unfurls left to say who
-- blessed you. Hover it for worded buttons; the spell is in the tooltip.
-- Anchored to Minimap only; reads no other addon's frames.
local _, ns = ...
local MEDIA = "Interface\\AddOns\\ImmerseMe_Encounters\\Media\\"
-- Spec tokens (docs/encounters-spec.md, section 2).
local LEATHER, RAISED, BRONZE = {.094,.090,.071}, {.153,.133,.094}, {.443,.345,.216}
local GOLD, LINEN = {.847,.729,.478}, {.698,.643,.533}
local IVORY, SAGE = {.945,.878,.690}, {.576,.698,.604}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t "
local GAP, VERB_GAP = 10, 4       -- between worded buttons; between the name and "blessed you"
local VERB = "blessed you"
local M = ns.medallion
local TAIL, TUCK = 11, 9          -- swallowtail width; how far the ribbon tucks under the medallion
-- Ribbon width around the text: 14 px for the notch on the left, 14 px hidden under the ring on
-- the right (the tuck plus the ring's overhang beyond the 30 px frame), 6 px breathing room.
local PAD = 34
local FADE_IN = 0.25              -- the medallion appears before the ribbon unfurls

local f = CreateFrame("Frame", "ImmerseMeEncounters_Medallion", Minimap)
f:SetSize(M.size, M.size)
f:SetFrameStrata("MEDIUM")
f:SetScale(M.scale)               -- every size below is at 1:1; the whole medallion scales together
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
local verb = ribbon:CreateFontString(nil, "OVERLAY", "GameFontNormal")
verb:SetPoint("LEFT", name, "RIGHT", VERB_GAP, 0)
verb:SetText(VERB)
verb:SetTextColor(LINEN[1], LINEN[2], LINEN[3])
verb:SetShadowOffset(1, -1)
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
icon:SetTexture(MEDIA .. "medallion_emblem")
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

-- Worded buttons in the ribbon's own colours: gold words, ivory on hover; "x" (Pass) in linen.
local ACTIONS = {
    { action = "THANK", label = "Thank", tip = "Thank %s with a /thank", color = GOLD },
    { action = "BOW", label = "Bow", tip = "Bow to %s", color = GOLD },
    { action = "whisper", label = "Whisper", tip = "Whisper %s your thanks", color = GOLD },
    { action = "dismiss", label = "x", tip = "Pass: answer nothing", color = LINEN },
}
local respond, showTooltip   -- defined below
-- Full text width. A FontString with a set width reports at most that width, so measure unbounded.
local function measure(fs)
    if fs.GetUnboundedStringWidth then return fs:GetUnboundedStringWidth() end
    fs:SetWidth(0)
    return fs:GetStringWidth()
end
local list = {}
for i, a in ipairs(ACTIONS) do
    local b = CreateFrame("Button", nil, buttons)
    b:SetHeight(M.ribbonHeight)
    b.action = a.action
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(a.label)
    b.text:SetTextColor(a.color[1], a.color[2], a.color[3])
    b.text:SetShadowOffset(1, -1)
    b:SetScript("OnEnter", function(self)
        self.text:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
        if GameTooltip and f.entry then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(a.tip:format(ns.SafeText(f.entry.name)), 1, .82, 0)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.text:SetTextColor(a.color[1], a.color[2], a.color[3])
        if f.hovered then showTooltip() elseif GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function() respond(a.action) end)
    list[i] = b
end
-- Lays the words out left to right; re-run on every show, once fonts are certainly loaded.
local function layoutButtons()
    local x = 0
    for i, b in ipairs(list) do
        local w = measure(b.text) + 4
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("LEFT", x, 0)
        x = x + w + (i < #list and GAP or 0)
    end
    f.buttonsWidth = x
    buttons:SetWidth(math.max(1, x))
end
layoutButtons()

f.ribbon, f.tail, f.name, f.verb, f.timer, f.icon, f.ring, f.count, f.disc, f.buttons =
    ribbon, tail, name, verb, timer, icon, ring, count, disc, buttons

local function setWidth(w)
    f.width = w
    ribbon:SetWidth(math.max(1, w))
    local a = math.max(0, math.min(1, (w - PAD) / 20 + 1))
    name:SetAlpha(a); verb:SetAlpha(a)
    -- Mouse area: the medallion plus the ribbon to its left.
    if f.SetHitRectInsets then f:SetHitRectInsets(-(w - TUCK), 0, 0, 0) end
end

function ns:LayoutMedallion()
    f:ClearAllPoints()
    -- A scaled frame reads its offsets in its own units: divide to stay on the arc.
    local x, y = self:Placement(Minimap:GetWidth())
    f:SetPoint("CENTER", Minimap, "CENTER", x / M.scale, y / M.scale)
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
    local spell = e.icon and ("|T" .. e.icon .. ":14|t " .. e.spell) or e.spell
    GameTooltip:AddDoubleLine("Blessing", spell, .5, .5, .5, 1, 1, 1)
    if e.demo then GameTooltip:AddLine("Preview: nothing is sent.", .5, .5, .5) end
    if f.error then GameTooltip:AddLine(f.error, IVORY[1], IVORY[2], IVORY[3], true) end
    GameTooltip:AddLine("Thank, Bow or Whisper; x to pass.", .5, .5, .5)
    GameTooltip:Show()
end

-- The name gives way to the buttons while the pointer is over the medallion or its ribbon.
local function setHover(on)
    if on and f.state ~= "open" and f.state ~= "arriving" then return end
    f.hovered = on
    if on then
        -- Hovering while it fades brings it back: keep at least a fade's worth of time.
        f.untilTime = math.max(f.untilTime or 0, GetTime() + M.fadeOut)
        f:SetAlpha(1)
    end
    buttons:SetShown(on)
    name:SetShown(not on); verb:SetShown(not on)
    if f.state == "open" then setWidth(on and math.max(f.target, f.buttonsWidth + PAD) or f.target) end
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
    name:Show(); verb:Show()
    if action == "dismiss" then f.state, f.t = "folding", 0; return end
    verb:Hide()
    name:SetText(CHECK .. ns.answered[action])
    name:SetTextColor(SAGE[1], SAGE[2], SAGE[3])
    edges(SAGE)
    f.target = math.min(M.ribbonMax, measure(name) + PAD)
    name:SetWidth(f.target - PAD + 8)
    setWidth(f.target)
    f:SetAlpha(1)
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
    name:SetText(self.SafeText(e.name))
    name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    name:Show(); verb:Show()
    buttons:Hide()
    layoutButtons()
    -- "Aeloria blessed you": a long name is truncated so the ribbon stays within ribbonMax.
    local nameW, verbW = measure(name), measure(verb)
    f.target = math.min(M.ribbonMax, nameW + VERB_GAP + verbW + PAD)
    name:SetWidth(math.max(1, math.min(nameW + 2, M.ribbonMax - PAD - VERB_GAP - verbW)))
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
    if p >= 1 then
        f.state = "open"
        if f.hovered then setWidth(math.max(f.target, f.buttonsWidth + PAD)) end
    end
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
