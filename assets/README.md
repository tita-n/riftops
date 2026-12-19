# RIFT OPS assets

All included art and audio are original procedural assets generated for this project.

- `icon.svg` is the source project icon.
- `icons/*.png` are Android launcher/adaptive icons.
- `audio/*.wav` are mono 22.05 kHz effects synthesized by `tools/generate_assets.py`.
- Arena and operative meshes are constructed from Godot primitive meshes in `scripts/game/arena.gd` and `scripts/game/player.gd`; there are no external model or texture dependencies.

Regenerate everything with:

```sh
python3 tools/generate_assets.py
```

The generator uses only the Python standard library and a fixed random seed, so audio generation is reproducible.
