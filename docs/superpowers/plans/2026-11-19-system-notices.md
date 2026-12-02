# System Notices (Level Up, Gate Cleared) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Levelling up and clearing the gate get their own System moments: a small floating window that unfolds with a chime, holds for a few seconds and folds away, replacing today's toasts. It works the same in VR, AR and the browser.

**Design (my calls; Rickey asked for overnight progress on best assumptions):**
- These are **notices, not dialogs.** They have no buttons and take no input, and the game keeps running.
- They sit up and to the side, out of the fighting view, at the same offset the Daily Quest uses during the workout (`DailyQuestDirector.workout_offset()`). They use lazy follow.
- **One at a time.** Notices queue, and the next one opens after the current one has closed.
- They are **held** while a menu is open, the title is active, or a System window that takes input is showing, and released once that clears.

**Spec:** this plan. The look comes from `docs/superpowers/specs/2026-11-18-system-window-daily-quest-design.md` (look A).

## Global Constraints

- **Level-up notice** (exact copy):
  - header `SYSTEM`;
  - band `LEVEL UP`;
  - rows `Level` `%02d → %02d` (from → to), `Points` `+%d` (5 per level), `HP` `Restored`.
  - It holds `NOTICE_TIME := 3.0` s after it has finished opening.
  - Several `leveled_up` signals in one frame (a big XP gain) merge into one notice: from = the first level − 1, to = the last level, and points = 5 × the number of levels.
- **Gate-cleared notice** (exact copy):
  - header `SYSTEM`;
  - band `GATE CLEARED`;
  - rows `Gate` `Goblin Warren`, `Rank` `E`, `Exit` `The portal is open`.
  - It holds 4.0 s.
- **Window:** a `SystemNoticeWindow` (a `SystemWindow` subclass) of size `Vector2(0.5, 0.3)` m with pixels `Vector2i(600, 360)`. The layout is the header, the band and the rows, and every label stays on one line and fits. It plays the chime on open.
- **Director:** `NoticeDirector`, registered with `game.windows` at priority 5.
  - It is never `interactive()` and never `blocks_notices()`.
  - `func push(kind: String, data: Dictionary) -> void` queues a notice.
  - `func advance(delta: float) -> void`
  - `func reset() -> void`
- **Hooks in `main.gd`:**
  - `PlayerStats.leveled_up` pushes the level notice and plays the reward cue. It no longer sends the "LEVEL %d…" toast.
  - `finish_warren` pushes the gate notice and no longer sends the "GATE CLEARED…" toast. The rest of it (reward cue, exit portal) is unchanged.
  - When `title.scripted_run()` is true (the visual playtest), the old toasts are sent instead, and no notice window is used.
- **Holding:** a notice waits while `game.menu_open`, `game.title.active()`, or any interactive System window shows. A notice that is open when one of those starts folds away and goes back to the front of the queue.
- **Daily Quest (ruled):** a notice also waits while the Daily Quest window is not closed (offer, progress, QUEST COMPLETE), since it uses the same placement.
- **Reset:** clears the queue and closes the window.
- Do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed). `combat_tests` 53/0, `system_tests` 0 failures. No attribution lines. Run `--import` after a new `class_name`.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **Level up during combat.** The notice opens off to the side, doesn't take E or clicks, and doesn't free the mouse. (Task 1 test.)
2. **Level up and gate cleared together** (the last kill). Both show, one after the other. (Task 1 test.)
3. **Status opened while a notice shows.** The notice folds away and returns after Status closes. (Task 1 test.)
4. **Two levels at once.** One notice reads `01 → 03`, `+10`. (Task 1 test.)
5. **Reset with a notice queued.** Nothing shows after the reset. (Task 1 test.)

---

### Task 1: Notice window, director, hooks

**Files:**
- Create: `scripts/system/system_notice_window.gd`, `scripts/system/notice_director.gd`
- Modify: `scripts/main.gd`, `tests/system_tests.gd`

- [ ] Write failing tests for the content and fit of both kinds, plus the five Review Focus cases. Also test that a notice opens after QUEST COMPLETE has closed if both are pending (holding is through interactive windows only; QUEST COMPLETE has no buttons, so state the chosen rule in the report).
- [ ] Implement it. Run all three suites and the windowed playtest. Commit "System notices: level up and gate cleared".

### Task 2: Captures, builds, docs

- [ ] Capture a level-up notice and a gate-cleared notice at 1600x900 and 1280x720 in the warren. Check them against look A, and check they stay out of the centre of view.
- [ ] Export Web and Quest Debug; passthrough must still be in the manifest. Run all the suites.
- [ ] Add one line each to README.md and docs/how-to-run.md. Commit "System notices: docs and build check".
