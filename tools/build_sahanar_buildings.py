"""Build the seven Sahanar faction buildings as .blend files.

Per docs/factions/sahanar.md:
- Low and wide, sandstone + whitewashed plaster
- Flat or shallow-domed roofs as secondary terraces
- Open arched colonnades for shaded walkways
- Walls double-skinned (deep window recesses)
- Square/octagonal flat-topped towers (NO minarets)
- Walled compound keep with central reflecting pool
- Palette: Sun Bronze #c79b3d / Indigo Dye #314287 / Rose Stone #bd6a4a / Pale Salt #dccea4

Authoring convention: (x, y_up, z_depth). Helpers swap to Blender Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "sahanar"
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


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block, do_unlink=True)
    for block in list(bpy.data.meshes):
        bpy.data.meshes.remove(block, do_unlink=True)


def palette():
    return {
        "bronze": mat("SunBronze", rgba("#c79b3d"), roughness=0.55, metallic=0.65),
        "indigo": mat("IndigoDye", rgba("#314287"), roughness=0.85),
        "rose": mat("RoseStone", rgba("#bd6a4a"), roughness=0.9),
        "salt": mat("PaleSalt", rgba("#dccea4"), roughness=0.85),
        "sand": mat("Sandstone", rgba("#d4b67a"), roughness=0.9),
        "copper": mat("HammeredCopper", rgba("#b87333"), roughness=0.45, metallic=0.8),
        "palm": mat("PalmWood", rgba("#7a5a3a"), roughness=0.95),
        "water": mat("ReflectingPool", rgba("#4a6680"), roughness=0.1),
    }


def low_dome(name, xz, base_y, radius, p):
    """Small low-domed roof (a flattened cone)."""
    cx, cz = xz
    cone(f"{name}", radius, radius * 0.6, radius * 0.25, (cx, base_y + radius * 0.12, cz), p["salt"], vertices=14)


def colonnade_arch(name, center, length_x, p, count=4):
    """Row of short pillars forming an arched colonnade."""
    cx, cy, cz = center
    step = length_x / (count + 1)
    for i in range(count):
        px = cx - length_x / 2 + step * (i + 1)
        cyl(f"{name}_pillar_{i}", 0.05, 0.6, (px, cy, cz), p["salt"], vertices=8)


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6. Walled compound: outer wall + central reflecting pool + 4 low-domed
    buildings + square watchtower."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (2.7, 0.08, 2.7), p["sand"])
    # Outer compound wall (low, four sides)
    for side, (cx, cz, sx, sz) in (("N", (0, 2.6, 2.5, 0.12)), ("S_E", (1.3, -2.6, 1.2, 0.12)),
                                    ("S_W", (-1.3, -2.6, 1.2, 0.12)),
                                    ("E", (2.6, 0, 0.12, 2.5)), ("W", (-2.6, 0, 0.12, 2.5))):
        cube(f"OuterWall_{side}", (cx, 0.6, cz), (sx, 0.55, sz), p["salt"])
    # Low crenellations along outer wall (a few)
    for j, (cx, cz, dim_x) in enumerate(((0, 2.62, 0.08), (-1.5, 2.62, 0.08), (1.5, 2.62, 0.08),
                                          (2.62, 1.5, 0.08), (2.62, -1.5, 0.08),
                                          (-2.62, 1.5, 0.08), (-2.62, -1.5, 0.08))):
        cube(f"Crenel_{j}", (cx, 1.2, cz), (dim_x, 0.05, dim_x), p["salt"])
    # Central reflecting pool
    cube("ReflectingPool", (0, 0.18, 0.2), (0.7, 0.04, 0.5), p["water"])
    cube("PoolFrame", (0, 0.16, 0.2), (0.8, 0.06, 0.6), p["sand"])
    # Four low-domed function buildings around courtyard
    for j, (bx, bz) in enumerate(((1.4, 1.4), (-1.4, 1.4), (1.4, -1.4), (-1.4, -1.4))):
        cube(f"FunctionHall_{j}", (bx, 0.6, bz), (0.65, 0.45, 0.65), p["salt"])
        low_dome(f"Dome_{j}", (bx, bz), 1.05, 0.65, p)
        # Small bronze door
        cube(f"Door_{j}", (bx, 0.5, bz + 0.66), (0.16, 0.35, 0.015), p["copper"])
    # Square watchtower in south corner
    cube("Watchtower", (1.9, 1.5, -1.9), (0.4, 1.3, 0.4), p["sand"])
    cube("WatchtowerTop", (1.9, 2.85, -1.9), (0.45, 0.05, 0.45), p["salt"])
    # Crenellations on watchtower top
    for j, (cx, cz) in enumerate(((1.6, -1.6), (2.2, -1.6), (2.2, -2.2), (1.6, -2.2))):
        cube(f"WatchCren_{j}", (cx, 2.95, cz), (0.05, 0.08, 0.05), p["salt"])
    # Main gate: deep arched portal facing east
    cube("MainGateArch", (2.4, 0.95, 0), (0.3, 0.85, 0.6), p["sand"])
    cube("MainGateRecess", (2.65, 0.7, 0), (0.04, 0.6, 0.5), p["palm"])
    cube("CopperDoor", (2.71, 0.7, 0), (0.02, 0.55, 0.45), p["copper"])
    # Indigo-dyed wool shade-cloth over central courtyard
    cube("Shade_NS", (0, 1.4, 0.2), (1.4, 0.005, 1.0), p["indigo"])
    # Banner horizontally mounted on watchtower parapet
    cube("Banner", (1.9, 2.92, -1.4), (0.005, 0.18, 0.4), p["bronze"])
    cube("BannerCharge", (1.91, 2.92, -1.4), (0.003, 0.1, 0.1), p["indigo"])


def build_farm():
    """3x3. Date-palm grove + water channel + low whitewashed shed + clay oven."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (1.4, 0.08, 1.4), p["sand"])
    # Whitewashed shed
    cube("Shed", (-0.7, 0.4, -0.5), (0.5, 0.3, 0.4), p["salt"])
    low_dome("ShedDome", (-0.7, -0.5), 0.75, 0.5, p)
    cube("ShedDoor", (-0.7, 0.35, -0.05), (0.15, 0.25, 0.015), p["copper"])
    # Bronze-covered irrigation channel running through 3 plots
    cube("WaterChannel", (0.5, 0.18, 0), (0.05, 0.04, 1.3), p["copper"])
    # Three rectangular plots
    for j, pz in enumerate((-0.9, 0, 0.9)):
        cube(f"Plot_{j}", (0.8, 0.16, pz), (0.4, 0.04, 0.35), p["palm"])
    # Date palms (2-3): tall thin trunks with green fronds
    for j, (px, pz) in enumerate(((0.5, 1.15), (0.5, -1.15))):
        cyl(f"PalmTrunk_{j}", 0.05, 0.9, (px, 0.55, pz), p["palm"], vertices=8)
        # Fronds (a flat green cube at top)
        cube(f"PalmFronds_{j}", (px, 1.05, pz), (0.18, 0.05, 0.18), p["indigo"])
    # Clay oven beside shed
    cyl("ClayOven", 0.15, 0.25, (-0.1, 0.225, -1.0), p["rose"], vertices=12)
    cone("OvenCap", 0.15, 0.02, 0.12, (-0.1, 0.41, -1.0), p["rose"], vertices=10)


def build_mine():
    """3x3. Sandstone quarry pit + shaded block-storage shed + bronze bloomery."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (1.4, 0.08, 1.4), p["sand"])
    # Quarry pit (stair-cut blocks visible as rings of cubes)
    for ring, (size, h) in enumerate(((1.0, 0.15), (0.7, 0.25), (0.45, 0.35))):
        for ang_i in range(8):
            ang = 2 * math.pi * ang_i / 8
            bx = size * math.cos(ang)
            bz = size * math.sin(ang)
            cube(f"QuarryStep_{ring}_{ang_i}", (bx, h, bz), (0.15, h, 0.15), p["sand"])
    # Dark pit center
    cyl("PitCenter", 0.35, 0.4, (0, 0.4, 0), p["palm"], vertices=12)
    # Shaded block-storage shed
    cube("StoreShed", (1.0, 0.4, -0.7), (0.3, 0.05, 0.3), p["salt"])
    for j, (px, pz) in enumerate(((1.25, -0.95), (0.75, -0.95), (1.25, -0.45), (0.75, -0.45))):
        cyl(f"ShedPost_{j}", 0.03, 0.35, (px, 0.22, pz), p["palm"], vertices=6)
    # Cut block stacks under shed
    cube("BlockStack_1", (1.0, 0.18, -0.7), (0.18, 0.12, 0.18), p["sand"])
    cube("BlockStack_2", (1.0, 0.34, -0.7), (0.13, 0.1, 0.13), p["sand"])
    # Bronze bloomery
    cyl("BloomeryBase", 0.18, 0.25, (-1.05, 0.225, -0.5), p["rose"], vertices=12)
    cone("BloomeryDome", 0.18, 0.03, 0.2, (-1.05, 0.46, -0.5), p["rose"], vertices=10)
    cyl("BloomeryEmber", 0.08, 0.04, (-1.05, 0.36, -0.5), p["copper"], vertices=8)


def build_barracks():
    """4x4. Long whitewashed hall, arched colonnade along front, flat roof."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (1.9, 0.08, 1.9), p["sand"])
    # Main hall
    cube("Hall", (0, 0.7, -0.25), (1.7, 0.55, 1.4), p["salt"])
    # Flat roof terrace
    cube("RoofTerrace", (0, 1.3, -0.25), (1.75, 0.06, 1.45), p["salt"])
    # Low parapet around roof terrace
    for cx, cz, sx, sz in ((0, 1.2, 1.75, 0.04), (0, -1.7, 1.75, 0.04),
                            (1.78, -0.25, 0.04, 1.45), (-1.78, -0.25, 0.04, 1.45)):
        cube(f"Parapet_{cx}_{cz}", (cx, 1.37, cz), (sx, 0.06, sz), p["salt"])
    # Arched colonnade along front (open walkway)
    for j, sx in enumerate((-1.4, -0.7, 0.0, 0.7, 1.4)):
        cyl(f"Pillar_{j}", 0.08, 0.85, (sx, 0.5, 1.45), p["sand"], vertices=10)
    # Top beam of colonnade
    cube("ColonnadeBeam", (0, 0.95, 1.45), (1.5, 0.08, 0.08), p["palm"])
    # Weapon racks visible inside via central recess (entrance)
    cube("EntryRecess", (0, 0.7, 1.16), (0.5, 0.55, 0.1), p["palm"])
    # Banner mounted horizontally on corner pole
    cyl("BannerArm", 0.025, 0.4, (1.8, 1.55, -0.25), p["copper"], vertices=6, rotation=(0, 0, math.radians(90)))
    cube("Banner", (1.9, 1.55, -0.45), (0.005, 0.16, 0.3), p["bronze"])
    cube("BannerCharge", (1.91, 1.55, -0.45), (0.003, 0.08, 0.08), p["indigo"])


def build_archery():
    """4x4. Open-air long range with shaded bow-storage hut and 8 target butts."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (1.9, 0.08, 1.9), p["sand"])
    # Shaded bow-storage hut at one end
    cube("Hut", (-1.4, 0.4, 0), (0.4, 0.3, 1.5), p["salt"])
    low_dome("HutDome", (-1.4, 0), 0.7, 0.5, p)
    cube("HutDoor", (-1.0, 0.35, 0), (0.015, 0.25, 0.2), p["copper"])
    # 8 target butts in a row stretching across
    for j, sz in enumerate((-1.6, -1.15, -0.7, -0.25, 0.25, 0.7, 1.15, 1.6)):
        cyl(f"TargetButt_{j}", 0.15, 0.25, (1.2, 0.225, sz), p["sand"], vertices=12)
        cube(f"TargetPaint_{j}", (1.36, 0.4, sz), (0.005, 0.1, 0.1), p["bronze"])
    # Distance marker stones at intervals
    for j, sz in enumerate((-1.0, 0.0, 1.0)):
        cube(f"DistanceMarker_{j}", (-0.5, 0.18, sz), (0.06, 0.1, 0.06), p["sand"])
    # Javelin rack outside
    cube("JavelinRack", (-1.8, 0.5, 1.7), (0.04, 0.4, 0.5), p["palm"])
    for j, sz in enumerate((1.5, 1.7, 1.9)):
        cyl(f"Javelin_{j}", 0.012, 0.7, (-1.8, 0.75, sz), p["palm"], vertices=4)


def build_stable():
    """4x4. Wind-stables (Falcon Riders variant): long stable with central wind-tower
    and adjacent falconry-mews."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (1.9, 0.08, 1.9), p["sand"])
    # Long stable body
    cube("Stable", (0, 0.65, 0), (1.75, 0.5, 1.5), p["salt"])
    # Flat roof
    cube("Roof", (0, 1.2, 0), (1.8, 0.04, 1.55), p["salt"])
    # 6 stall doors visible along south face
    for j, sx in enumerate((-1.4, -0.84, -0.28, 0.28, 0.84, 1.4)):
        cube(f"StallDoor_{j}", (sx, 0.55, 1.51), (0.2, 0.4, 0.015), p["palm"])
    # Central wind-tower rising above roofline
    cube("WindTower", (0, 1.95, -0.3), (0.5, 0.65, 0.5), p["salt"])
    # Four arched openings on cardinal sides (small recessed cubes)
    for j, (cx, cz, sx, sz) in enumerate(((0, 0.2, 0.18, 0.04), (0, -0.8, 0.18, 0.04),
                                            (0.52, -0.3, 0.04, 0.18), (-0.52, -0.3, 0.04, 0.18))):
        cube(f"WindOpening_{j}", (cx, 1.95, cz), (sx, 0.18, sz), p["palm"])
    # Cap on wind tower
    cube("WindTowerCap", (0, 2.65, -0.3), (0.55, 0.04, 0.55), p["copper"])
    # Adjacent falconry-mews (low shed)
    cube("FalconryMews", (-1.5, 0.4, -1.4), (0.4, 0.3, 0.4), p["palm"])
    # Falcon perches (small posts)
    for j, sx in enumerate((-1.65, -1.5, -1.35)):
        cyl(f"FalconPerch_{j}", 0.02, 0.2, (sx, 0.5, -1.4), p["palm"], vertices=4)
    # Banner doubled in size on wind-tower
    cyl("BannerArm", 0.025, 0.3, (0.4, 2.6, -0.3), p["copper"], vertices=6, rotation=(0, 0, math.radians(90)))
    cube("Banner", (0.55, 2.6, -0.3), (0.005, 0.22, 0.35), p["bronze"])
    cube("BannerCharge", (0.56, 2.6, -0.3), (0.003, 0.12, 0.12), p["indigo"])


def build_tower():
    """3x3. Square sandstone tower, flat top with signal mirror, low crenellations."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.08, 0), (1.3, 0.08, 1.3), p["sand"])
    # Square shaft
    cube("Shaft", (0, 1.6, 0), (0.55, 1.5, 0.55), p["sand"])
    # Whitewash bands at intervals
    for fy in (0.6, 1.5, 2.4):
        cube(f"WashBand_{fy:.1f}", (0, fy, 0), (0.6, 0.04, 0.6), p["salt"])
    # Small window slits
    for fy in (0.9, 1.8, 2.5):
        cube(f"Slit_{fy:.1f}", (0, fy, 0.56), (0.04, 0.16, 0.015), p["palm"])
    # Flat top platform
    cube("TopPlatform", (0, 3.18, 0), (0.65, 0.06, 0.65), p["salt"])
    # Low crenellations
    for j, (cx, cz) in enumerate(((0.5, 0.5), (-0.5, 0.5), (0.5, -0.5), (-0.5, -0.5),
                                   (0, 0.65), (0, -0.65), (0.65, 0), (-0.65, 0))):
        cube(f"Crenel_{j}", (cx, 3.3, cz), (0.06, 0.06, 0.06), p["salt"])
    # Copper-shielded signal mirror at center
    cyl("MirrorBase", 0.08, 0.04, (0, 3.27, 0), p["copper"], vertices=8)
    cube("Mirror", (0, 3.4, 0), (0.12, 0.005, 0.12), p["copper"])
    # Door at base
    cube("Door", (0, 0.55, 0.57), (0.18, 0.4, 0.02), p["copper"])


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
    print(f"[sahanar] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[sahanar] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()
