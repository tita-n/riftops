# Phase 1 durable progress

## Current milestone

- **MILESTONE:** P1.4 shared weapon data/runtime slice has partial functional proof; full modular weapons/combat/audio/effects remains in progress
- **STATUS:** PASS (PROOF) only for bounded AR-7 and modular-architecture rows — selection, two-stage aiming, other-weapon integrated coverage, final art/audio/effects, physical-device, hotspot, GPU/thermal and integrated-release gates remain open
- **BASELINE COMMIT:** `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`
- **P1.0 AUDIT COMMIT:** `7a63bd1ff90389b1c273f333b0fc508c2e0d9dd4`
- **P1.1 PROOF COMMITS:** `ad986789708f50d17fe680ff3cf5af319c711270`, `9e3df45ff2dec60979fdc5dd443f0a202f775357`
- **P1.2 PROOF COMMIT:** `9cbeec509e30e3728431d097f78024743d07bb67`
- **P1.3 EVIDENCE COMMIT:** `1dd0c8f379dab1784a08bb8b99bd6ff153e1456c`
- **P1.4 FUNCTIONAL FIX COMMIT:** `45039d1ebace4be0fdbe83b64235712a85741a7e`
- **P1.4 CURRENT CODE EVIDENCE COMMIT:** `952a3f5e96b8c263d5eefe44a64b95e6597f3e71` (formatting-only follow-up)
- **CURRENT CI EVIDENCE:** [run 52179040716 / job 161351842966](https://github.com/tita-n/riftops/actions/runs/52179040716), success at `952a3f5`; 349/349 checks, motor/camera, solo and independent ENet combat/movement, Compatibility renders, 16-asset validation and APK verification passed; manual publishing skipped
- **BRANCH:** `arena/ef4f8f81-riftops` (fixed by the execution environment; no alternate branch created)
- **PULL REQUEST:** not opened; no tag, release or manual publish created for P1.4

Detailed current results, failed-attempt chronology, visual-review hashes, artifact identities and remaining gates: `milestone-p1.4.md`. Historical P1.3 report: `milestone-p1.3.md`. Requirement-by-requirement status: `acceptance-matrix.md`.

## Baseline evidence

- Fresh non-publishing baseline: [Actions run 50688295719](https://github.com/tita-n/riftops/actions/runs/50688295719), success on unmodified `d1ba73a`.
- 128/128 unit/component checks; solo physics/rematch; independent real ENet combat in both directions; Xvfb render capture; arm64 APK export and integrity checks.
- Fresh baseline APK SHA-256: `f6e50f98f9319f631834cc2d0376709f547b026c70754e4bd35103a5a066b85d`.
- Published Phase 0 `riftops-android-prototype` remains unchanged at `d1ba73a`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. **Do not edit, upload to, retag or delete that release or its assets.**
- Actual architecture/data flow, environment, weaknesses and tool limitations: `baseline-audit.md`.

## P1.4 partial proof summary

- Explicitly constructed shared definitions now cover AR-7 `27` damage/`650` RPM/`30` rounds/`2.1 s`/automatic, VX-9 `21`/`850`/`32`/`1.8 s`/automatic and P-11 `29`/`400`/`15`/`1.4 s`/semi-automatic. AR-7 is the default; normal damage uses the attacker's active definition and explicit test/tool overrides remain.
- Each player owns separate runtime instances, but only the active runtime ticks and mirrors. Holstered ammo is preserved locally; holstered timelines are not yet simulated/synchronized. `ACTION_SWITCH` is transported and intentionally ignored, with no selection RPC/wire change.
- Run `52179040716` passed 349/349 checks, real solo four-hit AR-7 eliminations/rematch, bidirectional real ENet AR-7 combat and independent ENet movement. Latest combat peer `655730167` had eight shots/hits and two kills on each side with zero invalid hits; movement peer `678430569` had 0.1985 m client correction. These are loopback/component results, not physical-device evidence.
- Latest strictly decoded/directly reviewed combat still shows AR-7 `28 / 30` and target `73 HP`; Kestrel remains stylized/blocky. Exact WebP/PNG hashes and observations are in `milestone-p1.4.md`. No production-art, normal-speed motion, foot-planting or ergonomic acceptance follows.
- Latest candidate APK SHA-256 is `ee2f01bf1e31e9a7cee2d0ab25982e4b4f2cf1d896d7db1d6ac3e44393b530ec`. Android/evidence artifact ID `18003808046` and test-evidence ID `18003921505` are metadata only; a download attempt for the preceding green run failed with storage `EOF`, and no artifact contents are claimed as inspected.
- Full changed-file lint remains non-green from existing debt: baseline 143 findings, current 138, zero positive per-file/rule deltas after the formatting commit; all three new weapon scripts have zero findings. Changed-file parsing and exact-SHA Godot CI pass. Do not report full `gdlint` as passing.

## P1.3 proof summary

- Original functional proof: run `51985387157` at `1dd0c8f`; all rows were revalidated by the 349-check run `52179040716` at `952a3f5`. Latest exact motor/ENet values are recorded in `acceptance-matrix.md` and `milestone-p1.4.md`.
- Real CharacterBody measurements: run 4.5000, sprint 6.8000, aim 3.0000, crouch 2.3000 m/s; jump 1.1700 m; slide 8.0000 m/s initial, 0.6667 s at 60 Hz and 1.2500 s cooldown; ceiling/collision checks passed.
- Camera proof: open/wall distance 4.524/0.780 m, local/target separation 118.27 px, target/crosshair error 11.05 px. A nested motion node fixed shake cancelling SpringArm Z; shoulder/focus tuning was directly reviewed in a still.
- Original P1.3 independent-process loopback ENet movement passed with 0.0844 m client correction; existing solo and two-process authoritative combat remained green. The latest revalidation measured 0.1985 m and is recorded above/in the matrix.
- Synthetic simultaneous touch, focus/pause and real game→HUD connection-cleanup component tests passed. These do not prove physical ergonomics, real host loss or two-phone behavior.
- P1.3 candidate APK SHA-256 was `114937a23a33eef2c225090e4d7ad4907d9e404d3ffb3bc3b4b4f9d4829a5f0a`. It was verified but not published or physically installed; the newer P1.4 candidate hash is recorded above.

## Direct visual evidence

Latest code run `52179040716` combat and separated Kestrel side-angle WebPs were numerically sorted, strictly Base64/byte-count/RIFF/decode/dimension validated and directly inspected. Combat shows AR-7 `28 / 30`, target `73 HP` and clear weapon/ammo layout; `SWITCH` remains non-functional. Kestrel geometry remains blocky/stylized. Exact hashes and observations are in `milestone-p1.4.md`; the preceding functional run `52178279973` was also decoded/reviewed.

These stills do **not** establish production-art quality, normal-speed animation, foot planting, physical touch ergonomics, device rendering or performance. Menu and full asset-pipeline PNGs were not downloaded because artifact storage returned `EOF`; no review of those files is claimed.

Historical transport note: run `50914702641` produced truncated JPEG annotations; strict reconstruction failed and those previews were not inspected. Bounded full-resolution WebP transport replaced that invalid evidence path. P1.3 run `51985387157` combat/Kestrel WebPs were strictly decoded and directly inspected; hashes and observations remain in `milestone-p1.3.md`.

## Workspace resume note

The assignment began with a shallow local `HEAD=e59ee4b` and uncommitted files while the remote was `d1ba73a`; verified fast-forwarding only ref/index preserved work. Later sandbox recreations repeated the base-clone condition and removed ignored dependencies. Recovery used fetch plus verified `git update-ref HEAD` and `git read-tree HEAD`, never destructive reset/clean. The latest pushed **code evidence** commit referred to by this report is `952a3f5`; documentation HEAD may be later. On resume, inspect `git status`, `git log` and the remote SHA rather than assuming this document is HEAD. Reinstall ignored parser/Pillow tools under `build/python-tools` if needed.

## Implementation constraints for continuation

- Retain Godot 4.5.1 Standard/GDScript, Compatibility renderer unless a measured blocker is approved, ENet and offline operation.
- Do not migrate engines, upgrade Godot, add cloud/account/runtime-download dependencies or rewrite networking without a demonstrated defect.
- Do not modify published Phase 0 artifacts. Phase 1 uses a distinct candidate tag such as `riftops-phase1-rc1`, initially draft/RC only and only after integrated acceptance/authorization.
- Keep application identifier/signing decisions explicit; never commit credentials or signing keys.
- Preserve working Phase 0, P1.3 and the passing P1.4 slice/tests. Add tests incrementally; never conceal failed/skipped checks or count cancelled runs as evidence.
- Temporary primitives/integration models cannot satisfy final art acceptance.
- No performance claim without comparable measurements; no physical Android claim without physical devices. Nonblank frames, clip names, socket metrics and still previews are not normal-speed motion or ergonomics evidence.
- The environment fixes the current branch. Use coherent commits on this branch only; do not open a PR, tag, release or manually publish during the current partial P1.4 slice.

## Next bounded tasks — remaining P1.4

1. Extend VX-9/P-11 measured cadence, full reload, real-raycast and ENet coverage while retaining the passing AR-7 four-hit/349-check regressions and explicit test/tool damage overrides.
2. Only as a separately explicit/versioned slice, design player-facing equip/switch behavior and synchronization for holstered state. Current switch input is intentionally ignored and only active weapon state mirrors; do not silently add selection wire behavior.
3. Provide three mechanically and visually distinct offline weapon presentations and verify attachments/transitions; do not claim final art from socket measurements or stills.
4. Implement and test the required two-stage aim evaluation (camera target, then actual muzzle path/cover) on host and client; keep cosmetic muzzle positions separate from authority.
5. Complete recoil/spread, equip/switch motion, running audiovisual evidence, directional/casing feedback where appropriate, distinct weapon/UI/ambience audio, buses/levels and bounded mixing.
6. Demonstrate bounded/pooled effects with high-rate event/traffic and five-match growth measurements; timed cleanup alone is insufficient. Preserve at least the current 349 checks and real ENet suites.
7. Record balance tuning and exact evidence in the acceptance matrix. Physical-device, final-art, normal-speed motion and performance gates remain explicit rather than being inferred from functional tests.

## Later dependency order

P1.2 shared Kestrel rig/two variants/animation → P1.3 motor/camera/touch → P1.4 modular weapons/combat/audio → P1.5 Rift Foundry → P1.6 interface/player journey → P1.7 network lifecycle/performance → P1.8 integrated acceptance and distinct RC. Earlier final-art/device gates remain open even when later functional proof begins.

## Blockers

- Physical Android devices and approved performance test hardware.
- Direct Azure artifact/log downloads still return `EOF`. Bounded Checks-api WebP annotations currently work and are strictly decoded before review; older captures without valid transport remain unreviewed.
- Local Godot/Android dependencies are absent; CI is available for Godot/Android. The Blender wheel cannot load without system X11/OpenGL libraries; the committed stdlib direct-glTF route works locally and needs no Blender.

No blocker prevents P1.4 implementation. Physical-device, hotspot, GPU, PSS, thermal and final integrated-acceptance gates remain unexecuted.
