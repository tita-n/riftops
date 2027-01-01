"""Original deterministic skeletal animation clips for the shared Kestrel rig.

Poses are joint-local Euler rotations/translations sampled into quaternion glTF
channels. Deterministic two-bone IK keeps the scaled AR-7 in both hand sockets;
world movement and gameplay authority remain in the game, never in these clips.
"""
from __future__ import annotations

import math
from typing import Callable

from geometry import (Vec3, quat_euler, quat_matrix, quat_mul, quat_normalize,
                      transform_point, transform_vector, vadd)
from rig import carry_support_offset, forward_kinematics, weapon_arm_pose

Pose = tuple[dict[str, Vec3], dict[str, Vec3]]
PoseFunction = Callable[[float], Pose]


def _clamp(value: float) -> float:
    return min(1.0, max(0.0, value))


def _weapon(rotations: dict[str, Vec3], offsets: dict[str, Vec3], aim: float = 0.0,
            recoil: float = 0.0, reload_amount: float = 0.0) -> Pose:
    """Low-ready/aim carry with measured primary, support and magazine targets."""
    aim = _clamp(aim)
    recoil = _clamp(recoil)
    reload_amount = _clamp(reload_amount)
    matrices, quaternions = forward_kinematics(rotations, offsets)
    chest_q = quaternions["chest"]
    shoulder = transform_point(matrices["upper_arm.R"], (0.0, 0.0, 0.0))
    chest_offset = (
        0.26,
        -0.25 + 0.10 * aim + 0.025 * reload_amount,
        0.02 - 0.08 * aim + 0.08 * recoil + 0.025 * reload_amount,
    )
    right_wrist = vadd(shoulder, transform_vector(quat_matrix(chest_q), chest_offset))
    hand_angles = (-0.25 * (1.0 - aim) + 0.12 * recoil + 0.18 * reload_amount, 0.0, 0.0)
    hand_q = quat_normalize(quat_mul(chest_q, quat_euler(*hand_angles)))
    support_offset = carry_support_offset(reload_amount)
    return weapon_arm_pose(rotations, offsets, right_wrist, support_offset=support_offset, hand_global_q=hand_q), offsets


def _locomotion(t: float, duration: float, stride: float, lean: float, bounce: float) -> Pose:
    phase = 2.0 * math.pi * t / duration
    swing = math.sin(phase)
    rotations = {
        "thigh.L": (stride * swing, 0.0, 0.0),
        "thigh.R": (-stride * swing, 0.0, 0.0),
        "shin.L": (max(0.0, -swing) * stride * 1.15, 0.0, 0.0),
        "shin.R": (max(0.0, swing) * stride * 1.15, 0.0, 0.0),
        "foot.L": (-0.12 * swing, 0.0, 0.0),
        "foot.R": (0.12 * swing, 0.0, 0.0),
        "chest": (lean, 0.035 * swing, 0.0),
        "head": (-lean * 0.45, -0.025 * swing, 0.0),
    }
    return _weapon(rotations, {"pelvis": (0.0, bounce * abs(swing), 0.0)})


def _idle(t: float) -> Pose:
    phase = 2.0 * math.pi * t / 2.0
    rotations = {
        "chest": (0.018 * math.sin(phase), 0.0, 0.0),
        "head": (0.0, 0.035 * math.sin(phase * 0.5), 0.0),
    }
    return _weapon(rotations, {"pelvis": (0.0, 0.012 * math.sin(phase), 0.0)})


def _walk(t: float) -> Pose:
    return _locomotion(t, 1.0, 0.48, 0.025, 0.022)


def _run(t: float) -> Pose:
    return _locomotion(t, 0.75, 0.68, 0.09, 0.035)


def _sprint(t: float) -> Pose:
    return _locomotion(t, 0.65, 0.82, 0.16, 0.045)


def _aim(recoil: float = 0.0) -> dict[str, Vec3]:
    return {
        "chest": (0.07 - recoil * 0.12, 0.0, 0.0),
        "head": (-0.04 + recoil * 0.05, 0.0, 0.0),
    }


def _aim_idle(t: float) -> Pose:
    phase = 2.0 * math.pi * t
    rotations = _aim()
    rotations["chest"] = (0.07 + 0.012 * math.sin(phase), 0.0, 0.0)
    return _weapon(rotations, {"pelvis": (0.0, 0.006 * math.sin(phase), 0.0)}, 1.0)


def _crouch(t: float) -> Pose:
    phase = 2.0 * math.pi * t
    rotations = {
        "pelvis": (0.18, 0.0, 0.0),
        "spine": (0.12, 0.0, 0.0),
        "chest": (0.16 + 0.012 * math.sin(phase), 0.0, 0.0),
        "thigh.L": (0.72, 0.0, 0.08), "thigh.R": (0.72, 0.0, -0.08),
        "shin.L": (0.92, 0.0, 0.0), "shin.R": (0.92, 0.0, 0.0),
        "foot.L": (-0.30, 0.0, 0.0), "foot.R": (-0.30, 0.0, 0.0),
    }
    return _weapon(rotations, {"pelvis": (0.0, -0.24 + 0.008 * math.sin(phase), 0.0)})


def _keyed(t: float, keys: list[tuple[float, dict[str, Vec3], dict[str, Vec3]]]) -> Pose:
    if t <= keys[0][0]:
        return keys[0][1].copy(), keys[0][2].copy()
    if t >= keys[-1][0]:
        return keys[-1][1].copy(), keys[-1][2].copy()
    for index in range(len(keys) - 1):
        left, right = keys[index], keys[index + 1]
        if left[0] <= t <= right[0]:
            factor = (t - left[0]) / max(0.00001, right[0] - left[0])
            rotations: dict[str, Vec3] = {}
            for joint in set(left[1]) | set(right[1]):
                a = left[1].get(joint, (0.0, 0.0, 0.0))
                b = right[1].get(joint, (0.0, 0.0, 0.0))
                rotations[joint] = tuple(a[axis] + (b[axis] - a[axis]) * factor for axis in range(3))  # type: ignore[assignment]
            offsets: dict[str, Vec3] = {}
            for joint in set(left[2]) | set(right[2]):
                a = left[2].get(joint, (0.0, 0.0, 0.0))
                b = right[2].get(joint, (0.0, 0.0, 0.0))
                offsets[joint] = tuple(a[axis] + (b[axis] - a[axis]) * factor for axis in range(3))  # type: ignore[assignment]
            return rotations, offsets
    return {}, {}


def _jump(t: float) -> Pose:
    rotations, offsets = _keyed(t, [
        (0.0, {"thigh.L": (0.42, 0.0, 0.0), "thigh.R": (0.42, 0.0, 0.0), "shin.L": (0.62, 0.0, 0.0), "shin.R": (0.62, 0.0, 0.0), "chest": (0.14, 0.0, 0.0)}, {"pelvis": (0.0, -0.12, 0.0)}),
        (0.12, {"thigh.L": (-0.18, 0.0, 0.0), "thigh.R": (-0.18, 0.0, 0.0), "shin.L": (0.12, 0.0, 0.0), "shin.R": (0.12, 0.0, 0.0)}, {"pelvis": (0.0, 0.04, 0.0)}),
        (0.30, {"thigh.L": (0.58, 0.0, 0.0), "thigh.R": (0.42, 0.0, 0.0), "shin.L": (0.88, 0.0, 0.0), "shin.R": (0.72, 0.0, 0.0), "chest": (-0.08, 0.0, 0.0)}, {"pelvis": (0.0, 0.10, 0.0)}),
        (0.50, {"thigh.L": (0.48, 0.0, 0.0), "thigh.R": (0.55, 0.0, 0.0), "shin.L": (0.78, 0.0, 0.0), "shin.R": (0.86, 0.0, 0.0), "chest": (0.04, 0.0, 0.0)}, {"pelvis": (0.0, 0.08, 0.0)}),
        (0.66, {"thigh.L": (0.46, 0.0, 0.0), "thigh.R": (0.46, 0.0, 0.0), "shin.L": (0.68, 0.0, 0.0), "shin.R": (0.68, 0.0, 0.0), "chest": (0.16, 0.0, 0.0)}, {"pelvis": (0.0, -0.15, 0.0)}),
        (0.80, {}, {"pelvis": (0.0, 0.0, 0.0)}),
    ])
    return _weapon(rotations, offsets)


def _slide(t: float) -> Pose:
    rotations, offsets = _keyed(t, [
        (0.0, _crouch(0.0)[0], {"pelvis": (0.0, -0.24, 0.0)}),
        (0.15, {"pelvis": (0.42, 0.0, 0.0), "spine": (0.28, 0.0, 0.0), "chest": (0.30, 0.0, 0.0), "thigh.L": (1.10, 0.0, 0.10), "thigh.R": (0.72, 0.0, -0.10), "shin.L": (0.38, 0.0, 0.0), "shin.R": (1.10, 0.0, 0.0)}, {"pelvis": (0.0, -0.43, 0.0)}),
        (0.38, {"pelvis": (0.48, 0.0, 0.0), "spine": (0.30, 0.0, 0.0), "chest": (0.32, 0.0, 0.0), "thigh.L": (1.18, 0.0, 0.10), "thigh.R": (0.80, 0.0, -0.10), "shin.L": (0.32, 0.0, 0.0), "shin.R": (1.16, 0.0, 0.0)}, {"pelvis": (0.0, -0.46, 0.0)}),
        (0.65, _crouch(0.0)[0], {"pelvis": (0.0, -0.24, 0.0)}),
    ])
    return _weapon(rotations, offsets)


def _fire(t: float) -> Pose:
    recoil = math.sin(math.pi * _clamp(t / 0.18))
    return _weapon(_aim(recoil), {"pelvis": (0.0, 0.0, 0.0)}, 1.0, recoil)


def _reload(t: float) -> Pose:
    amount = math.sin(math.pi * _clamp(t / 1.4))
    return _weapon(_aim(), {"pelvis": (0.0, -0.025 * amount, 0.0)}, 1.0, 0.0, amount)


def _equip(t: float) -> Pose:
    progress = _clamp(t / 0.45)
    raised = progress * progress * (3.0 - 2.0 * progress)
    rotations = _aim()
    rotations["chest"] = (0.07 + 0.18 * (1.0 - raised), 0.0, 0.0)
    return _weapon(rotations, {"pelvis": (0.0, -0.04 * (1.0 - raised), 0.0)}, raised)


def _hit(t: float) -> Pose:
    amount = math.sin(math.pi * _clamp(t / 0.25))
    rotations = _aim()
    rotations["chest"] = (-0.18 * amount, 0.12 * amount, 0.08 * amount)
    rotations["head"] = (-0.20 * amount, -0.10 * amount, 0.0)
    return _weapon(rotations, {"pelvis": (0.0, -0.025 * amount, 0.0)}, 1.0)


def _death(t: float) -> Pose:
    return _keyed(t, [
        (0.0, _aim(), {"pelvis": (0.0, 0.0, 0.0)}),
        (0.20, {"root": (-0.32, 0.0, 0.10), "chest": (-0.28, 0.0, 0.12), "upper_arm.L": (0.42, 0.0, 0.35), "upper_arm.R": (0.42, 0.0, -0.35)}, {"pelvis": (0.0, -0.10, 0.0)}),
        (0.48, {"root": (-0.92, 0.0, 0.18), "chest": (-0.38, 0.0, 0.18), "thigh.L": (0.38, 0.0, 0.0), "thigh.R": (0.22, 0.0, 0.0), "upper_arm.L": (0.18, 0.0, 0.45), "upper_arm.R": (0.18, 0.0, -0.45)}, {"pelvis": (0.0, -0.20, 0.0)}),
        (0.80, {"root": (-1.42, 0.0, 0.20), "chest": (-0.20, 0.0, 0.12), "thigh.L": (0.22, 0.0, 0.0), "thigh.R": (0.12, 0.0, 0.0), "upper_arm.L": (0.10, 0.0, 0.52), "upper_arm.R": (0.10, 0.0, -0.52)}, {"pelvis": (0.0, -0.22, 0.0)}),
    ])


def _respawn(t: float) -> Pose:
    rotations, offsets = _keyed(t, [
        (0.0, {"root": (-0.65, 0.0, 0.0), "chest": (0.28, 0.0, 0.0), "thigh.L": (0.65, 0.0, 0.0), "thigh.R": (0.65, 0.0, 0.0), "shin.L": (0.85, 0.0, 0.0), "shin.R": (0.85, 0.0, 0.0)}, {"pelvis": (0.0, -0.22, 0.0)}),
        (0.22, {"root": (-0.20, 0.0, 0.0), "chest": (0.18, 0.0, 0.0), "thigh.L": (0.40, 0.0, 0.0), "thigh.R": (0.40, 0.0, 0.0), "shin.L": (0.55, 0.0, 0.0), "shin.R": (0.55, 0.0, 0.0), "upper_arm.L": (0.35, 0.0, 0.15), "upper_arm.R": (0.35, 0.0, -0.15)}, {"pelvis": (0.0, -0.10, 0.0)}),
        (0.60, _aim(), {"pelvis": (0.0, 0.0, 0.0)}),
    ])
    return _weapon(rotations, offsets, 1.0) if t >= 0.40 else (rotations, offsets)


def clip_specs() -> list[tuple[str, list[float], PoseFunction]]:
    """Name, sample times and pose function; names are stable runtime API."""
    return [
        ("idle", [0.0, 0.5, 1.0, 1.5, 2.0], _idle),
        ("walk", [0.0, 0.25, 0.5, 0.75, 1.0], _walk),
        ("run", [0.0, 0.1875, 0.375, 0.5625, 0.75], _run),
        ("sprint", [0.0, 0.1625, 0.325, 0.4875, 0.65], _sprint),
        ("jump", [0.0, 0.12, 0.30, 0.50, 0.66, 0.80], _jump),
        ("crouch", [0.0, 0.25, 0.5, 0.75, 1.0], _crouch),
        ("slide", [0.0, 0.15, 0.38, 0.65], _slide),
        ("aim", [0.0, 0.25, 0.5, 0.75, 1.0], _aim_idle),
        ("fire", [0.0, 0.06, 0.12, 0.18], _fire),
        ("reload", [0.0, 0.25, 0.55, 0.85, 1.10, 1.40], _reload),
        ("equip", [0.0, 0.15, 0.30, 0.45], _equip),
        ("hit", [0.0, 0.08, 0.16, 0.25], _hit),
        ("death", [0.0, 0.20, 0.48, 0.80], _death),
        ("respawn", [0.0, 0.22, 0.40, 0.60], _respawn),
    ]


def add_animation_clips(glb, joint_nodes: dict[str, int], joint_specs: list[tuple[str, str | None, Vec3]]) -> None:
    rest = {name: offset for name, _parent, offset in joint_specs}
    for name, times, pose_function in clip_specs():
        poses = [pose_function(t) for t in times]
        # Complete joint tracks prevent stale limb poses during AnimationPlayer blends.
        animated = [joint for joint, _parent, _offset in joint_specs]
        channels = []
        for joint in animated:
            values = []
            previous = None
            for rotations, _offsets in poses:
                quaternion = quat_normalize(quat_euler(*rotations.get(joint, (0.0, 0.0, 0.0))))
                if previous is not None and sum(a * b for a, b in zip(previous, quaternion)) < 0.0:
                    quaternion = tuple(-value for value in quaternion)
                values.append(quaternion)
                previous = quaternion
            channels.append({"node": joint_nodes[joint], "path": "rotation", "times": times, "values": values})
        offset_joints = sorted({joint for _rotations, offsets in poses for joint in offsets} | {"pelvis"})
        for joint in offset_joints:
            channels.append({"node": joint_nodes[joint], "path": "translation", "times": times,
                             "values": [vadd(rest[joint], offsets.get(joint, (0.0, 0.0, 0.0))) for _rotations, offsets in poses]})
        glb.animation(name, channels)
