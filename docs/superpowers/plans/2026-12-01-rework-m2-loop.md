# Rework Milestone 2: The Day-to-Day Loop — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** On the Quest, after the opening, the loop plays end to end:
1. the Daily Quest, now with push-ups and sit-ups;
2. a realistic gate opens on a wall in your room;
3. walk in, or press A;
4. a VR gate dungeon scaled by rank;
5. a goblin chief boss;
6. LEVEL UP and GATE CLEARED;
7. back in your bright room, where you spend points.

**Architecture:**
- `BodyActions` gains push-up and sit-up rep detection.
- A `DailyRoutine` runs push-ups and sit-ups, then Rocky's existing workout (unchanged).
- `GatePlacer` picks a wall spot (Meta room data, or a fallback in front of you).
- A `GatePortal` scene draws the realistic tear and handles entry.
- `GateRun` wraps the existing `encounter.gd` with rank scaling and adds a boss. This is a wrapper, ready for Samaii's gate code later.
- The existing notices, Status window and ArMode close the loop.

**Spec:** `docs/superpowers/specs/2026-11-30-rework-design.md` (goal 2, the builder-check answers, and the gate look in `assets/rework/gate-realistic.html`). It is built on Milestone 1 (`docs/superpowers/plans/2026-11-30-rework-m1-opening.md`).

## Global Constraints

- **Inherited from M1:**
  - Quest first, on the Mobile renderer and Quest budget (`quest_budget.gd`).
  - The room is never dark.
  - Anime System panels (`SystemStyle`) and real-time window animation.
  - Stick movement everywhere, with teleport on the turn stick.
  - `game.settings` (body_moves, move_stick).
  - Tips through `game.tips`, with first-time slow motion.
  - Tests:
    - Do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed; its mouse check is flaky, so rerun once).
    - `combat_tests` stays 53/0, and `system_tests` 0 failures.
    - No attribution lines. Run `--import` after a new `class_name`.
- **Daily Quest rows (exact):** `Push-ups 0 / 10`, `Sit-ups 0 / 10`, then Rocky's rows unchanged.
  - The reward and the Penalty Zone are Rocky's, unchanged.
  - The routine order is push-ups → sit-ups → Rocky's workout.
- **Rep detection (calibrated standing height H):**
  - **Push-up:** the head goes below 0.35 H, then above 0.45 H, and the head stays below 0.6 H throughout (prone). One rep per down and up cycle.
  - **Sit-up:** the head starts below 0.25 H (lying), then rises above 0.5 H, then returns below 0.25 H. One rep per cycle.
  - **Buttons mode:** A = one rep, on a press.
  - **Desktop:** U = push-up rep, I = sit-up rep.
- **Gate look (realistic, from the mock):**
  - a churning tear (shader: animated noise displacement) with a dark core, a blue rim `#3FB8FF`, drifting sparks (GPUParticles3D on the Quest is OK at 30 particles at most), and an OmniLight3D spill (range 3 m, energy scaled by rank);
  - sizes: E 0.9 × 1.4 m, D 1.2 × 1.8 m, C 1.5 × 2.1 m;
  - red gate = red rim `#FF3A30` (not used yet, but supported by a `red` flag).
- **Gate placement:**
  - With Meta room data (the vendors plugin `OpenXRFbSceneManager`, when the player has run Space Setup), choose the wall plane nearest to 2 m in front of the player. Place the gate 0.3 m out from it, centred at 1.0 m height, facing into the room.
  - Otherwise, or on desktop: 2.0 m in front of the player, facing them.
  - Never outside the play area (`XRServer` / OpenXR play-area bounds when available; otherwise within 2.5 m of the start).
- **Entry:** cross the gate's plane, or press A (interact) within 1.2 m, with the "Press A to enter" tip the first time.
  - Transition: the swirl scales to fill the view over 0.6 s (real time), then `change_room("warren")` and a fade-in of 0.4 s.
- **Gate run, scaled by rank E:**
  - Rocky's Warren rosters, unchanged.
  - When the last wave is cleared, the boss spawns: `goblin_chief` (the goblin model × 1.6 scale, HP ×6, Rocky's attack token rules).
  - Telegraphed heavy attack: a red ground ring and a 0.9 s wind-up, parryable with the existing parry window. The first one gets the dodge or parry tip with slow motion.
  - The boss's death triggers `finish_warren()`: the existing GATE CLEARED notice and the exit portal.
- **Return:** stepping into the exit portal goes to the hub (AR), passthrough comes back at full brightness, and Status is reachable with X / Tab.
  - Gate pacing: one gate per completed Daily Quest (existing rule).
- **Copy (exact, new):** boss name label `GOBLIN CHIEF`; tip `Press A to enter`, which already exists.

## Review Focus

1. **The player stands inside the gate's spot when it opens.** The gate must not open around their head. Push it to 2 m ahead, or wait until they step out. (Task 2 test.)
2. **No Space Setup and no play area.** Use the fallback placement; never place the gate at the origin or behind a wall. (Task 2 test.)
3. **Boss heavy attack during pause or tracking loss.** Freeze, and resume fairly. (Task 3 test.)
4. **A push-up miscount while kneeling.** Kneeling (head about 0.7 H) must not count as a push-up. (Task 1 test.)
5. **Leaving the gate mid-run (pause → hub, or death).** The gate run stops cleanly, and the Daily Quest and gate state stay consistent. (Task 3 test.)

---

### Task 1: Push-ups and sit-ups in the Daily Quest

**Files:**
- Modify: `scripts/models/body_actions.gd`, `scripts/system/daily_quest_director.gd`, `scripts/system/daily_quest_window.gd`, `scripts/main.gd`
- Create: `scripts/models/daily_routine.gd`
- Tests: `tests/system_tests.gd`

**Interfaces:**
- `BodyActions.rep_events(delta, head, mode, buttons) -> Array[String]` returns `"pushup"` or `"situp"` per completed rep.
- `class_name DailyRoutine extends RefCounted`:
  - `var counts := {"pushup":0,"situp":0}`
  - `const TARGET := 10`
  - `func submit(kind: String) -> bool`
  - `func strength_done() -> bool`
- The director shows the new rows first, and starts Rocky's workout when `strength_done()`.

- [ ] Write failing tests for the thresholds, Buttons (A), desktop keys (U and I), the kneel-not-push-up case (Review Focus 4), the rows' exact text, and the hand-off to Rocky's workout.
- [ ] Implement it. Run all suites and the playtest. Commit "Rework M2: push-ups and sit-ups in the Daily Quest".

### Task 2: The gate in your room

**Files:**
- Create: `scripts/system/gate_placer.gd`, `scripts/system/gate_portal.gd`, `scripts/system/gate_tear.gdshader`
- Modify: `scripts/system/gate_alert_director.gd` (OK spawns the portal), `scripts/main.gd` (entry → transition → warren); the old hub portal is kept, but hidden in AR
- Tests: `tests/system_tests.gd`

**Interfaces:**
- `GatePlacer.place(head: Transform3D, walls: Array, play_area: PackedVector3Array) -> Transform3D` is pure.
- `GatePortal` (Node3D):
  - `var rank := "E"`, `var red := false`
  - `signal entered`
  - `func try_enter_by_button(player_pos: Vector3) -> bool`

- [ ] Write failing tests:
  - wall placement at 0.3 m out and 1.0 m high;
  - the nearest wall to 2 m ahead is chosen;
  - the fallback at 2 m;
  - the play-area clamp;
  - Review Focus 1 and 2;
  - plane-cross entry, and A within 1.2 m;
  - the transition on real time, ending in the warren;
  - the "Press A to enter" tip the first time.
- [ ] Implement it, with Meta scene data read only when the extension is available. Capture the gate in the hub windowed. Run all suites and the playtest. Commit "Rework M2: realistic gate on your wall".

### Task 3: Gate run and goblin chief

**Files:**
- Create: `scripts/system/gate_run.gd`
- Modify: `scripts/test_enemy.gd` (Rocky's/yours; extend it for `goblin_chief`), `scripts/main.gd`
- Tests: `tests/system_tests.gd`, plus `tests/combat_tests.gd` for the boss's attack timing

**Interfaces:**
- `class_name GateRun extends Node`:
  - `var rank := "E"`
  - `signal boss_spawned`
  - `signal finished`
  - `func start() -> void`
  - `func stop() -> void`
  - It wraps `encounter.gd`.

- [ ] Write failing tests:
  - the waves run, then the boss spawns;
  - the boss's HP is ×6;
  - the heavy attack shows a ring and a 0.9 s wind-up, can be parried, and gets the tip with slow motion the first time;
  - the boss's death leads to GATE CLEARED and the exit portal;
  - Review Focus 3 and 5;
  - returning to the hub gives passthrough at full brightness.
- [ ] Implement it, capture the boss windowed, and run all suites and the playtest. Export Web and Quest Debug, and revert any tracked android/ change. Update README and how-to-run. Commit "Rework M2: gate run with the goblin chief".
