# Milestone P1.1 — asset pipeline/architecture proof report

## Status

**P1.1 PROOF GATE COMPLETE — original asset production, offline validation, actual Godot import/skeletal playback/render and APK packaging are demonstrated.**  
Proof commits: `ad986789708f50d17fe680ff3cf5af319c711270` and `9e3df45ff2dec60979fdc5dd443f0a202f775357`.  
Final art-direction, physical-device, performance and credits acceptance remain separate later gates; the proof geometry is not represented as final Kestrel/Foundry art.

## Implemented

- Standard-library deterministic direct-glTF/GLB producer in `tools/asset_processing/`; no runtime/network/DCC dependency.
- Original skinned Kestrel proof with 22 joints, normalized skin weights, inverse bind matrices, tangents, embedded PBR maps, hand sockets, and `idle`/`walk` skeletal clips.
- Original AR-7 proof with primary/support/muzzle/ejection/magazine markers.
- Original textured Foundry crate proof.
- Original source texture hashes and runtime asset provenance in `assets/ASSET_MANIFEST.json`; `THIRD_PARTY_ASSETS.md` records that no third-party runtime art is present.
- `art_source/.gdignore` plus explicit Android exclusions for raw sources, tools, tests, docs and the provenance manifest.
- Offline validator with machine-readable JSON, six stdlib regression/negative tests, actual Godot `tests/asset_smoke.gd`, and Xvfb `tests/asset_render_smoke.gd`.
- APK/PCK content checker for required proof asset tokens and forbidden raw/tool paths.

## Exact verification

### Local

- `python3 tools/asset_processing/generate_original_assets.py`: passed; repeated generation was byte-identical for all three GLBs and the manifest.
- `python3 -m unittest discover -s tools/asset_validation -p 'test_*.py' -v`: **6 tests passed**.
- `python3 tools/asset_validation/validate_assets.py`: **PASS, 0 errors, 0 warnings, 14 runtime assets**.
- Independent development-only Khronos `gltf-validator`: **0 errors and 0 warnings** for all three GLBs; only informational unused-material notes. The npm package was under ignored `build/asset-tools/` and is not a game dependency.

### CI — proof run

[Run 50689595815 / job 156413539641](https://github.com/tita-n/riftops/actions/runs/50689595815), commit `ad98678`, **success in 2m49s**, publishing skipped:

- Asset validator: `PASS errors=0 warnings=0 assets=14`.
- Godot asset smoke: `PASS`; evidence `bones=22`, `clips=["idle","walk"]`, `walk_pose_changed=true`, `character_meshes=1`, `weapon_meshes=1`, `crate_meshes=1`, `audio_bytes=1712`, `audio_seconds=0.189977324263039`.
- Original suite: `UNIT_RESULT passed=128 failed=0`; solo `shots=8 hits=6 kills=2 score=5 phase=3`; independent ENet host/client both passed with `shots=6 hits=6 kills=2` and convergent score/death state.
- Render: menu/combat passed; asset proof `960x540`, `sampled_colors=662`, `save_error=OK`.
- APK SHA-256: `3f2feb5cfde34f4f1f42fc6ddf4dfe203c8c0f4f9929a429bb5a2fc5c8076c7e`.

### CI — explicit APK content gate

[Run 50689988443 / job 156414771945](https://github.com/tita-n/riftops/actions/runs/50689988443), commit `9e3df45`, **success in 2m37s**, publishing skipped:

- The export step ran `tools/asset_validation/check_apk_assets.py` and completed successfully, requiring all three proof asset tokens and rejecting raw source/tool paths.
- Asset smoke again passed with 22 bones, both clips and `walk_pose_changed=true`.
- Asset render passed at 960×540 with 664 sampled colors.
- Original 128 checks, solo and independent ENet tests passed.
- APK SHA-256: `51e7de166b4257c88795f7aedf4729da4e9e7e0bdf8882f1f57a5d7448e7e41e`.
- Detailed APK token report is `build/logs/apk-asset-validation.json` in the run's uploaded evidence bundle; artifact download remains blocked in the sandbox, so no unobserved entry names are invented here.

## Evidence limitations / next gate

- CI captures exist, but direct visual review is still blocked by artifact-download `EOF`; nonblank-pixel checks are not a human art review.
- No physical Android installation, touch, hotspot, GPU, PSS or thermal test has occurred.
- P1.2 will replace/integrate the proof presentation with a shared production-oriented Kestrel rig, two appearance variants and the full animation state set, while retaining the existing authoritative actor/collision/camera boundaries.
- The published `riftops-android-prototype` release and tag remain at `d1ba73a`; no Phase 0 asset was uploaded, deleted or retagged.
