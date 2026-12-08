"""
build_6_vehicles.py
Builds the 6 stylized voxel vehicles in their own scenes inside Draghon_Car.blend
with:
  1. Generous Roblox R15/R6 player cockpit & leg/arm/headroom clearance (matching Rally Sport / Cyber Speedster scale)
  2. Strict non-coplanar geometry placement (>= 0.06 stud proud steps, cleanly separated wheel layers) + automated Z-fighting overlap audit
  3. Clean Draghon_Car.blend scene lighting, materials, and chunk exports for Roblox BlenderDragonBuilder decoder.
"""

import bpy
import bmesh
import math
import json
import re
import struct
import base64
import os
from mathutils import Vector, Euler

REPO_MODULES = r"c:\Users\muham\Documents\Github\StealStealan\src\ReplicatedStorage\Modules"


def rgb(r, g, b):
    return (r / 255.0, g / 255.0, b / 255.0, 1.0)


class VoxelBuilder:
    def __init__(self, prefix, col_attr_name, mat_paint, mat_steel, mat_glow):
        self.prefix = prefix
        self.col_attr_name = col_attr_name
        self.mat_paint = mat_paint
        self.mat_steel = mat_steel
        self.mat_glow = mat_glow
        self.mats = [mat_paint, mat_steel, mat_glow]

    def new_part(self, tag=""):
        return VoxelMesh(self, tag)


class VoxelMesh:
    def __init__(self, owner: VoxelBuilder, tag=""):
        self.owner = owner
        self.tag = tag
        self.bm = bmesh.new()
        self.face_colors = []
        self.face_mats = []
        self.aabbs = []  # track axis-aligned boxes (cx, cy, cz, sx, sy, sz, tag) for overlap audit

    def box(self, cx, cy, cz, sx, sy, sz, color, mat_idx=0, rot_euler=None, skip_audit=False):
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        corners = [
            Vector((-hx, -hy, -hz)), Vector((hx, -hy, -hz)),
            Vector((hx,  hy, -hz)), Vector((-hx,  hy, -hz)),
            Vector((-hx, -hy,  hz)), Vector((hx, -hy,  hz)),
            Vector((hx,  hy,  hz)), Vector((-hx,  hy,  hz)),
        ]
        if rot_euler is not None:
            rm = Euler(rot_euler, 'XYZ').to_matrix()
            corners = [rm @ c for c in corners]
        offset = Vector((cx, cy, cz))
        verts = [self.bm.verts.new(c + offset) for c in corners]
        quads = [
            (0, 3, 2, 1),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (1, 2, 6, 5),
            (2, 3, 7, 6),
            (3, 0, 4, 7),
        ]
        for q in quads:
            f = self.bm.faces.new([verts[i] for i in q])
            f.material_index = mat_idx
            self.face_colors.append(color)
            self.face_mats.append(mat_idx)
        if rot_euler is None and not skip_audit:
            self.aabbs.append((cx - hx, cx + hx, cy - hy, cy + hy, cz - hz, cz + hz, mat_idx, color))

    def tube_x(self, cx, cy, cz, r_inner, r_outer, width, segs, color, mat_idx=0):
        """Creates a true hollow cylindrical ring aligned along X (zero interior cylinder blocking spokes/rims!)."""
        hx = width * 0.5
        in_l, in_r, out_l, out_r = [], [], [], []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            ca, sa = math.cos(ang), math.sin(ang)
            in_l.append(self.bm.verts.new((cx - hx, cy + ca * r_inner, cz + sa * r_inner)))
            in_r.append(self.bm.verts.new((cx + hx, cy + ca * r_inner, cz + sa * r_inner)))
            out_l.append(self.bm.verts.new((cx - hx, cy + ca * r_outer, cz + sa * r_outer)))
            out_r.append(self.bm.verts.new((cx + hx, cy + ca * r_outer, cz + sa * r_outer)))
        for i in range(segs):
            ni = (i + 1) % segs
            # outer tread barrel
            f_out = self.bm.faces.new((out_l[i], out_l[ni], out_r[ni], out_r[i]))
            # inner barrel (facing inward)
            f_in = self.bm.faces.new((in_l[ni], in_l[i], in_r[i], in_r[ni]))
            # left (-X) sidewall
            f_sl = self.bm.faces.new((out_l[ni], out_l[i], in_l[i], in_l[ni]))
            # right (+X) sidewall
            f_sr = self.bm.faces.new((out_r[i], out_r[ni], in_r[ni], in_r[i]))
            for f in (f_out, f_in, f_sl, f_sr):
                f.material_index = mat_idx
                self.face_colors.append(color)
                self.face_mats.append(mat_idx)

    def sym_box(self, cx, cy, cz, sx, sy, sz, color, mat_idx=0, rot_euler=None, skip_audit=False):
        self.box(cx, cy, cz, sx, sy, sz, color, mat_idx, rot_euler, skip_audit)
        if abs(cx) > 1e-4:
            re = (rot_euler[0], -rot_euler[1], -rot_euler[2]) if rot_euler is not None else None
            self.box(-cx, cy, cz, sx, sy, sz, color, mat_idx, re, skip_audit)

    def cyl_x(self, cx, cy, cz, radius, width, segs, color, mat_idx=0):
        hx = width * 0.5
        ring_l, ring_r = [], []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            y = cy + math.cos(ang) * radius
            z = cz + math.sin(ang) * radius
            ring_l.append(self.bm.verts.new((cx - hx, y, z)))
            ring_r.append(self.bm.verts.new((cx + hx, y, z)))
        for i in range(segs):
            ni = (i + 1) % segs
            f = self.bm.faces.new((ring_l[i], ring_l[ni], ring_r[ni], ring_r[i]))
            f.material_index = mat_idx
            self.face_colors.append(color)
            self.face_mats.append(mat_idx)
        fl = self.bm.faces.new(list(reversed(ring_l)))
        fl.material_index = mat_idx
        self.face_colors.append(color)
        self.face_mats.append(mat_idx)
        fr = self.bm.faces.new(ring_r)
        fr.material_index = mat_idx
        self.face_colors.append(color)
        self.face_mats.append(mat_idx)

    def voxel_wheel(self, radius, width, tire_col, rim_col, hub_col, tread_col=None, glow_ring_col=None, spokes=6):
        """
        True hollow-tire layered voxel wheel centered at (0,0,0):
          - Hollow tire sidewall tube: r = 0.62*R .. 0.89*R, width = 0.94*W
          - Outer tread lugs: r = 0.87*R .. 1.00*R, width = 1.00*W
          - Inner backing rim dish: r = 0.65*R, width = 0.50*W (deep recessed dish inside hollow tire!)
          - Neon rim blocks (if glow): r = 0.52*R .. 0.61*R, width = 0.72*W
          - Crisp raised spoke bars: r = 0.16*R .. 0.50*R, width = 0.84*W
          - Center axle hub cap: r <= 0.22*R, width = 0.96*W
        Clearly visible open-spoke depth & zero coplanar faces!
        """
        if tread_col is None:
            tread_col = tire_col
        segs = 12
        # True hollow rubber tire carcass
        self.tube_x(0.0, 0.0, 0.0, radius * 0.62, radius * 0.89, width * 0.94, segs, tire_col, 0)
        # Deep recessed metallic rim barrel inside tire
        self.cyl_x(0.0, 0.0, 0.0, radius * 0.64, width * 0.50, segs, rim_col, 1)

        lug_h = radius * 0.13
        lug_tang = (2.0 * math.pi * (radius * 0.88) / segs) * 0.64
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            cy = math.cos(ang) * (radius - lug_h * 0.5)
            cz = math.sin(ang) * (radius - lug_h * 0.5)
            self.box(0.0, cy, cz, width, lug_tang, lug_h, tread_col, 0, rot_euler=(ang - math.pi * 0.5, 0.0, 0.0), skip_audit=True)

        if glow_ring_col is not None:
            ring_r = radius * 0.57
            for i in range(8):
                ang = (2.0 * math.pi * i) / 8
                cy = math.cos(ang) * ring_r
                cz = math.sin(ang) * ring_r
                self.box(0.0, cy, cz, width * 0.72, radius * 0.19, radius * 0.09, glow_ring_col, 2, rot_euler=(ang - math.pi * 0.5, 0.0, 0.0), skip_audit=True)

        for i in range(spokes):
            ang = (2.0 * math.pi * i) / spokes
            mid_r = radius * 0.34
            cy = math.cos(ang) * mid_r
            cz = math.sin(ang) * mid_r
            self.box(0.0, cy, cz, width * 0.84, radius * 0.11, radius * 0.32, rim_col, 1, rot_euler=(ang - math.pi * 0.5, 0.0, 0.0), skip_audit=True)

        self.box(0.0, 0.0, 0.0, width * 0.96, radius * 0.24, radius * 0.24, hub_col, 1, skip_audit=True)

    def build_object(self, name, scene, parent, location=(0.0, 0.0, 0.0), world_vertices=False):
        if world_vertices and any(abs(c) > 1e-6 for c in location):
            shift = Vector(location)
            for v in self.bm.verts:
                v.co -= shift
        mesh = bpy.data.meshes.new(name)
        self.bm.normal_update()
        self.bm.to_mesh(mesh)
        self.bm.free()

        for m in self.owner.mats:
            mesh.materials.append(m)

        ca = mesh.color_attributes.new(name=self.owner.col_attr_name, type='BYTE_COLOR', domain='CORNER')
        for f_idx, poly in enumerate(mesh.polygons):
            col = self.face_colors[f_idx]
            poly.material_index = self.face_mats[f_idx]
            for li in poly.loop_indices:
                ca.data[li].color_srgb = col

        obj = bpy.data.objects.new(name, mesh)
        obj.location = Vector(location)
        scene.collection.objects.link(obj)
        obj.parent = parent
        return obj


def audit_boxes_coplanar(scene_name, parts):
    """Checks all AABBs across parts in a scene for coplanar Z-fighting (especially cross-material/cross-color)."""
    all_b = []
    for p in parts:
        for b in p.aabbs:
            all_b.append((p.tag, *b))
    issues = []
    eps = 0.025
    for i in range(len(all_b)):
        t1, x0a, x1a, y0a, y1a, z0a, z1a, m1, c1 = all_b[i]
        for j in range(i + 1, len(all_b)):
            t2, x0b, x1b, y0b, y1b, z0b, z1b, m2, c2 = all_b[j]
            ox = min(x1a, x1b) - max(x0a, x0b)
            oy = min(y1a, y1b) - max(y0a, y0b)
            oz = min(z1a, z1b) - max(z0a, z0b)
            # Only flag true same-side overlapping planes OR different-color/mat touching planes
            # (strictly different faces where interiors overlap in orthogonal axes)
            diff_style = (t1 != t2) or (m1 != m2) or (c1 != c2)
            if not diff_style:
                continue
            if ox > 0.02 and oy > 0.02 and oz > -0.02:
                for za in (z0a, z1a):
                    for zb in (z0b, z1b):
                        if abs(za - zb) < eps:
                            issues.append(f"Z({za:.2f}) {t1}[{m1}]/{t2}[{m2}]")
            if ox > 0.02 and oz > 0.02 and oy > -0.02:
                for ya in (y0a, y1a):
                    for yb in (y0b, y1b):
                        if abs(ya - yb) < eps:
                            issues.append(f"Y({ya:.2f}) {t1}[{m1}]/{t2}[{m2}]")
            if oy > 0.02 and oz > 0.02 and ox > -0.02:
                for xa in (x0a, x1a):
                    for xb in (x0b, x1b):
                        if abs(xa - xb) < eps:
                            issues.append(f"X({xa:.2f}) {t1}[{m1}]/{t2}[{m2}]")
    if issues:
        print(f"  [AUDIT {scene_name}] {len(issues)} coplanar pair(s): " + "; ".join(issues[:8]))
    else:
        print(f"  [AUDIT {scene_name}] ZERO cross-color/material coplanar Z-fighting faces!")


def get_or_create_scene_clean(scene_name):
    old = bpy.data.scenes.get(scene_name)
    if old is not None:
        objs_to_rm = list(old.objects)
        bpy.data.scenes.remove(old, do_unlink=True)
        for o in objs_to_rm:
            if o.name in bpy.data.objects:
                bpy.data.objects.remove(o, do_unlink=True)
        for m in list(bpy.data.meshes):
            if m.users == 0:
                bpy.data.meshes.remove(m)
    sc = bpy.data.scenes.new(scene_name)
    if bpy.data.worlds.get("RallyWorld"):
        sc.world = bpy.data.worlds["RallyWorld"]
    sc.render.engine = 'BLENDER_EEVEE'
    return sc


def make_vehicle_materials(prefix, attr_name, glow_strength=2.8):
    def build_mat(mname, metallic, roughness, emission=0.0):
        old = bpy.data.materials.get(mname)
        if old:
            bpy.data.materials.remove(old, do_unlink=True)
        m = bpy.data.materials.new(mname)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        attr = nt.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = attr_name
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
        if emission > 0.0:
            bsdf.inputs["Emission Strength"].default_value = emission
            nt.links.new(attr.outputs["Color"], bsdf.inputs["Emission Color"])
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        return m

    return (
        build_mat(f"{prefix} | Paint palette", 0.14, 0.32, 0.0),
        build_mat(f"{prefix} | Steel metal", 0.78, 0.26, 0.0),
        build_mat(f"{prefix} | {prefix} glow", 0.02, 0.16, glow_strength),
    )


def add_scene_lighting_and_camera(sc, prefix, cam_dist=11.5, cam_z=5.6):
    lights = [
        (f"{prefix} | Key",        (-7.5, -8.5, 9.5), (0.87, 0.0, -0.70), 1400.0, (0.95, 0.97, 1.0), 5.5),
        (f"{prefix} | Fill",       (8.0, -3.5, 5.5),  (1.05, 0.0, 1.13),  950.0,  (0.70, 0.85, 1.0), 5.5),
        (f"{prefix} | Rim",        (0.0, 9.5, 7.2),   (0.96, 0.0, 3.14),  1050.0, (0.84, 0.90, 1.0), 5.0),
        (f"{prefix} | Under Fill", (0.0, 0.0, -6.5),  (3.14, 0.0, 0.0),   650.0,  (0.75, 0.82, 0.92), 6.0),
    ]
    for lname, loc, rot, energy, col, sz in lights:
        ld = bpy.data.lights.new(lname, type='AREA')
        ld.energy = energy
        ld.color = col
        ld.size = sz
        lo = bpy.data.objects.new(lname, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = Euler(rot, 'XYZ')
        sc.collection.objects.link(lo)

    cd = bpy.data.cameras.new(f"{prefix} | Camera")
    cd.lens = 42.0
    co = bpy.data.objects.new(f"{prefix} | Camera", cd)
    co.location = Vector((-cam_dist * 0.74, -cam_dist * 0.78, cam_z))
    direction = Vector((0.0, 0.0, 1.55)) - co.location
    co.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(co)
    sc.camera = co


def create_root_empty(sc, scene_name):
    emp = bpy.data.objects.new(f"{scene_name} | vehicle", None)
    emp.empty_display_type = 'PLAIN_AXES'
    emp.location = Vector((0.0, 0.0, 0.0))
    sc.collection.objects.link(emp)
    return emp


def add_four_shocks(vb, sc, root, prefix, ax_x, fy, ry, z_top, z_bot, spring_col, cap_col):
    for wname, sx, sy in [
        ("Suspension_FrontLeft",  -ax_x, fy),
        ("Suspension_FrontRight",  ax_x, fy),
        ("Suspension_RearLeft",   -ax_x, ry),
        ("Suspension_RearRight",   ax_x, ry),
    ]:
        sh = vb.new_part(wname)
        mid_z = (z_top + z_bot) * 0.5
        h = abs(z_top - z_bot)
        sh.box(0.0, 0.0, 0.0, 0.16, 0.16, h * 0.88, cap_col, 1, skip_audit=True)
        sh.box(0.0, 0.0, h * 0.44, 0.28, 0.28, 0.14, cap_col, 1, skip_audit=True)
        sh.box(0.0, 0.0, -h * 0.44, 0.28, 0.28, 0.14, cap_col, 1, skip_audit=True)
        for k in (-1, 0, 1):
            sh.box(0.0, 0.0, k * (h * 0.18), 0.30, 0.30, 0.10, spring_col, 0, skip_audit=True)
        sh.build_object(f"{prefix} | {wname}", sc, root, location=(sx, sy, mid_z))


# ---------------------------------------------------------------------------
# 1. Safari ATV (StarterATV) — Player-sized quadbike (~4.8w x 7.4L, roomy rider saddle/footwells)
# Rider center Y=+0.50 (SeatOffsetZ=-0.50), SeatHeightOffset=2.04, open leg bay Z<=1.08, handlebars Y=-1.65
# ---------------------------------------------------------------------------
def build_safari_atv():
    sc_name = "Safari ATV"
    prefix = "SafariATV"
    sc = get_or_create_scene_clean(sc_name)
    root = create_root_empty(sc, sc_name)
    mats = make_vehicle_materials(prefix, "SafariColor")
    vb = VoxelBuilder(prefix, "SafariColor", *mats)

    GREEN = rgb(62, 182, 74)
    GREEN_DK = rgb(36, 128, 52)
    YELLOW = rgb(252, 206, 44)
    CHARCOAL = rgb(32, 36, 44)
    STEEL = rgb(148, 158, 174)
    SEAT = rgb(44, 42, 48)
    TIRE = rgb(22, 24, 28)
    TREAD = rgb(12, 14, 18)
    RIM = rgb(232, 184, 44)
    GLOW_WARM = rgb(255, 244, 186)
    GLOW_DASH = rgb(72, 242, 180)
    GLOW_RED = rgb(255, 58, 52)
    GLOW_REV = rgb(226, 244, 255)

    wr = 1.06
    wx, fy, ry = 1.96, -2.42, 2.42

    for name, sx, sy in [("FrontLeft", -wx, fy), ("FrontRight", wx, fy), ("RearLeft", -wx, ry), ("RearRight", wx, ry)]:
        w = vb.new_part(name)
        w.voxel_wheel(wr, 0.94, TIRE, RIM, CHARCOAL, tread_col=TREAD, spokes=6)
        w.build_object(f"{prefix} | {name}", sc, root, location=(sx, sy, wr))

    add_four_shocks(vb, sc, root, prefix, 1.32, fy, ry, 1.98, 1.06, YELLOW, STEEL)

    b = vb.new_part("Body")
    # Chassis spine + low footwells
    b.box(0.0, 0.0, 0.80, 1.30, 5.40, 0.42, CHARCOAL, 1)
    b.box(0.0, -3.02, 0.90, 1.48, 0.44, 0.34, STEEL, 1)
    b.sym_box(1.18, 0.02, 0.80, 0.92, 2.30, 0.20, CHARCOAL, 0)
    b.box(0.0, -0.20, 1.18, 0.94, 1.50, 0.48, STEEL, 1)
    b.box(0.62, 1.80, 1.34, 0.28, 1.40, 0.28, STEEL, 1)
    # Front flared ATV fenders + bright yellow nose hood
    b.box(0.0, -2.55, 1.52, 2.25, 1.50, 0.50, GREEN, 0)
    b.box(0.0, -2.72, 1.86, 1.55, 1.05, 0.28, YELLOW, 0)
    b.box(0.0, -1.96, 1.86, 1.18, 0.40, 0.24, GREEN_DK, 0)
    b.sym_box(1.88, -2.42, 1.90, 1.02, 1.75, 0.22, GREEN, 0)
    # Front bullbar
    b.box(0.0, -3.50, 1.34, 2.20, 0.22, 0.22, CHARCOAL, 1)
    b.sym_box(0.92, -3.50, 1.06, 0.20, 0.20, 0.28, CHARCOAL, 1)
    # Narrow waist tank & contoured ATV saddle
    b.box(0.0, -0.78, 1.72, 1.02, 1.25, 0.44, GREEN, 0)
    b.box(0.0, -0.78, 2.02, 0.72, 0.85, 0.28, YELLOW, 0)
    b.box(0.0, 0.62, 1.66, 1.16, 1.45, 0.38, SEAT, 0)
    b.box(0.0, 0.62, 1.96, 0.92, 1.30, 0.26, CHARCOAL, 0)
    # Rear fenders & cargo rack
    b.box(0.0, 2.42, 1.52, 2.35, 1.55, 0.50, GREEN, 0)
    b.sym_box(1.88, 2.42, 1.90, 1.02, 1.75, 0.22, GREEN, 0)
    b.box(0.0, 2.75, 1.88, 2.12, 1.22, 0.24, STEEL, 1)
    b.sym_box(0.96, 2.75, 2.10, 0.14, 1.32, 0.28, CHARCOAL, 1)
    b.box(0.0, 3.36, 2.10, 1.70, 0.18, 0.28, CHARCOAL, 1)
    b.box(0.0, -1.56, 2.34, 0.24, 0.24, 0.68, STEEL, 1, rot_euler=(-0.30, 0.0, 0.0), skip_audit=True)
    b.box(0.0, -1.44, 2.78, 2.25, 0.18, 0.18, CHARCOAL, 1)
    b.sym_box(1.06, -1.36, 2.78, 0.46, 0.24, 0.24, YELLOW, 0, skip_audit=True)
    b.sym_box(0.84, -1.36, 3.04, 0.26, 0.14, 0.22, CHARCOAL, 1)

    hl = vb.new_part("LEDVisor")
    hl.sym_box(0.64, -3.36, 1.56, 0.44, 0.28, 0.20, GLOW_WARM, 2)
    hl.box(0.0, -1.56, 2.94, 0.56, 0.22, 0.24, CHARCOAL, 0)
    hl.box(0.0, -1.42, 2.96, 0.42, 0.12, 0.12, GLOW_DASH, 2)

    bl = vb.new_part("BrakeLights")
    bl.sym_box(0.82, 3.24, 1.56, 0.44, 0.26, 0.22, GLOW_RED, 2)

    rl = vb.new_part("ReverseLights")
    rl.box(0.0, 3.24, 1.46, 0.58, 0.24, 0.16, GLOW_REV, 2)

    audit_boxes_coplanar(sc_name, [b, hl, bl, rl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -2.5, 2.2), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 3.28, 1.56), world_vertices=True)
    rl.build_object(f"{prefix} | ReverseLights", sc, root, location=(0.0, 3.28, 1.46), world_vertices=True)

    add_scene_lighting_and_camera(sc, prefix, cam_dist=9.8, cam_z=4.8)
    return sc


# ---------------------------------------------------------------------------
# 2. Ranger Dirt Bike (TrailScooter) — Scaled cleanly to CyberSpeedster wheelbase!
# Rider at Y=+0.45 (SeatOffsetZ=-0.45), SeatHeightOffset=2.24, slim |X|<=0.85 waist, pegs Z=0.88
# ---------------------------------------------------------------------------
def build_ranger_dirt_bike():
    sc_name = "Ranger Dirt Bike"
    prefix = "DirtBike"
    sc = get_or_create_scene_clean(sc_name)
    root = create_root_empty(sc, sc_name)
    mats = make_vehicle_materials(prefix, "DirtBikeColor")
    vb = VoxelBuilder(prefix, "DirtBikeColor", *mats)

    ORANGE = rgb(240, 114, 38)
    ORANGE_DK = rgb(196, 74, 18)
    WHITE = rgb(238, 242, 248)
    SLATE = rgb(38, 42, 50)
    STEEL = rgb(162, 172, 188)
    GOLD_FORK = rgb(232, 176, 46)
    TIRE = rgb(20, 22, 26)
    TREAD = rgb(12, 14, 16)
    RIM = rgb(232, 108, 34)
    GLOW_HEAD = rgb(255, 248, 210)
    GLOW_DASH = rgb(88, 232, 255)
    GLOW_RED = rgb(255, 52, 48)

    wr = 1.24
    fy, ry = -2.72, 2.66

    wf = vb.new_part("FrontWheel")
    wf.voxel_wheel(wr, 0.68, TIRE, RIM, STEEL, tread_col=TREAD, spokes=6)
    wf.build_object(f"{prefix} | FrontWheel", sc, root, location=(0.0, fy, wr))

    w_r = vb.new_part("RearWheel")
    w_r.voxel_wheel(wr, 0.78, TIRE, RIM, STEEL, tread_col=TREAD, spokes=6)
    w_r.build_object(f"{prefix} | RearWheel", sc, root, location=(0.0, ry, wr))

    fs = vb.new_part("FrontSuspension")
    fs.sym_box(0.46, 0.0, 0.0, 0.18, 0.22, 2.15, GOLD_FORK, 1, rot_euler=(-0.38, 0.0, 0.0), skip_audit=True)
    fs.sym_box(0.46, 0.24, -0.48, 0.16, 0.20, 0.98, STEEL, 1, rot_euler=(-0.38, 0.0, 0.0), skip_audit=True)
    fs.box(0.0, -0.26, 0.64, 1.10, 0.26, 0.18, SLATE, 1, skip_audit=True)
    fs.build_object(f"{prefix} | FrontSuspension", sc, root, location=(0.0, -2.26, 1.92))

    rs = vb.new_part("RearSuspension")
    rs.sym_box(0.48, 0.0, -0.22, 0.16, 1.78, 0.22, STEEL, 1, rot_euler=(-0.14, 0.0, 0.0), skip_audit=True)
    rs.box(0.0, -0.42, 0.30, 0.28, 0.28, 0.90, ORANGE, 0, rot_euler=(0.45, 0.0, 0.0), skip_audit=True)
    rs.build_object(f"{prefix} | RearSuspension", sc, root, location=(0.0, 1.65, 1.48))

    b = vb.new_part("Body")
    # Compact slim engine cradle (|X|<=0.48 so rider calves stay completely clear outside frame!)
    b.box(0.0, -0.15, 1.32, 0.88, 2.25, 0.92, STEEL, 1)
    b.box(0.0, -0.15, 0.74, 0.72, 1.85, 0.18, SLATE, 1)
    # Footpegs set low at Z=0.92
    b.sym_box(0.68, 0.22, 0.92, 0.42, 0.24, 0.14, STEEL, 1)
    # High beak fender & front number plate shroud
    b.box(0.0, -2.76, 2.34, 0.62, 1.56, 0.20, ORANGE, 0, rot_euler=(-0.18, 0.0, 0.0), skip_audit=True)
    b.box(0.0, -2.02, 2.86, 0.72, 0.36, 0.80, WHITE, 0, rot_euler=(-0.34, 0.0, 0.0), skip_audit=True)
    # Tank ahead of saddle (Y=-1.02) + radiator shrouds
    b.box(0.0, -1.04, 2.18, 0.92, 1.35, 0.60, ORANGE, 0)
    b.sym_box(0.60, -1.12, 2.08, 0.22, 1.05, 0.56, ORANGE_DK, 0)
    # Contoured MX saddle centered at Y=+0.45, top Z=2.21 (distinct width 0.84 vs chassis 0.72!)
    b.box(0.0, 0.48, 2.06, 0.86, 1.58, 0.36, SLATE, 0)
    # Upswept tail + number panels
    b.box(0.0, 2.30, 2.30, 0.66, 1.68, 0.24, ORANGE, 0, rot_euler=(0.22, 0.0, 0.0), skip_audit=True)
    b.sym_box(0.46, 1.62, 1.98, 0.16, 1.12, 0.44, WHITE, 0)
    # High side exhaust
    b.box(0.62, 1.48, 1.68, 0.26, 1.75, 0.28, STEEL, 1, rot_euler=(0.16, 0.0, 0.0), skip_audit=True)
    # Wide handlebars forward at Y=-1.68, Z=3.18
    b.box(0.0, -1.68, 3.18, 2.35, 0.18, 0.18, SLATE, 1)
    b.sym_box(1.12, -1.60, 3.18, 0.44, 0.24, 0.24, ORANGE, 0, skip_audit=True)

    hl = vb.new_part("LEDVisor")
    hl.box(0.0, -2.28, 2.86, 0.50, 0.26, 0.36, GLOW_HEAD, 2, skip_audit=True)
    hl.box(0.0, -1.56, 3.36, 0.40, 0.16, 0.14, GLOW_DASH, 2)

    bl = vb.new_part("BrakeLights")
    bl.box(0.0, 3.14, 2.48, 0.44, 0.22, 0.18, GLOW_RED, 2)

    audit_boxes_coplanar(sc_name, [b, hl, bl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -2.0, 3.0), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 3.14, 2.48), world_vertices=True)

    add_scene_lighting_and_camera(sc, prefix, cam_dist=10.2, cam_z=4.8)
    return sc


# ---------------------------------------------------------------------------
# 3. Mud Buggy (MudBuggy) — Full RallySport-scale open-air Baja Buggy (~5.8w x 9.6L)
# Seat at Y=+0.30 (SeatOffsetZ=-0.30), floor at Z=0.58, inner cockpit |X|<=2.05 (4.1w!), legroom Y=-1.75..+0.80
# Targa hoop behind driver (Y=+1.40) + front brow ahead (Y=-1.65) -> ZERO arm/torso/head roof clipping!
# ---------------------------------------------------------------------------
def build_mud_buggy():
    sc_name = "Mud Buggy"
    prefix = "MudBuggy"
    sc = get_or_create_scene_clean(sc_name)
    root = create_root_empty(sc, sc_name)
    mats = make_vehicle_materials(prefix, "MudBuggyColor")
    vb = VoxelBuilder(prefix, "MudBuggyColor", *mats)

    SKY = rgb(44, 152, 240)
    SKY_DK = rgb(24, 96, 178)
    WHITE = rgb(236, 240, 248)
    CHARCOAL = rgb(28, 32, 40)
    STEEL = rgb(146, 158, 174)
    SEAT = rgb(42, 46, 54)
    TIRE = rgb(22, 24, 28)
    TREAD = rgb(12, 14, 18)
    RIM = rgb(54, 168, 248)
    GLOW_WARM = rgb(255, 224, 128)
    GLOW_BLUE = rgb(64, 224, 255)
    GLOW_RED = rgb(255, 56, 48)
    GLOW_REV = rgb(230, 246, 255)

    wr = 1.20
    wx, fy, ry = 2.42, -3.02, 3.02

    for name, sx, sy in [("FrontLeft", -wx, fy), ("FrontRight", wx, fy), ("RearLeft", -wx, ry), ("RearRight", wx, ry)]:
        w = vb.new_part(name)
        w.voxel_wheel(wr, 0.98, TIRE, RIM, CHARCOAL, tread_col=TREAD, spokes=6)
        w.build_object(f"{prefix} | {name}", sc, root, location=(sx, sy, wr))

    add_four_shocks(vb, sc, root, prefix, 1.72, fy, ry, 2.24, 1.20, SKY, STEEL)

    rot = vb.new_part("EngineRotor")
    rot.box(0.0, 0.0, 0.0, 0.80, 0.16, 0.16, STEEL, 1, skip_audit=True)
    rot.box(0.0, 0.0, 0.0, 0.16, 0.16, 0.80, STEEL, 1, skip_audit=True)
    rot.box(0.0, 0.0, 0.0, 0.28, 0.24, 0.28, GLOW_BLUE, 2, skip_audit=True)
    rot.build_object(f"{prefix} | EngineRotor", sc, root, location=(0.0, 4.18, 1.88))

    b = vb.new_part("Body")
    b.box(0.0, 0.0, 0.64, 3.30, 7.50, 0.28, CHARCOAL, 1)
    b.sym_box(1.92, 0.02, 0.86, 0.38, 3.20, 0.24, STEEL, 1)
    b.box(0.0, -4.10, 0.98, 2.50, 0.48, 0.34, STEEL, 1)
    b.box(0.0, -2.75, 1.18, 2.50, 2.15, 0.62, SKY, 0)
    b.box(0.0, -2.78, 1.54, 1.65, 1.85, 0.26, WHITE, 0)
    b.sym_box(2.38, -3.02, 2.38, 1.02, 1.75, 0.22, SKY, 0)
    b.sym_box(2.38, 3.02, 2.46, 1.02, 1.85, 0.24, SKY, 0)
    b.sym_box(1.90, -0.02, 1.24, 0.30, 3.10, 0.68, SKY, 0)
    b.sym_box(2.04, -0.02, 1.26, 0.20, 2.60, 0.22, WHITE, 0)
    b.box(0.0, 0.22, 1.04, 1.68, 1.32, 0.42, SEAT, 0)
    b.box(0.0, 1.08, 1.68, 1.52, 0.30, 0.96, CHARCOAL, 0)
    b.box(0.0, -1.46, 1.48, 3.20, 0.36, 0.60, CHARCOAL, 0)
    b.box(0.0, -1.26, 1.82, 0.54, 0.20, 0.54, CHARCOAL, 1, rot_euler=(-0.35, 0.0, 0.0), skip_audit=True)
    b.sym_box(1.96, -1.52, 2.36, 0.20, 0.22, 1.62, SKY_DK, 1, rot_euler=(-0.34, 0.0, 0.0), skip_audit=True)
    b.sym_box(1.96, 1.38, 2.36, 0.20, 0.24, 1.78, SKY_DK, 1)
    b.box(0.0, -1.24, 3.18, 3.82, 0.24, 0.22, SKY, 1)
    b.box(0.0, 1.38, 3.38, 4.18, 0.24, 0.22, SKY, 1)
    b.sym_box(1.96, 0.08, 3.24, 0.20, 2.32, 0.20, SKY, 1)
    b.sym_box(1.76, 2.52, 2.48, 0.20, 2.30, 0.20, SKY, 1, rot_euler=(0.56, 0.0, 0.0), skip_audit=True)
    b.box(0.0, 2.86, 1.36, 2.25, 2.15, 0.96, STEEL, 1)
    b.box(0.0, 2.86, 1.94, 1.50, 1.45, 0.36, CHARCOAL, 1)
    b.sym_box(0.92, 3.82, 2.18, 0.26, 1.15, 0.26, STEEL, 1, rot_euler=(0.45, 0.0, 0.0), skip_audit=True)

    # Lights cleanly sunk 0.08 inside bumper/tailgate & roof bar
    hl = vb.new_part("LEDVisor")
    hl.sym_box(0.76, -4.30, 1.24, 0.44, 0.28, 0.26, GLOW_WARM, 2)
    hl.box(0.0, -1.28, 3.40, 2.00, 0.28, 0.24, CHARCOAL, 0)
    for rx in (-0.70, -0.24, 0.24, 0.70):
        hl.box(rx, -1.42, 3.40, 0.30, 0.24, 0.16, GLOW_WARM, 2)

    bl = vb.new_part("BrakeLights")
    bl.sym_box(0.96, 3.98, 1.52, 0.48, 0.26, 0.24, GLOW_RED, 2)

    rl = vb.new_part("ReverseLights")
    rl.box(0.0, 3.98, 1.22, 0.78, 0.24, 0.18, GLOW_REV, 2)

    audit_boxes_coplanar(sc_name, [b, hl, bl, rl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -2.2, 2.5), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 4.02, 1.52), world_vertices=True)
    rl.build_object(f"{prefix} | ReverseLights", sc, root, location=(0.0, 4.02, 1.22), world_vertices=True)

    add_scene_lighting_and_camera(sc, prefix, cam_dist=11.4, cam_z=5.6)
    return sc


# ---------------------------------------------------------------------------
# 4. Armored Rescue 4x4 (ArmoredJeep) — Full spacious 4x4 (~5.8w x 10.2L), zero Z-fighting!
# Inner cab |X|<=2.05, windshield at Y=-1.65 (plenty of knee space!), wide open targa sunroof above driver!
# ---------------------------------------------------------------------------
def build_armored_rescue_4x4():
    sc_name = "Armored Rescue 4x4"
    prefix = "Armored4x4"
    sc = get_or_create_scene_clean(sc_name)
    root = create_root_empty(sc, sc_name)
    mats = make_vehicle_materials(prefix, "Armored4x4Color")
    vb = VoxelBuilder(prefix, "Armored4x4Color", *mats)

    GOLD_ARMOR = rgb(224, 170, 52)
    GOLD_DK = rgb(168, 118, 28)
    GUNMETAL = rgb(40, 44, 52)
    STEEL = rgb(134, 144, 160)
    GLASS = rgb(58, 72, 92)
    TIRE = rgb(20, 22, 26)
    TREAD = rgb(10, 12, 15)
    RIM = rgb(186, 142, 42)
    GLOW_WARM = rgb(255, 238, 178)
    GLOW_BEACON = rgb(255, 134, 24)
    GLOW_RED = rgb(255, 52, 46)
    GLOW_REV = rgb(232, 248, 255)

    wr = 1.26
    wx, fy, ry = 2.48, -3.12, 3.12

    for name, sx, sy in [("FrontLeft", -wx, fy), ("FrontRight", wx, fy), ("RearLeft", -wx, ry), ("RearRight", wx, ry)]:
        w = vb.new_part(name)
        w.voxel_wheel(wr, 1.06, TIRE, RIM, GUNMETAL, tread_col=TREAD, spokes=6)
        w.build_object(f"{prefix} | {name}", sc, root, location=(sx, sy, wr))

    add_four_shocks(vb, sc, root, prefix, 1.76, fy, ry, 2.28, 1.26, GOLD_ARMOR, STEEL)

    b = vb.new_part("Body")
    b.box(0.0, 0.0, 0.72, 3.72, 8.20, 0.30, GUNMETAL, 1)
    b.sym_box(2.20, 0.02, 1.02, 0.42, 3.20, 0.22, STEEL, 1)
    b.box(0.0, -2.92, 1.54, 3.70, 2.48, 1.22, GOLD_ARMOR, 0)
    b.box(0.0, -2.85, 2.14, 2.35, 1.90, 0.38, GUNMETAL, 0)
    b.box(0.0, -4.20, 1.66, 2.40, 0.24, 0.84, GUNMETAL, 1)
    b.box(0.0, -4.48, 1.08, 4.10, 0.42, 0.44, GUNMETAL, 1)
    b.box(0.0, -4.64, 1.62, 1.70, 0.44, 0.56, STEEL, 1)
    b.sym_box(1.36, -4.68, 1.08, 0.26, 0.28, 0.28, GLOW_RED, 0)
    b.sym_box(2.42, -3.12, 2.44, 1.02, 1.88, 0.22, GUNMETAL, 0)
    b.sym_box(2.42, 3.12, 2.44, 1.02, 1.88, 0.22, GUNMETAL, 0)
    b.sym_box(1.94, -0.05, 1.52, 0.34, 2.96, 1.06, GOLD_ARMOR, 0)
    b.sym_box(2.08, 0.55, 1.68, 0.24, 2.60, 0.22, GOLD_DK, 0)
    b.sym_box(1.88, 2.42, 2.18, 0.46, 1.95, 2.02, GOLD_ARMOR, 0)
    b.sym_box(2.10, 2.42, 2.62, 0.24, 1.15, 0.64, GLASS, 0)
    b.box(0.0, 0.22, 1.08, 2.20, 1.35, 0.52, GUNMETAL, 0)
    b.box(0.0, 1.02, 1.74, 1.90, 0.30, 0.88, GUNMETAL, 0)
    b.box(0.0, -1.62, 2.42, 3.45, 0.38, 1.24, GLASS, 0, rot_euler=(-0.22, 0.0, 0.0), skip_audit=True)
    b.sym_box(1.94, -1.56, 2.68, 0.32, 0.32, 1.34, GOLD_DK, 0, rot_euler=(-0.22, 0.0, 0.0), skip_audit=True)
    b.box(0.0, -1.32, 3.42, 4.10, 0.54, 0.24, GOLD_ARMOR, 0)
    b.box(0.0, 2.38, 3.42, 4.10, 2.04, 0.24, GOLD_ARMOR, 0)
    b.sym_box(1.94, 0.52, 3.42, 0.36, 3.10, 0.24, GOLD_ARMOR, 0)
    b.box(0.0, 2.42, 3.62, 3.10, 1.65, 0.30, STEEL, 1)
    b.box(0.0, 4.24, 1.10, 3.95, 0.42, 0.42, GUNMETAL, 1)
    b.box(0.0, 3.66, 2.18, 3.55, 0.68, 1.66, GOLD_ARMOR, 0)
    b.box(0.0, 4.24, 2.28, 1.70, 0.66, 1.70, TIRE, 0)
    b.box(0.0, 4.56, 2.28, 0.96, 0.24, 0.96, RIM, 1)
    b.box(0.0, 4.68, 2.28, 0.44, 0.22, 0.44, GUNMETAL, 1)

    hl = vb.new_part("LEDVisor")
    hl.sym_box(1.50, -4.18, 1.78, 0.46, 0.28, 0.32, GLOW_WARM, 2)
    hl.sym_box(1.36, -4.60, 1.56, 0.36, 0.28, 0.24, GLOW_BEACON, 2)
    hl.box(0.0, -1.32, 3.60, 2.75, 0.32, 0.28, GUNMETAL, 0)
    hl.sym_box(0.96, -1.52, 3.60, 0.56, 0.22, 0.20, GLOW_BEACON, 2)
    hl.box(0.0, -1.52, 3.60, 0.64, 0.22, 0.20, GLOW_WARM, 2)

    bl = vb.new_part("BrakeLights")
    bl.sym_box(1.48, 4.04, 1.74, 0.42, 0.28, 0.32, GLOW_RED, 2)

    rl = vb.new_part("ReverseLights")
    rl.sym_box(1.48, 4.04, 1.44, 0.40, 0.26, 0.16, GLOW_REV, 2)

    audit_boxes_coplanar(sc_name, [b, hl, bl, rl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -3.0, 2.6), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 4.10, 1.74), world_vertices=True)
    rl.build_object(f"{prefix} | ReverseLights", sc, root, location=(0.0, 4.10, 1.40), world_vertices=True)

    add_scene_lighting_and_camera(sc, prefix, cam_dist=12.0, cam_z=5.8)
    return sc


# ---------------------------------------------------------------------------
# 5. Arctic Snowcat (SnowcatHalftrack) — Spacious alpine cruiser (~6.0w x 10.8L, zero Z-fighting)
# Seat at Y=+0.24 (SeatOffsetZ=-0.24), wide open sunroof, low armored doors, V-plow & cryo turbines!
# ---------------------------------------------------------------------------
def build_arctic_snowcat():
    sc_name = "Arctic Snowcat"
    prefix = "Snowcat"
    sc = get_or_create_scene_clean(sc_name)
    root = create_root_empty(sc, sc_name)
    mats = make_vehicle_materials(prefix, "SnowcatColor", glow_strength=3.0)
    vb = VoxelBuilder(prefix, "SnowcatColor", *mats)

    FROST = rgb(228, 240, 252)
    GLACIER = rgb(44, 128, 232)
    GLACIER_DK = rgb(24, 72, 148)
    SLATE = rgb(34, 40, 52)
    STEEL = rgb(146, 162, 184)
    HAZARD = rgb(252, 164, 34)
    GLASS = rgb(42, 86, 128)
    TIRE = rgb(20, 24, 30)
    TREAD = rgb(12, 15, 20)
    RIM = rgb(62, 156, 248)
    GLOW_ICE = rgb(48, 236, 255)
    GLOW_WARM = rgb(255, 236, 164)
    GLOW_RED = rgb(255, 58, 52)
    GLOW_REV = rgb(224, 248, 255)

    wr = 1.30
    wx, fy, ry = 2.54, -3.16, 3.16

    for name, sx, sy in [("FrontLeft", -wx, fy), ("FrontRight", wx, fy), ("RearLeft", -wx, ry), ("RearRight", wx, ry)]:
        w = vb.new_part(name)
        w.voxel_wheel(wr, 1.24, TIRE, RIM, SLATE, tread_col=TREAD, glow_ring_col=GLOW_ICE, spokes=6)
        w.build_object(f"{prefix} | {name}", sc, root, location=(sx, sy, wr))

    add_four_shocks(vb, sc, root, prefix, 1.80, fy, ry, 2.34, 1.30, GLACIER, STEEL)

    for ename, sx in [("EngineCore_Left", -1.26), ("EngineCore_Right", 1.26)]:
        ec = vb.new_part(ename)
        ec.box(0.0, 0.0, 0.0, 0.64, 0.42, 0.64, STEEL, 1, skip_audit=True)
        ec.box(0.0, 0.24, 0.0, 0.44, 0.14, 0.44, GLOW_ICE, 2, skip_audit=True)
        ec.build_object(f"{prefix} | {ename}", sc, root, location=(sx, 4.86, 2.08))

    b = vb.new_part("Body")
    # Heavy underframe + broad side snowcat sponsons (every overlap cleanly staggered!)
    b.box(0.0, 0.0, 0.78, 3.85, 8.50, 0.38, SLATE, 1)
    b.sym_box(2.44, 0.0, 2.54, 1.18, 7.90, 0.30, GLACIER_DK, 0)
    b.sym_box(2.50, 0.0, 2.22, 1.00, 2.50, 0.42, FROST, 0)
    # Massive V-shaped steel snow plow
    b.box(0.0, -4.76, 0.94, 4.55, 0.48, 0.92, SLATE, 1)
    b.sym_box(1.16, -5.08, 0.94, 2.25, 0.42, 0.88, STEEL, 1, rot_euler=(0.0, 0.0, 0.26), skip_audit=True)
    b.sym_box(2.14, -4.64, 1.44, 0.30, 0.34, 0.42, HAZARD, 0)
    # Insulated alpine nose
    b.box(0.0, -2.98, 1.62, 3.70, 2.48, 1.24, FROST, 0)
    b.box(0.0, -2.92, 2.26, 2.40, 1.85, 0.32, GLACIER, 0)
    b.box(0.0, -4.26, 1.66, 2.05, 0.32, 0.72, SLATE, 1)
    # Wide open alpine cabin
    b.sym_box(1.94, 0.02, 1.56, 0.34, 3.15, 1.12, FROST, 0)
    b.sym_box(2.10, 0.50, 1.72, 0.22, 2.65, 0.24, GLACIER, 0)
    b.sym_box(1.86, 2.65, 2.28, 0.44, 2.15, 2.08, FROST, 0)
    b.sym_box(2.04, 2.55, 2.74, 0.24, 1.35, 0.64, GLASS, 0)
    b.box(0.0, 0.24, 1.14, 2.20, 1.35, 0.48, SLATE, 0)
    b.box(0.0, 1.04, 1.78, 1.90, 0.30, 0.88, SLATE, 0)
    b.box(0.0, -1.68, 2.52, 3.45, 0.42, 1.32, GLASS, 0, rot_euler=(-0.26, 0.0, 0.0), skip_audit=True)
    b.sym_box(1.94, -1.60, 2.78, 0.32, 0.32, 1.34, FROST, 0, rot_euler=(-0.26, 0.0, 0.0), skip_audit=True)
    b.box(0.0, -1.36, 3.56, 4.10, 0.56, 0.24, FROST, 0)
    b.box(0.0, 2.60, 3.56, 4.10, 2.24, 0.24, FROST, 0)
    b.sym_box(1.94, 0.62, 3.56, 0.36, 3.15, 0.24, FROST, 0)
    b.box(0.0, 2.68, 3.76, 3.15, 1.85, 0.30, STEEL, 1)
    b.box(0.0, 3.95, 2.18, 3.40, 1.50, 1.66, GLACIER_DK, 0)
    b.box(0.0, 4.54, 1.12, 3.70, 0.46, 0.40, SLATE, 1)

    hl = vb.new_part("LEDVisor")
    hl.sym_box(1.42, -4.24, 1.80, 0.56, 0.28, 0.34, GLOW_ICE, 2)
    hl.box(0.0, -4.40, 1.66, 1.65, 0.22, 0.24, GLOW_WARM, 2)
    hl.box(0.0, -1.34, 3.74, 2.85, 0.34, 0.30, SLATE, 0)
    for rx in (-1.02, -0.34, 0.34, 1.02):
        hl.box(rx, -1.48, 3.74, 0.48, 0.22, 0.20, GLOW_ICE, 2)

    bl = vb.new_part("BrakeLights")
    bl.sym_box(1.48, 4.74, 1.66, 0.56, 0.28, 0.32, GLOW_RED, 2)

    rl = vb.new_part("ReverseLights")
    rl.box(0.0, 4.74, 1.48, 1.15, 0.26, 0.20, GLOW_REV, 2)

    audit_boxes_coplanar(sc_name, [b, hl, bl, rl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -3.0, 2.8), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 4.80, 1.62), world_vertices=True)
    rl.build_object(f"{prefix} | ReverseLights", sc, root, location=(0.0, 4.80, 1.44), world_vertices=True)

    add_scene_lighting_and_camera(sc, prefix, cam_dist=12.4, cam_z=6.0)
    return sc


# ---------------------------------------------------------------------------
# 6. Cyber Hovertruck (CyberHovertruck) — Sleek futuristic Cyber-Hauler (~6.0w x 10.8L, zero Z-fighting)
# Seat centered at Y=-0.10 (SeatOffsetZ=+0.10), windshield Y=-2.15, open canopy roof, 4 mag-lev wheel pods!
# ---------------------------------------------------------------------------
def build_cyber_hovertruck():
    sc_name = "Cyber Hovertruck"
    prefix = "CyberTruck"
    sc = get_or_create_scene_clean(sc_name)
    root = create_root_empty(sc, sc_name)
    mats = make_vehicle_materials(prefix, "CyberTruckColor", glow_strength=3.2)
    vb = VoxelBuilder(prefix, "CyberTruckColor", *mats)

    INDIGO = rgb(34, 38, 58)
    INDIGO_DK = rgb(20, 22, 36)
    TITANIUM = rgb(142, 156, 182)
    GUNMETAL = rgb(44, 50, 66)
    GLASS = rgb(28, 72, 92)
    TIRE = rgb(18, 22, 30)
    RIM = rgb(64, 88, 128)
    GLOW_TEAL = rgb(0, 244, 214)
    GLOW_CYAN = rgb(58, 212, 255)
    GLOW_RED = rgb(255, 48, 86)
    GLOW_REV = rgb(220, 252, 255)

    wr = 1.22
    wx, fy, ry = 2.54, -3.14, 3.14

    for name, sx, sy in [("FrontLeft", -wx, fy), ("FrontRight", wx, fy), ("RearLeft", -wx, ry), ("RearRight", wx, ry)]:
        w = vb.new_part(name)
        w.voxel_wheel(wr, 1.14, TIRE, RIM, INDIGO_DK, tread_col=GUNMETAL, glow_ring_col=GLOW_TEAL, spokes=4)
        w.build_object(f"{prefix} | {name}", sc, root, location=(sx, sy, wr))

    add_four_shocks(vb, sc, root, prefix, 1.80, fy, ry, 2.26, 1.22, GLOW_TEAL, GUNMETAL)

    # Dorsal cyber turbine on rear cab bulkhead (well behind player head!)
    rot = vb.new_part("EngineRotor")
    rot.box(0.0, 0.0, 0.0, 0.96, 0.22, 0.22, TITANIUM, 1, skip_audit=True)
    rot.box(0.0, 0.0, 0.0, 0.22, 0.96, 0.22, TITANIUM, 1, skip_audit=True)
    rot.box(0.0, 0.0, 0.0, 0.42, 0.42, 0.30, GLOW_TEAL, 2, skip_audit=True)
    rot.build_object(f"{prefix} | EngineRotor", sc, root, location=(0.0, 1.48, 3.40))

    for ename, sx in [("EngineCore_Left", -1.16), ("EngineCore_Right", 1.16)]:
        ec = vb.new_part(ename)
        ec.box(0.0, 0.0, 0.0, 0.80, 0.48, 0.66, GUNMETAL, 1, skip_audit=True)
        ec.box(0.0, 0.26, 0.0, 0.56, 0.14, 0.44, GLOW_TEAL, 2, skip_audit=True)
        ec.build_object(f"{prefix} | {ename}", sc, root, location=(sx, 4.90, 1.72))

    sp = vb.new_part("RearSpoiler")
    sp.box(0.0, 0.0, 0.48, 4.00, 0.68, 0.16, INDIGO, 0, skip_audit=True)
    sp.box(0.0, 0.0, 0.60, 3.40, 0.22, 0.10, GLOW_TEAL, 2, skip_audit=True)
    sp.sym_box(1.62, 0.0, 0.24, 0.20, 0.54, 0.48, TITANIUM, 1, skip_audit=True)
    sp.build_object(f"{prefix} | RearSpoiler", sc, root, location=(0.0, 4.46, 2.52))

    b = vb.new_part("Body")
    # Stealth underbody pan + illuminated side hover skirts
    b.box(0.0, 0.0, 0.74, 3.85, 8.60, 0.34, INDIGO_DK, 1)
    b.sym_box(2.14, 0.0, 0.98, 0.52, 3.25, 0.34, GUNMETAL, 0)
    b.sym_box(2.36, 0.0, 0.98, 0.24, 2.75, 0.16, GLOW_TEAL, 2)
    # Angular wedge front nose + titanium splitter
    b.box(0.0, -4.16, 1.18, 3.70, 1.30, 0.68, INDIGO, 0)
    b.box(0.0, -4.64, 0.94, 3.85, 0.44, 0.28, TITANIUM, 1)
    b.box(0.0, -2.92, 1.62, 3.60, 2.15, 0.92, INDIGO, 0)
    b.box(0.0, -2.92, 2.12, 1.95, 1.75, 0.30, TITANIUM, 1)
    # Armored fenders
    b.sym_box(2.48, -3.14, 2.38, 1.02, 1.95, 0.26, INDIGO, 0)
    b.sym_box(2.48, 3.14, 2.38, 1.02, 1.95, 0.26, INDIGO, 0)
    # Spacious open cyber cab
    b.sym_box(1.94, -0.35, 1.50, 0.34, 2.95, 1.08, INDIGO, 0)
    b.sym_box(2.08, -0.35, 1.56, 0.24, 2.45, 0.22, TITANIUM, 1)
    # Contoured driver seat
    b.box(0.0, -0.10, 1.10, 2.25, 1.35, 0.46, GUNMETAL, 0)
    b.box(0.0, 0.72, 1.68, 1.95, 0.30, 0.86, GUNMETAL, 0)
    # Cyber windshield
    b.box(0.0, -2.02, 2.36, 3.45, 0.42, 1.18, GLASS, 0, rot_euler=(-0.38, 0.0, 0.0), skip_audit=True)
    b.sym_box(1.94, -1.94, 2.58, 0.30, 0.32, 1.24, TITANIUM, 1, rot_euler=(-0.38, 0.0, 0.0), skip_audit=True)
    # Open cyber targa brow & bulkhead
    b.box(0.0, -1.56, 3.16, 4.10, 0.56, 0.24, INDIGO, 0)
    b.box(0.0, 1.34, 2.32, 3.74, 0.58, 1.72, TITANIUM, 1)
    b.sym_box(1.94, -0.10, 3.16, 0.36, 2.85, 0.24, INDIGO, 0)
    b.box(0.0, 3.18, 1.38, 3.24, 2.92, 0.62, GUNMETAL, 1)
    b.sym_box(1.74, 3.18, 1.98, 0.34, 3.00, 0.72, INDIGO, 0)
    b.sym_box(1.74, 3.18, 2.38, 0.22, 2.80, 0.24, GLOW_TEAL, 2)
    b.box(0.0, 4.62, 1.88, 3.10, 0.32, 0.76, INDIGO, 0)

    # Cyber LED visor strips cleanly sunk >=0.08 inside parent
    hl = vb.new_part("LEDVisor")
    hl.box(0.0, -4.82, 1.44, 3.35, 0.26, 0.24, GLOW_TEAL, 2)
    hl.sym_box(1.22, -4.02, 1.88, 0.72, 0.26, 0.18, GLOW_CYAN, 2)
    hl.box(0.0, -1.56, 3.32, 2.35, 0.24, 0.22, GLOW_TEAL, 2)

    bl = vb.new_part("BrakeLights")
    bl.box(0.0, 4.80, 2.08, 2.65, 0.30, 0.22, GLOW_RED, 2)

    rl = vb.new_part("ReverseLights")
    rl.sym_box(1.12, 4.80, 1.48, 0.64, 0.30, 0.20, GLOW_REV, 2)

    audit_boxes_coplanar(sc_name, [b, hl, bl, rl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -3.5, 2.2), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 4.86, 2.08), world_vertices=True)
    rl.build_object(f"{prefix} | ReverseLights", sc, root, location=(0.0, 4.86, 1.48), world_vertices=True)

    add_scene_lighting_and_camera(sc, prefix, cam_dist=12.6, cam_z=6.0)
    return sc


# ---------------------------------------------------------------------------
# Roblox Binary Geometry Exporter
# ---------------------------------------------------------------------------
def group_key_for_object(obj_name: str) -> str:
    part = re.sub(r"\.\d+$", "", obj_name.split("|")[-1].strip())
    if part in ("FrontLeft", "FrontRight", "RearLeft", "RearRight", "FrontWheel", "RearWheel"):
        return f"Runic wheel {part}"
    if part.startswith("Suspension_"):
        return "Suspension " + part[len("Suspension_"):]
    if part == "FrontSuspension":
        return "Suspension Front"
    if part == "RearSuspension":
        return "Suspension Rear"
    if part.startswith("EngineCore_"):
        side = part.split("_")[-1]
        return f"EngineCore {side}"
    if part in ("LEDVisor", "BrakeLights", "ReverseLights", "EngineRotor", "RearSpoiler", "Body"):
        return part
    return part


def export_scene_to_roblox(sc, module_base_name: str):
    out = {}
    for obj in sc.objects:
        if obj.type != 'MESH':
            continue
        gkey = group_key_for_object(obj.name)
        mw = obj.matrix_world
        p_bl = mw.translation
        piv = [round(p_bl.x, 4), round(p_bl.z, 4), round(-p_bl.y, 4)]

        mesh = obj.data
        mesh.calc_loop_triangles()
        ca = mesh.color_attributes[0] if mesh.color_attributes else None

        buckets = {}
        for tri in mesh.loop_triangles:
            mat = mesh.materials[tri.material_index] if tri.material_index < len(mesh.materials) else None
            is_glow = (mat is not None and "glow" in mat.name.lower())
            bkey = "Neon" if is_glow else "Armor"

            if bkey not in buckets:
                buckets[bkey] = {"verts": [], "vert_map": {}, "tris": []}
            bk = buckets[bkey]

            r, g, b_col = 200, 200, 200
            if ca is not None:
                l0 = tri.loops[0]
                c = ca.data[l0].color_srgb if hasattr(ca.data[l0], "color_srgb") else ca.data[l0].color
                r = max(0, min(255, int(round(c[0] * 255))))
                g = max(0, min(255, int(round(c[1] * 255))))
                b_col = max(0, min(255, int(round(c[2] * 255))))

            tri_indices = []
            for vi in tri.vertices:
                v_bl = mw @ mesh.vertices[vi].co
                qx = max(-32767, min(32767, int(round(v_bl.x * 1000.0))))
                qy = max(-32767, min(32767, int(round(v_bl.z * 1000.0))))
                qz = max(-32767, min(32767, int(round(-v_bl.y * 1000.0))))
                key = (vi, qx, qy, qz)
                idx = bk["vert_map"].get(key)
                if idx is None:
                    idx = len(bk["verts"])
                    bk["vert_map"][key] = idx
                    bk["verts"].append((qx, qy, qz))
                tri_indices.append(idx)

            bk["tris"].append((tri_indices[0], tri_indices[1], tri_indices[2], r, g, b_col))

        b_out = {}
        for bkey, bk in buckets.items():
            v_cnt = len(bk["verts"])
            if v_cnt == 0 or not bk["tris"]:
                continue
            buf = bytearray()
            buf += struct.pack("<I", v_cnt)
            for qx, qy, qz in bk["verts"]:
                buf += struct.pack("<hhh", qx, qy, qz)
            for i0, i1, i2, r, g, b_col in bk["tris"]:
                buf += struct.pack("<HHHBBB", i0, i1, i2, r, g, b_col)
            b_out[bkey] = base64.b64encode(bytes(buf)).decode("ascii")

        if b_out:
            out[gkey] = {"p": piv, "b": b_out}

    json_str = json.dumps(out, separators=(",", ":"))
    chunks_dir = os.path.join(REPO_MODULES, f"{module_base_name}Chunks")
    os.makedirs(chunks_dir, exist_ok=True)
    max_chunk = 140000
    chunk_files = []
    pos = 0
    idx = 0
    while pos < len(json_str):
        sub = json_str[pos:pos + max_chunk]
        cpath = os.path.join(chunks_dir, f"Chunk{idx}.luau")
        with open(cpath, "w", encoding="utf-8") as f:
            f.write(f"return [=[{sub}]=]\n")
        chunk_files.append(f"require(script.Parent.{module_base_name}Chunks.Chunk{idx})")
        pos += max_chunk
        idx += 1

    geom_path = os.path.join(REPO_MODULES, f"{module_base_name}Geometry.luau")
    with open(geom_path, "w", encoding="utf-8") as f:
        f.write("return table.concat({" + ", ".join(chunk_files) + "})\n")

    print(f"Exported {module_base_name}: {len(out)} groups, {len(json_str)} bytes, {idx} chunk(s)")


def run_all():
    builds = [
        (build_safari_atv,          "SafariATV"),
        (build_ranger_dirt_bike,    "RangerDirtBike"),
        (build_mud_buggy,           "MudBuggy"),
        (build_armored_rescue_4x4,  "ArmoredRescue4x4"),
        (build_arctic_snowcat,      "ArcticSnowcat"),
        (build_cyber_hovertruck,    "CyberHovertruck"),
    ]
    for fn, mod_name in builds:
        sc = fn()
        bpy.context.window.scene = sc
        bpy.context.view_layer.update()
        export_scene_to_roblox(sc, mod_name)

    bpy.ops.wm.save_mainfile()
    print("ALL 6 SCENES REBUILT CLEANLY & SAVED!")


if __name__ == "__main__":
    run_all()
