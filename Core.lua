-- ImmerseMe: Encounters. Reads only public, out-of-combat aura data.
local ADDON, ns = ...
local function clean(v, kind)
    if issecretvalue and issecretvalue(v) then return nil end
    if kind and type(v) ~= kind then return nil end
    return v
end
ns.clean = clean
local function inCombat() return InCombatLockdown and InCombatLockdown() end
ns.InCombat = inCombat
local function validName(v)
    return type(v) == "string" and #v > 0 and #v <= 150 and not v:find("[|%c]")
end
local function safeText(v)
    return type(v) == "string" and v:gsub("[|%c]", " ") or ""
end
ns.SafeText = safeText
ns.history, ns.seen, ns.cooldown = {}, {}, {}
local MAX_HISTORY, MAX_AGE, COOLDOWN = 20, 900, 120
-- After login or a loading screen the game re-announces every buff under new IDs.
-- Only a buff cast within the last few seconds is an encounter.
local FRESH = 10
function ns:InitDB()
    if type(ImmerseMeEncountersDB) ~= "table" then ImmerseMeEncountersDB = {} end
    self.db = ImmerseMeEncountersDB
    for k,v in pairs(self.defaults) do
        if type(self.db[k]) ~= type(v) then self.db[k] = type(v) == "table" and {} or v end
    end
    if not self.toneLabels[self.db.tone] then self.db.tone = "natural" end
    if not ({auto=true,SAY=true,PARTY=true,RAID=true})[self.db.channel] then self.db.channel="auto" end
    self.db.minDuration = math.max(60,math.min(1800,self.db.minDuration))
    self.db.promptSeconds = math.max(5,math.min(30,self.db.promptSeconds))
end
-- The dragged toast position (medallion centre, offset from UIParent's BOTTOM point), or nothing.
function ns:ToastOffset()
    local pos=self.db and self.db.positions and self.db.positions.Toast   -- laid out once before saved variables exist
    if type(pos)=="table" and type(pos[1])=="number" and type(pos[2])=="number" then return pos[1],pos[2] end
end
-- Medallion centre (UIParent units from BOTTOMLEFT) beside the tracker's edge that faces the middle
-- of the screen, and the ribbon's direction: -1 unfurls left (tracker on the right), 1 unfurls right.
-- The buff to return: the first of myClass's list that is known, fits theirClass and is not the
-- one they just gave. known(spell) -> boolean.
function ns.PickReturn(myClass,theirClass,given,known)
    local list=ns.returns[myClass]
    if not list or not theirClass then return end
    for _,e in ipairs(list) do
        if e.spell~=given and known(e.spell) and (e.fits=="all" or e.fits[theirClass]) then return e end
    end
end
-- Most givers are strangers with no unit token, and [@Name] only finds group members:
-- target them by name, cast, then put the target back as it was. The target is cleared first and
-- the cast needs one, so a giver who has gone out of reach gets nothing rather than your current
-- target (or you, by self-cast) getting the buff. Both names first ("Enyrea Moondew"); if that
-- finds nobody, the first name, the way /thank finds them.
function ns.ReturnMacro(full,first,spell,hadTarget)
    local lines={"/cleartarget"}
    if full~=first then lines[#lines+1]="/targetexact "..full end
    lines[#lines+1]="/target [noexists] "..first
    lines[#lines+1]="/cast [@target,exists] "..spell
    lines[#lines+1]=hadTarget and "/targetlasttarget" or "/cleartarget"
    return table.concat(lines,"\n")
end
function ns.TrackerPlacement(left,right,top,screenWidth)
    local m=ns.medallion
    local half=m.size*m.scale/2
    local y=top-m.trackerDrop
    if (left+right)/2>screenWidth/2 then return left-m.trackerGap-half,y,-1 end
    return right+m.trackerGap+half,y,1
end
-- Unanswered encounters other than the one on screen.
function ns:Waiting(shown)
    self:Prune()
    local n=0
    for _,e in ipairs(self.history) do
        if e.status=="new" and e~=shown and not e.demo then n=n+1 end
    end
    return n
end
-- Automatic arrivals stay quiet in combat and inside dungeons and raids.
function ns:PopupAllowed()
    if InCombatLockdown and InCombatLockdown() then return false end
    if IsInInstance then
        local _,kind=IsInInstance()
        if kind=="party" or kind=="raid" then return false end
    end
    return true
end
function ns:Prune()
    local now = GetTime()
    for i=#self.history,1,-1 do
        if now-self.history[i].at > MAX_AGE then table.remove(self.history,i) end
    end
    for key, stamp in pairs(self.cooldown) do
        if now-stamp > COOLDOWN then self.cooldown[key] = nil end
    end
end
-- The giver's class token (e.g. "MAGE"), when the client tells us; nil otherwise.
local function giverClass(guid)
    if type(guid)~="string" or not GetPlayerInfoByGUID then return end
    local ok,_,class=pcall(GetPlayerInfoByGUID,guid)
    return ok and clean(class,"string") or nil
end
-- Both names, for targeting and for reading ("Enyrea Moondew"); the first name when that is all.
function ns.FullName(e) return e.fullName or e.name end
function ns:Record(name, spell, icon, demo, guid, fullName)
    if not validName(name) then return end
    self:Prune()
    local now = GetTime()
    if not demo and self.cooldown[name] then return end
    if not demo then self.cooldown[name] = now end
    local entry={ name=name, fullName=validName(fullName) and fullName or nil, guid=guid, class=giverClass(guid), spell=safeText(spell), icon=icon, at=now, status="new", demo=demo }
    table.insert(self.history,1,entry)
    while #self.history > MAX_HISTORY do table.remove(self.history) end
    if self.db.enabled or demo then
        -- Do not replace an active prompt with a new one; it can be found in the journal.
        if self.OnEncounter then self:OnEncounter(entry) end
    end
    return entry
end
function ns:Latest()
    self:Prune()
    for _,entry in ipairs(self.history) do
        if entry.status=="new" then return entry end
    end
end
-- Keep only non-secret counters/reasons, never the identity of rejected casters.
ns.diagnostics={events=0, added=0, refreshed=0, prompts=0, reasons={}}
function ns:Trace(reason)
    local d=self.diagnostics
    d.reasons[reason]=(d.reasons[reason] or 0)+1
    if self.debug then self:Feedback("Buff detection: "..reason) end
end
function ns:Status()
    local d=self.diagnostics
    self:Feedback("Prompts "..(self.db.enabled and "ON" or "OFF").." | minimum "..self.db.minDuration.."s | group "..(self.db.includeGroup and "ON" or "OFF"))
    self:Feedback("Aura events: "..d.events.."; added: "..d.added.."; refreshed: "..d.refreshed.."; encounters: "..d.prompts)
    local keys={}; for k in pairs(d.reasons) do keys[#keys+1]=k end; table.sort(keys)
    for _,k in ipairs(keys) do self:Feedback(k..": "..d.reasons[k]) end
end
-- A stranger you are not targeting has no unit token, so aura.sourceUnit is nil.
-- Forever's C_UnitAuras.GetAuraCasterGUID still names the caster by GUID.
local function casterGUID(aura)
    if not (C_UnitAuras and C_UnitAuras.GetAuraCasterGUID) then return end
    local id=clean(aura.auraInstanceID,"number")
    if not id then return end
    local ok,guid=pcall(C_UnitAuras.GetAuraCasterGUID,"player",id)
    return ok and clean(guid,"string") or nil
end
local function unitIdentity(u)
    if u=="player" or u=="pet" or u=="vehicle" then return nil,"self buff" end
    local isSelf=UnitIsUnit(u,"player")
    if issecretvalue and issecretvalue(isSelf) then return nil,"caster restricted" end
    if isSelf then return nil,"self buff" end
    local player=clean(UnitIsPlayer(u),"boolean")
    local guid=UnitGUID and clean(UnitGUID(u),"string")
    if player~=true and not (guid and guid:match("^Player%-")) then return nil,"caster not a readable player" end
    if not ns.db.includeGroup then
        local party,raid=UnitInParty(u),UnitInRaid(u)
        if issecretvalue and (issecretvalue(party) or issecretvalue(raid)) then return nil,"group restricted" end
        if party or raid then return nil,"group buff" end
    end
    local name,realm=UnitFullName(u)
    name,realm=clean(name,"string"),clean(realm,"string")
    if not validName(name) and UnitName then name,realm=UnitName(u); name,realm=clean(name,"string"),clean(realm,"string") end
    return guid,nil,name,realm
end
local function guidIdentity(guid)
    if not guid:match("^Player%-") then return nil,"caster not a readable player" end
    if UnitGUID and clean(UnitGUID("player"),"string")==guid then return nil,"self buff" end
    if not ns.db.includeGroup and IsGUIDInGroup then
        local inGroup=IsGUIDInGroup(guid)
        if issecretvalue and issecretvalue(inGroup) then return nil,"group restricted" end
        if inGroup then return nil,"group buff" end
    end
    local name,realm
    if UnitNameFromGUID then
        name,realm=UnitNameFromGUID(guid)
        name,realm=clean(name,"string"),clean(realm,"string")
    end
    return guid,nil,name,realm
end
local function sourceName(aura)
    local u=clean(aura.sourceUnit,"string")
    local guid,why,name,realm
    if u then guid,why,name,realm=unitIdentity(u)
    else
        guid=casterGUID(aura)
        if not guid then return nil,"caster unavailable" end
        guid,why,name,realm=guidIdentity(guid)
    end
    if why then return nil,why end
    if not validName(name) and guid and guid:match("^Player%-") and GetPlayerInfoByGUID then
        local _,_,_,_,_,n,r=GetPlayerInfoByGUID(guid)
        name,realm=clean(n,"string"),clean(r,"string")
    end
    if not validName(name) then return nil,"caster name unavailable" end
    -- Forever characters have two names; the name APIs give the surname as a "-Suffix" (or as
    -- the realm). /thank Name-Suffix matches nobody, so the game thanks everyone: emotes get the
    -- first name. Targeting needs both, and both are what players read: "Enyrea Moondew".
    local surname=name:match("^[^%-]+%-(.+)$") or realm
    name=name:match("^[^%-]+")
    local full=name and surname and surname~="" and (name.." "..surname) or name
    if validName(name) then return name,nil,guid,validName(full) and full or name end
    return nil,"caster name invalid"
end
local function snapshot(aura)
    if not clean(aura,"table") then return end
    local id=clean(aura.auraInstanceID,"number")
    if not id then return end
    return id, {expiry=clean(aura.expirationTime,"number"), helpful=clean(aura.isHelpful,"boolean")}
end
local function candidate(aura)
    if not ns.db.enabled then ns:Trace("prompts disabled"); return end
    if clean(aura.isHarmful,"boolean")==true or clean(aura.isHelpful,"boolean")==false then return end
    local duration=clean(aura.duration,"number")
    if not duration then ns:Trace("duration unavailable"); return end
    if duration<ns.db.minDuration then ns:Trace("short buff"); return end
    local expiry=clean(aura.expirationTime,"number")
    if not expiry or expiry<=0 then ns:Trace("cast time unavailable"); return end
    if GetTime()-(expiry-duration)>FRESH then ns:Trace("old buff"); return end
    local spell=clean(aura.name,"string")
    if not spell then ns:Trace("spell unavailable"); return end
    local ok,name,why,guid,full=pcall(sourceName,aura)
    if not ok then ns:Trace("caster API unavailable"); return end
    if not name then ns:Trace(why or "caster unavailable"); return end
    local e=ns:Record(name,spell,clean(aura.icon,"number"),false,guid,full)
    if e then ns.diagnostics.prompts=ns.diagnostics.prompts+1; ns:Trace("encounter recorded")
    else ns:Trace("caster cooldown") end
end
-- Scan only for baseline/full updates. A restricted aura must not invalidate
-- unrelated, readable individual aura updates.
function ns:Scan(baseline)
    if inCombat() or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
        self.baselined=false; return
    end
    local current,partial={},false
    for i=1,255 do
        local ok,aura=pcall(C_UnitAuras.GetAuraDataByIndex,"player",i,"HELPFUL")
        if not ok then partial=true; self:Trace("scan unavailable"); break end
        if issecretvalue and issecretvalue(aura) then
            partial=true; self:Trace("restricted aura")
        elseif aura==nil then break
        else
            local good,id,state=pcall(snapshot,aura)
            if good and id then
                current[id]=state
                if not baseline and self.baselined then
                    local old=self.seen[id]
                    if not old then
                        self.diagnostics.added=self.diagnostics.added+1
                        candidate(aura)
                    elseif state.expiry and old.expiry and state.expiry>old.expiry+2 then
                        self.diagnostics.refreshed=self.diagnostics.refreshed+1
                        candidate(aura)
                    end
                end
            else partial=true; self:Trace("unreadable aura") end
        end
    end
    if partial then
        -- Keep known state; a later full scan establishes a quiet baseline.
        for id,state in pairs(current) do self.seen[id]=state end
        self.baselined=false
    else self.seen=current; self.baselined=true end
end
function ns:ProcessAuraUpdate(info)
    self.diagnostics.events=self.diagnostics.events+1
    if inCombat() then self.baselined=false; self:Trace("combat"); return end
    if not clean(info,"table") then self:Trace("update unavailable"); self:Scan(false); return end
    if clean(info.isFullUpdate,"boolean")==true then self:Scan(false); return end
    local removed=clean(info.removedAuraInstanceIDs,"table")
    if removed then for _,id in ipairs(removed) do id=clean(id,"number"); if id then self.seen[id]=nil end end end
    local added=clean(info.addedAuras,"table")
    if added then
        for _,aura in ipairs(added) do
            local id,state=snapshot(aura)
            if id then
                self.seen[id]=state
                if state.helpful~=false then
                    self.diagnostics.added=self.diagnostics.added+1
                    candidate(aura)
                end
            else self:Trace("restricted added aura") end
        end
    end
    local updated=clean(info.updatedAuraInstanceIDs,"table")
    if not added and not removed and not updated then self:Scan(false); return end
    if updated and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
        for _,id in ipairs(updated) do
            id=clean(id,"number")
            if id then
                local ok,aura=pcall(C_UnitAuras.GetAuraDataByAuraInstanceID,"player",id)
                if ok then
                    local aid,state=snapshot(aura)
                    if aid then
                        local old=self.seen[aid]; self.seen[aid]=state
                        if old and old.expiry and state.expiry and state.expiry>old.expiry+2 and state.helpful~=false then
                            self.diagnostics.refreshed=self.diagnostics.refreshed+1
                            candidate(aura)
                        end
                    else self:Trace("restricted updated aura") end
                else self:Trace("updated aura unavailable") end
            end
        end
    end
end
function ns:Feedback(msg)
    if self.ShowFeedback then self:ShowFeedback(msg) end
end
function ns:Channel()
    if self.db.channel=="auto" then
        if IsInRaid() then return "RAID" end
        if IsInGroup() then return "PARTY" end
        return "SAY"
    end
    return self.db.channel
end
function ns:SendText(msg, channel, target)
    -- Called only from deliberate UI clicks; never from an event or timer.
    if inCombat() then return false,"Communication is paused during combat." end
    if channel=="PARTY" and not IsInGroup() then return false,"You are not in a party." end
    if channel=="RAID" and not IsInRaid() then return false,"You are not in a raid." end
    if channel=="WHISPER" and not validName(target) then return false,"No valid recipient." end
    if channel~="SAY" and channel~="PARTY" and channel~="RAID" and channel~="WHISPER" then return false,"Invalid channel." end
    if type(msg)~="string" or #msg==0 or #msg>255 or msg:find("[|%c]") then return false,"Enter plain text (1-255 bytes)." end
    if not C_ChatInfo or not C_ChatInfo.SendChatMessage then return false,"Chat API unavailable." end
    if C_ChatInfo.InChatMessagingLockdown then
        local ok,locked=pcall(C_ChatInfo.InChatMessagingLockdown)
        if not ok or clean(locked,"boolean")~=false then return false,"Chat is currently restricted." end
    end
    local ok,result=pcall(C_ChatInfo.SendChatMessage,msg,channel,nil,target)
    if not ok or (issecretvalue and issecretvalue(result)) or result==false then return false,"Chat request could not be submitted." end
    return true,"Message submitted."
end
-- Unit tokens that can point at a player. A directed emote only reaches someone
-- the client can see; for anyone else the game emotes at "everyone".
local UNITS={"target","mouseover","focus","softfriend","softinteract"}
for i=1,4 do UNITS[#UNITS+1]="party"..i end
for i=1,40 do UNITS[#UNITS+1]="raid"..i end
for i=1,40 do UNITS[#UNITS+1]="nameplate"..i end
-- Returns true (in sight), false (known to be out of sight) or nil (no unit token:
-- usually a stranger nearby; /thank Name reaches them just as typing it would).
function ns:InSight(guid)
    if type(guid)~="string" or not guid:match("^Player%-") then return end
    local function check(u)
        if not UnitIsVisible then return true end
        return clean(UnitIsVisible(u),"boolean")==true
    end
    if UnitTokenFromGUID then
        local ok,u=pcall(UnitTokenFromGUID,guid)
        u=ok and clean(u,"string")
        if u then return check(u) end
    end
    if not UnitGUID then return end
    for _,u in ipairs(UNITS) do
        local ok,g=pcall(UnitGUID,u)
        if ok and clean(g,"string")==guid then return check(u) end
    end
end
function ns:Respond(entry, action)
    if not entry or entry.status~="new" then return false,"This encounter is no longer pending." end
    if GetTime()-entry.at>MAX_AGE then return false,"This encounter has expired." end
    if action=="dismiss" then entry.status="dismissed"; return true,"Dismissed." end
    if action~="THANK" and action~="BOW" and action~="whisper" then return false,"Unknown response." end
    if entry.demo then entry.status="demo"; return true,"Preview only - nothing sent." end
    if inCombat() then return false,"Try again after combat." end
    if action=="whisper" then
        local ok,msg=self:SendText(self:Phrase("whisper"),"WHISPER",entry.name)
        if ok then entry.status="responded" end
        return ok,msg
    end
    if not validName(entry.name) then return false,"No valid recipient." end
    if self:InSight(entry.guid)==false then
        return false,safeText(entry.name).." is out of sight. Target them to respond in person, or Whisper."
    end
    if not C_ChatInfo or not C_ChatInfo.PerformEmote then return false,"Emote API unavailable; try Whisper." end
    -- PerformEmote returns "restricted": false means the emote went out. Blizzard's
    -- chat box reads it the same way (ChatFrameEditBox: if not restricted then ... end).
    local ok,restricted=pcall(C_ChatInfo.PerformEmote,action,entry.name)
    if self.debug then
        self:Feedback(("Emote %s -> \"%s\" (%s)"):format(action,safeText(entry.name),
            not ok and "error" or (issecretvalue and issecretvalue(restricted)) and "secret" or tostring(restricted)))
    end
    if not ok or clean(restricted,"boolean")==true then return false,"Emote unavailable. Try Whisper instead." end
    entry.status="responded"
    return true,"Emote submitted."
end
-- Spell lookups. Forever has no GetSpellInfo / IsUsableSpell / GetSpellTexture: only C_Spell.
-- Older clients get the old globals.
local function knowsSpell(name)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok,info=pcall(C_Spell.GetSpellInfo,name)
        local id=ok and type(info)=="table" and clean(info.spellID,"number")
        if not id then return false end
        if IsPlayerSpell then return IsPlayerSpell(id)==true or (IsSpellKnown~=nil and IsSpellKnown(id)==true) end
        return true
    end
    return GetSpellInfo~=nil and GetSpellInfo(name)~=nil
end
local function spellUsable(name)
    local fn=(C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
    if not fn then return true end
    local ok,_,noMana=pcall(fn,name)
    return not (ok and noMana==true)
end
function ns.SpellID(name)
    if not (C_Spell and C_Spell.GetSpellInfo) then return end
    local ok,info=pcall(C_Spell.GetSpellInfo,name)
    return ok and type(info)=="table" and clean(info.spellID,"number") or nil
end
function ns.SpellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok,n=pcall(C_Spell.GetSpellName,id)
        return ok and clean(n,"string") or nil
    end
    return GetSpellInfo and clean((GetSpellInfo(id)),"string") or nil
end
function ns.SpellTexture(name)
    local fn=(C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    if not fn then return end
    local ok,t=pcall(fn,name)
    return ok and t or nil
end
-- Is `spell` in range of `unit`? true, false, or nil when the client can't say.
function ns.SpellInRange(spell,unit)
    local fn=(C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
    if not fn then return end
    local ok,r=pcall(fn,spell,unit)
    if not ok or r==nil then return end
    if issecretvalue and issecretvalue(r) then return end
    return r==true or r==1
end
-- A unit token for the giver, only to read their range (never to aim the cast: these change hands).
function ns.GiverToken(guid)
    if type(guid)~="string" then return end
    if UnitTokenFromGUID then
        local ok,u=pcall(UnitTokenFromGUID,guid)
        u=ok and clean(u,"string")
        if u then return u end
    end
    if UnitGUID then
        for _,u in ipairs({"target","mouseover"}) do
            local ok,g=pcall(UnitGUID,u)
            if ok and clean(g,"string")==guid then return u end
        end
    end
end
-- The buff this player can return to the giver of `entry`, and whether there is mana for it.
-- Nothing in combat, once returned or passed, or when the giver is known to be out of sight.
-- A demo counts as a mage giver, so previews show the row.
local RETURN_WINDOW=5
function ns:ReturnFor(entry)
    if not entry or inCombat() or entry.returned or entry.status=="dismissed" then return end
    if not entry.demo and self:InSight(entry.guid)==false then return end
    local mine=UnitClass and clean(select(2,UnitClass("player")),"string")
    local pick=ns.PickReturn(mine,entry.demo and "MAGE" or entry.class,entry.spell,knowsSpell)
    if not pick then return end
    local usable=true
    usable=spellUsable(pick.spell)
    return pick,usable
end
-- The journal's words for a returned buff: "Blessed · Kings" (your class's verb, the short name).
function ns:ReturnLabel(spell)
    local mine=UnitClass and clean(select(2,UnitClass("player")),"string")
    local short=spell
    for _,e in ipairs(ns.returns[mine] or {}) do if e.spell==spell then short=e.short end end
    return (ns.returnVerb[mine] or "Returned").." · "..safeText(short)
end
-- The game refused the pending return as out of range (UI_ERROR_MESSAGE right after the click).
local function outOfRange(msg)
    if type(msg)~="string" then return false end
    if msg==SPELL_FAILED_OUT_OF_RANGE or msg==ERR_OUT_OF_RANGE then return true end
    return msg:lower():find("out of range",1,true)~=nil
end
function ns:ReturnRefused(msg)
    local p=self.pendingReturn
    if not p or GetTime()-p.at>RETURN_WINDOW or not outOfRange(msg) then return end
    self.pendingReturn=nil
    return p.entry
end
-- A cast of the pending return landed (UNIT_SPELLCAST_SUCCEEDED): mark the entry returned.
function ns:ReturnCast(spellName)
    local p=self.pendingReturn
    if not p or p.spell~=spellName or GetTime()-p.at>RETURN_WINDOW then return end
    self.pendingReturn=nil
    p.entry.returned=spellName
    return p.entry
end
local event=CreateFrame("Frame")
for _,e in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","UNIT_AURA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UNIT_SPELLCAST_SUCCEEDED","UI_ERROR_MESSAGE"}) do event:RegisterEvent(e) end
event:SetScript("OnEvent",function(_,e,unit,info,spellID)
    if e=="ADDON_LOADED" and unit==ADDON then ns:InitDB()
    elseif e=="PLAYER_ENTERING_WORLD" and ns.db then ns:Scan(true)
    elseif e=="UNIT_AURA" and unit=="player" and ns.db then
        local ok=pcall(ns.ProcessAuraUpdate,ns,info)
        if not ok then ns:Trace("aura update API error"); ns:Scan(true) end
    elseif e=="PLAYER_REGEN_DISABLED" then
        ns.baselined=false
        if ns.OnCombat then ns:OnCombat() end
    elseif e=="PLAYER_REGEN_ENABLED" and ns.db then ns:Scan(true)
    elseif e=="UNIT_SPELLCAST_SUCCEEDED" and unit=="player" and ns.pendingReturn then
        -- 1.13-style args: unit, castGUID, spellID. Accept a name too.
        local spell=clean(spellID,"string") or (clean(spellID,"number") and ns.SpellName(spellID))
        if ns.debug then ns:Feedback("Return: cast seen "..tostring(spell)) end
        local entry=spell and ns:ReturnCast(spell)
        if entry and ns.OnReturned then ns:OnReturned(entry) end
    elseif e=="UI_ERROR_MESSAGE" and ns.pendingReturn then
        -- args: errorType, message
        local entry=ns:ReturnRefused(clean(info,"string"))
        if entry and ns.OnReturnFailed then ns:OnReturnFailed(entry) end
    end
end)




