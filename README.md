# Raytraced Room Lights

Turn light arriving at the player into directional Philips Hue Entertainment colours. A single Windows Rust app handles pairing, lamp placement, smoothing and streaming. Try it in a walkable Godot light lab before building a game.

![Amber, crimson and ice stations in the Light Lab](demo/gallery.png)

## Try the gallery

Use Windows x64, stable Rust with the MSVC toolchain, Visual Studio C++ Build Tools and [Godot 4.5.1](https://godotengine.org/). In PowerShell from this folder run

```powershell
cargo test --release --locked
cargo build --release --locked
.\target\release\room-lights.exe demo
```

Open `demo/project.godot` in Godot and press F5. The terminal shows six virtual lamps in left, right, front, back, up and down order. Walk with WASD, click to look around or use the arrows. Esc releases the mouse or exits. Keys 1–5 jump to amber overhead, crimson left, ice right, white overhead and darkness. At station 2 turn around to move red to the opposite side. Looking up keeps the room level. Launch Godot with `--path demo -- --tour` for an automatic pass.

Edit the lights under Sources in the scene. The demo projects their colour, energy, range and direction analytically. Reflections, shadows, guide strips and fog are visual only. Game integrations sample the renderer directly. Godot is optional for games.

## Play with the light

Start at station 5 in darkness. Try a delayed burst and turn around before it blooms. Continue through the labelled gates for a sweeping overhead beam (6), three moving orbs (7), a flickering flame (8), glowing paint (9) and a heartbeat (0). Each effect starts when you enter and clears when you leave. Press B or C to clear it early. These rooms include flashes and flicker.

| Xbox | Keyboard | Effect |
| --- | --- | --- |
| Left / right sticks | WASD / click and move mouse | Move / look |
| D-pad left or right | 1–9, 0 | Enter a room |
| RT | F | Short warm flash ahead |
| LT | G | Delayed coloured burst behind you |
| A | P | Leave a glowing patch on the floor |
| X | L | Cyan beam sweeps past your head |
| Y | M | Toggle three orbiting lights |
| LB | V | Toggle a flickering flame |
| RB | H | Toggle a low-health double heartbeat |
| B | C | Clear all effects |
| Menu | Esc | Exit, or release captured mouse first with Esc |

The first connected controller is used. Triggers fire once per squeeze. The optional effects include flashes and flicker. To run the automatic sequence, use `godot --path demo -- --showcase`. To check the controls and emitted lighting data with simulated input, stop the reader and run `godot --headless --path demo --script check.gd`.

## Windows tray and ambient light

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
