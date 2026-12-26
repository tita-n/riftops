# Milestone P1.2 — Kestrel operator/animation proof report

## Status

**FUNCTIONAL/ATTACHMENT PROOF COMPLETE — final production-art, normal-speed motion and target-performance acceptance remain open.**  
Current proof commit: `9cbeec509e30e3728431d097f78024743d07bb67`.  
The operator uses original custom skinned geometry, not the Phase 0 primitive actor. Two equipment/palette variants share the same 22 joints, rest transforms, collision and attachment names. Fourteen clips play in Godot with deterministic two-bone weapon-carry poses. This is not represented as final art direction or proof of convincing motion at normal speed.

## Implemented

- Shared original rig in `tools/asset_processing/rig.py`: 22 joints, FK, deterministic two-bone IK, scaled weapon-socket measurements.
- `kestrel_pipeline.glb`, `kestrel_alpha.glb`, `kestrel_beta.glb`: identical joints/rest transforms and attachment names; Alpha has reconnaissance pack/antenna/cyan equipment, Beta has heavy pack/helmet/shoulder/leg armor/amber equipment.
- Fourteen complete-pose clips: `idle`, `walk`, `run`, `sprint`, `jump`, `crouch`, `slide`, `aim`, `fire`, `reload`, `equip`, `hit`, `death`, `respawn`.
- Nonstatic quarter-phase sampling for `aim`/`crouch`, closed loop seams, corrected equip endpoint, quaternion continuity and complete joint tracks to avoid stale blend poses.
- Fixed the prior `MeshBuilder.add` ambiguity: `bone` and `weight_fn` are mutually exclusive; deforming limb tubes use blended weights and armor remains rigid.
- AR-7 scale corrected to 0.55; its authored `-Z` barrel is no longer rotated backward. Primary/support/muzzle/magazine transforms match the offline rig constants.
- Chest-relative low-ready/aim IK keeps both hands on the weapon through locomotion, crouch, slide, fire, reload, equip and hit. Reload moves the support hand to the magazine target.
- `RiftOperatorPresentation` owns imported scene/clip/attachment presentation only. `RiftPlayer` retains collision, movement, authoritative muzzle/RPC path, health and match rules. Deterministic player-ID variant selection is consistent across peers; primitive fallback remains if import fails.
- Rifle is stowed during death/early respawn and restored after the respawn transition.

## Local verification

- `python3 -m unittest discover -s tools/asset_validation -p 'test_*.py' -v`: **8/8 passed**. Coverage includes normalized/blended skin weights, ambiguous-weight rejection, GLB round-trip/negative cases, all-joint channels, shared variant rigs, actual pose-function motion/loop seams, and weapon socket error at every carry keyframe.
- Offline FK reports effectively zero support-socket error for idle/walk/run/sprint/jump/crouch/slide/aim/fire/reload/equip/hit; reload is measured against its moving magazine target.
- `validate_assets.py`: **PASS, 0 errors, 0 warnings, 16 runtime assets**; producer hashes include geometry, GLB writer, animation library, rig and generator.
- Independent development-only Khronos validator: **0 errors / 0 warnings for all five GLBs**.
- Repeated generation: **byte-identical** GLBs and manifest.

## CI verification and failed gates

Failed results were retained and fixed rather than hidden:

- Runs `50690907675` and `50691055796`: failed an incorrect assumption of at least 22 imported Godot tracks. Replaced with direct skeletal-motion checks.
- Run `50691230808`: **6 failures** because `aim` and `crouch` keys sampled only sine zero crossings and were static. Quarter-phase keys and a stdlib motion regression fixed the authoring defect.
- Run `50909322770`: **2 failures** in the new reload measurement. The test sought mid-clip while the 0.08 s fire→reload blend still had near-zero weight. The test now isolates the authored pose with zero blend while retaining the separate event-selection check.

Earlier successful proof runs were `50691351095` (APK SHA-256 `2376fa9c88c7743c9ff19f7e9bbe8deae8fdc63d9b2670b3c04d5b88a439e8ea`) and `50691714711` (APK SHA-256 `9faa0e92172c1fffccd218ecff8a06bcec19d750ea3baa9e48f306674b00c59d`). They predate the final IK/socket correction and are not the current acceptance evidence.

### Current proof — run 50909540569

[Run 50909540569 / job 157150373146](https://github.com/tita-n/riftops/actions/runs/50909540569), commit `9cbeec5`, **success in 2m34s**, publishing skipped:

- Asset validator: `PASS errors=0 warnings=0 assets=16`.
- All 14 clips changed actual `Skeleton3D` poses on pipeline, Alpha and Beta; each rig has 22 bones and 14 imported clips.
- Both controllers imported 14 clips and attached weapon/muzzle.
- Alpha aim primary error `0.0 m`, support error `0.000000137473108452468 m`; Beta primary error `0.00000000000000532907051820075 m`, support error `0.000000252456658245137 m`.
- Mid-reload magazine error after a rendered/process frame: Alpha `0.0139462715014815 m`, Beta `0.0139464177191257 m` (required `<0.025 m`). This is recorded as sampled runtime error, not claimed to be zero.
- Original suite: `UNIT_RESULT passed=128 failed=0 elapsed=0.364s`.
- Solo: `shots=8 hits=6 kills=2 score=5 phase=3`; independent ENet host/client passed with `shots=6 hits=6 kills=2` and convergent score/death state.
- APK SHA-256: `7e8b05e7034670f712dd9eeb37f5d9bb819b252445af6504de30d9e398c2d0be`; ARM64 libraries, package `org.riftops.prototype`, version `0.1.0`/`1`, API 24/target 35 verified. The export step and five-token APK content gate passed.
- Artifacts: `RiftOps-0.1.0-android-and-evidence` ID `17485740680`, 30,466,743 bytes, digest `sha256:2b05b1a3749b14620a16eb32ac00ea53fc6fbb1e819635a4c9bfa65dcdebd9f7`; `RiftOps-test-evidence-39` ID `17485660482`, 397,973 bytes, digest `sha256:348ba51db1c70e142cc4526ecb9e91c25ac1e3d572a39ceb32cb5169a14f8519`.

## Direct visual review

Azure artifact downloads still return `EOF`. A development-only CI transport emitted a 960×540 JPEG in nine Base64 check annotations; these were reconstructed and decoded successfully:

- Review copy: ignored `build/logs/asset-pipeline-review-full.jpg`, 19,149 bytes, SHA-256 `6503535942417be97d4f5bca37b89f3f9192bde113e80137f0ca5f1edd016ddf`.
- Direct observation: Alpha cyan/reconnaissance and Beta amber/heavy equipment are visibly distinct; both operators hold their arms at the weapon. The rifles are foreshortened from the current camera, and the custom geometry remains blocky/stylized.
- **Not accepted from this image:** final production-art quality, convincing normal-speed animation, foot planting, or physical-device rendering.

### Latest separated side-angle and gameplay review

Run `51985387157` at evidence commit `1dd0c8f` supplied bounded WebP annotations that were strictly reconstructed, decoded at 960×540 and directly inspected. The opposed side staging shows both Alpha and Beta separately with distinct equipment and outward rifle profiles; the gameplay still shows a complete third-person operative, a separately visible target and non-overlapping ammo/reload controls. Review copies and hashes are recorded in `milestone-p1.3.md`.

The side view uses explicit opposed poses and neutral inspection lighting; it is not normal-speed gameplay. These stills do not accept final production art, convincing motion, foot planting, every hand contact, physical ergonomics or device rendering. Menu and full asset-pipeline PNGs remain artifact-only in the latest transport.

## Remaining gates / next milestone

- P1.3 functional proof and its remaining device/motion gates are recorded in `milestone-p1.3.md` and `acceptance-matrix.md`.
- Final art polish, front/rear/side review, normal-speed motion review and target-tier performance remain explicit P1.2/P1.8 gates.
- No physical Android, hotspot, GPU, PSS or thermal test has occurred.
- Published Phase 0 `riftops-android-prototype` remains at `d1ba73a` with six original assets; APK ID `908018344`, size 80,050,694 bytes and SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2` were rechecked unchanged.
