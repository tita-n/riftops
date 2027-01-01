# Milestone P1.3 — movement, camera and touch proof report

## Status

**FUNCTIONAL PROOF COMPLETE — final normal-speed motion, physical ergonomics, real-device/network-lifecycle and performance acceptance remain open.**

- Evidence commit: `1dd0c8f379dab1784a08bb8b99bd6ff153e1456c`.
- Current evidence: [Actions run 51985387157 / job 160731147479](https://github.com/tita-n/riftops/actions/runs/51985387157), push event, **success in 2m26s**, publishing skipped.

This milestone does not mark production art, convincing normal-speed animation, foot planting, physical touch ergonomics, two-phone hotspot behavior, GPU/PSS/thermal performance or integrated release acceptance complete.

## Implemented

- `RiftCharacterMotor` owns deterministic stance/movement rules shared by authority and prediction: normal 4.5 m/s, sprint 6.8, aim 3.0, crouch 2.3, slide initial 8.0 / 0.65 s / 1.25 s cooldown, and approximately 1.1 m jump. `RiftPlayer` retains `CharacterBody3D`, collision and `move_and_slide`.
- Real capsule stance changes, ceiling-blocked standing, jump/landing, slide state, air control and imported clip selection are connected to solo, host and client paths. Protocol VERSION 2 carries validated motor/action state without giving clients movement authority.
- Independent index-owned move/look/fire/action touches, simultaneous action edges, sensitivity settings, focus/pause cleanup and the common connection-failure cleanup path are implemented.
- Third-person camera uses a SpringArm, shoulder/aim offsets, crouch height, FOV changes and restrained recoil shake. A nested `CameraMotion` node prevents shake writes from resetting SpringArm-driven Z. Camera-only focus converges on the existing authoritative aim line; hitscan direction and networking were not changed.
- Hip/aim shoulder tuning is 0.95 m / 1.15 m with a 10 m presentation focus distance. This was added after direct still review showed the operative covering the target; screen-space regressions now guard readability.
- HUD ammunition/weapon labels clear action hit targets at 1280×720, 960×540 and 640×360. Joystick drawing and input radius use the same scale. Render captures use a deterministic `ROOK` identity instead of callsigns persisted by earlier LAN tests.
- Side review uses opposed, separated Alpha/Beta poses, outward rifle profiles and a neutral inspection light. This is review staging only, not a gameplay or final-art claim.

## Current automated evidence — run 51985387157

- `UNIT_RESULT passed=218 failed=0 elapsed=0.323s`. Coverage includes protocol/motor/rules regressions, simultaneous touch ownership and drag, focus/pause cleanup, three HUD layouts, and the real `RiftGame`→HUD connection-loss cleanup path. The connection test is component evidence, not a real host-loss or physical-device test.
- `MOTOR_SMOKE_EVIDENCE`:
  - run `4.5000/4.5000`, sprint `6.8000/6.8000`, aim `3.0000/3.0000`, crouch `2.3000/2.3000` (measured/instantaneous).
  - jump `1.1700 m`; slide initial/duration/cooldown `8.0000/0.6667/1.2500` (0.65 s target quantized to 60 Hz frames); ceiling `PASS`.
  - camera `PASS(open=4.524,wall=0.780,sep=118.27,target=11.05)`: open/wall camera distances in metres, local/target horizontal screen separation in pixels, and target-to-crosshair error in pixels in the test viewport.
- Independent-process production-Main ENet movement, peer `765072044`:
  - host travel `7.4914 m`, jump `1.0733 m`, sprint/jump/crouch true, position `(7.702799, 0.017262, 7.702799)`.
  - client predicted travel `7.3979 m`, jump `1.0682 m`, crouch true, correction `0.0844 m`, predicted position `(7.762505, 0.017263, 7.762505)` against the same authoritative position.
  - This is loopback evidence, not a physical hotspot or sustained five-match result.
- Existing authoritative combat remained green: solo `shots=8 hits=6 kills=2 score=5 phase=3`; independent ENet peer `674662940` passed host/client with score `1`, deaths `1`, shots `6`, hits `6`, kills `2`.
- Asset validation passed 16 assets with zero errors/warnings; eight stdlib asset-pipeline tests passed. Latest attachment summary: Alpha/Beta aim `0.0000000/0.0000001` and `0.0000000/0.0000001`; Alpha/Beta reload `0.0139442/0.0139493` metres.
- Compatibility renders and APK verification passed. APK SHA-256: `114937a23a33eef2c225090e4d7ad4907d9e404d3ffb3bc3b4b4f9d4829a5f0a`; package `org.riftops.prototype`, version `0.1.0`/`1`, API 24/target 35, launchable `com.godot.game.GodotApp`, ARM64 libraries verified. This candidate is not published or device-installed.
- Artifacts: Android/evidence ID `17926995951`, 30,549,321 bytes, digest `sha256:ea2ce349216b8460da4905e0ec95612bef5b6dcdbc118f3cfea091dd1d1bfec8`; test evidence ID `17925942961`, 436,059 bytes, digest `sha256:b225dc7366ff6164a39baac09985b22e315d49fa2f1b2b88f20925c37a7fafe6`.

## Direct visual review and transport correction

Run `50914702641` was functionally green, but its JPEG preview annotations were truncated at 4,096 characters. Strict reconstruction failed, so those images were **not** inspected and are not visual evidence.

The transport was changed to full-resolution lossy WebP with adaptive quality and bounded Base64 chunks, and game/asset rendering was split into separate steps. Run `51983192633` then supplied strictly decodable images and exposed real issues: operator occlusion in the side view, persisted `LAN_CLIENT` identity in the solo capture, ammo/reload overlap, and a camera collapsed onto the player despite a reported 4.6 m SpringArm length.

Fix checkpoints were run `51983931881` (`58d72c5`, HUD/identity/side staging), `51984385308` (`dd898c4`, nested camera motion), and `51984898158` (`394414b`, shoulder/focus readability). The current run `51985387157` adds cleanup regressions and exact camera metrics; its images were again strictly reconstructed and inspected.

Current ignored review copies:

- `build/review-51985387157/combat.png`: decoded from eight WebP chunks, 20,802 bytes, quality 0.45, 960×540; WebP SHA-256 `be3b875437118922f05c4208dedbc42dab3111b0574c15bca2c242a2b58b0753`.
- `build/review-51985387157/kestrel-locomotion-render.png`: decoded from three WebP chunks, 6,208 bytes, quality 0.55, 960×540; WebP SHA-256 `0aa83d9874d022fcf91f87f6ea8acdb3309dee36e5ffb494fee04fe50aca88bc`.

Direct observations:

- The combat still has the deterministic `ROOK` solo identity, a complete third-person operative rather than clipped foreground geometry, a separately visible target at the crosshair, and ammunition/weapon text clear of reload/fire controls.
- The side still shows both operators separately with distinct cyan/amber equipment and outward rifle profiles. Numeric socket checks supplement the still; the image alone does not prove every hand/foot contact.
- Arena geometry and characters remain primitive/blocky/stylized. Menu and full asset-pipeline PNGs remain artifact-only in this transport; no new review of those images is claimed.

**Not accepted from these stills:** production-art quality, convincing normal-speed animation, foot planting, physical touch ergonomics, actual device rendering, GPU/PSS/thermal performance, or integrated release readiness.

## Remaining gates / next milestone

- P1.2 final art, complete normal-speed motion/foot review and target-tier animation cost remain open.
- P1.3 physical touch cancellation/ergonomics, real hotspot/host-loss behavior and sustained device convergence remain open. Loopback and synthetic cleanup are not substitutes.
- At this historical P1.3 checkpoint, the next milestone was P1.4 modular weapons/combat/audio/effects under `acceptance-matrix.md`, preserving the then-current 218 checks. P1.4 subsequently gained bounded partial proof and a 349-check suite; see `milestone-p1.4.md` for current status.
- No physical Android, emulator, hotspot, GPU, PSS or thermal test has occurred.
- Published Phase 0 `riftops-android-prototype` remains unchanged at `d1ba73a`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. No tag or release was mutated.
