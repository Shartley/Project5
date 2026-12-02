# The System window and the Daily Quest window: design

Status: draft for Rickey's approval. Date: 2026-11-18.

## Intent

Project5 is an AR/VR game inspired by Solo Leveling. In the anime, "the System" speaks to the hero through glowing windows that float in his world. This step builds that feeling, starting with the moment Rickey cares about most: **the Daily Quest window appearing when you wake up.**

The window should feel like the anime, and behave like Meta Quest's own windows:
- it sits in 3D space, in your room, not glued to your face;
- if you look away, it stays where it is for a moment, then glides back in front of you.

It is the first of many System windows (level-up, rewards, gate alerts, warnings), so it is built as a reusable piece the later windows share.

## Goals

1. **A reusable System window** that lives in the 3D world, with the look Rickey picked (look A, "System hologram"). Build to the picture in [assets/system-window-look-a.png](assets/system-window-look-a.png); the full mockup, including the opening animation, is [assets/daily-quest-window-mockup.html](assets/daily-quest-window-mockup.html). It uses the brainstorming page's frame styles, so open the picture for the exact look. The picture shows the window part-way through the workout, so the counts aren't zero.
   - dark navy glass (System Navy #0B1A2E, slightly see-through), a thin glowing System Blue (#3FB8FF) frame, and corner brackets on two opposite corners;
   - a small header with a diamond icon ("◆ QUEST INFO"), a title band between two faint blue lines, content rows, a gold (#FFC94A) reward line, a warning line in red *with* a warning icon (never red alone), and outlined buttons;
   - Off-White (#DADADA) and white text, no gradients other than the glass fade, no thin fonts.
2. **Opening and closing:** a thin horizontal line of light appears, stretches to full width, then unfolds to full height, and the contents fade in (about 0.9 s). A System chime plays as it opens. Closing plays the reverse, faster (about 0.4 s).
3. **Placement and follow (Quest-style "lazy follow"):**
   - opens about 1.2 m in front of the player at eye height, facing them, upright (it turns only around the vertical axis and never rolls with the head);
   - stays fixed in the world while the player looks at it, leans or walks a little;
   - if it has been outside the comfortable view (more than about 35° from where the player is looking) for about 0.6 s, it glides back in front of the player at the same distance, easing in and out over about 0.5 s;
   - if the player walks far from it (more than about 2.5 m), it glides back the same way.
4. **The Daily Quest window** (the first user of the System window):
   - Title "DAILY QUEST · BODY TRAINING" (our own wording; nothing copied from the show).
   - Four rows, matching Rocky's workout exactly: Squats 0/5, Punches 0/10, Squats 0/5, Punches 0/10.
   - Reward line: "+3 stat points · full HP · gates open" (what Rocky's `complete_workout` already grants).
   - Warning line: "Leave it unfinished and the Penalty Zone opens."
   - Buttons: **ACCEPT** starts Rocky's existing workout; **LATER** closes the window.
5. **Live progress:** whenever the daily workout is running, however it was started (ACCEPT, Rocky's "Begin daily workout" buttons, E on the pad, or A on the Quest), the window is up without buttons, the current row is highlighted, finished rows turn System Blue, and counts tick up with each rep. When all 30 reps are done it shows "QUEST COMPLETE" with the reward for about 3 s, then closes.
6. **Works everywhere the game runs:** on the Quest (VR now, passthrough later), on the computer, and in the browser build.

## Non-goals for this step

- Other System windows (level-up, rewards, gate alerts). They come next and reuse this piece.
- Passthrough, or placing windows on the player's real walls. That needs the Meta vendors plugin and is its own step.
- Hand-tracking input. Poking with a fingertip will work once hand tracking exists, because poking is already supported.
- "Once per real day" quests and saving progress. Progress is per session today.
- New sounds beyond the System chime.
- Changing Rocky's workout rules or reward.

## Anti-goals (would make this a failure even if it works)

- A window locked to the face that moves with every head turn. It is uncomfortable in VR and not what Rickey asked for.
- Text that is hard to read in the headset at its normal distance.
- Copying the anime's exact windows, wording or logos.
- A window that blocks the punch pads or the player's view while they do the workout.
- Breaking Rocky's slice: his 172 checks, his menus, or the desktop and browser builds.

## Constraints

- Godot 4.7.2, Compatibility renderer; it must hold 72 FPS on Quest. At most two or three System windows will be open at once.
- Rocky owns `system_ui.gd`, the menus and the workout flow in `main.gd`. Extend them; do not rewrite them. His tests (`tests/run_tests.gd`) must keep passing, and so must Rickey's combat tests (`tests/combat_tests.gd`).
- VR pointing: Rocky's VR menu already turns the right controller's ray plus trigger, or a controller-tip poke, into clicks on a drawn panel (`update_xr_ui` / `send_xr_click` in `main.gd`). The System window should accept the same input.
- Everything is original art and wording (the GDD's rule against imitating official Solo Leveling art).
- No external assets: the chime is generated in code like Rocky's other cues.

## Approaches considered

| Approach | Trade-off | Decision |
| --- | --- | --- |
| 1. Restyle Rocky's existing VR menu panel | Least work, but it is one shared screen 0.75 m in front of the face, shown only while a menu is open. No follow behaviour, and only one window at a time. | Rejected |
| **2. A reusable System window in the 3D world** (a quad showing a normal Godot layout drawn into its own small viewport, the way Rocky's VR menu works) | Gives floating windows with follow behaviour, reuses Rocky's pointing and poking, and works on the computer and in the browser. Each open window costs a little GPU time on Quest. | **Chosen by Rickey** |
| 3. Windows built only from 3D text and meshes | Cheapest on Quest and crispest text, but every button, layout and click is hand-made, so each new window is slower to build and the unfold effect is harder. | Rejected |

## Decided by Rickey

- The first System moment is the Daily Quest window appearing when you wake up.
- Look A ("System hologram").
- Behaviour: in 3D space, staying put and gliding back into view like Meta Quest windows.
- Approach 2.
- Build step by step, and test in VR after each major milestone.

## Calls made in this design (Rickey can overrule)

- **When it appears ("waking up"):** the first time Rocky's welcome window closes in a session, however it closes ("Enter chamber", Close, Esc, Status then Close), while the daily workout is still available, and only if the player is still in the hub. If the player went straight to Training instead, it appears when they come back to the hub. It does the same each time the game starts, and again after F1 > "Reset entire session", until that session's workout is done or abandoned. Rocky's welcome window and his "Begin daily workout" buttons stay as they are, because they are his onboarding and his tests expect them.
- **ACCEPT shortcuts:** while the window shows its buttons, **E** on the computer and **A** on the Quest also mean ACCEPT. That way Rocky's existing "start the workout" keys and the window agree.
- **Reopening after LATER:** a "Daily Quest" button appears in Rocky's pause menu while the workout is still available.
- **On the computer and in the browser:** the window is not one of Rocky's menus, so the game keeps running behind it (the hub is safe). While it shows its buttons, the mouse is freed so the player can click them, and walking still works; **E** = Accept, **Esc** = Later. During the workout the window shows progress only, and the controls work as normal. Keeping it out of Rocky's menu state means his `set_menu`/`menu_open` logic, his browser pause handling and his `tests/visual_playtest.gd` stay untouched. The builder may update that playtest only if a change is unavoidable, and adds its own visual check for the screenshots below.
- **In VR:** the player keeps moving and looking around while the window is open. The right controller's ray and trigger, or a poke, press its buttons.
- **During the workout:** the window moves up and slightly to the left of straight ahead (about 25° up and 20° left), so the punch pads in front stay clear.
- **Distances and timings:** 1.2 m away, 35° view limit, 0.6 s before it follows, a 0.5 s glide, 2.5 m walk-away limit. These are starting values, to tune in the headset.
- **Size:** about 0.62 m × 0.5 m at 1.2 m, with text large enough to read comfortably in the Quest. The builder tunes this at the VR milestone.

## Left to the builder

- File and scene layout, node structure, and how the unfold effect is made (a shader or an animated clip/mask).
- How the follow behaviour is calculated, kept as a small pure function so it can be tested.
- How the chime is synthesised (a short two-tone bell in System Blue's spirit).
- How the window plugs into Rocky's VR pointing code (generalising it to any System window is preferred over copying it).

## How we know it works

- Automated: the follow behaviour (when it starts gliding, where it ends up), the window's open/close states, the Daily Quest's trigger rules and its counts updating with Rocky's workout. Rocky's 172 checks and the combat checks still pass.
- On the computer: screenshots of the window opening in the hub, Accept starting the workout, counts ticking, and the complete state.
- **VR milestone test on the Quest:** readability at 1.2 m, how the follow feels, ray, trigger and poke on the buttons, the window staying clear of the punch pads, and 72 FPS with the window open.
