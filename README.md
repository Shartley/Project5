# Project5

Godot **4.7.2** project using the **Compatibility** renderer. The desktop campaign connects the daily workout, Goblin Warren, Kasaka's Nest, and the Final Rank Challenge. Practice Mode and the optional Penalty Zone are available from the hub. On Meta Quest 3/3S you swing real swords: hold the right grip and swing, and choose your weapon in the **Armory**. Quest support has passed simulated-controller tests and runs over Quest Link; it still needs headset acceptance testing.

## Play in a browser

The GitHub Pages address is **https://shartley.github.io/Project5/** once Pages is enabled and the deployment completes. Click **Play in browser**, then choose an activity. Use a desktop browser with WebGL 2, WebAssembly, a keyboard, and a mouse. The browser build includes the F1 test panel and the same workout, stats, practice, and Penalty Zone as the desktop build.

Escape releases the mouse and pauses the game. Click **Resume** to capture it again; switching tabs also pauses gameplay. Checkpoints on web depend on the browser allowing persistent storage. Quest/OpenXR testing uses the native game described below.

### One-time GitHub Pages setup

A repository administrator must open [Settings > Pages](https://github.com/Shartley/Project5/settings/pages) and set **Build and deployment > Source** to **GitHub Actions**. Then run [Build and deploy Godot to GitHub Pages](https://github.com/Shartley/Project5/actions/workflows/pages.yml) from the Actions tab, or push to `main`.

The workflow downloads official Godot 4.7.2 binaries and the matching web template, verifies their SHA-512 checksums, runs the gameplay tests, exports the game, and deploys it. Future pushes to `main` update the site automatically. If deployment reports that Pages cannot be found, enable the setting above and rerun the workflow.

The **Web** preset uses a single thread and the Compatibility renderer, so it works on GitHub Pages without special cross-origin headers. Generated binaries are uploaded as a Pages artifact instead of being committed to the repository.

### Test the web export locally

Install the matching Godot 4.7.2 web export templates from **Editor > Manage Export Templates**, then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode WebExport
python -m http.server 8065 --bind 127.0.0.1 --directory exports/web
```

Open **http://127.0.0.1:8065/**. Serve the export over HTTP; opening `index.html` directly from disk will not load the game. Stop the local server with Ctrl+C.

## Open the project

1. In Godot 4.7.2, select **Import** and choose `project.godot`.
2. Allow the initial import to finish, then press **F5**.
3. Choose **Begin daily workout**, **Training**, or **Enter chamber**.
4. Press **F1** for test controls. No headset or MCP connection is needed for desktop play.

F1 > **Reset entire session** restores the current session to its starting state. Debug-modified runs skip checkpoint writes. Some enemies still use stand-in models.

**Art:** the dagger, the Kobold, Goblin and Goblin Chieftain models, the hub's gate portal, and the stone look of the Practice Chamber and Penalty Zone are the real art (sources and licences in [assets/CREDITS.md](assets/CREDITS.md); every model is rebuilt by a Blender script in `tools/blender/`). The other enemy types are still boxes until their models are made. A free-roam art walkthrough and a short Mac/Quest guide are in [docs/how-to-run.md](docs/how-to-run.md).

## Desktop controls

| Input | Action |
| --- | --- |
| WASD / mouse | Move / look |
| Shift | Sprint; adds Fatigue |
| Left click / hold 0.5 s and release | Light / heavy dagger attack (heavy is ×1.2); with the Mana Bow, hold to draw and release to shoot |
| Right click / hold | Parry / block |
| Space | Dash; defaults backward without a movement key |
| E | Start workout while on the blue pad |
| Space / J or K during workout | Squat / punch on the beat |
| Tab | Stats, permanent point spending, and potions |
| Esc or Tab > Armory | Choose a weapon |
| 1 / 2 / 3 | Health potion / mana potion / Fatigue tonic |
| Esc | Pause; Training in hub, Abandon during workout, Leave in training |
| F1 | Debug test panel |
| Hold F while aiming at a fallen Warren Goblin or Kobold | Attempt Shadow Extraction |
| Q / G | Select a stored shadow / summon it for 10 MP in the Warren |
| Z / X / C | Order the active shadow to attack the living enemy under the crosshair / regroup / hold |

The pause and status menus freeze gameplay. Close them to resume healing, recovery, workout beats, and enemy attacks. Move the mouse to aim the dagger at enemies. Training enemies and the player are invulnerable; normal Fatigue rules still apply.

## Quick test walkthrough

1. **Workout:** choose Begin daily workout. Press Space on the countdown's NOW beat for five squats, J or K for ten punches, then repeat. All 30 reps award three points, full HP, and portal access. A missed beat simply repeats the rep. Tab lets you spend the points.
2. **Resources:** F1 > Take 25 damage, then close and press 1. HP restores over two seconds. Use Empty MP and Fatigue 100 to test mana recovery and exhaustion. At 100 Fatigue, sprint/dash remain locked until it is below 50. F1 > Level 5 / low HP tests the heartbeat and mitigation.
3. **Practice:** Esc > Training. Select one or two opponents and 100%, 75%, or 50% wind-up speed. Press RMB during the last 150 ms of a wind-up (Perception increases this). Ten attacks produce a report. Seven Perfect parries at 100% against one type award one point and +20 ms versus that type, once per session.
4. **Fast mastery check:** F1 > Set up 6 Perfect / 3 late round. Parry the next Goblin attack. F1 also simulates gate clears and stored shadows to test the unlocked enemy catalog.
5. **Penalty:** reset, begin a workout, and choose Esc > Abandon. Survive 180 seconds; one Centipede spawns every 15 seconds, with at most four alive. F1 > Advance Penalty clock 30 seconds skips waiting while retaining the production duration. Survival grants 50 XP; death grants none. Both return to the hub and open portals.
6. **Reset:** F1 > Reset entire session clears XP, stats, inventory, workout status, unlocks, and mastery.
7. **Goblin Warren (Rickey's combat and enemies):** once the workout or Penalty Zone opens the portals, walk into the hub portal. From the safe entrance, walk into the First Burrow (3 Kobolds, 1 Goblin) and clear it to open the Second Burrow (3 Goblins, 2 Kobolds). Enter the antechamber to unlock the two-way shortcut back to the entrance and open the Chieftain's Hall. Each room spawns its enemies one at a time, at most 6 alive and 2 attacking. Enemies circle at 3 m until they get an attack token. Head hits deal ×2, limbs ×0.6, crits ×1.5 (gold numbers); a hit for 25% of max HP staggers; a parry stuns for 1.5 s with 0 armor. Kills give XP × gate rank and can drop potions; bodies stay 6 s. At half HP the Chieftain winds up faster and calls 2 Kobolds once. Clearing the boss registers the gate clear (Rank D) and opens an exit portal home. Pause > Leave gate / return to hub returns early. Re-entering the Warren resets its doors, encounters, and shortcut.

8. **Weapons:** Esc > **Armory**. Equip the Iron Shortsword, enter Training and attack: the toast shows 12 damage instead of the dagger's 10. F1 > **Simulate Warren clear** grants the Steel Dagger and Knight's Longsword; they stay refused until Strength is 12 and 14 (F1 > +5 stat points, then Tab > +). F1 > **Unlock all weapons** skips the Warren.

Test actions display **TEST STATE MODIFIED**. Portal lights reflect progression; full dungeon travel is reserved for Samaii's integration.

## Campaign walkthrough

1. Enter the chamber, stand on the blue pad, and press E. Follow the workout beat prompts until the hub portal opens.
2. Clear the Goblin Warren. Extract a regular Goblin or Kobold if you want a companion. Take the marked exit to return to the hub.
3. The hub portal now leads to Kasaka's Nest. In the Nest Guard room, the Spitter enters on the cover side while the Lizardmen come down the center and right lane. Send a Goblin after the Spitter while you occupy the guard, or use the right lane for the Kobold's longer reach. Use C to hold a lane and X to bring the shadow back around the doorway. Clear both rooms, unlock the shortcut, defeat Kasaka, and exit to the hub.
4. Take the hub portal into the Final Rank Challenge. Defeat the mixed roster and the Chieftain's reinforcements, then walk through the exit to see the S-rank victory screen. Previously cleared gates are available from the hub pause menu.

Defeat returns you to the hub and resets the current gate and active companion. XP, equipment, cleared gates, rank, and stored shadows carry forward. Returning to the hub after clearing a gate saves a checkpoint, whether you use the exit or the pause menu. Choose **Continue** on the title screen to resume it. **New Game** keeps the old checkpoint until you confirm a new game, clear a gate, and return to the hub.

## Campaign Shadow Extraction

After defeating an eligible monster, aim at its purple marker from within 3 m and hold F for half a second. On Quest, with your left hand free, reach over the marker, squeeze left grip and trigger, and lift your hand 40 cm within half a second. Each eligible corpse has six seconds and three attempts. Release the inputs between tries. One shadow of each eligible type can be stored for the session. Stored types appear in Training and the summon selector.

| Monster | Extraction | Summon role |
| --- | --- | --- |
| Goblin | Eligible. Existing 60% chance. | Close-range club. |
| Kobold | Eligible. Existing 60% chance. | Longer spear reach. |
| Lizardman | Eligible. 60% at D rank, 30% below D, 90% above D. | Strong close-range strike. |
| Spitter | Eligible. 60% at D rank, 30% below D, 90% above D. | Weaker ranged attack with a visible spit cue. |
| Goblin Chieftain | Boss excluded in this release. | — |
| Kasaka | Boss excluded in this release. | — |
| Centipede | Optional Penalty Zone monster, outside the campaign extraction roster. | — |

All eligible shadows cost 10 MP. Lizardman and Spitter summons reuse the reptile model with distinct silhouettes and colors.

In a campaign gate on keyboard, Q cycles stored shadows and G summons the selected type for 10 MP. Only one shadow can be active. The Goblin fights close and the Kobold has longer spear reach. Aim at a living enemy and press Z to attack, press X to regroup, or press C to hold. The HUD shows the current order. The active shadow is dismissed on death or exit. Quest extraction uses the same storage rules, with companion commands currently available through keyboard and mouse.

Open **Shadow Training** from the hub menu on keyboard to practice the extraction and command sequence. The drill uses its own resources and leaves campaign progress intact. In campaign combat, the target marker identifies the current target, and damage marked **SHADOW** came from the companion.

## Weapons

The Armory (pause or status menu) lists every weapon. On Quest it also shows a holographic shelf at waist height: put your right hand on a hilt and squeeze the grip to take that weapon. Weapon numbers live in `resources/weapons/*.tres`; each model's `BladeBase` and `Tip` markers set the blade used for VR hits, blocks and parries.

| Weapon | Base | Strength | Blade | Keyboard reach | How to get it |
| --- | --- | --- | --- | --- | --- |
| Rusty Dagger | 10 | – | 20 cm | 2.2 m | Start (equipped) |
| Iron Shortsword | 12 | – | 50 cm | 2.5 m | Start |
| Mana Bow | 9 per arrow | – | bow, 2 MP an arrow | arrows | Start |
| Steel Dagger | 14 | 12 | 20 cm | 2.2 m | First Goblin Warren clear (the Chieftain's drop) |
| Knight's Longsword | 17 | 14 | 80 cm | 2.8 m | First Goblin Warren clear |

The daggers are the GDD's (2.1). **The two swords and the Mana Bow are additions to the GDD**; Rickey owns Attack/Combat, so their numbers are open to his review.

**Mana Bow:** held in the left hand in VR. Put your right hand on the string, squeeze the trigger (or grip), pull back and let go; the arrow flies along the line from your hand through the bow. Each arrow costs 2 MP and needs at least a quarter draw; a fuller draw flies faster and hits harder (the draw takes swing's place in the damage formula, 0.6 to 1.2). On the keyboard, hold left click to draw (full in 0.8 s) and release to shoot at the crosshair. The bow cannot block or parry in VR. Arrows fly straight, stop at walls, and count head and body zones like a blade.

In VR every weapon points where the controller points (the controller's aim direction), held at the palm.

## Launch and automated checks

Run from the repository folder in PowerShell:

```powershell
# Default keyboard/mouse game
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode Desktop

# Deterministic gameplay, integration, and simulated-controller checks
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode Tests

# Rickey's combat and enemy checks (any OS)
godot --headless --xr-mode off --script res://tests/combat_tests.gd

# Rendered game with real keyboard/mouse events and visual captures
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode VisualTests

# Rendered full campaign from a fresh session, using normal input events
godot --path . --fixed-fps 60 --xr-mode off --script res://tests/campaign_playtest.gd

# Desktop view with the simulated-XR indicator; replay gestures using F1
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode SimulatedXR
```

The process-only PowerShell allowance is needed on machines that disable local scripts; it does not change the machine's execution policy. The launcher finds Godot on PATH or in the installation discovered on Rocky's computer. Else pass `-GodotExe 'C:\path\to\Godot_console.exe'` or set `GODOT_BIN`.

Tests require no third-party test framework and exit nonzero on failed assertions or GDScript runtime errors. Logs and visual captures are in ignored `.godot/` (`rocky-run.log`, `qa-*.png`). Simulated XR tests feed tracking-space poses through the shared gesture detector and the actual rig adapter; they do not validate stereoscopic rendering or headset comfort.

## Quest testing

Tracked Quest 3/3S controllers are the target. Bare-hand tracking and passthrough are outside this slice. The independent hub is virtual; production passthrough and player rigs can replace the stand-ins through the interfaces in [the handoff](docs/ROCKY_INTEGRATION.md).

**PC / Quest Link:** connect the headset, start Quest Link, and use Meta's active OpenXR runtime. Then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode XR
```

If OpenXR cannot initialize, the game shows a message and uses desktop controls. That fallback does not count as a successful XR test.

**Native Quest:** install the matching Godot 4.7.2 Android export templates, OpenJDK 17, and the Android SDK. Set the SDK and Java locations under **Editor Settings > Export > Android**, and set `ANDROID_HOME` and `JAVA_HOME` for the launcher checks. The exact SDK packages are listed in [Godot's Android setup guide](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html). Enable headset developer mode and authorize the USB debugging connection.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode QuestCheck
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode QuestExport
```

The **Quest Debug** Android preset targets ARM64 and core OpenXR using Godot's prebuilt APK template. It does not require the optional vendor plugin for this basic controller slice. Output is `exports/awakening-quest.apk`. Use Godot's one-click deploy or install that APK with the Android SDK's `adb`. See [Godot's Android XR deployment guide](https://docs.godotengine.org/en/stable/tutorials/xr/deploying_to_android.html).

| Quest input | Action |
| --- | --- |
| Left stick / click | Move / sprint (also in the hub until passthrough exists) |
| Right stick | 45-degree snap turn; scroll when a menu is open |
| Menu / X / A | Pause / stats / start workout |
| Right aim ray + trigger, or controller tip poke | Select menu buttons |
| Headset height | Squat below 80% of calibrated height, then above 95%, taking at least 0.8 seconds |
| Controller strike on glowing pad | Punch at 2.5 m/s or faster |
| Hold right grip and swing | Attack. A touch counts once the blade has moved 0.3 m within 0.25 s, at most once per enemy every 0.25 s; faster swings hit harder (swing = (blade speed − 1.5) ÷ 3.5, up to 1.2). Hits buzz the controller |
| Right grip, blade in the attack's path | Block; striking the enemy's club or spear at 2 m/s within the parry window earns Perfect |
| Menu or X > Armory, then right grip on a hilt | Take a weapon from the shelf (or use the Armory buttons) |
| Mana Bow (left hand): right trigger on the string, pull back, let go | Shoot a mana arrow (2 MP) |
| Left grip + 0.25 m lunge in 0.2 seconds | Dash |
| Stats > Hold potion, then left grip + bottle to mouth | Consume potion |

The left wrist displays HP, MP, Fatigue and the equipped weapon, and the edge of your view glows red below 30% HP. Recenter/tracking loss clears gesture history. Menus pause gameplay, and controller-tracking loss opens the pause menu. Stand fully upright before starting a workout to calibrate height.

**Current validation:** desktop and simulated input have been tested. The simulated-XR tests drive the real rig and combat code: fast and slow sword swings, the per-enemy cooldown, walking with a still blade, dagger vs longsword reach, a Perfect parry against the Goblin's animated club, taking a weapon from the Armory shelf, the sword following the controller's aim direction, and drawing and shooting the Mana Bow (short draws and empty MP fire nothing). This machine is missing Android export templates, Android SDK, and Java. No APK or real-headset performance result is claimed. On Quest, verify how each weapon sits in the hand (tune `vr_grip_rotation_degrees` in its `.tres` if needed), swings and their buzz, the Armory shelf, wrist/menu readability, pokes/rays, all gestures, two-enemy parries, tracking loss/recenter, scene transitions, and a stable 72 FPS before marking XR accepted.

## Project structure

- `scripts/player_stats.gd` and `scripts/progress.gd`: shared session autoloads.
- `scripts/models/`: deterministic workout, practice, penalty, and gesture logic.
- `scripts/main.gd`: content transitions and combat/input adapters.
- `scripts/player_rig.gd`, `scripts/test_enemy.gd`, `scripts/world_builder.gd`: replaceable stand-ins.
- `scripts/system_ui.gd`, `scripts/system_audio.gd`: shared presentation.
- `resources/`: seven enemy definitions, four weapon definitions, and the Quest action map.
- `scripts/weapons.gd`, `scripts/weapon_definition.gd`, `scripts/armory_rack.gd`, `scripts/mana_arrow.gd`: the weapon list, its data format, the VR Armory shelf, and the Mana Bow's arrows.
- `tests/`: numerical, integration, simulated-controller, and rendered-input checks.

The [implementation plan](docs/ROCKY_IMPLEMENTATION_PLAN.md) records the original scope and defaults. The [integration handoff](docs/ROCKY_INTEGRATION.md) describes the actual APIs and limitations. Generated caches and exported builds are excluded from version control.

## Team

| Name | GitHub |
| --- | --- |
| Rickey Johnson | [rickeyjohnson](https://github.com/rickeyjohnson) |
