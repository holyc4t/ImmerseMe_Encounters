-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Mock widgets and game API for UI tests. MockUI(files) loads the given addon files into a fresh
-- namespace and returns an env the test steers: time, combat, instance, units, hover, clicks.
return function(files)
	local env = { widgets = {}, sent = {}, now = 100, combat = false, units = {}, invisible = false }
	local methods = {}
	function methods:SetScript(key, fn) self.scripts[key] = fn end
	function methods:GetScript(key) return self.scripts[key] end
	function methods:HookScript(key, fn)
		local old = self.scripts[key]
		self.scripts[key] = old and function(...) old(...); fn(...) end or fn
	end
	function methods:CreateFontString() return CreateFrame("FontString", nil, self) end
	function methods:CreateTexture() return CreateFrame("Texture", nil, self) end
	function methods:SetText(v) self.value = v end
	function methods:GetText() return self.value or "" end
	-- Like the client: a FontString with a set width reports at most that width.
	function methods:GetUnboundedStringWidth() return 6 * #(self.value or "") end
	function methods:GetStringWidth()
		local full, w = 6 * #(self.value or ""), rawget(self, "width")
		return (w and w > 0) and math.min(full, w) or full
	end
	function methods:GetName() return self.name end
	function methods:GetCenter() return 500, 400 end
	function methods:GetParent() return self.parent end
	function methods:GetFrameLevel() return 1 end
	function methods:SetPoint(...) self.point = { ... } end
	function methods:SetWidth(v) self.width = v end
	function methods:GetWidth() return self.width or 0 end
	function methods:SetSize(wd, h) self.width, self.height = wd, h end
	function methods:SetAlpha(a) self.alpha = a end
	function methods:SetScale(v) self.scale = v end
	function methods:GetScale() return self.scale or 1 end
	function methods:GetAlpha() return self.alpha or 1 end
	function methods:SetTexture(t) self.texture = t end
	function methods:SetTextColor(r, g, b) self.color = { r, g, b } end
	function methods:IsMouseOver() return self.mouse == true end
	function methods:Show() self.visible = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
	function methods:Hide()
		local was = self.visible
		self.visible = false
		if was and self.scripts.OnHide then self.scripts.OnHide(self) end
	end
	function methods:IsShown() return self.visible end
	function methods:SetShown(v) if v then self:Show() else self:Hide() end end
	function methods:Click() if self.scripts.OnClick then self.scripts.OnClick(self) end end
	-- GameTooltip
	function methods:SetOwner(owner) self.owner = owner; self.lines = {} end
	function methods:ClearLines() self.lines = {} end
	function methods:AddLine(t) self.lines = self.lines or {}; self.lines[#self.lines + 1] = tostring(t) end
	function methods:AddDoubleLine(a, b) self.lines = self.lines or {}; self.lines[#self.lines + 1] = tostring(a) .. " " .. tostring(b) end
	function methods:IsOwned(f) return self.owner == f end
	function methods:SetSpellByID(id) self.lines = self.lines or {}; self.lines[#self.lines + 1] = "spell:" .. tostring(id) end
	-- Secure buttons: attributes as a plain table.
	function methods:SetAttribute(k, v) self.attrs = rawget(self, "attrs") or {}; self.attrs[k] = v end
	function methods:GetAttribute(k) return (rawget(self, "attrs") or {})[k] end
	function methods:RegisterForClicks(...) self.clicks = { ... } end
	function CreateFrame(kind, name, parent, template)
		local w = setmetatable({ kind = kind, name = name, parent = parent, template = template, scripts = {}, visible = true },
			{ __index = function(_, key) return methods[key] or function() end end })
		if name then _G[name] = w end
		env.widgets[#env.widgets + 1] = w
		return w
	end
	UIParent = CreateFrame("Frame", "UIParent"); UIParent.width = 1024
	ObjectiveTrackerFrame = nil -- tests that want a tracker make one
	Minimap = CreateFrame("Frame", "Minimap", UIParent); Minimap.width = 140
	GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent); GameTooltip.lines = {}
	UISpecialFrames = {}; SlashCmdList = {}; tinsert = table.insert
	DEFAULT_CHAT_FRAME = { AddMessage = function() end }
	function GetTime() return env.now end
	function InCombatLockdown() return env.combat end
	function IsInInstance() return env.instance ~= nil, env.instance end
	function IsInRaid() return false end
	function IsInGroup() return false end
	function issecretvalue() return false end
	function UnitGUID(u) return env.units[u] end
	function UnitIsVisible(u) return env.units[u] ~= nil and not env.invisible end
	UnitTokenFromGUID, GetPlayerInfoByGUID, UnitNameFromGUID, IsGUIDInGroup = nil, nil, nil, nil
	-- The player's class and spellbook: env.myClass ("PALADIN"), env.spells[name] = true, env.noMana.
	env.spells = {}
	function UnitClass() return env.myClass, env.myClass end
	C_Spell, IsPlayerSpell = nil, nil
	function IsSpellInRange() return env.inRange end -- 1 in range, 0 out, nil unknown
	function UnitExists(u) return u == "target" and env.hasTarget == true end
	function GetSpellInfo(s) if env.spells[s] then return s end end
	function IsUsableSpell(s) return env.spells[s] == true and not env.noMana, env.noMana == true end
	C_UnitAuras = { GetAuraDataByIndex = function() end }
	C_ChatInfo = {
		InChatMessagingLockdown = function() return false end,
		SendChatMessage = function(msg, ch, _, target) env.sent[#env.sent + 1] = { msg, ch, target } end,
		PerformEmote = function(emote, name) env.sent[#env.sent + 1] = { emote, name }; return false end,
	}
	local ns = {}
	for _, file in ipairs(files) do assert(loadfile(file))("ImmerseMe_Encounters", ns) end
	ns:InitDB()
	env.ns = ns

	local function visible(w)
		while w do
			if not rawget(w, "visible") then return false end
			w = rawget(w, "parent")
		end
		return true
	end
	function env.click(parent, label)
		for _, w in ipairs(env.widgets) do
			if w.kind == "Button" and w.parent == parent and type(w.label) == "table" and w.label.value == label then w:Click(); return end
		end
		error("button not found: " .. label, 2)
	end
	function env.press(action)
		for _, w in ipairs(env.widgets) do
			if w.kind == "Button" and w.action == action then w:Click(); return end
		end
		error("no button for action: " .. tostring(action), 2)
	end
	function env.tick(dt)
		-- Small steps, so state machines see every phase.
		local left = dt
		while left > 0 do
			local step = math.min(0.05, left)
			left = left - step
			env.now = env.now + step
			for _, w in ipairs(env.widgets) do
				if w.scripts.OnUpdate and visible(w) then w.scripts.OnUpdate(w, step) end
			end
		end
	end
	-- Fires a game event at every frame listening for events.
	function env.fire(event, ...)
		for _, w in ipairs(env.widgets) do
			if w.scripts.OnEvent then w.scripts.OnEvent(w, event, ...) end
		end
	end
	function env.hover(w, on)
		w.mouse = on
		local script = w.scripts[on and "OnEnter" or "OnLeave"]
		if script then script(w) end
	end
	return env
end
