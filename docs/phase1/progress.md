# Phase 1 durable progress

## Current milestone

**MILESTONE:** P1.3 movement/camera/touch (P1.2 functional proof complete; final art/performance gates open)
**STATUS:** IN PROGRESS — specified motor, stance, camera and independent multitouch implementation
**BASELINE COMMIT:** `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`  
**P1.0 AUDIT COMMIT:** `7a63bd1ff90389b1c273f333b0fc508c2e0d9dd4`
**P1.1 PROOF COMMITS:** `ad986789708f50d17fe680ff3cf5af319c711270`, `9e3df45ff2dec60979fdc5dd443f0a202f775357`
**P1.2 PROOF COMMIT:** `9cbeec509e30e3728431d097f78024743d07bb67`
**CI EVIDENCE:** P1.1 runs `50689595815`/`50689988443`; P1.2 run `50909540569`; see milestone reports
**BRANCH:** `arena/ef4f8f81-riftops` (fixed by the execution environment; no alternate branch created)  
**PULL REQUEST:** not opened yet

## Baseline evidence

- Fresh non-publishing baseline: [Actions run 50688295719](https://github.com/tita-n/riftops/actions/runs/50688295719), success on unmodified `d1ba73a`.
- 128/128 unit/component checks; solo physics/rematch; independent real ENet combat in both directions; Xvfb render capture; arm64 APK export and integrity checks.
- Fresh baseline APK SHA-256: `f6e50f98f9319f631834cc2d0376709f547b026c70754e4bd35103a5a066b85d`.
- Published Phase 0 `riftops-android-prototype` remains unchanged. **Do not edit, upload to, retag or delete that release or its assets.**
- Actual architecture/data flow, environment, weaknesses and visual-evidence limitations: `docs/phase1/baseline-audit.md`.
- Final requirement statuses: `docs/phase1/acceptance-matrix.md`.

## Workspace resume note

The assignment began with a shallow local `HEAD=e59ee4b` and uncommitted files while the remote was `d1ba73a`; all 52 files were verified before fast-forwarding only ref/index. A later sandbox recreation repeated that base-clone condition: the existing branch was fetched, remote HEAD `54306ba` was verified, and only ref/index were fast-forwarded while preserving working files. Status then showed only the expected IK edits. Current expected HEAD is `9cbeec5` plus the P1.2 evidence documentation commit. If state differs, stop and compare; never reset/clean or overwrite unrelated work.

## Implementation constraints for continuation

- Retain Godot 4.5.1 Standard/GDScript, Compatibility renderer unless a measured blocker is approved, ENet and offline operation.
- Do not migrate engines, upgrade Godot, add cloud/account/runtime-download dependencies or rewrite networking without a demonstrated defect.
- Do not modify published Phase 0 artifacts. Phase 1 uses a distinct candidate tag such as `riftops-phase1-rc1`, initially draft/RC only.
- Keep application identifier/signing decisions explicit; never commit credentials or signing keys.
- Preserve working Phase 0 tests and functionality. Add tests incrementally; never conceal failed/skipped checks.
- Temporary primitives/integration models cannot satisfy final art acceptance.
- No performance claim without comparable measurements; no physical Android claim without physical devices.
- The environment fixes the current branch. Use coherent commits and a PR from this branch rather than the directive's suggested alternate branch names.

## Next bounded tasks — P1.3

1. Extract a deterministic character motor with 4.5 m/s normal, 6.8 sprint, 3.0 aiming, 2.3 crouch, approximately 8.0 slide initial speed, 0.65 s slide/1.25 s cooldown and approximately 1.1 m jump; document any tuning.
2. Add stance/collision transitions and approved motor state to local/host/remote presentation without allowing animation or clients to grant movement authority.
3. Improve shoulder/aim camera collision, sensitivity and restrained shake; add independent move/look and sprint/jump/crouch/slide/aim/fire/reload/switch touch controls with cancellation/focus-loss cleanup.
4. Add deterministic motor/trajectory/stance and simultaneous-touch regressions plus independent-process movement/correction coverage; preserve all 128 original checks and real ENet combat.
5. Capture side-angle/gameplay evidence for P1.2 attachments and P1.3 motion. Do not claim foot planting, convincing normal-speed animation, physical ergonomics or performance without direct/measured evidence.

## Later dependency order

P1.2 shared Kestrel rig/two variants/animation → P1.3 motor/camera/touch → P1.4 modular weapons/combat/audio → P1.5 Rift Foundry → P1.6 interface/player journey → P1.7 network lifecycle/performance → P1.8 integrated acceptance and distinct RC.

## Blockers

- Physical Android devices and approved performance test hardware.
- Direct Azure artifact/log downloads still return `EOF`. New CI JPEG previews can be reconstructed from Checks API annotations and have received direct review; older captures without that transport remain unreviewed.
- Local Godot/Android dependencies are absent; CI is available for Godot/Android. The Blender wheel cannot load without system X11/OpenGL libraries; the committed stdlib direct-glTF route works locally and needs no Blender.

No blocker prevents P1.3 implementation. Physical-device, hotspot, GPU and thermal gates remain unexecuted.
