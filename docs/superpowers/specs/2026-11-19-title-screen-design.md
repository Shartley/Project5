# Title screen: design

Status: approved by Rickey (option 1), 2026-11-19. A short design for a small change.

## Intent

The game should open the way the anime does: in darkness, with only the System speaking to you. You press START, the room's lights come up as you "wake", and the Daily Quest unfolds. This is the first screen on every platform and the first System moment.

## What it is

- **The title window** is a floating System window (the same piece as the Daily Quest: same look A, unfold, chime and lazy follow). It holds:
  - the header `◆ SYSTEM`;
  - the title band `AWAKENING`;
  - the line `The System is waiting.`;
  - a short controls hint (one version for VR, one for the computer);
  - one button, `START`.
- **The order:** title, then START, then the window folds, then the hub's lights fade up (the "wake"), then the Daily Quest offer unfolds.
- **Rocky's welcome window** no longer appears at startup (Rickey chose this). Its buttons stay in the pause menu, and its controls hint moves onto the title. Rickey will tell Rocky.
- **Pressing START:**
  - **VR:** right-hand ray plus trigger, a poke, or A.
  - **Computer and browser:** click, E or Enter.
- **While the title shows,** Esc, Tab, losing the browser's pointer lock, the headset regaining focus and lost tracking do not open Rocky's menus. The title has to be pressed.
- **After F1 > "Reset entire session"** you are back at the title in the dark.

## Same in VR and the browser, ready for AR

- The window is placed relative to the player, straight ahead, at the same distances as the Daily Quest: 1.2 m in VR, 0.8 m on the computer. Nothing about it is tied to the virtual hub.
- **VR and browser today:** the hub is dark during the title, and the wake fades its lights up.
- **AR (Quest passthrough, next step):** the title floats in your real room with passthrough dimmed, and the wake brightens passthrough. The wake is one 0–1 value. Today it drives the hub's lights; the AR step will also make it drive passthrough.

## Approaches

| Approach | Trade-off | Decision |
| --- | --- | --- |
| Title as a floating System window, using the same piece as the Daily Quest | Matches the anime and works the same everywhere; reuses tested code | **Chosen** |
| Title as a new page in Rocky's flat menus | Least work, but flat, the opposite of the System look, and it differs between VR and the computer | Rejected |
| Title → Rocky's welcome → Daily Quest | Keeps Rocky's onboarding, but three windows in a row before play | Rejected by Rickey (picked option 1) |

## Constraints

- Rocky's `tests/run_tests.gd` (172) and `tests/visual_playtest.gd` stay unedited.
  - His startup check needs the hub with a menu open.
  - His playtest clicks the first welcome button.
  - So at startup Rocky's welcome menu state stays open, but hidden behind the title.
  - START closes that menu state, which is also what wakes the Daily Quest.
- Combat checks (53) and the System checks keep passing.
- Original wording only; no copied lines from the show.

## Left to the builder

- How dark the hub is during the title (the window must stay easy to read, with the room barely visible).
- The fade curve (about 1.5 s, eased).
- How the shared pointer input is split out of the Daily Quest code so both windows use it.
