"""Minimal, deterministic glTF 2.0/GLB writer used by the original asset pipeline.

It intentionally implements only the features RIFT OPS needs: triangle meshes,
PBR images, rigid/blended skins, joint TRS animation and named nodes.  Keeping
the writer in-repository makes asset generation reproducible without a network
service or a particular DCC installation.
"""
from __future__ import annotations

import json
import math
import struct
from pathlib import Path
from typing import Callable, Iterable, Sequence

from geometry import (Geometry, Mat4, Vec3, column_major, identity, transform_point,
                      triangle_normal, vadd, vcross, vdot, vlength, vmul, vnorm, vsub)

WeightFunction = Callable[[Vec3], list[tuple[str, float]]]


class MeshBuilder:
    """Accumulate transformed geometry into material-specific primitives."""

    def __init__(self, joint_names: Sequence[str] | None = None) -> None:
        self.joint_names = list(joint_names) if joint_names is not None else None
        self.buckets: dict[str, dict] = {}

    def add(self, geometry: Geometry, material: str, matrix: Mat4 | None = None,
            bone: str | None = None, weight_fn: WeightFunction | None = None,
            smooth: bool = True) -> None:
        if self.joint_names is not None and bone is None and weight_fn is None:
            raise ValueError("skinned geometry needs a bone or weight_fn")
        if bone is not None and weight_fn is not None:
            raise ValueError("bone and weight_fn are mutually exclusive; choose one skinning method")
        if bone is not None and self.joint_names is not None and bone not in self.joint_names:
            raise ValueError(f"unknown joint {bone}")
        matrix = identity() if matrix is None else matrix
        source_vertices, source_uvs, source_faces = geometry
        # Flat shaded details get independent triangle vertices. Smooth organic
        # surfaces retain shared vertices and averaged normals.
        if smooth:
            vertices = [transform_point(matrix, p) for p in source_vertices]
            uvs = list(source_uvs)
            faces = list(source_faces)
        else:
            vertices: list[Vec3] = []
            uvs: list[tuple[float, float]] = []
            faces: list[tuple[int, int, int]] = []
            for a, b, c in source_faces:
                start = len(vertices)
                vertices.extend(transform_point(matrix, source_vertices[i]) for i in (a, b, c))
                uvs.extend(source_uvs[i] for i in (a, b, c))
                faces.append((start, start + 1, start + 2))
        normals = self._normals(vertices, faces, smooth)
        bucket = self.buckets.setdefault(material, {"positions": [], "normals": [], "uvs": [],
                                                           "indices": [], "weights": []})
        offset = len(bucket["positions"])
        bucket["positions"].extend(vertices)
        bucket["normals"].extend(normals)
        bucket["uvs"].extend(uvs)
        bucket["indices"].extend(tuple(offset + i for i in face) for face in faces)
        if self.joint_names is not None:
            for p in vertices:
                weights = [(bone, 1.0)] if bone is not None else weight_fn(p)  # type: ignore[misc]
                bucket["weights"].append(self._clean_weights(weights))

    @staticmethod
    def _normals(vertices: Sequence[Vec3], faces: Sequence[tuple[int, int, int]], smooth: bool) -> list[Vec3]:
        if not smooth:
            result: list[Vec3] = []
            for a, b, c in faces:
                n = triangle_normal(vertices[a], vertices[b], vertices[c])
                result.extend((n, n, n))
            return result
        accumulated = [[0.0, 0.0, 0.0] for _ in vertices]
        for a, b, c in faces:
            n = vcross(vsub(vertices[b], vertices[a]), vsub(vertices[c], vertices[a]))
            for index in (a, b, c):
                accumulated[index][0] += n[0]
                accumulated[index][1] += n[1]
                accumulated[index][2] += n[2]
        return [vnorm((n[0], n[1], n[2])) for n in accumulated]

    def _clean_weights(self, weights: list[tuple[str, float]]) -> list[tuple[int, float]]:
        assert self.joint_names is not None
        combined: dict[str, float] = {}
        for name, weight in weights:
            if name not in self.joint_names:
                raise ValueError(f"unknown skin joint {name}")
            if weight > 0.0:
                combined[name] = combined.get(name, 0.0) + weight
        selected = sorted(combined.items(), key=lambda item: item[1], reverse=True)[:4]
        total = sum(weight for _, weight in selected)
        if total <= 0.0:
            raise ValueError("skin weights must have a positive sum")
        return [(self.joint_names.index(name), weight / total) for name, weight in selected]

    @staticmethod
    def _tangents(bucket: dict) -> list[tuple[float, float, float, float]]:
        positions = bucket["positions"]
        normals = bucket["normals"]
        uvs = bucket["uvs"]
        tangents = [[0.0, 0.0, 0.0] for _ in positions]
        bitangents = [[0.0, 0.0, 0.0] for _ in positions]
        for a, b, c in bucket["indices"]:
            p0, p1, p2 = positions[a], positions[b], positions[c]
            uv0, uv1, uv2 = uvs[a], uvs[b], uvs[c]
            e1, e2 = vsub(p1, p0), vsub(p2, p0)
            du1, dv1 = uv1[0] - uv0[0], uv1[1] - uv0[1]
            du2, dv2 = uv2[0] - uv0[0], uv2[1] - uv0[1]
            determinant = du1 * dv2 - du2 * dv1
            if abs(determinant) < 1e-10:
                continue
            r = 1.0 / determinant
            tangent = vmul(vsub(vmul(e1, dv2), vmul(e2, dv1)), r)
            bitangent = vmul(vsub(vmul(e2, du1), vmul(e1, du2)), r)
            for index in (a, b, c):
                for axis in range(3):
                    tangents[index][axis] += tangent[axis]
                    bitangents[index][axis] += bitangent[axis]
        result = []
        for p, n, t, b in zip(positions, normals, tangents, bitangents):
            del p
            tv = (t[0], t[1], t[2])
            bv = (b[0], b[1], b[2])
            projected = vsub(tv, vmul(n, vdot(n, tv)))
            if vlength(projected) < 1e-8:
                projected = vnorm(vcross(n, (0.0, 0.0, 1.0)))
                if vlength(projected) < 1e-8:
                    projected = (1.0, 0.0, 0.0)
            tangent = vnorm(projected)
            handedness = -1.0 if vdot(vcross(n, tangent), bv) < 0.0 else 1.0
            result.append((tangent[0], tangent[1], tangent[2], handedness))
        return result

    def primitives(self) -> Iterable[tuple[str, dict]]:
        for material, bucket in self.buckets.items():
            if not bucket["indices"]:
                continue
            bucket["tangents"] = self._tangents(bucket)
            yield material, bucket


class GlbBuilder:
    """Build binary buffer views/accessors and serialize a self-contained GLB."""

    def __init__(self, generator: str = "RIFT OPS deterministic original asset producer 1.0") -> None:
        self.binary = bytearray()
        self.buffer_views: list[dict] = []
        self.accessors: list[dict] = []
        self.nodes: list[dict] = []
        self.meshes: list[dict] = []
        self.skins: list[dict] = []
        self.animations: list[dict] = []
        self.materials: list[dict] = []
        self.images: list[dict] = []
        self.textures: list[dict] = []
        self.samplers: list[dict] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]
        self.generator = generator

    def _view(self, payload: bytes, target: int | None = None) -> int:
        while len(self.binary) % 4:
            self.binary.append(0)
        offset = len(self.binary)
        self.binary.extend(payload)
        view = {"buffer": 0, "byteOffset": offset, "byteLength": len(payload)}
        if target is not None:
            view["target"] = target
        self.buffer_views.append(view)
        return len(self.buffer_views) - 1

    def accessor(self, values: Sequence, component_type: int, value_type: str,
                 target: int | None = None, bounds: bool = False) -> int:
        widths = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
        formats = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
        width = widths[value_type]
        flat: list = []
        for value in values:
            if width == 1:
                flat.append(value)
            else:
                if len(value) != width:
                    raise ValueError(f"expected {width} components for {value_type}")
                flat.extend(value)
        fmt = "<" + formats[component_type] * len(flat)
        view = self._view(struct.pack(fmt, *flat), target)
        accessor = {"bufferView": view, "componentType": component_type,
                    "count": len(values), "type": value_type}
        if bounds and values:
            columns = list(zip(*(value if width > 1 else (value,) for value in values)))
            accessor["min"] = [min(column) for column in columns]
            accessor["max"] = [max(column) for column in columns]
        self.accessors.append(accessor)
        return len(self.accessors) - 1

    def image(self, name: str, png: bytes) -> int:
        view = self._view(png)
        self.images.append({"name": name, "mimeType": "image/png", "bufferView": view})
        return len(self.images) - 1

    def texture(self, image: int) -> int:
        self.textures.append({"sampler": 0, "source": image})
        return len(self.textures) - 1

    def material(self, material: dict) -> int:
        self.materials.append(material)
        return len(self.materials) - 1

    def mesh(self, name: str, builder: MeshBuilder, material_indices: dict[str, int], skinned: bool) -> int:
        primitives = []
        for material, bucket in builder.primitives():
            if material not in material_indices:
                raise ValueError(f"missing material {material}")
            attributes = {
                "POSITION": self.accessor(bucket["positions"], 5126, "VEC3", 34962, True),
                "NORMAL": self.accessor(bucket["normals"], 5126, "VEC3", 34962),
                "TANGENT": self.accessor(bucket["tangents"], 5126, "VEC4", 34962),
                "TEXCOORD_0": self.accessor(bucket["uvs"], 5126, "VEC2", 34962),
            }
            if skinned:
                joints = [[joint for joint, _ in weights] + [0] * (4 - len(weights)) for weights in bucket["weights"]]
                weights = [[weight for _, weight in weights] + [0.0] * (4 - len(weights)) for weights in bucket["weights"]]
                attributes["JOINTS_0"] = self.accessor(joints, 5123, "VEC4", 34962)
                attributes["WEIGHTS_0"] = self.accessor(weights, 5126, "VEC4", 34962)
            index_component = 5123 if len(bucket["positions"]) < 65536 else 5125
            primitives.append({"attributes": attributes,
                               "indices": self.accessor([index for face in bucket["indices"] for index in face], index_component, "SCALAR", 34963),
                               "material": material_indices[material]})
        self.meshes.append({"name": name, "primitives": primitives})
        return len(self.meshes) - 1

    def node(self, name: str, **properties) -> int:
        node = {"name": name}
        node.update({key: value for key, value in properties.items() if value is not None})
        self.nodes.append(node)
        return len(self.nodes) - 1

    def skin(self, name: str, joints: Sequence[int], inverse_bind_matrices: Sequence[Mat4], skeleton: int) -> int:
        matrices = [column_major(m) for m in inverse_bind_matrices]
        accessor = self.accessor(matrices, 5126, "MAT4")
        self.skins.append({"name": name, "joints": list(joints),
                           "inverseBindMatrices": accessor, "skeleton": skeleton})
        return len(self.skins) - 1

    def animation(self, name: str, channels: Sequence[dict]) -> int:
        samplers = []
        target_channels = []
        for channel in channels:
            times = channel["times"]
            values = channel["values"]
            value_type = "VEC3" if channel["path"] == "translation" else "VEC4" if channel["path"] == "rotation" else "VEC3"
            input_accessor = self.accessor(times, 5126, "SCALAR", bounds=True)
            output_accessor = self.accessor(values, 5126, value_type)
            samplers.append({"input": input_accessor, "output": output_accessor,
                             "interpolation": channel.get("interpolation", "LINEAR")})
            target_channels.append({"sampler": len(samplers) - 1,
                                    "target": {"node": channel["node"], "path": channel["path"]}})
        self.animations.append({"name": name, "samplers": samplers, "channels": target_channels})
        return len(self.animations) - 1

    def write(self, path: Path, scene_nodes: Sequence[int], copyright_notice: str) -> None:
        while len(self.binary) % 4:
            self.binary.append(0)
        document = {
            "asset": {"version": "2.0", "generator": self.generator, "copyright": copyright_notice},
            "scene": 0,
            "scenes": [{"name": "RIFT_OPS", "nodes": list(scene_nodes)}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "materials": self.materials,
            "bufferViews": self.buffer_views,
            "accessors": self.accessors,
            "buffers": [{"byteLength": len(self.binary)}],
        }
        for key in ("skins", "animations", "images", "textures", "samplers"):
            value = getattr(self, key)
            if value:
                document[key] = value
        json_bytes = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        json_bytes += b" " * ((-len(json_bytes)) % 4)
        total = 12 + 8 + len(json_bytes) + 8 + len(self.binary)
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("wb") as output:
            output.write(struct.pack("<III", 0x46546C67, 2, total))
            output.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            output.write(json_bytes)
            output.write(struct.pack("<II", len(self.binary), 0x004E4942))
            output.write(self.binary)


def read_glb(path: Path) -> tuple[dict, bytes]:
    """Read a GLB for validation/tests without third-party packages."""
    data = path.read_bytes()
    if len(data) < 28:
        raise ValueError("GLB is too short")
    magic, version, total = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67 or version != 2 or total != len(data):
        raise ValueError("invalid GLB header")
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if json_type != 0x4E4F534A:
        raise ValueError("first GLB chunk is not JSON")
    document = json.loads(data[20:20 + json_length].decode("utf-8"))
    offset = 20 + json_length
    binary = b""
    if offset < len(data):
        binary_length, binary_type = struct.unpack_from("<II", data, offset)
        if binary_type != 0x004E4942:
            raise ValueError("second GLB chunk is not BIN")
        binary = data[offset + 8:offset + 8 + binary_length]
    return document, binary
