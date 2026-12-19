# RIFT OPS

Offline-first Android multiplayer arena shooter prototype built with **Godot 4.5.1 / GDScript**. One phone hosts an ENet UDP match; one other phone joins over the same Wi-Fi hotspot. No internet, cloud server, account, or external asset download is required at runtime.

> **Verification status:** this is an implementation checkpoint. Consult the latest [Actions run](https://github.com/tita-n/riftops/actions/workflows/android.yml) and `docs/VALIDATION.md` for actual test/build evidence. Physical-device testing has not been performed in the sandbox.

## Milestone features

- Third-person, collision-backed 3D sci-fi arena with cover and four spawn points.
- CharacterBody3D movement, spring-arm camera, desktop controls and index-aware Android multi-touch controls.
- VX-9 pulse rifle: 12-round magazine, authoritative fire interval/reload, physics-ray hit detection, tracers and original synthesized audio.
- Health, 34 damage per hit, three-hit eliminations, 2.5 s respawn and 1.5 s respawn protection.
- Kill/death score tracking; first to 5 or highest score at 03:00 wins; result and rematch flow.
- Two-player ENet LAN (host + one client), host-authoritative movement/combat, 30 Hz client input and 20 Hz snapshots.
- Offline solo mode with a bot for development and single-phone testing.
- Arm64 Android export preset (API 24 minimum / API 35 target), Compatibility renderer and original launcher icons.

## Quick start

1. Open `project.godot` with the standard (non-.NET) **Godot 4.5.1** editor and press F6/F5.
2. Choose **SOLO TRAINING** for the complete offline loop.
3. For LAN, enable a hotspot on phone A and connect phone B to it. Host on A; on B enter A's **numeric hotspot IPv4 address** and UDP port `4757`, then join. See [physical-device instructions](docs/DEVICE_TESTING.md).

### Controls

| Action | Android | Desktop |
|---|---|---|
| Move | Left touch stick | WASD / arrows |
| Aim | Drag right side | Mouse |
| Fire | FIRE touch button | Left mouse / Space |
| Reload | RELOAD touch button | R |
| Menu | II / Escape | Escape |

## Development and verification

```sh
# Import and run all automated checks with Godot on PATH
bash tools/run_checks.sh godot

# Run the game
 godot --path .

# Regenerate original audio/icons (Python standard library only)
python3 tools/generate_assets.py
```

The checks cover deterministic rules and packet validation, resource parsing, simultaneous touch inputs, real solo physics raycasts/respawn/match completion, and a **two-process ENet loopback match**. Logs and JUnit XML are written to the ignored `build/` directory. See [build/export instructions](docs/BUILDING.md) and [architecture](docs/ARCHITECTURE.md).

## Project map

- `scripts/core/` — deterministic match rules, player state and defensive wire validation.
- `scripts/game/` — host/client adapter, arena, operative controller and effects.
- `scripts/ui/` — deployment menu and multi-touch combat HUD.
- `scenes/` — Godot scene entry points; primitive meshes are constructed in GDScript.
- `assets/` — original procedural icons and WAV effects.
- `tests/` — unit/component, solo scene and real two-process LAN tests.
- `tools/` — reproducible asset generation and check runners.
- `.github/workflows/android.yml` — pinned engine/SDK/NDK test and signed-APK pipeline.

## Documentation

- [Derived product specification](docs/PRODUCT_SPEC.md)
- [Technical architecture](docs/ARCHITECTURE.md)
- [Fedora/build/export guide](docs/BUILDING.md)
- [Validation evidence](docs/VALIDATION.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Physical-device checklist](docs/DEVICE_TESTING.md)

The original checkout contained only a placeholder README; no separate supplied design documents were present. The derived specification and this limitation are recorded explicitly rather than inventing missing product decisions.
