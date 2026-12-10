<img src="docs/images/icon.png" width="96" align="right" alt="">

# ImmerseMe: Encounters

**Less typing. More living.** A quiet social companion for roleplayers in
**World of Warcraft: Forever**.

When a stranger casts a kindness on you in passing, Encounters notices and lets *you* choose how
to answer: a thank-you, a bow, a whispered word of gratitude, or nothing at all. A dialogue compass
puts eight everyday phrases one click away, spoken in your character's own voice. It never talks,
targets or casts on its own.

## What it does

- **A passing kindness.** When another player gives you a lasting buff, a small toast slides out
  beside your quest objectives, on the side facing the middle of the screen: *Aeloria blessed you*,
  the spell, and buttons to **Thank**, **Bow** or **Whisper**. To let it go, click the **×** in its
  corner or right-click it. Hover it to pause the countdown. Let it fade and the encounter waits in
  the journal.
- **Return the blessing.** Paladins, priests, mages and druids get a fourth row on the toast:
  *Return Kings*, or whichever of your buffs suits the giver's class (Wisdom for a mage, never
  Might). One click casts it on them, even a stranger you haven't targeted. Your target comes right
  back. Thanking leaves the row up, so you can do both. Hover it to see why that buff was picked.
  If they've wandered out of reach, the row tells you, so you can step closer and try again. The
  toast, the journal and the cast all use both of a character's names.
- **Dialogue compass.** Greet, Ready, Thanks, Farewell, Rest, Mana, Wait and Help. Pick a phrase,
  read it, click **Speak**. It goes to raid, party or say depending on your group, or to the channel
  you choose.
- **Four character tones**: Natural, The Noble, The Wanderer and The Reserved. Rewrite any phrase in
  the settings.
- **Encounter journal** for the current session: the last 20 encounters from the past 15 minutes.
- **Quiet when it matters.** Nothing pops up in combat or inside dungeons and raids (encounters still
  go to the journal), and no message is sent during a fight.
- **Safe preview**: `/ime demo` shows a made-up encounter; nothing is sent.

## Install

1. Download `ImmerseMe_Encounters-vX.Y.Z.zip` from the [latest release](../../releases/latest).
2. Extract it into `World of Warcraft/_forever_/Interface/AddOns/`. You should end up with an
   `AddOns/ImmerseMe_Encounters` folder.
3. Restart the game (a `/reload` is not enough the first time).

## Commands

| Command | What it does |
|---|---|
| `/ime` | Open or close the dialogue compass |
| `/ime reply` | Show the latest unanswered encounter |
| `/ime journal` | Open the session's encounter journal |
| `/ime settings` | Prompts, tone and your own phrases |
| `/ime demo` | Preview a made-up encounter; nothing is sent |
| `/ime move` | Drag the toast somewhere else; run it again to lock it |
| `/ime reset` | Put the toast back and reset panel positions (then `/reload`) |
| `/ime help` | Every other command |

`/encounters` works too. Under *Options > Keybindings > ImmerseMe: Encounters* you can bind keys to
the dialogue compass, the journal, the latest encounter and **Return the blessing**; no existing
binding is changed. Drag a
panel by its heading to move it; Escape closes it.

## Good to know

- **English only** for now, and only tested with an English game client.
- Only buffs for now. Greetings, trades, resurrections and dungeon clears may come later.
- Part of **ImmerseMe**, a family of small roleplay addons that each work on their own. Pairs well
  with [ImmerseMe: Weather](https://github.com/holyc4t/ImmerseMe_Weather),
  [ImmerseMe: Geography](https://github.com/holyc4t/ImmerseMe_Geography) and
  [ImmerseMe: Seasons](https://github.com/holyc4t/ImmerseMe_Seasons).

## More

- [How it works](docs/how-it-works.md) and [customizing it](docs/customizing.md)
- [Contributing](CONTRIBUTING.md)

## License

[MIT](LICENSE). World of Warcraft is a trademark of Blizzard Entertainment. This is a fan project,
not affiliated with or endorsed by Blizzard.
