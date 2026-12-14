"""Build the seven Verdant faction buildings as .blend files.

Per docs/factions/verdant.md:
- Organic-curved, domed/elongated roofs
- Woven-willow walls daubed in clay
- Bark-shingle roofing
- LIVING OAK corner posts (signature — building grown around tree trunks)
- Antler finials and door pulls
- Leather curtain doors (no swinging doors)
- Palette: Moss Green #3f6234 / Amber #c98c2e / Bark Brown #5a3e1a / Slate Grey #5a6a64

Authoring convention: (x, y_up, z_depth). Helpers swap to Blender Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "verdant"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BLEND_DIR = os.path.join(ROOT, "assets", "factions", FACTION_ID, "buildings")


def rgba(hex_str, a=1.0):
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def mat(name, color, roughness=0.9, metallic=0.0, emission=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission > 0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = emission
    return m


def _yup(t):
    return (t[0], t[2], t[1])


def _scale_yup(s):
    return (s[0], s[2], s[1])


def cube(name, location, scale, material, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=_yup(location), rotation=rotation)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = _scale_yup(scale)
    if material:
        obj.data.materials.append(material)
    return obj


def cyl(name, radius, depth, location, material, vertices=16, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=_yup(location), rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def cone(name, r1, r2, depth, location, material, vertices=12, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, location=_yup(location), rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def sphere(name, radius, location, material, segments=16, ring_count=10):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, segments=segments, ring_count=ring_count, location=_yup(location))
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block, do_unlink=True)
    for block in list(bpy.data.meshes):
        bpy.data.meshes.remove(block, do_unlink=True)


def palette():
    return {
        "moss": mat("MossGreen", rgba("#3f6234"), roughness=0.95),
        "amber": mat("Amber", rgba("#c98c2e"), roughness=0.85),
        "bark": mat("BarkBrown", rgba("#5a3e1a"), roughness=0.95),
        "slate": mat("SlateGrey", rgba("#5a6a64"), roughness=0.85),
        "willow": mat("WovenWillow", rgba("#8a7050"), roughness=0.95),
        "clay": mat("PaleClay", rgba("#b8a47a"), roughness=0.95),
        "leather": mat("LeatherCurtain", rgba("#3a2a18"), roughness=0.95),
        "antler": mat("Antler", rgba("#dccbb0"), roughness=0.7),
        "foliage": mat("OakCanopy", rgba("#4a6a3a"), roughness=1.0),
        "earth": mat("Earth", rgba("#3a2a1a"), roughness=1.0),
    }


def living_oak(name, xz, height, p):
    """A grown oak post: thick trunk with rough taper plus small canopy at top."""
    cx, cz = xz
    cyl(f"{name}_trunk", 0.13, height, (cx, height / 2, cz), p["bark"], vertices=10)
    sphere(f"{name}_canopy", 0.45, (cx, height + 0.3, cz), p["foliage"], segments=12, ring_count=8)


def antler_finial(name, xz, base_y, p):
    cx, cz = xz
    cyl(f"{name}_post", 0.04, 0.35, (cx, base_y + 0.17, cz), p["antler"], vertices=6)
    cyl(f"{name}_forkL", 0.025, 0.3, (cx - 0.1, base_y + 0.42, cz), p["antler"], vertices=6, rotation=(0, 0, math.radians(28)))
    cyl(f"{name}_forkR", 0.025, 0.3, (cx + 0.1, base_y + 0.42, cz), p["antler"], vertices=6, rotation=(0, 0, math.radians(-28)))


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6. Domed longhouse great-hall, woven-willow walls, oak-shingle roof with
    north-side moss, 3 LIVING OAK corner posts, antler finials, leather-curtain arch."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (2.7, 0.1, 2.7), p["earth"])
    # Body: elongated dome (large flat sphere)
    body = sphere("Hall", 1.6, (0, 1.0, 0), p["clay"], segments=20, ring_count=12)
    body.scale = (1.0, 0.5, 1.0)
    # Oak-shingle roof — slightly smaller dome on top
    body2 = sphere("Roof", 1.65, (0, 1.0, 0), p["bark"], segments=20, ring_count=12)
    body2.scale = (1.0, 0.55, 1.0)
    body2.location.y = body2.location.y + 0.18  # raise slightly so we see roof color above wall
    # Moss patch on north face (small green dome cap)
    cube("MossPatch", (0, 1.45, -1.4), (0.7, 0.04, 0.3), p["moss"])
    # 3 living oak corner posts blending into wall
    living_oak("OakL", (-2.0, 0), 1.8, p)
    living_oak("OakR", (2.0, 0), 1.8, p)
    living_oak("OakB", (0, -2.0), 1.8, p)
    # Antler finials at roof ridge
    antler_finial("FinialF", (0.7, 0.6), 1.55, p)
    antler_finial("FinialR", (-0.7, -0.6), 1.55, p)
    # Carved bark-brown lintel above entrance (front = +Z)
    cube("Lintel", (0, 0.9, 1.85), (0.7, 0.08, 0.1), p["bark"])
    # Leather-curtained entrance
    cube("LeatherCurtain", (0, 0.55, 1.92), (0.35, 0.45, 0.015), p["leather"])
    # Amber-oak banner above entrance
    cube("Banner", (0, 1.25, 1.92), (0.005, 0.3, 0.18), p["moss"])
    cube("BannerCharge", (0.005, 1.25, 1.92), (0.003, 0.12, 0.12), p["amber"])


def build_farm():
    """3x3. Round earth-mound dwelling, sloped grass roof, smoke-hole, vegetable rings."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["earth"])
    # Round earth mound (low cylinder)
    cyl("EarthMound", 0.85, 0.4, (0, 0.4, 0), p["earth"], vertices=18)
    # Sloped grass roof — low dome
    dome = sphere("GrassRoof", 0.95, (0, 0.6, 0), p["moss"], segments=18, ring_count=10)
    dome.scale = (1.0, 0.45, 1.0)
    # Smoke-hole at center (dark hole)
    cyl("SmokeHole", 0.08, 0.05, (0, 0.95, 0), p["earth"], vertices=10)
    # Concentric vegetable patches around the mound
    for ring, (r1, r2) in enumerate(((1.0, 1.1), (1.18, 1.28))):
        for ang_i in range(8):
            ang = 2 * math.pi * ang_i / 8
            bx = (r1 + r2) / 2 * math.cos(ang)
            bz = (r1 + r2) / 2 * math.sin(ang)
            cube(f"Patch_{ring}_{ang_i}", (bx, 0.16, bz), (0.05, 0.03, 0.05), p["amber"])
    # Mushroom-cultivation log beside door
    cyl("MushLog", 0.07, 0.35, (0.65, 0.2, 0.85), p["bark"], vertices=8, rotation=(math.radians(90), 0, 0))
    # Leather curtain door
    cube("Door", (0, 0.35, 0.85), (0.18, 0.3, 0.015), p["leather"])


def build_mine():
    """3x3. Timber-framed dig into hillside, oak posts, iron-pig stacks under canvas."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["earth"])
    # Hillside backdrop (low earth ridge at -Z)
    cube("Hillside", (0, 0.55, -1.0), (1.4, 0.5, 0.4), p["earth"])
    cyl("HillCap", 0.7, 0.2, (0, 1.0, -1.0), p["moss"], vertices=14)
    # Two heavy oak posts flanking entrance
    cyl("EntryPostL", 0.08, 0.7, (-0.3, 0.45, -0.6), p["bark"], vertices=8)
    cyl("EntryPostR", 0.08, 0.7, (0.3, 0.45, -0.6), p["bark"], vertices=8)
    cube("EntryLintel", (0, 0.85, -0.6), (0.4, 0.06, 0.05), p["bark"])
    # Dark arched entrance
    cube("EntryDark", (0, 0.5, -0.55), (0.25, 0.4, 0.05), p["earth"])
    # Iron-pig stacks under canvas
    for j, (sx, sz) in enumerate(((0.8, 0.5), (-0.8, 0.5))):
        cube(f"PigStack_{j}", (sx, 0.3, sz), (0.18, 0.18, 0.18), p["slate"])
        # Canvas drape over the stack
        cube(f"Canvas_{j}", (sx, 0.5, sz), (0.22, 0.025, 0.22), p["clay"])


def build_barracks():
    """4x4. Long elliptical longhouse, woven-willow walls, antler-rack weapons,
    outdoor pell-stakes and target butt."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["earth"])
    # Long elliptical body
    body = sphere("Hall", 1.4, (0, 0.85, 0), p["clay"], segments=20, ring_count=12)
    body.scale = (1.3, 0.55, 0.85)
    # Bark-shingle roof
    roof = sphere("Roof", 1.43, (0, 0.95, 0), p["bark"], segments=20, ring_count=12)
    roof.scale = (1.3, 0.55, 0.85)
    # Living oak corner posts
    living_oak("OakL", (-1.6, 0), 1.4, p)
    living_oak("OakR", (1.6, 0), 1.4, p)
    # Antler finials at each end of roof ridge
    antler_finial("FinialF", (0, 0.65), 1.45, p)
    antler_finial("FinialR", (0, -0.65), 1.45, p)
    # Leather curtain doorway
    cube("Door", (0, 0.5, 0.95), (0.25, 0.4, 0.015), p["leather"])
    # Outside pell-stakes (3 wooden posts)
    for j, sx in enumerate((-1.1, 0, 1.1)):
        cyl(f"PellStake_{j}", 0.07, 0.8, (sx, 0.5, 1.6), p["bark"], vertices=8)
        cube(f"PellTop_{j}", (sx, 1.0, 1.6), (0.07, 0.05, 0.07), p["antler"])
    # Target butt of woven straw
    cyl("TargetButt", 0.2, 0.4, (-1.5, 0.3, 1.7), p["amber"], vertices=12, rotation=(math.radians(90), 0, 0))
    # Two amber-oak unit-standards on roof on short poles
    for j, (sx, sz) in enumerate(((-0.4, 0), (0.4, 0))):
        cyl(f"StandardPole_{j}", 0.025, 0.5, (sx, 1.65, sz), p["bark"], vertices=6)
        cube(f"Standard_{j}", (sx + 0.06, 1.85, sz), (0.005, 0.12, 0.1), p["amber"])


def build_archery():
    """4x4. Open-air training grove on slightly elevated ground, 8 target butts in a
    fan, small longhouse to one side for bow storage."""
    reset_scene()
    p = palette()
    # Slightly elevated ground (foundation higher)
    cyl("Ground", 1.85, 0.2, (0, 0.1, 0), p["earth"], vertices=18)
    # 8 target butts in a fan arc on +Z side
    for j, ang_deg in enumerate((-60, -42, -25, -8, 8, 25, 42, 60)):
        ang = math.radians(ang_deg)
        r = 1.5
        bx = r * math.sin(ang)
        bz = r * math.cos(ang)
        cyl(f"TargetButt_{j}", 0.12, 0.25, (bx, 0.4, bz), p["amber"], vertices=12, rotation=(math.radians(90), 0, 0))
        # Target paint
        cube(f"TargetPaint_{j}", (bx, 0.55, bz), (0.07, 0.005, 0.07), p["moss"])
    # Small bow-storage longhouse on one side
    body = sphere("BowHouse", 0.65, (-1.5, 0.55, -0.5), p["clay"], segments=14, ring_count=8)
    body.scale = (1.0, 0.55, 1.4)
    roof = sphere("BowHouseRoof", 0.66, (-1.5, 0.6, -0.5), p["bark"], segments=14, ring_count=8)
    roof.scale = (1.0, 0.55, 1.4)
    living_oak("BowOak", (-1.85, -0.85), 1.0, p)
    cube("BowDoor", (-0.95, 0.4, -0.5), (0.015, 0.3, 0.2), p["leather"])


def build_stable():
    """4x4. Open shelter under living oaks, 6 stagrider mounts visible tethered."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["earth"])
    # 4 living oak corner posts (large)
    living_oak("OakNE", (1.6, 1.6), 2.2, p)
    living_oak("OakNW", (-1.6, 1.6), 2.2, p)
    living_oak("OakSE", (1.6, -1.6), 2.2, p)
    living_oak("OakSW", (-1.6, -1.6), 2.2, p)
    # Connected canopy among the oaks (large flat dome)
    canopy = sphere("CanopyCenter", 1.8, (0, 2.3, 0), p["foliage"], segments=18, ring_count=10)
    canopy.scale = (1.0, 0.3, 1.0)
    # 6 stagrider tether posts inside with fresh moss bedding
    for j, sx in enumerate((-1.2, -0.7, -0.2, 0.3, 0.8, 1.3)):
        cyl(f"TetherPost_{j}", 0.04, 0.6, (sx, 0.4, 0.5), p["bark"], vertices=6)
        cube(f"MossBed_{j}", (sx, 0.16, 0.5), (0.16, 0.04, 0.2), p["moss"])
        # Stagrider mount (small fallow deer cube)
        cube(f"Mount_{j}", (sx, 0.32, 0.5), (0.1, 0.15, 0.18), p["amber"])
    # Antler-rack at entry
    cube("AntlerRack", (0, 0.45, 1.7), (0.4, 0.04, 0.04), p["antler"])
    for j, sx in enumerate((-0.3, 0, 0.3)):
        cyl(f"RackPost_{j}", 0.02, 0.4, (sx, 0.3, 1.7), p["bark"], vertices=4)


def build_tower():
    """3x3. Canopy platform on a living oak ~15m up, accessed by spiral stairs around
    the trunk, woven willow with hide roof, antler horn at parapet."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["earth"])
    # The central oak (taller than usual)
    living_oak("MainOak", (0, 0), 2.6, p)
    # Platform among the canopy at top
    cube("Platform", (0, 2.7, 0), (0.7, 0.06, 0.7), p["bark"])
    # Woven willow walls around platform
    for cx, cz, sx, sz in ((0.7, 0, 0.04, 0.7), (-0.7, 0, 0.04, 0.7),
                            (0, 0.7, 0.7, 0.04), (0, -0.7, 0.7, 0.04)):
        cube(f"PlatformWall_{cx}_{cz}", (cx, 2.95, cz), (sx, 0.18, sz), p["willow"])
    # Hide roof (small low dome over platform)
    roof = sphere("HideRoof", 0.85, (0, 3.2, 0), p["bark"], segments=14, ring_count=8)
    roof.scale = (1.0, 0.4, 1.0)
    # Antler horn mounted at parapet
    cyl("AntlerHorn", 0.04, 0.4, (0.55, 3.15, 0.55), p["antler"], vertices=6, rotation=(0, 0, math.radians(30)))
    # Spiral staircase suggestion (4 small platforms ascending around trunk)
    for j, (ang_deg, fy) in enumerate(((0, 0.6), (90, 1.2), (180, 1.8), (270, 2.4))):
        ang = math.radians(ang_deg)
        sx = 0.22 * math.cos(ang)
        sz = 0.22 * math.sin(ang)
        cube(f"Stair_{j}", (sx, fy, sz), (0.18, 0.04, 0.12), p["bark"])


# -----------------------------------------------------------------------------
# Driver
# -----------------------------------------------------------------------------

BUILDERS = {
    "keep": build_keep,
    "farm": build_farm,
    "mine": build_mine,
    "barracks": build_barracks,
    "archery": build_archery,
    "stable": build_stable,
    "tower": build_tower,
}


def join_by_material():
    groups = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or not obj.data.materials:
            continue
        mat_ = obj.data.materials[0]
        if mat_ is None:
            continue
        groups.setdefault(mat_.name, []).append(obj)
    for mat_name, objs in groups.items():
        if len(objs) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        bpy.context.view_layer.objects.active.name = f"Merged_{mat_name}"


def export_current(name):
    os.makedirs(BLEND_DIR, exist_ok=True)
    join_by_material()
    blend_path = os.path.join(BLEND_DIR, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path, copy=True)
    print(f"[verdant] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[verdant] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()
