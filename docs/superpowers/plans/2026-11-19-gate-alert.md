# Gate Alert Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The first time the portals open in a session, a System "A GATE HAS OPENED" alert unfolds in the hub once no other System window is up. OK or Esc dismisses it.

**Architecture:**
- `GateAlertWindow` (a `SystemWindow`) builds the alert content.
- `GateAlertDirector` (a Node in `main.gd`, following the Daily Quest director's patterns) watches `Progress.portals_open` (false → true), waits until the room is the hub and the title, Daily Quest window, Status and Rocky's menus are all clear, then opens the window.
- Input goes through `WindowPointer`. Desktop keys: E, Enter or a click for OK; Esc dismisses.

**Spec:** `docs/superpowers/specs/2026-11-19-gate-alert-design.md`

## Global Constraints

- **Copy (exact):**
  - header `ALERT` (through `SystemStyle.header`);
  - band `A GATE HAS OPENED`;
  - rows `Rank` `E`, `Gate` `Goblin Warren`, `Inside` `Goblins · Kobolds` (a label on the left, the value on the right, as in the Daily Quest rows);
  - warning `Clear the gate before it closes on you`, through `SystemStyle.warning` (the ⚠ icon, red);
  - button `OK`.
  - Default `SystemWindow` size. Every label stays on one line and fits.
- **Trigger:** `pending = true` when `Progress.portals_open` becomes true and the alert has not been shown this session. Reset clears `shown` and `pending`.
- **When it opens:** all of these must hold:
  - `room == "hub"`;
  - `not menu_open`;
  - `not title.active()`;
  - `not status.showing()`;
  - the Daily Quest window is `closed`.
  It is then placed straight ahead at `Follow.distance_for(xr)`; in XR, only once tracking is valid. It chimes on open.
- **The toast:** the "Portals unlocked. Walk into the portal to enter the Goblin Warren." notify at `main.gd:375` is skipped when the alert is pending or showing.
- **Input while the alert shows (not in a menu):**
  - Desktop: left click goes to the window; E (`interact`), or Enter (`ui_accept`, but not Space), presses OK; Esc dismisses without opening pause. The mouse is freed while it shows and recaptured after, like the Daily Quest offer, and `on_browser_pause` is ignored while it shows.
  - XR: ray + trigger or a poke, and the A intent, press OK.
- **Coexistence:** if the alert is showing and Rocky's menu opens (pause, or Status), the alert closes and stays pending, then re-opens later when the conditions hold again. Starting the workout, or a room change to training or the penalty zone, closes it in the same way. Entering the warren counts as having read the alert: it closes, is marked shown, and does not return in the hub.
- Do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed). `combat_tests` 53/0, `system_tests` 0 failures. No attribution lines. Run `--import` after a new `class_name`.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **Workout finishes → QUEST COMPLETE (3 s) → the alert.** It never overlaps the complete window. (Task 1 test.)
2. **Penalty ends in the Penalty Zone.** No alert there; the alert appears after returning to the hub. (Task 1 test.)
3. **Pause or Status opened while the alert shows.** It closes, then returns after the menu closes; the toast is never shown as well. (Task 1 test.)
4. **Esc on the alert.** It dismisses and does not open pause; the next Esc does open pause. (Task 1 test.)
5. **Reset after the alert was shown.** It shows again in the new session. (Task 1 test.)

---

### Task 1: Gate alert window, director and hooks

**Files:**
- Create: `scripts/system/gate_alert_window.gd`, `scripts/system/gate_alert_director.gd`
- Modify: `scripts/main.gd`, `tests/system_tests.gd`

**Interfaces:**
- `class_name GateAlertWindow extends SystemWindow`:
  - `signal ok_pressed`
  - `func show_alert() -> void`
- `class_name GateAlertDirector extends Node`:
  - `var game`, `var window`, `var pending := false`, `var shown := false`
  - `func showing() -> bool`
  - `func dismiss() -> void`
  - `func reset() -> void`
  - `func advance(delta: float) -> void`
  - `func handle_desktop_click(pos: Vector2, pressed: bool) -> bool`
  - `func update_xr(delta: float) -> void`

- [ ] Failing tests:
  - the content texts and fit;
  - OK through `push_pointer` emits `ok_pressed`;
  - the five Review Focus cases;
  - E, Enter and a click press OK, and Space does not;
  - the mouse is freed while the alert shows and recaptured after;
  - the toast is suppressed;
  - XR: the A intent presses OK, and ray + trigger press OK.
- [ ] Implement, then run all three suites and `visual_playtest` windowed. Commit "Gate alert: the System announces the gate when the portals open".

### Task 2: Captures, builds, docs

- [ ] Capture the alert at 1600x900 and 1280x720 after a completed Daily Quest; check them against look A.
- [ ] Export Web and Quest Debug; passthrough must still be in the manifest. Run all the suites and the playtest.
- [ ] One line each in README.md and docs/how-to-run.md. Commit "Gate alert: docs and build check".
