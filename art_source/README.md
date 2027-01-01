# Editable/original asset sources

This directory is intentionally ignored by Godot (`.gdignore`) and excluded from Android export. It contains deterministic original PNG texture sources used to embed PBR maps in the pipeline-proof GLBs. The authoritative reproducible source is the standard-library generator at `tools/asset_processing/generate_original_assets.py`; no downloaded or commercial-game source material is present.

Regenerate from the repository root:

```sh
python3 tools/asset_processing/generate_original_assets.py
python3 tools/asset_validation/validate_assets.py
```

Future editable masters (Blender files, layered images, audio sessions, or conversion inputs) belong here with their own provenance records. They must not be required at runtime or silently included in the APK.
