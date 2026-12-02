# AR Passthrough Hub Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On the Quest, the hub is your real room through passthrough, with the System windows, punch pads and portal in it. The title wake darkens and then brightens it. Other rooms stay full VR. The computer and the browser are unchanged.

**Architecture:**
- `ArMode` (a Node in `main.gd`) decides per room whether passthrough is wanted, through one pure static function.
- It applies the decision: blend mode, transparent background, hiding the hub shell, fog off.
- It owns a black "dark" sphere around the head, driven by `set_wake`.

**Tech Stack:** Godot 4.7.2 GDScript, OpenXR, and the Meta OpenXR Vendors plugin 5.2.0 (already installed on `vr-ar`; the Gradle Quest build already includes `com.oculus.feature.PASSTHROUGH`).

**Spec:** `docs/superpowers/specs/2026-11-19-ar-passthrough-design.md`

## Global Constraints

- **The decision:** `ArMode.wants_passthrough(xr: bool, supported: bool, room: String) -> bool` returns true only when `xr`, `supported` and `room == "hub"` are all true.
- **`supported`** means the primary XR interface lists `XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND` in `get_supported_environment_blend_modes()`. Tests inject it with `var supported_override: int = -1` (-1 = ask the interface, 0 = false, 1 = true).
- **AR hub on:**
  - `interface.environment_blend_mode = XR_ENV_BLEND_MODE_ALPHA_BLEND`;
  - `get_viewport().transparent_bg = true`;
  - the environment background is a clear colour with alpha 0;
  - fog off;
  - every node in group `"room_shell"` hidden.
- **AR hub off (any other room, or not supported):** OPAQUE, `transparent_bg = false`, the environment and fog as the room's mood sets them, and the shell shown.
- **Room shell:** `world_builder.gd` puts the hub's walls, floor, ceiling, pillars, edge strips and wall `Label3D` text into group `"room_shell"`. The punch pads, the portal, the workout markers and anything with gameplay stay out of the group.
- **The dark:**
  - a `MeshInstance3D` sphere (radius 0.5, inverted faces or culling disabled, unlit black material, alpha transparency) parented to the player camera;
  - it is visible only while the AR hub is on, with alpha `1.0 - lerp(TitleDirector.DARK, 1.0, wake)`;
  - `main.set_wake(amount)` also calls `ar.set_dark(amount)`.
  - It must not hide the System windows. They render on top, so give the sphere `render_priority` below theirs, or have the windows skip the depth test; the builder picks and tests it.
- **Walking only:** stick movement in the XR hub is already off (`player_rig.gd:171` uses `not in_hub`). Keep it, and pin it with a test. Turning stays on.
- **Hooks:** `change_room(kind)` calls `ar.apply(kind)` after the world is built and the mood applied. Startup applies the hub.
- **Browser and desktop:** `xr` is false, so nothing changes. Web and desktop screenshots stay as today.
- Do not edit `tests/run_tests.gd` (172/0) or `tests/visual_playtest.gd` (9/0 windowed). `combat_tests` stays 53/0, and `system_tests` 0 failures.
- No Co-Authored-By or "Generated with" lines. Run `--import` after adding a `class_name` script.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **Room change while the title is dark** (reset, or the debug room commands). The dark sphere and the shell state must follow the new room. (Task 1 test.)
2. **Passthrough unsupported on an XR device.** The virtual hub shows, the shell is visible, and the wake uses lights only. (Task 1 test.)
3. **The dark sphere covering the System windows.** The title must stay readable at wake 0 in the AR hub. (Task 1 test on render order, plus the headset check.)
4. **Returning from a dungeon to the hub.** Passthrough comes back on and the shell is hidden again, including after the world rebuild. (Task 1 test.)
5. **Desktop and browser unchanged.** Nothing is hidden and no transparent background. (Task 1 test, plus the Task 2 web screenshot.)

---

### Task 1: ArMode, room shell, dark sphere

**Files:**
- Create: `scripts/system/ar_mode.gd`
- Modify: `scripts/world_builder.gd` (group tagging), `scripts/main.gd` (create, hooks, `set_wake`), `tests/system_tests.gd`

**Interfaces:**
- `class_name ArMode extends Node`:
  - `var game: Node`, `var supported_override: int = -1`, `var active := false`
  - `static func wants_passthrough(xr: bool, supported: bool, room: String) -> bool`
  - `func supported() -> bool`
  - `func apply(room: String) -> void`
  - `func set_dark(wake: float) -> void`
  - `var dark: MeshInstance3D`

- [ ] **Step 1: Write failing tests:**
  - the `wants_passthrough` truth table;
  - with `xr_enabled` true and `supported_override = 1` in the hub: `active`, the shell hidden, fog off, `transparent_bg`, and the dark visible with alpha about `1 - DARK` at wake 0 and 0 at wake 1;
  - `change_room("warren")`: not `active`, the shell (that room's) visible, the dark hidden;
  - back to the hub: active again with the shell hidden;
  - `supported_override = 0` in XR: the virtual hub (shell visible), the dark hidden, and the lights still scale with the wake;
  - desktop: never active and nothing hidden;
  - the XR hub `movement_input` stays zero with the stick pushed (simulated rig);
  - the title readable at wake 0 in the AR hub: the dark sphere draws before the System window (assert the chosen render-order setting).
  Set `xr_enabled` the way the existing XR tests do. Do not touch the real interface; when `supported_override >= 0`, `apply` only records the blend mode it would request in `var requested_blend_mode`.
- [ ] **Step 2: Run** them. Expected: they fail.
- [ ] **Step 3: Implement** it. Run `--import`.
- [ ] **Step 4: Run** the three suites. Expected: 0 failures, 172/0 and 53/0.
- [ ] **Step 5: Commit** "AR hub: passthrough in the hub, shell hidden, dark sphere follows the wake".

### Task 2: Builds, captures, docs

- [ ] **Step 1: Export** Quest Debug (Gradle; expect `com.oculus.feature.PASSTHROUGH` in the manifest, checked with `~/Library/Android/sdk/build-tools/36.1.0/aapt2 dump xmltree --file AndroidManifest.xml exports/awakening-quest.apk`) and Web. Both must exit 0 with no new errors.
- [ ] **Step 2: Capture** the desktop title and the hub after the wake, to confirm they are unchanged. Run `visual_playtest.gd` windowed. Expected: 9/0.
- [ ] **Step 3: Docs.** In `docs/how-to-run.md` add a short "AR on the Quest" note: the hub is your room, dungeons are VR, walking only in the hub, and the Gradle build needs the Android SDK and JDK 17 (already set up). Add one line to `README.md`.
- [ ] **Step 4: Commit** "AR hub: docs and build check".
