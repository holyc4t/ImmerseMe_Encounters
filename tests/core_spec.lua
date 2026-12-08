-- Runs under standalone Lua (tests/run.lua), not the WoW client.
---@diagnostic disable: undefined-global, undefined-field, lowercase-global
-- Core rules: buff detection, responses, channels, phrases, journal, incremental aura updates.
test("core: encounters, responses and dialogue", function()
	local ns={}
	local now=100
	local combat=false
	local group=false
	local raid=false
	local auras={}
	local sent={}
	local secret={}
	function GetTime() return now end
	function InCombatLockdown() return combat end
	function issecretvalue(v) return v==secret end
	function UnitIsPlayer(u) return u~="npc" end
	function UnitIsUnit(u,v) return u==v end
	function UnitInParty(u) return u=="party1" and true or nil end
	function UnitInRaid(u) return u=="raid1" and 1 or nil end
	function UnitFullName(u) return ({target="Aeloria",party1="Brannor",raid1="Elyndra",friend="Lorien",other="Mira",third="Thalia",fourth="Doran"})[u] end
	local guids={target="Player-1-01",party1="Player-1-02",raid1="Player-1-03",friend="Player-1-04",other="Player-1-05",third="Player-1-06",fourth="Player-1-07"}
	function UnitGUID(u) return guids[u] end
	function UnitIsVisible(u) return guids[u]~=nil end
	function IsInGroup() return group end
	function IsInRaid() return raid end
	C_UnitAuras={GetAuraDataByIndex=function(_,i) return auras[i] end}
	C_ChatInfo={
	    InChatMessagingLockdown=function() return false end,
	    SendChatMessage=function(msg,ch,_,target) sent[#sent+1]={msg,ch,target} end,
	    PerformEmote=function(emote,name) sent[#sent+1]={emote,name}; return false end
	}
	function CreateFrame() return {RegisterEvent=function() end,SetScript=function() end} end
	assert(loadfile("Data.lua"))("ImmerseMe_Encounters",ns)
	assert(loadfile("Core.lua"))("ImmerseMe_Encounters",ns)
	ns:InitDB()
	local function aura(id,u,dur)
	    return {auraInstanceID=id,sourceUnit=u,duration=dur or 1800,expirationTime=type(dur or 1800)=="number" and now+(dur or 1800) or nil,name="Fortitude",icon=123}
	end
	auras={aura(1,"target")}; ns:Scan(true); eq(#ns.history,0,"baseline")
	auras[2]=aura(2,"target"); ns:Scan(false); eq(#ns.history,1,"new stranger buff")
	eq(#sent,0,"no automatic sends")
	local e=ns:Latest(); eq(e.name,"Aeloria","source identity")
	ns:Scan(false); eq(#ns.history,1,"no duplicate scan")
	auras[3]=aura(3,"target"); ns:Scan(false); eq(#ns.history,1,"repeat caster cooldown")
	auras[4]=aura(4,"player"); auras[5]=aura(5,"party1"); auras[6]=aura(6,"npc"); auras[7]=aura(7,"friend",30); ns:Scan(false); eq(#ns.history,1,"ignore self party NPC short")
	auras[8]=aura(8,"friend",secret); ns:Scan(false); eq(#ns.history,1,"secret duration")
	eq(ns:Respond(e,"THANK"),true,"explicit emote")
	eq(sent[1][2],"Aeloria","targeted emote")
	eq(ns:Respond(e,"BOW"),false,"already answered")
	local demo=ns:Record("Demo","Preview",nil,true); eq(ns:Respond(demo,"whisper"),true,"demo responds")
	eq(#sent,1,"demo never transmits")
	ns.db.includeGroup=true; auras[9]=aura(9,"party1"); ns:Scan(false); eq(#ns.history,3,"optional group")
	local g=ns:Latest(); eq(ns:Respond(g,"whisper"),true,"explicit whisper"); eq(sent[2][3],"Brannor","correct whisper recipient")
	local fail=ns:Record("Mira","Blessing",nil,false,"Player-1-05")
	C_ChatInfo.PerformEmote=function() return true end -- restricted
	eq(ns:Respond(fail,"BOW"),false,"failed emote")
	eq(fail.status,"new","failed response remains pending")
	combat=true; auras[10]=aura(10,"other"); ns:Scan(false); eq(ns.baselined,false,"combat invalidates baseline")
	eq(ns:SendText("Wait","SAY"),false,"combat send blocked")
	combat=false; ns:Scan(true); eq(#ns.history,4,"postcombat baseline")
	eq(ns:Channel(),"SAY","solo channel")
	group=true; eq(ns:Channel(),"PARTY","party channel")
	raid=true; eq(ns:Channel(),"RAID","raid channel"); raid=false; group=false
	eq(ns:SendText("Wait","PARTY"),false,"no party")
	eq(ns:SendText("Wait","RAID"),false,"no raid")
	eq(ns:SendText("bad|link","SAY"),false,"unsafe message")
	eq(ns:SendText("Wait","SAY"),true,"manual dialogue")
	ns.db.tone="noble"; eq(ns:Phrase("mana"),"Allow me a moment to restore my mana.","character tone")
	ns.db.phrases["noble:mana"]="One moment, friends."; eq(ns:Phrase("mana"),"One moment, friends.","custom phrase")
	local prev=#ns.history
	auras[11]=secret; ns:Scan(false); eq(ns.baselined,false,"secret aura aborts")
	auras[11]=aura(11,"third"); ns:Scan(false); eq(#ns.history,prev,"recover with baseline")
	ns.db.enabled=false; auras[12]=aura(12,"fourth"); ns:Scan(false); eq(#ns.history,prev,"disabled prompts ignore new buffs")
	ns.db.enabled=true
	now=1100; ns:Prune(); eq(#ns.history,0,"session aging")
	eq(ns:Respond(fail,"THANK"),false,"expired entry")
	for i=1,30 do ns:Record("Player"..i,"Fortitude",nil,false) end
	eq(#ns.history,20,"bounded history")
	-- Incremental API coverage: unrelated restricted aura does not block an explicit delta.
	ns.history={}; ns.cooldown={}; ns.seen={}; ns.baselined=false; auras={}
	local incoming=aura(100,"friend"); incoming.isHelpful=true; incoming.expirationTime=now+1800
	ns:ProcessAuraUpdate({addedAuras={secret,incoming}})
	eq(#ns.history,1,"delta after restricted aura")
	eq(ns:Latest().name,"Lorien","incremental caster")
	eq(ns.diagnostics.events,1,"event counter")
	eq(ns.diagnostics.reasons["restricted added aura"],1,"reason counter")
	now=now+121
	local renewed=aura(100,"friend"); renewed.isHelpful=true; renewed.expirationTime=now+1800
	C_UnitAuras.GetAuraDataByAuraInstanceID=function(_,id) if id==100 then return renewed end end
	ns:ProcessAuraUpdate({updatedAuraInstanceIDs={100}})
	eq(#ns.history,2,"refresh after cooldown")
	eq(ns.diagnostics.refreshed,1,"refresh counter")
	ns:ProcessAuraUpdate({updatedAuraInstanceIDs={100}})
	eq(#ns.history,2,"unchanged expiry ignored")
	local bad=aura(101,nil); bad.isHelpful=true
	ns:ProcessAuraUpdate({addedAuras={bad}})
	eq(ns.diagnostics.reasons["caster unavailable"],1,"missing caster diagnosed")
	eq(#ns.history,2,"unknown caster not guessed")
	local harmful=aura(102,"other"); harmful.isHelpful=false; harmful.isHarmful=true
	ns:ProcessAuraUpdate({addedAuras={harmful}})
	eq(#ns.history,2,"harmful ignored")
	ns:ProcessAuraUpdate({removedAuraInstanceIDs={100}})
	eq(ns.seen[100],nil,"removed aura cleared")
	combat=true
	ns:ProcessAuraUpdate({addedAuras={aura(103,"third")}})
	eq(#ns.history,2,"combat delta ignored")
	combat=false


end)
