# Validation evidence

## Environment discovery (executed)

- Base checkout: `e59ee4b178c33cc549f23b218b690352d3c679e2`; only a placeholder README was present.
- Sandbox: Debian 12 x86_64, 2 CPU cores; no local Godot, Java, Android SDK, `adb` or physical device was installed.
- Godot 4.5.1 release metadata and source were inspected through permitted GitHub endpoints.
- Direct Linux binary and Actions-artifact downloads failed in this sandbox because their asset/storage endpoints returned `EOF`. No local engine execution, local APK inspection or physical-device result is claimed.
- GitHub Actions provided the actual Godot/Android execution path. Job annotations are used below because raw-log and artifact downloads were unavailable in the sandbox. Bounded Checks-api WebP chunks were strictly reconstructed with ignored local Pillow tooling and directly reviewed; this does not imply artifact ZIP/APK contents were downloaded.

## Current Checkpoint A evidence

**Run:** [53197345602 / job 164736297286](https://github.com/tita-n/riftops/actions/runs/53197345602)

**Source:** `4909f3dd889e761ed2a8cf48262065598436a9b6`

**Result:** all required verification steps passed; manual prerelease publishing was skipped. Push run 53197339330 / job 164736276129 also passed at the same SHA. This is bounded Checkpoint A functional evidence, not whole-P1.4, physical-device, performance or integrated-release acceptance. Full metrics and limits are in [`phase1/checkpoint-a.md`](phase1/checkpoint-a.md).

| Check | Result | Recorded evidence |
|---|---|---|
| Clean Godot import / GDScript parsing | PASS | Workflow import/test step and all later drivers completed |
| Unit and component assertions | PASS — 411/411 | `UNIT_RESULT passed=411 failed=0 elapsed=0.442s` |
| Movement and camera | PASS | Run `4.5000/4.5000`, sprint `6.8000/6.8000`, aim `3.0000/3.0000`, crouch `2.3000/2.3000`; jump `1.1700 m`; slide `8.0000/0.6667/1.2500`; ceiling/camera PASS |
| Solo scene physics and match flow | PASS | `SCENE_SMOKE_EVIDENCE shots=10 hits=8 kills=2 score=5 phase=3`; real AR-7 raycasts, respawn, completion and rematch |
| Checkpoint A physics | PASS | `shots=3 failures=0 vx9_damage=21 p11_damage=29 cover=blocked muzzle=blocked`; real camera/muzzle rays, fake-origin rejection and distinct cover cases |
| Real ENet loadout/switch/combat | PASS | Peer `2131216000`; host/client health `71.0`, P-11 ammo `14`, VX-9 ammo `32`, reload/equip observed; client returned to `weapon=vx9` |
| Real bidirectional ENet AR-7 combat | PASS | Peer `1556153353`; host/client each score `1`, deaths `1`, shots `8`, hits `8`, kills `2`, invalid hits `0`; client `weapon=ar7 ammo=26`; host phase `2` |
| Independent real ENet movement | PASS — ONE-TICK PROXY | Peer `1169667657`; host travel `7.2559 m`, jump `1.0783 m`; client predicted travel `7.2011 m`, jump `1.1541 m`, final correction `0.0507 m`; route median/p95/max `0.2004/0.4583/0.5376 m`, 105 samples; final bound `< 0.75 m` unchanged |
| Asset validation and smoke | PASS | 16 assets, zero errors/warnings; `ASSET_SMOKE_RESULT PASS` |
| Compatibility renderer | PASS | Menu/combat and Kestrel steps passed; render driver asserted first-shot target/hit/27 damage before capture; bounded previews directly reviewed below |
| Android export and verification | PASS | Debug signature/package/API/ABI/permission checks; `org.riftops.prototype`, version `0.1.0`/`1`, minimum API 24/target 35, ARM64 libraries |
| Current candidate APK SHA-256 | `060d545d03f9cf3e83a7bea86142163ceae4c0bb7736ba36ee3f32cafbd191ae` | CI annotation for `build/RiftOps-0.1.0-debug.apk`; unpublished and not physically installed |
| Two physical phones over an offline hotspot | **NOT RUN — no devices** | Loopback and software rendering do not prove phone hotspot, touch, GPU, thermal or performance behavior |

### Direct preview review

Chunks were numerically sorted and strict Base64, byte-count, RIFF/WebP, full-decode and 960×540 dimension checks passed before inspection:

- `build/review-53197345602/combat.png`: eight chunks, 20,946 WebP bytes, quality `0.45`; WebP SHA-256 `23b5e5b6d649dc773bdcfbaa7f9fc4e04d314b36893249234efe50edab992a80`; PNG SHA-256 `69d9fbf6ddf722ec3829d9fb89e5df7a9e6e464d0d2323f6e6d3b2067520dce3`. The still shows AR-7 `29 / 30`, target `73 HP`, and a visible hit marker.
- `build/review-53197345602/kestrel-locomotion-render.png`: three chunks, 6,622 WebP bytes, quality `0.55`; WebP SHA-256 `97acce3e357cf6d64b4a45662ba861f49fec16d8a42be365ecd0a813fa9f7469`; PNG SHA-256 `4eb2d480ccdb9e3802bbfca74602b057e47bbe5e87cdde7832d2f5e6e35b81d8`. Kestrel remains blocky/stylized.

These stills do not establish production art, normal-speed animation, foot planting, physical ergonomics, device rendering or performance. Menu/full asset-pipeline PNG contents were not downloaded or reviewed.

### Artifact and publication boundaries

- Android/evidence artifact: ID `18424881320`, 30,611,558 bytes, digest `sha256:aeeed7285786c43d75e07dd6f714ca08527f0dc6eb9f9d87d6cf7bed8b5aa3c4`.
- Test evidence `RiftOps-test-evidence-92`: ID `18423937799`, 462,302 bytes, digest `sha256:f90a1fae4239e6c1764438541bf0bea337b083ae5062c12581c96978a9cf1682`.
- These are metadata identities only; no artifact ZIP/APK contents are claimed as independently downloaded or hashed.
- Published Phase 0 `riftops-android-prototype` was rechecked after the green run: release/tag remain at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`.
- The Checkpoint A candidate is unpublished. Draft PR #1 exists; no Phase 1 tag, release or manual publish was created.
- The previously accepted partial P1.4 baseline remains `f5382ab` / run 52180175452, with functional code `952a3f5` / run 52179040716. Its history is preserved in `phase1/milestone-p1.4.md` and is not conflated with Checkpoint A.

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

The Phase 0 manual `publish_release` workflow historically attached the exact APK, standalone SHA-256, rendered PNGs, JUnit XML and compressed logs to `riftops-android-prototype`, then moved that release tag to `$GITHUB_SHA`. **Do not run that publishing path for Phase 1 or mutate the published Phase 0 release/tag/assets.** Current Checkpoint A runs leave manual publishing skipped. A future Phase 1 RC requires integrated acceptance, explicit authorization and a distinct tag such as `riftops-phase1-rc1`. Always use the SHA attached to the exact authorized artifact rather than assuming independently exported debug APKs are byte-identical.

## Reproduce

```sh
bash tools/run_checks.sh /path/to/godot-4.5.1
# Debian/Ubuntu: sudo apt install xvfb xauth
bash tools/run_render_smoke.sh /path/to/godot-4.5.1
```

Logs, JUnit XML and rendered PNGs are written to the ignored `build/` directory. The Actions workflow uploads them as evidence and verifies the APK before any separately authorized manual publish step; current Checkpoint A runs leave that step skipped.
