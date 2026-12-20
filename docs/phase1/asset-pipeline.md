# Phase 1 asset pipeline

## Status

**IN PROGRESS — P1.1 pipeline-proof implementation is present; Godot import/render and final art acceptance are not yet passed.**
The baseline had original stdlib-generated PNG/WAV files and runtime primitive meshes only. The current branch adds a stdlib direct-glTF producer, original skinned/animated GLB proof assets, embedded PBR texture sets, provenance records and offline validation. These proof assets are not yet integrated into gameplay and are not final art.

## Required repository layout

```text
art_source/                 # editable/original masters; .gdignore, never runtime-exported
  characters/
  weapons/
  environments/
  animations/
  textures/
  audio/
  references/
assets/
  characters/kestrel/       # optimized runtime GLB + reproducible import settings
  weapons/{ar7,vx9,p11}/
  environments/{shared,rift_foundry}/
  props/
  materials/
  textures/
  animations/
  audio/
  effects/
  ui/
resources/
  weapons/ characters/ movement/ graphics/ audio/
scripts/
  gameplay/ presentation/ networking/ ui/ diagnostics/
tools/
  asset_processing/
  asset_validation/
  build/
```

Existing `assets/` and `scripts/` files will be migrated incrementally; duplicate parallel game systems will not be created merely to match this layout.

## Provenance and licensing rule

Preference order: original project-created assets → verified public domain/CC0 → verified commercial-compatible CC BY with attribution → other explicitly compatible licenses. No paid asset, account, restricted download, commercial-game extraction or unverified reupload is authorized.

Every external item requires a record with: identifier/category/title/author/official source/item URL/license identifier and URL/acquisition date/original filename and SHA-256/commercial/modification/redistribution permissions/attribution/modifications/final path/runtime resource/verification status. License text and required notices must be retained and exposed in-game where required.

Original assets will also be registered so validators can distinguish project-created work from missing provenance. Original project assets are cleared for use/modification/redistribution **within RIFT OPS under the owner's directive**; no separate public license or external redistribution right is invented.

Create `THIRD_PARTY_ASSETS.md` and a machine-readable register during P1.1. Unknown, non-commercial, no-derivatives, editorial-only or incompatible share-alike items are rejected/escalated, not silently accepted.

## Format route

- **Runtime interchange:** optimized GLB is preferred; glTF 2.0 with local dependencies is supported where appropriate.
- **FBX:** source/conversion input only where Godot 4.5.1 import is verified. Incorrect skinning/animation must go through reproducible headless Blender → GLB conversion; successful file import alone is not acceptance.
- **OBJ:** static props only after importer verification or Blender conversion; never skeletal characters.
- **Blender:** optional original editable masters and headless cleanup/conversion when available. The permitted PyPI `bpy==4.5.1` wheel was probed, but this minimal sandbox lacks `libXrender`, `libXfixes`, `libXi`, `libxkbcommon`, `libSM`, `libICE` and `libGL`; it is not claimed as a working local tool. The committed P1.1 proof therefore uses the reproducible stdlib direct-glTF producer instead. Blender is not a runtime dependency.
- **Textures:** base color in sRGB; normal/roughness/metallic/AO as non-color data; packed ORM where supported; verified Godot normal orientation, mipmaps and deliberate ETC2/ASTC choices. Measure APK and texture-memory impact before enabling compression broadly.
- **Audio:** low-latency short WAV effects; compressed Ogg for long ambience/music when an offline encoder is available. No runtime download or external audio service.

Exact Godot 4.5.1 importer capabilities and import presets will be verified against the pinned source/editor before claiming FBX/OBJ support.

## Asset standards

- One Godot unit = one meter; Y-up; established actor forward = local negative Z.
- Apply predictable root scale/rotation; no negative or unintended nonuniform scale.
- Stable lowercase identifiers such as `chr_kestrel_body.glb`, `wpn_ar7_vanguard.glb`, `env_foundry_wall_01.glb`, `tex_foundry_steel_orm.png`, `sfx_ar7_fire_01.wav`.
- Shared humanoid skeleton for appearance variants; equivalent authoritative collision/hit regions across variants.
- Stable attachments: `weapon_primary_grip`, `weapon_support_grip`, `weapon_muzzle`, `weapon_ejection`, `weapon_magazine` (or documented equivalents).
- Render meshes separate from simplified collision proxies; no detailed moving concave collision.
- Validate mesh normals/tangents/UVs/materials, skeleton hierarchy, skin weights, animation tracks, embedded/external textures, pivots and muzzle transforms.

## Initial LOD0 budgets (not measured achievements)

| Asset | Starting budget |
|---|---:|
| Operator | 18,000–30,000 triangles |
| Primary weapon | 5,000–12,000 triangles |
| Secondary weapon | 3,000–6,000 triangles |
| Common prop | 300–3,000 triangles |
| Major landmark | 5,000–25,000 triangles |
| Common environment texture | 512–1024 px |
| Important character/weapon texture | 1024–2048 px |

Add lower LODs only where measurements justify them and silhouettes remain intact.

## Validator requirements

A repeatable offline command/Godot entry point will report, as applicable:

- Missing resource references, materials, required bones, clips and attachment markers.
- Missing provenance/license records and unverified external assets.
- Unsupported runtime formats or dependencies on files outside the bundle.
- Texture dimensions/color-space expectations and over-budget geometry.
- Mesh/triangle/skin/animation statistics when available.
- Broken Godot resource references and incorrect export inclusion.
- Raw `art_source/` exclusion and generated `.godot/` cache exclusion.

The validator must run without network access and produce machine-readable results plus a nonzero exit on errors. Warnings and skipped checks will be reported explicitly.

## P1.1 demonstration gate

Before operator/content expansion, demonstrate actual Godot loading/rendering and Android inclusion of:

1. One textured static environment model.
2. One rigged humanoid with at least one valid skeletal animation.
3. One weapon model with stable attachments.
4. One PBR material set.
5. One sound effect.

A directory tree or documentation alone does not satisfy this gate. Temporary integration assets must be labeled temporary and cannot satisfy final visual acceptance.
