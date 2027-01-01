# RIFT OPS

Offline-first Android multiplayer arena shooter prototype built with **Godot 4.5.1 / GDScript**. One phone hosts an ENet UDP match; one other phone joins over the same Wi-Fi hotspot. No internet, cloud server, account, or external asset download is required at runtime.

> **Current source verification:** [Actions run 53197345602](https://github.com/tita-n/riftops/actions/runs/53197345602) passed at `4909f3dd889e761ed2a8cf48262065598436a9b6`: 411/411 unit/component checks, solo physics/rematch, three independent real-ENet pairs (movement, loadout/switch/combat, and bidirectional combat), Compatibility rendering, 16-asset validation, and arm64 APK export/package checks. See `docs/VALIDATION.md` and `docs/phase1/checkpoint-a.md` for exact evidence and limits. **Two physical phones have not been tested.**
>
> **Phase 0 Android download:** [RIFT OPS 0.1.0 prerelease](https://github.com/tita-n/riftops/releases/tag/riftops-android-prototype) — debug-signed prototype APK for arm64 Android 7.0+. This published release remains at `d1ba73a` with its legacy VX-9 12-round/34-damage/three-hit rules. It does **not** contain the current Checkpoint A candidate, which is verified but unpublished.

## Current development features

- Third-person, collision-backed 3D sci-fi arena with cover and four spawn points.
- CharacterBody3D movement, spring-arm camera, desktop controls and index-aware Android multi-touch controls. Normal/sprint/aim/crouch targets are 4.5/6.8/3.0/2.3 m/s, with jump, slide and cleanup regressions.
- Default AR-7 assault rifle: 27 damage, 650 RPM, 30-round magazine, 2.1 s reload, authoritative physics-ray hit detection, tracers and original synthesized audio. Four hits eliminate a 100-HP operative.
- Exactly two selectable weapon slots: one AR-7/VX-9 primary plus P-11. Menu persistence, host switching/equip, reload cancellation, independent ammunition/timers and owner-only holstered snapshots have unit, scene and real-ENet coverage. Distinct final models/audio and some cadence/reload gates remain open.
- Camera-selected aim points followed by host-derived muzzle/cover evaluation. Client-supplied shot origins are not trusted; ordinary cover blocks damage and embedded muzzles reject the shot before ammo or cooldown consumption.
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
| Switch | SWITCH touch button — primary ↔ P-11 | Tab — primary ↔ P-11 |
| Menu | II / Escape | Escape |

Choose AR-7 or VX-9 as the primary in the deployment menu; P-11 is always the sidearm. The host authoritative switch applies the weapon's equip time, cancels the outgoing reload, and preserves slot ammunition/fire schedules. The imported operator presentation still uses the AR-7 weapon model, so functional selection is not a claim of distinct final weapon art.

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

The checks cover deterministic rules and packet validation, shared weapon definitions/isolated slot state, cadence/reload/semi-automatic behavior, additive snapshots, simultaneous touch inputs, responsive menu/HUD geometry, real solo physics raycasts/respawn/match completion/rematch, and Checkpoint A camera/muzzle/cover cases. **Three two-process ENet loopback pairs** use the actual menu/Main session path for independent movement, loadout/switch/reload/combat, and bidirectional AR-7 combat. Render smoke captures menu/live-combat frames, asserts the first combat hit, and emits bounded review previews using the Compatibility renderer. Logs, screenshots and JUnit XML are written to the ignored `build/` directory. See [build/export instructions](docs/BUILDING.md) and [architecture](docs/ARCHITECTURE.md).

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
- [Checkpoint A acceptance and exact evidence](docs/phase1/checkpoint-a.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Physical-device checklist](docs/DEVICE_TESTING.md)
- [Phase 1 progress](docs/phase1/progress.md), [acceptance matrix](docs/phase1/acceptance-matrix.md) and [P1.4 proof history](docs/phase1/milestone-p1.4.md)

The original checkout contained only a placeholder README; no separate supplied design documents were present. The derived specification and this limitation are recorded explicitly rather than inventing missing product decisions.
