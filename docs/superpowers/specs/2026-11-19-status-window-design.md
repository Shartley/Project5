# Status window: design

Status: Rickey asked for it ("start the status window… do best assumptions"), 2026-11-19. The calls below are mine and Rickey can overrule them.

## Intent

The anime hero's "HUD" is the Status window he calls up. The same should happen here: X on the controller (Tab on the computer) unfolds a floating System Status window with your level, rank, XP, HP/MP/fatigue, the five stats and your points, where you can spend points. Press again to fold it away. It works the same in VR, AR (floating in your room) and the browser.

## What it shows (original wording)

- Header `◆ STATUS`.
- Title band: `LV 01 · RANK E`, which updates live.
- XP line: `XP 12 / 50`, or `XP MAX` at level 50.
- Three bars:
  - HP, red, value `100/100`;
  - MP, blue;
  - FATIGUE, gold.
  Each has a label, the bar and the value.
- Five stat rows: `Strength 10` with a small description on the right (Rocky's existing descriptions) and a `+` button that shows only when points > 0.
- Gold line: `3 POINTS AVAILABLE` (hidden when 0).
- A potion row with three buttons:
  - `Health ×2`, `Mana ×1`, `Tonic ×0`;
  - each uses one potion through Rocky's existing potion action;
  - a button is dimmed at ×0.
- Footer button: `CLOSE`.

## Behaviour

- **Opening and closing:** X / Tab, or Rocky's "Status & potions" button, open it; X, Tab, Esc or CLOSE close it.
- **Pause:** it still uses Rocky's "stats" menu state, so the game pauses exactly as his status page does today. His flat page stays open but hidden behind the floating window, the same trick as the title.
- **Size and placement:**
  - The window is taller than the Daily Quest's, about 0.62 m × 0.78 m.
  - It opens straight ahead at the usual distance (1.2 m VR, 0.8 m computer) with lazy follow.
  - In VR it's pressed with the ray and trigger, or a poke.
- **Live values:** when stats change (a point spent, a potion used), the window updates in place.
- **Rocky's playtest:** it keeps seeing his flat status page, because the floating window is off when the title is skipped for `visual_playtest.gd`. This is the same choice Rickey made for the title.
- **AR:** it floats in your real room like the others; nothing extra is needed.

## Approaches

| Approach | Trade-off | Decision |
| --- | --- | --- |
| A floating System window over Rocky's hidden "stats" menu state | The same look everywhere; Rocky's pause, potions and tests keep working | **Chosen (my call)** |
| A non-pausing Status window, as in the show | Closer to the anime, but opening it mid-fight in VR would be unsafe without more design | Later, if Rickey wants it |
| Restyle Rocky's flat page | Least work, but flat, and it differs between VR and the browser | Rejected |

## Not in this step

- The palm-up hand gesture, which needs hand tracking.
- Equipment and inventory.
- A title/job line, because nothing in the game has one yet.
