# ImmerseMe: Encounters

**Less typing. More living.**

Version 0.1.1 - initial playable prototype for World of Warcraft: Forever (1.60.1, interface 16001).

A quiet social companion for the ImmerseMe collection. It recognizes a passing kindness and lets *you* choose the response. It never automatically talks, targets a player, or casts spells.

## Install

1. Exit World of Warcraft.
2. Extract the ZIP.
3. Copy the entire `ImmerseMe_Encounters` folder into
   `World of Warcraft\_forever_\Interface\AddOns\`.
4. Start WoW Forever and enable ImmerseMe: Encounters in the AddOns list.
5. In game, enter `/ime demo` to preview a completely simulated encounter.

No other addons or external libraries are required. Existing ImmerseMe modules are not modified.

## Use

| Command | Purpose |
|---|---|
| /ime | Open or close the dialogue compass |
| /ime reply | Show the latest unanswered encounter |
| /ime journal | Open the session encounter journal |
| /ime settings | Customize prompts, tone and phrases |
| /ime demo | Preview a simulated buff encounter; no messages are sent |
| /ime reset | Reset saved panel positions (then /reload) |
| /ime status | Print buff detection counters and skip reasons |
| /ime debug | Toggle live diagnostic messages |
| /ime help | Display command list |

Under Options > Keybindings, find **ImmerseMe: Encounters** and assign your own shortcuts for the dialogue compass, journal and latest encounter. No existing binding is overwritten. Drag a panel by its heading to reposition it; Escape closes panels.

### A passing kindness

By default, a new readable helpful aura from another player that lasts at least five minutes creates a small prompt. Self buffs, NPCs, group buffs, short auras and repeated buffs from the same caster within two minutes are excluded. Existing auras are baselined when logging in, changing world state, or leaving combat.

- **Thank / Bow:** requests a native emote directed at the recorded caster using the modern emote API; does not change targets.
- **Whisper:** sends the selected character's gratitude phrase to the recorded caster.
- **Pass:** dismisses the encounter.
- Closing the prompt or letting it fade leaves the encounter available in the journal.
- If an emote request fails, use Whisper. The server may not deliver an emote if the target is out of range.

### Dialogue compass

Eight common phrases: Greet, Ready, Thanks, Farewell, Rest, Mana, Wait, Help.

Choose a phrase and preview it; click Speak to submit. Auto selects raid, party, or say depending on group membership. You can explicitly choose Say, Party or Raid. No channel fallback is performed for a manually chosen unavailable group.

### Personality and journal

Four character tones: Natural, The Noble, The Wanderer and The Reserved.
Settings allow custom phrases for each tone and action, including the gratitude whisper.
The journal retains at most 20 entries for 15 minutes during the session only. Character preferences and panel positions persist; player names and encounter history do not.

## Design

Original bronze-and-leather panels, compass ornament, and suite icon; client-provided fantasy fonts and spell icons. No minimap overlay or edits to the Blizzard interface.

## Safety and limitations

- The addon pauses its prompts and outgoing communication in combat.
- If a caster or aura is not accessible through the public API, it skips the event; it does not infer the name or bypass restrictions.
- New auras and readable extensions to existing aura expiry times trigger detection, subject to the caster cooldown.
- Caster detection depends on the client exposing a usable source unit. Very fast passersby may be missed.
- A successful API call is a submission, not proof of server delivery.
- This prototype detects buffs only. Greetings, trading, resurrection, and dungeon completion are future scope.
- Test mode is visibly labeled and cannot send real communication.

## Validation

Run the bundled mock tests from the addon folder with Lua:
```
lua test.lua
lua test_ui.lua
```

The tests validate core rules and mocked UI interactions. Lua syntax and archive contents have also been checked. Actual rendering, target-name behavior, and event delivery need verification inside the Forever client.

API references:
- https://warcraft.wiki.gg/wiki/API_C_ChatInfo.PerformEmote
- https://warcraft.wiki.gg/wiki/API_C_ChatInfo.SendChatMessage
- https://warcraft.wiki.gg/wiki/API_C_UnitAuras.GetAuraDataByIndex
- https://warcraft.wiki.gg/wiki/Creating_key_bindings
