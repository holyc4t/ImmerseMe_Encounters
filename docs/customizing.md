# Customizing

Most players only need `/ime settings`: tone, prompts on or off, group buffs and your own text for
any phrase. Those choices are saved per character.

To change the built-in defaults, edit [`Data.lua`](../Data.lua), which is safe to edit. After
editing, `/reload` in game. Run `lua tests/run.lua` from the repo root to check nothing broke.

## Defaults

```lua
ns.defaults = {
    enabled = true, includeGroup = false, minDuration = 300, promptSeconds = 14,
    tone = "natural", channel = "auto", phrases = {}, positions = {},
}
```

- `minDuration`: how long a buff must last, in seconds, to count as an encounter (60 to 1800).
- `promptSeconds`: how long the toast stays before it fades into the journal (5 to 30). Hovering
  it pauses the countdown.
- `includeGroup`: also prompt for buffs from your own party or raid.
- `channel`: `auto`, `SAY`, `PARTY` or `RAID`.

Where the toast sits by default is set by `ns.medallion` in `Data.lua`: `toastX`, `toastY` (the
medallion's centre, in pixels from the bottom centre of the screen). `/ime move` lets each character
drag it elsewhere instead.

New defaults apply to characters that haven't changed that setting yet.

## Phrases

Each entry of `ns.dialogue` is one button of the compass, with a line per tone:

```lua
{ id="mana", label="Mana", icon="INV_Potion_76",
  natural="I need a moment to recover mana.", noble="Allow me a moment to restore my mana.",
  wanderer="I must replenish my magic before we continue.", reserved="Need mana." },
```

- `icon` is a game icon name (from `Interface\Icons`).
- A tone without its own line uses `natural`.
- `ns.whispers` holds the gratitude whisper for each tone.

## Tones

`ns.tones` lists the tones in order and `ns.toneLabels` their names. To add one, add its key to
both, then a line for it in each `ns.dialogue` entry and in `ns.whispers`.
