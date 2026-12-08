# How it works

## A passing kindness

Encounters watches your own auras (`UNIT_AURA` on `player`). A new helpful aura becomes an
encounter when all of these hold:

- it comes from **another player**: not you, not an NPC;
- that player is **not in your group** (unless *Include group buffs* is on in the settings);
- it lasts at least **five minutes** (`minDuration` in [`Data.lua`](../Data.lua));
- the same caster hasn't already given you one in the last **two minutes**.

A refresh counts too: if a buff you already have is renewed with a later expiry time, after that
two-minute cooldown, it is a new encounter.

When you log in, change zone or leave combat, the auras you already have are taken as the baseline,
so a buff you had before is never announced again. Nothing is scanned in combat.

### Who cast it

The caster comes from the aura's `sourceUnit`, looked up through the public unit name and GUID
functions. If the client doesn't say who cast it, or hides the aura's details, the buff is
skipped. Encounters never guesses a name. Very fast passers-by may be missed. `/ime status` lists
what was seen and why anything was skipped; `/ime debug` prints it live.

### Answering

- **Thank / Bow** asks the game for that emote aimed at the caster by name
  (`C_ChatInfo.PerformEmote`). Your target doesn't change. The server may not deliver an emote if
  the caster is out of range; use Whisper then.
- **Whisper** sends your tone's gratitude phrase to the caster.
- **Pass** dismisses it.

Each encounter can be answered once. A successful call means the message was submitted, not that
it arrived.

## Dialogue compass

Each phrase has a line for every tone. **Auto** speaks to the raid if you're in one, else the
party, else `/say`. If you pick Party or Raid yourself and you're not in one, nothing is sent; it
never falls back to another channel. Messages with `|` (links, colour codes) are refused.

## Combat

In combat the medallion is held back, open panels close and no message is sent. Inside dungeons
and raids the medallion stays hidden too; encounters go to the journal, and `/ime reply` still shows
one when you ask. After combat the
auras are baselined again.

## What is saved

Per character (`ImmerseMeEncountersDB`): your settings, tone, custom phrases and panel positions.
The journal and the names in it are kept for the session only: at most 20 encounters, each for 15
minutes.

## Preview

`/ime demo` (or *Preview encounter* in the settings) shows a made-up encounter, visibly labelled.
Its buttons never send anything.
