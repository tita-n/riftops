"""Shared Kestrel joint definitions, forward kinematics and deterministic arm IK.

The game never runs this module. It is used by the original asset producer and
its tests so attachment acceptance can be measured before Godot import.
"""
from __future__ import annotations

import math

from geometry import (Mat4, Vec3, euler, mat_mul, quat_euler, quat_matrix,
                      quat_mul, quat_normalize, transform_point, transform_vector,
                      translation, vadd, vcross, vdot, vlength, vmul, vnorm, vsub)

JOINT_SPECS: list[tuple[str, str | None, Vec3]] = [
    ("root", None, (0.0, 0.0, 0.0)),
    ("pelvis", "root", (0.0, 0.90, 0.0)),
    ("spine", "pelvis", (0.0, 0.15, 0.0)),
    ("chest", "spine", (0.0, 0.20, 0.0)),
    ("neck", "chest", (0.0, 0.23, 0.0)),
    ("head", "neck", (0.0, 0.10, 0.0)),
    ("clavicle.L", "chest", (0.18, 0.15, 0.0)),
    ("upper_arm.L", "clavicle.L", (0.08, 0.0, 0.0)),
    ("forearm.L", "upper_arm.L", (0.0, -0.28, 0.0)),
    ("hand.L", "forearm.L", (0.0, -0.24, 0.0)),
    ("clavicle.R", "chest", (-0.18, 0.15, 0.0)),
    ("upper_arm.R", "clavicle.R", (-0.08, 0.0, 0.0)),
    ("forearm.R", "upper_arm.R", (0.0, -0.28, 0.0)),
    ("hand.R", "forearm.R", (0.0, -0.24, 0.0)),
    ("thigh.L", "pelvis", (0.13, -0.06, 0.0)),
    ("shin.L", "thigh.L", (0.0, -0.41, 0.0)),
    ("foot.L", "shin.L", (0.0, -0.35, 0.0)),
    ("toe.L", "foot.L", (0.0, -0.02, -0.16)),
    ("thigh.R", "pelvis", (-0.13, -0.06, 0.0)),
    ("shin.R", "thigh.R", (0.0, -0.41, 0.0)),
    ("foot.R", "shin.R", (0.0, -0.35, 0.0)),
    ("toe.R", "foot.R", (0.0, -0.02, -0.16)),
]

WEAPON_SCALE = 0.55
HAND_SOCKET = (0.0, -0.07, -0.10)
PRIMARY_GRIP = (0.0, -0.20, 0.16)
SUPPORT_GRIP = (0.0, -0.03, -0.48)
MUZZLE = (0.0, 0.0, -1.10)
MAGAZINE = (0.0, -0.22, -0.12)
SUPPORT_OFFSET = vmul(vsub(SUPPORT_GRIP, PRIMARY_GRIP), WEAPON_SCALE)
MAGAZINE_OFFSET = vmul(vsub(MAGAZINE, PRIMARY_GRIP), WEAPON_SCALE)
MUZZLE_OFFSET = vadd(HAND_SOCKET, vmul(vsub(MUZZLE, PRIMARY_GRIP), WEAPON_SCALE))


def carry_support_offset(reload_amount: float) -> Vec3:
    amount = min(1.0, max(0.0, reload_amount))
    return tuple(SUPPORT_OFFSET[axis] + (MAGAZINE_OFFSET[axis] - SUPPORT_OFFSET[axis]) * amount for axis in range(3))  # type: ignore[return-value]


def global_joint_matrices() -> dict[str, Mat4]:
    result: dict[str, Mat4] = {}
    for name, parent, offset in JOINT_SPECS:
        local = translation(offset)
        result[name] = local if parent is None else mat_mul(result[parent], local)
    return result


def _quat_conjugate(q: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    return (-q[0], -q[1], -q[2], q[3])


def _euler_from_quat(q: tuple[float, float, float, float]) -> Vec3:
    """Inverse of geometry.quat_euler's Ry * Rx * Rz convention."""
    matrix = quat_matrix(q)
    rx = math.asin(max(-1.0, min(1.0, -matrix[1][2])))
    ry = math.atan2(matrix[0][2], matrix[2][2])
    rz = math.atan2(matrix[1][0], matrix[1][1])
    return rx, ry, rz


def forward_kinematics(rotations: dict[str, Vec3], offsets: dict[str, Vec3]) -> tuple[dict[str, Mat4], dict[str, tuple[float, float, float, float]]]:
    matrices: dict[str, Mat4] = {}
    quaternions: dict[str, tuple[float, float, float, float]] = {}
    for name, parent, rest_offset in JOINT_SPECS:
        local_q = quat_euler(*rotations.get(name, (0.0, 0.0, 0.0)))
        local = mat_mul(translation(vadd(rest_offset, offsets.get(name, (0.0, 0.0, 0.0)))), quat_matrix(local_q))
        matrices[name] = local if parent is None else mat_mul(matrices[parent], local)
        quaternions[name] = local_q if parent is None else quat_normalize(quat_mul(quaternions[parent], local_q))
    return matrices, quaternions


def _rotation_between(source: Vec3, target: Vec3) -> tuple[float, float, float, float]:
    a, b = vnorm(source), vnorm(target)
    dot = max(-1.0, min(1.0, vdot(a, b)))
    if dot < -0.999999:
        axis = vnorm(vcross(a, (1.0, 0.0, 0.0)))
        if vlength(axis) < 0.5:
            axis = vnorm(vcross(a, (0.0, 0.0, 1.0)))
        return quat_normalize((axis[0], axis[1], axis[2], 0.0))
    cross = vcross(a, b)
    return quat_normalize((cross[0], cross[1], cross[2], 1.0 + dot))


def _solve_arm(rotations: dict[str, Vec3], offsets: dict[str, Vec3], side: str,
               wrist_target: Vec3, hand_global_q: tuple[float, float, float, float]) -> None:
    upper = f"upper_arm.{side}"
    fore = f"forearm.{side}"
    hand = f"hand.{side}"
    clavicle = f"clavicle.{side}"
    matrices, quaternions = forward_kinematics(rotations, offsets)
    shoulder = transform_point(matrices[upper], (0.0, 0.0, 0.0))
    upper_length, fore_length = 0.28, 0.24
    delta = vsub(wrist_target, shoulder)
    distance = max(0.001, vlength(delta))
    direction = vmul(delta, 1.0 / distance)
    reachable = max(abs(upper_length - fore_length) + 0.001, min(upper_length + fore_length - 0.001, distance))
    target = vadd(shoulder, vmul(direction, reachable))
    direction = vnorm(vsub(target, shoulder))
    distance = reachable
    sign = 1.0 if side == "L" else -1.0
    hint = (sign * 1.0, -0.65, 0.25)
    bend = vsub(hint, vmul(direction, vdot(hint, direction)))
    if vlength(bend) < 0.0001:
        bend = vsub((0.0, 0.0, 1.0), vmul(direction, direction[2]))
    bend = vnorm(bend)
    cosine = max(-1.0, min(1.0, (upper_length * upper_length + distance * distance - fore_length * fore_length) / (2.0 * upper_length * distance)))
    sine = math.sqrt(max(0.0, 1.0 - cosine * cosine))
    elbow = vadd(shoulder, vmul(vadd(vmul(direction, cosine), vmul(bend, sine)), upper_length))
    upper_q = _rotation_between((0.0, -1.0, 0.0), vnorm(vsub(elbow, shoulder)))
    fore_q = _rotation_between((0.0, -1.0, 0.0), vnorm(vsub(target, elbow)))
    parent_q = quaternions[clavicle]
    rotations[upper] = _euler_from_quat(quat_mul(_quat_conjugate(parent_q), upper_q))
    rotations[fore] = _euler_from_quat(quat_mul(_quat_conjugate(upper_q), fore_q))
    rotations[hand] = _euler_from_quat(quat_mul(_quat_conjugate(fore_q), hand_global_q))


def weapon_arm_pose(rotations: dict[str, Vec3], offsets: dict[str, Vec3], right_wrist: Vec3,
                    hand_angles: Vec3 = (0.0, 0.0, 0.0), support_offset: Vec3 = SUPPORT_OFFSET,
                    hand_global_q: tuple[float, float, float, float] | None = None) -> dict[str, Vec3]:
    """Place both wrists so the scaled AR-7 sockets meet both hand sockets."""
    result = rotations.copy()
    hand_q = hand_global_q if hand_global_q is not None else quat_euler(*hand_angles)
    left_wrist = vadd(right_wrist, transform_vector(quat_matrix(hand_q), support_offset))
    _solve_arm(result, offsets, "R", right_wrist, hand_q)
    _solve_arm(result, offsets, "L", left_wrist, hand_q)
    return result


def attachment_metrics(rotations: dict[str, Vec3], offsets: dict[str, Vec3], support_offset: Vec3 = SUPPORT_OFFSET) -> dict[str, object]:
    matrices, _quaternions = forward_kinematics(rotations, offsets)
    right = matrices["hand.R"]
    left = matrices["hand.L"]
    primary = transform_point(right, HAND_SOCKET)
    weapon_support = transform_point(right, vadd(HAND_SOCKET, support_offset))
    hand_support = transform_point(left, HAND_SOCKET)
    muzzle = transform_point(right, MUZZLE_OFFSET)
    return {
        "primary": primary,
        "weapon_support": weapon_support,
        "hand_support": hand_support,
        "muzzle": muzzle,
        "support_error": vlength(vsub(weapon_support, hand_support)),
        "muzzle_forward": primary[2] - muzzle[2],
    }
