# Project5 rework: design

Status: approved by Rickey ("I like the rest"), with his changes to movement, gate entry, tips and slow motion. Date: 2026-11-30. Branch: `rickey` (from `vr`).

## Intent and why

Project5 is a Solo Leveling–inspired game for the Meta Quest, the computer and the browser. Rickey tested the `vr` build on his Quest and it was "horrible":

- the room was too dark;
- he couldn't move (his left stick is broken, and the right stick only turns; the hub had stick movement switched off);
- there was nothing to see but a makeshift portal.

This rework rebuilds the **experience**: what you see, what you do, and how it looks. It keeps the foundation that already works.

What Rickey wants, in his words:
- **Match the anime's style**: how the System windows blink in and out, the font, the colours, everything.
- **Follow the anime's story.**
- **AR is your room,** with System panels floating like Meta's own menus.
- **Gates appear as something real** in your room, on or near a wall, inside your boundary.
- **Realistic** gates and world, rather than flat or cartoon.

## The player experience

### The opening (played once)

1. **Title card (black, full screen in VR and the browser).** A glowing title with a flicker, then "press any button".
2. **The double dungeon (full VR).** You are a weak E-rank hunter.
   - **The place:** an E-rank gate leads into a huge, dim stone temple. There is a colossal seated statue on a throne, a ring of stone figures, and a carved tablet of laws. The entrance seals behind you.
   - **Phase 1, the laws (most of the scene).** You obey the laws with your body:
     - kneel (really kneel);
     - bow your head;
     - raise your hands to praise;
     - freeze while the statue's eyes glow red.

     Breaking a law makes a figure lurch toward you as a warning. The last law is worn away, and working it out is the puzzle.
   - **Phase 2, the statues wake (about 60 s).** Once the last law is solved, the figures come alive. You dodge, duck and parry to survive.
   - **Climax.** Near death, a System NOTIFICATION blinks in: you have met the conditions to become a Player. Accept? Accepting turns everything white.
   - Chosen by Rickey (option C of A/B/C).
3. **Wake up (AR, your real room, bright passthrough).** The Status window blinks in: Level 1, Job: None, Title: None.
4. **First Daily Quest (AR).** Real exercise in your room: push-ups, sit-ups, squats and shadow punches. Counts tick up, and the reward is stat points.

### The day-to-day loop (approved)

1. **Daily Quest (AR).** Skipping it opens the Penalty Zone.
2. **Spend points (AR).** In the Status window.
3. **A gate opens on your wall (AR).** An alert gives its rank, and you walk through it.
4. **Clear the gate (VR).** Sword combat with your real arms, with a boss at the end.
5. **Level up and Arise (VR).** XP and loot. Later, shadow extraction, which is Samaii's feature.
6. Back to your room.

## Look and feel

- **System windows match Rickey's anime references** (`assets/rework/ref-notification.webp`, `assets/rework/ref-status.webp`):
  - a black glass panel with scratch and crack texture, and a thin light border;
  - a boxed header label (NOTIFICATION, STATUS, QUEST INFO) with a circled "!" icon;
  - bold italic glowing message text;
  - neon blue side rails with notches.
  - Mock: `assets/rework/anime-style-opening.html`.
- **Blink in:** the rails snap in, the panel opens from a thin line with a flicker, then the text glitches in, about 0.6 s in all. **Blink out** is the reverse, about 0.3 s.
- **Fonts:** a tech display face for labels (Oxanium in the mock) and a bold italic sans for messages (Exo 2 in the mock). Both are open-licence fonts and are embedded.
- **Colours:**
  - near-black glass;
  - System blue (#2FB6FF) with a pale-blue glow;
  - white text;
  - gold for rewards;
  - red for warnings, always with an icon.
- **Status window layout** follows the reference: the STATUS label, a big level number, JOB and TITLE, an HP/MP/fatigue box, a STR/VIT/AGI/INT/PER box with icons, and available points. Mock: `assets/rework/double-dungeon-and-loop.html`, Status tab.
- **Panel placement:** about 1 m in front of you at eye height, staying put in the room and gliding back if you look away. This is the Meta-menu feel, and it keeps the lazy-follow behaviour that already exists.
- **Gates are realistic:** a churning tear in the air with a dark core and a glowing rim, sparks drifting off it, and its light spilling onto your wall and floor.
  - Gates are blue as in the show, and rank shows through size and intensity.
  - Red gates are red.
  - The double dungeon's gate looks like an ordinary E gate until a red glow stirs inside it.
  - Mock: `assets/rework/gate-realistic.html`.
- **Your room is never darkened.** Passthrough stays full brightness at all times. The old "dark wake" is removed.
- **VR places are realistic:** the temple and gate dungeons get lit stone, fog and real materials, using Godot's Mobile renderer on the Quest.

## Movement and controls

- **Everywhere, your room included (Rickey):** you can walk for real, or push the stick forward to move.
  - The moving stick is set in game settings and defaults to the right stick; the other stick snap-turns.
  - Teleport (point and click) is available too.
  - Nothing requires the left stick.
  - In your room, stick movement slides the game objects (panels, the gate) past your real furniture. That is accepted. When you stop, the gate settles back onto its wall.
- **Entering a gate (Rickey):** walk into it, or stand near it and press **A** when the prompt shows.
- **How-to-play tips (Rickey):** small System-style prompts show the button the first time each thing comes up. For example: "Press A to enter", "Pull the trigger to select", "Grip to pick up", "Push the stick to move".
  - Each tip shows once per session.
  - Every tip can be shown again from the pause menu.
- **First-time slow motion (Rickey, "like GTA"):** the first time you need to go somewhere, dodge or pick something up, the world slows down and the tip appears.
  - The world goes to about 25 % speed, easing in over 0.3 s.
  - It stays slow until you do the action or 4 s pass, then eases back.
  - Only the world slows. Your head and hands keep real-time tracking, so it stays comfortable in VR.
- **System panels:** pressed with a controller ray and trigger, or by touching them. Hand tracking (pinch, touching with a fingertip) comes in a later step.

## Approaches

| Approach | Trade-off | Decision |
| --- | --- | --- |
| **A. Rebuild the experience on `rickey`, keep the foundation** | Fastest to a good headset test, and the team's work keeps plugging in; some older structure comes along | **Chosen by Rickey** |
| B. A fresh Godot project from zero | Cleanest, but weeks slower; drops the Quest setup and the tests, and the team's code must be re-ported | Rejected |
| C. Unity 6 with Meta's XR tools (like the separate `solo-leveling-awakening` repo) | Best Meta tooling, but a different engine from the team's and throws away all the Godot work | Rejected |

**Kept from `vr`:**
- the Meta OpenXR vendors plugin and the Gradle Quest build with passthrough;
- the `SystemWindow` base, `SystemWindows` manager, `WindowPointer` and `Follow` (restyled and extended);
- Rocky's `PlayerStats`, `Progress` and workout rules;
- the combat rules;
- the test suites.

**Replaced:**
- the title and wake screens;
- the virtual hub as the main stage;
- the old portal;
- every panel's look;
- movement;
- the dungeon look.

## Goals

1. The opening (title card → double dungeon → the System → wake up → first Daily Quest) plays end to end on the Quest. The room is bright, movement works with one stick, and every panel matches the anime style.
2. The day-to-day loop works on the Quest: Daily Quest, Status, a gate on your wall, a VR gate with a boss, level up, and home again.
3. **The browser and the computer mirror it.**
   - AR scenes use a virtual stand-in room, a lit plain room like the mocks.
   - Same windows, same flow.
   - Mouse and keyboard stand in for your body:
     - keys for kneel, bow and praise;
     - holding still for "freeze";
     - mouse look and WASD.
4. A headset check after each milestone.

## Milestones and order (decided by Rickey)

1. **Milestone 1: the whole opening on the Quest.** Title card → double dungeon → the System → wake up → first Daily Quest, followed by a headset check.
2. **Milestone 2: the day-to-day loop on the Quest.** Status, a gate on your wall, a VR gate with a boss, level up, home again, followed by a headset check.
3. **Browser.** Rickey: "start on rickey/vr first, then we'll translate to browser."
   - The browser version stays in Godot, from the same project. After each Quest milestone it is translated to keep pace.
   - The Quest comes first; the browser follows straight after.

## Button option for body moves (decided by Rickey)

A setting, "Body moves: Full body / Buttons", lets anyone play without kneeling, lying down, push-ups or sit-ups. It's useful seated or in a small space.

- With **Buttons**, each body action becomes a controller press that the panel shows on screen: kneel, bow, praise and freeze in the temple, and each Daily Quest rep.
- The flow, rewards and story are otherwise identical.
- In the browser, the same actions are keys.

## Builder-check answers (my calls; Rickey can overrule)

- **Double dungeon finale.**
  - It is choreographed: you cannot die. Health stops at 1 HP, and "near death" lands at about 60 s whatever happens.
  - You parry with a dagger you find on the temple floor, using the existing combat and parry system.
  - A mistake in Phase 1 brings a warning lurch, never death.
- **Gates and Samaii's work.**
  - There is one gate dungeon whose layout, enemy count and boss strength scale with rank, with one boss for now.
  - Samaii's gate code is wrapped, not rewritten, and Samaii reviews the wrapper.
- **Penalty Zone, rep counts, rewards and XP:** Rocky's existing rules and numbers, restyled to the new look. In the browser each rep is one key press (or one button press with the Buttons option).
- **Pacing.**
  - A gate opens when the Daily Quest is complete (as today).
  - The opening plays on first launch, and the title card offers "Skip opening" for testing and returning players.
  - Progress resets each session, as today.
- **Art sources:** CC0 textures and models (Poly Haven, ambientCG) plus our own Blender pipeline (`tools/blender/`). Nothing from the show.
- **Renderers.**
  - The Quest uses the Mobile renderer with realistic lighting, fog and the gate shader.
  - The computer (desktop export) and the browser use Compatibility, with a simpler fallback look for the same scenes.
  - The browser is flat-screen only (no WebXR).
- **Walking into a gate.**
  - The gate stands 30 cm out from the wall, so you never reach the real wall.
  - Stepping through its plane, or pressing A at the prompt, triggers the swirl filling your view, then the VR place fades in.
  - Gates are only ever placed inside your boundary.

## Non-goals for this rework

- Hand tracking and gestures (next step after the rework).
- Shadow extraction ("Arise") gameplay. That's Samaii's feature; this rework only leaves room for it.
- Online or multiplayer play, and saving progress across sessions (progress is per session, as today).
- New enemy types beyond goblins, kobolds, the temple figures and one gate boss.

## Anti-goals (a failure even if it works)

- A dark room, or any moment where you can't see your surroundings in AR.
- Controls that depend on one specific stick, or on standing in one place to work.
- Panels that are hard to read in the headset, or that move with every head turn.
- Copying the show's script, logo, art or footage. The look, timing and story beats follow the show; the words and assets are our own.
- Breaking the team's work: Rocky's stats and workout code and Samaii's gates must still plug in.

## Constraints

- Godot 4.7.2. The Quest uses the **Mobile** renderer; the web build stays on Compatibility, which the web needs.
- It must hold 72 FPS on Quest 3/3S.
- It's a team project:
  - Rocky owns stats and practice;
  - Samaii owns gates and shadow extraction;
  - Rickey owns combat, enemies and now the VR/AR experience.
- Changes to their areas are extensions they can review.
- No pushes or merges without Rickey's say-so. `main` deploys to GitHub Pages.

## Left to the builder

- **How body actions are detected from the headset and controllers:**
  - kneeling and squats from head height;
  - bowing from head pitch;
  - praising from both hands raised;
  - push-ups and sit-ups from head height and controller motion.

  The builder picks the thresholds and shows them in a calibration step.
- How walls are found for gates. Use Meta's room data when the player has set up their room; otherwise place the gate about 2 m in front of the player, inside the boundary.
- How the gate effect, the temple and the panel textures are made (shaders and materials), within 72 FPS.
- The exact law wording (our own), the temple layout, and the finale's enemy pacing.
- How existing scenes and scripts are reorganised to fit the new flow.

## Roadmap after Milestone 2 (decided by Rickey, 2026-12-01)

Order: **Milestone 5 → Milestone 3 → Milestone 4.**

- **M5: Getting stronger.**
  - Gate ranks E to S, with more enemies, red gates and a boss per rank.
  - "Arise" shadow extraction (Samaii's feature).
  - A job-change story quest (our own version).
  - Saving progress between sessions.
- **M3: Browser version.** Translate M1 and M2 (and M5) to the browser in Godot:
  - a lit stand-in room;
  - keys for body moves;
  - simpler lighting;
  - deployed to Pages.
- **M4: Hands and real-room AR.**
  - Hand tracking: pinch or touch panels, palm-up for Status.
  - Gates using Meta room data on real walls (beyond M2's first pass).
  - A restyled Penalty Zone.

## Revision 2026-12-01 (Rickey, after the second headset test)

Approved flow, from the mocks `assets/rework/full-gameplay.html` and `assets/rework/tutorial-pause-hands.html`:

1. **Title card.**
2. **Tutorial room (new).** A lit hunter training hall with six floor rings: gold means now, green means done. In order:
   1. point and select;
   2. walk, turn and teleport;
   3. grab the dagger;
   4. swing at a dummy and block it;
   5. dodge a slow orb;
   6. pause and open Status.

   An E-rank gate then opens at the end of the hall. It works in the headset and the browser, and SKIP OPENING still skips everything.
3. **Practice dungeon (replaces the double dungeon, per Rickey).** A small, easy gate with a few slow goblins, to practise fighting.
   - My call: clearing it triggers the System NOTIFICATION ("You have met the conditions to become a Player"), then the white fade.
   - The temple code stays in the repo, unused.
4. **Wake in your room, Status, Daily Quest, a gate on your wall, gate run with the Goblin Chief, level up / gate cleared, home** (unchanged).

**Also decided:**
- **Pause:** hold B on either controller, or turn your palm up and hold the pinch.
- **Status:** tap B, or turn your palm up and pinch.
- **Pause menu:** rebuilt in the System style (Resume, Status, Settings, Tips, Quit to title). No default Godot panels anywhere.
- **HP/MP/LV:** these live on your wrist in VR. Nothing sits on the floor.
- **Hand tracking now** (pulled forward from M4):
  - pinch = select;
  - poke = touch;
  - palm up + pinch = Status, and holding it pauses;
  - closed hand = grab;
  - pinch at the floor = teleport.

  It switches automatically between hands and controllers.
