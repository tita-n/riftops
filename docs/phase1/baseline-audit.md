# Phase 1 P1.0 — repository audit and reproducible baseline

## Status

**P1.0 COMPLETE — baseline reproduced; no production gameplay changed for this audit.**  
Baseline/development commit: `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`  
Published Phase 0 release commit: `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`  
Original empty-checkout commit/default branch: `e59ee4b178c33cc549f23b218b690352d3c679e2` / `main`  
Active development branch: `arena/ef4f8f81-riftops` (fixed for this execution session)

## 1. Repository identity and state

| Item | Verified finding |
|---|---|
| Repository | `https://github.com/tita-n/riftops`, public, `tita-n/riftops` |
| Default branch | `main` at `e59ee4b178c33cc549f23b218b690352d3c679e2` |
| Relevant remote branches | `main`; `arena/ef4f8f81-riftops` at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1` |
| Current branch/commit | `arena/ef4f8f81-riftops` at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1` |
| Working tree | Clean after the baseline ref reconciliation described below; no active source difference from the release commit |
| Latest prototype release | `riftops-android-prototype`, prerelease, tag and `targetCommitish` both `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1` |
| Phase 0 artifacts | Existing APK, SHA-256, logs, XML and two PNGs were inspected read-only and were not modified |
| Engine | Godot **4.5.1 stable**, Standard/GDScript, Compatibility renderer; no upgrade or engine migration |
| Android | Preset `Android`; package `org.riftops.prototype`; version `0.1.0`/`1`; arm64; minimum API 24/target 35 |
| Repository instructions | No `AGENTS.md`, `CLAUDE.md`, or additional agent-instruction files found |
| Design history | Original checkout contained only a placeholder README. Current `docs/PRODUCT_SPEC.md` is explicitly derived from the Phase 0 assignment; the new Phase 1 directive is the governing target specification |

### Checkout reconciliation (no source change)

At the start of this assignment the local shallow checkout reported `HEAD=e59ee4b` with the implementation present as uncommitted files, while the remote branch and release were at `d1ba73a`. A byte-for-byte comparison found **52/52 files identical** to a `git archive` of remote `d1ba73a`, with no changed, missing, or extra source files and no staged edits. The current branch ref was therefore fast-forwarded to its existing remote commit and the index refreshed without changing file contents. No reset, clean, force-push, branch switch, or overwrite of unique work occurred.

## 2. Environment and available tools

| Capability | Local sandbox | CI |
|---|---|---|
| OS / architecture | Debian 12 x86_64, 2 CPU, 3.8 GiB RAM | `ubuntu-latest` |
| Godot | Not installed; `godot --version` unavailable | Pinned 4.5.1 stable downloaded/cache-restored; baseline import/export ran |
| Java/Android | No Java, sdkmanager, adb, emulator, SDK or local export templates | Java 17, SDK 35, build-tools 35.0.0, NDK 28.1.13356709 and `android_source.zip` available through the existing workflow |
| Rendering | No local Godot or Xvfb | Xvfb + Mesa software OpenGL produced real 960×540 PNGs; this is not an Android GPU test |
| Asset processing | Python 3.11 stdlib, ImageMagick `convert`, Node/npm | Same basic tools plus Godot importers |
| Unavailable locally | Blender/`bpy`, FFmpeg, PIL, numpy, trimesh, pygltflib, scipy, PyYAML | Not required by the baseline |
| Physical devices | None | None; physical Android/hotspot/thermal validation remains blocked |
| Evidence download | GitHub release/artifact storage returns `EOF` in bash | Job annotations and artifact metadata are readable; direct screenshot review in this sandbox is blocked |

## 3. Existing entry points

- Application: `project.godot` → `scenes/main.tscn` → `scripts/main.gd`.
- Configuration/input: sole autoload `GameConfig` in `scripts/autoload/game_config.gd`.
- Gameplay scene: `scenes/game.tscn`; actor: `scenes/player.tscn`; arena/effects/HUD/menu scenes under `scenes/`.
- Headless checks: `bash tools/run_checks.sh /path/to/godot`.
- Independent ENet processes: invoked by `tools/run_checks.sh` through `bash tools/run_lan_tests.sh /path/to/godot`.
- Rendered checks: `bash tools/run_render_smoke.sh /path/to/godot` (requires Xvfb/xauth).
- Original icons/audio: `python3 tools/generate_assets.py`.
- CI: `.github/workflows/android.yml`, workflow ID `460803131`; import, unit/component, solo, menu, two-process ENet, Xvfb render, Android export, signature/package/ABI/permission checks and artifacts.
- Android export: `godot --headless --path <root> --export-debug Android <output.apk>` after installing the pinned Gradle source template.

## 4. Actual architecture and ownership

```text
project.godot
  └─ GameConfig autoload: session selection, callsign/LAN settings, keyboard map
  └─ scenes/main.tscn / scripts/main.gd : menu + ENet peer + session lifetime
       ├─ scripts/ui/main_menu.gd : Solo/Host/Join signals and connection fields
       └─ scenes/game.tscn / scripts/game/game.gd : session adapter
            ├─ scripts/core/match_rules.gd : phase, timers, weapon rule, damage, score
            ├─ scripts/core/player_state.gd : mutable player state + snapshot DTO
            ├─ scripts/core/protocol.gd : constants and input validation
            ├─ scripts/game/player.gd : motor + primitive model + camera + visuals
            ├─ scripts/game/arena.gd : primitive environment + static collision
            ├─ scripts/game/effects.gd : transient meshes/tweens + audio players
            └─ scripts/ui/hud.gd : touch/desktop input + combat UI + results

Client input ──submit_input (unreliable)──> host RiftGame / MatchRules
Host state   ──receive_snapshot (unreliable, 20 Hz)──> client PlayerState mirrors
Host events  ──receive_event (reliable)──> local presentation only
```

| Responsibility | Actual owner | Boundary finding |
|---|---|---|
| Menu and session lifetime | `scripts/main.gd`: `_start_session`, `_close_game` | Clear owner for peer creation/close and game removal; direct application quit does not call `_close_game` explicitly |
| Session/settings | `GameConfig` | One autoload, but static configuration, mutable session selection and persistence are combined; no versioned graphics/audio/control settings |
| Match authority | `RiftGame` + `MatchRules` | Host/solo authority is explicit; clients do not apply damage or score |
| Input and bot | `RiftGame._sample_local_input`, `_bot_input`; `RiftHUD._input` | Input adaptation and bot logic are embedded in the 649-line session adapter |
| Locomotion | `RiftPlayer.move_with_input` | Motor and primitive presentation/camera are combined in one CharacterBody3D script |
| Weapons | `MatchRules.try_fire`, `request_reload`; constants in `match_rules.gd` | One rule set and one ammo field; no static weapon Resource or independent loadout runtime |
| Replication | `RiftGame.submit_input`, `receive_snapshot`, `receive_event`; `PlayerState.to_snapshot/apply_snapshot` | Functional minimal DTO/RPC flow; no tick history or full reconciliation |
| Presentation | `RiftPlayer`, `RiftEffects`, `RiftHUD` | Presentation does not determine damage; primitive model construction is mixed with actor behavior |
| Arena | `RiftArena` | Runtime primitive boxes and shared materials; no imported modular kit or authored scene hierarchy |

## 5. Functional data-flow trace

1. **Startup → menu:** `project.godot` loads `scenes/main.tscn`; `Main._ready` connects `RiftMainMenu` signals. `GameConfig._ready` installs keyboard actions and loads `user://riftops_settings.cfg`.
2. **Solo:** menu `_on_solo` → `Main._on_solo` → `_start_session(SOLO)` installs `OfflineMultiplayerPeer`; `RiftGame._setup_solo` adds player 1 and bot 2, creates both actor nodes and calls `MatchRules.start_match`.
3. **Host creation:** menu `_on_host` → `Main._start_session(HOST)` → `ENetMultiplayerPeer.create_server(port, 1)`; `RiftGame._setup_host` adds host player 1 and displays UDP/IP candidates.
4. **Client connection:** menu validates numeric IPv4 → `Main._on_join` → `create_client`; `RiftGame._on_connected_to_server` records the local peer ID and sends reliable `join_request`. Host `_on_peer_connected` adds the remote actor and starts when two players exist.
5. **Local input → movement:** `RiftHUD` owns touch indices; keyboard is sampled with `Input.get_vector`; `RiftGame._sample_local_input` creates a protocol packet. Host/solo `_apply_authority_input` calls `RiftPlayer.move_with_input` and copies the body transform into `PlayerState`.
6. **Client → remote presentation:** client predicts its own body and sends numbered input at 30 Hz. Host validates sender/version/types/ranges/sequence in `submit_input`; 20 Hz snapshots update client mirrors. Local corrections are distance-based lerps; remote actors use exponential interpolation in `RiftPlayer._process`.
7. **Fire → authoritative shot:** held fire intent reaches `_physics_authority`; `MatchRules.try_fire` checks phase/life/cooldown/reload/ammo. `RiftGame._authoritative_fire` performs a world+player physics ray and calls `MatchRules.apply_damage` only for another `RiftPlayer`.
8. **Damage → elimination:** `MatchRules.apply_damage` rechecks phase, actors, life, self-damage and spawn protection; health clamps to zero, `alive` becomes false and deaths increment once.
9. **Elimination → score:** the same authoritative function increments attacker score once and emits kill data; reaching five calls `_complete_match`.
10. **Respawn:** `MatchRules.tick` counts down dead players during play; `_respawn` restores health/ammo and selects the farthest available spawn with 1.5 s protection. `RiftGame` synchronizes the body and emits the respawn event.
11. **Completion:** score limit or 180 s expiry calls `_complete_match`; highest score wins or a tie is a draw. `RiftGame._show_complete` presents results once.
12. **Rematch:** HUD signal → `_on_rematch`; clients send reliable `request_rematch`, accepted only by the host in `COMPLETE`; `_start_rematch` calls `MatchRules.start_match`, resets transient player state and hides results.
13. **Exit/teardown:** leave/fatal signals reach `Main._close_game`, which removes the game, closes the peer, installs `OfflineMultiplayerPeer`, restores the menu and releases mouse capture. `RiftGame._exit_tree` restores mouse visibility. Direct menu quit calls `SceneTree.quit` without first calling `_close_game`.

## 6. Baseline reproduction — exact result

### Command

```sh
gh workflow run android.yml --repo tita-n/riftops \
  --ref arena/ef4f8f81-riftops -f publish_release=false
```

This used the repository's existing workflow on unmodified `d1ba73a`; it did not call the release publish step.

### Result

**[Run 50688295719 / job 156409393970](https://github.com/tita-n/riftops/actions/runs/50688295719/job/156409393970): SUCCESS in 2 m 0 s.**

| Check | Result | Evidence |
|---|---|---|
| Clean import/GDScript/resources | PASS | Workflow import and all subsequent drivers |
| Unit/component | PASS — 128/128, 0 failed | `UNIT_RESULT passed=128 failed=0 elapsed=0.256s` |
| Solo physics/match/rematch | PASS | `shots=8 hits=6 kills=2 score=5 phase=3` |
| Independent real ENet host/client | PASS | Both processes: `shots=6 hits=6 kills=2`; each side one score and one death |
| Rendered menu/combat | PASS — capture, not visual-review pass | 960×540 PNGs; menu 13 sampled colors, combat 82; `RENDER_SMOKE_RESULT PASS` |
| Android Gradle export | PASS | Debug APK generated with the pinned template |
| Signature/package/API/permissions/ABI | PASS | `org.riftops.prototype`, API 24/35, arm64 `libgodot_android.so` and `libc++_shared.so`; no armv7/x86 |
| Fresh baseline APK SHA-256 | `f6e50f98f9319f631834cc2d0376709f547b026c70754e4bd35103a5a066b85d` | Ephemeral debug signing makes this different from the published APK |
| Fresh artifact bundle | 29,285,001 bytes | Artifact `17391511001`, `RiftOps-0.1.0-android-and-evidence` |
| Test evidence bundle | 158,627 bytes | Artifact `17391331167`, `RiftOps-test-evidence-20` |
| Local engine/Android execution | BLOCKED — dependencies absent | Not a test failure; CI supplied the actual execution |
| Physical Android/offline hotspot | NOT RUN — devices absent | No physical claim |
| Frame time/PSS/traffic/thermal baseline | NOT MEASURED | No existing instrumentation or approved device |

The currently published Phase 0 APK is **80,050,694 bytes**, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. Its asset ID and `updatedAt=2026-12-19T22:43:13Z` were unchanged after baseline run #20. The fresh baseline's raw APK byte count was not exposed in annotations and its artifact could not be downloaded; no size is inferred for that fresh binary.

### Baseline visual references

- Fresh CI captures: run #20 artifacts `menu-render.png` and `solo-combat-render.png` (links under [run artifacts](https://github.com/tita-n/riftops/actions/runs/50688295719#artifacts)).
- Read-only Phase 0 copies: [menu](https://github.com/tita-n/riftops/releases/download/riftops-android-prototype/RiftOps-menu.png), [solo combat](https://github.com/tita-n/riftops/releases/download/riftops-android-prototype/RiftOps-solo-combat.png).
- **Direct visual review: BLOCKED in this sandbox** because release/artifact download returns `EOF`. Automated nonblank-pixel checks are not represented as human/visual acceptance.

## 7. Verified functionality to preserve

- Godot 4.5.1 Standard/GDScript and Compatibility renderer.
- Offline solo startup and local bot; no accounts, runtime downloads or cloud dependency.
- Main-owned ENet creation/teardown, numeric-IP manual join and host participation.
- Client intent validation and host-only damage, health, elimination, ammunition, score and match state.
- Existing two-player capacity (host + one client), 30 Hz input and 20 Hz snapshots.
- Existing collision-backed movement, third-person camera, independent move/look/fire/reload touches.
- Existing health/damage/spawn protection, farthest-spawn respawn, scoring, draw handling and result presentation.
- Complete-phase-only rematch and clean leave/fatal menu recovery.
- Existing test entry points and real independent-process test architecture.
- Android package `org.riftops.prototype`, arm64/API configuration and legitimate export procedure.
- Published `riftops-android-prototype` release and all of its artifacts **unchanged**.

## 8. Evidence-based weaknesses and prioritized risks

| Priority | Finding and repository evidence | Risk / bounded response |
|---|---|---|
| P0 | No imported art pipeline: `scripts/game/player.gd:_build_model` and `arena.gd:_build_*` construct primitives; `assets/README.md` confirms no model/texture dependencies | Phase 1 visual requirements cannot pass. Establish reproducible original/licensed GLB+PBR+audio ingestion and validation before visual expansion |
| P0 | No skeleton/animation resources or clips | Operator/animation milestones are unimplemented. Establish one shared humanoid rig and validate actual Godot playback before producing the full state set |
| P0 | `RiftGame` is 649 lines and owns input, bot, authority, RPC, prediction, combat and presentation; `RiftPlayer` is 284 lines and owns motor/model/camera | High regression risk. Extract narrow motor/weapon/presentation boundaries incrementally while retaining `Main` and ENet RPC ownership |
| P0 | `_authoritative_fire` uses player position + 1.25 m + aim direction; muzzle is used for the cosmetic event, not a camera-target → muzzle-path evaluation | Crosshair/cover relationship is not the Phase 1 required two-stage shot. Add camera intent and muzzle obstruction tests before changing hit rules |
| P1 | One weapon and one `PlayerState.ammo`; static values in `MatchRules` (`MAG_SIZE`, `SHOT_DAMAGE`, `FIRE_INTERVAL`, `RELOAD_TIME`) | Three weapons/loadouts would duplicate mutable state or invite shared-resource bugs. Add immutable definitions and per-player/per-weapon runtime state |
| P1 | Cooldown is clamped to zero in `MatchRules.tick`; fire is attempted once per 60 Hz physics tick | Fractional RPM can quantize upward/downward. Preserve fractional scheduling and add measured fire-interval tests |
| P1 | Movement is only 5.4 m/s with acceleration/gravity; no sprint/jump/crouch/slide | Required locomotion absent. Add a tested motor without replacing working collision behavior wholesale |
| P1 | Camera is centered SpringArm3D, FOV 72; no shoulder switch, aim zoom, sensitivity/shake settings | Required camera/control behavior absent. Refactor locally without giving camera authority over damage |
| P1 | Touch supports move/look/fire/reload only; no jump/sprint/crouch/slide/aim/weapon controls or suspension clearing | Incomplete mobile input and stuck-input risk. Extend independent touch ownership and add cancellation/focus tests |
| P1 | Every `shot` uses reliable `receive_event`; `RiftEffects` creates meshes/tweens/audio players per event | High-rate reliable presentation can congest lifecycle traffic and allocate unboundedly. Separate unreliable cosmetics from reliable outcomes and bound pools |
| P1 | Arena is 36×36 m with four pads and runtime boxes; no reactor, catwalk, service route or modular imported kit | Rift Foundry is not implemented. Build one authored 60–100 m vertical slice only after asset standards exist |
| P1 | UI is code-built with no shared Theme/font/assets; menu lacks loadout/settings/credits/lobby; HUD lacks reserve ammo/weapon selection/damage direction | Professional interface and full player journey are incomplete. Introduce reusable native Control/theme components incrementally |
| P1 | Persistence only covers callsign/address/port and ignores save errors; malformed value types are not comprehensively recovered | Required settings cannot be trusted. Add versioned validation/defaults and round-trip tests |
| P1 | No diagnostics for FPS/frame time/draw calls/primitives/PSS/traffic; no quality preset or frame cap | Performance claims would be fabricated. Instrument first, then measure comparable low/medium scenes |
| P1 | LAN tests cover join and bidirectional combat, not movement convergence, match completion/rematch, departure/restart or five matches | Lifecycle regressions can escape. Extend the existing independent-process drivers rather than replacing them |
| P2 | `scripts/main.gd` header still says LAN tests use `/root/Game`, while current drivers use production `/root/Main/Game` | Documentation drift. Correct during the next bounded change |
| P2 | Direct menu quit bypasses explicit `_close_game` | OS teardown masks peer cleanup. Route normal quit through the same session owner and test it |

## 9. Recommended bounded sequence

1. **P1.1:** original/licensed asset register, reproducible Blender/GLB/PBR/audio pipeline, Godot asset validator and one actual imported static model + rigged humanoid/clip + weapon + material + sound in an export.
2. **P1.2:** refine one shared Kestrel rig and two appearance variants; validate required clips and presentation before content expansion.
3. **P1.3:** extract/test a character motor and local camera adapter; add locomotion and touch actions while preserving current collision and prediction.
4. **P1.4:** immutable weapon definitions + isolated runtime state; one modular weapon family first, then AR-7/VX-9/P-11, two-stage hit evaluation, pooled feedback and audio buses.
5. **P1.5–P1.6:** one authored Rift Foundry and native themed menu/lobby/HUD/settings/results journey.
6. **P1.7–P1.8:** expand independent-process lifecycle tests, instrument and measure low/medium quality, then produce a **distinct draft/RC** `riftops-phase1-rc1` only after relevant acceptance. Never overwrite Phase 0.

## 10. Unresolved dependencies

- Physical Android devices for installation, offline launch, touch comfort, two-phone hotspot, sustained frame time/PSS/traffic/thermal and host-loss behavior.
- Direct visual review of CI captures in this sandbox; capture exists but asset download is blocked.
- A local or CI-reproducible Blender/asset-conversion route for original rigged models. No paid asset or account is required or assumed.
- Approved actual Android test devices before declaring the performance budgets met.
- No architectural or licensing blocker prevents starting original asset-pipeline work.
