"""
export_primordial_dragon_crawler.py
Exports all currently visible meshes from the active 'Primordial Dragon Crawler' scene
in Draghon_Car.blend into PrimordialDragonCrawlerChunks/Chunk0..N.luau + Geometry.luau,
accurately converting Blender Linear BSDF Base Colors -> sRGB uint8 RGB and grouping
all 10 roadwheels (FrontLeft/Right, RearLeft/Right + BogieLeft/Right 2..4),
4 suspension shocks, the floating Astrolabe Amethyst Crystal ('Apex'),
glowing cockpit gauges/eyes/channels ('Neon'), and rear BrakeLights.
"""

import bpy
import json
import math
import struct
import base64
import os

REPO_MODULES = r"c:\Users\muham\Documents\Github\StealStealan\src\ReplicatedStorage\Modules"


def body_finish(rgb, vertices):
    """Separate paint and metal, and retain subtle facet contrast in low graphics."""
    r, g, b = rgb
    if r >= 75 and r > 1.65 * g and g < 1.55 * b:
        finish, strength = "Paint", 0.13
    elif r >= 95 and r > g * 1.12 and g > b * 1.42:
        finish, strength = "Trim", 0.10
    else:
        finish, strength = "Armor", 0.09

    a, p, q = vertices
    ux, uy, uz = (p[i] - a[i] for i in range(3))
    vx, vy, vz = (q[i] - a[i] for i in range(3))
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    length = math.sqrt(nx * nx + ny * ny + nz * nz)
    if length < 1e-9:
        return finish, rgb
    # Broad planes carry a light value bias while undersides keep a little bounce.
    light = max(-1, min(1, (-0.32 * nx - 0.25 * ny + 0.84 * nz) / length))
    if finish == "Armor" and max(rgb) < 67:
        rgb = tuple(c + 5 for c in rgb)
    return finish, tuple(max(0, min(255, round(c * (1 + light * strength)))) for c in rgb)


def lin_to_srgb(c: float) -> int:
    c = max(0.0, min(1.0, float(c)))
    if c <= 0.0031308:
        s = 12.92 * c
    else:
        s = 1.055 * (c ** (1.0 / 2.4)) - 0.055
    return max(0, min(255, int(round(s * 255.0))))


def get_mat_srgb_and_glow(mat):
    """Returns ((r, g, b), is_glow) for a Blender material."""
    if mat is None:
        return (200, 200, 200), False
    mname = mat.name.lower()
    is_glow = ("glow" in mname)
    r, g, b = 200, 200, 200
    if mat.use_nodes and mat.node_tree:
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                em = float(n.inputs["Emission Strength"].default_value)
                if em >= 0.20:
                    is_glow = True
                bc = n.inputs["Base Color"].default_value
                r = lin_to_srgb(bc[0])
                g = lin_to_srgb(bc[1])
                b = lin_to_srgb(bc[2])
                # Note subtle crimson materials using EC=(229,...) with BC=(255,0,0) stay vivid red
                break
    return (r, g, b), is_glow


def classify_object_group(obj_name: str):
    """Maps visible Blender object names to BlenderDragonBuilder group names & optional fixed pivots."""
    n = obj_name.strip()
    if n in ("PrimCrawler | GroundSigil",):
        return None, None  # keep ground shadow clean

    # 4 corner drive wheels + outer crown hubs merged into each corner wheel
    if n in ("PrimCrawler | FrontLeft", "Running gear | Crown hub Left 1"):
        return "Runic wheel FrontLeft", (-2.52, -2.84, 1.16)
    if n in ("PrimCrawler | FrontRight", "Running gear | Crown hub Right 1"):
        return "Runic wheel FrontRight", (2.52, -2.84, 1.16)
    if n in ("PrimCrawler | RearLeft", "Running gear | Crown hub Left 5"):
        return "Runic wheel RearLeft", (-2.52, 2.84, 1.16)
    if n in ("PrimCrawler | RearRight", "Running gear | Crown hub Right 5"):
        return "Runic wheel RearRight", (2.52, 2.84, 1.16)

    # 6 middle bogie roadwheels -> spinning BogieWheel groups!
    bogie_map = {
        "Running gear | Crown hub Left 2":  ("BogieWheel Left2",  (-3.14, -1.42, 1.10)),
        "Running gear | Crown hub Left 3":  ("BogieWheel Left3",  (-3.14,  0.00, 1.10)),
        "Running gear | Crown hub Left 4":  ("BogieWheel Left4",  (-3.14,  1.42, 1.10)),
        "Running gear | Crown hub Right 2": ("BogieWheel Right2", ( 3.14, -1.42, 1.10)),
        "Running gear | Crown hub Right 3": ("BogieWheel Right3", ( 3.14,  0.00, 1.10)),
        "Running gear | Crown hub Right 4": ("BogieWheel Right4", ( 3.14,  1.42, 1.10)),
    }
    if n in bogie_map:
        return bogie_map[n]

    # Suspension shocks
    if n.startswith("PrimCrawler | Suspension_"):
        side_part = n.split("Suspension_")[-1]
        return f"Suspension {side_part}", None

    # Floating Astral Amethyst Crystal -> 'Apex' (animated spin + bobbing!)
    if n in ("Astrolabe | Cut amethyst", "Astrolabe | Crystal facet seams"):
        return "Apex", (0.0, 3.08, 5.30)

    # Everything else (Wyrm skull/horns, Mantle, Cockpit, Helm gauges, Broad plum tracks, Astrolabe frame, Reactor dais, Chassis)
    return "Body", (0.0, 0.0, 0.0)


def export_active_crawler():
    sc = bpy.data.scenes.get("Primordial Dragon Crawler")
    if not sc:
        raise RuntimeError("Missing scene 'Primordial Dragon Crawler'")
    bpy.context.window.scene = sc
    bpy.context.view_layer.update()

    # Accumulate vertices/tris per target groupName and bucket ("Armor" / "Neon")
    groups = {}

    def ensure_group(gname, bl_piv):
        if gname not in groups:
            px, py, pz = bl_piv
            groups[gname] = {
                "p": [round(px, 4), round(pz, 4), round(-py, 4)],
                "buckets": {},
            }
        return groups[gname]

    def add_tri(gname, bl_piv, bkey, pts_bl, rgb_col):
        g = ensure_group(gname, bl_piv)
        if bkey not in g["buckets"]:
            g["buckets"][bkey] = {"verts": [], "vert_map": {}, "tris": []}
        bk = g["buckets"][bkey]
        r, gr, b_c = rgb_col
        idxs = []
        for v_bl in pts_bl:
            qx = max(-32767, min(32767, int(round(v_bl.x * 1000.0))))
            qy = max(-32767, min(32767, int(round(v_bl.z * 1000.0))))
            qz = max(-32767, min(32767, int(round(-v_bl.y * 1000.0))))
            key = (qx, qy, qz)
            idx = bk["vert_map"].get(key)
            if idx is None:
                idx = len(bk["verts"])
                bk["vert_map"][key] = idx
                bk["verts"].append(key)
            idxs.append(idx)
        bk["tris"].append((idxs[0], idxs[1], idxs[2], r, gr, b_c))

    exported_objs = []
    for obj in sc.objects:
        if obj.type != 'MESH':
            continue
        if not obj.visible_get() or obj.hide_render:
            continue
        gname, fixed_piv = classify_object_group(obj.name)
        if gname is None:
            continue

        mw = obj.matrix_world
        if fixed_piv is None:
            t = mw.translation
            fixed_piv = (t.x, t.y, t.z)

        mesh = obj.data
        mesh.calc_loop_triangles()
        ca = mesh.color_attributes[0] if mesh.color_attributes else None

        # Precompute material colors & glow flags
        mat_cache = {}
        for m_idx, mat in enumerate(mesh.materials):
            mat_cache[m_idx] = get_mat_srgb_and_glow(mat)

        is_reactor = ("Reactor | Tiered dais" in obj.name)

        for tri in mesh.loop_triangles:
            mat_col, is_glow = mat_cache.get(tri.material_index, ((200, 200, 200), False))
            if ca is not None:
                l0 = tri.loops[0]
                c = ca.data[l0].color_srgb if hasattr(ca.data[l0], "color_srgb") else ca.data[l0].color
                rgb_col = (
                    max(0, min(255, int(round(c[0] * 255)))),
                    max(0, min(255, int(round(c[1] * 255)))),
                    max(0, min(255, int(round(c[2] * 255)))),
                )
                mat = mesh.materials[tri.material_index] if tri.material_index < len(mesh.materials) else None
                if mat and "glow" in mat.name.lower():
                    is_glow = True
            else:
                rgb_col = mat_col

            pts_bl = [mw @ mesh.vertices[vi].co for vi in tri.vertices]

            # Route rear glowing reactor exhaust core to BrakeLights so braking flares it bright!
            target_g = gname
            target_piv = fixed_piv
            if is_reactor and is_glow:
                cy = sum(p.y for p in pts_bl) / 3.0
                if cy >= 4.40:
                    target_g = "BrakeLights"
                    target_piv = (0.0, 4.75, 2.25)

            r, g, b = rgb_col
            violet_accent = (
                gname == "Body" and b >= 85 and r >= 53
                and b > g * 1.20 and r > g * 1.10 and b >= r * 0.89
            )
            bkey = "Neon" if is_glow or violet_accent else "Armor"
            if target_g == "Body" and bkey == "Armor":
                bkey, rgb_col = body_finish(rgb_col, pts_bl)
            add_tri(target_g, target_piv, bkey, pts_bl, rgb_col)

        exported_objs.append(obj.name)

    # Pack binary base64 buffers identical to BlenderDragonBuilder.BuildFromGeometry
    out = {}
    for gname, gdata in groups.items():
        b_out = {}
        for bkey, bk in gdata["buckets"].items():
            v_cnt = len(bk["verts"])
            if v_cnt == 0 or not bk["tris"]:
                continue
            buf = bytearray()
            buf += struct.pack("<I", v_cnt)
            for qx, qy, qz in bk["verts"]:
                buf += struct.pack("<hhh", qx, qy, qz)
            for i0, i1, i2, r, gr, b_c in bk["tris"]:
                buf += struct.pack("<HHHBBB", i0, i1, i2, r, gr, b_c)
            b_out[bkey] = base64.b64encode(bytes(buf)).decode("ascii")
        if b_out:
            out[gname] = {"p": gdata["p"], "b": b_out}

    json_str = json.dumps(out, separators=(",", ":"))
    chunks_dir = os.path.join(REPO_MODULES, "PrimordialDragonCrawlerChunks")
    os.makedirs(chunks_dir, exist_ok=True)
    # Remove stale old chunks first
    for oldf in os.listdir(chunks_dir):
        if oldf.startswith("Chunk") and oldf.endswith(".luau"):
            os.remove(os.path.join(chunks_dir, oldf))

    max_chunk = 140000
    chunk_files = []
    pos = 0
    idx = 0
    while pos < len(json_str):
        sub = json_str[pos:pos + max_chunk]
        cpath = os.path.join(chunks_dir, f"Chunk{idx}.luau")
        with open(cpath, "w", encoding="utf-8") as f:
            f.write(f"return [=[{sub}]=]\n")
        chunk_files.append(f"require(script.Parent.PrimordialDragonCrawlerChunks.Chunk{idx})")
        pos += max_chunk
        idx += 1

    geom_path = os.path.join(REPO_MODULES, "PrimordialDragonCrawlerGeometry.luau")
    with open(geom_path, "w", encoding="utf-8") as f:
        f.write("return table.concat({" + ", ".join(chunk_files) + "})\n")

    print(f"Exported {len(exported_objs)} visible Blender meshes -> {len(out)} Roblox groups ({list(out.keys())}), {len(json_str)} bytes, {idx} chunk(s)!")


if __name__ == "__main__":
    export_active_crawler()
