# Validation evidence

## Environment discovery (executed)

- Base checkout: `e59ee4b178c33cc549f23b218b690352d3c679e2`; only a placeholder README was present.
- Sandbox: Debian 12 x86_64, 2 CPU cores; no local Godot, Java, Android SDK, `adb` or physical device was installed.
- Godot 4.5.1 release metadata and source were inspected through permitted GitHub endpoints.
- Direct Linux binary and Actions-artifact downloads failed in this sandbox because their asset/storage endpoints returned `EOF`. No local engine execution, local APK inspection or physical-device result is claimed.
- GitHub Actions provided the actual Godot/Android execution path. Job annotations are used below because raw-log and artifact downloads were unavailable in the sandbox.

## Recorded automated evidence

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

The manual `publish_release` workflow repeats every check and attaches the exact APK, standalone SHA-256, rendered PNGs, JUnit XML and compressed logs to the `riftops-android-prototype` prerelease. After upload it moves the release tag to `$GITHUB_SHA` and refreshes the notes, keeping source and binary evidence aligned. Use the release page and its attached SHA file for the downloaded artifact rather than assuming it is byte-identical to the run recorded above.

## Reproduce

```sh
bash tools/run_checks.sh /path/to/godot-4.5.1
# Debian/Ubuntu: sudo apt install xvfb xauth
bash tools/run_render_smoke.sh /path/to/godot-4.5.1
```

Logs, JUnit XML and rendered PNGs are written to the ignored `build/` directory. The Actions workflow uploads them as evidence and verifies the APK before allowing the manual prerelease step to publish it.
