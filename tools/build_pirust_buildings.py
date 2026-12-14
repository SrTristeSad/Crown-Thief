"""Build the seven Pirust faction buildings as .blend files.

Per docs/factions/pirust.md:
- Rectilinear stepped terraces, flat roofs as work surfaces
- Basalt foundations + brass-inlaid sandstone walls + iron banding with VISIBLE square rivets
- Tall narrow brass-banded doors (small inspection-window at face height)
- Square recessed shuttered windows
- Hexagonal brass-clad watchtower with rotating gear-mounted cupola
- Steamworks dome (signature) with glass cylinder + brass piston
- Palette: Foundry Bronze #9a6b35 / Soot Black #2a221b / Forge Glow #d68f3a / Hammered Iron #5a5a5e

Authoring convention: (x, y_up, z_depth). Helpers swap to Blender Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "pirust"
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
        "bronze": mat("FoundryBronze", rgba("#9a6b35"), roughness=0.45, metallic=0.8),
        "soot": mat("SootBlack", rgba("#2a221b"), roughness=0.95),
        "glow": mat("ForgeGlow", rgba("#d68f3a"), roughness=0.55, emission=4.5),
        "iron": mat("HammeredIron", rgba("#5a5a5e"), roughness=0.55, metallic=0.7),
        "basalt": mat("Basalt", rgba("#2a2a2e"), roughness=0.9),
        "sandstone": mat("BrassInlaidSandstone", rgba("#a48a5c"), roughness=0.85),
        "brass": mat("HammeredBrass", rgba("#b89348"), roughness=0.4, metallic=0.85),
        "glass": mat("ForgeGlass", rgba("#e8c878", a=0.7), roughness=0.2),
    }


def rivet_row(name_prefix, start_xy, dir_xz, count, base_y, p, step=0.18):
    """Row of small iron rivet cubes."""
    sx, sz = start_xy
    dx, dz = dir_xz
    for i in range(count):
        bx = sx + dx * step * i
        bz = sz + dz * step * i
        cube(f"{name_prefix}_{i}", (bx, base_y, bz), (0.02, 0.02, 0.015), p["iron"])


def lamp_housing(name, xz, base_y, p):
    cx, cz = xz
    cube(f"{name}_post", (cx, base_y, cz), (0.04, 0.4, 0.04), p["iron"])
    cube(f"{name}_box", (cx, base_y + 0.4, cz), (0.1, 0.12, 0.1), p["brass"])
    cube(f"{name}_glow", (cx, base_y + 0.42, cz), (0.07, 0.08, 0.07), p["glow"])


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6. Vertical foundry-keep: 9 stepped terraces. Lower 3 basalt+brass, middle 3
    brass-inlaid sandstone, upper 3 iron-clad with brass plating. Rooftop forge smoke."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.15, 0), (2.7, 0.15, 2.7), p["basalt"])
    storey_h = 0.55
    base_w = 2.4
    for s in range(9):
        w = base_w * (1.0 - 0.06 * s)
        cy = 0.35 + s * storey_h
        if s < 3:
            m = p["basalt"]
        elif s < 6:
            m = p["sandstone"]
        else:
            m = p["iron"]
        cube(f"Storey_{s}", (0, cy, 0), (w, storey_h / 2, w), m)
        # Brass band at floor line
        cube(f"BrassBand_{s}", (0, cy - storey_h / 2 + 0.02, 0), (w + 0.02, 0.04, w + 0.02), p["brass"])
        # Rivet pattern on front face (south = +Z)
        rivet_row(f"Rivets_{s}", (-w * 0.7, w + 0.01), (1, 0), 8, cy, p, step=(w * 1.4) / 7)
        # Small recessed square window on the front
        if s in (1, 3, 4, 6, 7):
            cube(f"Window_{s}", (0, cy, w + 0.01), (0.12, 0.12, 0.02), p["glass"])
    # Top: continuously-tended forge with smoke
    top_y = 0.35 + 9 * storey_h
    cyl("ForgeStack", 0.2, 0.5, (0, top_y + 0.25, 0), p["iron"], vertices=10)
    cyl("ForgeGlow", 0.15, 0.05, (0, top_y + 0.05, 0), p["glow"], vertices=10)
    cyl("Smoke", 0.12, 1.0, (0, top_y + 1.0, 0), p["soot"], vertices=8)
    # Hammered-brass double doors at ground level
    cube("BrassDoorL", (-0.18, 0.7, 2.42), (0.18, 0.65, 0.025), p["brass"])
    cube("BrassDoorR", (0.18, 0.7, 2.42), (0.18, 0.65, 0.025), p["brass"])
    # Gear-sigil inlay on door center (soot-black square)
    cube("GearSigil", (0, 0.85, 2.44), (0.2, 0.2, 0.005), p["soot"])
    cyl("GearRing", 0.18, 0.005, (0, 0.85, 2.44), p["brass"], vertices=12, rotation=(math.radians(90), 0, 0))
    # Two brass lamp-housings flanking door
    lamp_housing("LampE", (0.7, 2.4), 0.4, p)
    lamp_housing("LampW", (-0.7, 2.4), 0.4, p)


def build_farm():
    """3x3. Terraced alpine plots + small brass-banded pump-house + bucket chain."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["basalt"])
    # Pump-house
    cube("PumpHouse", (-0.7, 0.4, 0), (0.35, 0.3, 0.4), p["sandstone"])
    cube("PumpHouseRoof", (-0.7, 0.75, 0), (0.4, 0.05, 0.45), p["iron"])
    # Brass banding
    cube("PumpBand", (-0.7, 0.7, 0), (0.4, 0.04, 0.43), p["brass"])
    # Brass door
    cube("PumpDoor", (-0.35, 0.35, 0), (0.015, 0.25, 0.15), p["brass"])
    # Three stepped vegetable plots
    for j, (pz, py) in enumerate(((-0.95, 0.16), (0, 0.22), (0.95, 0.28))):
        cube(f"Plot_{j}", (0.6, py, pz), (0.4, 0.04, 0.4), p["sandstone"])
        cube(f"Crops_{j}", (0.6, py + 0.05, pz), (0.35, 0.04, 0.35), p["glow"])
    # Bucket chain (line of small brass buckets)
    for j, py in enumerate((0.5, 0.65, 0.8, 0.95)):
        cube(f"Bucket_{j}", (0.0, py, -0.4), (0.06, 0.06, 0.06), p["brass"])


def build_mine():
    """3x3. Brass-fitted shaft into cliff, iron+tin pig stacks, ventilation fan."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["basalt"])
    # Cliff face at -Z
    cube("CliffFace", (0, 0.85, -1.0), (1.4, 0.75, 0.3), p["basalt"])
    # Brass-fitted shaft frame
    cube("ShaftFrame", (0, 0.7, -0.7), (0.65, 0.55, 0.1), p["brass"])
    cube("ShaftOpening", (0, 0.65, -0.65), (0.55, 0.45, 0.05), p["soot"])
    # Iron rivets framing the shaft
    rivet_row("ShaftRivetT", (-0.55, -0.66), (1, 0), 6, 0.95, p, step=0.22)
    rivet_row("ShaftRivetB", (-0.55, -0.66), (1, 0), 6, 0.32, p, step=0.22)
    # Ventilation fan (hand-cranked helical) on the cliff above shaft
    cyl("FanHub", 0.08, 0.04, (0, 1.2, -0.85), p["brass"], vertices=10)
    for j, ang_deg in enumerate((0, 60, 120, 180, 240, 300)):
        ang = math.radians(ang_deg)
        bx = 0.18 * math.cos(ang)
        by = 1.2 + 0.18 * math.sin(ang)
        cube(f"FanBlade_{j}", (bx, by, -0.84), (0.04, 0.04, 0.015), p["brass"], rotation=(0, 0, ang))
    # Iron-pig stacks
    cube("IronPigs", (0.85, 0.3, 0.5), (0.18, 0.18, 0.18), p["iron"])
    cube("IronPigs_top", (0.85, 0.5, 0.5), (0.13, 0.1, 0.13), p["iron"])
    # Tin-pigs (slightly brighter)
    cube("TinPigs", (-0.85, 0.3, 0.5), (0.18, 0.18, 0.18), p["sandstone"])
    # Waste-tip
    cone("WasteTip", 0.4, 0.0, 0.35, (1.05, 0.275, 1.05), p["soot"], vertices=10)


def build_barracks():
    """4x4. Two-storey brass-banded sandstone hall, flat roof, weapon racks outside,
    gear-rune inscription above door."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Ground storey
    cube("Floor1", (0, 0.7, 0), (1.75, 0.55, 1.75), p["sandstone"])
    # Brass band between floors
    cube("BrassBand1", (0, 1.27, 0), (1.78, 0.05, 1.78), p["brass"])
    # Upper storey
    cube("Floor2", (0, 1.85, 0), (1.7, 0.5, 1.7), p["sandstone"])
    # Brass band at top
    cube("BrassBand2", (0, 2.4, 0), (1.74, 0.05, 1.74), p["brass"])
    # Flat iron roof
    cube("Roof", (0, 2.5, 0), (1.78, 0.08, 1.78), p["iron"])
    # Rivets along front face
    rivet_row("RivetsF1", (-1.5, 1.76), (1, 0), 12, 0.85, p, step=0.27)
    rivet_row("RivetsF2", (-1.5, 1.76), (1, 0), 12, 2.0, p, step=0.27)
    # Tall narrow brass-banded door
    cube("Door", (0, 0.65, 1.78), (0.22, 0.55, 0.02), p["brass"])
    # Inspection window in door at face height
    cube("InspectionWindow", (0, 0.95, 1.79), (0.06, 0.04, 0.005), p["glass"])
    # Gear-rune inscription panel above door
    cube("GearRune", (0, 1.35, 1.79), (0.4, 0.12, 0.005), p["soot"])
    cyl("GearMark", 0.06, 0.005, (0, 1.35, 1.795), p["brass"], vertices=8, rotation=(math.radians(90), 0, 0))
    # Square recessed window with brass shutters (sides)
    for sx in (-1.4, 1.4):
        cube(f"Window_{sx}", (sx, 0.85, 1.76), (0.18, 0.18, 0.02), p["glass"])
        cube(f"Shutter_{sx}", (sx, 0.85, 1.785), (0.2, 0.18, 0.005), p["brass"])
    # Weapon rack outside with rectangular shields + steel hammers
    cube("RackPlate", (1.85, 0.55, 0), (0.04, 0.45, 0.6), p["iron"])
    cube("Shield1", (1.9, 0.7, -0.3), (0.005, 0.18, 0.13), p["iron"])
    cube("Shield2", (1.9, 0.7, 0.0), (0.005, 0.18, 0.13), p["iron"])
    cube("Shield3", (1.9, 0.7, 0.3), (0.005, 0.18, 0.13), p["iron"])
    # Brass lamp housings flanking door
    lamp_housing("LampE", (0.65, 1.85), 0.35, p)
    lamp_housing("LampW", (-0.65, 1.85), 0.35, p)


def build_archery():
    """4x4. Mill-hall housing crank-bowyer workbenches + mechanical bolt-fletching
    machine powered by small water wheel; 8 target butts in a fan outside."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Mill-hall body
    cube("MillHall", (0, 0.7, -0.4), (1.5, 0.55, 1.2), p["sandstone"])
    cube("HallBrassBand", (0, 1.27, -0.4), (1.55, 0.04, 1.25), p["brass"])
    cube("HallRoof", (0, 1.4, -0.4), (1.6, 0.08, 1.3), p["iron"])
    rivet_row("HallRivets", (-1.3, 0.81), (1, 0), 10, 0.85, p, step=0.28)
    # Water wheel beside the hall
    cyl("WaterWheel", 0.45, 0.1, (1.7, 0.7, -0.4), p["iron"], vertices=14, rotation=(0, 0, math.radians(90)))
    cyl("WheelHub", 0.08, 0.12, (1.7, 0.7, -0.4), p["brass"], vertices=10, rotation=(0, 0, math.radians(90)))
    # Wheel spokes
    for j, ang_deg in enumerate((0, 60, 120, 180, 240, 300)):
        ang = math.radians(ang_deg)
        bx = 1.7 + 0.0
        by = 0.7 + 0.3 * math.sin(ang)
        bz = -0.4 + 0.3 * math.cos(ang)
        cube(f"WheelPaddle_{j}", (bx, by, bz), (0.05, 0.06, 0.06), p["iron"])
    # Brass door at front
    cube("Door", (0, 0.65, 0.83), (0.22, 0.55, 0.02), p["brass"])
    # 8 target butts in a fan on +Z side
    for j, ang_deg in enumerate((-50, -36, -22, -8, 8, 22, 36, 50)):
        ang = math.radians(ang_deg)
        r = 1.6
        bx = r * math.sin(ang)
        bz = r * math.cos(ang)
        cube(f"TargetButt_{j}", (bx, 0.4, bz + 0.3), (0.1, 0.25, 0.04), p["iron"])
        # Distance marker stone at each butt's foot
        cube(f"DistMarker_{j}", (bx, 0.18, bz + 0.2), (0.05, 0.08, 0.05), p["basalt"])


def build_stable():
    """4x4. Walker-shed with 6 brass-banded bay doors, brass-piped steam line on roof."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Long shed body
    cube("Shed", (0, 0.8, 0), (1.8, 0.65, 1.5), p["sandstone"])
    cube("ShedBrassBand", (0, 1.45, 0), (1.85, 0.04, 1.55), p["brass"])
    cube("ShedRoof", (0, 1.55, 0), (1.85, 0.08, 1.55), p["iron"])
    # 6 tall rectangular brass-banded bay doors on front
    for j, sx in enumerate((-1.5, -0.9, -0.3, 0.3, 0.9, 1.5)):
        cube(f"BayDoor_{j}", (sx, 0.75, 1.51), (0.22, 0.6, 0.02), p["brass"])
        cube(f"BayBand_{j}", (sx, 0.95, 1.515), (0.22, 0.04, 0.005), p["iron"])
    # Brass-piped steam line on roof
    cyl("SteamLine", 0.05, 1.7, (0, 1.7, 0), p["brass"], vertices=8, rotation=(0, 0, math.radians(90)))
    # Branches at intervals
    for j, sx in enumerate((-1.3, -0.5, 0.5, 1.3)):
        cyl(f"SteamBranch_{j}", 0.03, 0.3, (sx, 1.7, 0.4), p["brass"], vertices=6)
        cyl(f"SteamValve_{j}", 0.05, 0.06, (sx, 1.7, 0.6), p["brass"], vertices=8)
    # Rivets along the band
    rivet_row("BandRivets", (-1.6, 1.55), (1, 0), 12, 1.45, p, step=0.29)


def build_tower():
    """3x3. Hexagonal brass-clad tower with rotating gear-mounted observation cupola."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["basalt"])
    # Hexagonal shaft (6-vert cylinder)
    cyl("Shaft", 0.6, 3.0, (0, 1.7, 0), p["sandstone"], vertices=6)
    # Brass cladding plates at intervals (visible bands)
    for fy in (0.7, 1.3, 1.9, 2.5):
        cyl(f"BrassBand_{fy:.1f}", 0.62, 0.05, (0, fy, 0), p["brass"], vertices=6)
    # Rivet rings — small cubes around each band
    for fy in (0.7, 1.3, 1.9, 2.5):
        for ang_deg in (0, 60, 120, 180, 240, 300):
            ang = math.radians(ang_deg)
            bx = 0.61 * math.cos(ang)
            bz = 0.61 * math.sin(ang)
            cube(f"Rivet_{fy:.1f}_{ang_deg}", (bx, fy, bz), (0.02, 0.02, 0.02), p["iron"])
    # Cupola gear base on top
    cyl("CupolaGear", 0.7, 0.08, (0, 3.25, 0), p["brass"], vertices=18)
    # Observation cupola (rotating)
    cyl("Cupola", 0.4, 0.4, (0, 3.55, 0), p["iron"], vertices=8)
    # Small windows in cupola
    for ang_deg in (0, 90, 180, 270):
        ang = math.radians(ang_deg)
        bx = 0.42 * math.cos(ang)
        bz = 0.42 * math.sin(ang)
        cube(f"CupolaWindow_{ang_deg}", (bx, 3.55, bz), (0.06, 0.12, 0.015), p["glass"])
    # Brass dome cap
    cone("CupolaCap", 0.42, 0.0, 0.25, (0, 3.88, 0), p["brass"], vertices=12)
    # Door at base
    cube("Door", (0, 0.55, 0.62), (0.18, 0.4, 0.02), p["brass"])
    cube("InspectionWindow", (0, 0.85, 0.63), (0.05, 0.04, 0.005), p["glass"])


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
    print(f"[pirust] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[pirust] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()
