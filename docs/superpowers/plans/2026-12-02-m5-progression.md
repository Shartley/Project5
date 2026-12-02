# Milestone 5: Getting Stronger — Design and Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Status:** design calls are mine (Rickey: "continue building all night, everything until finished with all gameplay"). The roadmap order is M5 → M3 → M4 (see the rework design's roadmap section). Mocks: `docs/superpowers/specs/assets/rework/m5-screens.html`.

**Goal:** Progression that feels like the anime's rise:
- gates from rank E to S, with more enemies and a boss per rank;
- red gates;
- "ARISE" shadow extraction with shadow soldiers that fight beside you;
- a job-change trial at level 10;
- progress saved between sessions, with CONTINUE on the title.

**Spec:** `docs/superpowers/specs/2026-11-30-rework-design.md` (roadmap). It is built on M1, M2 and the tutorial/hands plans.

## Global Constraints

- **Everything inherited:**
  - Quest first, with Quest budget;
  - the AR room is never dark; System style on real time;
  - one controller or hands (right only is Rickey's case);
  - tips with slow motion;
  - the XR combat rules: armed after pickup, a hit at blade speed > 1.5 m/s plus contact, and a block is grip held with the dagger within 0.6 m of the head on the enemy's side;
  - tests: run_tests 172/0 and visual_playtest 9/0, both unedited; combat_tests and system_tests 0 failures;
  - no attribution lines;
  - `tools/quest_build.sh` after each task.
- **Gate rank by player level** (one gate per completed Daily Quest):

  | Rank | Level |
  |---|---|
  | E | 1–4 |
  | D | 5–9 |
  | C | 10–14 |
  | B | 15–19 |
  | A | 20–29 |
  | S | 30 and up |

  Gate size follows the M2 table, extended: B 1.7 × 2.3 m, A 2.0 × 2.6 m, S 2.4 × 3.0 m (rim colour stays blue).
- **Rosters per rank** (reuse the goblin and kobold models with scale and material variants; the stat multipliers apply to HP and damage):

  | Rank | Roster | Multiplier | Boss |
  |---|---|---|---|
  | E | goblins | 1.0 | `GOBLIN CHIEF` |
  | D | goblins + kobolds | 1.4 | `KOBOLD WARLORD` (spear thrust plus a 3-hit combo) |
  | C | hobgoblins (goblin ×1.3, dark red skin) + kobolds | 2.0 | `HOBGOBLIN CAPTAIN` (ground slam with a wide red ring) |
  | B | hobgoblins + kobold shamans (kobold, blue glow, slow orb projectiles) | 2.8 | `SHAMAN ELDER` (orb volleys) |
  | A | all | 4.0 | `IRON WARDEN` (goblin ×2.0, grey metal, armoured: parry-only damage window) |
  | S | all | 6.0 | `GATE SOVEREIGN` (goblin ×2.4, black and gold; two phases mixing the slam and orbs) |

  XP per kill scales with rank: E ×1, D ×3, C ×6, B ×10, A ×16, S ×25.
- **Red gates:**
  - from rank C up, there is a 20 % chance per gate;
  - the rim is red, `#FF3A30`;
  - an `ALERT · RED GATE` notice: "No exit until the gate is cleared.";
  - roster ×1.25, with no exit portal until the boss is dead;
  - pause → "Leave gate" is disabled in red gates.
- **ARISE:**
  - after any boss dies, a System window: header `NOTIFICATION`, message `Extract a shadow?`, buttons `ARISE` and `LEAVE`;
  - ARISE plays a 1.2 s dark-purple rise effect, and the boss's shadow joins: the same model with a black and dark-violet material (`#1A0F2E`), emissive `#7F5BFF` eyes;
  - shadows follow at 1.5 m and attack the nearest enemy (damage 0.5 × the source's base);
  - the maximum number of shadows is `1 + floor(INT / 10)`, and ARISE is refused with `Shadow capacity reached` above it;
  - shadows appear in gates, not in the AR room;
  - Samaii owns extraction long-term; this is our version, behind a `ShadowArmy` class Samaii can replace.
- **Job change (once, at level 10):**
  - the alert `QUEST · JOB CHANGE` appears: "A trial awaits. Survive.";
  - a special gate (a red rim with a gold core) holds a trial arena: 3 waves over 90 s, survive (not kill all);
  - completing it gives the System window `JOB ACQUIRED`, `Job: Necromancer`, `Title: One Who Rose`, and Status shows the job and title;
  - shadows are only possible after the job change;
  - before it, a boss death shows no ARISE prompt.
- **Saving:**
  - `user://save.cfg` (ConfigFile) holds PlayerStats (level, xp, rank, points, stats, potions), Progress (workout state, gates cleared, job, title, tutorial done), settings, and shadows (the list of source kinds);
  - it saves on every level-up, gate clear, job change, settings change, ARISE, and on quit to title;
  - the title card shows `CONTINUE` (if a save exists) above `NEW GAME` and `SKIP OPENING`;
  - CONTINUE goes straight to the wake in the AR room, with the daily state restored;
  - NEW GAME asks `Start over? Your save will be erased.` with YES and NO;
  - the save version is `1`; an unknown version means it is ignored, with a notice.

## Review Focus

1. **A save written mid-gate.** CONTINUE never drops the player into a half-cleared gate; they start at home.
2. **A red gate plus pause.** "Leave gate" is disabled, but QUIT TO TITLE still works and saves at home state.
3. **The shadow cap and INT changes.** Shadows above the cap after a reset or load are trimmed, not crashed.
4. **The job-change trial can't be failed into a stuck state.** Dying in the trial means respawning at home, with the trial available again.
5. **Frame budget with 5 shadows and an S-rank roster.** Cap the active enemies plus shadows at 8, with spawning queued.

---

### Task 1: Ranks, rosters and bosses, red gates

**Files:** `scripts/system/gate_run.gd`, `scripts/test_enemy.gd`, `scripts/models/encounter.gd` (rosters), `scripts/system/gate_portal.gd` (sizes, red), `scripts/main.gd`; tests in system_tests and combat_tests.

- [ ] Failing tests:
  - the rank from level for every band;
  - each roster and multiplier;
  - each boss's name and attack pattern (wind-up times, ring and orb), each parryable or dodgeable;
  - the XP scale;
  - the red-gate 20 % chance with a seeded RNG, its rim, its notice, no exit until the boss dies, and "Leave gate" disabled;
  - the active-enemy cap of 8.
- [ ] Implement it, capture the D, C and S bosses windowed, run the suites and the playtest, build, and commit "M5: gate ranks E–S, rosters, bosses, red gates".

### Task 2: ARISE and the shadow army

**Files:** create `scripts/system/shadow_army.gd` and `scripts/system/arise_director.gd`; modify `main.gd` and `test_enemy.gd` (an ally mode); tests.

- [ ] Failing tests:
  - no prompt before the job change;
  - the prompt after a boss, with the exact copy;
  - ARISE adds a shadow and LEAVE does not;
  - the cap is `1 + floor(INT/10)`, with the refusal copy;
  - shadows follow and attack the nearest enemy at 0.5 × damage, and appear only in gates;
  - the combined cap of 8 (Review Focus 5);
  - trimming above the cap (Review Focus 3).
- [ ] Implement it, capture ARISE and a shadow, run the suites and the playtest, build, and commit "M5: ARISE and the shadow army".

### Task 3: Job-change trial

**Files:** create `scripts/system/job_trial.gd`; modify `main.gd`, `world_builder.gd` (the trial arena), `status_window.gd` (job and title); tests.

- [ ] Failing tests:
  - the alert appears at level 10, once;
  - the special gate;
  - 3 waves over 90 s, survive to win;
  - JOB ACQUIRED with the exact copy, and Status shows the job and title;
  - death means respawning home with the trial available again (Review Focus 4).
- [ ] Implement it, capture it, run the suites and the playtest, build, and commit "M5: job-change trial".

### Task 4: Save and continue

**Files:** create `scripts/system/save_game.gd`; modify `opening_director.gd`/`title_card.gd` (CONTINUE, NEW GAME), `main.gd` (save points), and the PlayerStats/Progress hooks through public APIs only; tests.

- [ ] Failing tests:
  - a round trip of every field;
  - every save point writes;
  - CONTINUE goes to home and wake with the state;
  - mid-gate saves restore at home (Review Focus 1);
  - NEW GAME confirm erases;
  - an unknown version is ignored, with a notice;
  - QUIT TO TITLE saves.
- [ ] Implement it, run the suites and the playtest, build, export Web, and update README and how-to-run. Commit "M5: save and continue".
