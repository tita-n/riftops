"""Small deterministic geometry/math toolkit for RIFT OPS original assets.

Only the Python standard library is used.  Meshes are closed triangle meshes in
metres, with UVs; the glTF writer adds normals, tangents and skin attributes.
"""
from __future__ import annotations

import math
from typing import Callable, Iterable, Sequence

Vec3 = tuple[float, float, float]
Mat4 = tuple[tuple[float, float, float, float], ...]


def vadd(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def vsub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vmul(a: Vec3, scalar: float) -> Vec3:
    return (a[0] * scalar, a[1] * scalar, a[2] * scalar)


def vdot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def vcross(a: Vec3, b: Vec3) -> Vec3:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def vlength(a: Vec3) -> float:
    return math.sqrt(vdot(a, a))


def vnorm(a: Vec3) -> Vec3:
    length = vlength(a)
    return vmul(a, 1.0 / length) if length > 1e-12 else (0.0, 1.0, 0.0)


def vlast(a: Vec3, b: Vec3, t: float) -> Vec3:
    return vadd(vmul(a, 1.0 - t), vmul(b, t))


def identity() -> Mat4:
    return ((1.0, 0.0, 0.0, 0.0), (0.0, 1.0, 0.0, 0.0), (0.0, 0.0, 1.0, 0.0), (0.0, 0.0, 0.0, 1.0))


def mat_mul(a: Mat4, b: Mat4) -> Mat4:
    return tuple(tuple(sum(a[r][k] * b[k][c] for k in range(4)) for c in range(4)) for r in range(4))  # type: ignore[return-value]


def translation(v: Vec3) -> Mat4:
    m = [list(row) for row in identity()]
    m[0][3], m[1][3], m[2][3] = v
    return tuple(tuple(row) for row in m)  # type: ignore[return-value]


def scaling(v: Vec3) -> Mat4:
    return ((v[0], 0.0, 0.0, 0.0), (0.0, v[1], 0.0, 0.0), (0.0, 0.0, v[2], 0.0), (0.0, 0.0, 0.0, 1.0))


def rotation_x(angle: float) -> Mat4:
    c, s = math.cos(angle), math.sin(angle)
    return ((1.0, 0.0, 0.0, 0.0), (0.0, c, -s, 0.0), (0.0, s, c, 0.0), (0.0, 0.0, 0.0, 1.0))


def rotation_y(angle: float) -> Mat4:
    c, s = math.cos(angle), math.sin(angle)
    return ((c, 0.0, s, 0.0), (0.0, 1.0, 0.0, 0.0), (-s, 0.0, c, 0.0), (0.0, 0.0, 0.0, 1.0))


def rotation_z(angle: float) -> Mat4:
    c, s = math.cos(angle), math.sin(angle)
    return ((c, -s, 0.0, 0.0), (s, c, 0.0, 0.0), (0.0, 0.0, 1.0, 0.0), (0.0, 0.0, 0.0, 1.0))


def euler(rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> Mat4:
    return mat_mul(rotation_y(ry), mat_mul(rotation_x(rx), rotation_z(rz)))


def transform_point(m: Mat4, p: Vec3) -> Vec3:
    return (m[0][0] * p[0] + m[0][1] * p[1] + m[0][2] * p[2] + m[0][3],
            m[1][0] * p[0] + m[1][1] * p[1] + m[1][2] * p[2] + m[1][3],
            m[2][0] * p[0] + m[2][1] * p[1] + m[2][2] * p[2] + m[2][3])


def transform_vector(m: Mat4, p: Vec3) -> Vec3:
    return (m[0][0] * p[0] + m[0][1] * p[1] + m[0][2] * p[2],
            m[1][0] * p[0] + m[1][1] * p[1] + m[1][2] * p[2],
            m[2][0] * p[0] + m[2][1] * p[1] + m[2][2] * p[2])


def inverse_rigid(m: Mat4) -> Mat4:
    """Inverse for a rotation/translation matrix (all rig joints use this)."""
    r = [[m[r][c] for c in range(3)] for r in range(3)]
    rt = [[r[c][rr] for c in range(3)] for rr in range(3)]
    t = [m[r][3] for r in range(3)]
    inv_t = [-sum(rt[r][c] * t[c] for c in range(3)) for r in range(3)]
    return ((rt[0][0], rt[0][1], rt[0][2], inv_t[0]),
            (rt[1][0], rt[1][1], rt[1][2], inv_t[1]),
            (rt[2][0], rt[2][1], rt[2][2], inv_t[2]),
            (0.0, 0.0, 0.0, 1.0))


def column_major(m: Mat4) -> list[float]:
    return [m[r][c] for c in range(4) for r in range(4)]


def basis_from_y(direction: Vec3, origin: Vec3) -> Mat4:
    """Local Y follows direction; useful for limb/armor segment geometry."""
    y = vnorm(direction)
    helper = (0.0, 0.0, 1.0) if abs(y[2]) < 0.92 else (1.0, 0.0, 0.0)
    x = vnorm(vcross(helper, y))
    z = vnorm(vcross(x, y))
    return ((x[0], y[0], z[0], origin[0]), (x[1], y[1], z[1], origin[1]),
            (x[2], y[2], z[2], origin[2]), (0.0, 0.0, 0.0, 1.0))


def quat_axis(axis: Vec3, angle: float) -> tuple[float, float, float, float]:
    a = vnorm(axis)
    s = math.sin(angle * 0.5)
    return (a[0] * s, a[1] * s, a[2] * s, math.cos(angle * 0.5))


def quat_mul(a: tuple[float, float, float, float], b: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw,
            aw * bw - ax * bx - ay * by - az * bz)


def quat_euler(rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> tuple[float, float, float, float]:
    q = quat_mul(quat_axis((0.0, 1.0, 0.0), ry), quat_axis((1.0, 0.0, 0.0), rx))
    return quat_mul(q, quat_axis((0.0, 0.0, 1.0), rz))


def quat_normalize(q: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    length = math.sqrt(sum(v * v for v in q))
    return tuple(v / length for v in q)  # type: ignore[return-value]


def quat_matrix(q: tuple[float, float, float, float]) -> Mat4:
    x, y, z, w = quat_normalize(q)
    return ((1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w), 0.0),
            (2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w), 0.0),
            (2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y), 0.0),
            (0.0, 0.0, 0.0, 1.0))


def local_trs(t: Vec3, q: tuple[float, float, float, float] = (0.0, 0.0, 0.0, 1.0)) -> Mat4:
    return mat_mul(translation(t), quat_matrix(q))


Geometry = tuple[list[Vec3], list[tuple[float, float]], list[tuple[int, int, int]]]


def _signed_volume(vertices: Sequence[Vec3], faces: Sequence[tuple[int, int, int]]) -> float:
    total = 0.0
    for a, b, c in faces:
        total += vdot(vertices[a], vcross(vertices[b], vertices[c])) / 6.0
    return total


def outward(vertices: list[Vec3], faces: list[tuple[int, int, int]]) -> None:
    """Flip a closed mesh if its triangle winding gives negative volume."""
    if _signed_volume(vertices, faces) < 0.0:
        for i, (a, b, c) in enumerate(faces):
            faces[i] = (a, c, b)


def _spow(value: float, exponent: float) -> float:
    return math.copysign(abs(value) ** exponent, value)


def rounded_box(size: Vec3, segments: int = 16, rings: int = 8, exponent: float = 0.34) -> Geometry:
    """A smooth superellipsoid: rounded armor/props without external mesh tools."""
    sx, sy, sz = (v * 0.5 for v in size)
    vertices: list[Vec3] = [(0.0, sy, 0.0), (0.0, -sy, 0.0)]
    uvs: list[tuple[float, float]] = [(0.5, 1.0), (0.5, 0.0)]
    # Ring zero is the bottom; the two poles are separate to avoid degenerate quads.
    for j in range(1, rings):
        v = -math.pi * 0.5 + math.pi * j / rings
        cv, sv = math.cos(v), math.sin(v)
        for i in range(segments + 1):
            u = 2.0 * math.pi * i / segments
            cu, su = math.cos(u), math.sin(u)
            vertices.append((sx * _spow(cv, exponent) * _spow(cu, exponent),
                             sy * _spow(sv, exponent),
                             sz * _spow(cv, exponent) * _spow(su, exponent)))
            uvs.append((i / segments, j / rings))
    faces: list[tuple[int, int, int]] = []
    first = 2
    for i in range(segments):
        faces.append((1, first + i, first + i + 1))
    for j in range(rings - 2):
        a = first + j * (segments + 1)
        b = a + segments + 1
        for i in range(segments):
            faces.extend(((a + i, b + i, b + i + 1), (a + i, b + i + 1, a + i + 1)))
    last = first + (rings - 2) * (segments + 1)
    for i in range(segments):
        faces.append((0, last + i + 1, last + i))
    outward(vertices, faces)
    return vertices, uvs, faces


def box(size: Vec3) -> Geometry:
    """Hard-edged box with independent UVs for each face."""
    x, y, z = (v * 0.5 for v in size)
    corners = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
               (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    face_indices = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 4, 7, 3),
                    (1, 2, 6, 5), (0, 1, 5, 4), (3, 7, 6, 2)]
    vertices: list[Vec3] = []
    uvs: list[tuple[float, float]] = []
    faces: list[tuple[int, int, int]] = []
    for face in face_indices:
        start = len(vertices)
        vertices.extend(corners[i] for i in face)
        uvs.extend(((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)))
        faces.extend(((start, start + 1, start + 2), (start, start + 2, start + 3)))
    outward(vertices, faces)
    return vertices, uvs, faces


def _perpendicular(axis: Vec3) -> tuple[Vec3, Vec3]:
    helper = (0.0, 0.0, 1.0) if abs(axis[2]) < 0.92 else (1.0, 0.0, 0.0)
    u = vnorm(vcross(helper, axis))
    return u, vnorm(vcross(axis, u))


def tube(start: Vec3, end: Vec3, radius_start: float, radius_end: float | None = None,
         sides: int = 12, rounded: bool = True) -> Geometry:
    """Closed tapered tube/capsule between two armature-space points."""
    radius_end = radius_start if radius_end is None else radius_end
    axis = vsub(end, start)
    length = vlength(axis)
    if length < 1e-8:
        raise ValueError("tube endpoints must differ")
    axis = vmul(axis, 1.0 / length)
    u, v = _perpendicular(axis)
    ts = (0.0, 0.06, 0.18, 0.82, 0.94, 1.0) if rounded else (0.0, 1.0)
    factors = (0.58, 0.90, 1.0, 1.0, 0.90, 0.58) if rounded else (1.0, 1.0)
    vertices: list[Vec3] = []
    uvs: list[tuple[float, float]] = []
    for t, factor in zip(ts, factors):
        center = vlast(start, end, t)
        radius = (radius_start * (1.0 - t) + radius_end * t) * factor
        for i in range(sides + 1):
            angle = 2.0 * math.pi * i / sides
            radial = vadd(vmul(u, math.cos(angle)), vmul(v, math.sin(angle)))
            vertices.append(vadd(center, vmul(radial, radius)))
            uvs.append((i / sides, t))
    faces: list[tuple[int, int, int]] = []
    for j in range(len(ts) - 1):
        a = j * (sides + 1)
        b = (j + 1) * (sides + 1)
        for i in range(sides):
            faces.extend(((a + i, b + i, b + i + 1), (a + i, b + i + 1, a + i + 1)))
    bottom = len(vertices)
    vertices.append(start)
    uvs.append((0.5, 0.0))
    top = len(vertices)
    vertices.append(end)
    uvs.append((0.5, 1.0))
    last = (len(ts) - 1) * (sides + 1)
    for i in range(sides):
        faces.append((bottom, i + 1, i))
        faces.append((top, last + i, last + i + 1))
    outward(vertices, faces)
    return vertices, uvs, faces


def torus(center: Vec3, major: float, minor: float, axis: Vec3 = (0.0, 0.0, 1.0),
          segments: int = 24, sides: int = 8) -> Geometry:
    axis = vnorm(axis)
    u, v = _perpendicular(axis)
    vertices: list[Vec3] = []
    uvs: list[tuple[float, float]] = []
    for i in range(segments + 1):
        theta = 2.0 * math.pi * i / segments
        radial = vadd(vmul(u, math.cos(theta)), vmul(v, math.sin(theta)))
        for j in range(sides + 1):
            phi = 2.0 * math.pi * j / sides
            p = vadd(center, vadd(vmul(radial, major + minor * math.cos(phi)), vmul(axis, minor * math.sin(phi))))
            vertices.append(p)
            uvs.append((i / segments, j / sides))
    faces: list[tuple[int, int, int]] = []
    for i in range(segments):
        for j in range(sides):
            a = i * (sides + 1) + j
            b = (i + 1) * (sides + 1) + j
            faces.extend(((a, b, b + 1), (a, b + 1, a + 1)))
    outward(vertices, faces)
    return vertices, uvs, faces


def triangle_normal(a: Vec3, b: Vec3, c: Vec3) -> Vec3:
    return vnorm(vcross(vsub(b, a), vsub(c, a)))
