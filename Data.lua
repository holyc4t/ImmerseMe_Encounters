local _, ns = ...
ns.defaults = {
    enabled = true, includeGroup = false, minDuration = 300, promptSeconds = 14,
    tone = "natural", channel = "auto", phrases = {}, positions = {},
    nudgeX = 0, nudgeY = 0,
}
-- The encounter medallion at the left end of the minimap's lower edge (the Seasons year arc's
-- circle, which starts at 240 degrees). Angle in degrees, 0 = east, counter-clockwise; radius
-- x the minimap's radius; sizes in pixels; times in seconds.
ns.medallion = { angle = 236, radius = 1.36, scale = 1.15, size = 30, ribbonHeight = 22, ribbonMax = 180,
    unfurl = 0.6, fold = 0.4, answeredHold = 2, fadeOut = 1.5 }
ns.answered = { THANK = "Thanked", BOW = "Bowed", whisper = "Whispered" }
ns.tones = { "natural", "noble", "wanderer", "reserved" }
ns.toneLabels = { natural = "Natural", noble = "The Noble", wanderer = "The Wanderer", reserved = "The Reserved" }
ns.dialogue = {
    { id="greet", label="Greet", icon="INV_Misc_Note_01", emote="HELLO",
      natural="Greetings, everyone!", noble="Well met, my friends.", wanderer="May your path be kind.", reserved="Greetings." },
    { id="ready", label="Ready", icon="Ability_Warrior_BattleShout",
      natural="I'm ready!", noble="I stand ready. Let us press on.", wanderer="My strength is renewed. Lead on.", reserved="Ready." },
    { id="thanks", label="Thanks", icon="Spell_Holy_PrayerOfHealing",
      natural="Thank you, everyone!", noble="I am grateful for your company.", wanderer="Your kindness will not be forgotten.", reserved="My thanks." },
    { id="farewell", label="Farewell", icon="INV_Misc_Map_01",
      natural="Safe travels, everyone!", noble="May fortune favor you, friends.", wanderer="May the winds guide your journey.", reserved="Farewell." },
    { id="rest", label="Rest", icon="INV_Misc_Food_15",
      natural="Can we take a short break?", noble="Let us rest here for a while.", wanderer="Let us pause and catch our breath.", reserved="Short break, please." },
    { id="mana", label="Mana", icon="INV_Potion_76",
      natural="I need a moment to recover mana.", noble="Allow me a moment to restore my mana.", wanderer="I must replenish my magic before we continue.", reserved="Need mana." },
    { id="wait", label="Wait", icon="Ability_Defend",
      natural="Wait a moment, please.", noble="Hold a moment, friends.", wanderer="Let us linger here a moment.", reserved="Wait, please." },
    { id="help", label="Help", icon="Spell_Holy_Heal",
      natural="Could I get some help, please?", noble="Friends, I could use your aid.", wanderer="I would welcome a helping hand.", reserved="Could use help." },
}
ns.whispers = {
    natural="Thank you for the blessing, friend!",
    noble="You have my gratitude. May the Light watch over you.",
    wanderer="Thank you for your kindness. May the winds guide you.",
    reserved="My thanks for the blessing.",
}
function ns:Phrase(id)
    local tone = self.db.tone
    local custom = self.db.phrases[tone .. ":" .. id]
    if type(custom) == "string" and custom ~= "" then return custom end
    if id == "whisper" then return self.whispers[tone] end
    for _, item in ipairs(self.dialogue) do
        if item.id == id then return item[tone] or item.natural end
    end
end
