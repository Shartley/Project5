# Status Window Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** X / Tab (and Rocky's "Status & potions" button) unfold a floating System Status window showing live stats, where you spend points and use potions. X, Tab, Esc or CLOSE fold it away.

**Architecture:**
- `StatusWindow` (a `SystemWindow` subclass, made taller through per-instance size) renders `PlayerStats` live.
- `StatusDirector` (a Node in `main.gd`) shows it whenever Rocky's menu page is `"stats"`. It hides his flat UI and XR panel while it shows, and routes desktop clicks and XR ray/poke through `WindowPointer`.

**Spec:** `docs/superpowers/specs/2026-11-19-status-window-design.md`

## Global Constraints

- **Copy (exact):**
  - header `STATUS` (through `SystemStyle.header`);
  - band `LV %02d · RANK %s`;
  - XP line `XP %d / %d`, or `XP MAX` at level 50;
  - bar labels `HP`, `MP`, `FATIGUE` with values `%d/%d` (ceil current, int max);
  - stat rows `<Name> <value>`, with Rocky's descriptions from `system_ui.gd` (`"+2% damage"`, `"+10 HP, 0.5% mitigation"`, `"Faster dash & Fatigue recovery"`, `"+4 ms parry, +1% critical"`, `"+2 MP, stronger shadows"`);
  - button `+`;
  - gold `%d POINTS AVAILABLE` (hidden at 0);
  - potion buttons `Health ×%d`, `Mana ×%d`, `Tonic ×%d`;
  - footer button `CLOSE`.
- **Colours:** HP bar `#E5383B`, MP `SystemStyle.BLUE`, fatigue `SystemStyle.GOLD`. Look A only. Every label stays on one line and fits.
- **Size:** add `var size_m := SIZE` and `var pixels := PIXELS` to `SystemWindow`, used everywhere `SIZE` and `PIXELS` are used today (mesh, viewport, `ray_hit`, `poke_hit`, the pointer pixel maths in `WindowPointer`). Existing windows keep the defaults. `StatusWindow` uses `Vector2(0.62, 0.78)` and `Vector2i(744, 936)`.
- **Live:** the window refreshes on `PlayerStats.changed`. `+` calls `PlayerStats.spend_point(stat)` and shows only when `points > 0`. Potion buttons call `game.handle_ui("potion", kind)` and are dimmed (disabled) at 0.
- **The director:**
  - On `set_menu("stats")` it opens the window straight ahead (`follow_distance = Follow.distance_for(game.xr_enabled)`), hides `game.ui` and `game.xr_panel`, and skips `update_xr_ui` while it shows.
  - On any `set_menu` away from `"stats"` it closes the window and restores `ui.visible`.
  - CLOSE calls `game.set_menu("")`.
  - The existing Tab/X toggles and Esc keep working through Rocky's code.
  - It is off (Rocky's flat page shows) when the command line runs `visual_playtest.gd`; reuse the title's existing check, factored into one helper.
- **Input:**
  - Desktop: left click goes to the window while it shows. The mouse is already visible, because `menu_open` is true.
  - XR: `WindowPointer.update_xr(window, game.player, true)` while open.
- Do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed). `combat_tests` stays 53/0, and `system_tests` 0 failures. No attribution lines. Run `--import` after a new `class_name`.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **Status opened during the title.** Blocked, as today: Tab is swallowed while the title is active. (Task 2 test.)
2. **Spending the last point.** The `+` buttons disappear and the points line hides, without rebuilding the window or losing the pointer. (Task 1 test.)
3. **Status open, then a room change, death or reset.** The window closes and the UI is restored. (Task 2 test.)
4. **Daily Quest window open (offer or progress) when Status opens.** Both stay sane: the Status input wins while it shows, and the Daily Quest resumes after. (Task 2 test.)
5. **The taller window fits on screen at 1280x720 on desktop at 0.8 m.** (Task 3 capture; adjust the distance for this window only if needed.)

---

### Task 1: Per-instance window size and StatusWindow

**Files:** modify `scripts/system/system_window.gd`, `scripts/system/window_pointer.gd`; create `scripts/system/status_window.gd`; tests in `tests/system_tests.gd`.

**Interfaces:**
- `class_name StatusWindow extends SystemWindow`:
  - `signal close_pressed`
  - `func show_status() -> void` (builds once and connects to `PlayerStats.changed`)
  - `func refresh() -> void`
  - `var game: Node` (for potion actions)

- [ ] Failing tests:
  - texts and values match `PlayerStats`;
  - after `grant_points(2)`: `+` visible and the points line shows "2 POINTS AVAILABLE"; pressing `+` on Strength through `push_pointer` raises Strength by one;
  - after the last point the `+` buttons are hidden;
  - potion buttons are disabled at 0;
  - CLOSE emits `close_pressed`;
  - all labels fit;
  - existing windows still use 0.62 × 0.5, and the ray/poke pixel maths uses the instance size.
- [ ] Implement it, then run all three suites. Commit "Status window and per-instance System window size".

### Task 2: StatusDirector and hooks

**Files:** create `scripts/system/status_director.gd`; modify `scripts/main.gd`, `scripts/system/title_director.gd` (shared playtest helper); tests.

**Interfaces:**
- `class_name StatusDirector extends Node`:
  - `var game`, `var window: StatusWindow`
  - `func on_menu_changed(id: String) -> void`
  - `func showing() -> bool`
  - `func handle_desktop_click(pos: Vector2, pressed: bool) -> bool`
  - `func update_xr(delta: float) -> void`

- [ ] Failing tests:
  - Tab after the wake: `ui.page == "stats"`, `status.showing()`, `not ui.visible`;
  - Tab again: closed and `ui.visible`;
  - Esc closes it;
  - CLOSE closes it;
  - the `handle_ui("stats")` button path opens it;
  - Tab during the title does nothing;
  - room change, `debug_command("reset")` or death while it is open: closed and the UI restored;
  - Daily Quest offer showing, then Tab: Status shows, and the offer is still there after closing;
  - XR (simulated rig): the X intent opens it, the xr_panel stays hidden, and ray + trigger on `+` spends a point;
  - with the playtest flag, Rocky's flat page shows.
- [ ] Implement it, then run all three suites and `visual_playtest.gd` windowed (9/0). Commit "Status director: X / Tab open the floating Status window".

### Task 3: Captures, builds, docs

- [ ] Capture the Status window at 1600x900 and 1280x720, plus one with points available. Check that it fits on screen and is readable against look A; tune this window's distance only if needed.
- [ ] Export Web and Quest Debug (Gradle; passthrough still in the manifest). Run all suites and `visual_playtest`.
- [ ] Docs: one line each in README.md and docs/how-to-run.md (X / Tab open the Status window). Commit "Status window: docs and build check".
