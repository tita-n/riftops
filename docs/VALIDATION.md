# Validation evidence

## Environment discovery (executed)

- Base checkout: `e59ee4b178c33cc549f23b218b690352d3c679e2`; only a placeholder README was present.
- Sandbox: Debian 12 x86_64, 2 CPU cores; no local Godot, Java, Android SDK, `adb` or physical device was installed.
- Godot 4.5.1 release metadata and source were inspected through permitted GitHub endpoints.
- Direct Linux binary and Actions-artifact downloads failed in this sandbox because their asset/storage endpoints returned `EOF`. No local engine execution, local APK inspection or physical-device result is claimed.
- GitHub Actions provided the actual Godot/Android execution path. Job annotations are used below because raw-log and artifact downloads were unavailable in the sandbox. Bounded Checks-api WebP chunks were strictly reconstructed with ignored local Pillow tooling and directly reviewed; this does not imply artifact ZIP/APK contents were downloaded.

## Current P1.4 partial evidence

**Run:** [52179040716 / job 161351842966](https://github.com/tita-n/riftops/actions/runs/52179040716/job/161351842966)

**Source:** `952a3f5e96b8c263d5eefe44a64b95e6597f3e71`

**Result:** all required verification steps passed in 2m59s (`2026-12-27T22:09:58Z`–`22:12:57Z`); manual prerelease publishing was skipped. This is bounded P1.4 functional evidence, not final milestone/device/integrated-release acceptance.

| Check | Result | Recorded evidence |
|---|---|---|
| Clean Godot import / GDScript parsing | PASS | Workflow import/test step and all later drivers completed |
| Unit and component assertions | PASS — 349/349 | `UNIT_RESULT passed=349 failed=0 elapsed=0.405s` |
| Movement and camera | PASS | Run `4.5000/4.5000`, sprint `6.8000/6.8000`, aim `3.0000/3.0000`, crouch `2.3000/2.3000`; jump `1.1700 m`; slide `8.0000/0.6667/1.2500`; ceiling/camera PASS with zero failures |
| Solo scene physics and match flow | PASS | `SCENE_SMOKE_EVIDENCE shots=10 hits=8 kills=2 score=5 phase=3`; real AR-7 raycasts, four-hit eliminations, respawn, completion and rematch |
| Real two-process ENet combat | PASS | Peer `655730167`; host/client each score `1`, deaths `1`, shots `8`, hits `8`, kills `2`, invalid hits `0`; client `weapon=ar7 ammo=26`; host phase `2` |
| Independent real ENet movement | PASS | Peer `678430569`; host travel `7.6552 m`, jump `1.0733 m`; client predicted travel `7.4350 m`, jump `1.0554 m`, correction `0.1985 m` (test bound `< 0.75 m`); authoritative/predicted positions recorded in annotations |
| Asset validation and smoke | PASS | 16 assets, zero errors/warnings; `ASSET_SMOKE_RESULT PASS` |
| Compatibility renderer | PASS | Menu/combat and Kestrel render steps passed under Xvfb/Mesa software OpenGL; bounded previews directly reviewed below |
| Android export and verification | PASS | Debug signature/package/API/ABI/permission checks; `org.riftops.prototype`, version `0.1.0`/`1`, minimum API 24/target 35, ARM64 libraries |
| Current candidate APK SHA-256 | `ee2f01bf1e31e9a7cee2d0ab25982e4b4f2cf1d896d7db1d6ac3e44393b530ec` | Annotation for `build/RiftOps-0.1.0-debug.apk`; unpublished and not physically installed |
| Two physical phones over an offline hotspot | **NOT RUN — no devices** | Loopback and software rendering do not prove phone hotspot, touch, GPU, thermal or performance behavior |

### Direct preview review

Chunks were numerically sorted and strict Base64, byte-count, RIFF/WebP, full-decode and 960×540 dimension checks passed before inspection:

- `build/review-52179040716/combat.png`: eight chunks, 19,932 WebP bytes, quality 0.40; WebP SHA-256 `96e4281da7b5668086de801b07db2d55f73c7ca48c71fd755a0ea083eb64cbd7`; PNG SHA-256 `60ba6df949185a03eeea19d5d6a565993c94d3c5773947ef17a84c5f56d77bbf`.
- `build/review-52179040716/kestrel-locomotion-render.png`: three chunks, 6,180 WebP bytes, quality 0.55; WebP SHA-256 `2e7017dcd9d5bb4e88e2ef88f0f43d8514104625ec1a36698f645090e8ebf1ba`; PNG SHA-256 `5cd2b336bffb2adcb87b11f88ae8ba1c4b8418d7e5f145631ec40bb5c23e25d1`.

The combat still shows `AR-7 // ASSAULT RIFLE`, `28 / 30`, target `73 HP`, and weapon/ammo text clear of controls. `SWITCH` is visible but non-functional in this slice. Kestrel remains blocky/stylized. These stills do not establish production art, normal-speed animation, foot planting, physical ergonomics, device rendering or performance. Menu/full asset-pipeline PNGs were not downloaded or reviewed. The preceding functional run `52178279973` was also strictly decoded/reviewed; its hashes and APK/artifact identities are in `phase1/milestone-p1.4.md`.

### Artifact and publication boundaries

- Latest Android/evidence artifact: ID `18003808046`, 30,562,931 bytes, digest `sha256:7aa8a512e3189095b7a15d7c83153e741cf91ce89d4d99047c7891eb171cfd8a`.
- Latest test evidence: ID `18003921505`, 440,564 bytes, digest `sha256:42d73c1f4485d786baf57f19a6ac1555403874815fc3a0f093c860534619bda2`.
- These are metadata identities only. A bounded download attempt for run `52178279973` failed with storage `EOF`; no artifact contents from either green run are claimed as inspected or independently hashed.
- Published Phase 0 `riftops-android-prototype` was rechecked after run `52179040716`: release and tag remain at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`.
- The current AR-7 candidate is unpublished. No P1.4 tag, release, PR or manual publish was created or mutated.

## Phase 0 historical automated evidence

**Run:** [50548466311 / job 155971917379](https://github.com/tita-n/riftops/actions/runs/50548466311/job/155971917379)

**Source:** `c1a0253d35a5f31c267a072f3e62e099701af84d`

**Result:** all steps passed in 2 m 27 s. The only annotation warning was GitHub's Node.js 20 deprecation notice for pinned Actions.

| Check | Result | Recorded evidence |
|---|---|---|
| Clean Godot import / GDScript parsing | PASS | `import.log`; all later drivers loaded |
| Unit and component assertions | PASS — 128/128 | `UNIT_RESULT passed=128 failed=0`; `unit.log`, `test-results.xml` |
| Multi-touch input | PASS | Independent move/look/fire/reload touches and duplicate-fire-index regression |
| Responsive deployment menu | PASS | 640×360, 800×480 and 1280×720; no horizontal overflow; Join scrolls fully into view; 88 px logical touch targets in the touch layout |
| Solo scene physics and match flow | PASS | `shots=8 hits=6 kills=2 score=5 phase=3`; real raycasts, death, respawn, score-limit result and fresh rematch |
| Real two-process ENet through production Host/Join | PASS | Both processes reported `shots=6 hits=6 kills=2`; host and client each recorded one score and one death. This used real UDP/ENet RPC on loopback, not mocked damage calls |
| Compatibility renderer | PASS | Xvfb + Mesa software OpenGL, 960×540; menu PNG saved with 13 sampled colors and solo-combat PNG with 84; `RENDER_SMOKE_RESULT PASS` |
| Android Gradle export | PASS | `android-export.log`; debug APK produced |
| APK signature and package | PASS | `apksigner verify`; package `org.riftops.prototype`, version `0.1.0`/`1`, launchable `com.godot.game.GodotApp` |
| Android API and permissions | PASS | Minimum API 24, target API 35; Internet/network-state/Wi-Fi-state present; camera/microphone/storage permissions absent |
| Native ABI | PASS | APK contains `lib/arm64-v8a/libgodot_android.so` and `lib/arm64-v8a/libc++_shared.so`; no armv7/x86/x86_64 libraries |
| Recorded run APK SHA-256 | `063f1fb8743fc0e5d85d3d59cfcfc95f9a5d2812dddb48d8ef0f9f91d80d3dc2` | `apk-sha256.log`; each CI export uses a new ephemeral debug key, so use the SHA file attached to the specific downloaded build |
| Two physical phones over an offline hotspot | **NOT RUN — no devices** | Follow `DEVICE_TESTING.md`; loopback and software rendering do not prove phone hotspot, touch or GPU behavior |

The render check proves that the Compatibility renderer produced nonblank menu/combat frames without script or rendering errors. It is not a visual design review, an Android GPU benchmark or a frame-rate claim.

## Distribution evidence

The Phase 0 manual `publish_release` workflow historically attached the exact APK, standalone SHA-256, rendered PNGs, JUnit XML and compressed logs to `riftops-android-prototype`, then moved that release tag to `$GITHUB_SHA`. **Do not run that publishing path for Phase 1 or mutate the published Phase 0 release/tag/assets.** Current P1.4 runs leave manual publishing skipped. A future Phase 1 RC requires integrated acceptance, explicit authorization and a distinct tag such as `riftops-phase1-rc1`. Always use the SHA attached to the exact authorized artifact rather than assuming independently exported debug APKs are byte-identical.

## Reproduce

```sh
bash tools/run_checks.sh /path/to/godot-4.5.1
# Debian/Ubuntu: sudo apt install xvfb xauth
bash tools/run_render_smoke.sh /path/to/godot-4.5.1
```

Logs, JUnit XML and rendered PNGs are written to the ignored `build/` directory. The Actions workflow uploads them as evidence and verifies the APK before any separately authorized manual publish step; current P1.4 runs leave that step skipped.
