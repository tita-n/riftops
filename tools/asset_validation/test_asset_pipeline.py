#!/usr/bin/env python3
"""Stdlib regression tests for the original asset producer/validator helpers."""
from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "asset_processing"))
sys.path.insert(0, str(ROOT / "tools" / "asset_validation"))

from geometry import rounded_box  # noqa: E402
from gltf_builder import GlbBuilder, MeshBuilder, read_glb  # noqa: E402
from validate_assets import Report, accessor_values, png_dimensions  # noqa: E402


class AssetPipelineTests(unittest.TestCase):
    def test_closed_rounded_geometry_has_triangles_and_uvs(self) -> None:
        vertices, uvs, faces = rounded_box((1.0, 2.0, 3.0), 8, 4)
        self.assertGreater(len(vertices), 8)
        self.assertEqual(len(vertices), len(uvs))
        self.assertGreater(len(faces), 12)
        self.assertTrue(all(len(face) == 3 for face in faces))
        self.assertTrue(all(0 <= index < len(vertices) for face in faces for index in face))

    def test_skin_weights_are_normalized_and_unknown_bones_fail(self) -> None:
        builder = MeshBuilder(["root", "child"])
        builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "material", bone="root",
                    weight_fn=lambda _p: [("root", 0.25), ("child", 0.75)])
        bucket = next(iter(builder.buckets.values()))
        for weights in bucket["weights"]:
            self.assertAlmostEqual(sum(weight for _, weight in weights), 1.0)
        with self.assertRaises(ValueError):
            builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "material", bone="missing")

    def test_glb_round_trip(self) -> None:
        builder = MeshBuilder()
        builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "material")
        glb = GlbBuilder()
        material = glb.material({"name": "material", "pbrMetallicRoughness": {}})
        mesh = glb.mesh("mesh", builder, {"material": material}, False)
        root = glb.node("root", mesh=mesh)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "proof.glb"
            glb.write(path, [root], "test")
            document, binary = read_glb(path)
            self.assertEqual(document["asset"]["version"], "2.0")
            self.assertEqual(document["meshes"][0]["name"], "mesh")
            self.assertGreater(len(binary), 0)
            path.write_bytes(b"not a glb")
            with self.assertRaises(ValueError):
                read_glb(path)

    def test_out_of_bounds_accessor_is_an_error(self) -> None:
        report = Report()
        document = {"accessors": [{"bufferView": 0, "componentType": 5126, "count": 4, "type": "VEC3"}],
                    "bufferViews": [{"byteOffset": 0, "byteLength": 4}]}
        values = accessor_values(document, b"\0" * 4, 0, report, "test")
        self.assertEqual(values, [])
        self.assertTrue(report.errors)

    def test_bad_png_is_an_error(self) -> None:
        report = Report()
        self.assertIsNone(png_dimensions(b"not png", "bad", report))
        self.assertTrue(report.errors)

    def test_committed_character_has_real_skin_and_clips(self) -> None:
        document, _binary = read_glb(ROOT / "assets/characters/kestrel/kestrel_pipeline.glb")
        self.assertEqual(len(document.get("skins", [])), 1)
        self.assertGreaterEqual(len(document["skins"][0]["joints"]), 16)
        self.assertEqual({animation["name"] for animation in document.get("animations", [])}, {"idle", "walk"})
        for primitive in document["meshes"][0]["primitives"]:
            self.assertIn("JOINTS_0", primitive["attributes"])
            self.assertIn("WEIGHTS_0", primitive["attributes"])


if __name__ == "__main__":
    unittest.main()
