# RIFT OPS assets

All included art and audio are original project-generated assets. See `assets/ASSET_MANIFEST.json` for per-file provenance and SHA-256 hashes, and `THIRD_PARTY_ASSETS.md` for the external-asset intake rule. No third-party runtime art is currently included.

## Existing Phase 0 assets

- `icon.svg` is the original source project icon.
- `icons/*.png` are original Android launcher/adaptive icons.
- `audio/*.wav` are original mono 22.05 kHz effects synthesized by `tools/generate_assets.py`.

Regenerate those files with:

```sh
python3 tools/generate_assets.py
```

## P1.1/P1.2 pipeline-proof GLB/PBR set

- `characters/kestrel/kestrel_pipeline.glb`: original skinned operator proof with a shared 22-joint skeleton and 14 clips.
- `characters/kestrel/kestrel_alpha.glb`: cyan reconnaissance variant with pack/antenna equipment on the identical rig.
- `characters/kestrel/kestrel_beta.glb`: amber heavy variant with pack/helmet/shoulder/leg equipment on the identical rig.
- `weapons/ar7/ar7_pipeline.glb`: original 0.55-scale runtime rifle proof with primary/support/muzzle/ejection/magazine markers.
- `environments/shared/foundry_crate_pipeline.glb`: original textured modular crate proof.

These are **integration/functional proof assets, not final visual acceptance**. `RiftOperatorPresentation` integrates the imported operators and deterministic two-bone weapon-carry animation into `RiftPlayer`; the Phase 0 primitive actor remains only as an import-failure fallback. Direct review still finds the geometry blocky/stylized, so final art and normal-speed motion gates remain open.

Regenerate the GLBs, embedded texture sources, and manifest offline with:

```sh
python3 tools/asset_processing/generate_original_assets.py
python3 tools/asset_validation/validate_assets.py
```

The producer and validator use only the Python standard library. `rig.py` supplies shared FK/IK and socket measurements; `animation_library.py` authors the complete clip set. Raw texture sources are under `art_source/textures/`; `art_source/.gdignore` and the Android `exclude_filter` keep them out of the runtime export. Godot's generated `.godot/` cache is ignored. `tests/asset_smoke.gd` checks actual Godot import, every-clip skeletal playback, variant equivalence, runtime socket distances, markers, materials, and audio; `tests/asset_render_smoke.gd` captures the imported assets through the Compatibility renderer under Xvfb.

## P1.4 shared weapon definitions

`scripts/core/weapon_catalog.gd` explicitly constructs three original shared `RiftWeaponDefinition` Resources: AR-7 (27 damage, 650 RPM, 30 rounds, 2.1 s reload, automatic), VX-9 (21, 850 RPM, 32, 1.8 s, automatic), and P-11 (29, 400 RPM, 15, 1.4 s, press-edge semi-automatic). They introduce no additional art/audio assets or runtime downloads.

The shared Resources contain mechanics only; ammunition, cooldown, reload timers and trigger latches belong to per-player `RiftWeaponRuntime` instances under `scripts/core/`. Explicit construction removes normal startup's dependence on saved `.tres`/custom-resource cache resolution as a design property; it is not a proven diagnosis of the abandoned loader failure. AR-7 is the current default; definition presence does not claim weapon selection, distinct VX-9/P-11 models, two-stage aiming or final visual acceptance.
