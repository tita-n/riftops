# Phase 1 durable progress

## Current milestone

- **MILESTONE:** P1.3 functional proof complete; P1.4 modular weapons/combat/audio is next
- **STATUS:** PASS (PROOF) for P1.3 implementation/evidence — final art, normal-speed motion, physical-device, hotspot, GPU/thermal and integrated-release gates remain open
- **BASELINE COMMIT:** `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`
- **P1.0 AUDIT COMMIT:** `7a63bd1ff90389b1c273f333b0fc508c2e0d9dd4`
- **P1.1 PROOF COMMITS:** `ad986789708f50d17fe680ff3cf5af319c711270`, `9e3df45ff2dec60979fdc5dd443f0a202f775357`
- **P1.2 PROOF COMMIT:** `9cbeec509e30e3728431d097f78024743d07bb67`
- **P1.3 EVIDENCE COMMIT:** `1dd0c8f379dab1784a08bb8b99bd6ff153e1456c`
- **CURRENT CI EVIDENCE:** [run 51985387157 / job 160731147479](https://github.com/tita-n/riftops/actions/runs/51985387157), success at `1dd0c8f`; 218/218 units, motor/camera, solo and independent ENet combat/movement, Compatibility renders, 16-asset validation and APK verification passed
- **BRANCH:** `arena/ef4f8f81-riftops` (fixed by the execution environment; no alternate branch created)
- **PULL REQUEST:** not opened yet

Detailed current results, visual-review hashes and remaining gates: `milestone-p1.3.md`. Requirement-by-requirement status: `acceptance-matrix.md`.

## Baseline evidence

- Fresh non-publishing baseline: [Actions run 50688295719](https://github.com/tita-n/riftops/actions/runs/50688295719), success on unmodified `d1ba73a`.
- 128/128 unit/component checks; solo physics/rematch; independent real ENet combat in both directions; Xvfb render capture; arm64 APK export and integrity checks.
- Fresh baseline APK SHA-256: `f6e50f98f9319f631834cc2d0376709f547b026c70754e4bd35103a5a066b85d`.
- Published Phase 0 `riftops-android-prototype` remains unchanged at `d1ba73a`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. **Do not edit, upload to, retag or delete that release or its assets.**
- Actual architecture/data flow, environment, weaknesses and tool limitations: `baseline-audit.md`.

## P1.3 proof summary

- Real CharacterBody measurements: run 4.5000, sprint 6.8000, aim 3.0000, crouch 2.3000 m/s; jump 1.1700 m; slide 8.0000 m/s initial, 0.6667 s at 60 Hz and 1.2500 s cooldown; ceiling/collision checks passed.
- Camera proof: open/wall distance 4.524/0.780 m, local/target separation 118.27 px, target/crosshair error 11.05 px. A nested motion node fixed shake cancelling SpringArm Z; shoulder/focus tuning was directly reviewed in a still.
- Independent-process loopback ENet movement passed with 0.0844 m client correction; existing solo and two-process authoritative combat remained green.
- Synthetic simultaneous touch, focus/pause and real game→HUD connection-cleanup component tests passed. These do not prove physical ergonomics, real host loss or two-phone behavior.
- Latest candidate APK SHA-256: `114937a23a33eef2c225090e4d7ad4907d9e404d3ffb3bc3b4b4f9d4829a5f0a`. It is verified but not published or physically installed.

## Direct visual evidence

Run `50914702641` produced truncated JPEG annotations; strict reconstruction failed and those previews were not inspected. Bounded full-resolution WebP transport replaced that invalid evidence path. Latest run `51985387157` combat and separated Kestrel side-angle WebPs were strictly decoded and directly inspected; hashes and observations are in `milestone-p1.3.md`.

The latest stills show a complete third-person operative, a separately visible target, clear ammo/reload layout and both Kestrel variants. They do **not** establish production-art quality, normal-speed animation, foot planting, physical touch ergonomics, device rendering or performance. Menu and full asset-pipeline PNGs remain artifact-only in the latest transport.

## Workspace resume note

The assignment began with a shallow local `HEAD=e59ee4b` and uncommitted files while the remote was `d1ba73a`; verified fast-forwarding only ref/index preserved work. Later sandbox recreations repeated the base-clone condition and removed ignored dependencies. Recovery used fetch plus verified `git update-ref HEAD` and `git read-tree HEAD`, never destructive reset/clean. Latest pushed evidence commit before this documentation report is `1dd0c8f`; on resume, inspect `git status`, `git log` and the remote SHA rather than assuming this document is HEAD. Reinstall ignored parser tools under `build/python-tools` if needed.

## Implementation constraints for continuation

- Retain Godot 4.5.1 Standard/GDScript, Compatibility renderer unless a measured blocker is approved, ENet and offline operation.
- Do not migrate engines, upgrade Godot, add cloud/account/runtime-download dependencies or rewrite networking without a demonstrated defect.
- Do not modify published Phase 0 artifacts. Phase 1 uses a distinct candidate tag such as `riftops-phase1-rc1`, initially draft/RC only and only after integrated acceptance/authorization.
- Keep application identifier/signing decisions explicit; never commit credentials or signing keys.
- Preserve working Phase 0 and current P1.3 tests/functionality. Add tests incrementally; never conceal failed/skipped checks or count cancelled runs as evidence.
- Temporary primitives/integration models cannot satisfy final art acceptance.
- No performance claim without comparable measurements; no physical Android claim without physical devices. Nonblank frames, clip names, socket metrics and still previews are not normal-speed motion or ergonomics evidence.
- The environment fixes the current branch. Use coherent commits and a PR from this branch rather than alternate branch names.

## Next bounded tasks — P1.4

1. Add modular, shared weapon definitions for AR-7 (27 damage, 650 RPM, 30 rounds, 2.1 s reload), VX-9 (21, 850 RPM, 32, 1.8 s) and P-11 (29, 400 RPM, 15, 1.4 s), with independent runtime ammo/cooldown/reload state and no mutable shared Resources.
2. Implement authoritative fire/reload/equip/switch behavior, including P-11 semi-automatic input-edge behavior, while preserving player authority, prediction boundaries and existing ENet combat.
3. Provide three mechanically and visually distinct offline weapon presentations and verify attachments/transitions; do not claim final art from socket measurements or stills.
4. Implement and test the required two-stage aim evaluation (camera target, then actual muzzle path/cover) on host and client; keep cosmetic muzzle positions separate from authority.
5. Add measured rate/damage/ammo/reload/switch regressions, running audiovisual evidence, bounded/pooled effects and bus/level tests. Preserve at least the current 218 checks and real ENet suites.
6. Record any balance tuning and exact evidence in the acceptance matrix. Physical-device, final-art, normal-speed motion and performance gates remain explicit rather than being inferred from P1.4 functional tests.

## Later dependency order

P1.2 shared Kestrel rig/two variants/animation → P1.3 motor/camera/touch → P1.4 modular weapons/combat/audio → P1.5 Rift Foundry → P1.6 interface/player journey → P1.7 network lifecycle/performance → P1.8 integrated acceptance and distinct RC. Earlier final-art/device gates remain open even when later functional proof begins.

## Blockers

- Physical Android devices and approved performance test hardware.
- Direct Azure artifact/log downloads still return `EOF`. Bounded Checks-api WebP annotations currently work and are strictly decoded before review; older captures without valid transport remain unreviewed.
- Local Godot/Android dependencies are absent; CI is available for Godot/Android. The Blender wheel cannot load without system X11/OpenGL libraries; the committed stdlib direct-glTF route works locally and needs no Blender.

No blocker prevents P1.4 implementation. Physical-device, hotspot, GPU, PSS, thermal and final integrated-acceptance gates remain unexecuted.
