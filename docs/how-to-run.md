# How to run Project5 (Mac and Quest quick guide)

The [README](../README.md) is the full guide: browser build, controls, test walkthrough and the PowerShell launcher (Windows). This page is the short version for a **Mac**, plus how to see the **art walkthrough**.

## The game, on a computer

1. Install **Godot 4.7.2** (standard build, not .NET) from [godotengine.org](https://godotengine.org/download).
2. Get the repo: `git clone https://github.com/Shartley/Project5.git` (or `git pull`).
3. Open Godot, click **Import**, choose `project.godot`, then **Import & Edit**. The first import takes a minute or two.
4. Press **Run Project** (▶ at the top right), or **Cmd+B** on a Mac (**F5** on Windows).
5. The game opens on the AWAKENING title card: press any button to enter the training hall (six lessons) and the practice dungeon, which fade to white and wake you in the room (Status first, then the Daily Quest); **SKIP OPENING** on the card goes straight to the wake. Progress saves on its own; after the first run the card shows **CONTINUE** and **NEW GAME**. Controls are in the README; **F1** opens the test panel. **Tab** (**B** in VR; hold B to pause) opens the floating Status window.
6. After the Status window closes, the **Daily Quest** System window opens ahead of you; **Accept** starts the workout. The pause menu's **Daily Quest** button reopens it.
7. When the portals open after the workout, the **Gate alert** System window announces the gate; **OK** (or E, Enter, Esc) dismisses it.
8. When the Daily Quest is done a **gate** opens in the room: walk in, or press A near it. Clear Room 1 and Room 2, then fight the **GOBLIN CHIEF**: a big goblin with a long HP bar. Its heavy attack shows a red ring on the floor and takes 0.9 s; parry it (dagger up near your head, grip held) or lean, duck or teleport out of the ring. The first time, time slows to show you. Its death shows **GATE CLEARED** and opens an exit portal back to your room.
9. Level up or clear the Goblin Warren and a small **LEVEL UP** or **GATE CLEARED** System notice floats off to the side for a few seconds; it needs no input.

**Controls in the headset:** with only your right controller, the stick walks up and down and a sideways flick turns; hold the grip and push forward to teleport; grip picks up and blocks; A interacts and enters the gate. With hands and no controllers, pinch to select and pick up, close your hand to block, and palm up and pinch for the pause menu.

## The art walkthrough

A free-roam look at the Goblin Warren's Black Hall: goblins, the gate portal and the two daggers in your hands. Nothing attacks; it only shows the art.

1. In Godot's FileSystem panel, open `assets/preview/walkthrough.tscn`.
2. Press **Run Current Scene** (the clapperboard ▶ at the top right), or **Cmd+R** on a Mac (**F6** on Windows).
3. **WASD** to move, **mouse** to look, **Shift** to walk faster, **Esc** to free the mouse.

## In a Meta Quest, from Windows (Quest Link)

The fastest way to play in the headset: the game runs on the PC and streams to the Quest.

1. Install the **Meta Quest Link** app on the PC, connect the Quest with a Link cable or **Air Link**, and turn on Link in the headset. Meta Quest Link must be the active OpenXR runtime (Quest Link app: **Settings → General → OpenXR Runtime**).
2. From the repository folder, run `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run.ps1 -Mode XR`.
3. In the headset: **Menu** pauses, **X** opens Status. Pick **Armory**, reach down to the weapon shelf and squeeze the **right grip** on a hilt to take a sword. Then **Training** (from the pause menu) gives you a Goblin to swing at.

Quick checklist before calling a weapon "done" in VR:

- The sword points where the controller points, with the hilt in your palm. If you want it angled differently, change `vr_grip_rotation_degrees` in `resources/weapons/<weapon>.tres` (for example `Vector3(-20, 0, 0)` tilts the blade down 20°).
- The Mana Bow sits in your left hand. Put your right hand on the string, squeeze the trigger, pull back and let go: an arrow flies along the line from your hand through the bow and costs 2 MP.
- A fast swing shows a damage number and buzzes the controller; waving slowly does nothing.
- Holding the blade in a Goblin's swing blocks it; a sharp strike on its club just before impact shows **[Perfect.]**.
- Below 30% HP the edge of your view glows red.

If OpenXR cannot start, the game says so and falls back to keyboard and mouse.

## In a Meta Quest, from a Mac

Quest Link does not exist on a Mac, so the game is installed onto the headset as an app.

**One-time setup on the Mac**

1. Java 17: `brew install --cask temurin@17`
2. [Android Studio](https://developer.android.com/studio). Open it once, then **Settings → Languages & Frameworks → Android SDK** and install the packages listed in [Godot's Android guide](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html) (SDK Platform 35, Build-Tools 35.0.1, Platform-Tools, Command-line Tools, NDK, CMake).
3. In Godot: **Godot → Editor Settings → Export → Android**
   - **Java SDK Path:** `/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home`
   - **Android SDK Path:** `/Users/<you>/Library/Android/sdk`
4. In Godot: **Editor → Manage Export Templates → Download and Install** (about 1 GB).

**One-time setup on the headset**

5. In the **Meta Horizon** phone app: **Menu → Devices →** your Quest **→ Headset settings → Developer Mode → On** (Meta asks for a free developer account the first time).
6. Plug the Quest into the Mac with a USB-C **data** cable, put it on, and accept **Allow USB debugging** (tick **Always allow**).

**Run it**

7. **Project → Export…** and check the **Quest Debug** preset shows no red errors. Close the window.
8. Click **Remote Deploy** at the top right (the Android icon) and choose the Quest. Godot builds the app, installs it and starts it. Quest controls are in the README.

Later, open it from the headset with **Library → Unknown Sources → Project5**.

## AR on the Quest

On the Quest the hub is passthrough: you see your own room, with the System windows, punch pads and gate portal floating in it. Dungeons and the other rooms are fully VR. In the hub you move only by walking around your room (the stick does not walk you, though it still turns you); in dungeons the stick moves you as before. The opening wakes you into your room at full brightness. Desktop and the browser are unchanged. The Quest build is a Gradle build, so it needs the Android SDK and JDK 17 from the setup above.

## If something goes wrong

- **"Could not install to device":** uninstall the old copy on the headset (**Library → Unknown Sources**) and deploy again.
- **The Quest is not in the Remote Deploy list:** replug the cable, accept USB debugging again, and make sure the cable carries data.
- **Export errors about the SDK or Java:** recheck the two paths in step 3; the Export window names what is missing.
