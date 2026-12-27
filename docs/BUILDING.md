# Fedora development and Android build guide

## Pinned toolchain

- Godot **4.5.1 stable**, standard/linux.x86_64 (not .NET).
- GDScript and built-in ENet; no plug-ins or C# SDK.
- Java/JDK **17** for the Godot 4.5.1 Android Gradle template.
- Android SDK platform **35**, build-tools **35.0.0**, platform-tools.
- Android NDK **28.1.13356709** (the exact version in the pinned Godot template).
- Godot **4.5.1.stable** export templates, including `android_source.zip`.

The sandbox itself is Debian rather than Fedora and initially had none of these tools. GitHub release-asset CDN access was blocked, so the repository uses GitHub Actions for authoritative engine/build execution. The workflow pins every version and uploads its logs.

## Fedora setup

1. Install Godot 4.5.1 using the Fedora package if it provides that exact version, or the official Linux binary. Confirm `godot --version` reports `4.5.1.stable`.
2. Install JDK 17 and Android Studio/sdkmanager using Fedora's Java packages and Google's Android tooling documentation. Ensure `JAVA_HOME` and `ANDROID_HOME` point to JDK 17 and the SDK respectively.
3. Install the required packages:

```sh
sdkmanager 'platform-tools' 'platforms;android-35' 'build-tools;35.0.0' 'ndk;28.1.13356709'
sdkmanager --licenses
```

4. In Godot, open **Editor Settings → Export → Android** and verify the Java SDK and Android SDK paths.
5. Install Godot 4.5.1 export templates from **Editor → Manage Export Templates**.
6. Open the project, allow the initial import, then choose **Project → Install Android Build Template…**. This creates the ignored `android/` Gradle project required by the preset's `gradle_build/use_gradle_build=true` option.

## Run and test

```sh
godot --path .
bash tools/run_checks.sh godot
bash tools/run_render_smoke.sh godot
```

The check runner performs a clean headless import, unit/component tests, responsive menu geometry, solo scene physics/rematch, menu smoke and the real two-process ENet test through the production Host/Join path. It fails on process errors and GDScript parse/loading errors. Evidence is under `build/logs/` and `build/test-results.xml`.

The optional render runner requires `xvfb-run`, Xvfb and xauth (Debian/Ubuntu: `sudo apt install xvfb xauth`; Fedora: install the `xorg-x11-server-Xvfb` and `xorg-x11-xauth` packages). It uses Mesa software OpenGL under Xvfb and writes `menu-render.png`, `solo-combat-render.png` and `render-smoke.log`. This is not an Android GPU test.

## Export an APK locally

After installing the Android build template and configuring a debug keystore:

```sh
mkdir -p build
godot --headless --path . --export-debug Android "$PWD/build/RiftOps-debug.apk"
"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify --verbose --print-certs build/RiftOps-debug.apk
"$ANDROID_HOME/build-tools/35.0.0/aapt" dump badging build/RiftOps-debug.apk
```

For a production release, create a private release keystore outside Git, configure all three release keystore fields in the Android preset, use `--export-release`, and preserve the key/certificate securely. Never commit keystores or passwords. The CI-provided APK is intentionally **debug-signed** for prototyping.

## CI reproducibility

`.github/workflows/android.yml` downloads the pinned engine/templates on the GitHub runner, installs SDK/NDK, runs `tools/run_checks.sh` and `tools/run_render_smoke.sh`, installs `android_source.zip` into `android/build`, writes `android/.build_version`, exports with an ephemeral debug key, and verifies the result. Package checks cover the signature, launchable activity, API 24/35, required/optional permissions and direct ZIP inspection for arm64-only native libraries. Generated `android/`, `build/`, APKs and keystores are ignored by Git. Manual publishing remains skipped for P1.4; do not move or attach to the published Phase 0 `riftops-android-prototype` release. A future Phase 1 RC requires integrated acceptance, explicit authorization and a distinct tag.
