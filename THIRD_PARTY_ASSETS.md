# Third-party asset and attribution register

## Current status — original runtime assets

**No third-party art, model, texture, animation, font, audio, or weapon-definition assets are included in the RIFT OPS runtime at this milestone.** The GLBs, embedded PNG texture sets, launcher images, SVG icon, WAV effects, and shared weapon `.tres` definitions are original deterministic project-generated work. Their machine-readable provenance, source/final SHA-256 hashes, permitted use, modifications, and verification status are in [`assets/ASSET_MANIFEST.json`](assets/ASSET_MANIFEST.json).

The first GLBs are explicitly **pipeline-proof integration assets**, not a claim of final Kestrel/Foundry art acceptance. They were produced by `tools/asset_processing/generate_original_assets.py` using only the Python standard library. Raw generated texture sources live under `art_source/`, are marked with `.gdignore`, and are explicitly excluded by `export_presets.cfg`.

## External-asset intake rule

Before any external item is added, its record must include the official item and license URLs, author, exact license, acquisition date, original filename/hash, commercial/modification/redistribution permissions, required attribution, modifications, and final runtime path. Unknown-license, non-commercial, no-derivatives, editorial-only, extracted commercial-game, paid/unauthorized, or unverified items are rejected. Required license texts and notices must be retained and exposed in the game credits where applicable.

## Tools are not runtime assets

- Godot 4.5.1 is the pinned engine/toolchain; its license and copyright notices remain with the engine distribution.
- The optional Khronos `gltf-validator` npm package was used during development as an independent binary check. It is installed only under ignored `build/asset-tools/` and is not bundled in the game or required by the repository's stdlib validator.
- The `bpy` wheel was probed as a possible modeling tool but could not load in the minimal sandbox because system X11/OpenGL libraries are absent. It is not used to generate the committed assets and is not a runtime dependency.

No attribution is currently owed for third-party runtime art because none is present. This file will be updated before any external asset is accepted; original project ownership is not represented as a new public license grant.
