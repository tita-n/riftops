#!/usr/bin/env python3
"""Stdlib regression tests for the original asset producer/validator helpers."""
from __future__ import annotations

import json
import math
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "asset_processing"))
sys.path.insert(0, str(ROOT / "tools" / "asset_validation"))

from animation_library import clip_specs  # noqa: E402
from geometry import rounded_box  # noqa: E402
from gltf_builder import GlbBuilder, MeshBuilder, read_glb  # noqa: E402
from generate_original_assets import WEAPON_DEFINITIONS, weapon_definition_text  # noqa: E402
from rig import attachment_metrics, carry_support_offset  # noqa: E402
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
        builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "rigid", bone="root")
        builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "blended",
                    weight_fn=lambda _p: [("root", 0.25), ("child", 0.75)])
        for bucket in builder.buckets.values():
            for weights in bucket["weights"]:
                self.assertAlmostEqual(sum(weight for _, weight in weights), 1.0)
        blended = builder.buckets["blended"]["weights"][0]
        self.assertEqual({name for name, _weight in blended}, {0, 1})
        with self.assertRaises(ValueError):
            builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "material", bone="missing")
        with self.assertRaisesRegex(ValueError, "mutually exclusive"):
            builder.add(rounded_box((0.2, 0.2, 0.2), 6, 3), "material", bone="root",
                        weight_fn=lambda _p: [("child", 1.0)])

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

    def test_every_clip_has_motion_and_loop_seams_are_closed(self) -> None:
        looping = {"idle", "walk", "run", "sprint", "crouch", "aim"}
        for name, times, pose_function in clip_specs():
            with self.subTest(clip=name):
                start = pose_function(times[0])
                sampled = pose_function(times[-1] * 0.25)
                self.assertNotEqual(start, sampled, f"{name} is static at the runtime smoke sample")
                if name in looping:
                    end = pose_function(times[-1])
                    for pose_index in (0, 1):
                        self.assertEqual(set(start[pose_index]), set(end[pose_index]))
                        for joint in start[pose_index]:
                            for axis in range(3):
                                self.assertAlmostEqual(start[pose_index][joint][axis], end[pose_index][joint][axis], places=6,
                                                       msg=f"{name} loop seam does not close for {joint}")

    def test_weapon_sockets_meet_hands_through_carry_clips(self) -> None:
        for name, times, pose_function in clip_specs():
            if name in {"death", "respawn"}:
                continue  # Rifle is deliberately stowed during these transitions.
            for time in times:
                with self.subTest(clip=name, time=time):
                    rotations, offsets = pose_function(time)
                    reload_amount = math.sin(math.pi * min(1.0, max(0.0, time / 1.4))) if name == "reload" else 0.0
                    metrics = attachment_metrics(rotations, offsets, carry_support_offset(reload_amount))
                    self.assertLess(float(metrics["support_error"]), 0.001)
                    self.assertGreater(float(metrics["muzzle_forward"]), 0.25)

    def test_weapon_definitions_match_deterministic_source(self) -> None:
        expected = {
            "ar7": ("AR-7", "ASSAULT RIFLE", 27.0, 650.0, 30, 2.1, True),
            "vx9": ("VX-9", "PULSE RIFLE", 21.0, 850.0, 32, 1.8, True),
            "p11": ("P-11", "SEMI-AUTO PISTOL", 29.0, 400.0, 15, 1.4, False),
        }
        self.assertEqual({spec["id"] for spec in WEAPON_DEFINITIONS}, set(expected))
        for spec in WEAPON_DEFINITIONS:
            with self.subTest(weapon=spec["id"]):
                actual = (spec["display_name"], spec["classification"], spec["damage"], spec["rpm"],
                          spec["magazine_size"], spec["reload_time"], spec["automatic"])
                self.assertEqual(actual, expected[spec["id"]])
                text = weapon_definition_text(spec)
                path = ROOT / "assets" / "weapons" / spec["id"] / f"{spec['id']}_definition.tres"
                self.assertEqual(path.read_text(encoding="utf-8"), text)
                self.assertNotIn("fire_cooldown", text)
                self.assertNotIn("reload_remaining", text)
                self.assertNotIn("\nammo", text)

    def test_committed_character_has_real_skin_and_clips(self) -> None:
        expected_clips = {"idle", "walk", "run", "sprint", "jump", "crouch", "slide", "aim", "fire", "reload", "equip", "hit", "death", "respawn"}
        shared_joints = None
        shared_rest = None
        for variant in ("pipeline", "alpha", "beta"):
            with self.subTest(variant=variant):
                document, _binary = read_glb(ROOT / f"assets/characters/kestrel/kestrel_{variant}.glb")
                self.assertEqual(len(document.get("skins", [])), 1)
                joints = document["skins"][0]["joints"]
                self.assertEqual(len(joints), 22)
                joint_names = [document["nodes"][index]["name"] for index in joints]
                rest = [document["nodes"][index].get("translation", [0.0, 0.0, 0.0]) for index in joints]
                if shared_joints is None:
                    shared_joints, shared_rest = joint_names, rest
                self.assertEqual(joint_names, shared_joints)
                self.assertEqual(rest, shared_rest)
                animations = document.get("animations", [])
                self.assertEqual({animation["name"] for animation in animations}, expected_clips)
                for animation in animations:
                    rotation_targets = {channel["target"]["node"] for channel in animation["channels"] if channel["target"]["path"] == "rotation"}
                    self.assertEqual(rotation_targets, set(joints), animation["name"])
                for primitive in document["meshes"][0]["primitives"]:
                    self.assertIn("JOINTS_0", primitive["attributes"])
                    self.assertIn("WEIGHTS_0", primitive["attributes"])


if __name__ == "__main__":
    unittest.main()
