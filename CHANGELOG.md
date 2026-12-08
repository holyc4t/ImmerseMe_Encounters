# Changelog

From 1.0.0 on, every release is listed on this repository's Releases page, with notes taken from
its pull request. The `CHANGELOG.md` inside each release zip has the full history.

## 1.0.0

First release.

- **A passing kindness.** When another player gives you a lasting buff, a small prompt lets you
  Thank, Bow, Whisper your gratitude or Pass. Nothing is ever sent unless you choose it.
- **Dialogue compass.** Eight everyday phrases (Greet, Ready, Thanks, Farewell, Rest, Mana, Wait,
  Help), spoken in say, party or raid with one click.
- **Four character tones**: Natural, The Noble, The Wanderer and The Reserved. Every phrase can be
  rewritten in the settings.
- **Encounter journal** for the session, a safe preview (`/ime demo`) and optional key bindings.
- Quiet in combat: prompts and outgoing messages pause until the fight is over.
- Commands: `/ime` (or `/encounters`); `/ime help` lists them all.

## 0.1.1

- Process individual UNIT_AURA added and updated aura payloads, including readable expiry extensions.
- Do not drop readable delta events merely because other auras are restricted.
- Resolve exact caster identity through public unit name and GUID lookups when available.
- Add /ime status and /ime debug to diagnose live-client behavior.

## 0.1.0

- Contextual buff encounter notifications with manual thanks, bow, whisper and dismissal.
- Dialogue compass with eight editable phrases and four character tones.
- Session-only journal, configurable thresholds, display duration and group-buff handling.
- Safe simulation, movable windows and opt-in key bindings.
- Out-of-combat public aura scanning and restrictions-aware chat submission.
