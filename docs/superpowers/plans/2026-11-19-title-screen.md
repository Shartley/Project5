# Title Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The game opens in a dark hub with a floating System title window; START folds it, the lights fade up ("wake"), and the Daily Quest offer unfolds.

**Architecture:**
- `TitleWindow` is a new `SystemWindow` subclass.
- `TitleDirector` (a Node in `main.gd`, like `DailyQuestDirector`) runs the show → fold → wake sequence.
- At startup Rocky's welcome menu state stays open but hidden, so his tests and the Daily Quest wake hook keep working. START closes it.
- The desktop/XR pointer code moves out of `DailyQuestDirector` into a shared `WindowPointer`, so both windows use it.

**Tech Stack:** Godot 4.7.2 GDScript, Compatibility renderer. Tests are headless `SceneTree` scripts.

**Spec:** `docs/superpowers/specs/2026-11-19-title-screen-design.md`

## Global Constraints

- Copy (exact):
  - header `SYSTEM` (passed to `SystemStyle.header`, which prepends `◆ `);
  - title band `AWAKENING`;
  - line `The System is waiting.`;
  - button `START`.
- Controls hint (exact). Use `·` separators; each line is one Label.
  - Computer:
    - `WASD move · mouse look · Shift sprint`
    - `E interact · Tab status · Esc pause`
    - `Left click attack · Right click block · Space dash`
    - `Click START or press E / Enter`
  - VR:
    - `Left stick move · right stick turn`
    - `X status · Menu pause · A interact`
    - `Swing the dagger to attack · grip to block`
    - `Point and pull the trigger, touch it, or press A`
- Look A styling via `SystemStyle` only. Same `SystemWindow.SIZE` and `PIXELS`. Every label stays on one line (`AUTOWRAP_OFF`) and fits, as in the Daily Quest fit tests.
- **Placement:** straight ahead (no offset), `follow_distance = Follow.distance_for(game.xr_enabled)` (1.2 m XR, 0.8 m desktop), with the usual lazy follow. In XR the window opens only once `game.player.valid_tracking` is true.
- **Sequence:** START → `window.close()` (0.4 s) → wake fade over `WAKE_TIME := 1.5` s with smoothstep easing → `game.set_menu("")`. That last call fires the existing `daily_quest.on_menus_closed("hub")`, which opens the offer.
- **During the title and the wake (`title.active()` true):**
  - Rocky's flat UI (`game.ui.visible = false`) and the XR flat panel (`game.xr_panel.visible = false`) are hidden, and `update_xr_ui()` is skipped.
  - Esc, Tab, F1, `on_browser_pause`, XR `session_visible` and the tracking-lost pause do nothing.
- **Desktop START:** left click on the button, E (`interact`) or Enter (`ui_accept`). **XR START:** ray + trigger > 0.6, poke, or A (`interact` intent). Only the first press starts the wake.
- If anything else calls `game.set_menu(id)` while the title is active, the title is dismissed at once: window closed, wake = 1, UI visible. Rocky's `test_scene_flow` calls `set_menu("")` straight after startup.
- F1 `reset` ends with the title shown again: dark hub, Rocky's welcome state open but hidden.
- Do not edit `tests/run_tests.gd` (must stay 172/0) or `tests/visual_playtest.gd`. `tests/combat_tests.gd` stays 53/0, and `tests/system_tests.gd` stays 0 failures.
- `visual_playtest.gd` must run to completion with no script error. It currently has 3 pre-existing failures:
  - "Welcome button closes menu"
  - "W moves forward with collisions"
  - "Click plus spends a point"
- No Co-Authored-By or "Generated with" lines in commits.
- After adding a `class_name` script, run once: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import`.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **XR startup before tracking is valid.** The window must not appear at the world origin; it opens in front of the head once tracking is valid. (Task 2 test: tracking invalid, then valid.)
2. **Outside `set_menu("")` while the title shows** (Rocky's own startup test). The title must be gone, the lights at full, the UI visible, and the Daily Quest offer open. (Task 2 test.)
3. **Blocked menu inputs.** Esc, Tab, browser pause and `session_visible` during the title or wake open nothing, and work again after the wake. (Task 2 tests.)
4. **Double press.** E then a click, or A then trigger, gives one wake and one `set_menu("")`. (Task 2 test.)
5. **Reset mid-game.** It returns to the dark title, and START wakes the Daily Quest again. (Task 2 test.)

---

### Task 1: Shared pointer input and the title window

**Files:**
- Create: `scripts/system/window_pointer.gd`, `scripts/system/title_window.gd`
- Modify: `scripts/system/daily_quest_director.gd` (delegate its pointer code), `tests/system_tests.gd`

**Interfaces:**
- Produces:
  - `class_name WindowPointer extends Node`:
    - `func desktop_click(window: SystemWindow, cam: Camera3D, screen_pos: Vector2, pressed: bool) -> void`
    - `func update_xr(window: SystemWindow, player: Node, active: bool) -> void` (ray + trigger, poke, the gold pointer cube, release on miss; the logic of today's `DailyQuestDirector.update_xr`)
    - `func hide() -> void`
  - `class_name TitleWindow extends SystemWindow`:
    - `signal start_pressed`
    - `func show_title(xr: bool) -> void` (builds the content; the hint lines depend on `xr`)
    - `const HINT_DESKTOP: Array[String]`, `const HINT_XR: Array[String]`
- `DailyQuestDirector.handle_desktop_click` and `update_xr` keep their signatures and behaviour.

- [ ] **Step 1: Write failing tests** in `tests/system_tests.gd`:
  - `TitleWindow.show_title(false)` shows the exact header/title/line/button texts and the four desktop hint lines; `show_title(true)` shows the four VR lines.
  - Every label fits on one line inside the content area (same method as the Daily Quest fit tests).
  - `push_pointer` on the START button's centre (press, then release) emits `start_pressed` once.
- [ ] **Step 2: Run** `system_tests.gd`. Expected: the new checks fail (TitleWindow missing).
- [ ] **Step 3: Implement** `WindowPointer` (moved from the director, not copied; the director keeps one instance) and `TitleWindow`. Run `--import`.
- [ ] **Step 4: Run** `system_tests.gd`, `run_tests.gd` and `combat_tests.gd`. Expected: 0 failures, 172 and 53.
- [ ] **Step 5: Commit** "Title window and shared System window pointer".

### Task 2: Title director, wake and hooks

**Files:**
- Create: `scripts/system/title_director.gd`
- Modify: `scripts/main.gd`, `tests/system_tests.gd`

**Interfaces:**
- Consumes: `TitleWindow`, `WindowPointer` (Task 1).
- Produces:
  - `class_name TitleDirector extends Node`:
    - `var game: Node`, `var window: TitleWindow`
    - `const WAKE_TIME := 1.5`, `const DARK := 0.08` (the wake scale at full dark; the builder may tune it in Task 3)
    - `func show_title() -> void` (UI hidden, wake = 0, window opens now on desktop, or once tracking is valid in XR)
    - `func start() -> void` (first call only: fold, then wake)
    - `func active() -> bool` (showing or waking)
    - `func dismiss_now() -> void`
    - `func advance(delta: float) -> void` (drives the sequence; `_process` calls it)
    - `func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool`
    - `func update_xr(delta: float) -> void`
  - In `main.gd`: `func set_wake(amount: float) -> void`. It scales the current room mood's light energies (environment ambient, background/sky, fog, the room's lights) by `lerp(TitleDirector.DARK, 1.0, amount)`. At 1.0 it is exactly today's look.

- [ ] **Step 1: Write failing tests** (use `advance`; the scene setup follows the existing director tests):
  - Startup: `title.active()`, `game.room == "hub"`, `game.menu_open`, `not game.ui.visible`, wake 0. The window is open on desktop.
  - `start()` then `advance` past 0.4 + 1.5 s: menu closed, `ui.visible`, wake 1, `daily_quest.window` opening or open with buttons.
  - `start()` twice, or E then a click: `set_menu("")` happens once (count calls via `game.menu_open` transitions or a counter on the director).
  - While active, simulate Esc, Tab, `on_browser_pause()`, and the tracking-lost path. None of them change `game.ui.page` or show the XR panel. After the wake, Esc opens pause.
  - `game.set_menu("")` while active: dismissed at once, wake 1, UI visible, Daily Quest offer opening.
  - XR (simulated rig, as in the existing XR tests): with tracking invalid the window stays closed; once valid it opens in front of the head. The A intent starts the wake.
  - `debug_command("reset")` mid-game: `title.active()` again with wake 0; START wakes the Daily Quest again.
- [ ] **Step 2: Run** `system_tests.gd`. Expected: the new checks fail.
- [ ] **Step 3: Implement** `TitleDirector`, `set_wake` and the `main.gd` hooks:
  - create it after `daily_quest` and call `show_title()`;
  - route `_unhandled_input`, `handle_intent("interact")`, `on_browser_pause`, the `session_visible` lambda and the tracking-lost pause through `title.active()`;
  - skip `update_xr_ui()` while active;
  - call `title.dismiss_now()` from `set_menu` when it is called by anything other than the title;
  - `reset` ends with `title.show_title()`.
  - Extend Rocky's code; don't rewrite it.
- [ ] **Step 4: Run** all three suites. Expected: system 0 failures, Rocky 172/0, combat 53/0.
- [ ] **Step 5: Commit** "Title director: dark start, START wakes the hub, then the Daily Quest".

### Task 3: Visual check, builds, docs

**Files:**
- Modify: `README.md`, `docs/how-to-run.md` (one line each: the game opens on the title; press START), and style constants in `title_window.gd` or `title_director.gd` only if the captures need it.
- Scratch, not committed: `res://.godot/title_check.gd` and its captures.

- [ ] **Step 1: Capture** in a window:
  - the title at 1600x900 and at 1280x720;
  - mid-wake (wake about 0.5);
  - after the wake, with the Daily Quest offer.
  Check against `docs/superpowers/specs/assets/system-window-look-a.png`: the text is readable, the room is barely visible in the dark, and the wake looks smooth. Tune `DARK` only if needed.
- [ ] **Step 2: Run** all three suites, and `visual_playtest.gd` windowed. Expected: no script error, at most the 3 known failures.
- [ ] **Step 3: Export** Web and Quest Debug:
  - `--export-debug Web exports/web/index.html`
  - `--export-debug "Quest Debug" exports/awakening-quest.apk`
  Expected: both finish with no new errors.
- [ ] **Step 4: Commit** "Title screen: docs and build check".
