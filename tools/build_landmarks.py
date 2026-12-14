"""Build the six missing capital landmark models and save them as .blend files.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_landmarks.py

Covers the capitals that have no landmark model yet (ulpian_castle and
daorson_keep already exist):

  verdant  -> lothenor_grove    Chain of grove-villages, Heart-Grove council ring
  ashen    -> velkun_cone       City in a collapsed volcano cone, tiered crater wall
  sahanar  -> idrisar_oasis     Walled oasis garden city at a desert spring
  granmar  -> edorath_cirque    Standing-stone citadel carved into a glacial cirque wall
  pirust   -> skadar_face       Vertical city carved into a mountain face, nine foundry levels
  houndar  -> maugrad_waystone  Wood-and-hide neutral waystone settlement, no walls

Lore sources: docs/Game.md section 4.3, docs/factions/<id>.md sections 1-4.
Style/scale reference: assets/factions/dardanor/landmarks/ulpian_castle.blend
(~44 x 36 x 30 m, ~1.2k tris) and tools/build_daorson_keep.py conventions:
world Z-up coordinates, simple Principled materials, low-vertex primitives,
emission ONLY for grounded fire/forge/vent glow (no magic glow).
"""
from __future__ import annotations

import math
import os
import sys

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def rgba(hex_str: str, a: float = 1.0):
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0, a)


def make_material(name: str, color, roughness: float = 0.9, metallic: float = 0.0, emission_strength: float = 0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        return mat
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_strength > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_cylinder(name, radius, depth, location=(0, 0, 0), rotation=(0, 0, 0), vertices=16, material=None):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=location, rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def add_cone(name, radius1, radius2, depth, location=(0, 0, 0), rotation=(0, 0, 0), vertices=16, material=None):
    bpy.ops.mesh.primitive_cone_add(radius1=radius1, radius2=radius2, depth=depth, location=location, rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def add_cube(name, size, location=(0, 0, 0), scale=(1, 1, 1), rotation=(0, 0, 0), material=None):
    bpy.ops.mesh.primitive_cube_add(size=size, location=location, rotation=rotation)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = scale
    if material:
        obj.data.materials.append(material)
    return obj


def add_half_dome(name, radius, location=(0, 0, 0), scale=(1, 1, 1), segments=12, rings=6, material=None):
    """Low-poly dome: a UV sphere sunk halfway into the ground plane of `location`."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=location, segments=segments, ring_count=rings)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = scale
    if material:
        obj.data.materials.append(material)
    return obj


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block, do_unlink=True)
    for block in list(bpy.data.meshes):
        bpy.data.meshes.remove(block, do_unlink=True)


# -----------------------------------------------------------------------------
# Verdant — Lothenor (chain of grove-villages, Heart-Grove council ring)
# Palette: moss #3f6234, amber #c98c2e, bark #5a3e1a, slate #5a6a64
# Silhouette: round canopy mounds in a loose ring, one dominant Heart-Grove oak.
# -----------------------------------------------------------------------------
def build_lothenor_grove():
    moss = make_material("MossCanopy", rgba("#3f6234"), roughness=1.0)
    amber = make_material("AmberBanner", rgba("#c98c2e"), roughness=0.8)
    bark = make_material("BarkBrown", rgba("#5a3e1a"), roughness=0.95)
    slate = make_material("SlateStone", rgba("#5a6a64"), roughness=0.9)
    loam = make_material("ForestLoam", rgba("#33402a"), roughness=1.0)
    thatch = make_material("BarkShingle", rgba("#6e5024"), roughness=1.0)

    # Forest floor mound
    add_cylinder("GroveFloor", radius=20.0, depth=1.6, location=(0, 0, 0.8), vertices=28, material=loam)

    # Heart-Grove: one dominant living oak at the center
    add_cylinder("HeartOakTrunk", radius=1.6, depth=10.0, location=(0, 0, 6.0), vertices=12, material=bark)
    add_cone("HeartOakCanopyLow", radius1=9.0, radius2=4.5, depth=7.0, location=(0, 0, 13.0), vertices=14, material=moss)
    add_cone("HeartOakCanopyTop", radius1=5.5, radius2=0.8, depth=8.0, location=(0, 0, 20.0), vertices=14, material=moss)

    # Council ring under the Heart-Grove: circle of slate seat-stones
    for i in range(10):
        a = 2 * math.pi * i / 10
        add_cube(f"CouncilStone_{i:02d}", size=1.0, location=(4.6 * math.cos(a), 4.6 * math.sin(a), 1.9),
                 scale=(0.5, 0.5, 0.7), rotation=(0, 0, a), material=slate)

    # Chain of grove-villages: three grown longhouses with their own oaks,
    # spaced around the Heart-Grove and linked by walking-paths.
    village_angles = (math.radians(20), math.radians(140), math.radians(255))
    for vi, a in enumerate(village_angles):
        vx, vy = 13.0 * math.cos(a), 13.0 * math.sin(a)
        # Grown longhouse: rounded body + bark-shingle ridge roof
        add_cube(f"Longhouse_{vi}", size=2.0, location=(vx, vy, 2.7), scale=(3.2, 1.8, 1.1),
                 rotation=(0, 0, a), material=thatch)
        add_cone(f"LonghouseRoof_{vi}", radius1=2.4, radius2=0.4, depth=2.4, location=(vx, vy, 5.0),
                 rotation=(0, 0, a), vertices=8, material=moss)
        # Living-oak corner trees (signature: buildings grown around trunks)
        for ti, off in enumerate((-3.0, 3.0)):
            tx = vx + off * math.cos(a)
            ty = vy + off * math.sin(a)
            add_cylinder(f"VillageOak_{vi}_{ti}", radius=0.7, depth=7.0, location=(tx, ty, 5.1), vertices=10, material=bark)
            add_cone(f"VillageCanopy_{vi}_{ti}", radius1=3.4, radius2=0.5, depth=6.0, location=(tx, ty, 11.6), vertices=10, material=moss)
        # Inner Path: low flat walkway back toward the Heart-Grove
        px, py = 8.6 * math.cos(a), 8.6 * math.sin(a)
        add_cube(f"InnerPath_{vi}", size=2.0, location=(px, py, 1.62), scale=(3.4, 0.7, 0.06),
                 rotation=(0, 0, a), material=slate)

    # Amber banner on the Heart-Grove trunk (faction charge color)
    add_cylinder("BannerPole", radius=0.09, depth=7.0, location=(2.4, -1.4, 7.0), vertices=6, material=bark)
    add_cube("Banner", size=2.0, location=(2.8, -1.4, 9.2), scale=(0.04, 0.45, 1.0), material=amber)


# -----------------------------------------------------------------------------
# Ashen — Velkun (city in the partly collapsed cone of an extinct volcano)
# Palette: violet #5a2f6e, bone #cbc4b4, ember #a14a2c, ash #6e6068
# Silhouette: jagged crater rim, lower on the collapsed south arc, tiered
# bone-cream courses climbing the inner wall, slow gas vents on the floor.
# -----------------------------------------------------------------------------
def build_velkun_cone():
    violet = make_material("MourningViolet", rgba("#5a2f6e"), roughness=0.85)
    bone = make_material("BoneCream", rgba("#cbc4b4"), roughness=0.85)
    ember = make_material("EmberVent", rgba("#a14a2c"), roughness=0.6, emission_strength=3.0)
    ash = make_material("AshGrey", rgba("#6e6068"), roughness=1.0)
    basalt = make_material("CraterBasalt", rgba("#3a3138"), roughness=1.0)

    # Volcanic base slope
    add_cone("ConeBase", radius1=21.0, radius2=15.0, depth=5.0, location=(0, 0, 2.5), vertices=26, material=basalt)
    # Crater floor: still ash-covered burial field
    add_cylinder("CraterFloor", radius=13.5, depth=0.8, location=(0, 0, 5.2), vertices=26, material=ash)

    # Crater rim built from segments; the south arc (collapsed side) is lower
    # or missing entirely, giving the broken-cone silhouette.
    seg_count = 18
    rim_r = 13.8
    for i in range(seg_count):
        a = 2 * math.pi * i / seg_count
        # South = -Y (a around 1.5*pi). Collapse: skip the two centre-south
        # segments, halve the height of their neighbours.
        frac = abs(a - 1.5 * math.pi)
        if frac < 0.36:
            continue
        height = 14.0 if frac > 0.95 else 6.5
        x, y = rim_r * math.cos(a), rim_r * math.sin(a)
        add_cube(f"RimSeg_{i:02d}", size=2.0, location=(x, y, 5.0 + height / 2.0),
                 scale=(1.6, 2.6, height / 2.0), rotation=(0, 0, a + math.pi / 2), material=basalt)

    # Tiered bone-cream courses climbing the inside of the crater wall
    # (three tiers, only on the intact north/east/west arcs).
    for tier in range(3):
        tier_r = 11.6 - tier * 1.7
        tier_z = 7.0 + tier * 3.2
        houses = 9 - tier * 2
        for i in range(houses):
            a = math.pi * (0.15 + 0.7 * i / max(houses - 1, 1)) + math.pi * 0.0  # north-facing arc
            a = math.radians(25) + (math.radians(130) * i / max(houses - 1, 1))
            x, y = tier_r * math.cos(a), tier_r * math.sin(a)
            add_cube(f"Tier{tier}_House_{i:02d}", size=2.0, location=(x, y, tier_z),
                     scale=(1.1, 0.9, 1.0), rotation=(0, 0, a), material=bone)

    # Funerary-house hall on the top tier — vertical silhouette, violet banner
    add_cube("HighHall", size=2.0, location=(0, 9.0, 13.0), scale=(2.0, 1.4, 3.2), material=bone)
    add_cone("HighHallRoof", radius1=2.4, radius2=0.2, depth=3.0, location=(0, 9.0, 17.7), vertices=8, material=basalt)
    add_cylinder("HallBannerPole", radius=0.09, depth=6.0, location=(2.2, 9.0, 16.0), vertices=6, material=basalt)
    add_cube("HallBanner", size=2.0, location=(2.6, 9.0, 17.6), scale=(0.04, 0.45, 1.1), material=violet)

    # Slow gas vents on the crater floor (grounded ember glow, two centuries lit)
    for vi, (vx, vy) in enumerate(((-4.5, 2.0), (3.5, -3.0), (1.0, 5.5), (-2.0, -5.0))):
        add_cylinder(f"VentRing_{vi}", radius=0.9, depth=0.5, location=(vx, vy, 5.8), vertices=10, material=basalt)
        add_cylinder(f"VentGlow_{vi}", radius=0.55, depth=0.45, location=(vx, vy, 6.0), vertices=8, material=ember)

    # Burial field markers (bone fetter-stones) scattered on the ash floor
    for i in range(8):
        a = 2 * math.pi * i / 8 + 0.4
        r = 7.5
        add_cube(f"BurialStone_{i:02d}", size=1.0, location=(r * math.cos(a), r * math.sin(a), 5.95),
                 scale=(0.3, 0.18, 0.55), rotation=(0, 0, a), material=bone)


# -----------------------------------------------------------------------------
# Sahanar — Idrisar (walled oasis garden city at the desert's largest spring)
# Palette: bronze #c79b3d, indigo #314287, rose #bd6a4a, pale salt #dccea4
# Silhouette: low circular wall, date-palm crowns above it, central pool.
# -----------------------------------------------------------------------------
def build_idrisar_oasis():
    bronze = make_material("SunBronze", rgba("#c79b3d"), roughness=0.8)
    indigo = make_material("IndigoWater", rgba("#314287"), roughness=0.25)
    rose = make_material("RoseStone", rgba("#bd6a4a"), roughness=0.9)
    salt = make_material("PaleSaltWall", rgba("#dccea4"), roughness=0.9)
    sand = make_material("DesertSand", rgba("#d2b078"), roughness=1.0)
    palm_g = make_material("PalmFrond", rgba("#5a7a36"), roughness=1.0)
    palm_t = make_material("PalmTrunk", rgba("#8a6a44"), roughness=0.95)

    # Sand apron
    add_cylinder("SandApron", radius=19.5, depth=1.2, location=(0, 0, 0.6), vertices=28, material=sand)

    # Circular whitewashed wall — ring of segments with a south gate opening
    seg_count = 20
    wall_r = 14.0
    for i in range(seg_count):
        a = 2 * math.pi * i / seg_count
        if abs(a - 1.5 * math.pi) < 0.30:  # south gate
            continue
        x, y = wall_r * math.cos(a), wall_r * math.sin(a)
        add_cube(f"WallSeg_{i:02d}", size=2.0, location=(x, y, 3.3), scale=(0.7, 2.3, 2.1),
                 rotation=(0, 0, a + math.pi / 2), material=salt)
    # Rose-stone gate towers flanking the opening, indigo-trimmed arch beam
    for j, gx in enumerate((-3.4, 3.4)):
        add_cylinder(f"GateTower_{j}", radius=1.5, depth=7.5, location=(gx, -13.6, 4.95), vertices=12, material=rose)
        add_half_dome(f"GateDome_{j}", radius=1.6, location=(gx, -13.6, 8.7), segments=10, rings=5, material=salt)
    add_cube("GateBeam", size=2.0, location=(0, -13.6, 6.6), scale=(1.9, 0.5, 0.35), material=indigo)

    # Central reflecting pool (council pool) with rose-stone rim
    add_cylinder("PoolRim", radius=4.6, depth=0.7, location=(0, 0, 1.55), vertices=20, material=rose)
    add_cylinder("PoolWater", radius=4.0, depth=0.5, location=(0, 0, 1.75), vertices=20, material=indigo)

    # Low domed clay homes between pool and wall
    for i in range(8):
        a = 2 * math.pi * i / 8 + 0.25
        r = 9.0
        x, y = r * math.cos(a), r * math.sin(a)
        add_cube(f"ClayHome_{i:02d}", size=2.0, location=(x, y, 2.1), scale=(1.5, 1.2, 0.9),
                 rotation=(0, 0, a), material=salt)
        add_half_dome(f"HomeDome_{i:02d}", radius=1.35, location=(x, y, 3.0), segments=10, rings=5, material=rose)

    # Date palms rising above the wall line (the read at minimap zoom)
    palm_spots = ((-6.0, 4.5), (6.5, 3.5), (-3.5, -7.0), (4.0, -6.5), (0.5, 7.5), (-8.5, -2.0), (8.0, -1.5))
    for pi, (px, py) in enumerate(palm_spots):
        h = 9.0 + (pi % 3) * 1.6
        add_cylinder(f"PalmTrunk_{pi}", radius=0.32, depth=h, location=(px, py, 1.2 + h / 2.0), vertices=8, material=palm_t)
        add_cone(f"PalmCrown_{pi}", radius1=2.6, radius2=0.15, depth=2.0, location=(px, py, 1.2 + h + 0.9),
                 rotation=(math.pi, 0, 0), vertices=9, material=palm_g)

    # Sun-bronze banners on the gate towers
    for j, gx in enumerate((-3.4, 3.4)):
        add_cylinder(f"BannerPole_{j}", radius=0.08, depth=4.5, location=(gx, -13.6, 11.0), vertices=6, material=palm_t)
        add_cube(f"Banner_{j}", size=2.0, location=(gx + 0.4, -13.6, 12.2), scale=(0.04, 0.4, 0.95), material=bronze)


# -----------------------------------------------------------------------------
# Granmar — Edorath (standing-stone citadel carved into a glacial cirque wall)
# Palette: glacier white #dceaf2, slate cliff #3a4858, copper #a87852, stone #7a808a
# Silhouette: tall curved cliff arc with tiered carved doors, standing-stone
# Stonespeak ring on the ice field in front. Buildings are carved IN, not built up.
# -----------------------------------------------------------------------------
def build_edorath_cirque():
    ice = make_material("GlacierIce", rgba("#dceaf2"), roughness=0.55)
    cliff = make_material("SlateCliff", rgba("#3a4858"), roughness=0.95)
    copper = make_material("HearthCopper", rgba("#a87852"), roughness=0.55, metallic=0.5, emission_strength=1.5)
    stone = make_material("StoneGrey", rgba("#7a808a"), roughness=0.95)
    dark = make_material("CarvedDoor", rgba("#1e2630"), roughness=1.0)

    # Ice field floor of the cirque
    add_cylinder("IceField", radius=20.0, depth=1.4, location=(0, 0, 0.7), vertices=28, material=ice)

    # Cirque cliff: a tall arc of slate segments across the north half
    seg_count = 9
    cliff_r = 14.5
    for i in range(seg_count):
        a = math.radians(20) + math.radians(140) * i / (seg_count - 1)
        x, y = cliff_r * math.cos(a), cliff_r * math.sin(a)
        h = 24.0 + 4.0 * math.sin(math.pi * i / (seg_count - 1))  # crest in the middle
        add_cube(f"CliffSeg_{i:02d}", size=2.0, location=(x, y, 1.4 + h / 2.0),
                 scale=(2.9, 3.2, h / 2.0), rotation=(0, 0, a + math.pi / 2), material=cliff)
    # Snow cap along the cliff crest
    for i in range(seg_count):
        a = math.radians(20) + math.radians(140) * i / (seg_count - 1)
        x, y = cliff_r * math.cos(a), cliff_r * math.sin(a)
        h = 24.0 + 4.0 * math.sin(math.pi * i / (seg_count - 1))
        add_cube(f"SnowCap_{i:02d}", size=2.0, location=(x, y, 1.4 + h + 0.6),
                 scale=(3.0, 3.3, 0.6), rotation=(0, 0, a + math.pi / 2), material=ice)

    # Tiers of carved doors and windows on the inner cliff face (vertical city)
    for tier in range(4):
        tz = 4.5 + tier * 5.0
        doors = 7 - tier
        for i in range(doors):
            a = math.radians(35) + math.radians(110) * i / max(doors - 1, 1)
            r = cliff_r - 3.3
            x, y = r * math.cos(a), r * math.sin(a)
            add_cube(f"Tier{tier}_Door_{i:02d}", size=2.0, location=(x, y, tz),
                     scale=(0.55, 0.25, 0.95), rotation=(0, 0, a + math.pi / 2), material=dark)
            # Copper brazier glow beside every second opening (hearth light, grounded)
            if i % 2 == 0:
                add_cube(f"Tier{tier}_Brazier_{i:02d}", size=1.0, location=(x + 0.9 * math.cos(a + math.pi / 2),
                         y + 0.9 * math.sin(a + math.pi / 2), tz - 0.4),
                         scale=(0.22, 0.22, 0.22), material=copper)
        # Tier ledge walkway carved along the face
        mid_a = math.radians(90)
        add_cube(f"Tier{tier}_Ledge", size=2.0, location=(0, (cliff_r - 3.0) * math.sin(mid_a) - 0.4, tz - 1.4),
                 scale=(7.0 - tier * 1.2, 0.55, 0.18), material=stone)

    # Great gate at the cliff base
    add_cube("GreatGate", size=2.0, location=(0, 10.6, 3.4), scale=(1.7, 0.5, 2.4), material=dark)
    add_cube("GateLintel", size=2.0, location=(0, 10.4, 6.2), scale=(2.3, 0.7, 0.5), material=stone)

    # Stonespeak: standing-stone amphitheatre ring on the ice field
    for i in range(11):
        a = 2 * math.pi * i / 11
        r = 6.5
        h = 3.4 if i % 3 else 4.6  # a few taller speaker-stones
        add_cube(f"StandingStone_{i:02d}", size=2.0, location=(r * math.cos(a), r * math.sin(a) - 4.0, 1.4 + h / 2.0),
                 scale=(0.55, 0.35, h / 2.0), rotation=(0, 0, a), material=stone)

    # Slate banner with glacier-white field on the gate
    add_cylinder("BannerPole", radius=0.09, depth=6.0, location=(3.0, 9.6, 6.0), vertices=6, material=stone)
    add_cube("Banner", size=2.0, location=(3.4, 9.6, 7.6), scale=(0.04, 0.45, 1.0), material=ice)


# -----------------------------------------------------------------------------
# Pirust — Skadar (vertical city carved into a mountain face, nine levels)
# Palette: bronze #9a6b35, soot #2a221b, forge glow #d68f3a, iron #5a5a5e
# Silhouette: one tall mountain slab with nine stacked carved levels on the
# east face, brass lift line, mirror deck at the summit.
# -----------------------------------------------------------------------------
def build_skadar_face():
    bronze = make_material("FoundryBronze", rgba("#9a6b35"), roughness=0.5, metallic=0.7)
    soot = make_material("SootBlack", rgba("#2a221b"), roughness=1.0)
    glow = make_material("ForgeGlow", rgba("#d68f3a"), roughness=0.5, emission_strength=3.5)
    iron = make_material("HammeredIron", rgba("#5a5a5e"), roughness=0.7, metallic=0.5)
    rock = make_material("SpineGranite", rgba("#4e4a46"), roughness=1.0)

    # Rock apron / scree base
    add_cylinder("ScreeBase", radius=15.0, depth=2.0, location=(0, 0, 1.0), vertices=24, material=rock)

    # The Spine peak: tall tapered massif (the city is carved into its +Y face)
    add_cone("Peak", radius1=12.0, radius2=2.4, depth=30.0, location=(0, 0, 17.0), vertices=14, material=rock)
    add_cone("PeakCap", radius1=2.8, radius2=0.0, depth=4.0, location=(0, 0, 33.5), vertices=10, material=iron)

    # Nine carved levels stacked up the east face (+Y): ledge + openings.
    # Lower levels are foundry (more glow), upper are halls/dormitories.
    for lvl in range(9):
        lz = 3.6 + lvl * 3.1
        # Face of the cone at this height (radius shrinks as we climb)
        face_r = 12.0 - (12.0 - 2.4) * ((lz - 2.0) / 30.0)
        ly = face_r - 0.2
        w = max(2.2, face_r * 0.62)
        # Carved gallery ledge
        add_cube(f"Level{lvl}_Ledge", size=2.0, location=(0, ly + 0.7, lz - 1.0),
                 scale=(w, 0.8, 0.22), material=iron)
        # Gallery facade band (soot-stained worked stone)
        add_cube(f"Level{lvl}_Facade", size=2.0, location=(0, ly, lz),
                 scale=(w, 0.45, 1.1), material=soot)
        # Window/forge openings along the band
        openings = max(2, int(w))
        for o in range(openings):
            ox = -w + (2 * w) * (o + 0.5) / openings
            m = glow if lvl < 4 else bronze  # foundry glow low, bronze fittings high
            add_cube(f"Level{lvl}_Open_{o}", size=2.0, location=(ox, ly + 0.42, lz + 0.1),
                     scale=(0.32, 0.1, 0.5), material=m)

    # Brass counterweight lift: two rails + cab on the face centreline
    add_cube("LiftRailE", size=2.0, location=(1.0, 12.2, 16.0), scale=(0.12, 0.12, 14.0), material=bronze)
    add_cube("LiftRailW", size=2.0, location=(-1.0, 12.2, 16.0), scale=(0.12, 0.12, 14.0), material=bronze)
    add_cube("LiftCab", size=2.0, location=(0, 12.4, 9.0), scale=(0.9, 0.55, 1.0), material=bronze)
    add_cube("Counterweight", size=2.0, location=(0, 12.4, 24.0), scale=(0.5, 0.35, 0.7), material=iron)

    # Mirror deck at the summit: open-air angled bronze panels for alloy runs
    add_cylinder("MirrorDeck", radius=3.4, depth=0.5, location=(0, 0, 32.0), vertices=12, material=iron)
    for i in range(4):
        a = 2 * math.pi * i / 4 + math.pi / 4
        add_cube(f"Mirror_{i}", size=2.0, location=(2.2 * math.cos(a), 2.2 * math.sin(a), 32.9),
                 scale=(0.8, 0.06, 0.55), rotation=(math.radians(35), 0, a), material=bronze)

    # Foundry chimneys venting from the lower levels
    for ci, (cx, cz) in enumerate(((-5.0, 9.0), (5.5, 8.0))):
        add_cylinder(f"Chimney_{ci}", radius=0.45, depth=6.0, location=(cx, 8.0, cz), vertices=8, material=soot)
        add_cylinder(f"ChimneyMouth_{ci}", radius=0.5, depth=0.4, location=(cx, 8.0, cz + 3.1), vertices=8, material=glow)

    # Guild banner: foundry bronze field at the main (third) level
    add_cylinder("BannerPole", radius=0.09, depth=5.0, location=(3.2, 11.4, 12.5), vertices=6, material=iron)
    add_cube("Banner", size=2.0, location=(3.6, 11.4, 13.8), scale=(0.04, 0.4, 0.95), material=bronze)


# -----------------------------------------------------------------------------
# Houndar — Maugrad (wood-and-hide neutral waystone settlement, no walls)
# Palette: umber #7a4a2a, ochre #c89c4a, russet #9a4a2c, bone grey #9a907e
# Silhouette: one great waystone over a spring, loose ring of hide lodges and
# clan totems. Open ground — explicitly no capital walls.
# -----------------------------------------------------------------------------
def build_maugrad_waystone():
    umber = make_material("UmberHide", rgba("#7a4a2a"), roughness=1.0)
    ochre = make_material("OchrePaint", rgba("#c89c4a"), roughness=0.85)
    russet = make_material("PeltRusset", rgba("#9a4a2c"), roughness=1.0)
    bonegrey = make_material("BoneGreyStone", rgba("#9a907e"), roughness=0.95)
    timber = make_material("WeatheredOak", rgba("#5e4628"), roughness=0.95)
    water = make_material("SpringWater", rgba("#3e5a66"), roughness=0.25)
    earth = make_material("TrampledEarth", rgba("#6a5538"), roughness=1.0)

    # Open trampled ground — no walls, by Houndar principle
    add_cylinder("Ground", radius=19.0, depth=1.2, location=(0, 0, 0.6), vertices=28, material=earth)

    # The old spring at the centre, ringed in bone-grey stone
    add_cylinder("SpringRim", radius=3.2, depth=0.7, location=(0, 0, 1.5), vertices=16, material=bonegrey)
    add_cylinder("SpringWater", radius=2.6, depth=0.5, location=(0, 0, 1.7), vertices=16, material=water)

    # The Waystone: one great leaning monolith beside the spring — THE landmark
    add_cube("Waystone", size=2.0, location=(0, 4.2, 8.0), scale=(1.6, 1.0, 6.6),
             rotation=(math.radians(-7), 0, math.radians(12)), material=bonegrey)
    # Ochre clan-marks painted up the stone face
    for i in range(4):
        add_cube(f"ClanMark_{i}", size=2.0, location=(0.2 - 0.6 * math.sin(i), 3.05 - i * 0.16, 4.0 + i * 2.4),
                 scale=(0.42, 0.06, 0.42), rotation=(math.radians(-7), 0, math.radians(12)), material=ochre)

    # Hearing-circle of log seats around the spring (disputes heard here)
    for i in range(9):
        a = 2 * math.pi * i / 9 + 0.3
        r = 5.6
        add_cylinder(f"LogSeat_{i:02d}", radius=0.4, depth=2.2, location=(r * math.cos(a), r * math.sin(a), 1.55),
                     rotation=(0, math.pi / 2, a + math.pi / 2), vertices=8, material=timber)

    # Loose ring of wood-and-hide lodges (tipi-form cones, umber and russet)
    lodge_spots = ((11.5, 35), (12.5, 95), (11.0, 160), (12.0, 215), (11.5, 275), (12.5, 325))
    for li, (r, deg) in enumerate(lodge_spots):
        a = math.radians(deg)
        x, y = r * math.cos(a), r * math.sin(a)
        skin = umber if li % 2 == 0 else russet
        add_cone(f"Lodge_{li}", radius1=3.0, radius2=0.25, depth=5.5, location=(x, y, 3.95), vertices=10, material=skin)
        # Crossed pole tips above the smoke hole
        add_cylinder(f"LodgePoleA_{li}", radius=0.08, depth=2.2, location=(x, y, 7.0),
                     rotation=(math.radians(18), 0, a), vertices=6, material=timber)
        add_cylinder(f"LodgePoleB_{li}", radius=0.08, depth=2.2, location=(x, y, 7.0),
                     rotation=(math.radians(-18), 0, a), vertices=6, material=timber)

    # Long hearing-hall: low wood-and-hide longhouse north of the spring
    add_cube("HearingHall", size=2.0, location=(0, -10.5, 2.6), scale=(4.2, 2.0, 1.2), material=timber)
    add_cone("HallRoof", radius1=3.0, radius2=0.5, depth=2.6, location=(0, -10.5, 5.1), vertices=8, material=umber)

    # Clan totem poles with ochre-painted tops (twelve clans, four shown)
    for ti, deg in enumerate((60, 150, 240, 330)):
        a = math.radians(deg)
        x, y = 7.8 * math.cos(a), 7.8 * math.sin(a)
        add_cylinder(f"Totem_{ti}", radius=0.22, depth=6.0, location=(x, y, 4.2), vertices=8, material=timber)
        add_cube(f"TotemHead_{ti}", size=1.0, location=(x, y, 7.5), scale=(0.5, 0.5, 0.6), material=ochre)

    # Doubled umber banner with ochre charge near the hearing-hall
    add_cylinder("BannerPole", radius=0.09, depth=6.5, location=(3.6, -9.0, 4.45), vertices=6, material=timber)
    add_cube("BannerUpper", size=2.0, location=(4.0, -9.0, 6.6), scale=(0.04, 0.42, 0.6), material=umber)
    add_cube("BannerLower", size=2.0, location=(4.0, -9.0, 5.2), scale=(0.04, 0.42, 0.55), material=ochre)


# -----------------------------------------------------------------------------
# Driver
# -----------------------------------------------------------------------------

LANDMARKS = {
    "verdant": ("lothenor_grove", build_lothenor_grove),
    "ashen": ("velkun_cone", build_velkun_cone),
    "sahanar": ("idrisar_oasis", build_idrisar_oasis),
    "granmar": ("edorath_cirque", build_edorath_cirque),
    "pirust": ("skadar_face", build_skadar_face),
    "houndar": ("maugrad_waystone", build_maugrad_waystone),
}


def save_blend(faction_id: str, name: str):
    out_dir = os.path.join(ROOT, "assets", "factions", faction_id, "landmarks")
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=path, copy=True)
    print(f"[landmarks] wrote {path}")


def main():
    for faction_id, (name, builder) in LANDMARKS.items():
        print(f"[landmarks] building {faction_id}/{name}…")
        clear_scene()
        builder()
        save_blend(faction_id, name)
    sys.exit(0)


if __name__ == "__main__":
    main()
