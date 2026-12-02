# Tutorial, Practice Dungeon, System Pause/HUD and Hands — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the confusing first minutes and the default Godot UI. The new opening is:

> title → tutorial room (6 lessons) → small practice dungeon → System NOTIFICATION → wake

Alongside it:
- a System-style pause menu, with hold-B or palm-up to pause;
- HP/MP/LV on the wrist;
- hand tracking (pinch, poke, palm-up, grab, pinch-teleport) that switches automatically with the controllers.

**Spec:** `docs/superpowers/specs/2026-11-30-rework-design.md`, the "Revision 2026-12-01" section, plus the mocks `assets/rework/full-gameplay.html` and `assets/rework/tutorial-pause-hands.html`.

## Global Constraints

- Everything from the M1 and M2 plans still holds:
  - Quest first, on the Mobile renderer and Quest budget;
  - never dark; anime `SystemStyle` panels on real time;
  - one-controller play (the right or left alone);
  - tips with first-time slow motion;
  - tests: do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed, rerun once if the mouse flakes); `combat_tests` 53/0; `system_tests` 0 failures;
  - no attribution lines;
  - build for the headset with `tools/quest_build.sh` (dated app name).
- **Opening order:** title → `tutorial` room → `practice` room → NOTIFICATION → white 1.2 s → wake (unchanged after that). SKIP OPENING goes straight to the wake. The temple is removed from the flow; its files stay.
- **Tutorial room:** a lit training hall (stone textures, warm key light; never dark) with six floor rings, 1.0 m radius, in a line 2.5 m apart. A ring is gold `#FFC94A` when current, green `#3FE07F` when done, and blue `#2FB6FF` when not yet reached.
  - Lessons and the copy for each panel:
    1. `! TRAINING · 1 / 6`: `Point at this window and pull the trigger.` (hands: `Pinch your index and thumb.`)
    2. `! TRAINING · 2 / 6`: `Walk to the next ring.` (walking for real or with the stick both count; flicking to turn, then a teleport, are each shown as a tip)
    3. `! TRAINING · 3 / 6`: `Grab the dagger.` (grip or a closed hand; slow motion the first time)
    4. `! TRAINING · 4 / 6`: `Hit the dummy. Then block its swing.` (3 hits, then 1 block of a slow 1.5 s wind-up)
    5. `! TRAINING · 5 / 6`: `Dodge the orb.` (a slow red orb at 1.5 m/s; it counts as dodged if it passes at least 0.3 m from the head)
    6. `! TRAINING · 6 / 6`: `Pause, then open Status.` (hold B or palm-up hold, then tap B or palm-up pinch)
  - After lesson 6, an E gate (`GatePortal`, from M2) opens at the end of the hall. Walking in or pressing A goes to `practice`.
- **Practice dungeon:** a small warren-style room with 3 goblins at 0.6× speed, 0.5× damage, and the same parry window. Clearing it triggers the NOTIFICATION (the M1 copy, ACCEPT/DECLINE behaviour, then white).
- **Pause:**
  - hold B ≥ 0.8 s (either controller has B or Y; Y holds too if bound), or the left menu button, or a palm-up pinch held ≥ 0.8 s;
  - tap B (< 0.8 s) or a palm-up pinch opens Status.
  - Pause menu (System style; replaces Rocky's flat pause page in XR and on desktop): `! PAUSED`, rows `RESUME`, `STATUS`, `SETTINGS`, `TIPS`, `QUIT TO TITLE`.
  - SETTINGS opens a System panel with the existing toggles (Body moves, Move stick, Controllers) plus `Hands: On / Off`.
  - Rocky's flat pages stay in his code for his tests; they are hidden behind the System panels, as with the title trick.
- **Wrist HUD (XR):**
  - a small System panel (0.14 × 0.07 m) on the wrist of the hand that isn't holding the dagger, falling back to whichever hand is tracked;
  - it shows `LV nn · R` and HP and MP bars;
  - it brightens when you look at it: the angle between the gaze and the wrist is under 25°.
  - Rocky's floor or flat HUD is never shown in XR. Desktop keeps a restyled top-left HUD in the System style.
- **Hands** (Meta hand tracking through the vendors plugin; enable `xr/openxr/extensions/hand_tracking` and the Meta hand-tracking export option; manifest feature optional):
  - pinch (index-thumb < 2 cm) = trigger or select;
  - a fingertip poke on a panel = touch;
  - palm up (palm normal within 35° of up) + pinch = Status, and held 0.8 s = pause;
  - a closed hand (curl > 0.7) near the dagger = grab, held while closed;
  - a pinch while pointing at the floor = teleport aim, release = go.
  - The game switches automatically: if the controllers aren't tracked and hands are, it uses hands. The ray comes from the hand aim pose.
- **Copy:** our own, exact as above.

## Review Focus

1. **Hands and controllers swap mid-lesson.** The lesson must not reset, and the pointer moves to the hand.
2. **The player walks back past finished rings or out of the hall.** The lessons stay in order, and the gate still opens only after lesson 6.
3. **Pause opened during the practice fight.** Enemies freeze, and the wrist HUD and pause menu are readable.
4. **The dagger held in the left hand, one controller.** The HUD moves to the other wrist, or stays visible.
5. **Desktop/browser.** The tutorial completes with keys and mouse: WASD walk, mouse point, LMB select or swing, RMB block, E grab, Space dodge, Esc pause, Tab Status.

---

### Task 1: System pause menu, settings panel, wrist HUD, desktop HUD

**Files:** create `scripts/system/pause_director.gd`, `pause_window.gd`, `settings_window.gd`, `wrist_hud.gd`; modify `scripts/main.gd`, `scripts/system_ui.gd` (hide its flat pages and HUD in XR behind the System panels), `scripts/player_rig.gd` (B hold and tap); tests.

- [ ] Write failing tests:
  - hold B ≥ 0.8 s pauses and tap B opens Status, on both controllers and with one controller;
  - the pause menu rows and their actions;
  - the settings toggles take effect;
  - in XR, Rocky's flat HUD and pages are never visible;
  - the wrist HUD follows the free hand and brightens under a 25° gaze;
  - the desktop HUD is restyled;
  - Rocky's pause tests still pass (unedited).
- [ ] Implement it. Run all suites and the playtest. Commit "System pause menu, settings and wrist HUD".

### Task 2: Tutorial room and practice dungeon in the opening

**Files:** modify `scripts/world_builder.gd` (`build_tutorial()`, `build_practice()`); create `scripts/system/tutorial_director.gd`; modify `scripts/system/opening_director.gd` (the new order) and `main.gd`; tests.

- [ ] Write failing tests:
  - each lesson completes only on its action (XR simulated, one controller, and desktop keys);
  - ring colours;
  - the order is kept (Review Focus 2);
  - the gate opens after lesson 6 and leads to practice;
  - practice has 3 goblins at the reduced stats;
  - clearing it gives the NOTIFICATION, then white, then the wake;
  - SKIP OPENING still works;
  - the temple is no longer entered.
- [ ] Implement it, capture the tutorial windowed, run all suites and the playtest, build to the Quest with `tools/quest_build.sh`, and commit "Tutorial room and practice dungeon".

### Task 3: Hand tracking

**Files:** create `scripts/system/hand_input.gd` (pure gesture logic, plus a node reading the `XRHandTracker` joints); modify `player_rig.gd`, `system_windows.gd` / `window_pointer.gd` (pinch and poke), `tutorial_director.gd` (hand copy), `project.godot` and `export_presets.cfg`; tests.

- [ ] Write failing tests (pure, on joint data):
  - the pinch threshold;
  - palm-up within 35°;
  - curl > 0.7 grabs;
  - floor-pinch teleport;
  - palm-up pinch gives Status, and held 0.8 s pauses;
  - auto-switch between controllers and hands (Review Focus 1);
  - window ray and poke from hands.
- [ ] Implement it, check the manifest has the hand-tracking feature, run all suites and the playtest, build to the Quest, and commit "Hand tracking".
