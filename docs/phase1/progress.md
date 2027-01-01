# Phase 1 durable progress

## Current milestone

- **MILESTONE:** P1.4 Checkpoint A bounded functional proof is accepted; modular weapons/combat/audio/effects as a whole remain in progress.
- **STATUS:** PASS (CHECKPOINT A FUNCTIONAL PROOF) for two-slot selection/switching, authoritative camera-point/host-muzzle/cover combat, real loopback ENet, measured movement reconciliation, functional scene/render evidence, and an unpublished Android candidate. Final art/audio, physical-device, hotspot, GPU/thermal, performance and integrated-release gates remain open.
- **CURRENT CODE EVIDENCE COMMIT:** `4909f3dd889e761ed2a8cf48262065598436a9b6`.
- **CURRENT CI EVIDENCE:** [run 53197345602 / job 164736297286](https://github.com/tita-n/riftops/actions/runs/53197345602), success at `4909f3d`; push run 53197339330 / job 164736276129 also passed at the same SHA. Manual publishing was skipped.
- **PREVIOUSLY ACCEPTED PARTIAL P1.4 BASELINE:** `f5382ab8415e57e72cc8cbe4a6dd9956ff657f7e` / [run 52180175452 / job 161355483635](https://github.com/tita-n/riftops/actions/runs/52180175452), with functional code `952a3f5e96b8c263d5eefe44a64b95e6597f3e71` / run 52179040716. The earlier functional fix was `45039d1ebace4be0fdbe83b64235712a85741a7e`. This baseline remains historical and is not conflated with Checkpoint A.
- **BASELINE COMMIT:** `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`.
- **BRANCH:** `arena/ef4f8f81-riftops` (fixed by the execution environment; no alternate branch created).
- **PULL REQUEST:** [draft PR #1](https://github.com/tita-n/riftops/pull/1). No Phase 1 tag, release or manual publish was created.

Current exact results, artifact/render hashes, failed-attempt chronology and limits: **`checkpoint-a.md`**. Requirement-by-requirement status: **`acceptance-matrix.md`**. Historical partial P1.4 report: **`milestone-p1.4.md`**.

## Checkpoint A proof summary

- Exactly one AR-7/VX-9 primary plus P-11 is selectable. Menu sanitization/persistence, host authoritative switching, equip targets, reload cancellation, independent ammunition/fire schedules and owner-only holstered snapshots pass. Holstered reload/equip clocks remain frozen; respawn/rematch restore both slots.
- Protocol remains v2 with additive optional `ap`, snapshot `seq`, equip state and personalized per-peer snapshots. Reliable switch requests are deduplicated. Client-supplied shot origins are not trusted.
- Real camera/muzzle/cover scene evidence passed: `shots=3 failures=0 vx9_damage=21 p11_damage=29 cover=blocked muzzle=blocked`. Ordinary cover permits an impact shot/ammo use without player damage; an embedded muzzle rejects before ammo, cooldown, damage or shot events.
- Run 53197345602 passed `411/411` unit/component checks and `SCENE_SMOKE_EVIDENCE shots=10 hits=8 kills=2 score=5 phase=3`. Motor/camera, 16-asset validation, both Compatibility render steps and APK verification passed.
- Three independent real ENet pairs passed. Loadout peer `2131216000` ended with host health `71.0`, P-11 ammo `14`, VX-9 ammo `32`, and reload/equip observed on host/client. Combat peer `1556153353` recorded eight shots/hits and two kills on each side, one score/death each, zero invalid hits, and client AR-7 ammo `26`.
- Movement peer `1169667657`: host travel `7.2559 m`, jump `1.0783 m`; client predicted travel `7.2011 m`, jump `1.1541 m`, final correction `0.0507 m`. Route median/p95/max were `0.2004/0.4583/0.5376 m` over 105 samples; one-tick median/p95/max proxies were `0.3137/0.5868/0.6721 m`. The final-correction `< 0.75 m` bound is unchanged. These are loopback/one-tick proxy results, not physical hotspot latency or sustained-convergence proof.
- Strictly reconstructed/directly reviewed combat still shows AR-7 `29 / 30`, target `73 HP`, and a visible hit marker; the render driver asserted first-shot target/hit/27 damage. Kestrel remains stylized/blocky. Exact WebP/PNG hashes are in `checkpoint-a.md`; no production-art, normal-speed, foot-planting or ergonomic acceptance follows.
- CI-reported candidate APK SHA-256: `060d545d03f9cf3e83a7bea86142163ceae4c0bb7736ba36ee3f32cafbd191ae`. Android/evidence artifact ID `18424881320` and test-evidence ID `18423937799` are metadata only; artifact contents were not downloaded and the APK was not physically installed.
- Changed-file lint comparison against `f5382ab`: baseline 119 findings, current 109 across the current 20-file set, with **zero positive per-file/rule/message deltas**. Full `gdlint` remains non-green from inherited debt; exact-SHA Godot parser/runtime CI is the passing evidence.

## Historical evidence

- Fresh non-publishing Phase 0 baseline: [run 50688295719](https://github.com/tita-n/riftops/actions/runs/50688295719), success on unmodified `d1ba73a`; 128/128 checks, solo, ENet, render and Android checks. Fresh baseline APK SHA-256 was `f6e50f98f9319f631834cc2d0376709f547b026c70754e4bd35103a5a066b85d`. Architecture/data-flow and environment discovery remain in `baseline-audit.md`.
- Published Phase 0 `riftops-android-prototype` remains a separate prerelease at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. **Do not edit, upload to, retag or delete that release or its assets.**
- P1.0 audit commit: `7a63bd1ff90389b1c273f333b0fc508c2e0d9dd4`. P1.1 proof commits: `ad986789708f50d17fe680ff3cf5af319c711270`, `9e3df45ff2dec60979fdc5dd443f0a202f775357`. P1.2 proof commit: `9cbeec509e30e3728431d097f78024743d07bb67`. P1.3 evidence commit: `1dd0c8f379dab1784a08bb8b99bd6ff153e1456c` / run 51985387157.
- P1.3 motor/camera/touch functional proof was revalidated by the 349-check run 52179040716 and again by the current 411-check run. Original independent movement correction was 0.0844 m; the P1.3 candidate APK SHA-256 was `114937a23a33eef2c225090e4d7ad4907d9e404d3ffb3bc3b4b4f9d4829a5f0a`, verified but unpublished and not physically installed. Historical values and limits remain in `milestone-p1.3.md` and the acceptance matrix.
- The previous partial P1.4 baseline passed 349/349 checks, real solo/ENet AR-7 combat and independent movement with 0.1219 m final correction at accepted run 52180175452. It did not include player-facing switching or two-stage muzzle/cover authority. Its implementation/failure history is preserved in `milestone-p1.4.md`.

## Direct visual evidence

Current run 53197345602 combat and separated Kestrel WebPs were numerically sorted, strict-Base64/byte-count/RIFF/decode/dimension validated and directly inspected. Review copies are ignored under `build/review-53197345602/`; exact hashes and observations are in `checkpoint-a.md` and `VALIDATION.md`.

These stills do **not** establish production-art quality, normal-speed animation, foot planting, physical touch ergonomics, device rendering or performance. Menu and full asset-pipeline PNG contents were not downloaded or reviewed. Raw-log/artifact ZIP transport remains limited; metadata alone is not content inspection.

Historical transport note: run 50914702641 produced truncated JPEG annotations; strict reconstruction failed and those previews were not inspected. Bounded full-resolution WebP transport replaced that invalid evidence path. P1.3 run 51985387157 combat/Kestrel WebPs were strictly decoded and directly inspected; hashes and observations remain in `milestone-p1.3.md`.

## Workspace resume note

The assignment began with shallow local `HEAD=e59ee4b` and uncommitted files while the remote was `d1ba73a`; verified fast-forwarding only ref/index preserved work. Later sandbox recreations repeated the base-clone condition and removed ignored dependencies. Recovery used fetch plus verified `git update-ref HEAD` and `git read-tree HEAD`, never destructive reset/clean. The latest pushed **code evidence** commit referred to by this report is `4909f3d`; documentation HEAD may be later. On resume, inspect `git status`, `git log`, the branch and remote SHA rather than assuming this document is HEAD. Ignored parser/Pillow tools can be reinstalled under `build/python-tools`; invoke `build/python-tools/bin/gdlint` with `PYTHONPATH=build/python-tools`. No local Godot runtime is available, so do not claim local runtime validation.

## Implementation constraints for continuation

- Retain Godot 4.5.1 Standard/GDScript, Compatibility renderer unless a measured blocker is approved, ENet and offline operation. Do not migrate engines, upgrade Godot, add cloud/account/runtime-download dependencies or rewrite networking without a demonstrated defect.
- Do not modify published Phase 0 artifacts. Phase 1 uses a distinct candidate tag such as `riftops-phase1-rc1`, initially draft/RC only and only after integrated acceptance/authorization.
- Keep application identifier/signing decisions explicit; never commit credentials or signing keys.
- Preserve working Phase 0, P1.3, the previous P1.4 slice and Checkpoint A tests. Add tests incrementally; never conceal failed/skipped checks or count cancelled runs as evidence.
- Temporary primitives/integration models cannot satisfy final art acceptance. No performance claim without comparable measurements; no physical Android claim without physical devices. Nonblank frames, clip names, socket metrics and still previews are not normal-speed motion or ergonomics evidence.
- The environment fixes the current branch. Use coherent commits on this branch only. PR #1 remains draft; do not tag, release or manually publish without integrated acceptance and authorization.

## Next bounded tasks — remaining P1.4

1. Measure VX-9 850 RPM and P-11 400 RPM cadence, complete a full P-11 1.4 s reload test, and add real ENet VX-9 firing while retaining all current regressions and explicit test/tool damage overrides.
2. Complete three mechanically and visually distinct offline weapon presentations, including distinct VX-9/P-11 models, attachments and equip/switch motion; complete recoil/spread and running handling review. Do not infer final art from the current AR-7 presentation or stills.
3. Complete directional/casing feedback where appropriate, distinct weapon/UI/ambience audio, buses/levels and bounded mixing.
4. Demonstrate bounded/pooled effects with high-rate event/traffic and five-match growth measurements; timed cleanup alone is insufficient.
5. Complete multiplayer match/rematch convergence, departure, independent host loss, restart and five-consecutive-match evidence.
6. Record balance tuning and exact evidence in the acceptance matrix. Physical-device, final-art, normal-speed motion and performance gates remain explicit rather than inferred from functional tests.

## Later dependency order

P1.2 shared Kestrel rig/two variants/animation → P1.3 motor/camera/touch → P1.4 modular weapons/combat/audio → P1.5 Rift Foundry → P1.6 interface/player journey → P1.7 network lifecycle/performance → P1.8 integrated acceptance and distinct RC. Earlier final-art/device gates remain open even when later functional proof begins.

## Blockers

- Physical Android devices and approved performance test hardware.
- Direct Azure artifact/log downloads still return `EOF`. Bounded Checks-api WebP annotations work and are strictly decoded before review; older captures without valid transport remain unreviewed.
- Local Godot/Android dependencies are absent; CI is available for Godot/Android. The Blender wheel cannot load without system X11/OpenGL libraries; the committed stdlib direct-glTF route works locally and needs no Blender.

No blocker prevents the remaining P1.4 implementation. Physical-device, hotspot, GPU, PSS, thermal and final integrated-acceptance gates remain unexecuted.
