#!/usr/bin/env python3
"""Generate original RIFT OPS GLB/PBR assets and weapon definitions with stdlib only.

Run from any directory:
    python3 tools/asset_processing/generate_original_assets.py

The output is deterministic apart from the recorded generation date.  No external
models, textures, samples, network service or Blender installation are used.
These first assets prove the import/skin/animation path; they are not represented
as final art-direction acceptance.
"""
from __future__ import annotations

import hashlib
import json
import math
import random
import struct
import sys
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(HERE))

from geometry import (Mat4, Vec3, basis_from_y, euler, identity, local_trs, mat_mul,
                      quat_euler, quat_normalize, rotation_x, translation, tube,
                      rounded_box, box, torus, vadd, vsub, vmul, vlength,
                      inverse_rigid)
from gltf_builder import GlbBuilder, MeshBuilder
from animation_library import add_animation_clips
from rig import JOINT_SPECS, global_joint_matrices

GENERATOR_REL = "tools/asset_processing/generate_original_assets.py"
PRODUCER_RELS = [
    "tools/asset_processing/geometry.py",
    "tools/asset_processing/gltf_builder.py",
    "tools/asset_processing/animation_library.py",
    "tools/asset_processing/rig.py",
    GENERATOR_REL,
]
GENERATION_DATE = "2026-12-19"
COPYRIGHT = "Original RIFT OPS project asset; see assets/ASSET_MANIFEST.json"
WEAPON_DEFINITIONS = (
    {
        "identifier": "wpn_ar7_definition", "id": "ar7", "title": "AR-7 shared mechanics definition",
        "display_name": "AR-7", "classification": "ASSAULT RIFLE", "damage": 27.0, "rpm": 650.0,
        "magazine_size": 30, "reload_time": 2.1, "automatic": True,
        "description": "Deterministic original AR-7 mechanics; mutable ammo, cooldown and reload state excluded",
    },
    {
        "identifier": "wpn_vx9_definition", "id": "vx9", "title": "VX-9 shared mechanics definition",
        "display_name": "VX-9", "classification": "PULSE RIFLE", "damage": 21.0, "rpm": 850.0,
        "magazine_size": 32, "reload_time": 1.8, "automatic": True,
        "description": "Deterministic original VX-9 mechanics; mutable ammo, cooldown and reload state excluded",
    },
    {
        "identifier": "wpn_p11_definition", "id": "p11", "title": "P-11 shared mechanics definition",
        "display_name": "P-11", "classification": "SEMI-AUTO PISTOL", "damage": 29.0, "rpm": 400.0,
        "magazine_size": 15, "reload_time": 1.4, "automatic": False,
        "description": "Deterministic original P-11 semi-automatic mechanics; mutable runtime state excluded",
    },
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def png_chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def write_png(path: Path, width: int, height: int, pixel) -> bytes:
    rows = bytearray()
    for y in range(height):
        rows.append(0)
        for x in range(width):
            rows.extend(pixel(x, y, width, height))
    data = b"\x89PNG\r\n\x1a\n"
    data += png_chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    data += png_chunk(b"IDAT", zlib.compress(bytes(rows), 9))
    data += png_chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return data


def texture_set(name: str, base: tuple[int, int, int], accent: tuple[int, int, int]) -> dict[str, bytes]:
    """Create tileable-ish original base color, ORM and tangent normal maps."""
    directory = ROOT / "art_source" / "textures"
    size = 256
    random.seed(4757 + sum(ord(c) for c in name))

    def noise(x: int, y: int) -> float:
        return (math.sin(x * 0.071 + y * 0.037) + math.sin(x * 0.023 - y * 0.061)) * 0.25 + 0.5

    def base_pixel(x: int, y: int, w: int, h: int) -> tuple[int, int, int, int]:
        u, v = x / w, y / h
        n = noise(x, y)
        seam = 0.50 if (x % 64 in (0, 1) or y % 64 in (0, 1)) else 1.0
        scratch = 0.72 if ((x * 13 + y * 7) % 257 == 0) else 1.0
        stripe = (u > 0.78 and v > 0.12 and v < 0.20)
        factor = (0.72 + n * 0.22) * seam * scratch
        color = accent if stripe else base
        return tuple(max(0, min(255, int(c * factor))) for c in color) + (255,)

    def orm_pixel(x: int, y: int, w: int, h: int) -> tuple[int, int, int, int]:
        n = noise(x, y)
        seam = (x % 64 in (0, 1) or y % 64 in (0, 1))
        ao = int(205 + 35 * n - (45 if seam else 0))
        roughness = int(135 + 70 * n + (35 if seam else 0))
        metallic = int(155 + 45 * n)
        return (max(0, min(255, ao)), max(0, min(255, roughness)), max(0, min(255, metallic)), 255)

    def height(x: int, y: int) -> float:
        seam = 1.0 if (x % 64 in (0, 1) or y % 64 in (0, 1)) else 0.0
        return noise(x, y) * 0.12 + seam * 0.65

    def normal_pixel(x: int, y: int, w: int, h: int) -> tuple[int, int, int, int]:
        dx = height((x + 1) % w, y) - height((x - 1) % w, y)
        dy = height(x, (y + 1) % h) - height(x, (y - 1) % h)
        nx, ny, nz = -dx * 1.8, -dy * 1.8, 1.0
        length = math.sqrt(nx * nx + ny * ny + nz * nz)
        return (int((nx / length * 0.5 + 0.5) * 255), int((ny / length * 0.5 + 0.5) * 255),
                int((nz / length * 0.5 + 0.5) * 255), 255)

    return {
        "base": write_png(directory / f"{name}_base.png", size, size, base_pixel),
        "orm": write_png(directory / f"{name}_orm.png", size, size, orm_pixel),
        "normal": write_png(directory / f"{name}_normal.png", size, size, normal_pixel),
    }


def pbr_materials(glb: GlbBuilder, textures: dict[str, bytes], prefix: str,
                  colors: dict[str, tuple[float, float, float, float]],
                  metallic: dict[str, float], roughness: dict[str, float],
                  emissive: dict[str, tuple[float, float, float]] | None = None) -> dict[str, int]:
    base = glb.texture(glb.image(prefix + "_base", textures["base"]))
    orm = glb.texture(glb.image(prefix + "_orm", textures["orm"]))
    normal = glb.texture(glb.image(prefix + "_normal", textures["normal"]))
    emissive = emissive or {}
    result = {}
    for name, color in colors.items():
        material = {
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": list(color),
                "baseColorTexture": {"index": base},
                "metallicFactor": metallic.get(name, 0.35),
                "roughnessFactor": roughness.get(name, 0.55),
                "metallicRoughnessTexture": {"index": orm},
            },
            "normalTexture": {"index": normal, "scale": 0.32},
            "occlusionTexture": {"index": orm, "strength": 0.65},
        }
        if name in emissive:
            material["emissiveFactor"] = list(emissive[name])
        result[name] = glb.material(material)
    return result


def standard_colors(accent: tuple[float, float, float, float] = (0.02, 0.65, 0.72, 1.0)) -> tuple[dict, dict, dict, dict]:
    colors = {
        "fabric": (0.025, 0.040, 0.055, 1.0),
        "armor": (0.12, 0.18, 0.22, 1.0),
        "armor_light": (0.26, 0.36, 0.40, 1.0),
        "steel": (0.32, 0.38, 0.40, 1.0),
        "dark": (0.012, 0.020, 0.028, 1.0),
        "accent": accent,
        "warning": (0.95, 0.48, 0.12, 1.0),
        "visor": (0.015, 0.32, 0.38, 1.0),
    }
    metallic = {"fabric": 0.05, "armor": 0.68, "armor_light": 0.58, "steel": 0.82,
                "dark": 0.35, "accent": 0.45, "warning": 0.35, "visor": 0.25}
    roughness = {"fabric": 0.92, "armor": 0.38, "armor_light": 0.42, "steel": 0.28,
                 "dark": 0.60, "accent": 0.30, "warning": 0.48, "visor": 0.20}
    emissive = {"accent": (0.01, 0.45, 0.52), "visor": (0.01, 0.65, 0.75), "warning": (0.35, 0.12, 0.01)}
    return colors, metallic, roughness, emissive


def transformed(center: Vec3, angles: Vec3 = (0.0, 0.0, 0.0)) -> Mat4:
    return mat_mul(translation(center), euler(*angles))


def limb_weights(primary: str, secondary: str, joint: Vec3, radius: float = 0.16, amount: float = 0.32):
    def weights(p: Vec3) -> list[tuple[str, float]]:
        distance = vlength(vsub(p, joint))
        blend = max(0.0, 1.0 - distance / radius) * amount
        return [(primary, 1.0 - blend), (secondary, blend)]
    return weights


def torso_weights(p: Vec3) -> list[tuple[str, float]]:
    y = p[1]
    if y <= 1.00:
        blend = max(0.0, min(1.0, (y - 0.82) / 0.18))
        return [("pelvis", 1.0 - blend), ("spine", blend)]
    if y < 1.25:
        blend = (y - 1.00) / 0.25
        return [("spine", 1.0 - blend), ("chest", blend)]
    return [("chest", 1.0)]


def build_character(textures: dict[str, bytes], variant: str = "pipeline") -> Path:
    if variant not in ("pipeline", "alpha", "beta"):
        raise ValueError("unknown Kestrel variant: " + variant)
    names = [spec[0] for spec in JOINT_SPECS]
    builder = MeshBuilder(names)
    colors, metallic, roughness, emissive = standard_colors()
    if variant == "alpha":
        colors["armor"] = (0.10, 0.20, 0.25, 1.0)
        colors["armor_light"] = (0.20, 0.42, 0.46, 1.0)
        colors["accent"] = (0.02, 0.75, 0.82, 1.0)
        emissive["accent"] = (0.01, 0.55, 0.62)
        emissive["visor"] = (0.01, 0.70, 0.82)
    elif variant == "beta":
        colors["fabric"] = (0.055, 0.035, 0.045, 1.0)
        colors["armor"] = (0.24, 0.15, 0.16, 1.0)
        colors["armor_light"] = (0.46, 0.27, 0.20, 1.0)
        colors["accent"] = (0.95, 0.42, 0.12, 1.0)
        colors["visor"] = (0.38, 0.12, 0.025, 1.0)
        emissive["accent"] = (0.65, 0.20, 0.025)
        emissive["visor"] = (0.85, 0.28, 0.035)
        emissive["warning"] = (0.40, 0.08, 0.01)
    glb = GlbBuilder()
    materials = pbr_materials(glb, textures, "kestrel", colors, metallic, roughness, emissive)

    def add(geometry, material: str, center: Vec3 = (0.0, 0.0, 0.0), angles: Vec3 = (0.0, 0.0, 0.0),
            bone: str | None = None, weight_fn=None, smooth: bool = True, matrix: Mat4 | None = None) -> None:
        builder.add(geometry, material, matrix or transformed(center, angles), bone=bone, weight_fn=weight_fn, smooth=smooth)

    # Torso and pelvis: layered fabric, armor, plate seams and functional pouches.
    add(rounded_box((0.50, 0.26, 0.32), 16, 8, 0.30), "fabric", (0.0, 0.91, 0.0), bone="pelvis")
    add(rounded_box((0.60, 0.46, 0.34), 16, 8, 0.28), "fabric", (0.0, 1.20, 0.0), weight_fn=torso_weights)
    add(rounded_box((0.66, 0.34, 0.38), 16, 8, 0.25), "armor", (0.0, 1.29, 0.0), weight_fn=torso_weights)
    add(rounded_box((0.50, 0.25, 0.065), 12, 6, 0.22), "armor_light", (0.0, 1.29, -0.215), weight_fn=torso_weights)
    add(rounded_box((0.46, 0.26, 0.055), 12, 6, 0.22), "armor", (0.0, 1.28, 0.205), weight_fn=torso_weights)
    add(rounded_box((0.34, 0.055, 0.035), 12, 4, 0.25), "accent", (0.0, 1.34, -0.255), weight_fn=torso_weights)
    for x in (-0.19, 0.19):
        add(rounded_box((0.12, 0.18, 0.12), 10, 5, 0.25), "armor_light", (x, 1.05, -0.20), bone="spine")
        add(box((0.035, 0.40, 0.035)), "dark", (x * 0.75, 1.25, -0.245), bone="chest", smooth=False)
    add(rounded_box((0.30, 0.12, 0.14), 12, 5, 0.25), "warning", (0.0, 0.94, -0.19), bone="pelvis")

    # Neck, helmet, face and visor.
    add(tube((0.0, 1.43, 0.0), (0.0, 1.59, 0.0), 0.085, 0.075, 12), "fabric", bone="neck")
    add(rounded_box((0.29, 0.30, 0.27), 16, 8, 0.85), "fabric", (0.0, 1.67, -0.005), bone="head")
    add(rounded_box((0.33, 0.17, 0.30), 16, 6, 0.28), "armor", (0.0, 1.77, 0.005), bone="head")
    add(rounded_box((0.25, 0.075, 0.035), 12, 4, 0.20), "visor", (0.0, 1.68, -0.155), bone="head")
    add(rounded_box((0.19, 0.11, 0.045), 12, 4, 0.25), "dark", (0.0, 1.57, -0.145), bone="head")
    for x in (-0.17, 0.17):
        add(rounded_box((0.055, 0.13, 0.12), 10, 4, 0.25), "armor_light", (x, 1.68, 0.0), bone="head")

    # Arms and legs use real joint-weighted tubes plus shaped armor, not a single capsule.
    for side, sign in (("L", 1.0), ("R", -1.0)):
        shoulder = (sign * 0.26, 1.40, 0.0)
        elbow = (sign * 0.26, 1.12, -0.015)
        wrist = (sign * 0.26, 0.88, -0.055)
        upper = f"upper_arm.{side}"
        fore = f"forearm.{side}"
        hand = f"hand.{side}"
        add(tube(shoulder, elbow, 0.105, 0.082, 12), "fabric",
            weight_fn=limb_weights(upper, fore, elbow))
        add(tube(elbow, wrist, 0.082, 0.060, 12), "fabric",
            weight_fn=limb_weights(fore, upper, elbow))
        mid_upper = vmul(vadd(shoulder, elbow), 0.5)
        mid_fore = vmul(vadd(elbow, wrist), 0.5)
        add(rounded_box((0.20, 0.25, 0.20), 12, 6, 0.28), "armor", bone=upper,
            matrix=basis_from_y(vsub(elbow, shoulder), mid_upper))
        add(rounded_box((0.16, 0.22, 0.16), 12, 6, 0.25), "armor_light", bone=fore,
            matrix=basis_from_y(vsub(wrist, elbow), mid_fore))
        add(rounded_box((0.22, 0.18, 0.25), 12, 6, 0.25), "armor_light", (sign * 0.27, 1.41, 0.0), bone=upper)
        add(rounded_box((0.13, 0.15, 0.14), 12, 5, 0.30), "dark", (wrist[0], 0.84, -0.07), bone=hand)
        add(rounded_box((0.14, 0.06, 0.15), 10, 4, 0.25), "accent", (wrist[0], 0.88, -0.15), bone=hand)

        hip = (sign * 0.13, 0.84, 0.0)
        knee = (sign * 0.13, 0.43, -0.01)
        ankle = (sign * 0.13, 0.08, 0.0)
        thigh = f"thigh.{side}"
        shin = f"shin.{side}"
        foot = f"foot.{side}"
        add(tube(hip, knee, 0.14, 0.105, 12), "fabric",
            weight_fn=limb_weights(thigh, shin, knee, 0.17, 0.30))
        add(tube(knee, ankle, 0.105, 0.075, 12), "fabric",
            weight_fn=limb_weights(shin, thigh, knee, 0.17, 0.30))
        add(rounded_box((0.24, 0.29, 0.18), 12, 6, 0.25), "armor", bone=thigh,
            matrix=basis_from_y(vsub(knee, hip), vmul(vadd(hip, knee), 0.5)))
        add(rounded_box((0.19, 0.28, 0.15), 12, 6, 0.25), "armor_light", bone=shin,
            matrix=basis_from_y(vsub(ankle, knee), vmul(vadd(knee, ankle), 0.5)))
        add(rounded_box((0.22, 0.16, 0.34), 12, 6, 0.25), "dark", (sign * 0.13, 0.075, -0.09), bone=foot)
        add(rounded_box((0.23, 0.07, 0.18), 12, 4, 0.25), "armor", (sign * 0.13, 0.12, -0.20), bone=foot)
        add(rounded_box((0.16, 0.08, 0.05), 10, 4, 0.25), "accent", (sign * 0.13, 0.47, -0.13), bone=shin)

    # Appearance variants share every joint and authoritative dimension, but
    # have different equipment silhouettes as well as different palettes.
    if variant == "alpha":
        add(rounded_box((0.38, 0.46, 0.18), 14, 6, 0.24), "armor_light", (0.0, 1.25, 0.29), bone="chest")
        add(rounded_box((0.28, 0.10, 0.08), 12, 4, 0.20), "accent", (0.0, 1.39, 0.40), bone="chest")
        add(tube((0.19, 1.48, 0.20), (0.19, 1.94, 0.20), 0.014, 0.010, 8, False), "steel", bone="chest")
        add(rounded_box((0.06, 0.06, 0.06), 8, 4, 0.30), "accent", (0.19, 1.95, 0.20), bone="chest")
        add(rounded_box((0.30, 0.08, 0.36), 12, 4, 0.22), "fabric", (0.0, 1.43, 0.04), bone="chest")
        for side, sign in (("L", 1.0), ("R", -1.0)):
            add(rounded_box((0.08, 0.20, 0.24), 10, 4, 0.22), "accent", (sign * 0.39, 1.36, 0.0), bone=f"upper_arm.{side}")
    elif variant == "beta":
        add(rounded_box((0.52, 0.52, 0.25), 14, 6, 0.20), "armor", (0.0, 1.23, 0.31), bone="chest")
        add(rounded_box((0.44, 0.12, 0.08), 12, 4, 0.18), "warning", (0.0, 1.40, 0.45), bone="chest")
        add(rounded_box((0.10, 0.16, 0.34), 10, 4, 0.20), "armor_light", (0.0, 1.88, 0.02), bone="head")
        add(rounded_box((0.30, 0.12, 0.06), 12, 4, 0.18), "dark", (0.0, 1.55, -0.17), bone="head")
        for side, sign in (("L", 1.0), ("R", -1.0)):
            add(rounded_box((0.28, 0.22, 0.32), 12, 5, 0.20), "armor", (sign * 0.29, 1.43, 0.0), bone=f"upper_arm.{side}")
            add(rounded_box((0.20, 0.20, 0.08), 10, 4, 0.20), "warning", (sign * 0.14, 0.64, -0.16), bone=f"thigh.{side}")
            add(rounded_box((0.16, 0.24, 0.18), 10, 4, 0.20), "armor", (sign * 0.14, 0.25, -0.10), bone=f"shin.{side}")
    title = {"pipeline": "Kestrel", "alpha": "KestrelAlpha", "beta": "KestrelBeta"}[variant]
    mesh = glb.mesh(title + "SkinnedMesh", builder, materials, True)
    root = glb.node(title)
    joint_nodes: dict[str, int] = {}
    for name, parent, offset in JOINT_SPECS:
        joint_nodes[name] = glb.node(name, translation=list(offset))
    for name, parent, _ in JOINT_SPECS:
        if parent is not None:
            glb.nodes[joint_nodes[parent]].setdefault("children", []).append(joint_nodes[name])
    globals_ = global_joint_matrices()
    skin = glb.skin("KestrelSkeleton", [joint_nodes[name] for name in names],
                    [inverse_rigid(globals_[name]) for name in names], joint_nodes["root"])
    # Keep the skinned mesh at the scene root. glTF ignores a skinned mesh
    # node's parent transform; a root mesh avoids that ambiguity in importers.
    glb.nodes[root].update({"mesh": mesh, "skin": skin})
    glb.nodes[root].setdefault("children", []).append(joint_nodes["root"])
    # Attachment markers follow the hands during skeletal playback.
    for name, parent, offset in (
        ("weapon_primary_grip", "hand.R", (0.0, -0.07, -0.10)),
        ("weapon_support_grip", "hand.L", (0.0, -0.07, -0.10)),
        ("head_socket", "head", (0.0, 0.10, 0.0)),
    ):
        marker = glb.node(name, translation=list(offset), extras={"rift_attachment": True})
        glb.nodes[joint_nodes[parent]].setdefault("children", []).append(marker)

    add_animation_clips(glb, joint_nodes, JOINT_SPECS)

    filename = "kestrel_pipeline.glb" if variant == "pipeline" else "kestrel_" + variant + ".glb"
    path = ROOT / "assets" / "characters" / "kestrel" / filename
    glb.write(path, [root], COPYRIGHT)
    return path


def weapon_definition_text(spec: dict) -> str:
    """Return the complete deterministic Godot resource for one shared definition."""
    automatic = "true" if spec["automatic"] else "false"
    return f"""[gd_resource type=\"Resource\" script_class=\"RiftWeaponDefinition\" load_steps=2 format=3]

[ext_resource type=\"Script\" path=\"res://scripts/core/weapon_definition.gd\" id=\"1_definition\"]

[resource]
script = ExtResource(\"1_definition\")
id = &\"{spec['id']}\"
display_name = \"{spec['display_name']}\"
classification = \"{spec['classification']}\"
damage = {spec['damage']:.1f}
rpm = {spec['rpm']:.1f}
magazine_size = {spec['magazine_size']}
reload_time = {spec['reload_time']:.1f}
automatic = {automatic}
"""


def build_weapon_definitions() -> list[Path]:
    paths = []
    for spec in WEAPON_DEFINITIONS:
        path = ROOT / "assets" / "weapons" / spec["id"] / f"{spec['id']}_definition.tres"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(weapon_definition_text(spec), encoding="utf-8")
        paths.append(path)
    return paths


def build_weapon(textures: dict[str, bytes]) -> Path:
    builder = MeshBuilder()
    glb = GlbBuilder()
    colors, metallic, roughness, emissive = standard_colors((0.02, 0.62, 0.70, 1.0))
    materials = pbr_materials(glb, textures, "ar7", colors, metallic, roughness, emissive)

    def add(geometry, material: str, center: Vec3 = (0.0, 0.0, 0.0), angles: Vec3 = (0.0, 0.0, 0.0), smooth: bool = True) -> None:
        builder.add(geometry, material, transformed(center, angles), smooth=smooth)

    add(rounded_box((0.20, 0.22, 0.64), 16, 6, 0.22), "armor", (0.0, 0.0, 0.0))
    add(rounded_box((0.16, 0.15, 0.46), 12, 6, 0.22), "armor_light", (0.0, 0.0, -0.48))
    add(tube((0.0, 0.0, -0.66), (0.0, 0.0, -1.02), 0.040, 0.032, 16, False), "steel")
    add(tube((0.0, 0.0, -1.00), (0.0, 0.0, -1.09), 0.060, 0.060, 16, False), "dark")
    add(rounded_box((0.17, 0.17, 0.34), 12, 6, 0.22), "armor", (0.0, -0.01, 0.46))
    add(rounded_box((0.13, 0.30, 0.16), 12, 6, 0.22), "dark", (0.0, -0.22, 0.16), (-0.22, 0.0, 0.0))
    add(rounded_box((0.13, 0.32, 0.18), 12, 6, 0.20), "armor_light", (0.0, -0.23, -0.12), (0.13, 0.0, 0.0))
    add(rounded_box((0.07, 0.07, 0.50), 10, 4, 0.20), "dark", (0.0, 0.15, -0.10))
    for z in (-0.36, -0.20, -0.04, 0.12):
        add(box((0.19, 0.035, 0.035)), "steel", (0.0, 0.19, z), smooth=False)
    add(rounded_box((0.035, 0.10, 0.08), 10, 4, 0.20), "accent", (0.0, 0.23, -0.40))
    add(rounded_box((0.06, 0.08, 0.10), 10, 4, 0.20), "dark", (0.0, 0.22, 0.20))
    add(torus((0.0, -0.13, 0.03), 0.085, 0.014, (1.0, 0.0, 0.0), 20, 6), "steel")
    add(rounded_box((0.025, 0.08, 0.20), 10, 4, 0.20), "accent", (0.112, 0.0, -0.10))
    mesh = glb.mesh("AR7Mesh", builder, materials, False)
    root = glb.node("AR7_Vanguard")
    mesh_node = glb.node("AR7Mesh", mesh=mesh)
    glb.nodes[root].setdefault("children", []).append(mesh_node)
    for name, offset in (("weapon_primary_grip", (0.0, -0.20, 0.16)),
                         ("weapon_support_grip", (0.0, -0.03, -0.48)),
                         ("weapon_muzzle", (0.0, 0.0, -1.10)),
                         ("weapon_ejection", (0.11, 0.06, -0.06)),
                         ("weapon_magazine", (0.0, -0.22, -0.12))):
        marker = glb.node(name, translation=list(offset), extras={"rift_attachment": True})
        glb.nodes[root].setdefault("children", []).append(marker)
    path = ROOT / "assets" / "weapons" / "ar7" / "ar7_pipeline.glb"
    glb.write(path, [root], COPYRIGHT)
    return path


def build_crate(textures: dict[str, bytes]) -> Path:
    builder = MeshBuilder()
    glb = GlbBuilder()
    colors, metallic, roughness, emissive = standard_colors((0.02, 0.55, 0.62, 1.0))
    materials = pbr_materials(glb, textures, "foundry", colors, metallic, roughness, emissive)

    def add(geometry, material: str, center: Vec3 = (0.0, 0.0, 0.0), angles: Vec3 = (0.0, 0.0, 0.0), smooth: bool = True) -> None:
        builder.add(geometry, material, transformed(center, angles), smooth=smooth)

    add(rounded_box((1.40, 0.96, 1.10), 16, 6, 0.16), "armor", (0.0, 0.50, 0.0))
    add(rounded_box((1.20, 0.72, 0.055), 12, 5, 0.18), "armor_light", (0.0, 0.51, -0.57))
    add(rounded_box((1.20, 0.72, 0.055), 12, 5, 0.18), "armor_light", (0.0, 0.51, 0.57))
    for x in (-0.60, 0.60):
        for z in (-0.47, 0.47):
            add(rounded_box((0.14, 1.00, 0.14), 10, 5, 0.18), "steel", (x, 0.50, z))
    for y in (0.18, 0.82):
        add(box((1.18, 0.07, 0.035)), "warning", (0.0, y, -0.61), smooth=False)
    for x in (-0.42, 0.0, 0.42):
        add(rounded_box((0.20, 0.16, 0.04), 10, 4, 0.20), "dark", (x, 0.52, -0.61))
    add(tube((-0.42, 1.02, 0.0), (0.42, 1.02, 0.0), 0.035, 0.035, 12, False), "steel")
    add(rounded_box((0.34, 0.08, 0.03), 10, 4, 0.20), "accent", (0.0, 0.52, -0.64))
    mesh = glb.mesh("FoundryCrateMesh", builder, materials, False)
    root = glb.node("FoundryCrate")
    glb.nodes[root].setdefault("children", []).append(glb.node("FoundryCrateMesh", mesh=mesh))
    path = ROOT / "assets" / "environments" / "shared" / "foundry_crate_pipeline.glb"
    glb.write(path, [root], COPYRIGHT)
    return path


def manifest_entry(identifier: str, category: str, title: str, final_path: Path,
                   source_path: Path, description: str) -> dict:
    relative = final_path.relative_to(ROOT).as_posix()
    source_relative = source_path.relative_to(ROOT).as_posix()
    verification_status = ("deterministic text generation complete; Godot import/mechanics verification pending"
                           if final_path.suffix == ".tres" else
                           "binary generation complete; Godot import/render verification pending")
    return {
        "id": identifier,
        "category": category,
        "title": title,
        "author": "RIFT OPS project — original procedural work",
        "source": "original",
        "item_url": "",
        "license": "Project-original; owner-authorized for RIFT OPS use/modification/redistribution",
        "license_url": "",
        "acquisition_date": GENERATION_DATE,
        "original_filename": source_relative,
        "source_sha256": sha256(source_path),
        "commercial_use": "owner-authorized for RIFT OPS",
        "modification_permission": "owner-authorized for RIFT OPS",
        "redistribution_permission": "owner-authorized within RIFT OPS",
        "attribution": "RIFT OPS original procedural asset; no third-party attribution required",
        "modifications": description,
        "final_path": relative,
        "final_sha256": sha256(final_path),
        "runtime_resource": "res://" + relative,
        "verification_status": verification_status,
    }


def write_manifest(paths: list[Path]) -> None:
    entries = []
    specifications = [
        ("chr_kestrel_pipeline", "character", "Kestrel pipeline-proof rigged operator", ROOT / "assets/characters/kestrel/kestrel_pipeline.glb", "Original segmented armor/fabric mesh, 22-joint skin, 14 skeletal clips and hand sockets"),
        ("chr_kestrel_alpha", "character", "Kestrel Alpha reconnaissance variant", ROOT / "assets/characters/kestrel/kestrel_alpha.glb", "Shared 22-joint rig; reconnaissance pack, antenna, shoulder markings and cyan equipment; 14 skeletal clips"),
        ("chr_kestrel_beta", "character", "Kestrel Beta assault variant", ROOT / "assets/characters/kestrel/kestrel_beta.glb", "Shared 22-joint rig; heavy pack, helmet crest, shoulder/leg armor and amber equipment; 14 skeletal clips"),
        ("wpn_ar7_pipeline", "weapon", "AR-7 pipeline-proof rifle", ROOT / "assets/weapons/ar7/ar7_pipeline.glb", "Original modular rifle geometry and five named attachment markers"),
        ("env_foundry_crate_pipeline", "environment", "Foundry pipeline-proof cargo crate", ROOT / "assets/environments/shared/foundry_crate_pipeline.glb", "Original beveled modular cargo crate with steel, warning and Rift-accent materials"),
    ]
    for identifier, category, title, path, description in specifications:
        if path in paths:
            entries.append(manifest_entry(identifier, category, title, path, ROOT / GENERATOR_REL, description))
    for spec in WEAPON_DEFINITIONS:
        path = ROOT / "assets" / "weapons" / spec["id"] / f"{spec['id']}_definition.tres"
        if path in paths:
            entries.append(manifest_entry(spec["identifier"], "weapon_definition", spec["title"], path,
                                          ROOT / GENERATOR_REL, spec["description"]))
    # Register the pre-existing original audio/icons as well, so the validator
    # covers the whole runtime asset directory rather than only new GLBs.
    for path in sorted((ROOT / "assets" / "audio").glob("*.wav")):
        entries.append(manifest_entry("audio_" + path.stem, "audio", "Original synthesized " + path.stem,
                                      path, ROOT / "tools/generate_assets.py", "Deterministic stdlib synthesis; mono 22.05 kHz PCM"))
    for path in sorted((ROOT / "assets" / "icons").glob("*.png")):
        entries.append(manifest_entry("icon_" + path.stem, "ui", "Original launcher " + path.stem,
                                      path, ROOT / "tools/generate_assets.py", "Deterministic stdlib supersampled icon"))
    icon = ROOT / "assets" / "icon.svg"
    if icon.exists():
        entries.append(manifest_entry("icon_source", "ui", "Original RIFT OPS source icon", icon, icon,
                                      "Original project SVG; no external vector artwork"))
    source_files = []
    for source in sorted((ROOT / "art_source" / "textures").glob("*.png")):
        source_files.append({
            "path": source.relative_to(ROOT).as_posix(),
            "sha256": sha256(source),
            "origin": "original",
            "generator": GENERATOR_REL,
            "license": "Project-original; owner-authorized for RIFT OPS use/modification/redistribution",
            "export_included": False,
        })
    document = {
        "format_version": 1,
        "project": "RIFT OPS",
        "generated_by": GENERATOR_REL,
        "external_assets": [],
        "assets": entries,
        "source_files": source_files,
        "producer_sources": [{"path": relative, "sha256": sha256(ROOT / relative)} for relative in PRODUCER_RELS],
        "notes": "Pipeline-proof GLBs are original procedural integration assets, not final visual acceptance. No third-party art assets are included.",
    }
    path = ROOT / "assets" / "ASSET_MANIFEST.json"
    path.write_text(json.dumps(document, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def main() -> None:
    (ROOT / "art_source" / ".gdignore").parent.mkdir(parents=True, exist_ok=True)
    (ROOT / "art_source" / ".gdignore").write_text("", encoding="utf-8")
    character_textures = texture_set("kestrel", (145, 155, 160), (30, 190, 200))
    alpha_textures = texture_set("kestrel_alpha", (110, 150, 155), (20, 220, 230))
    beta_textures = texture_set("kestrel_beta", (150, 110, 100), (245, 130, 50))
    weapon_textures = texture_set("ar7", (130, 145, 150), (30, 180, 195))
    foundry_textures = texture_set("foundry", (125, 135, 140), (240, 165, 55))
    paths = [build_character(character_textures, "pipeline"),
             build_character(alpha_textures, "alpha"),
             build_character(beta_textures, "beta"),
             build_weapon(weapon_textures), build_crate(foundry_textures)]
    paths.extend(build_weapon_definitions())
    write_manifest(paths)
    for path in paths:
        print(f"GENERATED {path.relative_to(ROOT)} {path.stat().st_size} bytes sha256={sha256(path)}")
    print("GENERATED assets/ASSET_MANIFEST.json")
    print("NOTE: pipeline-proof assets; Godot import/render and final art review remain required")


if __name__ == "__main__":
    main()
