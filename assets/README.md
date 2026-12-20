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

## P1.1 pipeline-proof GLB/PBR set

- `characters/kestrel/kestrel_pipeline.glb`: original skinned operator proof with a 22-joint skeleton, idle/walk clips, hand sockets, and embedded PBR textures.
- `weapons/ar7/ar7_pipeline.glb`: original rifle proof with primary/support/muzzle/ejection/magazine markers.
- `environments/shared/foundry_crate_pipeline.glb`: original textured modular crate proof.

These are **integration/pipeline proof assets, not final visual acceptance**. The current game still uses its Phase 0 primitive actor/arena until the later milestones integrate and review the imported assets.

Regenerate the GLBs, embedded texture sources, and manifest offline with:

```sh
python3 tools/asset_processing/generate_original_assets.py
python3 tools/asset_validation/validate_assets.py
```

The producer and validator use only the Python standard library. Raw texture sources are under `art_source/textures/`; `art_source/.gdignore` and the Android `exclude_filter` keep them out of the runtime export. Godot's generated `.godot/` cache is ignored. `tests/asset_smoke.gd` checks actual Godot import, skeletal playback, markers, materials, and audio; `tests/asset_render_smoke.gd` captures the imported assets through the Compatibility renderer under Xvfb.
