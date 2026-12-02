# AR passthrough hub: design

Status: approved by Rickey, 2026-11-19. A short design for one step.

## Intent

In the anime, the System reaches the hero in his own room. On the Quest, the hub should be **your real room**, seen through passthrough. The System windows float in it: the title, the Daily Quest, and later the Status window and gate alert. Stepping through the portal takes you into a full-VR dungeon, and coming back puts you home again.

## What it does

- **On the Quest, the hub is passthrough** whenever the headset supports it.
  - The virtual hub's shell (walls, floor, ceiling, pillars, wall text, fog) is hidden.
  - The game objects stay: the punch pads, the portal and the workout markers.
  - If passthrough is unavailable, the virtual hub shows as today.
- **Dungeons, Training and the Penalty Zone are full VR.** Entering one turns passthrough off and the room's virtual shell on. Returning to the hub turns passthrough back on.
- **The wake works in AR too.** The title's "dark room" becomes passthrough darkened by a black sphere around your head, which fades out with the same 0–1 wake value that lights the virtual hub.
- **On the computer and in the browser,** nothing changes: the virtual hub stands in for your room. The rules are the same, so the flow matches.

## How (decided)

- **Passthrough:** Meta's Godot OpenXR Vendors plugin 5.2.0 (installed), with the Quest export on Gradle and the Meta plugin's passthrough feature set to "optional". In the hub the game asks OpenXR for the alpha-blend environment mode and a transparent background. Everywhere else it asks for opaque.
- **The room shell** is tagged when the world is built (a "room_shell" group), so AR can hide it without knowing what each room contains.
- **The dark** is one sphere around the head with an unlit black material. Its alpha is `1 - wake`, scaled the same way as the virtual lights.
- **The decision is one small pure function:** AR hub = XR on, passthrough supported, and in the hub. It can be tested without a headset.

## Approaches

| Approach | Trade-off | Decision |
| --- | --- | --- |
| Meta plugin + alpha-blend environment mode (native Quest app) | Official route. It also unlocks hand tracking and room data (your walls) later. Needs the Gradle build. | **Chosen** |
| WebXR immersive-ar in the Quest browser | No plugin or Gradle, but slower, has fewer Meta features, and isn't the app we ship | Rejected |
| Dim passthrough with Meta's brightness filter instead of a sphere | Truer to the camera, but Meta-only and can't be tested on desktop | Rejected for now |

## Decided by Rickey

- **Walking only in the AR hub.** Stick movement is off there, and the stick still turns. Stick movement works as normal in VR rooms.

## Not in this step

- Placing the portal on your real wall (Meta room data). That's the gate-alert step.
- Hand tracking.
- An in-game "real or virtual room" setting.

## How we know it works

- Headless tests: the AR-hub decision; the shell is hidden and the fog is off in the AR hub; the blend mode requested per room; the dark sphere's alpha follows the wake; and the shell comes back in dungeons.
- The Quest build succeeds with Gradle and the plugin. The web build still works with the plugin excluded.
- In the headset: the title floats in your room, the room darkens and brightens at the wake, the Daily Quest floats in your room, the portal leads to a full-VR dungeon, and coming back returns you to passthrough.
