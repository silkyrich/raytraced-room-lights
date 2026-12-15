# Raytraced Room Lights

Turn light arriving at the player into directional Philips Hue Entertainment colours. A single Windows Rust app handles pairing, lamp placement, smoothing and streaming. Try it in a walkable Godot light lab before building a game.

![Red, green and blue beams intersect on the Chroma screen](demo/gallery.png)

## Try the gallery

Use Windows x64, stable Rust with the MSVC toolchain, Visual Studio C++ Build Tools and [Godot 4.5.1](https://godotengine.org/). In PowerShell from this folder run

```powershell
cargo test --release --locked
cargo build --release --locked
.\target\release\room-lights.exe demo
```

Open `demo/project.godot` in Godot and press F5. Walk through the right gate for the next room or the left gate to go back. The optional light meter previews the incoming light along six axes before real lamp placement, brightness and calibration. Use `godot --path demo -- --tour` for a five-second visit to each room. Several rooms and optional effects contain flashes, flicker or sudden changes in brightness.

## Ten experiments

1. **Chroma** — Stand on the centre mark with all beams on. Your shadow blocks green, leaving magenta on the screen. Turn around to face the green projector, or step sideways to see the three shafts cross. Switch beams to see what each lens contributes.
2. **Borrowed light** — Keep the spotlight white and change the material from vermilion to neutral, blue, jade and ochre. Turn around and follow the reflection behind you.
3. **Firefly** — Centre the firefly for one second. Use the room glow to find where it went and catch it five times.
4. **Echo lake** — Your footsteps launch expanding rings of light. Stop and wait for their colours to return.
5. **Afterimage** — Begin in darkness. Start a turquoise disc and see what happens when it turns neutral grey.
6. **Laser harp** — Walk through nine strings to play a pentatonic scale in colour. The room action plays the sequence.
7. **Orrery** — Watch three sources trade places and rise above the rotating rings.
8. **Cinders** — Turn away from the fire and locate its flicker behind you.
9. **Pigment** — Paint a path and retrace your steps through the overlapping colours.
10. **Pulse** — Compare the double heartbeat against the wall. The adjustable timing is described below.

![Projectors casting visible beams from the side](demo/projectors.png)

![Coloured wavefronts on Echo lake](demo/echo.png)

### How the light reaches the room

Chroma and Borrowed light evaluate a single diffuse bounce using 792 wall samples. Direct light reaches the probe only within an active projector cone. Chroma weights the patch opposite the viewer more heavily so a small shadow stays visible on room lights. The screen shader and CPU model share beam geometry, sphere and player shadows, and wall colour. The CPU weights reflected light by patch area, angle and distance, then projects it into the same directional format as the game renderers. The other rooms use analytic lights or sampled wavefronts. Decorative trim, fog and distant scenery are visual only. This is an approximation designed for repeatable experiments. No camera is required.

### Controls

| Xbox | Keyboard | Effect |
| --- | --- | --- |
| Left / right sticks | WASD / click and move mouse | Move / look |
| D-pad left or right | 1–9, 0 | Enter a room |
| D-pad up | E | Use the room's special action where available |
| D-pad down | Tab | Toggle the control guide |
| View | Q | Toggle the six-direction light meter |
| Right stick click | F11 | Toggle fullscreen |
| RT | F | Short warm flash ahead |
| LT | G | Delayed coloured burst behind you |
| A | P | Leave a glowing patch on the floor |
| X | L | Cyan beam sweeps past your head |
| Y | M | Toggle three orbiting lights |
| LB | V | Toggle a flickering flame |
| RB | H | Toggle a low-health double heartbeat |
| B | C | Clear optional effects |
| Menu | Esc | Exit, or release captured mouse first with Esc |

The first connected controller is used. Triggers fire once per squeeze. The optional effects include flashes and flicker. To run the automatic sequence, use `godot --path demo -- --showcase`. To check the controls and emitted lighting data with simulated input, run `godot --headless --path demo --script check.gd`.

## Windows tray and ambient light

The Doom and Half-Life repositories include a `play.ps1` launcher. Each selects its game in the running tray or starts the tray if needed. Exit an older tray once after updating. The current tray keeps its own configuration when switching modes. The reader waits for fresh game data before requesting Hue.

Game lighting tracks large changes in colour even when brightness stays constant. Small shifts and dim signals retain smoothing. The optional game event layer directs shot flashes towards the front, leaving more of the ambient colour behind you.

After building and pairing, run `./tray.ps1 -Godot "C:\path\to\Godot.exe"` in Windows PowerShell. The three-dot icon starts in Off mode. Select a game to wait for its input, Light Lab to launch the gallery, or Three orbs for standalone ambient lighting. Off stops the reader and releases the entertainment area. It leaves the gallery open. Exit removes the tray icon. The tray does not change startup settings or stop other sync programs.

Use `-Reader` and `-ConfigDir` for custom paths. The Rust CLI also supports `room-lights.exe orbit --live` without Godot. Omit `--live` for a console preview.

The demo and orbit use direct projection. Games retain temporal filtering for noisy samples. The scripted heartbeat starts its wall cue ahead of its visual overlay. In Godot project settings, adjust `room_lights/heartbeat_lead_ms` (default 80) for your room. Set it to zero to compare without a lead. This is a timing offset for one effect, not a general reduction in device latency. Use `godot --path demo -- --pulse-test` for a 12.5-second run.

## Use your own lights

Experimental Rust port. The game patches have been used with an earlier reader. The new Rust DTLS path still needs testing with physical lamps. The experience includes sudden brightness changes and flashes.

1. Set up an Entertainment area in Hue. Stop other sync apps. Use a trusted private LAN only. The setup requests accept the bridge's private HTTPS certificate without verifying it. Keep `stream.json` private. Run commands from the same folder each time.
2. Press the bridge link button, then run `.\target\release\room-lights.exe pair BRIDGE_IP` with its private IPv4 address. This saves credentials and lists areas. Rerunning reuses the saved key.
3. Run `Copy-Item config.example.json config.json` once. Paste your area UUID into `area`. Start with low `brightness` (0–1).
4. Start the gallery and run `.\target\release\room-lights.exe demo --live`. Ctrl+C requests a clean stop. A stalled input fades to black after about 300 ms and exits about two seconds later. Restart the reader after long loading screens.

Channel IDs print in ascending order. In that order, `positions` accepts vectors such as `[[-1,0,0],null,[0,0,1]]` for left, bridge default and overhead. `gains` accepts multipliers from 0 to 1. Restart after edits. Only the selected mode with `--live` streams. `bench` times projection and effects for nine channels, excluding capture, rendering and network delivery.

## Pick a game

| Source | Reader mode | Input |
| --- | --- | --- |
| [Doom RT](https://github.com/silkyrich/doom-rt-room-lights) | `doom` | RTGL and optional engine events |
| [Quake II RTX](https://github.com/silkyrich/quake-rtx-room-lights) | `quake` | Visible emitters and dynamic lights via GameLightsQuakeProbe3 |
| [Half-Life RT](https://github.com/silkyrich/half-life-rt-room-lights) | `hl1` | RayTracedGL1 and optional engine events |
| [RTX Remix](https://github.com/silkyrich/rtx-remix-room-lights) | `remix` | Half-Life 2 RTX demo, experimental Portal guides |

Install this app once and build only the relevant adapter. Run one patched game at a time in the same Windows desktop session. The modes select exposure and events. They all read the same mapping and cannot distinguish two simultaneous games. Game data, vendor runtimes and bridge credentials are excluded.

## Interface for contributors

`GameLightsRtProbe3` is 216 little-endian bytes. Windows games use named shared memory. Demo mode alone listens on UDP 127.0.0.1 port 39816 and accepts the same layout from local processes.

| Byte offset | Field |
| --- | --- |
| 0 | u32 changing sequence |
| 4 | f32 frame |
| 8 | 3 f32 mean linear RGB |
| 20 | 16 consecutive RGB triples of f32 real spherical harmonic coefficients |
| 212 | u32 ray count, zero for analytical demo |

Use +X right, +Y forward, +Z up. See `src/light.rs` for basis order. A fresh all-zero field means darkness. The reader rejects non-finite coefficients and checks two snapshots for consistency. Legacy mappings lack atomic frame commits. Optional `GameLightsDoomProbe2` carries 52 four-byte words, with event indices documented by `src/input.rs` and the engine patches. New incompatible layouts should use a new mapping name. No shared Git history or library linkage is required.
