"""Build the seven Houndar faction buildings as .blend files.

Per docs/factions/houndar.md:
- Low, oval-rounded footprints (close to ground)
- Hide-over-frame longhouses, shed-pitched single-axis roofs
- Antler finials at every roof peak (signature)
- Bone-fetish chime-lines (named bones, fine clan-script)
- Central fire-pits with smoke-holes
- Leather-curtain doors (no swung doors)
- Palette: Umber Earth #7a4a2a / Ochre Sun #c89c4a / Pelt Russet #9a4a2c / Bone Grey #9a907e

Authoring convention: (x, y_up, z_depth). Helpers swap to Blender Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "houndar"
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
        "umber": mat("UmberEarth", rgba("#7a4a2a"), roughness=0.95),
        "ochre": mat("OchreSun", rgba("#c89c4a"), roughness=0.85),
        "russet": mat("PeltRusset", rgba("#9a4a2c"), roughness=0.9),
        "bone": mat("BoneGrey", rgba("#9a907e"), roughness=0.75),
        "hide": mat("OiledHide", rgba("#7a3a20"), roughness=0.85),
        "ash": mat("AshAlderPole", rgba("#5a3a22"), roughness=0.95),
        "leather": mat("LeatherCurtain", rgba("#3a261a"), roughness=0.95),
        "copper": mat("HammeredCopper", rgba("#a87852"), roughness=0.45, metallic=0.75),
        "clay": mat("RedUmberClay", rgba("#8a3a20"), roughness=0.95),
        "ember": mat("FireEmber", rgba("#ff7a30"), roughness=0.6, emission=4.0),
        "earth": mat("Earth", rgba("#3a2a1a"), roughness=1.0),
    }


def antler_finial(name, xz, base_y, p):
    cx, cz = xz
    cyl(f"{name}_post", 0.04, 0.35, (cx, base_y + 0.17, cz), p["bone"], vertices=6)
    cyl(f"{name}_forkL", 0.025, 0.3, (cx - 0.1, base_y + 0.42, cz), p["bone"], vertices=6, rotation=(0, 0, math.radians(28)))
    cyl(f"{name}_forkR", 0.025, 0.3, (cx + 0.1, base_y + 0.42, cz), p["bone"], vertices=6, rotation=(0, 0, math.radians(-28)))


def longhouse(name, center, scale_xyz, p, with_antler=True, with_door=True):
    """Oval hide-over-frame longhouse: cylinder body elongated, shed roof."""
    cx, cy, cz = center
    sx, sy, sz = scale_xyz
    body = cyl(f"{name}_body", 0.55, sy, (cx, cy + sy / 2, cz), p["hide"], vertices=14)
    body.scale.x = body.scale.x * sx  # elongate along x for "long"
    body.scale.y = body.scale.y * sz  # depth along Blender Y (= author z) — but we're inside _scale_yup, so this is fine
    # Above we already scaled in _yup-space. To keep semantics clear, do it via direct assign:
    body.scale = (sx, sz, 1.0)
    # Shed-pitched roof (low cone tilted)
    cone(f"{name}_roof", 0.65 * sx, 0.1, 0.35, (cx, cy + sy + 0.1, cz), p["hide"], vertices=14)
    if with_antler:
        antler_finial(f"{name}_finial", (cx, cz), cy + sy + 0.3, p)
    if with_door:
        cube(f"{name}_door", (cx, cy + 0.25, cz + 0.55 * sz / 1.0), (0.18, 0.25, 0.015), p["leather"])


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6. Clan-hold: 3 oval longhouses around central courtyard with fire-pit
    and wolf-skull totem at gate. No high walls, no battlements."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (2.7, 0.1, 2.7), p["earth"])
    # Three longhouses arranged around center (north, SW, SE)
    longhouse("LH_N",  (0, 0.15, -1.4), (1.4, 0.85, 0.6), p)
    longhouse("LH_SW", (-1.3, 0.15, 0.8), (1.0, 0.75, 0.55), p)
    longhouse("LH_SE", (1.3, 0.15, 0.8), (1.0, 0.75, 0.55), p)
    # Red-umber clay daub patches on the outer walls (small overlay cubes)
    for j, (cx, cz) in enumerate(((0, -1.95), (-1.85, 0.8), (1.85, 0.8))):
        cube(f"Daub_{j}", (cx, 0.5, cz), (0.4, 0.18, 0.05), p["clay"])
    # Central fire-pit in courtyard
    cyl("FirePit", 0.45, 0.15, (0, 0.225, 0.2), p["earth"], vertices=14)
    cyl("FireEmbers", 0.3, 0.1, (0, 0.32, 0.2), p["ember"], vertices=12)
    # Largest clan-totem at courtyard gate (south)
    cyl("TotemPost", 0.07, 1.4, (0, 0.85, 2.4), p["bone"], vertices=8)
    # Wolf-skull on top (bone-grey cube + small russet bone-cube)
    cube("WolfSkull", (0, 1.65, 2.4), (0.16, 0.12, 0.18), p["bone"])
    cube("SkullSnout", (0, 1.55, 2.55), (0.08, 0.08, 0.1), p["bone"])
    # Bone-fetish chime line (small bone cubes hanging on a thin pole around the courtyard)
    for j, (fx, fz) in enumerate(((-1.5, 2.0), (-0.75, 2.3), (0.75, 2.3), (1.5, 2.0))):
        cyl(f"ChimePost_{j}", 0.025, 0.5, (fx, 0.65, fz), p["ash"], vertices=6)
        cube(f"ChimeBone_{j}", (fx, 0.35, fz), (0.025, 0.07, 0.02), p["bone"])
    # Banner pole + umber banner with ochre wolf+claw silhouette
    cyl("BannerPole", 0.04, 1.4, (-2.0, 0.85, -1.5), p["ash"], vertices=8)
    cube("Banner", (-2.13, 1.2, -1.5), (0.005, 0.4, 0.22), p["umber"])
    cube("BannerCharge", (-2.14, 1.2, -1.5), (0.003, 0.18, 0.14), p["ochre"])


def build_farm():
    """3x3. Small hide longhouse + 2 earth-mound gardens + animal pen."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["earth"])
    # Small longhouse
    body = cyl("Longhouse", 0.45, 0.7, (0, 0.45, 0), p["hide"], vertices=14)
    body.scale = (1.6, 1.0, 1.0)
    cone("Roof", 0.85, 0.1, 0.3, (0, 0.95, 0), p["hide"], vertices=14)
    antler_finial("Finial", (0, 0), 1.0, p)
    cube("Door", (0, 0.4, 0.55), (0.15, 0.25, 0.015), p["leather"])
    # Two earth-mound gardens (low cylinders)
    cyl("Garden_E", 0.3, 0.1, (0.9, 0.16, -0.7), p["earth"], vertices=12)
    cyl("GardenCrops_E", 0.25, 0.06, (0.9, 0.24, -0.7), p["ochre"], vertices=10)
    cyl("Garden_W", 0.3, 0.1, (-0.9, 0.16, -0.7), p["earth"], vertices=12)
    cyl("GardenCrops_W", 0.25, 0.06, (-0.9, 0.24, -0.7), p["ochre"], vertices=10)
    # Animal pen (fence posts + rail) with hogs/dogs
    for j, (px, pz) in enumerate(((0.7, 1.05), (1.1, 1.05), (1.5, 1.05))):
        cyl(f"FencePost_{j}", 0.025, 0.35, (px, 0.27, pz), p["ash"], vertices=6)
    cube("FenceRail", (1.1, 0.4, 1.05), (0.4, 0.02, 0.02), p["ash"])
    cube("Hog", (1.0, 0.2, 0.95), (0.1, 0.08, 0.14), p["umber"])
    cube("Dog", (1.3, 0.18, 1.1), (0.07, 0.07, 0.12), p["russet"])


def build_mine():
    """3x3. Hand-dug pit with hide-frame shoring, bone+copper ore stacks."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["earth"])
    # Pit (dark cylinder)
    cyl("Pit", 0.55, 0.3, (0, 0.3, 0), p["earth"], vertices=16)
    # Hide-and-frame shoring around pit (4 angled poles)
    for j, ang in enumerate((0, 90, 180, 270)):
        rad = math.radians(ang)
        px = 0.6 * math.cos(rad)
        pz = 0.6 * math.sin(rad)
        cyl(f"ShorePost_{j}", 0.04, 0.7, (px, 0.45, pz), p["ash"], vertices=6)
    # Hide canopy stretched over (small flat cube)
    cube("Canopy", (0, 0.85, 0), (0.7, 0.04, 0.7), p["hide"])
    # Bone-grade flint stacks
    cube("FlintStack_E", (0.95, 0.3, 0.5), (0.18, 0.18, 0.18), p["bone"])
    cube("FlintStack_W", (-0.95, 0.3, 0.5), (0.18, 0.18, 0.18), p["bone"])
    # Copper ore stacks
    cube("CopperStack_E", (0.95, 0.3, -0.5), (0.18, 0.18, 0.18), p["copper"])
    cube("CopperStack_W", (-0.95, 0.3, -0.5), (0.18, 0.18, 0.18), p["copper"])


def build_barracks():
    """4x4. Long oval longhouse, 2 rows of pell-stakes outside with bone fetishes."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["earth"])
    # Long oval longhouse
    body = cyl("Longhouse", 0.85, 1.0, (0, 0.65, 0), p["hide"], vertices=16)
    body.scale = (1.6, 1.0, 1.0)
    cone("Roof", 1.4, 0.18, 0.4, (0, 1.3, 0), p["hide"], vertices=16)
    antler_finial("Finial_F", (0.6, 1.2), 1.5, p)
    antler_finial("Finial_R", (-0.6, -1.2), 1.5, p)
    # Leather door (south)
    cube("Door", (0, 0.55, 1.45), (0.22, 0.4, 0.02), p["leather"])
    # Two rows of pell-stakes outside (4 stakes per row)
    for row, sz in enumerate((1.85, -1.85)):
        for j, sx in enumerate((-1.3, -0.4, 0.4, 1.3)):
            cyl(f"PellStake_r{row}_{j}", 0.06, 0.9, (sx, 0.55, sz), p["ash"], vertices=8)
            # Bone fetish at head
            cube(f"PellBone_r{row}_{j}", (sx, 1.05, sz), (0.05, 0.06, 0.04), p["bone"])
    # Clan-banner at rear
    cyl("BannerPole", 0.035, 1.7, (-1.85, 0.85, -1.5), p["ash"], vertices=8)
    cube("Banner", (-1.97, 1.3, -1.5), (0.005, 0.4, 0.22), p["umber"])
    cube("BannerCharge", (-1.98, 1.3, -1.5), (0.003, 0.16, 0.13), p["ochre"])


def build_archery():
    """4x4. Stone-throwing range with 8 stone-and-bone target butts painted with
    clan totems + stone-pile cache."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["earth"])
    # Throwing line — low platform at the rear
    cube("ThrowingPlatform", (0, 0.4, -1.4), (1.5, 0.1, 0.4), p["earth"])
    # 8 stone-and-bone target butts in two rows
    for j, sx in enumerate((-1.5, -0.85, -0.2, 0.45, 1.1)):
        cyl(f"TargetButt_{j}", 0.16, 0.5, (sx, 0.35, 1.7), p["bone"], vertices=12, rotation=(math.radians(90), 0, 0))
        # Totem paint on face
        cube(f"TargetTotem_{j}", (sx, 0.4, 1.85), (0.08, 0.08, 0.005), p["ochre"])
    # Stone-pile cache on right side
    cube("StoneCache_1", (1.65, 0.25, -0.8), (0.18, 0.15, 0.18), p["bone"])
    cube("StoneCache_2", (1.65, 0.5, -0.8), (0.14, 0.12, 0.14), p["bone"])
    cube("StoneCache_3", (1.65, 0.7, -0.8), (0.1, 0.1, 0.1), p["bone"])
    # Rear hide shelter (small longhouse-like cover)
    body = cyl("Shelter", 0.6, 0.5, (-1.45, 0.5, -1.0), p["hide"], vertices=12)
    body.scale = (1.0, 1.0, 1.0)
    cone("ShelterRoof", 0.7, 0.08, 0.25, (-1.45, 0.85, -1.0), p["hide"], vertices=12)
    antler_finial("ShelterFinial", (-1.45, -1.0), 0.95, p)
    # Mini banner
    cyl("BannerPole", 0.03, 1.2, (1.7, 0.7, -1.8), p["ash"], vertices=8)
    cube("Banner", (1.78, 1.1, -1.8), (0.005, 0.25, 0.16), p["umber"])


def build_stable():
    """4x4. Open pen for Ridgeback wolves: 6 stalls/tethers with hide ground covers,
    plus a kennel-shed for pups."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["earth"])
    # Open-pen perimeter posts
    for j, (px, pz) in enumerate(((-1.7, 1.5), (-0.5, 1.5), (0.7, 1.5), (1.7, 1.5),
                                  (-1.7, 0), (1.7, 0),
                                  (-1.7, -1.5), (-0.5, -1.5), (0.7, -1.5), (1.7, -1.5))):
        cyl(f"PenPost_{j}", 0.04, 0.8, (px, 0.5, pz), p["ash"], vertices=6)
    # Pen rails
    for j, ry in enumerate((0.6, 0.85)):
        cube(f"RailFront_{j}", (0, ry, 1.5), (1.7, 0.02, 0.02), p["ash"])
        cube(f"RailBack_{j}", (0, ry, -1.5), (1.7, 0.02, 0.02), p["ash"])
    # Six tether posts inside the pen (with hide-rug beds)
    for j, sx in enumerate((-1.4, -0.84, -0.28, 0.28, 0.84, 1.4)):
        cyl(f"TetherPost_{j}", 0.03, 0.5, (sx, 0.35, 0.6), p["ash"], vertices=6)
        cube(f"HideRug_{j}", (sx, 0.16, 0.6), (0.18, 0.04, 0.22), p["russet"])
        # The wolf (low russet cube on hide rug)
        cube(f"Wolf_{j}", (sx, 0.28, 0.6), (0.12, 0.1, 0.18), p["russet"])
    # Kennel-shed for pups (rear-left)
    body = cyl("Kennel", 0.45, 0.5, (-1.4, 0.45, -0.6), p["hide"], vertices=12)
    body.scale = (1.2, 1.0, 1.0)
    cone("KennelRoof", 0.6, 0.06, 0.25, (-1.4, 0.85, -0.6), p["hide"], vertices=12)
    antler_finial("KennelFinial", (-1.4, -0.6), 0.95, p)
    # Banner side
    cyl("BannerPole", 0.03, 1.3, (1.85, 0.75, -1.0), p["ash"], vertices=8)
    cube("Banner", (1.95, 1.15, -1.0), (0.005, 0.3, 0.18), p["umber"])


def build_tower():
    """3x3. Antler-and-bone elevated platform with ladder, antler-fenced parapet,
    fire-pot at center, bone-fetish chimes at corners."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["earth"])
    # Four corner posts rising to platform
    for j, (px, pz) in enumerate(((0.5, 0.5), (-0.5, 0.5), (0.5, -0.5), (-0.5, -0.5))):
        cyl(f"Post_{j}", 0.06, 1.8, (px, 1.0, pz), p["ash"], vertices=6)
    # Platform
    cube("Platform", (0, 1.95, 0), (0.65, 0.07, 0.65), p["ash"])
    # Antler-fenced parapet (small posts along edge)
    for j, (px, pz) in enumerate(((0.6, 0), (-0.6, 0), (0, 0.6), (0, -0.6),
                                   (0.55, 0.55), (-0.55, 0.55), (0.55, -0.55), (-0.55, -0.55))):
        cyl(f"ParapetPost_{j}", 0.025, 0.4, (px, 2.2, pz), p["bone"], vertices=6)
    # Bone-fetish chimes at corners
    for j, (cx, cz) in enumerate(((0.55, 0.55), (-0.55, 0.55), (0.55, -0.55), (-0.55, -0.55))):
        cube(f"Chime_{j}", (cx, 2.05, cz), (0.025, 0.08, 0.025), p["bone"])
    # Central fire-pot
    cyl("FirePot", 0.18, 0.1, (0, 2.08, 0), p["copper"], vertices=10)
    cyl("FirePotFire", 0.14, 0.1, (0, 2.15, 0), p["ember"], vertices=8)
    # Wooden ladder access (two rails + rungs on south face)
    cube("LadderL", (0.1, 1.0, 0.65), (0.02, 1.0, 0.015), p["ash"])
    cube("LadderR", (-0.1, 1.0, 0.65), (0.02, 1.0, 0.015), p["ash"])
    for j, ry in enumerate((0.3, 0.7, 1.1, 1.5, 1.85)):
        cube(f"Rung_{j}", (0, ry, 0.66), (0.12, 0.015, 0.005), p["ash"])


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
    print(f"[houndar] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[houndar] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()
