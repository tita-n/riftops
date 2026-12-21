#!/usr/bin/env python3
"""Offline RIFT OPS asset/provenance validator (Python standard library only).

Usage: python3 tools/asset_validation/validate_assets.py [--json build/logs/asset-validation.json]
Exit status is nonzero for errors. Warnings and skipped checks are printed and
included in the machine-readable report; they are never silently converted to passes.
"""
from __future__ import annotations

import argparse
import json
import math
import struct
import sys
import wave
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "asset_processing"))
from gltf_builder import read_glb  # noqa: E402

RUNTIME_EXTENSIONS = {".glb", ".gltf", ".png", ".wav", ".ogg", ".svg", ".jpg", ".jpeg", ".webp", ".tres", ".res"}
REQUIRED_RECORD_FIELDS = ("id", "category", "title", "author", "source", "license", "acquisition_date",
                          "original_filename", "source_sha256", "commercial_use", "modification_permission",
                          "redistribution_permission", "attribution", "modifications", "final_path",
                          "final_sha256", "runtime_resource", "verification_status")
COMPONENT = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}


class Report:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []
        self.infos: list[str] = []
        self.assets: list[dict] = []
        self.skipped: list[str] = []

    def error(self, message: str) -> None:
        self.errors.append(message)

    def warn(self, message: str) -> None:
        self.warnings.append(message)

    def info(self, message: str) -> None:
        self.infos.append(message)

    def finish(self) -> dict:
        return {"result": "PASS" if not self.errors else "FAIL", "errors": self.errors,
                "warnings": self.warnings, "infos": self.infos, "skipped": self.skipped,
                "error_count": len(self.errors), "warning_count": len(self.warnings),
                "asset_count": len(self.assets), "assets": self.assets}


def finite_numbers(values) -> bool:
    if isinstance(values, (int, float)):
        return math.isfinite(values)
    return all(finite_numbers(value) for value in values)


def accessor_values(document: dict, binary: bytes, index: int, report: Report, label: str):
    accessors = document.get("accessors", [])
    views = document.get("bufferViews", [])
    if not isinstance(index, int) or index < 0 or index >= len(accessors):
        report.error(f"{label}: invalid accessor index {index}")
        return []
    accessor = accessors[index]
    if "sparse" in accessor:
        report.error(f"{label}: sparse accessors are not supported by this pipeline")
        return []
    view_index = accessor.get("bufferView")
    if not isinstance(view_index, int) or view_index < 0 or view_index >= len(views):
        report.error(f"{label}: accessor {index} has no valid bufferView")
        return []
    view = views[view_index]
    component_type = accessor.get("componentType")
    value_type = accessor.get("type")
    if component_type not in COMPONENT or value_type not in WIDTH:
        report.error(f"{label}: unsupported accessor component/type")
        return []
    fmt, component_size = COMPONENT[component_type]
    width = WIDTH[value_type]
    count = accessor.get("count", 0)
    if not isinstance(count, int) or count < 0:
        report.error(f"{label}: invalid accessor count")
        return []
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride", width * component_size)
    required = start + (max(0, count - 1) * stride if count else 0) + width * component_size
    if start < 0 or stride < width * component_size or required > len(binary) or required > view.get("byteOffset", 0) + view.get("byteLength", 0):
        report.error(f"{label}: accessor {index} exceeds its buffer/view")
        return []
    values = []
    try:
        for item in range(count):
            offset = start + item * stride
            unpacked = struct.unpack_from("<" + fmt * width, binary, offset)
            values.append(unpacked[0] if width == 1 else unpacked)
    except struct.error as error:
        report.error(f"{label}: cannot decode accessor {index}: {error}")
        return []
    if not finite_numbers(values):
        report.error(f"{label}: accessor {index} contains NaN/infinity")
    return values


def check_view_bounds(document: dict, binary: bytes, report: Report, label: str) -> None:
    buffer_length = document.get("buffers", [{}])[0].get("byteLength", -1)
    if buffer_length > len(binary):
        report.error(f"{label}: declared buffer exceeds BIN chunk")
    for index, view in enumerate(document.get("bufferViews", [])):
        start = view.get("byteOffset", 0)
        length = view.get("byteLength", -1)
        if start < 0 or length < 0 or start + length > len(binary) or start + length > buffer_length:
            report.error(f"{label}: bufferView {index} is out of bounds")
    for index, image in enumerate(document.get("images", [])):
        if "uri" in image:
            report.error(f"{label}: external image URI is not allowed in self-contained GLB")
        if "bufferView" not in image:
            report.error(f"{label}: image {index} has no embedded bufferView")
    for index, buffer in enumerate(document.get("buffers", [])):
        if "uri" in buffer:
            report.error(f"{label}: external buffer URI is not allowed in self-contained GLB")


def png_dimensions(payload: bytes, label: str, report: Report) -> tuple[int, int] | None:
    if len(payload) < 33 or payload[:8] != b"\x89PNG\r\n\x1a\n" or payload[12:16] != b"IHDR":
        report.error(f"{label}: invalid PNG signature/IHDR")
        return None
    width, height = struct.unpack_from(">II", payload, 16)
    if width == 0 or height == 0 or width > 4096 or height > 4096:
        report.error(f"{label}: invalid/excessive PNG dimensions {width}x{height}")
        return None
    return width, height


def check_glb(path: Path, entry: dict, report: Report) -> None:
    label = path.relative_to(ROOT).as_posix()
    try:
        document, binary = read_glb(path)
    except Exception as error:
        report.error(f"{label}: {error}")
        return
    if document.get("asset", {}).get("version") != "2.0":
        report.error(f"{label}: not glTF 2.0")
    check_view_bounds(document, binary, report, label)
    nodes = document.get("nodes", [])
    node_names = {node.get("name"): index for index, node in enumerate(nodes)}
    category = entry.get("category", "")
    triangle_count = 0
    vertex_count = 0
    for mesh_index, mesh in enumerate(document.get("meshes", [])):
        for primitive_index, primitive in enumerate(mesh.get("primitives", [])):
            prefix = f"{label}: mesh {mesh_index} primitive {primitive_index}"
            attributes = primitive.get("attributes", {})
            for required in ("POSITION", "NORMAL", "TEXCOORD_0"):
                if required not in attributes:
                    report.error(f"{prefix}: missing {required}")
            if "POSITION" not in attributes or "indices" not in primitive:
                continue
            positions = accessor_values(document, binary, attributes["POSITION"], report, prefix + " POSITION")
            indices = accessor_values(document, binary, primitive["indices"], report, prefix + " indices")
            vertex_count += len(positions)
            triangle_count += len(indices) // 3
            if len(indices) % 3:
                report.error(f"{prefix}: index count is not divisible by three")
            if positions and ("min" not in document["accessors"][attributes["POSITION"]] or "max" not in document["accessors"][attributes["POSITION"]]):
                report.error(f"{prefix}: POSITION lacks min/max")
            if indices and any(not isinstance(i, int) or i < 0 or i >= len(positions) for i in indices):
                report.error(f"{prefix}: index outside POSITION count")
            if "NORMAL" in attributes:
                normals = accessor_values(document, binary, attributes["NORMAL"], report, prefix + " NORMAL")
                if len(normals) != len(positions):
                    report.error(f"{prefix}: NORMAL/POSITION count mismatch")
                elif any(abs(math.sqrt(sum(v * v for v in n)) - 1.0) > 0.02 for n in normals):
                    report.warn(f"{prefix}: non-unit normal detected")
            if "TANGENT" in attributes:
                tangents = accessor_values(document, binary, attributes["TANGENT"], report, prefix + " TANGENT")
                if len(tangents) != len(positions):
                    report.error(f"{prefix}: TANGENT/POSITION count mismatch")
            if "TEXCOORD_0" in attributes:
                uvs = accessor_values(document, binary, attributes["TEXCOORD_0"], report, prefix + " UV")
                if len(uvs) != len(positions):
                    report.error(f"{prefix}: UV/POSITION count mismatch")
            if document.get("skins"):
                for required in ("JOINTS_0", "WEIGHTS_0"):
                    if required not in attributes:
                        report.error(f"{prefix}: skinned primitive missing {required}")
                if "WEIGHTS_0" in attributes:
                    weights = accessor_values(document, binary, attributes["WEIGHTS_0"], report, prefix + " weights")
                    if len(weights) != len(positions):
                        report.error(f"{prefix}: WEIGHTS_0/POSITION count mismatch")
                    elif any(abs(sum(w) - 1.0) > 0.002 or min(w) < -0.0001 for w in weights):
                        report.error(f"{prefix}: skin weights are not normalized/nonnegative")
                if "JOINTS_0" in attributes:
                    joints = accessor_values(document, binary, attributes["JOINTS_0"], report, prefix + " joints")
                    skin_joint_count = len(document.get("skins", [{}])[0].get("joints", []))
                    if any(any(j < 0 or j >= skin_joint_count for j in row) for row in joints):
                        report.error(f"{prefix}: JOINTS_0 index outside skin")
    budgets = {"character": 30000, "weapon": 12000, "environment": 25000, "prop": 3000}
    budget = budgets.get(category, 30000)
    if triangle_count > budget:
        report.error(f"{label}: {triangle_count} triangles exceeds {category} budget {budget}")
    if triangle_count == 0:
        report.error(f"{label}: no triangles")
    # Every material used by this pipeline must have a complete embedded PBR set.
    for index, material in enumerate(document.get("materials", [])):
        pbr = material.get("pbrMetallicRoughness", {})
        if "baseColorTexture" not in pbr or "metallicRoughnessTexture" not in pbr or "normalTexture" not in material:
            report.error(f"{label}: material {index} lacks baseColor/metallicRoughness/normal textures")
    for index, image in enumerate(document.get("images", [])):
        view_index = image.get("bufferView")
        if not isinstance(view_index, int) or view_index >= len(document.get("bufferViews", [])):
            continue
        view = document["bufferViews"][view_index]
        start = view.get("byteOffset", 0)
        payload = binary[start:start + view.get("byteLength", 0)]
        dimensions = png_dimensions(payload, f"{label}: image {index}", report)
        if dimensions and max(dimensions) > 2048:
            report.warn(f"{label}: image {index} exceeds the initial 2048 px budget: {dimensions}")
    skins = document.get("skins", [])
    if category == "character":
        if len(skins) != 1:
            report.error(f"{label}: character needs exactly one skin")
        else:
            skin = skins[0]
            joints = skin.get("joints", [])
            if len(joints) < 16:
                report.error(f"{label}: character has fewer than 16 joints")
            ibm = skin.get("inverseBindMatrices")
            values = accessor_values(document, binary, ibm, report, label + " inverseBindMatrices") if ibm is not None else []
            if len(values) != len(joints):
                report.error(f"{label}: inverse bind matrix/joint count mismatch")
            if any(j < 0 or j >= len(nodes) for j in joints):
                report.error(f"{label}: skin joint node index invalid")
        animations = document.get("animations", [])
        names = {animation.get("name") for animation in animations}
        for required in ("idle", "walk", "run", "sprint", "jump", "crouch", "slide", "aim", "fire", "reload", "equip", "hit", "death", "respawn"):
            if required not in names:
                report.error(f"{label}: missing required character clip {required}")
        for animation in animations:
            if not animation.get("channels"):
                report.error(f"{label}: animation {animation.get('name')} has no channels")
            for channel in animation.get("channels", []):
                target = channel.get("target", {})
                if target.get("node") not in range(len(nodes)) or target.get("path") not in ("translation", "rotation", "scale"):
                    report.error(f"{label}: invalid animation target")
                sampler_index = channel.get("sampler")
                samplers = animation.get("samplers", [])
                if not isinstance(sampler_index, int) or sampler_index >= len(samplers):
                    report.error(f"{label}: invalid animation sampler")
                    continue
                sampler = samplers[sampler_index]
                times = accessor_values(document, binary, sampler.get("input"), report, label + " animation input")
                values = accessor_values(document, binary, sampler.get("output"), report, label + " animation output")
                if len(times) != len(values) or len(times) < 2:
                    report.error(f"{label}: animation input/output count mismatch")
                if any(times[i] >= times[i + 1] for i in range(len(times) - 1)):
                    report.error(f"{label}: animation times are not strictly increasing")
        for required in ("weapon_primary_grip", "weapon_support_grip"):
            if required not in node_names:
                report.error(f"{label}: missing character attachment {required}")
    if category == "weapon":
        for required in ("weapon_primary_grip", "weapon_support_grip", "weapon_muzzle", "weapon_ejection", "weapon_magazine"):
            if required not in node_names:
                report.error(f"{label}: missing weapon attachment {required}")
    report.assets.append({"path": label, "category": category, "bytes": path.stat().st_size,
                          "triangles": triangle_count, "vertices": vertex_count,
                          "joints": len(skins[0].get("joints", [])) if skins else 0,
                          "animations": [a.get("name") for a in document.get("animations", [])]})


def check_audio(path: Path, report: Report) -> None:
    label = path.relative_to(ROOT).as_posix()
    try:
        with wave.open(str(path), "rb") as wav:
            channels, width, rate, frames = wav.getnchannels(), wav.getsampwidth(), wav.getframerate(), wav.getnframes()
            if channels < 1 or width not in (1, 2, 3, 4) or rate < 8000 or frames <= 0:
                report.error(f"{label}: invalid WAV format")
            report.assets.append({"path": label, "category": "audio", "bytes": path.stat().st_size,
                                  "channels": channels, "sample_width": width, "sample_rate": rate,
                                  "duration_seconds": frames / rate if rate else 0.0})
    except Exception as error:
        report.error(f"{label}: invalid WAV: {error}")


def check_png(path: Path, report: Report) -> None:
    dimensions = png_dimensions(path.read_bytes(), path.relative_to(ROOT).as_posix(), report)
    if dimensions:
        report.assets.append({"path": path.relative_to(ROOT).as_posix(), "category": "image",
                              "bytes": path.stat().st_size, "dimensions": dimensions})


def check_manifest(report: Report) -> dict:
    path = ROOT / "assets" / "ASSET_MANIFEST.json"
    if not path.exists():
        report.error("assets/ASSET_MANIFEST.json is missing")
        return {}
    try:
        document = json.loads(path.read_text(encoding="utf-8"))
    except Exception as error:
        report.error(f"invalid asset manifest: {error}")
        return {}
    entries = document.get("assets", [])
    ids = set()
    paths = set()
    for entry in entries:
        identifier = entry.get("id", "<missing>")
        if identifier in ids:
            report.error(f"duplicate asset id {identifier}")
        ids.add(identifier)
        for field in REQUIRED_RECORD_FIELDS:
            if field not in entry:
                report.error(f"{identifier}: missing provenance field {field}")
        final_path = entry.get("final_path", "")
        if final_path in paths:
            report.error(f"duplicate final path {final_path}")
        paths.add(final_path)
        if entry.get("source") == "external":
            if entry.get("verification_status") != "verified":
                report.error(f"{identifier}: external asset is not license-verified")
            if not entry.get("item_url") or not entry.get("license_url"):
                report.error(f"{identifier}: external asset lacks official item/license URL")
        target = ROOT / final_path
        if not target.is_file():
            report.error(f"{identifier}: final asset missing: {final_path}")
            continue
        import hashlib
        digest = hashlib.sha256(target.read_bytes()).hexdigest()
        if digest != entry.get("final_sha256"):
            report.error(f"{identifier}: final SHA-256 mismatch; regenerate manifest/assets")
        source = ROOT / entry.get("original_filename", "")
        if not source.is_file():
            report.error(f"{identifier}: original source missing: {source}")
        else:
            source_digest = hashlib.sha256(source.read_bytes()).hexdigest()
            if source_digest != entry.get("source_sha256"):
                report.error(f"{identifier}: source SHA-256 mismatch; regenerate manifest/assets")
    for path in sorted((ROOT / "assets").rglob("*")):
        if not path.is_file() or path.suffix.lower() not in RUNTIME_EXTENSIONS:
            continue
        relative = path.relative_to(ROOT).as_posix()
        if relative not in paths:
            report.error(f"runtime asset lacks provenance record: {relative}")
    import hashlib
    for source in document.get("source_files", []):
        relative = source.get("path", "")
        target = ROOT / relative
        if not relative.startswith("art_source/") or not target.is_file():
            report.error(f"invalid/missing registered source file: {relative}")
            continue
        if hashlib.sha256(target.read_bytes()).hexdigest() != source.get("sha256"):
            report.error(f"source file SHA-256 mismatch: {relative}")
        if source.get("origin") != "original" or not source.get("license"):
            report.error(f"source file lacks original-license provenance: {relative}")
        if source.get("export_included") is not False:
            report.error(f"raw source must be excluded from export: {relative}")
    producer_paths = set()
    for source in document.get("producer_sources", []):
        relative = source.get("path", "")
        target = ROOT / relative
        producer_paths.add(relative)
        if not relative.startswith("tools/asset_processing/") or not target.is_file():
            report.error(f"invalid/missing registered producer source: {relative}")
            continue
        if hashlib.sha256(target.read_bytes()).hexdigest() != source.get("sha256"):
            report.error(f"producer source SHA-256 mismatch: {relative}")
    for required in ("geometry.py", "gltf_builder.py", "animation_library.py", "rig.py", "generate_original_assets.py"):
        if "tools/asset_processing/" + required not in producer_paths:
            report.error(f"producer source lacks provenance record: {required}")
    return document


def check_source_exclusions(report: Report) -> None:
    if not (ROOT / "art_source" / ".gdignore").exists():
        report.error("art_source/.gdignore is missing")
    preset = ROOT / "export_presets.cfg"
    if preset.exists() and "art_source/*" not in preset.read_text(encoding="utf-8"):
        report.error("Android export exclude_filter does not explicitly exclude art_source/*")
    ignore = ROOT / ".gitignore"
    if ignore.exists() and ".godot/" not in ignore.read_text(encoding="utf-8"):
        report.error(".godot/ is not ignored")
    for path in (ROOT / "art_source" / "textures").glob("*.png"):
        dimensions = png_dimensions(path.read_bytes(), path.relative_to(ROOT).as_posix(), report)
        if dimensions:
            report.info(f"source texture {path.name}: {dimensions[0]}x{dimensions[1]}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", dest="json_path", default="build/logs/asset-validation.json")
    args = parser.parse_args()
    report = Report()
    document = check_manifest(report)
    entries = {entry.get("final_path"): entry for entry in document.get("assets", [])}
    for path in sorted((ROOT / "assets").rglob("*.glb")):
        relative = path.relative_to(ROOT).as_posix()
        if relative in entries:
            check_glb(path, entries[relative], report)
    for path in sorted((ROOT / "assets" / "audio").glob("*.wav")):
        check_audio(path, report)
    for path in sorted((ROOT / "assets" / "icons").glob("*.png")):
        check_png(path, report)
    icon = ROOT / "assets" / "icon.svg"
    if icon.exists():
        try:
            ET.parse(icon)
            report.info("assets/icon.svg: XML parse passed")
        except Exception as error:
            report.error(f"assets/icon.svg: {error}")
    check_source_exclusions(report)
    result = report.finish()
    output = ROOT / args.json_path
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    for message in result["errors"]:
        print("ASSET_ERROR", message)
    for message in result["warnings"]:
        print("ASSET_WARNING", message)
    for message in result["infos"]:
        print("ASSET_INFO", message)
    for message in result["skipped"]:
        print("ASSET_SKIPPED", message)
    print(f"ASSET_VALIDATION_RESULT {result['result']} errors={result['error_count']} warnings={result['warning_count']} assets={result['asset_count']} report={args.json_path}")
    return 1 if result["errors"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
