"""
build_primordial_dragon_crawler.py
Builds the Tier 14 Primordial Armored Dragon Crawler ("Primordial Dragon Crawler")
faithful to the 6-view concept sheet:
  - Sculpted ivory/bone dragon head prow with glowing violet eyes, fierce snout/fangs & continuous swept gold horns
  - Smooth stadium-oval dark purple tank tread belts + outer cleats wrapping cleanly around 5 golden-geared violet wheels per side
  - Forward armored ivory fenders + golden claws & glowing violet plasma side/fender slits
  - Spacious open-top dragon throne cockpit (>=3.6 studs interior width, ample legroom, zero clipping)
  - Rear sacral altar holding split curved Golden Halo ('Golden astrolabe') & floating faceted violet diamond ('Apex')
"""

import sys
import os
import math
import bpy
from mathutils import Vector, Euler

sys.path.insert(0, os.path.dirname(__file__))
import build_6_vehicles as b6


def add_octa_diamond(vm, cx, cy, cz, rx, ry, rz, color, mat_idx=2):
    top = vm.bm.verts.new((cx, cy, cz + rz))
    bot = vm.bm.verts.new((cx, cy, cz - rz))
    ring = [
        vm.bm.verts.new((cx,      cy - ry, cz)),
        vm.bm.verts.new((cx + rx, cy,      cz)),
        vm.bm.verts.new((cx,      cy + ry, cz)),
        vm.bm.verts.new((cx - rx, cy,      cz)),
    ]
    for i in range(4):
        ni = (i + 1) % 4
        ft = vm.bm.faces.new((ring[i], ring[ni], top))
        ft.material_index = mat_idx
        vm.face_colors.append(color)
        vm.face_mats.append(mat_idx)
        fb = vm.bm.faces.new((ring[ni], ring[i], bot))
        fb.material_index = mat_idx
        vm.face_colors.append(color)
        vm.face_mats.append(mat_idx)


def add_curved_arc_extrusion(vm, cx, cy, cz, r_in, r_out, depth_y, deg_start, deg_end, steps, color, mat_idx=1):
    """Builds a continuous smooth-segmented C-crescent arc in the XZ plane around (cx, cy, cz)."""
    hy = depth_y * 0.5
    rings = []
    for s in range(steps + 1):
        t = s / steps
        ang = math.radians(deg_start + (deg_end - deg_start) * t)
        sx, sz = math.sin(ang), math.cos(ang)
        v_in_f  = vm.bm.verts.new((cx + sx * r_in,  cy - hy, cz + sz * r_in))
        v_out_f = vm.bm.verts.new((cx + sx * r_out, cy - hy, cz + sz * r_out))
        v_out_b = vm.bm.verts.new((cx + sx * r_out, cy + hy, cz + sz * r_out))
        v_in_b  = vm.bm.verts.new((cx + sx * r_in,  cy + hy, cz + sz * r_in))
        rings.append((v_in_f, v_out_f, v_out_b, v_in_b))

    for s in range(steps):
        a0, a1, a2, a3 = rings[s]
        b0, b1, b2, b3 = rings[s + 1]
        quads = [
            (a0, a1, b1, b0),  # front (-Y)
            (a2, a3, b3, b2),  # back (+Y)
            (a1, a2, b2, b1),  # outer arc
            (a3, a0, b0, b3),  # inner arc
        ]
        for q in quads:
            f = vm.bm.faces.new(q)
            f.material_index = mat_idx
            vm.face_colors.append(color)
            vm.face_mats.append(mat_idx)
    # end caps
    for cap in ((rings[0][3], rings[0][2], rings[0][1], rings[0][0]),
                (rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3])):
        f = vm.bm.faces.new(cap)
        f.material_index = mat_idx
        vm.face_colors.append(color)
        vm.face_mats.append(mat_idx)


def add_stadium_track_belt(vm, cx, y_front, y_rear, z_center, r_in, r_out, width_x, tread_col, lug_col):
    """Builds a true stadium-oval closed tank tread loop wrapping cleanly around y_front..y_rear."""
    hx = width_x * 0.5
    # Perimeter points along YZ loop (counterclockwise in YZ viewed from +X):
    # Front semicircle: y_front, angles pi/2 .. 3*pi/2 (top -> front -> bottom)
    # Rear semicircle: y_rear, angles -pi/2 .. +pi/2 (bottom -> rear -> top)
    pts_in, pts_out = [], []
    arc_steps = 8
    # Front arc: top (pi/2) -> nose (pi) -> bottom (3*pi/2)
    for i in range(arc_steps + 1):
        ang = math.pi * 0.5 + (math.pi * i) / arc_steps
        ca, sa = math.cos(ang), math.sin(ang)
        pts_in.append((y_front + ca * r_in, z_center + sa * r_in, ang))
        pts_out.append((y_front + ca * r_out, z_center + sa * r_out, ang))
    # Rear arc: bottom (-pi/2) -> tail (0) -> top (+pi/2)
    for i in range(arc_steps + 1):
        ang = -math.pi * 0.5 + (math.pi * i) / arc_steps
        ca, sa = math.cos(ang), math.sin(ang)
        pts_in.append((y_rear + ca * r_in, z_center + sa * r_in, ang))
        pts_out.append((y_rear + ca * r_out, z_center + sa * r_out, ang))

    n = len(pts_in)
    rings = []
    for i in range(n):
        yi, zi, _ = pts_in[i]
        yo, zo, _ = pts_out[i]
        rings.append((
            vm.bm.verts.new((cx - hx, yi, zi)),
            vm.bm.verts.new((cx - hx, yo, zo)),
            vm.bm.verts.new((cx + hx, yo, zo)),
            vm.bm.verts.new((cx + hx, yi, zi)),
        ))

    for i in range(n):
        ni = (i + 1) % n
        a0, a1, a2, a3 = rings[i]
        b0, b1, b2, b3 = rings[ni]
        for q in ((a1, a2, b2, b1), (a3, a0, b0, b3), (a0, a1, b1, b0), (a2, a3, b3, b2)):
            f = vm.bm.faces.new(q)
            f.material_index = 0
            vm.face_colors.append(tread_col)
            vm.face_mats.append(0)

    # Outer tread cleats spaced crisply along top/bottom straights & curved ramps!
    for y_lug in (-2.45, -1.75, -1.05, -0.35, 0.35, 1.05, 1.75, 2.45):
        vm.box(cx, y_lug, z_center - r_out - 0.04, width_x * 1.04, 0.42, 0.12, lug_col, 0, skip_audit=True)
        vm.box(cx, y_lug, z_center + r_out + 0.04, width_x * 1.04, 0.42, 0.12, lug_col, 0, skip_audit=True)
    for ang_deg in (120, 155, 180, 205, 240):
        ang = math.radians(ang_deg)
        r_mid = r_out + 0.04
        vm.box(cx, y_front + math.cos(ang) * r_mid, z_center + math.sin(ang) * r_mid,
               width_x * 1.04, 0.38, 0.12, lug_col, 0, rot_euler=(ang - math.pi * 0.5, 0, 0), skip_audit=True)
    for ang_deg in (-60, -25, 0, 25, 60):
        ang = math.radians(ang_deg)
        r_mid = r_out + 0.04
        vm.box(cx, y_rear + math.cos(ang) * r_mid, z_center + math.sin(ang) * r_mid,
               width_x * 1.04, 0.38, 0.12, lug_col, 0, rot_euler=(ang - math.pi * 0.5, 0, 0), skip_audit=True)


def add_gear_bogie_wheel(vm, cx, cy, cz, r_outer, width, gold_col, dark_col, glow_col, teeth=10):
    vm.cyl_x(cx, cy, cz, r_outer * 0.78, width * 0.68, 12, dark_col, 1)
    vm.cyl_x(cx, cy, cz, r_outer * 0.50, width * 0.88, 10, glow_col, 2)
    vm.box(cx, cy, cz, width * 1.00, r_outer * 0.28, r_outer * 0.28, gold_col, 1, skip_audit=True)
    for i in range(teeth):
        ang = (2.0 * math.pi * i) / teeth
        ty = cy + math.cos(ang) * (r_outer * 0.80)
        tz = cz + math.sin(ang) * (r_outer * 0.80)
        vm.box(cx, ty, tz, width * 0.84, r_outer * 0.22, r_outer * 0.24, gold_col, 1,
               rot_euler=(ang - math.pi * 0.5, 0.0, 0.0), skip_audit=True)


def build_primordial_dragon_crawler():
    sc_name = "Primordial Dragon Crawler"
    prefix = "PrimCrawler"
    sc = b6.get_or_create_scene_clean(sc_name)
    root = b6.create_root_empty(sc, sc_name)
    mats = b6.make_vehicle_materials(prefix, "PrimCrawlerColor", glow_strength=3.4)
    vb = b6.VoxelBuilder(prefix, "PrimCrawlerColor", *mats)

    IVORY = b6.rgb(236, 230, 220)
    IVORY_SH = b6.rgb(206, 198, 190)
    GOLD = b6.rgb(238, 178, 52)
    GOLD_DK = b6.rgb(188, 126, 26)
    PURPLE = b6.rgb(58, 34, 86)
    PURPLE_DK = b6.rgb(34, 18, 54)
    TREAD_LINK = b6.rgb(44, 24, 68)
    VIOLET = b6.rgb(176, 72, 255)
    MAGENTA = b6.rgb(228, 128, 255)
    FANG = b6.rgb(248, 244, 236)

    # Track centerline |X|=2.52, cleats touch exact Z=0.00 (z_center=1.16 - r_out 1.06 - cleat 0.10 = 0.00!)
    wx = 2.52
    fy, ry = -2.84, 2.84
    sprocket_z = 1.16

    for name, sx, sy in [
        ("FrontLeft",  -wx, fy),
        ("FrontRight",  wx, fy),
        ("RearLeft",   -wx, ry),
        ("RearRight",   wx, ry),
    ]:
        w = vb.new_part(name)
        # Teeth tip reaches 0.96*1.16 ~ 1.12 -> minY aligns strictly with bottom tread shoes at Z=0.00!
        add_gear_bogie_wheel(w, 0.0, 0.0, 0.0, sprocket_z * 0.98, 1.12, GOLD, PURPLE_DK, VIOLET, teeth=10)
        w.build_object(f"{prefix} | {name}", sc, root, location=(sx, sy, sprocket_z))

    b6.add_four_shocks(vb, sc, root, prefix, 1.74, fy, ry, 2.24, 1.16, VIOLET, GOLD)

    # Rear Sacred Split Golden Halo Ring -> 'Golden astrolabe' (smooth curved left/right C-arcs + inner glow trim!)
    halo = vb.new_part("Golden astrolabe")
    halo_r_in, halo_r_out = 1.24, 1.62
    add_curved_arc_extrusion(halo, 0.0, 0.0, 0.0, halo_r_in, halo_r_out, 0.40, -155, -18, 7, GOLD, mat_idx=1)
    add_curved_arc_extrusion(halo, 0.0, 0.0, 0.0, halo_r_in, halo_r_out, 0.40,   18, 155, 7, GOLD, mat_idx=1)
    add_curved_arc_extrusion(halo, 0.0, 0.0, 0.0, halo_r_in - 0.10, halo_r_in + 0.04, 0.24, -148, -24, 6, VIOLET, mat_idx=2)
    add_curved_arc_extrusion(halo, 0.0, 0.0, 0.0, halo_r_in - 0.10, halo_r_in + 0.04, 0.24,   24, 148, 6, VIOLET, mat_idx=2)
    # 4 outer gold crest lugs
    for deg in (-92, 92, -32, 32):
        ang = math.radians(deg)
        halo.box(math.sin(ang) * 1.72, 0.0, math.cos(ang) * 1.72, 0.30, 0.44, 0.28, GOLD_DK, 1,
                 rot_euler=(0.0, ang, 0.0), skip_audit=True)
    halo.build_object(f"{prefix} | Golden astrolabe", sc, root, location=(0.0, 3.35, 4.92))

    # Floating Faceted Astral Purple Diamond Crystal -> 'Apex' (centered right inside Golden Halo!)
    apex = vb.new_part("Apex")
    add_octa_diamond(apex, 0.0, 0.0, 0.0, 0.64, 0.58, 1.06, VIOLET, mat_idx=2)
    add_octa_diamond(apex, 0.0, 0.0, 0.0, 0.40, 0.66, 0.56, MAGENTA, mat_idx=2)
    apex.build_object(f"{prefix} | Apex", sc, root, location=(0.0, 3.35, 4.92))

    # Subtle compact underbelly arcane octagon ring -> 'GroundSigil' (tucked neatly beneath hull!)
    sig = vb.new_part("GroundSigil")
    for k in range(8):
        ang = (2.0 * math.pi * k) / 8
        sig.box(math.cos(ang) * 1.65, math.sin(ang) * 2.25, 0.05, 0.16, 1.25, 0.05, VIOLET, 2,
                rot_euler=(0, 0, ang), skip_audit=True)
    sig.build_object(f"{prefix} | GroundSigil", sc, root, location=(0.0, 0.0, 0.0))

    b = vb.new_part("Body")

    # 1. Underside Armored Purple Belly + Gold Straps + Central Energy Core
    b.box(0.0, 0.15, 0.72, 3.70, 8.40, 0.56, PURPLE_DK, 0)
    b.sym_box(1.54, -0.80, 0.42, 0.46, 0.90, 0.22, GOLD_DK, 1)
    b.sym_box(1.54,  1.80, 0.42, 0.46, 0.90, 0.22, GOLD_DK, 1)
    b.box(0.0, 0.25, 0.40, 0.44, 1.65, 0.18, VIOLET, 2)

    # 2. Smooth Stadium Tank Track Belts + 3 Middle Bogie Wheels per side (total 5 glowing wheels per side!)
    for side in (-1, 1):
        tx = side * wx
        # Recessed dark inner track bay wall
        b.box(tx - side * 0.34, 0.0, 1.16, 0.46, 6.90, 1.72, PURPLE_DK, 0)
        # Continuous closed stadium track loop wrapping cleanly around -2.84..+2.84, cleats at Z=0.00!
        add_stadium_track_belt(b, tx, fy, ry, 1.16, 0.88, 1.06, 1.24, PURPLE, TREAD_LINK)
        for by in (-1.42, 0.0, 1.42):
            add_gear_bogie_wheel(b, tx, by, 1.10, 0.68, 1.08, GOLD, PURPLE_DK, VIOLET, teeth=8)

    # 3. Cohesive Sculpted Dragon Head Prow (solidly connected continuous horns & piercing eyes!)
    b.box(0.0, -3.55, 2.02, 2.55, 1.65, 0.72, IVORY, 0)
    # Lower jaw & chin horn
    b.box(0.0, -4.45, 0.94, 1.48, 2.15, 0.44, IVORY_SH, 0)
    b.box(0.0, -5.50, 0.88, 0.92, 0.90, 0.38, IVORY, 0)
    b.box(0.0, -5.92, 0.78, 0.40, 0.48, 0.34, GOLD, 1, rot_euler=(0.35, 0, 0), skip_audit=True)
    b.box(0.0, -4.65, 1.24, 0.88, 1.35, 0.28, VIOLET, 2)
    b.sym_box(0.38, -5.32, 1.18, 0.18, 0.18, 0.30, FANG, 0)
    b.sym_box(0.58, -4.75, 1.24, 0.18, 0.18, 0.28, FANG, 0)
    # Upper snout, jaw cheeks & fangs
    b.box(0.0, -4.65, 1.84, 1.72, 2.35, 0.62, IVORY, 0)
    b.box(0.0, -5.68, 1.66, 1.02, 0.98, 0.48, IVORY, 0)
    b.box(0.0, -6.04, 1.54, 0.50, 0.52, 0.36, IVORY, 0)
    b.box(0.0, -5.32, 2.06, 0.40, 0.98, 0.28, GOLD, 1, rot_euler=(-0.30, 0, 0), skip_audit=True)
    b.box(0.0, -4.55, 2.22, 0.46, 0.92, 0.26, GOLD, 1)
    b.sym_box(0.42, -5.70, 1.38, 0.18, 0.18, 0.30, FANG, 0)
    b.sym_box(0.64, -5.05, 1.44, 0.18, 0.20, 0.32, FANG, 0)
    # Sculpted brows, cheekbones & continuous seamless swept-back golden dragon horns
    b.sym_box(0.84, -4.52, 2.16, 0.72, 1.25, 0.32, IVORY, 0, rot_euler=(-0.16, 0.18, -0.18), skip_audit=True)
    b.sym_box(0.96, -4.18, 1.72, 0.48, 1.05, 0.44, PURPLE_DK, 0)
    # Continuous overlapping 3-stage horn blades (base deeply anchored inside skull!)
    b.sym_box(0.76, -4.02, 2.26, 0.36, 1.18, 0.36, GOLD, 1, rot_euler=(-0.44, 0.16, 0.10), skip_audit=True)
    b.sym_box(0.92, -3.32, 2.58, 0.32, 1.24, 0.32, GOLD, 1, rot_euler=(-0.42, 0.20, 0.12), skip_audit=True)
    b.sym_box(1.08, -2.58, 2.92, 0.24, 1.10, 0.24, GOLD_DK, 1, rot_euler=(-0.36, 0.24, 0.14), skip_audit=True)
    # Lower cheek side-horn
    b.sym_box(1.16, -3.68, 2.12, 0.28, 1.05, 0.26, GOLD_DK, 1, rot_euler=(-0.28, 0.28, 0.20), skip_audit=True)

    # 4. Wide Armored Track Fenders + Forward Gold Claws + Glowing Side Armor Channels
    b.sym_box(2.44, -2.55, 2.34, 1.38, 2.65, 0.40, IVORY, 0)
    b.sym_box(2.44,  2.55, 2.34, 1.38, 2.65, 0.40, IVORY, 0)
    b.sym_box(2.48, -3.48, 2.46, 0.54, 1.24, 0.36, GOLD, 1, rot_euler=(0.30, 0, 0), skip_audit=True)
    b.sym_box(3.02, -2.88, 2.26, 0.24, 0.95, 0.32, GOLD_DK, 1, rot_euler=(0.24, 0, 0), skip_audit=True)
    # Side cockpit armor pushed outward |X|=2.02
    b.sym_box(2.02, 0.05, 1.76, 0.44, 4.30, 0.98, IVORY, 0)
    b.sym_box(2.22, 0.05, 1.66, 0.26, 3.55, 0.30, PURPLE_DK, 0)
    b.sym_box(2.30, 0.05, 1.66, 0.22, 2.35, 0.16, VIOLET, 2)
    b.sym_box(2.02, 0.05, 2.36, 0.36, 3.35, 0.26, GOLD, 1)
    # Rear wing-crest tail fins & gold horns
    b.sym_box(2.14, 3.65, 2.86, 0.38, 1.65, 0.88, IVORY, 0, rot_euler=(0.22, 0, 0), skip_audit=True)
    b.sym_box(2.42, 4.28, 3.12, 0.30, 1.05, 0.44, GOLD, 1, rot_euler=(0.45, 0.12, 0), skip_audit=True)

    # 5. Spacious Open-Top Dragon Throne Cockpit
    b.box(0.0, -0.45, 1.10, 3.60, 3.30, 0.32, PURPLE, 0)
    b.box(0.0, -2.05, 1.64, 3.45, 0.56, 0.72, PURPLE_DK, 0)
    b.box(0.0, -1.78, 1.88, 1.75, 0.22, 0.20, VIOLET, 2)
    b.box(0.0, 0.20, 1.22, 2.05, 1.40, 0.42, PURPLE, 0)
    b.box(0.0, 1.06, 2.12, 1.86, 0.34, 1.48, PURPLE, 0)
    b.sym_box(1.06, 0.96, 1.98, 0.26, 0.46, 1.12, PURPLE_DK, 0)
    b.box(0.0, 1.06, 2.90, 1.22, 0.34, 0.32, GOLD, 1)

    # 6. Rear Sacred Halo Pedestal Altar
    b.box(0.0, 3.25, 2.04, 3.25, 2.40, 1.46, PURPLE_DK, 0)
    b.box(0.0, 3.35, 2.92, 2.38, 1.80, 0.50, IVORY, 0)
    b.box(0.0, 3.35, 3.22, 1.98, 1.45, 0.30, GOLD, 1)
    b.sym_box(1.36, 3.35, 3.52, 0.42, 0.46, 0.52, GOLD, 1)
    b.box(0.0, 4.46, 1.54, 2.80, 0.68, 1.18, IVORY_SH, 0)
    b.box(0.0, 4.72, 1.32, 1.75, 0.42, 0.68, PURPLE_DK, 0)

    # Blazing Piercing Dragon Eyes & Fender Energy Vents ('LEDVisor')
    hl = vb.new_part("LEDVisor")
    hl.sym_box(0.76, -4.84, 1.92, 0.48, 0.52, 0.26, VIOLET, 2, rot_euler=(0, 0, 0.24), skip_audit=True)
    hl.sym_box(0.78, -4.92, 1.92, 0.26, 0.28, 0.14, MAGENTA, 2, rot_euler=(0, 0, 0.24), skip_audit=True)
    hl.sym_box(1.78, -2.55, 2.22, 0.42, 1.10, 0.22, VIOLET, 2)

    bl = vb.new_part("BrakeLights")
    bl.box(0.0, 4.84, 1.56, 1.25, 0.28, 0.24, VIOLET, 2)
    bl.box(0.0, 4.46, 2.54, 0.90, 0.28, 0.24, MAGENTA, 2)

    rl = vb.new_part("ReverseLights")
    rl.sym_box(1.12, 4.82, 1.22, 0.44, 0.26, 0.18, b6.rgb(228, 232, 255), 2)

    b6.audit_boxes_coplanar(sc_name, [b, hl, bl, rl])
    b.build_object(f"{prefix} | Body", sc, root, location=(0.0, 0.0, 0.0))
    hl.build_object(f"{prefix} | LEDVisor", sc, root, location=(0.0, -4.2, 2.0), world_vertices=True)
    bl.build_object(f"{prefix} | BrakeLights", sc, root, location=(0.0, 4.75, 1.80), world_vertices=True)
    rl.build_object(f"{prefix} | ReverseLights", sc, root, location=(0.0, 4.84, 1.22), world_vertices=True)

    b6.add_scene_lighting_and_camera(sc, prefix, cam_dist=13.6, cam_z=6.6)
    return sc


def run():
    sc = build_primordial_dragon_crawler()
    bpy.context.window.scene = sc
    bpy.context.view_layer.update()
    b6.export_scene_to_roblox(sc, "PrimordialDragonCrawler")
    bpy.ops.wm.save_mainfile()
    print("PRIMORDIAL DRAGON CRAWLER V2 BUILT, EXPORTED & SAVED!")


if __name__ == "__main__":
    run()
