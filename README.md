# RIFT OPS

Offline-first Android multiplayer arena shooter prototype built with **Godot 4.5.1 / GDScript**. One phone hosts an ENet UDP match; one other phone joins over the same Wi-Fi hotspot. No internet, cloud server, account, or external asset download is required at runtime.

> **Current source verification:** [Actions run 52179040716](https://github.com/tita-n/riftops/actions/runs/52179040716) passed at `952a3f5e96b8c263d5eefe44a64b95e6597f3e71`: 349/349 unit/component checks, solo physics/rematch, bidirectional real-ENet combat and independent movement, Compatibility rendering, 16-asset validation, and arm64 APK export/package checks. See `docs/VALIDATION.md` and `docs/phase1/milestone-p1.4.md` for exact evidence and limits. **Two physical phones have not been tested.**
>
> **Phase 0 Android download:** [RIFT OPS 0.1.0 prerelease](https://github.com/tita-n/riftops/releases/tag/riftops-android-prototype) — debug-signed prototype APK for arm64 Android 7.0+. This published release remains at `d1ba73a` with its legacy VX-9 12-round/34-damage/three-hit rules. It does **not** contain the current AR-7 P1.4 candidate, which is verified but unpublished.

## Current development features

- Third-person, collision-backed 3D sci-fi arena with cover and four spawn points.
- CharacterBody3D movement, spring-arm camera, desktop controls and index-aware Android multi-touch controls. Normal/sprint/aim/crouch targets are 4.5/6.8/3.0/2.3 m/s, with jump, slide and cleanup regressions.
- Default AR-7 assault rifle: 27 damage, 650 RPM, 30-round magazine, 2.1 s reload, authoritative physics-ray hit detection, tracers and original synthesized audio. Four hits eliminate a 100-HP operative.
- Shared AR-7/VX-9/P-11 definitions and isolated runtime-state primitives. VX-9/P-11 have data/state/component coverage but are not yet player-selectable or visually/audio complete.
- Health, 2.5 s respawn and 1.5 s respawn protection.
- Kill/death score tracking; first to 5 or highest score at 03:00 wins; result and rematch flow.
- Two-player ENet LAN (host + one client), host-authoritative movement/combat, protocol v2, 30 Hz client input and 20 Hz snapshots.
- Offline solo mode with a bot for development and single-phone testing.
- Arm64 Android export preset (API 24 minimum / API 35 target), Compatibility renderer and original launcher icons.

## Quick start

1. Open `project.godot` with the standard (non-.NET) **Godot 4.5.1** editor and press F6/F5.
2. Choose **SOLO TRAINING** for the complete offline loop. Current source uses the AR-7/four-hit rules above; the published Phase 0 APK uses its original VX-9/three-hit rules.
3. For LAN, enable a hotspot on phone A and connect phone B to it. Host on A and read the **detected IPv4 candidate(s)** on its waiting screen (or use Android's hotspot details if none appear). On B enter that numeric address and UDP port `4757`, then join. Scroll the deployment page if a button is below the visible area. See [physical-device instructions](docs/DEVICE_TESTING.md).

### Controls

| Action | Android | Desktop |
|---|---|---|
| Move | Left touch stick | WASD / arrows |
| Look | Drag right side | Mouse |
| Fire | FIRE touch button | Left mouse / Space |
| Reload | RELOAD touch button | R |
| Sprint | SPRINT touch button | Shift |
| Jump | JUMP touch button | J |
| Crouch | CROUCH touch button | C / Ctrl |
| Slide | SLIDE touch button | V |
| Aim | AIM touch button | Q |
| Switch | SWITCH touch button — input only | Tab — input only |
| Menu | II / Escape | Escape |

**Weapon selection is not implemented yet.** Switch input is validated/transported but intentionally ignored; it does not change the active AR-7. Any future selection behavior requires an explicit/versioned slice.

## Development and verification

```sh
# Import and run all automated checks with Godot on PATH
bash tools/run_checks.sh godot

# Optional real OpenGL render evidence (requires Xvfb and xauth)
bash tools/run_render_smoke.sh godot

# Run the game
godot --path .

# Regenerate original audio/icons (Python standard library only)
python3 tools/generate_assets.py
```

The checks cover deterministic rules and packet validation, shared weapon definitions/isolated runtime state, cadence/reload/semi-automatic behavior, additive snapshots, simultaneous touch inputs, responsive menu/HUD geometry, real solo physics raycasts/respawn/match completion/rematch, and **two-process ENet loopback matches through the actual menu/Main session path with combat in both directions plus independent movement**. Render smoke captures menu/live-combat frames and bounded review previews using the Compatibility renderer. Logs, screenshots and JUnit XML are written to the ignored `build/` directory. See [build/export instructions](docs/BUILDING.md) and [architecture](docs/ARCHITECTURE.md).

## Project map

- `scripts/core/` — deterministic match rules, player state, shared weapon definitions/runtime and defensive wire validation.
- `scripts/game/` — host/client adapter, arena, operative controller and effects.
- `scripts/ui/` — deployment menu and multi-touch combat HUD.
- `scenes/` — Godot scene entry points; primitive meshes are constructed in GDScript.
- `assets/` — original procedural icons, character/weapon assets and WAV effects.
- `tests/` — unit/component, solo scene, real two-process LAN and rendered-frame tests.
- `tools/` — reproducible asset generation and headless/render check runners.
- `.github/workflows/android.yml` — pinned engine/SDK/NDK test and signed-APK pipeline.

## Documentation

- [Derived product specification and current overlay](docs/PRODUCT_SPEC.md)
- [Technical architecture](docs/ARCHITECTURE.md)
- [Fedora/build/export guide](docs/BUILDING.md)
- [Validation evidence](docs/VALIDATION.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Physical-device checklist](docs/DEVICE_TESTING.md)
- [Phase 1 progress](docs/phase1/progress.md), [acceptance matrix](docs/phase1/acceptance-matrix.md) and [P1.4 partial proof](docs/phase1/milestone-p1.4.md)

The original checkout contained only a placeholder README; no separate supplied design documents were present. The derived specification and this limitation are recorded explicitly rather than inventing missing product decisions.
