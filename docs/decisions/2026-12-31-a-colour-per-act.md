# The menus take a colour in each act

- **Decided by**: Thomas, 2026-12-31; shades by Claude, seen by Thomas on the real screens
- **Status**: applies

## Context

What is selected in the menus was orange, like the fire, the wood and Kael. Thomas was
not convinced by that orange, and asked for one colour per act that reflects the elemental
side of the story.

## Options

1. One other colour for the whole game (ivory, petrol blue, old gold, garnet).
2. One colour per act, after the element of its story.

## Decision

The second one:

| Act | Element | Colour |
| --- | --- | --- |
| 1, the griffon's city | earth | green |
| 2, Mulseom | water | turquoise |
| 3, the desert and the Eye | shadow | violet |
| 4, Albe | light | golden ivory, with dark letters |

The main menu has the colour of the last save. The heroes keep their own colours. Fire
orange stays for the fire, and in a fight for low health, critical hits, the
trail of a gauge and the words at its end.

## Consequences

- The act is a story flag (`GameManager.ACT_FLAG`), saved with the others. Nothing sets it
  yet: the game only has act 1, so the menus are green.
- A screen takes its colours when it is built. The step of the story that opens an act
  must set the flag before the next town is loaded. The F1 window of the developer tools
  is built once: it keeps the colours of the act it was first opened in.
- The story is not settled: that the griffon is the primordial of earth, and shadow for the
  desert, may still change. The colours are in one table (`DesignTokens.ACT_COLORS`).
