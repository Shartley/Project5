# System Window + Daily Quest Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A reusable world-space System window (look A, Quest-style lazy follow) and the Daily Quest window built on it, wired into Rocky's hub and workout.

**Architecture:** Pure follow math in `follow.gd`; a `SystemWindow` Node3D that draws a Control layout from its own SubViewport onto a quad with an unfold shader; a `DailyQuestWindow` content builder; a `DailyQuestDirector` that owns the window and is called from a few small hooks in Rocky's `main.gd`. Nothing joins Rocky's menu state (`set_menu`/`menu_open`).

**Tech Stack:** Godot 4.7.2 GDScript, Compatibility renderer, OpenXR (Quest), headless SceneTree test scripts.

**Spec:** `docs/superpowers/specs/2026-11-18-system-window-daily-quest-design.md` (look: `docs/superpowers/specs/assets/system-window-look-a.png`)

## Global Constraints

- Colours: System Navy `#0B1A2E` (glass, alpha ≈ 0.86), System Blue `#3FB8FF` (frame/glow), Reward Gold `#FFC94A`, Warning Red `#E5383B` always with the `⚠` icon, text `#DADADA`/white. No gradients except the glass fade.
- Window ≈ 0.62 m × 0.5 m, 1.2 m in front at eye height, yaw-only facing, never rolls.
- Follow: out of view > 35° for 0.6 s, or > 2.5 m away horizontally → glide back over 0.5 s (ease in/out), same distance.
- Unfold ≈ 0.9 s (line → full width → full height, then contents fade in), close ≈ 0.4 s reverse; chime on open.
- Copy (exact): header `◆ QUEST INFO`; title `DAILY QUEST · BODY TRAINING`; rows `Squats` 5, `Punches` 10, `Squats` 5, `Punches` 10; reward `REWARD · +3 stat points · full HP · gates open`; warning `Leave it unfinished and the Penalty Zone opens`; buttons `ACCEPT`, `LATER`; complete title `QUEST COMPLETE`.
- During the workout the window offsets up 25°, left 20°; complete state shows 3 s then closes.
- Do not edit Rocky's `tests/run_tests.gd` (172 checks) or `tests/visual_playtest.gd`; both must keep passing, as must `tests/combat_tests.gd` (53).
- No external assets; the chime is synthesised in `scripts/system_audio.gd`.
- No Claude attribution lines in commits.
- After adding a script with a new `class_name`, run `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import` once so the class cache knows it.
- Run Godot with: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`

## Review Focus

1. Opening while the player looks at the floor or ceiling → window still at eye height, level (Task 1 test `placement_ignores_pitch`).
2. Reopening during the close animation (LATER then "Daily Quest" quickly) → ends fully open, not stuck (Task 2 test `reopen_while_closing`).
3. Abandoning the workout into the Penalty Zone, or changing room, with the window up → window closes and does not follow into other rooms (Task 4 tests `abandon_closes_window`, `room_change_closes_window`).
4. Desktop left click on the window → presses the button and does **not** start a dagger swing (Task 4 test `click_does_not_attack`).
5. "Reset entire session" after finishing → window wakes again on the next menu close (Task 4 test `reset_wakes_again`).

---

### Task 1: Follow math + test runner

**Files:**
- Create: `scripts/system/follow.gd`
- Create: `tests/system_tests.gd` (runner in the same style as `tests/combat_tests.gd`: `extends SceneTree`, `check(cond, label)`, prints `SYSTEM TESTS: N checks, M failures`, `quit(1)` on failure)
- Modify: `.github/workflows/pages.yml` (after the COMBAT TESTS lines, run `tests/system_tests.gd` the same way and grep `SYSTEM TESTS: [0-9]+ checks, 0 failures`)

**Interfaces — Produces** (`follow.gd`, `class_name Follow extends RefCounted`, all static):
- consts `DISTANCE := 1.2`, `VIEW_LIMIT_DEG := 35.0`, `FOLLOW_DELAY := 0.6`, `GLIDE_TIME := 0.5`, `WALK_AWAY := 2.5`
- `placement(head: Transform3D, distance := DISTANCE, up_deg := 0.0, left_deg := 0.0) -> Transform3D`: origin = head origin + flattened head forward rotated by yaw `left_deg` (positive = left), raised by `distance * tan(up_deg)`; basis faces the head about the vertical axis only (the quad's +Z points back at the head), no pitch/roll.
- `out_of_view(head: Transform3D, point: Vector3, limit_deg := VIEW_LIMIT_DEG) -> bool`: angle between head forward (-Z, full 3D) and `point - head.origin` > limit.
- `too_far(head: Transform3D, point: Vector3, limit := WALK_AWAY) -> bool`: horizontal distance > limit.
- `glide(from: Transform3D, to: Transform3D, t: float) -> Transform3D`: smoothstep(t) lerp of origin, slerp of basis quaternion; t clamped 0..1.

- [ ] **Step 1: Write failing tests in `tests/system_tests.gd`** (`test_follow()`):
  - `placement(Transform3D.IDENTITY.translated(Vector3(0,1.6,0)))` origin ≈ `(0,1.6,-1.2)`, basis.z ≈ `(0,0,1)`.
  - `placement_ignores_pitch`: head at (0,1.6,0) pitched −60° about X → origin ≈ `(0,1.6,-1.2)`, basis.y ≈ UP.
  - head yawed 90° left (`rotated(Vector3.UP, PI/2)`) → origin ≈ `(-1.2,1.6,0)`.
  - `placement(head, 1.2, 25, 20)` origin.y ≈ `1.6 + 1.2*tan(25°)`, origin.x < 0.
  - `out_of_view(head, (0,1.6,-1.2))` false; point at 40° to the side true; at 30° false.
  - `too_far(head, (0,1.6,-2.4))` false; `(0,1.6,-2.8)` true.
  - `glide(a, b, 0)` == a, `glide(a, b, 1)` == b, `glide(a, b, 0.5)` origin == midpoint.
- [ ] **Step 2: Run** the runner → FAIL (missing script).
- [ ] **Step 3: Implement `follow.gd`** per the interface.
- [ ] **Step 4: Run** → `SYSTEM TESTS: … 0 failures`.
- [ ] **Step 5: Commit** `git add scripts/system/follow.gd tests/system_tests.gd .github/workflows/pages.yml && git commit -m "System window: follow math and test runner"`

---

### Task 2: SystemWindow (look A, unfold, follow, pointer input)

**Files:**
- Create: `scripts/system/system_style.gd` (`class_name SystemStyle extends RefCounted`; static builders for look A, matching the picture: `panel_style() -> StyleBoxFlat` (navy glass, 1 px blue border, blue glow shadow ≈ 18 px), `add_corner_brackets(panel: Control)` (top-left and bottom-right, 2 px blue, 16 px), `header(parent, text) -> Label` (blue, letter-spaced, diamond), `title_band(parent, text) -> Label` (white, centred, faint blue lines above and below), `row(parent, label, value) -> Array[Label]`, `reward(parent, text) -> Label`, `warning(parent, text) -> Label` (red with `⚠`), `button(parent, text, primary: bool) -> Button` (outlined; primary has the blue fill at 16%)).
- Create: `scripts/system/unfold.gdshader` (spatial, unshaded, transparent, cull_disabled; `uniform sampler2D content`, `uniform float progress` 0..1; reveal `abs(UV.x-0.5)*2 <= clamp(progress/0.45,0,1)` and `abs(UV.y-0.5)*2 <= max(0.006, clamp((progress-0.45)/0.55,0,1))`, discard outside; the edge of the visible area glows System Blue).
- Create: `scripts/system/system_window.gd`

**Interfaces — Produces** (`class_name SystemWindow extends Node3D`):
- consts `SIZE := Vector2(0.62, 0.5)`, `PIXELS := Vector2i(744, 600)`, `OPEN_TIME := 0.9`, `CLOSE_TIME := 0.4`
- `signal opened`, `signal closed`
- `var state: String` (`"closed" | "opening" | "open" | "closing"`), `var progress: float`, `var content: Control` (root inside the SubViewport, styled by `system_style.panel_style()`; callers add children), `var auto_tick := true`, `var follow_up_deg := 0.0`, `var follow_left_deg := 0.0`
- `open(head: Transform3D) -> void`: place via `Follow.placement(head, Follow.DISTANCE, follow_up_deg, follow_left_deg)` when currently closed; state → opening; emits `opened` when progress reaches 1.
- `close() -> void`: state → closing; emits `closed` and hides at 0.
- `tick(delta: float, head: Transform3D) -> void`: advances progress, runs the follow timer (`Follow.out_of_view`/`too_far` → after `FOLLOW_DELAY` start a glide of `GLIDE_TIME` to `Follow.placement(...)`); `_process` calls it with the current camera's global transform when `auto_tick`.
- `ray_hit(origin: Vector3, direction: Vector3) -> Variant`: local hit point on the quad (Vector2 in viewport pixels) or `null`.
- `push_pointer(pixel: Vector2, pressed: bool) -> void`: sends motion + left-button events into the SubViewport.
- `poke_hit(point: Vector3) -> Variant`: pixel if `point` is within 2.5 cm of the quad face and inside it, else `null`.

- [ ] **Step 1: Write failing tests** (`test_window()`, `auto_tick = false`, drive with `tick`):
  - after `open(head)` + `tick(0.9, head)` → `state == "open"`, `opened` emitted once.
  - `close()` + `tick(0.4, head)` → `state == "closed"`, not visible, `closed` emitted.
  - `reopen_while_closing`: open → tick 0.9 → close → tick 0.2 → open → tick 0.9 → `state == "open"`.
  - follow: open in front, turn head 90°, `tick(0.5)` → window not moved; `tick(0.2)` then `tick(0.5)` → window origin ≈ `Follow.placement(turned_head).origin`.
  - looking 30° away for 2 s → no move.
  - `ray_hit(head origin, -Z)` → ≈ `Vector2(372, 300)`; a ray aimed 1 m to the side → `null`.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** the three files (material: `ShaderMaterial` with `unfold.gdshader`, `content` = SubViewport texture, `transparent_bg = true`, `UPDATE_ALWAYS` while visible).
- [ ] **Step 4: Run** `system_tests.gd`, `run_tests.gd` (172) and `combat_tests.gd` (53) → all 0 failures.
- [ ] **Step 5: Commit** `"System window: look A, unfold, lazy follow, pointer input"`.

---

### Task 3: Daily Quest content

**Files:**
- Create: `scripts/system/daily_quest_window.gd`

**Interfaces — Produces** (`class_name DailyQuestWindow extends SystemWindow`):
- const `ROWS := [["Squats", 5], ["Punches", 10], ["Squats", 5], ["Punches", 10]]`
- `static func row_counts(reps: int) -> Array[int]`: per-row completed counts from Rocky's total reps (rows fill in order; `Workout.action()` order is squat ×5, punch ×10, squat ×5, punch ×10).
- `signal accepted`, `signal later`
- `show_offer() -> void`: header, title, the four rows at 0, reward, warning, `ACCEPT` (primary) and `LATER` buttons (exact copy from Global Constraints).
- `show_progress(reps: int) -> void`: no buttons; finished rows' values System Blue; the current row highlighted (blue 12% background); values `n / total`.
- `show_complete() -> void`: title `QUEST COMPLETE`, the reward line, no buttons.
- `has_buttons() -> bool`

- [ ] **Step 1: Write failing tests** (`test_daily_content()`): `row_counts(0) == [0,0,0,0]`, `row_counts(3) == [3,0,0,0]`, `row_counts(12) == [5,7,0,0]`, `row_counts(30) == [5,10,5,10]`; after `show_offer()` the content contains Labels with text `DAILY QUEST · BODY TRAINING` and `Leave it unfinished and the Penalty Zone opens`, and `has_buttons()`; pressing the ACCEPT button (`button.pressed.emit()`) emits `accepted`; after `show_progress(7)` `has_buttons()` is false and a label reads `2 / 10`.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** all three suites → 0 failures.
- [ ] **Step 5: Commit** `"Daily Quest window content"`.

---

### Task 4: Director + hooks into Rocky's game

**Files:**
- Create: `scripts/system/daily_quest_director.gd`
- Modify: `scripts/main.gd` (small hooks only), `scripts/system_ui.gd` (pause/welcome button), `scripts/system_audio.gd` (chime)

**Interfaces:**
- Consumes: `DailyQuestWindow` (Task 3), `Follow` (Task 1); Rocky's `Progress.workout_state`, `workout.reps`, `start_workout()`, `finish_workout()`, `player.camera`, `player.right_aim`, `player.right`, `player.xr_float("trigger_value", false)`, `audio.play_cue(id, position)`.
- Produces (`class_name DailyQuestDirector extends Node`, created in `main._ready` as `daily_quest`):
  - `var woken := false`, `var window: DailyQuestWindow`
  - `on_menus_closed(room: String) -> void`: if not `woken`, `room == "hub"`, `Progress.workout_state == "available"` → `woken = true`, open the offer.
  - `open_offer() -> void` (also used by the pause button), `accept() -> void` (closes the offer and calls `game.start_workout()`), `later() -> void`
  - `on_workout_started() -> void` (offset up 25°/left 20°, `show_progress(0)`, open if closed), `on_rep(reps: int) -> void`, `on_workout_finished() -> void` (`show_complete()`, close after 3.0 s), `close_now() -> void`, `reset() -> void` (`woken = false`, close)
  - `showing_buttons() -> bool`
  - `handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool` (raycast from `player.camera` into `window.ray_hit`; true = consumed)
  - `update_xr(delta: float) -> void` (aim ray + trigger, or poke at `player.right` −0.08 m, → `window.push_pointer`; small gold pointer dot like Rocky's)

**Hooks in `main.gd`** (each a line or two, no refactors):
- `_ready`: create the director after `ui`/`audio`; `workout.rep_completed` → `daily_quest.on_rep`.
- `set_menu(id)`: at the end, if `id.is_empty()` → `daily_quest.on_menus_closed(room)`.
- `start_workout()`: after `workout.start()` → `daily_quest.on_workout_started()`.
- `finish_workout()` → `daily_quest.on_workout_finished()`; abandon/`start_penalty()` and `change_room()` → `daily_quest.close_now()` (call `close_now()` before the room is rebuilt, then let `set_menu("")` decide whether to reopen).
- `debug_command("reset")` → `daily_quest.reset()`.
- `_unhandled_input`: first, if `daily_quest.showing_buttons()` and not `menu_open`: a left mouse button event goes to `handle_desktop_click` and is marked handled if consumed (no attack); `pause_game` → `later()`; `interact` → `accept()`.
- `handle_intent("interact")` (Quest A arrives here through `player.intent`): if `daily_quest.showing_buttons()` → `accept()` and return.
- desktop: while `showing_buttons()` the mouse is `MOUSE_MODE_VISIBLE`; recapture when buttons go away and no menu is open.
- `_physics_process`: when `xr_enabled` and not `menu_open` → `daily_quest.update_xr(delta)`.
- `handle_ui("daily_quest")` → `set_menu("")` then `daily_quest.open_offer()`.

**`system_ui.gd`:** in the `"welcome", "pause"` page, in the hub, when `Progress.workout_state == "available"`, add `button(body, "Daily Quest", func(): action.emit("daily_quest", null))`.
**`system_audio.gd`:** add cue `"system_chime"`: two bell tones (1046.5 Hz then 1568 Hz starting 0.09 s later, exponential decay, about 0.7 s total), same 16-bit 22 050 Hz format as the other cues; `SystemWindow` plays it on `open()` through a `chime: Callable` set by the director.

- [ ] **Step 1: Write failing scene tests** (`test_director()`, load `res://scenes/main.tscn` like `combat_tests.gd` `test_scene`, `set_physics_process(false)`):
  - after `set_menu("")` from the welcome → `daily_quest.window.state` is opening/open with buttons.
  - `accept()` → `Progress.workout_state == "active"`, the window shows progress (no buttons).
  - submit 12 reps via `game.workout.submit(game.workout.action(), true)` → `row_counts` shown `[5,7,0,0]`.
  - finish all 30 → `show_complete()`, then after `daily_quest` advances 3.0 s the window is closing or closed.
  - `abandon_closes_window`: new session, accept, `game.handle_ui("abandon", null)` → window closed, room `penalty`.
  - `room_change_closes_window`: offer open → `game.change_room("training")` → window closed.
  - `click_does_not_attack`: offer open, `handle_desktop_click` at the ACCEPT button's screen position → returns true, `player.swing_time < 0` and `player.charge < 0`.
  - `reset_wakes_again`: after `debug_command("reset")` and `set_menu("")` → offer opens again.
  - LATER → window closed, `woken` true, the next `set_menu("")` does not reopen it; `handle_ui("daily_quest", null)` reopens it.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** the director, hooks, button and chime.
- [ ] **Step 4: Run** `system_tests.gd`, `run_tests.gd` (172) and `combat_tests.gd` (53) → all 0 failures.
- [ ] **Step 5: Commit** `"Daily Quest wakes you in the hub: director and hooks"`.

---

### Task 5: Visual check and builds

**Files:**
- Create: `.godot/system_check.gd` (scratch, ignored by git): load main, close the welcome, capture `res://.godot/system-offer.png` after 1.2 s, call `accept()`, submit 7 reps, capture `system-progress.png`, finish, capture `system-complete.png`.
- Modify: `README.md` (one line in the Quick test walkthrough: the Daily Quest window and the pause-menu button), `docs/how-to-run.md` (one line).

- [ ] **Step 1:** Run the check windowed: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --path . --xr-mode off --script res://.godot/system_check.gd`; compare the three PNGs with `docs/superpowers/specs/assets/system-window-look-a.png` (frame, brackets, header, title band, rows, gold reward, red warning with icon, outlined buttons). Fix styling until they match.
- [ ] **Step 2:** Export both builds: `--export-debug Web exports/web/index.html` and `--export-debug "Quest Debug" exports/awakening-quest.apk`; each must finish with no new errors (the existing "No project icon" message is expected).
- [ ] **Step 3:** Run all three suites once more → 0 failures.
- [ ] **Step 4: Commit** `"System window: docs and build check"` (README, docs; not the scratch script or exports).

The VR milestone (readability at 1.2 m, follow comfort, ray, trigger and poke, punch pads clear, 72 FPS) is Rickey's headset test after this task.
