# Rework Milestone 1: The Opening — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** On the Quest, the game plays the anime-style opening end to end:
1. title card;
2. double dungeon (laws, then the statues wake);
3. the System notification;
4. a white fade;
5. wake up in your bright real room;
6. the Status window;
7. the first Daily Quest.

It runs on the Mobile renderer, with stick movement everywhere, first-time tips with slow motion, and a Buttons option for body moves.

**Architecture:**
- An `OpeningDirector` (a System window director registered with the existing `SystemWindows` manager) replaces the `TitleDirector` and runs a state machine across these scenes.
- A new `temple` room in `world_builder.gd` is the double dungeon.
- `BodyActions` turns headset and controller motion (or buttons) into kneel, bow, praise and still.
- `SystemStyle` and the `SystemWindow` shader are restyled to the anime look. Every existing window inherits it.
- `TipDirector` shows one-time tips and drives `Engine.time_scale` for first-time slow motion.

**Tech Stack:** Godot 4.7.2 GDScript; Mobile renderer on Android (Quest), Compatibility elsewhere; Meta OpenXR vendors plugin 5.2.0 (passthrough).

**Spec:** `docs/superpowers/specs/2026-11-30-rework-design.md` (mocks in `docs/superpowers/specs/assets/rework/`).

## Global Constraints

- **Platform:**
  - The Quest comes first. Desktop and web keep running (the browser translation is a later plan), and the headless tests run on desktop.
  - Renderer: `rendering/renderer/rendering_method.mobile="mobile"`. Desktop and web stay `gl_compatibility`.
  - 72 FPS target on Quest 3/3S.
- **Room brightness:** passthrough is never darkened. Remove the AR dark sphere and the passthrough dimming from `ArMode`. The title's wake must not touch passthrough or AR lighting.
- **Anime panel style:** use `ref-notification.webp`, `ref-status.webp` and `anime-style-opening.html` in `docs/superpowers/specs/assets/rework/`.
  - The glass is near-black, with a scratch and crack texture and a 1 px light border at `#D2F0FF` 55 % alpha.
  - The header is a boxed label, with the circled "!" icon on notifications.
  - Messages are bold italic, white, with a glow of `#7FD8FF`.
  - Side rails are `#2FB6FF` with a glow, 10 px, with notches.
  - Blink in takes 0.6 s: the rails snap in over 0.0–0.3 s, the panel scans open from a 2 % line with a flicker over 0.12–0.54 s, and the text glitches in over 0.62–1.0 s.
  - Blink out takes 0.3 s and reverses it.
  - Fonts are Oxanium (labels) and Exo 2 Bold Italic (messages), from `assets/fonts/`. They are OFL; credit them in `assets/CREDITS.md`.
- **Colours:** System Blue `#2FB6FF`, glow `#7FD8FF`, text `#F4FBFF`, gold `#FFC94A`, red `#E5383B` (always with an icon).
- **Copy (our own; exact):**
  - Title card: `AWAKENING`, `PROJECT 5`, `PRESS ANY BUTTON`, and the button `SKIP OPENING`.
  - Temple tablet: `LAWS OF THE TEMPLE`, `I. Kneel before the throne.`, `II. Give praise to the one above.`, `III. Prove your faith.`, `…the rest is worn away`.
  - Notification: header `NOTIFICATION`, message `You have met the conditions to become a Player.`, sub-line `Accept?`, buttons `ACCEPT`, `DECLINE`.
  - Decline re-blinks: `The System does not accept refusal.` then the same offer again.
- **Status window** (from the reference):
  - `STATUS`, a big `LEVEL` number, `JOB: None`, `TITLE: None`;
  - an HP/MP pill-bar box with `FATIGUE: n`;
  - STR/VIT/AGI/INT/PER with values, and `AVAILABLE ABILITY POINTS n`;
  - values come live from `PlayerStats`.
- **Movement:**
  - Stick movement works everywhere, the AR room included. The setting `move_stick` is `"right"` or `"left"`, default `"right"`; the other stick snap-turns 30°.
  - Teleport: hold the move stick back, then aim and release.
  - Nothing requires the left stick.
- **Tips** (exact text):
  - `Push the stick to move`
  - `Pull the trigger to select`
  - `Grip to pick up`
  - `Move your head to dodge`
  - `Press A to continue`

  Each shows once per session and can be replayed from pause.
- **First-time slow motion:**
  - `Engine.time_scale` eases to 0.25 over 0.3 s of real time.
  - It holds until the action is done or 4.0 s of real time pass, then eases back to 1.0 over 0.3 s.
  - Tip panels and System windows animate on real time (unaffected by time scale).
  - XR head and hand tracking is unaffected.
- **Body moves setting:** `body_moves` is `"full"` or `"buttons"`. Under `"buttons"`:
  - kneel = A, bow = X (the stats action; the temple uses it, Status does not open there), praise = both triggers, still = both grips held;
  - each Daily Quest rep = A on the beat.
  - Desktop keys: K kneel, B bow, P praise, hold F still.
- **Double dungeon rules:**
  - **Phase 1:** three laws in order.
  - **Phase 2:** the statues wake for `FINALE_TIME := 60.0` s.
    - Player HP never drops below 1 during it.
    - A dagger on the floor must be picked up (Grip to pick up, with slow-mo), and the first lurch triggers the dodge tip.
  - At 60 s the notification blinks in; ACCEPT gives a white fade of 1.2 s, then the AR wake.
- **Law detection** (calibrated: standing head height is measured on entry):
  - **kneel:** head below 0.75 × standing height for 1.0 s (ruled 0.62 → 0.75 after the final review; between 0.75 and 0.85 the law I tablet line glows faintly as an "almost" cue);
  - **bow:** head pitch < −35° for 1.0 s;
  - **praise:** both controllers above head height + 0.15 m for 1.0 s;
  - **still:** head and both hands each moving < 0.08 m/s for 3.0 s;
  - **law III ("Prove your faith"):** kneel and bow together, then stay still while the statue's eyes glow, which happens every 6 s for 3 s.
  - Moving while the eyes glow (from law II onward) triggers a figure lurch and a red flash, never damage in Phase 1.
- **Daily Quest in the wake:** M1 keeps Rocky's existing workout (squats and punches, his counts and rewards), restyled. Push-ups and sit-ups come later (ruling).
- **Team code:**
  - Do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed); they must keep passing. At startup, Rocky's welcome menu stays open but hidden (the existing trick), and `visual_playtest` still skips the opening.
  - `combat_tests` stays 53/0, and `system_tests` 0 failures. Update existing system tests only where the restyle or the `TitleDirector` replacement changes what they read, and list each one.
- No attribution lines in commits. Run `--import` after a new `class_name`.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **The player sits down or plays seated during law I with Full body.** The calibration must not count a seated start as kneeling. Calibrate on standing, and if the head is below 1.2 m at calibration, show the tip suggesting Buttons. (Task 4 test.)
2. **Tracking lost or the headset removed during slow motion.** `Engine.time_scale` must return to 1.0 and never stay at 0.25. (Task 3 test.)
3. **Pause during the double dungeon.** Laws and the finale timer freeze, and resume without counting the pause. (Task 5 test.)
4. **Skip opening.** It goes straight to the AR wake with a correct state: level 1, Daily Quest available. (Task 6 test.)
5. **Passthrough unsupported.** The wake uses the virtual stand-in room at full brightness and never shows a black room. (Task 6 test.)

---

### Task 1: Mobile renderer, never-dark AR, settings

**Files:**
- Modify: `project.godot`, `scripts/system/ar_mode.gd`, `scripts/main.gd`
- Create: `scripts/system/game_settings.gd`
- Test: `tests/system_tests.gd`

**Interfaces:**
- Produces:
  - `class_name GameSettings extends RefCounted`:
    - `var move_stick := "right"`
    - `var body_moves := "full"`
    - `var tips_seen: Dictionary`
    - `func other_stick() -> String`
  - It lives as `game.settings`.

- [ ] Write failing tests:
  - no dark sphere exists, and passthrough alpha stays 0 at every wake value in the AR hub;
  - `game.settings` defaults;
  - `other_stick()`;
  - the project setting reads `mobile` for `.mobile`.
- [ ] Implement it. Run all suites and the windowed playtest, then export Quest Debug once to confirm the Mobile renderer builds. Commit "Rework: Mobile renderer on Quest, never-dark AR, settings".

### Task 2: Anime System panel style and blink in/out

**Files:**
- Modify: `scripts/system/system_style.gd`, `scripts/system/system_window.gd`, `scripts/system/unfold.gdshader` (to become a blink shader), all `*_window.gd` builders as needed
- Create: `assets/fonts/` (font files provided by the controller), `assets/ui/` (an optional noise or scratch texture made procedurally)
- Test: `tests/system_tests.gd`

**Interfaces:**
- Produces:
  - `SystemStyle.header(parent, text, icon := false)`;
  - `SystemStyle.message(parent, text, sub := "")`;
  - `SystemWindow.BLINK_IN := 0.6`, `BLINK_OUT := 0.3`;
  - existing `open` and `close` drive the blink.
  - A new `StatusWindow` layout per the Status constraint.

- [ ] Failing tests:
  - fonts load;
  - `open()` reaches "open" after 0.6 s and `close()` reaches "closed" after 0.3 s;
  - the Status layout has LEVEL, JOB, TITLE, the HP/MP/FATIGUE box, five stats and points, with live values;
  - every existing window still fits one line per label.
- [ ] Implement it, then capture the notification, Status and Daily Quest windows windowed at 1600x900. Compare them with the references and tune.
- [ ] Run all suites and the playtest. Commit "Rework: anime-style System panels with blink in and out".

### Task 3: Movement everywhere, tips and first-time slow motion

**Files:**
- Modify: `scripts/player_rig.gd` (Rocky's; extend it), `scripts/main.gd`
- Create: `scripts/system/tip_director.gd`, `scripts/system/slow_mo.gd`
- Test: `tests/system_tests.gd`

**Interfaces:**
- Produces:
  - `TipDirector`:
    - `func show_tip(id: String, text: String, slow := false) -> bool` (false if already seen);
    - `func done(id: String) -> void`;
    - `func replay_all() -> void`;
    - it is registered with `SystemWindows` at priority 3, non-interactive.
  - `SlowMo`:
    - `func begin() -> void`, `func end() -> void`, `func tick(real_delta: float) -> void`;
    - `var scale: float`.

- [ ] Failing tests:
  - in the hub, XR, the right stick moves you and the left stick snap-turns 30°; swapped settings swap them;
  - teleport moves the rig to the aimed floor point;
  - `show_tip` returns false the second time;
  - slow motion eases to 0.25, holds, then returns to 1.0 after `done()` or 4 s real time;
  - tracking lost or pause during slow motion forces 1.0 (Review Focus 2);
  - a "Tips" button in the pause menu replays all tips.
- [ ] Implement it. Run all suites and the playtest. Commit "Rework: stick movement everywhere, tips, first-time slow motion".

### Task 4: BodyActions (kneel, bow, praise, still) with calibration and Buttons

**Files:**
- Create: `scripts/models/body_actions.gd`
- Test: `tests/system_tests.gd`

**Interfaces:**
- Produces:
  - `class_name BodyActions extends RefCounted`:
    - `func calibrate(head_height: float) -> bool` (false if below 1.2 m);
    - `func update(delta: float, head: Transform3D, left: Vector3, right: Vector3, buttons: Dictionary, mode: String) -> void`;
    - `func is_held(action: String) -> bool` (`"kneel"`, `"bow"`, `"praise"`, `"still"`).
  - It is pure, with no scene access.

- [ ] Failing tests for every threshold in the constraints, for both modes, and the seated-calibration case (Review Focus 1).
- [ ] Implement it, run the system tests, and commit "Rework: body actions with calibration and Buttons mode".

### Task 5: The double dungeon (temple room, laws, finale)

**Files:**
- Modify: `scripts/world_builder.gd` (adds `build_temple()`), `scripts/main.gd` (adds the `temple` room)
- Create: `scripts/system/temple_director.gd`
- Test: `tests/system_tests.gd`

**Interfaces:**
- Consumes: `BodyActions`, `TipDirector`, `SlowMo`, `SystemStyle`, combat (`test_enemy.gd` figures reused as statues, the dagger from `player_rig`).
- Produces:
  - `TempleDirector`:
    - `signal finished`;
    - `var phase: String` (`"laws"`, `"finale"`, `"notified"`);
    - `var law: int` (1–3);
    - `func advance(delta: float) -> void`.

- [ ] **Room.**
  - A dim stone temple using the existing CC0 textures in `assets/textures/` (`rock_wall_08`, `stone_tiles_02`, `medieval_blocks_03`).
  - A colossal seated statue on a throne, with red eye lights; a ring of six stone figures; the tablet as a Label3D with the exact law text; a sealed entrance.
  - Realistic lighting: one key light, fog and a reflection probe.
  - All within 72 FPS: keep omni lights ≤ 8 per mesh.
- [ ] Failing tests:
  - laws I → II → III advance only on the right held action;
  - moving during the eye glow triggers a lurch (law ≥ 2) without damage;
  - the finale starts after law III, and player HP never drops below 1 over 60 s of attacks;
  - the dagger pickup tip and the dodge tip each fire once, with slow motion;
  - at 60 s the notification shows, and DECLINE re-blinks the refusal line then the offer;
  - pause freezes the laws and the timer (Review Focus 3).
- [ ] Implement it, capture the temple windowed, then run all suites and the playtest. Commit "Rework: the double dungeon".

### Task 6: OpeningDirector, wake in the room, first Daily Quest

**Files:**
- Create: `scripts/system/opening_director.gd`, `scripts/system/title_card.gd`
- Modify: `scripts/main.gd` (replaces `title`), `scripts/system/daily_quest_director.gd` (offer timing)
- Remove: `scripts/system/title_director.gd`, `scripts/system/title_window.gd`, once fully replaced, with tests moved
- Test: `tests/system_tests.gd`

**Interfaces:**
- Produces:
  - `OpeningDirector` (registered with `SystemWindows` at priority 40):
    - `var state: String` (`"title"`, `"temple"`, `"white"`, `"wake"`, `"done"`);
    - `func skip() -> void`;
    - `func active() -> bool`;
    - `func scripted_run() -> bool` (keeps the playtest skip).

- [ ] Failing tests:
  - startup is `"title"` with Rocky's welcome state hidden;
  - any button → temple;
  - `finished` → white (1.2 s) → wake: the AR hub at full brightness, the Status window blinks in, and when it closes the Daily Quest offer opens;
  - SKIP OPENING goes straight to the wake with level 1 and the Daily Quest available (Review Focus 4);
  - with passthrough unsupported, the wake uses the virtual stand-in at full brightness (Review Focus 5);
  - Rocky's `test_scene_flow` path (`set_menu("")` at startup) still dismisses cleanly.
- [ ] Implement it. Run all suites and the windowed playtest, export Web and Quest Debug, and update README and docs/how-to-run.md. Commit "Rework: the opening end to end".
