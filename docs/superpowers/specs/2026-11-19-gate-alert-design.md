# Gate alert: design

Status: Rickey asked to continue all night with best assumptions, 2026-11-19. The calls are mine and Rickey can overrule them. Gates are Samaii's area; this step only adds the System alert and keeps the existing portal.

## Intent

In the anime, the System announces a gate before the hero goes in. Today the game unlocks the portal with a one-line toast ("Portals unlocked…"). Instead, a System alert should unfold in your room: a gate has opened. The portal behind it lights up, and you walk in.

## What it does

- **When:** the first time the portals open in a session, which happens through the Daily Quest's completion or the Penalty Zone ending.
  - The alert unfolds once you are in the hub and no other System window is up: after the Daily Quest's "QUEST COMPLETE" has closed, after the title, and with Status closed.
  - If you are elsewhere (the Penalty Zone), it waits until you are back in the hub.
- **The window** is a System window (look A), straight ahead at the usual distance, with lazy follow and a chime. It contains:
  - header `◆ ALERT`;
  - title band `A GATE HAS OPENED`;
  - rows `Rank` E, `Gate` Goblin Warren, `Inside` Goblins · Kobolds;
  - a red warning `⚠ Clear the gate before it closes on you`, which is flavour only (no timer exists yet);
  - one outlined button `OK`.
- **Dismissing it:** OK (click / E / Enter on the computer; ray + trigger, a poke or A in VR), or Esc. Its arrival does not pause the game.
- **The old toast:** "Portals unlocked…" is replaced by the alert when the alert shows. It still shows on Rocky's other paths, such as the F1 debug unlock.
- **The portal:** it stays where it is in the hub (the back wall). In AR the portal is already kept and floats in your room. Placing it on your real wall is a later step that needs Meta's room data.
- **Reset:** the alert can show again in a new session.

## Approaches

| Approach | Trade-off | Decision |
| --- | --- | --- |
| A System alert window sequenced after the other windows | Matches the anime and reuses the System window piece | **Chosen** |
| A louder toast | Cheap, but not the System's voice | Rejected |
| Moving the portal on the alert | Needs Meta room data for AR; that is a later step | Later |

## Constraints

- Rocky's tests are unedited (172/0, playtest 9/0); combat 53/0; System tests 0 failures.
- Original wording only.
