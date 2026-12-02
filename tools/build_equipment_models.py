"""Build high-detail smooth-shaded Three Kingdoms equipment & Red Hare 3D GLB models.
Zero external dependencies — runs with Python 3 standard library.
"""
import json
import math
import struct
from collections import defaultdict
from pathlib import Path

DESTINATION = Path(__file__).resolve().parents[1] / "assets" / "equipment"

# Rich PBR material palette: (base_rgb, metallic, roughness, emissive_rgb)
MATERIALS = {
    "steel":       ((0.58, 0.64, 0.68), 0.86, 0.24, (0.0, 0.0, 0.0)),
    "edge":        ((0.86, 0.90, 0.92), 0.92, 0.14, (0.04, 0.05, 0.06)),
    "azure_steel": ((0.44, 0.66, 0.74), 0.88, 0.18, (0.02, 0.08, 0.11)),
    "dark_iron":   ((0.20, 0.23, 0.25), 0.78, 0.36, (0.0, 0.0, 0.0)),
    "gold":        ((0.85, 0.64, 0.24), 0.90, 0.24, (0.05, 0.03, 0.0)),
    "bronze":      ((0.60, 0.40, 0.18), 0.78, 0.32, (0.0, 0.0, 0.0)),
    "grip":        ((0.18, 0.07, 0.04), 0.08, 0.68, (0.0, 0.0, 0.0)),
    "lacquer":     ((0.10, 0.08, 0.08), 0.22, 0.30, (0.0, 0.0, 0.0)),
    "jade":        ((0.12, 0.46, 0.34), 0.18, 0.22, (0.02, 0.09, 0.06)),
    "crimson":     ((0.62, 0.10, 0.08), 0.06, 0.62, (0.04, 0.0, 0.0)),
    "chestnut":    ((0.40, 0.09, 0.045), 0.04, 0.56, (0.02, 0.004, 0.0)),
    "chestnut_dk": ((0.24, 0.048, 0.028), 0.04, 0.64, (0.0, 0.0, 0.0)),
    "mane":        ((0.14, 0.025, 0.015), 0.05, 0.66, (0.03, 0.005, 0.0)),
    "hoof":        ((0.14, 0.11, 0.09), 0.15, 0.44, (0.0, 0.0, 0.0)),
    "leather":     ((0.28, 0.14, 0.06), 0.06, 0.60, (0.0, 0.0, 0.0)),
    "eye":         ((0.03, 0.02, 0.015), 0.10, 0.10, (0.0, 0.0, 0.0)),
    "horn":        ((0.32, 0.22, 0.12), 0.12, 0.42, (0.0, 0.0, 0.0)),
    "string":      ((0.84, 0.78, 0.64), 0.02, 0.75, (0.0, 0.0, 0.0)),
    "feather":     ((0.90, 0.86, 0.78), 0.02, 0.70, (0.0, 0.0, 0.0)),
}


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def length(v):
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])


def normalize(v):
    l = length(v)
    return (v[0] / l, v[1] / l, v[2] / l) if l > 1e-9 else (0.0, 1.0, 0.0)


def lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def rot_z(p, angle):
    c, s = math.cos(angle), math.sin(angle)
    return (p[0] * c - p[1] * s, p[0] * s + p[1] * c, p[2])


def frame_for(axis):
    axis = normalize(axis)
    ref = (0.0, 0.0, 1.0) if abs(axis[2]) < 0.88 else (0.0, 1.0, 0.0)
    u = normalize(cross(axis, ref))
    v = normalize(cross(axis, u))
    return u, v


class Model:
    """Smooth-normal capable procedural glTF 2.0 builder."""

    def __init__(self):
        self.groups = {"Body": ((0.0, 0.0, 0.0), defaultdict(list))}
        self.group = "Body"

    def part(self, name, pivot):
        self.groups[name] = (pivot, defaultdict(list))
        self.group = name

    def tri(self, mat, a, b, c, smooth=True):
        pivot, faces = self.groups[self.group]
        faces[(mat, smooth)].append((sub(a, pivot), sub(b, pivot), sub(c, pivot)))

    def quad(self, mat, a, b, c, d, smooth=True):
        self.tri(mat, a, b, c, smooth)
        self.tri(mat, a, c, d, smooth)

    def lathe(self, mat, profile, sides=20, offset=(0.0, 0.0, 0.0), smooth=True):
        """Revolve a list of (y, r) points around the Y axis."""
        ox, oy, oz = offset
        rings = []
        for y, r in profile:
            ring = []
            for i in range(sides):
                ang = math.tau * i / sides
                ring.append((ox + r * math.cos(ang), oy + y, oz + r * math.sin(ang)))
            rings.append(ring)
        for j in range(len(rings) - 1):
            r0, r1 = rings[j], rings[j + 1]
            for i in range(sides):
                k = (i + 1) % sides
                self.quad(mat, r0[i], r0[k], r1[k], r1[i], smooth)
        if profile[0][1] > 1e-4:
            center = (ox, oy + profile[0][0], oz)
            for i in range(sides):
                k = (i + 1) % sides
                self.tri(mat, center, rings[0][k], rings[0][i], False)
        if profile[-1][1] > 1e-4:
            center = (ox, oy + profile[-1][0], oz)
            for i in range(sides):
                k = (i + 1) % sides
                self.tri(mat, center, rings[-1][i], rings[-1][k], False)

    def tube(self, mat, points, radii, sides=16, cap_start=True, cap_end=True, smooth=True):
        """Sweep circular or elliptical cross-sections along a 3D spine."""
        rings = []
        n = len(points)
        prev_u = None
        for idx, p in enumerate(points):
            if idx == 0:
                tangent = sub(points[1], points[0])
            elif idx == n - 1:
                tangent = sub(points[-1], points[-2])
            else:
                tangent = sub(points[idx + 1], points[idx - 1])
            tangent = normalize(tangent)
            if prev_u is None:
                u, v = frame_for(tangent)
            else:
                # Parallel transport frame to avoid twisting
                u = sub(prev_u, mul(tangent, dot(prev_u, tangent)))
                if length(u) < 1e-4:
                    u, v = frame_for(tangent)
                else:
                    u = normalize(u)
                    v = normalize(cross(tangent, u))
            prev_u = u
            rad = radii[idx]
            rx, ry = (rad, rad) if isinstance(rad, (int, float)) else rad
            ring = []
            for i in range(sides):
                ang = math.tau * i / sides
                d = add(mul(u, rx * math.cos(ang)), mul(v, ry * math.sin(ang)))
                ring.append(add(p, d))
            rings.append(ring)
        for j in range(n - 1):
            r0, r1 = rings[j], rings[j + 1]
            for i in range(sides):
                k = (i + 1) % sides
                self.quad(mat, r0[i], r0[k], r1[k], r1[i], smooth)
        if cap_start:
            for i in range(sides):
                k = (i + 1) % sides
                self.tri(mat, points[0], rings[0][k], rings[0][i], False)
        if cap_end:
            for i in range(sides):
                k = (i + 1) % sides
                self.tri(mat, points[-1], rings[-1][i], rings[-1][k], False)

    def rod(self, start, end, r0, r1, mat, sides=16, smooth=True):
        self.tube(mat, [start, end], [r0, r1], sides=sides, smooth=smooth)

    def ellipsoid(self, center, size, mat, sides=20, bands=12, tilt=0.0, smooth=True):
        rings = []
        for j in range(bands + 1):
            lat = math.pi * j / bands
            sl, cl = math.sin(lat), math.cos(lat)
            ring = []
            for i in range(sides):
                th = math.tau * i / sides
                x = size[0] * sl * math.cos(th)
                y = size[1] * cl
                z = size[2] * sl * math.sin(th)
                if tilt:
                    x, y, z = rot_z((x, y, z), tilt)
                ring.append(add(center, (x, y, z)))
            rings.append(ring)
        for j in range(bands):
            for i in range(sides):
                k = (i + 1) % sides
                a, b, c, d = rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]
                if j > 0:
                    self.tri(mat, a, b, d, smooth)
                if j < bands - 1:
                    self.tri(mat, b, c, d, smooth)

    def box(self, center, half_size, mat, tilt=0.0):
        hx, hy, hz = half_size
        corners = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    p = (sx * hx, sy * hy, sz * hz)
                    if tilt:
                        p = rot_z(p, tilt)
                    corners.append(add(center, p))
        # indices: 0:(---),1:(--+),2:(-+-),3:(-++),4:(+--),5:(+-+),6:(++-),7:(+++)
        faces = [
            (0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4),
            (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5),
        ]
        for a, b, c, d in faces:
            self.quad(mat, corners[a], corners[b], corners[c], corners[d], smooth=False)

    def double_edged_blade(self, sections, body_mat="steel", edge_mat="edge"):
        """Loft a crisp diamond-section blade.
        Each section is (y, half_width, half_thickness, x_center).
        """
        for j in range(len(sections) - 1):
            y0, w0, t0, xc0 = sections[j]
            y1, w1, t1, xc1 = sections[j + 1]
            l0, r0 = (xc0 - w0, y0, 0.0), (xc0 + w0, y0, 0.0)
            f0, b0 = (xc0, y0, t0), (xc0, y0, -t0)
            l1, r1 = (xc1 - w1, y1, 0.0), (xc1 + w1, y1, 0.0)
            f1, b1 = (xc1, y1, t1), (xc1, y1, -t1)
            # Four crisp beveled faces
            self.quad(edge_mat, l0, f0, f1, l1, smooth=False)
            self.quad(body_mat, f0, r0, r1, f1, smooth=False)
            self.quad(body_mat, r0, b0, b1, r1, smooth=False)
            self.quad(edge_mat, b0, l0, l1, b1, smooth=False)

    def single_edged_blade(self, spine_pts, edge_pts, thickness=0.055, body_mat="steel", edge_mat="edge", spine_mat="dark_iron"):
        """Loft a realistic broadsword / guandao blade with flat thick spine and sharp beveled edge."""
        n = len(spine_pts)
        for j in range(n - 1):
            s0, s1 = spine_pts[j], spine_pts[j + 1]
            e0, e1 = edge_pts[j], edge_pts[j + 1]
            t0 = thickness * (1.0 - 0.55 * (j / max(1, n - 1)))
            t1 = thickness * (1.0 - 0.55 * ((j + 1) / max(1, n - 1)))
            m0 = lerp3(s0, e0, 0.52)
            m1 = lerp3(s1, e1, 0.52)
            sf0, sb0 = (s0[0], s0[1], t0), (s0[0], s0[1], -t0)
            sf1, sb1 = (s1[0], s1[1], t1), (s1[0], s1[1], -t1)
            mf0, mb0 = (m0[0], m0[1], t0 * 0.85), (m0[0], m0[1], -t0 * 0.85)
            mf1, mb1 = (m1[0], m1[1], t1 * 0.85), (m1[0], m1[1], -t1 * 0.85)
            eg0, eg1 = (e0[0], e0[1], 0.0), (e1[0], e1[1], 0.0)
            # Spine back
            self.quad(spine_mat, sb0, sf0, sf1, sb1, smooth=False)
            # Blade flats
            self.quad(body_mat, sf0, mf0, mf1, sf1, smooth=False)
            self.quad(body_mat, mb0, sb0, sb1, mb1, smooth=False)
            # Sharp bevels
            self.quad(edge_mat, mf0, eg0, eg1, mf1, smooth=False)
            self.quad(edge_mat, eg0, mb0, mb1, eg1, smooth=False)

    def tassel(self, origin, length_y=0.38, mat="crimson"):
        """Hanging silk tassel with golden knot."""
        self.ellipsoid(origin, (0.045, 0.042, 0.045), "gold", sides=12, bands=8)
        for i in range(6):
            ang = math.tau * i / 6.0
            dx, dz = math.cos(ang) * 0.025, math.sin(ang) * 0.025
            pts = [
                add(origin, (dx * 0.5, -0.02, dz * 0.5)),
                add(origin, (dx * 1.4, -length_y * 0.45, dz * 1.4)),
                add(origin, (dx * 2.1, -length_y, dz * 2.1)),
            ]
            self.tube(mat, pts, [0.016, 0.020, 0.008], sides=8)

    def export(self, filename):
        mat_names = list(MATERIALS.keys())
        materials = []
        for name, (rgb, met, rough, emit) in MATERIALS.items():
            mat_def = {
                "name": name,
                "doubleSided": True,
                "pbrMetallicRoughness": {
                    "baseColorFactor": [rgb[0], rgb[1], rgb[2], 1.0],
                    "metallicFactor": met,
                    "roughnessFactor": rough,
                },
            }
            if any(c > 0.0 for c in emit):
                mat_def["emissiveFactor"] = list(emit)
            materials.append(mat_def)

        nodes, meshes, views, accessors = [], [], [], []
        blob = bytearray()

        def append_vec3(values):
            offset = len(blob)
            for v in values:
                blob.extend(struct.pack("<3f", float(v[0]), float(v[1]), float(v[2])))
            idx = len(views)
            views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(blob) - offset, "target": 34962})
            xs = [v[0] for v in values]
            ys = [v[1] for v in values]
            zs = [v[2] for v in values]
            accessors.append({
                "bufferView": idx, "componentType": 5126, "count": len(values), "type": "VEC3",
                "min": [min(xs), min(ys), min(zs)], "max": [max(xs), max(ys), max(zs)],
            })
            return idx

        for node_name, (pivot, buckets) in self.groups.items():
            # Group primitives by material (merging smooth + flat triangles cleanly)
            by_mat = defaultdict(lambda: ([], []))
            for (mat, is_smooth), tris in buckets.items():
                if not tris:
                    continue
                pos_list, norm_list = by_mat[mat]
                if is_smooth:
                    accum = defaultdict(lambda: [0.0, 0.0, 0.0])
                    def vkey(v):
                        return (round(v[0], 4), round(v[1], 4), round(v[2], 4))
                    for a, b, c in tris:
                        fn = cross(sub(b, a), sub(c, a))
                        for v in (a, b, c):
                            k = vkey(v)
                            accum[k][0] += fn[0]
                            accum[k][1] += fn[1]
                            accum[k][2] += fn[2]
                    smooth_n = {k: normalize(tuple(val)) for k, val in accum.items()}
                    for a, b, c in tris:
                        pos_list.extend((a, b, c))
                        norm_list.extend((smooth_n[vkey(a)], smooth_n[vkey(b)], smooth_n[vkey(c)]))
                else:
                    for a, b, c in tris:
                        fn = normalize(cross(sub(b, a), sub(c, a)))
                        pos_list.extend((a, b, c))
                        norm_list.extend((fn, fn, fn))

            primitives = []
            for mat, (positions, normals) in by_mat.items():
                if not positions:
                    continue
                primitives.append({
                    "attributes": {
                        "POSITION": append_vec3(positions),
                        "NORMAL": append_vec3(normals),
                    },
                    "material": mat_names.index(mat),
                })
            if primitives:
                nodes.append({"name": node_name, "mesh": len(meshes), "translation": list(pivot)})
                meshes.append({"primitives": primitives})

        scene = {
            "asset": {"version": "2.0", "generator": "SanGuoBaYe High-Detail Builder"},
            "scene": 0,
            "scenes": [{"nodes": list(range(len(nodes)))}],
            "nodes": nodes,
            "meshes": meshes,
            "materials": materials,
            "bufferViews": views,
            "accessors": accessors,
            "buffers": [{"byteLength": len(blob)}],
        }
        metadata = json.dumps(scene, separators=(",", ":")).encode()
        metadata += b" " * (-len(metadata) % 4)
        while len(blob) % 4 != 0:
            blob.append(0)
        header = struct.pack("<4sII", b"glTF", 2, 28 + len(metadata) + len(blob))
        out = (
            header
            + struct.pack("<I4s", len(metadata), b"JSON") + metadata
            + struct.pack("<I4s", len(blob), b"BIN\0") + blob
        )
        (DESTINATION / filename).write_bytes(out)


def ornate_pole(m, shaft_mat="lacquer", y_bot=-1.48, y_top=0.76, offset_x=0.0):
    """Build a detailed polearm shaft with metal butt-cap, wrapped grip, and decorative collars."""
    # Butt spike / pommel
    m.lathe("gold", [
        (y_bot - 0.14, 0.002), (y_bot - 0.04, 0.048), (y_bot, 0.056), (y_bot + 0.06, 0.044)
    ], sides=18, offset=(offset_x, 0.0, 0.0))
    # Main shaft
    m.rod((offset_x, y_bot + 0.05, 0.0), (offset_x, y_top, 0.0), 0.036, 0.032, shaft_mat, sides=18)
    # Cord-wrapped grip rings
    for i in range(9):
        y = -0.58 + i * 0.065
        m.lathe("grip", [(y, 0.038), (y + 0.028, 0.046), (y + 0.056, 0.038)], sides=16, offset=(offset_x, 0.0, 0.0))
    # Ornamental bronze/gold bands
    for y in (-0.62, 0.02, 0.42, y_top - 0.05):
        m.lathe("gold", [
            (y - 0.035, 0.038), (y - 0.015, 0.054), (y + 0.015, 0.054), (y + 0.035, 0.038)
        ], sides=18, offset=(offset_x, 0.0, 0.0))


def build_sky_halberd():
    """0: 方天画戟 — Double crescent blades + dragon collar + crimson tassel."""
    m = Model()
    ornate_pole(m, "lacquer", -1.48, 0.76)
    # Dragon-mouth socket
    m.lathe("gold", [
        (0.68, 0.045), (0.76, 0.095), (0.86, 0.082), (0.92, 0.048)
    ], sides=20)
    # Central spear tip
    m.double_edged_blade([
        (0.86, 0.085, 0.052, 0.0),
        (1.06, 0.105, 0.048, 0.0),
        (1.34, 0.072, 0.034, 0.0),
        (1.68, 0.004, 0.004, 0.0),
    ])
    # Dual crescent blades with filigree brackets
    for side in (-1.0, 1.0):
        # Bracket bars
        m.rod((side * 0.04, 0.94, 0.0), (side * 0.24, 0.92, 0.0), 0.022, 0.018, "gold", sides=10)
        m.rod((side * 0.04, 1.14, 0.0), (side * 0.28, 1.18, 0.0), 0.020, 0.016, "gold", sides=10)
        spine = [
            (side * 0.20, 0.84, 0.0), (side * 0.34, 0.94, 0.0),
            (side * 0.42, 1.12, 0.0), (side * 0.39, 1.32, 0.0), (side * 0.28, 1.46, 0.0),
        ]
        edge = [
            (side * 0.26, 0.76, 0.0), (side * 0.46, 0.90, 0.0),
            (side * 0.54, 1.12, 0.0), (side * 0.49, 1.36, 0.0), (side * 0.30, 1.50, 0.0),
        ]
        m.single_edged_blade(spine, edge, 0.032)
    m.tassel((0.08, 0.72, 0.06), 0.34, "crimson")
    m.export("sky_halberd.glb")


def build_seven_star_dagger():
    """1: 七星刀 — Seven jade/gold star inlays on an ornate curved dagger-blade."""
    m = Model()
    # Pommel + jade jewel
    m.lathe("gold", [
        (-1.05, 0.01), (-0.98, 0.09), (-0.90, 0.075), (-0.84, 0.055)
    ], sides=20)
    m.ellipsoid((0.0, -1.04, 0.0), (0.045, 0.045, 0.045), "jade", sides=14, bands=8)
    # Grip
    m.lathe("grip", [
        (-0.84, 0.055), (-0.65, 0.060), (-0.42, 0.058), (-0.28, 0.062)
    ], sides=18)
    for i in range(5):
        y = -0.78 + i * 0.10
        m.lathe("gold", [(y, 0.060), (y + 0.018, 0.068), (y + 0.036, 0.060)], sides=18)
    # Ornate curved guard
    m.tube("gold", [
        (-0.24, -0.22, 0.0), (-0.12, -0.28, 0.0), (0.0, -0.29, 0.0),
        (0.12, -0.28, 0.0), (0.24, -0.22, 0.0)
    ], [0.032, 0.048, 0.058, 0.048, 0.032], sides=14)
    # Curved blade
    spine = [(-0.07, -0.24, 0.0), (-0.08, 0.10, 0.0), (-0.06, 0.48, 0.0), (0.0, 0.85, 0.0), (0.09, 1.18, 0.0)]
    edge  = [(0.08, -0.24, 0.0), (0.12, 0.12, 0.0), (0.14, 0.50, 0.0), (0.13, 0.88, 0.0), (0.09, 1.18, 0.0)]
    m.single_edged_blade(spine, edge, 0.048, "azure_steel", "edge", "gold")
    # Seven inlaid Big Dipper jade-and-gold studs along the blade
    stars = [(-0.01, -0.05), (0.01, 0.12), (0.02, 0.29), (0.01, 0.45), (0.04, 0.62), (0.05, 0.78), (0.06, 0.94)]
    for sx, sy in stars:
        for side in (-1.0, 1.0):
            m.ellipsoid((sx, sy, side * 0.038), (0.026, 0.026, 0.014), "gold", sides=10, bands=6)
            m.ellipsoid((sx, sy, side * 0.046), (0.016, 0.016, 0.010), "jade", sides=10, bands=6)
    m.export("seven_star_dagger.glb")


def build_green_dragon():
    """2: 青龙偃月刀 — Iconic heavy crescent guandao with dragon swallow-mouth & jade shaft."""
    m = Model()
    ornate_pole(m, "jade", -1.48, 0.72)
    # Sculpted golden dragon-head collar
    m.ellipsoid((0.02, 0.76, 0.0), (0.13, 0.11, 0.095), "gold", sides=18, bands=10)
    m.ellipsoid((0.09, 0.82, 0.0), (0.085, 0.065, 0.072), "bronze", sides=14, bands=8)
    for side in (-1.0, 1.0):
        m.ellipsoid((0.08, 0.81, side * 0.075), (0.022, 0.022, 0.020), "jade", sides=10, bands=6)
    # Broad heavy crescent blade
    spine = [
        (-0.06, 0.78, 0.0), (-0.09, 1.02, 0.0), (-0.11, 1.28, 0.0),
        (-0.06, 1.50, 0.0), (0.06, 1.66, 0.0),
    ]
    edge = [
        (0.11, 0.80, 0.0), (0.28, 0.98, 0.0), (0.35, 1.24, 0.0),
        (0.28, 1.50, 0.0), (0.06, 1.66, 0.0),
    ]
    m.single_edged_blade(spine, edge, 0.056, "steel", "edge", "gold")
    # Decorative back-hook & jade dragon inlay
    m.rod((-0.11, 1.24, 0.0), (-0.21, 1.14, 0.0), 0.024, 0.008, "gold", sides=10)
    for side in (-1.0, 1.0):
        m.tube("jade", [
            (0.02, 0.94, side * 0.042), (0.08, 1.12, side * 0.040),
            (0.05, 1.30, side * 0.036), (0.10, 1.44, side * 0.030)
        ], [0.022, 0.026, 0.022, 0.015], sides=10)
    m.tassel((0.12, 0.70, 0.05), 0.36, "crimson")
    m.export("green_dragon.glb")


def build_serpent_spear():
    """3: 丈八蛇矛 — Sinuous wavy double-edged spear blade."""
    m = Model()
    ornate_pole(m, "dark_iron", -1.48, 0.74)
    m.lathe("bronze", [(0.68, 0.045), (0.76, 0.090), (0.84, 0.058)], sides=18)
    sections = []
    steps = 18
    for i in range(steps + 1):
        t = i / steps
        y = 0.80 + t * 0.92
        wave = math.sin(t * math.pi * 3.5) * 0.085 * (1.0 - t * 0.65)
        hw = 0.088 * (1.0 - t * 0.92) + 0.004
        ht = 0.044 * (1.0 - t * 0.82) + 0.004
        sections.append((y, hw, ht, wave))
    m.double_edged_blade(sections, "steel", "edge")
    m.tassel((-0.07, 0.72, 0.05), 0.30, "crimson")
    m.export("serpent_spear.glb")


def build_han_sword(m, ox=0.0, y_top=1.36, blade_mat="steel", guard_mat="gold", gem_mat="jade", hilt_mat="grip"):
    """Reusable classic octagonal-feel Han Jian (汉剑) with sculpted guard, pommel & tassel."""
    # Pommel
    m.lathe(guard_mat, [
        (-1.26, 0.02), (-1.21, 0.082), (-1.15, 0.095), (-1.09, 0.060)
    ], sides=20, offset=(ox, 0.0, 0.0))
    m.ellipsoid((ox, -1.25, 0.0), (0.042, 0.036, 0.042), gem_mat, sides=12, bands=8)
    # Fluted grip
    m.lathe(hilt_mat, [
        (-1.09, 0.054), (-0.90, 0.058), (-0.70, 0.056), (-0.54, 0.060)
    ], sides=18, offset=(ox, 0.0, 0.0))
    for i in range(6):
        y = -1.04 + i * 0.082
        m.lathe(guard_mat, [(y, 0.058), (y + 0.016, 0.066), (y + 0.032, 0.058)], sides=18, offset=(ox, 0.0, 0.0))
    # Winged Han sword guard (剑格)
    m.tube(guard_mat, [
        (ox - 0.22, -0.47, 0.0), (ox - 0.11, -0.52, 0.0), (ox, -0.54, 0.0),
        (ox + 0.11, -0.52, 0.0), (ox + 0.22, -0.47, 0.0),
    ], [0.028, 0.052, 0.064, 0.052, 0.028], sides=14)
    for side in (-1.0, 1.0):
        m.ellipsoid((ox, -0.52, side * 0.052), (0.034, 0.034, 0.018), gem_mat, sides=12, bands=6)
    # Tapered Han sword blade
    m.double_edged_blade([
        (-0.50, 0.115, 0.054, ox),
        (-0.10, 0.104, 0.048, ox),
        (0.45, 0.090, 0.040, ox),
        (y_top - 0.26, 0.074, 0.032, ox),
        (y_top, 0.003, 0.003, ox),
    ], blade_mat, "edge")


def build_twin_swords():
    """4: 双股剑 — Liu Bei's paired male & female swords."""
    m = Model()
    build_han_sword(m, ox=-0.24, y_top=1.38, blade_mat="steel", guard_mat="gold", gem_mat="jade")
    build_han_sword(m, ox=0.24, y_top=1.22, blade_mat="steel", guard_mat="gold", gem_mat="crimson")
    m.tassel((-0.24, -1.26, 0.0), 0.24, "gold")
    m.tassel((0.24, -1.26, 0.0), 0.24, "crimson")
    m.export("twin_swords.glb")


def build_tri_point_blade():
    """5: 三尖刀 — Three-pointed double-edged glaive (三尖两刃刀)."""
    m = Model()
    ornate_pole(m, "dark_iron", -1.48, 0.68)
    m.lathe("gold", [(0.62, 0.045), (0.72, 0.11), (0.80, 0.068)], sides=20)
    # Central wide double-edged blade
    m.double_edged_blade([
        (0.76, 0.125, 0.052, 0.0),
        (1.02, 0.155, 0.048, 0.0),
        (1.32, 0.108, 0.036, 0.0),
        (1.66, 0.004, 0.004, 0.0),
    ])
    # Side prongs forming the iconic trident silhouette
    for side in (-1.0, 1.0):
        m.double_edged_blade([
            (0.84, 0.048, 0.032, side * 0.13),
            (1.06, 0.055, 0.028, side * 0.24),
            (1.30, 0.004, 0.004, side * 0.29),
        ])
    m.tassel((0.0, 0.66, 0.08), 0.28, "crimson")
    m.export("tri_point_blade.glb")


def build_twin_halberds():
    """6: 双铁戟 — Dian Wei's heavy dual iron hand-halberds."""
    m = Model()
    for ox, side in ((-0.26, -1.0), (0.26, 1.0)):
        ornate_pole(m, "dark_iron", -1.10, 0.56, offset_x=ox)
        m.lathe("bronze", [(0.50, 0.042), (0.58, 0.078), (0.66, 0.048)], sides=16, offset=(ox, 0.0, 0.0))
        m.double_edged_blade([
            (0.62, 0.072, 0.044, ox),
            (0.92, 0.080, 0.038, ox),
            (1.26, 0.004, 0.004, ox),
        ], "dark_iron", "edge")
        # Single heavy side crescent per halberd
        spine = [
            (ox + side * 0.06, 0.66, 0.0),
            (ox + side * 0.24, 0.78, 0.0),
            (ox + side * 0.27, 0.98, 0.0),
            (ox + side * 0.16, 1.12, 0.0),
        ]
        edge = [
            (ox + side * 0.12, 0.60, 0.0),
            (ox + side * 0.34, 0.76, 0.0),
            (ox + side * 0.36, 1.00, 0.0),
            (ox + side * 0.18, 1.15, 0.0),
        ]
        m.single_edged_blade(spine, edge, 0.032, "dark_iron", "edge", "bronze")
    m.export("twin_halberds.glb")


def build_heaven_sword():
    """7: 倚天剑 — Cao Cao's imperial golden-hilted heavy Han sword."""
    m = Model()
    build_han_sword(m, ox=0.0, y_top=1.46, blade_mat="steel", guard_mat="gold", gem_mat="crimson", hilt_mat="lacquer")
    # Imperial ridge accent
    m.rod((0.0, -0.46, 0.0), (0.0, 1.10, 0.0), 0.018, 0.006, "gold", sides=10)
    m.tassel((0.0, -1.26, 0.0), 0.30, "crimson")
    m.export("heaven_sword.glb")


def build_azure_sword():
    """8: 青釭剑 — Frost-azure armor-piercing blade."""
    m = Model()
    build_han_sword(m, ox=0.0, y_top=1.42, blade_mat="azure_steel", guard_mat="bronze", gem_mat="jade", hilt_mat="grip")
    m.tassel((0.0, -1.26, 0.0), 0.28, "jade")
    m.export("azure_sword.glb")


def build_moon_spear():
    """9: 望月枪 — Elegant long spear with moon-wing guard and crimson plume."""
    m = Model()
    ornate_pole(m, "lacquer", -1.48, 0.78)
    # Moon-wing guard
    m.tube("gold", [
        (-0.22, 0.84, 0.0), (-0.10, 0.76, 0.0), (0.0, 0.74, 0.0),
        (0.10, 0.76, 0.0), (0.22, 0.84, 0.0)
    ], [0.016, 0.036, 0.052, 0.036, 0.016], sides=14)
    m.double_edged_blade([
        (0.76, 0.088, 0.048, 0.0),
        (1.06, 0.095, 0.042, 0.0),
        (1.38, 0.058, 0.028, 0.0),
        (1.72, 0.003, 0.003, 0.0),
    ], "azure_steel", "edge")
    # Lush red spear plume (枪缨)
    for i in range(10):
        ang = math.tau * i / 10.0
        dx, dz = math.cos(ang) * 0.04, math.sin(ang) * 0.04
        m.tube("crimson", [
            (dx, 0.72, dz), (dx * 2.4, 0.56, dz * 2.4), (dx * 3.0, 0.34, dz * 3.0)
        ], [0.020, 0.024, 0.008], sides=8)
    m.export("moon_spear.glb")


def build_ancient_blade():
    """10: 古锭刀 — Sun Jian's wide ring-pommel Han war-dao (环首古锭刀)."""
    m = Model()
    # Ring pommel (环首)
    ring_pts = []
    for i in range(17):
        ang = math.tau * i / 16.0
        ring_pts.append((0.12 * math.cos(ang), -1.24 + 0.12 * math.sin(ang), 0.0))
    m.tube("gold", ring_pts, [0.028] * len(ring_pts), sides=12, cap_start=False, cap_end=False)
    # Grip
    m.lathe("grip", [(-1.12, 0.056), (-0.78, 0.062), (-0.46, 0.064)], sides=18)
    for i in range(6):
        y = -1.06 + i * 0.095
        m.lathe("bronze", [(y, 0.062), (y + 0.018, 0.070), (y + 0.036, 0.062)], sides=16)
    # Disc guard
    m.lathe("gold", [(-0.46, 0.065), (-0.43, 0.155), (-0.39, 0.155), (-0.36, 0.065)], sides=20)
    # Heavy curved war-dao blade
    spine = [(-0.08, -0.36, 0.0), (-0.10, 0.12, 0.0), (-0.08, 0.62, 0.0), (0.02, 1.06, 0.0), (0.14, 1.38, 0.0)]
    edge  = [(0.10, -0.36, 0.0), (0.15, 0.14, 0.0), (0.19, 0.66, 0.0), (0.21, 1.08, 0.0), (0.14, 1.38, 0.0)]
    m.single_edged_blade(spine, edge, 0.056, "dark_iron", "edge", "bronze")
    m.export("ancient_blade.glb")


def build_iron_bow():
    """-2: 制式铁胎弓 — Recurve horn-and-iron bow with nocked war arrow."""
    m = Model()
    # Recurve bow limbs
    bow_pts = [
        (-0.34, -1.24, 0.0), (-0.22, -1.05, 0.0), (0.04, -0.82, 0.0),
        (0.22, -0.45, 0.0), (0.24, 0.0, 0.0), (0.22, 0.45, 0.0),
        (0.04, 0.82, 0.0), (-0.22, 1.05, 0.0), (-0.34, 1.24, 0.0),
    ]
    bow_rad = [
        (0.024, 0.018), (0.038, 0.026), (0.052, 0.034), (0.058, 0.038),
        (0.068, 0.048), (0.058, 0.038), (0.052, 0.034), (0.038, 0.026), (0.024, 0.018)
    ]
    m.tube("dark_iron", bow_pts, bow_rad, sides=16)
    # Leather handle wrap + gold tips
    m.tube("leather", [(0.23, -0.18, 0.0), (0.245, 0.0, 0.0), (0.23, 0.18, 0.0)], [0.072, 0.078, 0.072], sides=16)
    for y_end in (-1.22, 1.22):
        m.ellipsoid((-0.33, y_end, 0.0), (0.040, 0.055, 0.032), "gold", sides=12, bands=8)
    # Bowstring
    m.rod((-0.33, -1.22, 0.0), (-0.33, 1.22, 0.0), 0.011, 0.011, "string", sides=8)
    # Nocked war arrow
    m.rod((-0.34, 0.0, 0.0), (0.72, 0.0, 0.0), 0.016, 0.014, "horn", sides=10)
    # Broadhead arrowhead
    m.tube("edge", [(0.68, 0.0, 0.0), (0.78, 0.0, 0.0), (0.94, 0.0, 0.0)],
           [(0.016, 0.016), (0.048, 0.014), (0.002, 0.002)], sides=6, smooth=False)
    # Fletching feathers
    for ang in (0.0, 2.094, 4.188):
        dy, dz = math.cos(ang) * 0.065, math.sin(ang) * 0.065
        m.quad("feather", (-0.30, 0.0, 0.0), (-0.08, 0.0, 0.0),
               (-0.14, dy, dz), (-0.32, dy * 0.9, dz * 0.9), smooth=False)
    m.export("iron_bow.glb")


def build_red_hare():
    """-1: 赤兔马 — Smooth-shaded armored warhorse with flowing mane, saddle, armor & articulated limbs."""
    m = Model()
    # Sculpted muscular torso via smooth lofted spine
    torso_pts = [
        (-0.82, 1.30, 0.0), (-0.54, 1.32, 0.0), (-0.16, 1.28, 0.0),
        (0.24, 1.30, 0.0), (0.56, 1.34, 0.0), (0.72, 1.42, 0.0),
    ]
    torso_rad = [
        (0.30, 0.28), (0.43, 0.36), (0.39, 0.34),
        (0.42, 0.35), (0.44, 0.34), (0.32, 0.25),
    ]
    m.tube("chestnut", torso_pts, torso_rad, sides=22)

    # Arched muscular neck
    neck_pts = [
        (0.56, 1.36, 0.0), (0.68, 1.56, 0.0), (0.78, 1.78, 0.0), (0.88, 1.98, 0.0),
    ]
    neck_rad = [(0.30, 0.24), (0.26, 0.21), (0.21, 0.17), (0.16, 0.14)]
    m.tube("chestnut", neck_pts, neck_rad, sides=20)

    # Sculpted horse head & muzzle
    head_pts = [
        (0.84, 2.02, 0.0), (0.98, 2.04, 0.0), (1.14, 1.95, 0.0), (1.28, 1.85, 0.0),
    ]
    head_rad = [(0.20, 0.17), (0.21, 0.18), (0.15, 0.13), (0.11, 0.10)]
    m.tube("chestnut", head_pts, head_rad, sides=18)
    m.ellipsoid((1.29, 1.84, 0.0), (0.11, 0.095, 0.10), "chestnut_dk", sides=14, bands=8, tilt=-0.35)

    # Golden warhorse chamfron (马面甲)
    m.tube("gold", [
        (0.92, 2.13, 0.0), (1.06, 2.07, 0.0), (1.20, 1.96, 0.0)
    ], [(0.055, 0.11), (0.048, 0.10), (0.030, 0.07)], sides=12)
    m.ellipsoid((1.03, 2.12, 0.0), (0.042, 0.032, 0.038), "crimson", sides=10, bands=6)

    # Flowing layered mane
    for i in range(6):
        t = i / 5.0
        base = lerp3((0.46, 1.62, 0.0), (0.82, 2.12, 0.0), t)
        m.tube("mane", [
            base,
            add(base, (-0.12, 0.05, 0.0)),
            add(base, (-0.24, -0.06, 0.0)),
        ], [0.065, 0.052, 0.014], sides=10)

    # Ears, eyes, bridle & reins
    for side in (-1.0, 1.0):
        z = 0.14 * side
        m.tube("chestnut", [
            (0.84, 2.14, z * 0.72), (0.82, 2.34, z * 0.92), (0.86, 2.46, z * 0.85)
        ], [0.052, 0.030, 0.008], sides=10)
        m.ellipsoid((1.02, 2.06, z * 1.12), (0.046, 0.038, 0.032), "eye", sides=12, bands=8)
        # Bridle straps & golden bit ring
        m.rod((0.90, 2.14, z * 1.15), (1.16, 1.88, z * 0.92), 0.014, 0.014, "gold", sides=8)
        m.ellipsoid((1.16, 1.86, z * 0.95), (0.034, 0.034, 0.012), "gold", sides=10, bands=6)
        m.tube("leather", [
            (1.14, 1.86, z * 0.96), (0.68, 1.72, z * 1.95), (0.14, 1.68, z * 1.45)
        ], [0.014, 0.014, 0.014], sides=8)

    # Golden breastplate & crimson saddle blanket (鞍鞯)
    m.tube("gold", [
        (0.56, 1.26, -0.34), (0.76, 1.24, -0.18), (0.82, 1.22, 0.0),
        (0.76, 1.24, 0.18), (0.56, 1.26, 0.34),
    ], [0.042, 0.052, 0.062, 0.052, 0.042], sides=12)
    m.ellipsoid((0.83, 1.22, 0.0), (0.045, 0.055, 0.055), "crimson", sides=12, bands=8)

    for side in (-1.0, 1.0):
        m.ellipsoid((-0.14, 1.38, 0.31 * side), (0.46, 0.24, 0.065), "crimson", sides=16, bands=8)
        m.ellipsoid((-0.14, 1.36, 0.33 * side), (0.42, 0.20, 0.045), "gold", sides=14, bands=6)
        # Stirrup strap & bronze stirrup
        m.rod((-0.10, 1.48, 0.37 * side), (-0.10, 0.92, 0.38 * side), 0.018, 0.018, "leather", sides=8)
        m.ellipsoid((-0.10, 0.90, 0.39 * side), (0.088, 0.052, 0.038), "gold", sides=12, bands=6)

    # Leather war saddle with high front/rear golden cantles
    m.ellipsoid((-0.14, 1.60, 0.0), (0.38, 0.15, 0.30), "leather", sides=18, bands=10)
    m.ellipsoid((-0.44, 1.72, 0.0), (0.10, 0.12, 0.26), "gold", sides=16, bands=8, tilt=0.25)
    m.ellipsoid((0.14, 1.74, 0.0), (0.10, 0.13, 0.25), "gold", sides=16, bands=8, tilt=-0.25)

    # Articulated legs (keeping exact node names for animation compatibility)
    legs = [
        ("ForeNear",  0.48,  0.22,  0.54),
        ("ForeFar",   0.52, -0.22,  0.57),
        ("HindNear", -0.54,  0.22, -0.70),
        ("HindFar",  -0.58, -0.22, -0.75),
    ]
    for name, x, z, knee_x in legs:
        m.part(name, (x, 1.18, z))
        m.tube("chestnut", [
            (x, 1.18, z), (knee_x, 0.66, z), (x - 0.02, 0.20, z),
        ], [(0.145, 0.13), (0.082, 0.075), (0.052, 0.050)], sides=16)
        # Golden knee greave + fetlock + iron-shod hoof
        m.ellipsoid((knee_x + 0.02, 0.66, z), (0.086, 0.095, 0.082), "gold", sides=12, bands=6)
        m.lathe("hoof", [
            (0.02, 0.082), (0.08, 0.076), (0.16, 0.056), (0.20, 0.052)
        ], sides=16, offset=(x - 0.02, 0.0, z))

    # Sweeping multi-strand tail
    m.part("Tail", (-0.86, 1.40, 0.0))
    m.tube("mane", [
        (-0.82, 1.42, 0.0), (-1.04, 1.28, 0.0), (-1.18, 0.96, 0.0), (-1.22, 0.56, 0.0)
    ], [0.088, 0.135, 0.110, 0.032], sides=14)
    for side in (-1.0, 1.0):
        m.tube("mane", [
            (-0.88, 1.38, side * 0.03), (-1.10, 1.18, side * 0.09), (-1.26, 0.72, side * 0.07)
        ], [0.055, 0.075, 0.020], sides=10)

    m.export("red_hare.glb")


if __name__ == "__main__":
    DESTINATION.mkdir(parents=True, exist_ok=True)
    build_sky_halberd()
    build_seven_star_dagger()
    build_green_dragon()
    build_serpent_spear()
    build_twin_swords()
    build_tri_point_blade()
    build_twin_halberds()
    build_heaven_sword()
    build_azure_sword()
    build_moon_spear()
    build_ancient_blade()
    build_iron_bow()
    build_red_hare()
    print("Generated all 13 high-detail smooth-shaded GLB models in", DESTINATION)
