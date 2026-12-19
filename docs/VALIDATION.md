# Validation evidence

## Environment discovery (executed)

- Base checkout: `e59ee4b178c33cc549f23b218b690352d3c679e2`; only a placeholder README was present.
- Sandbox: Debian 12 x86_64, 2 CPU cores; no Godot, Java, Android SDK, `adb` or physical device was installed.
- Godot 4.5.1 release metadata and source were inspected through permitted GitHub endpoints.
- Direct Linux binary download failed because the sandbox blocked `release-assets.githubusercontent.com` (`EOF`). Native compilation was not practical because X11/OpenGL/ALSA development headers and pkg-config were absent.
- Consequently, no local Godot execution or physical-device result is claimed. The pinned GitHub Actions workflow is the execution path for engine and APK evidence.

## Automated evidence

Latest completed results are recorded below after CI runs. Until then, status is **PENDING**, not passing.

| Check | Status | Evidence |
|---|---|---|
| Godot clean import / GDScript parse | PENDING | Actions `import.log` |
| Protocol and match-rules unit tests | PENDING | Actions `unit.log`, `test-results.xml` |
| Multi-touch component test | PENDING | Actions `unit.log` |
| Solo 3D raycast/respawn/match smoke | PENDING | Actions `scene-smoke.log` |
| Two-process real ENet combat | PENDING | Actions `lan-host.log`, `lan-client.log` |
| Android Gradle APK export | PENDING | Actions `android-export.log` |
| APK signature/package/permission verification | PENDING | Actions `apksigner.log`, `apk-badging.log`, `apk-permissions.log` |
| Two physical phones over offline hotspot | NOT RUN — no devices | `DEVICE_TESTING.md` checklist |

## Reproduce

Run `bash tools/run_checks.sh /path/to/godot-4.5.1` locally, or open the repository's Actions workflow. The workflow uploads the APK, JUnit XML and a tarball containing all logs. `RELEASE_NOTES.md` links the manual prerelease when published.
