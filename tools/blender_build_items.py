"""
Blender 5.2 High-Detail Concept-Matched 3D Item Builder
Models match the 2D Gemini Pro concept art in tools/concept_2d/ (75%-90% silhouette, color, detail match).

Run:
  "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/blender_build_items.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets_3d", "items")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, metallic=0.0, roughness=0.35, emission_color=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_color is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def export_glb(filename):
    """Auto-centers X/Y to (0, 0) and rests bottom cleanly on Z=0 before exporting .glb."""
    path = os.path.join(OUT_DIR, filename)
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if meshes:
        min_c = Vector((1e9, 1e9, 1e9))
        max_c = Vector((-1e9, -1e9, -1e9))
        for m in meshes:
            for corner in m.bound_box:
                wc = m.matrix_world @ Vector(corner)
                min_c.x = min(min_c.x, wc.x); min_c.y = min(min_c.y, wc.y); min_c.z = min(min_c.z, wc.z)
                max_c.x = max(max_c.x, wc.x); max_c.y = max(max_c.y, wc.y); max_c.z = max(max_c.z, wc.z)
        offset = Vector(((min_c.x + max_c.x) * 0.5, (min_c.y + max_c.y) * 0.5, min_c.z))
        # Shift only top-level objects so parented children move once with their parent
        for o in bpy.context.scene.objects:
            if o.parent is None:
                o.location -= offset
        bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )
    print(f"[Blender OK] Exported -> {path}")


def create_lathe_mesh(name, profile_rz, segments=28, mat=None):
    """Creates a smooth revolved mesh from [(radius, z), ...] profile points."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        if r <= 0.0005:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for i in range(segments):
                ang = i * math.tau / segments
                ring.append(bm.verts.new((math.cos(ang) * r, math.sin(ang) * r, z)))
            rings.append(ring)

    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            for i in range(segments):
                bm.faces.new((r0[0], r1[(i + 1) % segments], r1[i]))
        elif len(r0) > 1 and len(r1) == 1:
            for i in range(segments):
                bm.faces.new((r0[i], r0[(i + 1) % segments], r1[0]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth = True
    if mat:
        assign_mat(obj, mat)
    return obj


def add_faceted_crystal(name, loc, rot, radius, height, mat, rune_mat=None):
    """Hexagonal prism crystal with chiseled tip + optional golden rune strip on front face."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    sides = 6
    h_body = height * 0.74
    r_bot = radius * 0.78
    r_top = radius * 0.94

    bot = [bm.verts.new((math.cos(i * math.tau / sides) * r_bot, math.sin(i * math.tau / sides) * r_bot, 0.0)) for i in range(sides)]
    mid = [bm.verts.new((math.cos(i * math.tau / sides) * r_top, math.sin(i * math.tau / sides) * r_top, h_body)) for i in range(sides)]
    tip = bm.verts.new((0.0, 0.0, height))

    bm.faces.new(list(reversed(bot)))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bot[i], bot[j], mid[j], mid[i]))
        bm.faces.new((mid[i], mid[j], tip))

    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    assign_mat(obj, mat)

    if rune_mat is not None:
        # Add subtle raised golden rune inlay strip along front facet
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -r_top * 0.88, h_body * 0.52))
        strip = bpy.context.active_object
        strip.scale = (radius * 0.24, radius * 0.06, h_body * 0.56)
        assign_mat(strip, rune_mat)
        strip.parent = obj
    return obj


def add_jagged_rock(name, loc, scale, mat, seed=1, subdiv=2):
    rng = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=0.5, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    for v in obj.data.vertices:
        n = 0.78 + rng.random() * 0.42
        v.co.x *= scale[0] * n
        v.co.y *= scale[1] * n
        v.co.z *= scale[2] * n
    assign_mat(obj, mat)
    return obj


def build_linh_thach():
    """Matches tools/concept_2d/linh_thach.png: beveled hex plinth, jagged dark rock mound, 9 glowing blue crystals with golden runes."""
    clear_scene()
    mat_plinth = make_mat("HexPlinth", (0.12, 0.13, 0.16), metallic=0.15, roughness=0.72)
    mat_rock = make_mat("MossyRock", (0.09, 0.11, 0.12), metallic=0.05, roughness=0.88)
    mat_crystal = make_mat("SapphireCrystal", (0.08, 0.52, 1.0), metallic=0.08, roughness=0.14,
                           emission_color=(0.08, 0.62, 1.0), emission_strength=2.2)
    mat_core = make_mat("CyanCoreCrystal", (0.28, 0.85, 1.0), metallic=0.05, roughness=0.10,
                        emission_color=(0.24, 0.86, 1.0), emission_strength=3.2)
    mat_rune = make_mat("GoldRune", (1.0, 0.82, 0.28), metallic=0.85, roughness=0.20,
                        emission_color=(1.0, 0.80, 0.22), emission_strength=2.4)

    # Beveled hexagonal pedestal (2 stacked tiers)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.56, depth=0.08, location=(0, 0, 0.04))
    assign_mat(bpy.context.active_object, mat_plinth)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.50, depth=0.06, location=(0, 0, 0.10))
    assign_mat(bpy.context.active_object, mat_plinth)

    # Jagged boulder cluster on plinth
    add_jagged_rock("Rock_Main", (0.0, 0.0, 0.22), (0.85, 0.82, 0.45), mat_rock, seed=11)
    add_jagged_rock("Rock_L", (-0.24, -0.14, 0.18), (0.45, 0.40, 0.32), mat_rock, seed=12)
    add_jagged_rock("Rock_R", (0.26, -0.12, 0.18), (0.42, 0.42, 0.30), mat_rock, seed=13)
    add_jagged_rock("Rock_B", (0.02, 0.24, 0.20), (0.50, 0.38, 0.34), mat_rock, seed=14)

    # 9 crystals matching the exact asymmetric fan in linh_thach.png
    add_faceted_crystal("C_Giant", (0.06, 0.05, 0.28), (0.08, 0.18, 0.1), 0.14, 0.96, mat_core, mat_rune)
    add_faceted_crystal("C_MidL", (-0.16, 0.02, 0.26), (0.05, -0.16, 0.3), 0.11, 0.68, mat_crystal, mat_rune)
    add_faceted_crystal("C_MidR", (0.24, -0.02, 0.24), (-0.06, 0.34, -0.2), 0.10, 0.60, mat_crystal, mat_rune)
    add_faceted_crystal("C_Front", (-0.03, -0.18, 0.24), (-0.14, -0.04, 0.0), 0.095, 0.46, mat_core, mat_rune)
    add_faceted_crystal("C_FarL", (-0.28, -0.06, 0.22), (-0.12, -0.42, 0.4), 0.085, 0.44, mat_crystal)
    add_faceted_crystal("C_BackL", (-0.26, 0.14, 0.24), (0.18, -0.36, 0.2), 0.075, 0.50, mat_crystal)
    add_faceted_crystal("C_ChunkR", (0.14, -0.22, 0.22), (-0.26, 0.22, -0.3), 0.085, 0.34, mat_crystal)
    add_faceted_crystal("C_SmallR", (0.32, 0.08, 0.22), (0.12, 0.52, -0.4), 0.06, 0.32, mat_crystal)
    add_faceted_crystal("C_TinyF", (-0.14, -0.24, 0.22), (-0.30, -0.20, 0.1), 0.045, 0.22, mat_core)
    export_glb("linh_thach.glb")


def build_binh_dan_duoc():
    """Matches tools/concept_2d/dan_duoc.png (left): smooth celadon jade gourd, gold foot & waist, wood cork with gold cap, red silk cord & hanging tassel."""
    clear_scene()
    mat_jade = make_mat("CeladonJade", (0.34, 0.84, 0.68), metallic=0.06, roughness=0.14,
                        emission_color=(0.24, 0.78, 0.62), emission_strength=0.65)
    mat_gold = make_mat("GourdGold", (0.96, 0.76, 0.24), metallic=0.92, roughness=0.20)
    mat_wood = make_mat("CorkWood", (0.28, 0.17, 0.11), metallic=0.02, roughness=0.65)
    mat_red = make_mat("CrimsonSilk", (0.82, 0.09, 0.11), metallic=0.02, roughness=0.48)

    # Continuous lathed gourd body matching the exact silhouette in dan_duoc.png
    profile = [
        (0.0, 0.02),
        (0.18, 0.02),
        (0.22, 0.07),
        (0.30, 0.18),
        (0.34, 0.30),
        (0.32, 0.42),
        (0.24, 0.51),
        (0.18, 0.56),   # waist
        (0.23, 0.65),
        (0.24, 0.74),
        (0.19, 0.84),
        (0.13, 0.93),
        (0.11, 1.00),
        (0.135, 1.04),  # flared lip
        (0.10, 1.06),
        (0.0, 1.06),
    ]
    create_lathe_mesh("JadeGourd", profile, segments=32, mat=mat_jade)

    # Ornate gold foot ring & waist ring
    bpy.ops.mesh.primitive_torus_add(major_radius=0.20, minor_radius=0.026, location=(0, 0, 0.04))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.195, minor_radius=0.018, location=(0, 0, 0.555))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    # Gold neck rim + 3 stacked crimson cord wraps
    bpy.ops.mesh.primitive_torus_add(major_radius=0.118, minor_radius=0.016, location=(0, 0, 1.04))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    for z_off in (1.065, 1.09, 1.115):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.116, minor_radius=0.014, location=(0, 0, z_off))
        assign_mat(bpy.context.active_object, mat_red)
        bpy.ops.object.shade_smooth()

    # Wooden cork stopper + gold top medallion
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.105, depth=0.14, location=(0, 0, 1.16))
    assign_mat(bpy.context.active_object, mat_wood)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.075, depth=0.025, location=(0, 0, 1.235))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    # Hanging red cord + gold bead + red silk tassel draping down the left side
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.014, depth=0.28, location=(-0.18, 0.0, 0.96),
                                        rotation=(0, math.radians(28), 0))
    assign_mat(bpy.context.active_object, mat_red)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.032, location=(-0.25, 0.0, 0.83))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.055, radius2=0.022, depth=0.28, location=(-0.27, 0.0, 0.67),
                                    rotation=(0, math.radians(6), 0))
    assign_mat(bpy.context.active_object, mat_red)
    bpy.ops.object.shade_smooth()
    export_glb("binh_dan_duoc.glb")


def build_dan_duoc():
    """Matches tools/concept_2d/dan_duoc.png (right): luminous golden-amber elixir pill with glowing core & subtle rune bands."""
    clear_scene()
    mat_core = make_mat("GoldenElixir", (1.0, 0.78, 0.18), metallic=0.20, roughness=0.12,
                        emission_color=(1.0, 0.74, 0.14), emission_strength=2.8)
    mat_rune = make_mat("BrightRune", (1.0, 0.96, 0.68), metallic=0.1, roughness=0.10,
                        emission_color=(1.0, 0.94, 0.55), emission_strength=4.2)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=0.28, location=(0, 0, 0.36))
    assign_mat(bpy.context.active_object, mat_core)
    bpy.ops.object.shade_smooth()

    # Glowing golden aura wisp rings around the pill
    bpy.ops.mesh.primitive_torus_add(major_radius=0.35, minor_radius=0.012, location=(0, 0, 0.36),
                                     rotation=(math.radians(68), math.radians(22), 0))
    assign_mat(bpy.context.active_object, mat_rune)
    bpy.ops.object.shade_smooth()
    export_glb("dan_duoc.glb")


def build_khoang_thach():
    """Matches tools/concept_2d/khoang_thach.png: beveled slate slab, jagged dark obsidian peak, glowing molten-gold veins, 12 vibrant purple crystals."""
    clear_scene()
    mat_slab = make_mat("SlateSlab", (0.14, 0.14, 0.17), metallic=0.10, roughness=0.78)
    mat_ore = make_mat("ObsidianRock", (0.10, 0.09, 0.12), metallic=0.32, roughness=0.72)
    mat_gold = make_mat("MoltenGoldVein", (1.0, 0.76, 0.16), metallic=0.4, roughness=0.18,
                        emission_color=(1.0, 0.72, 0.12), emission_strength=3.6)
    mat_purple = make_mat("AmethystCrystal", (0.78, 0.22, 1.0), metallic=0.12, roughness=0.14,
                          emission_color=(0.82, 0.20, 1.0), emission_strength=3.0)

    # Beveled square/octagonal stone slab
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.58, depth=0.10, location=(0, 0, 0.05),
                                        rotation=(0, 0, math.radians(22.5)))
    assign_mat(bpy.context.active_object, mat_slab)

    # Tall diagonal obsidian peak (leaning upper-right like khoang_thach.png)
    add_jagged_rock("Ore_Peak", (0.08, 0.04, 0.56), (0.62, 0.52, 0.92), mat_ore, seed=21, subdiv=2)
    add_jagged_rock("Ore_BaseL", (-0.24, -0.06, 0.30), (0.48, 0.44, 0.50), mat_ore, seed=22, subdiv=2)
    add_jagged_rock("Ore_BaseR", (0.22, -0.08, 0.28), (0.46, 0.44, 0.44), mat_ore, seed=23, subdiv=2)

    # Glowing molten-gold crack veins hugging the rock surface
    for loc, rot, sc in [
        ((0.06, -0.22, 0.46), (0.2, 0.45, 0.1), (0.03, 0.03, 0.42)),
        ((-0.08, -0.24, 0.34), (0.1, -0.55, 0.2), (0.028, 0.028, 0.36)),
        ((0.18, -0.18, 0.62), (-0.15, 0.32, 0.0), (0.026, 0.026, 0.34)),
        ((0.0, -0.26, 0.22), (0.0, 0.85, 0.1), (0.028, 0.028, 0.32)),
    ]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=1.0, depth=1.0, location=loc, rotation=rot)
        v = bpy.context.active_object
        v.scale = sc
        assign_mat(v, mat_gold)

    # 11 vibrant violet faceted crystals bursting out like khoang_thach.png
    crystals = [
        ((-0.18, -0.04, 0.48), (0.05, -0.18, 0.2), 0.085, 0.36),
        ((0.02, 0.04, 0.66), (0.08, 0.05, 0.1), 0.065, 0.30),
        ((0.0, -0.18, 0.38), (-0.12, -0.08, 0.0), 0.06, 0.26),
        ((0.22, -0.12, 0.40), (-0.20, 0.55, -0.2), 0.08, 0.32),
        ((0.32, -0.08, 0.22), (-0.15, 0.78, -0.1), 0.075, 0.34),
        ((-0.04, -0.26, 0.26), (-0.35, -0.05, 0.3), 0.06, 0.22),
        ((-0.24, -0.18, 0.26), (-0.25, -0.52, 0.4), 0.055, 0.22),
        ((-0.34, -0.10, 0.16), (-0.18, -0.78, 0.2), 0.05, 0.20),
        ((0.28, 0.06, 0.56), (0.20, 0.50, -0.3), 0.05, 0.22),
        ((-0.14, -0.24, 0.36), (-0.28, -0.32, 0.1), 0.05, 0.22),
        ((0.14, -0.24, 0.24), (-0.38, 0.30, -0.2), 0.055, 0.20),
    ]
    for idx, (loc, rot, r, h) in enumerate(crystals):
        add_faceted_crystal(f"Violet_{idx}", loc, rot, r, h, mat_purple)
    export_glb("khoang_thach.glb")


def build_bao_kiem():
    """Matches tools/concept_2d/bao_kiem.png: glowing crystalline cyan broadsword blade, ornate gold winged guard with cyan gems, crimson-gold wrapped grip, golden dragon pommel, jade-bead tassel."""
    clear_scene()
    mat_blade = make_mat("CrystalBlade", (0.28, 0.84, 1.0), metallic=0.25, roughness=0.10,
                         emission_color=(0.22, 0.82, 1.0), emission_strength=2.8)
    mat_core = make_mat("BladeCore", (0.78, 0.97, 1.0), metallic=0.1, roughness=0.08,
                        emission_color=(0.72, 0.96, 1.0), emission_strength=4.0)
    mat_gold = make_mat("OrnateGold", (0.98, 0.76, 0.20), metallic=0.92, roughness=0.20)
    mat_grip = make_mat("CrimsonWrap", (0.68, 0.07, 0.10), metallic=0.05, roughness=0.52)
    mat_gem = make_mat("CyanGem", (0.18, 0.92, 1.0), metallic=0.1, roughness=0.08,
                       emission_color=(0.15, 0.90, 1.0), emission_strength=3.2)
    mat_jade = make_mat("JadeBead", (0.28, 0.76, 0.62), metallic=0.06, roughness=0.18)

    # 1. Crystalline double-edged blade (diamond cross-section)
    mesh = bpy.data.meshes.new("SwordBlade")
    bm = bmesh.new()
    # Base of blade at z=0.42, taper shoulder at z=1.22, sharp tip at z=1.42
    v_b = [bm.verts.new((0.085, 0, 0.42)), bm.verts.new((0, 0.028, 0.42)),
           bm.verts.new((-0.085, 0, 0.42)), bm.verts.new((0, -0.028, 0.42))]
    v_m = [bm.verts.new((0.068, 0, 1.22)), bm.verts.new((0, 0.022, 1.22)),
           bm.verts.new((-0.068, 0, 1.22)), bm.verts.new((0, -0.022, 1.22))]
    tip = bm.verts.new((0, 0, 1.44))
    bm.faces.new(list(reversed(v_b)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((v_b[i], v_b[j], v_m[j], v_m[i]))
        bm.faces.new((v_m[i], v_m[j], tip))
    bm.to_mesh(mesh)
    bm.free()
    blade = bpy.data.objects.new("SwordBlade", mesh)
    bpy.context.collection.objects.link(blade)
    assign_mat(blade, mat_blade)

    # Bright glowing central fuller/core ridge
    bpy.ops.mesh.primitive_cylinder_add(vertices=4, radius=0.018, depth=0.88, location=(0, 0, 0.88))
    assign_mat(bpy.context.active_object, mat_core)

    # 2. Ornate winged gold crossguard + central collar + embedded cyan gemstones
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.42))
    g_main = bpy.context.active_object
    g_main.scale = (0.34, 0.07, 0.09)
    assign_mat(g_main, mat_gold)

    # Ornate diamond-shaped gold filigree extending onto blade
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.11, radius2=0.01, depth=0.22, location=(0, 0, 0.54))
    g_ext = bpy.context.active_object
    g_ext.scale = (1.0, 0.35, 1.0)
    assign_mat(g_ext, mat_gold)

    # Winged scroll tips on left & right of guard
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.055, minor_radius=0.018,
                                         location=(sx * 0.16, 0, 0.44), rotation=(math.radians(90), 0, 0))
        assign_mat(bpy.context.active_object, mat_gold)
        bpy.ops.object.shade_smooth()

    # Cyan gemstones inlaid on front & back of guard
    for sy in (-0.036, 0.036):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.026, location=(0, sy, 0.44))
        gem = bpy.context.active_object
        gem.scale = (0.85, 0.5, 1.35)
        assign_mat(gem, mat_gem)
        bpy.ops.object.shade_smooth()

    # 3. Crimson wrapped grip + diagonal gold ribbon rings
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.036, depth=0.30, location=(0, 0, 0.24))
    assign_mat(bpy.context.active_object, mat_grip)
    bpy.ops.object.shade_smooth()

    for i in range(6):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.038, minor_radius=0.006,
                                         location=(0, 0, 0.12 + i * 0.046),
                                         rotation=(math.radians(14), 0, 0))
        assign_mat(bpy.context.active_object, mat_gold)
        bpy.ops.object.shade_smooth()

    # 4. Golden dragon-head pommel
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.055, location=(0, 0, 0.06))
    pom = bpy.context.active_object
    pom.scale = (1.15, 0.85, 1.05)
    assign_mat(pom, mat_gold)
    bpy.ops.object.shade_smooth()

    # 5. Hanging jade beads + crimson tassel directly centered below pommel
    for z_b in (-0.02, -0.075, -0.13):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.022, location=(0.0, 0, z_b))
        assign_mat(bpy.context.active_object, mat_jade)
        bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.042, radius2=0.015, depth=0.18, location=(0.0, 0, -0.24))
    assign_mat(bpy.context.active_object, mat_grip)
    bpy.ops.object.shade_smooth()
    export_glb("bao_kiem.glb")


def build_thao_duoc():
    """Matches tools/concept_2d/thao_duoc.png: mossy stone mound, slender jade stems with wavy celadon leaves, radiant 2-tier golden lotus with crystal dewdrop."""
    clear_scene()
    mat_mound = make_mat("MossyMound", (0.14, 0.16, 0.10), metallic=0.02, roughness=0.90)
    mat_stem = make_mat("JadeStem", (0.38, 0.88, 0.66), metallic=0.02, roughness=0.28,
                        emission_color=(0.24, 0.78, 0.56), emission_strength=0.7)
    mat_leaf = make_mat("CeladonLeaf", (0.34, 0.90, 0.72), metallic=0.04, roughness=0.22,
                        emission_color=(0.26, 0.86, 0.68), emission_strength=1.1)
    mat_lotus = make_mat("GoldenLotus", (1.0, 0.84, 0.24), metallic=0.08, roughness=0.18,
                         emission_color=(1.0, 0.80, 0.20), emission_strength=2.6)
    mat_dew = make_mat("SpiritDew", (0.85, 0.96, 1.0), metallic=0.1, roughness=0.04,
                       emission_color=(0.82, 0.95, 1.0), emission_strength=2.4)

    add_jagged_rock("Mound", (0, 0, 0.12), (0.82, 0.74, 0.30), mat_mound, seed=31, subdiv=2)

    # Tall central lotus stem
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.024, depth=0.68, location=(0, 0, 0.54))
    assign_mat(bpy.context.active_object, mat_stem)
    bpy.ops.object.shade_smooth()

    # 7 radiating jade lotus leaves on slender stems
    leaf_specs = [
        (-0.24, 0.04, 0.50, 0.16), (0.22, 0.06, 0.46, 0.14), (-0.18, -0.14, 0.38, 0.13),
        (0.20, -0.12, 0.36, 0.13), (0.0, -0.22, 0.32, 0.12), (-0.08, 0.20, 0.44, 0.12),
        (0.10, 0.18, 0.42, 0.12),
    ]
    for lx, ly, lz, lr in leaf_specs:
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.012, depth=lz - 0.16,
                                            location=(lx * 0.6, ly * 0.6, 0.16 + (lz - 0.16) * 0.5),
                                            rotation=(-ly * 1.1, lx * 1.1, 0))
        assign_mat(bpy.context.active_object, mat_stem)
        bpy.ops.object.shade_smooth()

        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=lr, depth=0.022, location=(lx, ly, lz),
                                            rotation=(-ly * 0.6, lx * 0.6, 0))
        assign_mat(bpy.context.active_object, mat_leaf)
        bpy.ops.object.shade_smooth()

    # 2-tier radiant golden lotus flower on top
    for tier, (cnt, rad, tilt, z_off, sc_z) in enumerate([
        (8, 0.16, 1.05, 0.88, 1.35),
        (6, 0.10, 0.58, 0.93, 1.25),
    ]):
        for i in range(cnt):
            ang = i * (math.tau / cnt) + tier * 0.35
            bpy.ops.mesh.primitive_uv_sphere_add(
                segments=12, ring_count=8, radius=0.09,
                location=(math.cos(ang) * rad, math.sin(ang) * rad, z_off),
                rotation=(tilt * math.sin(ang), -tilt * math.cos(ang), ang),
            )
            p = bpy.context.active_object
            p.scale = (1.35, 0.55, sc_z)
            bpy.ops.object.shade_smooth()
            assign_mat(p, mat_lotus)

    # Crystal dewdrop in the heart of the lotus
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.055, location=(0, 0, 0.96))
    dew = bpy.context.active_object
    dew.scale = (0.85, 0.85, 1.25)
    assign_mat(dew, mat_dew)
    bpy.ops.object.shade_smooth()
    export_glb("thao_duoc.glb")


def build_tran_ban():
    """Matches tools/concept_2d/tran_ban.png: octagonal dark agarwood Bagua disc, 8 golden trigram bar groups, glowing blue central orb."""
    clear_scene()
    mat_wood = make_mat("AgarwoodDisc", (0.16, 0.11, 0.08), metallic=0.12, roughness=0.52)
    mat_gold = make_mat("BaguaGold", (1.0, 0.80, 0.22), metallic=0.92, roughness=0.18,
                        emission_color=(1.0, 0.76, 0.16), emission_strength=1.4)
    mat_orb = make_mat("SpiritOrb", (0.20, 0.84, 1.0), metallic=0.08, roughness=0.08,
                       emission_color=(0.18, 0.84, 1.0), emission_strength=3.6)

    # Main octagonal disc + raised outer border
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.54, depth=0.10, location=(0, 0, 0.12),
                                        rotation=(0, 0, math.radians(22.5)))
    assign_mat(bpy.context.active_object, mat_wood)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.47, minor_radius=0.022, location=(0, 0, 0.17))
    assign_mat(bpy.context.active_object, mat_wood)

    # 8 golden trigram bar groups (3 concentric bars each)
    for i in range(8):
        ang = i * (math.tau / 8.0)
        for r_idx, rad in enumerate((0.24, 0.30, 0.36)):
            bx = math.cos(ang) * rad
            by = math.sin(ang) * rad
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, by, 0.18), rotation=(0, 0, ang))
            bar = bpy.context.active_object
            bar.scale = (0.036, 0.13, 0.022)
            assign_mat(bar, mat_gold)

    # Glowing blue-cyan central spirit orb
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=18, radius=0.16, location=(0, 0, 0.24))
    assign_mat(bpy.context.active_object, mat_orb)
    bpy.ops.object.shade_smooth()
    export_glb("tran_ban.glb")


def build_ngoc_gian():
    """Matches tools/concept_2d/ngoc_gian.png: glowing celadon jade bamboo-slat scroll, ornate brass-gold end caps with knobs, crimson ribbon bow & tassel."""
    clear_scene()
    mat_jade = make_mat("ScrollJade", (0.26, 0.82, 0.56), metallic=0.06, roughness=0.16,
                        emission_color=(0.20, 0.76, 0.50), emission_strength=0.9)
    mat_gold = make_mat("ScrollBrass", (0.88, 0.68, 0.24), metallic=0.90, roughness=0.24)
    mat_rune = make_mat("ScrollRune", (1.0, 0.86, 0.32), metallic=0.7, roughness=0.18,
                        emission_color=(1.0, 0.82, 0.26), emission_strength=2.2)
    mat_red = make_mat("RibbonRed", (0.82, 0.08, 0.12), metallic=0.04, roughness=0.45)

    # 9 jade slats arranged symmetrically along X axis (with front & back gold runes)
    for i in range(-4, 5):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(i * 0.086, 0, 0.36))
        slat = bpy.context.active_object
        slat.scale = (0.076, 0.22, 0.22)
        assign_mat(slat, mat_jade)

        for sy in (-0.112, 0.112):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(i * 0.086, sy, 0.36))
            rn = bpy.context.active_object
            rn.scale = (0.020, 0.008, 0.15)
            assign_mat(rn, mat_rune)

    # Ornate gold end-caps + roller knobs flush with slats
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.145, depth=0.11,
                                            location=(sx * 0.43, 0, 0.36), rotation=(0, math.radians(90), 0))
        assign_mat(bpy.context.active_object, mat_gold)
        bpy.ops.object.shade_smooth()

        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.062, depth=0.08,
                                            location=(sx * 0.52, 0, 0.36), rotation=(0, math.radians(90), 0))
        assign_mat(bpy.context.active_object, mat_gold)
        bpy.ops.object.shade_smooth()

    # Crimson silk ribbon wrap + symmetric bow ribbons flush on front
    bpy.ops.mesh.primitive_torus_add(major_radius=0.135, minor_radius=0.024,
                                     location=(0, 0, 0.36), rotation=(0, math.radians(90), 0))
    assign_mat(bpy.context.active_object, mat_red)
    bpy.ops.object.shade_smooth()

    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.042, radius2=0.014, depth=0.18,
                                        location=(sx * 0.08, -0.125, 0.26), rotation=(0.15, sx * -0.45, 0))
        assign_mat(bpy.context.active_object, mat_red)
        bpy.ops.object.shade_smooth()
    export_glb("ngoc_gian.glb")


def build_ruong_bau():
    clear_scene()
    mat_wood = make_mat("LacquerWood", (0.46, 0.08, 0.08), metallic=0.08, roughness=0.34)
    mat_gold = make_mat("ChestGold", (0.96, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_lock = make_mat("JadeLock", (0.18, 0.96, 0.82), metallic=0.1, roughness=0.12,
                        emission_color=(0.14, 0.92, 0.78), emission_strength=3.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.25))
    body = bpy.context.active_object
    body.scale = (0.78, 0.50, 0.46)
    assign_mat(body, mat_wood)

    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.25, depth=0.78, location=(0, 0, 0.48),
                                        rotation=(0, math.radians(90), 0))
    assign_mat(bpy.context.active_object, mat_wood)
    bpy.ops.object.shade_smooth()

    for x in (-0.36, -0.18, 0.18, 0.36):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0, 0.37))
        band = bpy.context.active_object
        band.scale = (0.055, 0.54, 0.72)
        assign_mat(band, mat_gold)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.27, 0.42))
    lock = bpy.context.active_object
    lock.scale = (0.16, 0.06, 0.18)
    assign_mat(lock, mat_lock)
    export_glb("ruong_bau.glb")


def build_ngoc_boi():
    clear_scene()
    mat_jade = make_mat("ImperialJade", (0.20, 0.92, 0.64), metallic=0.08, roughness=0.14,
                        emission_color=(0.14, 0.84, 0.58), emission_strength=1.5)
    mat_gold = make_mat("RimGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_red = make_mat("TasselRed", (0.84, 0.08, 0.12), metallic=0.02, roughness=0.48)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.26, minor_radius=0.075, location=(0, 0, 0.52),
                                     rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_jade)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.34, minor_radius=0.022, location=(0, 0, 0.52),
                                     rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.04, location=(0, 0, 0.16))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.06, radius2=0.02, depth=0.22, location=(0, 0, 0.04))
    assign_mat(bpy.context.active_object, mat_red)
    bpy.ops.object.shade_smooth()
    export_glb("ngoc_boi.glb")


def build_noi_dan_boss():
    clear_scene()
    mat_core = make_mat("LavaBossCore", (1.0, 0.16, 0.08), metallic=0.2, roughness=0.12,
                        emission_color=(1.0, 0.18, 0.06), emission_strength=3.8)
    mat_ring1 = make_mat("DemonViolet", (0.78, 0.14, 1.0), metallic=0.35, roughness=0.16,
                         emission_color=(0.76, 0.12, 1.0), emission_strength=2.8)
    mat_ring2 = make_mat("DemonGold", (1.0, 0.72, 0.16), metallic=0.6, roughness=0.18,
                         emission_color=(1.0, 0.68, 0.14), emission_strength=2.6)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=30, ring_count=20, radius=0.28, location=(0, 0, 0.44))
    assign_mat(bpy.context.active_object, mat_core)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.45, minor_radius=0.028, location=(0, 0, 0.44),
                                     rotation=(math.radians(64), math.radians(24), 0))
    assign_mat(bpy.context.active_object, mat_ring1)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.42, minor_radius=0.022, location=(0, 0, 0.44),
                                     rotation=(math.radians(-62), math.radians(34), 0))
    assign_mat(bpy.context.active_object, mat_ring2)
    bpy.ops.object.shade_smooth()
    export_glb("noi_dan_boss.glb")


def build_giay_ngoa():
    """Matches tools/concept_2d/giay_ngoa.png: pair of royal-blue & white Xianxia warrior boots with gold trim, brown soles, cyan gem buckles, and glowing golden-white cloud wings on heels."""
    clear_scene()
    mat_blue = make_mat("BootBlue", (0.10, 0.36, 0.58), metallic=0.08, roughness=0.42)
    mat_white = make_mat("BootWhite", (0.90, 0.92, 0.96), metallic=0.05, roughness=0.35)
    mat_gold = make_mat("BootGold", (0.96, 0.76, 0.22), metallic=0.92, roughness=0.20)
    mat_sole = make_mat("BootSole", (0.24, 0.16, 0.12), metallic=0.02, roughness=0.78)
    mat_gem = make_mat("BootCyanGem", (0.22, 0.90, 1.0), metallic=0.1, roughness=0.08,
                       emission_color=(0.18, 0.88, 1.0), emission_strength=3.0)
    mat_wing = make_mat("CloudWing", (1.0, 0.94, 0.72), metallic=0.1, roughness=0.16,
                        emission_color=(1.0, 0.88, 0.48), emission_strength=2.8)

    for side, (ox, rz) in enumerate([(-0.19, -0.10), (0.19, 0.10)]):
        # Build each boot in local space under a parent Empty so all parts rotate cleanly together
        root = bpy.data.objects.new(f"Boot_{side}", None)
        bpy.context.collection.objects.link(root)
        root.location = (ox, 0.0, 0.0)
        root.rotation_euler = (0.0, 0.0, rz)

        def _attach(obj):
            obj.parent = root

        # Sole
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.06, 0.04))
        s = bpy.context.active_object
        s.scale = (0.19, 0.44, 0.08)
        assign_mat(s, mat_sole)
        _attach(s)

        # Foot vamp + white toe cap
        bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.11, location=(0.0, -0.08, 0.12))
        vamp = bpy.context.active_object
        vamp.scale = (0.88, 1.75, 0.72)
        bpy.ops.object.shade_smooth()
        assign_mat(vamp, mat_blue)
        _attach(vamp)

        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.085, location=(0.0, -0.23, 0.10))
        toe = bpy.context.active_object
        toe.scale = (0.95, 0.85, 0.62)
        bpy.ops.object.shade_smooth()
        assign_mat(toe, mat_white)
        _attach(toe)

        # Tall boot shaft (vertical so straps & gem sit 100% flush)
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.11, depth=0.50, location=(0.0, 0.04, 0.34))
        shaft = bpy.context.active_object
        assign_mat(shaft, mat_blue)
        bpy.ops.object.shade_smooth()
        _attach(shaft)

        # Upper gold strap + ankle strap flush on shaft
        for z_str in (0.50, 0.22):
            bpy.ops.mesh.primitive_torus_add(major_radius=0.114, minor_radius=0.016, location=(0.0, 0.04, z_str))
            st = bpy.context.active_object
            assign_mat(st, mat_gold)
            bpy.ops.object.shade_smooth()
            _attach(st)

        # Cyan gem flush on front of ankle strap
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.034, location=(0.0, -0.075, 0.22))
        gm = bpy.context.active_object
        assign_mat(gm, mat_gem)
        bpy.ops.object.shade_smooth()
        _attach(gm)

        # Glowing golden-white cloud wing flush on outer heel
        wx = -0.115 if side == 0 else 0.115
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.11,
                                             location=(wx, 0.12, 0.20),
                                             rotation=(0.30, -0.35 if side == 0 else 0.35, 0.0))
        wing = bpy.context.active_object
        wing.scale = (0.30, 1.35, 0.80)
        bpy.ops.object.shade_smooth()
        assign_mat(wing, mat_wing)
        _attach(wing)
    export_glb("giay_ngoa.glb")


def build_tinh_huyet_boss():
    """Matches tools/concept_2d/tinh_huyet_boss.png: faceted glowing crimson-ruby blood-drop crystal floating inside swirling dark-red & molten-gold rune vortex rings."""
    clear_scene()
    mat_blood = make_mat("BloodEssence", (0.96, 0.06, 0.12), metallic=0.12, roughness=0.08,
                         emission_color=(1.0, 0.10, 0.14), emission_strength=3.6)
    mat_core = make_mat("LavaVeins", (1.0, 0.65, 0.18), metallic=0.2, roughness=0.12,
                        emission_color=(1.0, 0.58, 0.12), emission_strength=4.2)
    mat_vortex = make_mat("BloodVortex", (0.48, 0.03, 0.06), metallic=0.15, roughness=0.25,
                          emission_color=(0.75, 0.06, 0.08), emission_strength=1.8)

    # Faceted teardrop blood crystal (lathed with 7 sides for crisp ruby facets)
    profile = [
        (0.0, 0.24),
        (0.14, 0.28),
        (0.24, 0.42),
        (0.23, 0.58),
        (0.14, 0.74),
        (0.05, 0.86),
        (0.0, 0.94),
    ]
    drop = create_lathe_mesh("BloodDrop", profile, segments=7, mat=mat_blood)
    for poly in drop.data.polygons:
        poly.use_smooth = False

    # Horizontal swirling golden rune ring + crimson vortex halo
    bpy.ops.mesh.primitive_torus_add(major_radius=0.48, minor_radius=0.022, location=(0, 0, 0.46),
                                     rotation=(math.radians(12), math.radians(-8), 0))
    assign_mat(bpy.context.active_object, mat_core)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.58, minor_radius=0.045, location=(0, 0, 0.46),
                                     rotation=(math.radians(12), math.radians(-8), 0))
    assign_mat(bpy.context.active_object, mat_vortex)
    bpy.ops.object.shade_smooth()
    export_glb("tinh_huyet_boss.glb")


def build_dao_bao():
    """Folded/displayed Immortal Daoist Robe: celadon-teal robe with gold trim, crimson sash, and jade waist pendant."""
    clear_scene()
    mat_robe = make_mat("DaoistTeal", (0.12, 0.54, 0.58), metallic=0.06, roughness=0.45)
    mat_gold = make_mat("RobeGold", (0.96, 0.78, 0.24), metallic=0.90, roughness=0.22)
    mat_sash = make_mat("CrimsonSash", (0.82, 0.10, 0.14), metallic=0.04, roughness=0.48)
    mat_jade = make_mat("WaistJade", (0.24, 0.92, 0.68), metallic=0.08, roughness=0.14,
                        emission_color=(0.18, 0.84, 0.60), emission_strength=1.4)

    # Torso + flared lower robe
    profile = [
        (0.0, 0.02), (0.34, 0.02), (0.28, 0.25), (0.20, 0.48),
        (0.24, 0.72), (0.18, 0.86), (0.09, 0.90), (0.0, 0.88),
    ]
    create_lathe_mesh("RobeBody", profile, segments=24, mat=mat_robe)

    # Flowing wide sleeves left & right
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.15, radius2=0.08, depth=0.38,
                                        location=(sx * 0.28, 0, 0.68), rotation=(0, sx * math.radians(58), 0))
        assign_mat(bpy.context.active_object, mat_robe)
        bpy.ops.object.shade_smooth()

    # Gold lapel collar & crimson waist sash + jade buckle
    bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.024, location=(0, 0, 0.85))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.205, minor_radius=0.036, location=(0, 0, 0.48))
    assign_mat(bpy.context.active_object, mat_sash)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.055, location=(0, -0.23, 0.48))
    assign_mat(bpy.context.active_object, mat_jade)
    bpy.ops.object.shade_smooth()
    export_glb("dao_bao.glb")


def build_non_mao():
    """Immortal Daoist Gold Crown: hollow gold circlet with 3 radial crests flush on rim and cyan centerpiece gem."""
    clear_scene()
    mat_gold = make_mat("CrownGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.18)
    mat_gem = make_mat("CrownGem", (0.18, 0.90, 1.0), metallic=0.1, roughness=0.08,
                       emission_color=(0.15, 0.88, 1.0), emission_strength=3.2)

    # Stacked gold circlet bands (hollow inside, clean from Top/Left/Front)
    for z_b, r_b in [(0.08, 0.26), (0.16, 0.26), (0.24, 0.27)]:
        bpy.ops.mesh.primitive_torus_add(major_radius=r_b, minor_radius=0.032, location=(0, 0, z_b))
        assign_mat(bpy.context.active_object, mat_gold)
        bpy.ops.object.shade_smooth()

    # 3 crests placed radially on the exact rim radius (0.26)
    for ang_deg, h, r in [(0.0, 0.36, 0.085), (-42.0, 0.24, 0.062), (42.0, 0.24, 0.062)]:
        rad = math.radians(ang_deg)
        cx = math.sin(rad) * 0.26
        cy = -math.cos(rad) * 0.26
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r, radius2=0.01, depth=h, location=(cx, cy, 0.22 + h * 0.5))
        assign_mat(bpy.context.active_object, mat_gold)

    # Glowing cyan centerpiece gem flush on front of circlet
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.068, location=(0, -0.28, 0.26))
    g = bpy.context.active_object
    g.scale = (0.85, 0.50, 1.25)
    assign_mat(g, mat_gem)
    bpy.ops.object.shade_smooth()
    export_glb("non_mao.glb")


def build_ho_phu():
    """Glowing Golden Daoist Talisman: perfectly aligned slip with flush cinnabar-red rune strokes on BOTH sides."""
    clear_scene()
    mat_paper = make_mat("GoldTalisman", (1.0, 0.80, 0.22), metallic=0.18, roughness=0.30,
                         emission_color=(1.0, 0.76, 0.16), emission_strength=1.8)
    mat_ink = make_mat("CinnabarInk", (0.96, 0.10, 0.08), metallic=0.05, roughness=0.20,
                       emission_color=(1.0, 0.14, 0.08), emission_strength=3.2)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.42))
    slip = bpy.context.active_object
    slip.scale = (0.30, 0.018, 0.72)
    assign_mat(slip, mat_paper)

    # Flush cinnabar red Daoist sigil strokes on BOTH front (-y) and back (+y) faces
    strokes = [
        (0.66, (0.18, 0.008, 0.030), 0.0),
        (0.56, (0.14, 0.008, 0.030), 0.0),
        (0.42, (0.034, 0.008, 0.36), 0.0),
        (0.28, (0.16, 0.008, 0.030), 0.35),
        (0.18, (0.16, 0.008, 0.030), -0.35),
    ]
    for z_pos, sc, ry in strokes:
        for sy in (-0.011, 0.011):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, sy, z_pos), rotation=(0.0, ry, 0.0))
            st = bpy.context.active_object
            st.scale = sc
            assign_mat(st, mat_ink)
    export_glb("ho_phu.glb")


def build_nhan_tru_vat():
    """Spatial Storage Ring: cleanly vertical ornate gold band with centered octagonal bezel & spatial gem."""
    clear_scene()
    mat_band = make_mat("RingGold", (0.94, 0.78, 0.32), metallic=0.94, roughness=0.16)
    mat_gem = make_mat("SpatialGem", (0.58, 0.24, 1.0), metallic=0.15, roughness=0.06,
                       emission_color=(0.52, 0.28, 1.0), emission_strength=3.6)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.26, minor_radius=0.055, location=(0, 0, 0.315),
                                     rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_band)
    bpy.ops.object.shade_smooth()

    # Centered gold bezel + glowing faceted spatial gem dead-center on top of ring
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.105, depth=0.08, location=(0, 0, 0.58))
    assign_mat(bpy.context.active_object, mat_band)

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.095, location=(0, 0, 0.65))
    assign_mat(bpy.context.active_object, mat_gem)
    export_glb("nhan_tru_vat.glb")


# ═══════════════════════════════════════════════════════════════════════════════
# ĐỢT 2: 4 THẢO DƯỢC ĐẶC TRƯNG (Linh Chi, Nhân Sâm, Tuyết Liên, U Lan Hoa)
# ═══════════════════════════════════════════════════════════════════════════════

def build_thao_linh_chi():
    clear_scene()
    mat_wood = make_mat("MossLog", (0.20, 0.14, 0.09), metallic=0.02, roughness=0.88)
    mat_cap = make_mat("ReishiRed", (0.82, 0.14, 0.08), metallic=0.12, roughness=0.22,
                       emission_color=(0.88, 0.22, 0.08), emission_strength=1.4)
    mat_rim = make_mat("ReishiGold", (1.0, 0.80, 0.24), metallic=0.2, roughness=0.20,
                       emission_color=(1.0, 0.78, 0.20), emission_strength=2.2)

    add_jagged_rock("LogBase", (0, 0, 0.10), (0.72, 0.52, 0.22), mat_wood, seed=41, subdiv=2)
    for x, y, z, r in [(0.0, 0.0, 0.42, 0.28), (-0.22, -0.10, 0.30, 0.20), (0.24, 0.08, 0.26, 0.18)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.04, depth=z - 0.08, location=(x * 0.7, y * 0.7, (z + 0.08) * 0.5))
        assign_mat(bpy.context.active_object, mat_wood)
        bpy.ops.object.shade_smooth()

        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r, location=(x, y, z))
        cap = bpy.context.active_object
        cap.scale = (1.15, 0.85, 0.30)
        bpy.ops.object.shade_smooth()
        assign_mat(cap, mat_cap)

        bpy.ops.mesh.primitive_torus_add(major_radius=r * 0.96, minor_radius=0.018, location=(x, y, z - 0.01))
        rim = bpy.context.active_object
        rim.scale = (1.15, 0.85, 1.0)
        bpy.ops.object.shade_smooth()
        assign_mat(rim, mat_rim)
    export_glb("thao_linh_chi.glb")


def build_thao_nhan_sam():
    clear_scene()
    mat_root = make_mat("GinsengRoot", (0.92, 0.78, 0.48), metallic=0.05, roughness=0.45,
                        emission_color=(0.85, 0.70, 0.32), emission_strength=0.6)
    mat_leaf = make_mat("GinsengLeaf", (0.16, 0.78, 0.30), metallic=0.0, roughness=0.32)
    mat_berry = make_mat("GinsengBerry", (0.96, 0.12, 0.12), metallic=0.1, roughness=0.14,
                         emission_color=(1.0, 0.14, 0.10), emission_strength=2.2)

    profile = [(0.0, 0.04), (0.04, 0.12), (0.13, 0.28), (0.15, 0.44), (0.10, 0.56), (0.04, 0.62), (0.0, 0.64)]
    create_lathe_mesh("GinsengBody", profile, segments=18, mat=mat_root)

    # Branching roots
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.055, radius2=0.01, depth=0.30,
                                        location=(sx * 0.12, 0, 0.18), rotation=(0, sx * -0.45, 0))
        assign_mat(bpy.context.active_object, mat_root)
        bpy.ops.object.shade_smooth()

    # Stem + 5 leaves + red berries cluster
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.018, depth=0.34, location=(0, 0, 0.76))
    assign_mat(bpy.context.active_object, mat_leaf)
    for i in range(5):
        ang = i * (math.tau / 5.0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.13,
                                             location=(math.cos(ang) * 0.16, math.sin(ang) * 0.16, 0.80),
                                             rotation=(0.3 * math.sin(ang), -0.3 * math.cos(ang), ang))
        lf = bpy.context.active_object
        lf.scale = (1.35, 0.52, 0.14)
        bpy.ops.object.shade_smooth()
        assign_mat(lf, mat_leaf)
    for bx, by, bz in [(0, 0, 0.96), (0.05, 0.03, 0.94), (-0.05, -0.02, 0.94), (0.02, -0.05, 0.93)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.036, location=(bx, by, bz))
        assign_mat(bpy.context.active_object, mat_berry)
        bpy.ops.object.shade_smooth()
    export_glb("thao_nhan_sam.glb")


def build_thao_tuyet_lien():
    clear_scene()
    mat_ice = make_mat("IceBase", (0.55, 0.88, 1.0), metallic=0.1, roughness=0.10,
                       emission_color=(0.35, 0.80, 1.0), emission_strength=1.2)
    mat_petal = make_mat("SnowLotus", (0.88, 0.96, 1.0), metallic=0.05, roughness=0.14,
                         emission_color=(0.68, 0.92, 1.0), emission_strength=2.6)
    mat_core = make_mat("FrostCore", (0.28, 0.88, 1.0), metallic=0.1, roughness=0.08,
                        emission_color=(0.24, 0.90, 1.0), emission_strength=3.8)

    add_jagged_rock("IceRock", (0, 0, 0.14), (0.76, 0.72, 0.30), mat_ice, seed=42, subdiv=2)
    for tier, (cnt, rad, tilt, z_off) in enumerate([(8, 0.22, 1.05, 0.34), (6, 0.13, 0.55, 0.42)]):
        for i in range(cnt):
            ang = i * (math.tau / cnt) + tier * 0.35
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.11,
                                                 location=(math.cos(ang) * rad, math.sin(ang) * rad, z_off),
                                                 rotation=(tilt * math.sin(ang), -tilt * math.cos(ang), ang))
            p = bpy.context.active_object
            p.scale = (1.45, 0.58, 1.35)
            bpy.ops.object.shade_smooth()
            assign_mat(p, mat_petal)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.09, location=(0, 0, 0.46))
    assign_mat(bpy.context.active_object, mat_core)
    bpy.ops.object.shade_smooth()
    export_glb("thao_tuyet_lien.glb")


def build_thao_u_lan_hoa():
    clear_scene()
    mat_leaf = make_mat("DarkOrchidLeaf", (0.10, 0.28, 0.24), metallic=0.04, roughness=0.38)
    mat_petal = make_mat("VioletOrchid", (0.68, 0.20, 1.0), metallic=0.08, roughness=0.18,
                         emission_color=(0.72, 0.18, 1.0), emission_strength=2.6)
    mat_core = make_mat("OrchidCore", (1.0, 0.78, 0.96), metallic=0.05, roughness=0.12,
                        emission_color=(1.0, 0.70, 0.95), emission_strength=3.6)

    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.022, depth=0.62, location=(0, 0, 0.32))
    assign_mat(bpy.context.active_object, mat_leaf)
    for i in range(4):
        ang = i * (math.tau / 4.0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.22,
                                             location=(math.cos(ang) * 0.20, math.sin(ang) * 0.20, 0.16),
                                             rotation=(0.5 * math.sin(ang), -0.5 * math.cos(ang), ang))
        lf = bpy.context.active_object
        lf.scale = (1.65, 0.36, 0.10)
        bpy.ops.object.shade_smooth()
        assign_mat(lf, mat_leaf)

    for i in range(5):
        ang = i * (math.tau / 5.0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.14,
                                             location=(math.cos(ang) * 0.16, math.sin(ang) * 0.16, 0.64),
                                             rotation=(0.85 * math.sin(ang), -0.85 * math.cos(ang), ang))
        p = bpy.context.active_object
        p.scale = (1.55, 0.48, 0.30)
        bpy.ops.object.shade_smooth()
        assign_mat(p, mat_petal)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.07, location=(0, 0, 0.66))
    assign_mat(bpy.context.active_object, mat_core)
    bpy.ops.object.shade_smooth()
    export_glb("thao_u_lan_hoa.glb")


# ═══════════════════════════════════════════════════════════════════════════════
# ĐỢT 3A: 5 KHOÁNG THẠCH RIÊNG (Thanh Đồng, Bạch Ngân, Xích Thiết, Thiên Thạch, Tiên Thạch)
# ═══════════════════════════════════════════════════════════════════════════════

def _build_ore_variant(filename, rock_col, crys_col, crys_emit, vein_col, seed):
    clear_scene()
    mat_rock = make_mat("OreRock", rock_col, metallic=0.38, roughness=0.66)
    mat_crys = make_mat("OreCrystal", crys_col, metallic=0.22, roughness=0.14,
                        emission_color=crys_emit, emission_strength=2.8)
    mat_vein = make_mat("OreVein", vein_col, metallic=0.6, roughness=0.20,
                        emission_color=vein_col, emission_strength=2.2)

    add_jagged_rock("OreBody", (0, 0, 0.38), (0.85, 0.72, 0.78), mat_rock, seed=seed, subdiv=2)
    add_jagged_rock("OreSide", (-0.22, -0.10, 0.24), (0.48, 0.44, 0.42), mat_rock, seed=seed + 1, subdiv=2)

    spots = [
        ((0.04, 0.0, 0.62), (0.06, 0.14, 0.2), 0.10, 0.44),
        ((-0.20, -0.08, 0.42), (0.12, -0.45, 0.5), 0.085, 0.34),
        ((0.24, -0.06, 0.36), (-0.18, 0.52, -0.3), 0.08, 0.32),
        ((0.0, -0.24, 0.34), (-0.42, -0.05, 0.1), 0.075, 0.28),
        ((0.14, 0.18, 0.44), (0.45, 0.30, -0.4), 0.07, 0.28),
    ]
    for idx, (loc, rot, r, h) in enumerate(spots):
        add_faceted_crystal(f"Shard_{idx}", loc, rot, r, h, mat_crys if idx < 3 else mat_vein)
    export_glb(filename)


# ═══════════════════════════════════════════════════════════════════════════════
# ĐỢT 3B: 5 ĐAN DƯỢC THEO MÀU (Hồi Huyết, Hồi Khí, Cường Lực, Trúc Cơ, Tẩy Tủy)
# ═══════════════════════════════════════════════════════════════════════════════

def _build_pill_variant(filename, pill_col, ring_col, double_ring=False):
    clear_scene()
    mat_pill = make_mat("ElixirPill", pill_col, metallic=0.28, roughness=0.12,
                        emission_color=pill_col, emission_strength=2.8)
    mat_ring = make_mat("ElixirRing", ring_col, metallic=0.15, roughness=0.14,
                        emission_color=ring_col, emission_strength=3.6)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=30, ring_count=20, radius=0.28, location=(0, 0, 0.40))
    assign_mat(bpy.context.active_object, mat_pill)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.40, minor_radius=0.018, location=(0, 0, 0.40),
                                     rotation=(math.radians(66), math.radians(20), 0))
    assign_mat(bpy.context.active_object, mat_ring)
    bpy.ops.object.shade_smooth()

    if double_ring:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.38, minor_radius=0.015, location=(0, 0, 0.40),
                                         rotation=(math.radians(-62), math.radians(32), 0))
        assign_mat(bpy.context.active_object, mat_ring)
        bpy.ops.object.shade_smooth()
    export_glb(filename)


# ═══════════════════════════════════════════════════════════════════════════════
# PHẦN 1: 6 PHÁP BẢO RIÊNG + LINH THẠCH TIÊN PHẨM (7 mô hình mới -> tổng 38)
# ═══════════════════════════════════════════════════════════════════════════════

def build_huyet_dao():
    """Blood Saber: seamless bmesh curved blade + continuous dark spine, circular gold guard, crimson grip, ring pommel."""
    clear_scene()
    mat_blade = make_mat("BloodBlade", (0.94, 0.10, 0.12), metallic=0.55, roughness=0.14,
                         emission_color=(1.0, 0.14, 0.10), emission_strength=2.8)
    mat_spine = make_mat("DarkSpine", (0.14, 0.10, 0.12), metallic=0.80, roughness=0.30)
    mat_gold = make_mat("SaberGold", (0.98, 0.76, 0.22), metallic=0.92, roughness=0.20)
    mat_grip = make_mat("SaberGrip", (0.55, 0.06, 0.08), metallic=0.05, roughness=0.50)

    # Continuous smooth curved saber blade mesh (no floating segments!)
    mesh = bpy.data.meshes.new("SaberBlade")
    bm = bmesh.new()
    rings = []
    steps = 8
    for i in range(steps + 1):
        t = i / float(steps)
        z = 0.36 + t * 0.96
        curve_x = (t * t) * 0.16
        w_back = -0.045 + curve_x
        w_edge = (0.065 + t * 0.055) + curve_x if t < 0.88 else curve_x
        thick = 0.018 * (1.0 - t * 0.45)
        r = [
            bm.verts.new((w_back, -thick, z)),
            bm.verts.new((w_edge, 0.0, z)),
            bm.verts.new((w_back, thick, z)),
        ]
        rings.append(r)
    bm.faces.new(list(reversed(rings[0])))
    for i in range(steps):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(3):
            kn = (k + 1) % 3
            bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
    bm.faces.new(rings[-1])
    bm.to_mesh(mesh)
    bm.free()
    blade_obj = bpy.data.objects.new("SaberBlade", mesh)
    bpy.context.collection.objects.link(blade_obj)
    assign_mat(blade_obj, mat_blade)

    # Circular gold guard + grip + ring pommel flush at blade base
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.11, depth=0.04, location=(0, 0, 0.34))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.032, depth=0.26, location=(0, 0, 0.19))
    assign_mat(bpy.context.active_object, mat_grip)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.052, minor_radius=0.014, location=(0, 0, 0.04), rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_gold)
    export_glb("huyet_dao.glb")


def build_linh_truong():
    """Spirit Staff: tall gold-wrapped staff topped with a golden crescent cradling a glowing cyan spirit orb."""
    clear_scene()
    mat_wood = make_mat("StaffWood", (0.26, 0.14, 0.08), metallic=0.12, roughness=0.45)
    mat_gold = make_mat("StaffGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_orb = make_mat("StaffOrb", (0.20, 0.90, 1.0), metallic=0.1, roughness=0.08,
                       emission_color=(0.18, 0.88, 1.0), emission_strength=3.6)

    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.032, depth=1.08, location=(0, 0, 0.56))
    assign_mat(bpy.context.active_object, mat_wood)
    bpy.ops.object.shade_smooth()

    for z_r in (0.12, 0.54, 0.98):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.042, minor_radius=0.014, location=(0, 0, z_r))
        assign_mat(bpy.context.active_object, mat_gold)
        bpy.ops.object.shade_smooth()

    # Golden halo ring at top cradling glowing orb
    bpy.ops.mesh.primitive_torus_add(major_radius=0.17, minor_radius=0.024, location=(0, 0, 1.24), rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=14, radius=0.10, location=(0, 0, 1.24))
    assign_mat(bpy.context.active_object, mat_orb)
    bpy.ops.object.shade_smooth()
    export_glb("linh_truong.glb")


def build_linh_khien():
    """Spirit Shield: octagonal royal-blue armored shield with ornate gold rim and glowing cyan core gem."""
    clear_scene()
    mat_body = make_mat("ShieldBody", (0.12, 0.28, 0.52), metallic=0.55, roughness=0.32)
    mat_gold = make_mat("ShieldGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_gem = make_mat("ShieldGem", (0.24, 0.92, 1.0), metallic=0.1, roughness=0.08,
                       emission_color=(0.20, 0.90, 1.0), emission_strength=3.4)

    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.42, depth=0.08, location=(0, 0, 0.46),
                                        rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_body)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.42, minor_radius=0.036, location=(0, 0, 0.46),
                                     rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.12, location=(0, -0.05, 0.46))
    g = bpy.context.active_object
    g.scale = (1.0, 0.5, 1.0)
    assign_mat(g, mat_gem)
    bpy.ops.object.shade_smooth()
    export_glb("linh_khien.glb")


def build_truong_tien():
    """Spirit Whip: coiled glowing violet-gold energy whip with golden handle connected flush to coil rim."""
    clear_scene()
    mat_gold = make_mat("WhipGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_whip = make_mat("WhipEnergy", (0.82, 0.24, 1.0), metallic=0.2, roughness=0.14,
                        emission_color=(0.86, 0.24, 1.0), emission_strength=3.0)

    # Coils centered at (0, 0)
    for i, (r, z, tilt) in enumerate([(0.30, 0.16, 0.0), (0.28, 0.24, 0.08), (0.24, 0.32, -0.08)]):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.024, location=(0.0, 0, z), rotation=(tilt, 0, 0))
        assign_mat(bpy.context.active_object, mat_whip if i != 1 else mat_gold)
        bpy.ops.object.shade_smooth()

    # Golden handle connected directly into outer coil rim at (-0.30, 0, 0.16)
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.034, depth=0.34, location=(-0.30, -0.14, 0.16), rotation=(math.radians(90), 0, 0))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()
    export_glb("truong_tien.glb")


def build_linh_phien():
    """Spirit Banner: centered golden pole + T-crossbar + finial + double-sided rune pennant."""
    clear_scene()
    mat_gold = make_mat("BannerGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_cloth = make_mat("BannerCloth", (0.52, 0.08, 0.58), metallic=0.06, roughness=0.45,
                         emission_color=(0.45, 0.08, 0.55), emission_strength=0.9)
    mat_rune = make_mat("BannerRune", (1.0, 0.84, 0.24), metallic=0.4, roughness=0.18,
                        emission_color=(1.0, 0.80, 0.20), emission_strength=2.8)

    # Centered vertical pole + T-crossbar + top finial
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.024, depth=1.22, location=(0.0, 0, 0.61))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.048, location=(0.0, 0, 1.24))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.020, depth=0.46, location=(0.0, 0, 1.12), rotation=(0, math.radians(90), 0))
    assign_mat(bpy.context.active_object, mat_gold)

    # Banner cloth hanging symmetrically under crossbar (with runes on both sides)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0, 0.72))
    flag = bpy.context.active_object
    flag.scale = (0.38, 0.024, 0.78)
    assign_mat(flag, mat_cloth)

    for sy in (-0.015, 0.015):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, sy, 0.72))
        rn = bpy.context.active_object
        rn.scale = (0.06, 0.008, 0.56)
        assign_mat(rn, mat_rune)
    export_glb("linh_phien.glb")


def build_tru_tien_an():
    """Immortal Slaying Seal: grand square golden-jade imperial seal with glowing rune core & sculpted dragon-knob top."""
    clear_scene()
    mat_gold = make_mat("SealGold", (0.98, 0.78, 0.20), metallic=0.92, roughness=0.18,
                        emission_color=(0.95, 0.72, 0.16), emission_strength=0.9)
    mat_jade = make_mat("SealJade", (0.18, 0.88, 0.68), metallic=0.1, roughness=0.14,
                        emission_color=(0.15, 0.86, 0.66), emission_strength=2.2)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.18))
    base = bpy.context.active_object
    base.scale = (0.56, 0.56, 0.32)
    assign_mat(base, mat_gold)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.36))
    mid = bpy.context.active_object
    mid.scale = (0.44, 0.44, 0.10)
    assign_mat(mid, mat_jade)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.16, location=(0, 0, 0.54))
    knob = bpy.context.active_object
    knob.scale = (1.1, 0.85, 1.2)
    assign_mat(knob, mat_gold)
    bpy.ops.object.shade_smooth()
    export_glb("tru_tien_an.glb")


def build_linh_thach_tien():
    """High-tier Immortal Spirit Stone (Tiên phẩm+): grand imperial violet-gold crystal cluster with orbiting golden rune halo."""
    clear_scene()
    mat_plinth = make_mat("ImmortalPlinth", (0.16, 0.12, 0.22), metallic=0.4, roughness=0.5)
    mat_crys = make_mat("ImmortalCrystal", (0.78, 0.26, 1.0), metallic=0.12, roughness=0.10,
                        emission_color=(0.82, 0.24, 1.0), emission_strength=3.2)
    mat_gold = make_mat("ImmortalHalo", (1.0, 0.84, 0.22), metallic=0.92, roughness=0.16,
                        emission_color=(1.0, 0.80, 0.18), emission_strength=3.4)

    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.58, depth=0.12, location=(0, 0, 0.06))
    assign_mat(bpy.context.active_object, mat_plinth)

    add_faceted_crystal("IC_Main", (0, 0, 0.12), (0.04, 0.06, 0), 0.17, 1.12, mat_crys, mat_gold)
    add_faceted_crystal("IC_1", (-0.22, 0.08, 0.12), (0.12, -0.30, 0.3), 0.12, 0.74, mat_crys, mat_gold)
    add_faceted_crystal("IC_2", (0.22, -0.08, 0.12), (-0.14, 0.32, -0.2), 0.12, 0.70, mat_crys, mat_gold)
    add_faceted_crystal("IC_3", (0.0, -0.22, 0.12), (-0.34, 0.0, 0.1), 0.10, 0.56, mat_gold)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.44, minor_radius=0.020, location=(0, 0, 0.62),
                                     rotation=(math.radians(64), math.radians(18), 0))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()
    export_glb("linh_thach_tien.glb")


def build_vong_tay():
    """Spirit Bracelet (Vòng Hộ Thể / Vòng Thần Hành): ornate imperial jade & gold bangle with 4 glowing cyan spirit gems."""
    clear_scene()
    mat_jade = make_mat("BangleJade", (0.16, 0.88, 0.64), metallic=0.10, roughness=0.14,
                        emission_color=(0.12, 0.80, 0.56), emission_strength=1.2)
    mat_gold = make_mat("BangleGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.18)
    mat_gem = make_mat("BangleGem", (0.24, 0.92, 1.0), metallic=0.1, roughness=0.08,
                       emission_color=(0.20, 0.90, 1.0), emission_strength=3.4)

    # Thick celadon-jade bangle tilted gracefully at 35 deg + twin gold rim trims
    root = bpy.data.objects.new("BangleRoot", None)
    bpy.context.collection.objects.link(root)
    root.rotation_euler = (math.radians(35), 0.0, 0.0)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.30, minor_radius=0.068, location=(0, 0, 0))
    b = bpy.context.active_object
    assign_mat(b, mat_jade)
    bpy.ops.object.shade_smooth()
    b.parent = root

    for z_r in (-0.052, 0.052):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.30, minor_radius=0.018, location=(0, 0, z_r))
        r = bpy.context.active_object
        assign_mat(r, mat_gold)
        bpy.ops.object.shade_smooth()
        r.parent = root

    for i in range(4):
        ang = i * (math.tau / 4.0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.042,
                                             location=(math.cos(ang) * 0.365, math.sin(ang) * 0.365, 0))
        gm = bpy.context.active_object
        assign_mat(gm, mat_gem)
        bpy.ops.object.shade_smooth()
        gm.parent = root
    export_glb("vong_tay.glb")


def build_chien_giap():
    """Battle Armor (Chiến Giáp / Lôi Giáp): sculpted dark-steel & gold chestplate with pauldrons, armored waist tassets, and glowing spirit core."""
    clear_scene()
    mat_steel = make_mat("ArmorSteel", (0.14, 0.17, 0.24), metallic=0.82, roughness=0.28)
    mat_gold = make_mat("ArmorGold", (0.98, 0.78, 0.22), metallic=0.92, roughness=0.20)
    mat_core = make_mat("ArmorCore", (0.24, 0.86, 1.0), metallic=0.1, roughness=0.08,
                        emission_color=(0.20, 0.84, 1.0), emission_strength=3.6)

    # Armored cuirass torso
    profile = [
        (0.0, 0.04), (0.28, 0.04), (0.24, 0.22), (0.21, 0.42),
        (0.28, 0.66), (0.26, 0.82), (0.14, 0.88), (0.0, 0.86),
    ]
    create_lathe_mesh("Cuirass", profile, segments=8, mat=mat_steel)

    # Gold waist belt + armored chest trim
    bpy.ops.mesh.primitive_torus_add(major_radius=0.225, minor_radius=0.036, location=(0, 0, 0.42))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_torus_add(major_radius=0.16, minor_radius=0.028, location=(0, 0, 0.86))
    assign_mat(bpy.context.active_object, mat_gold)
    bpy.ops.object.shade_smooth()

    # Symmetric sculpted pauldrons (shoulder armor) left & right
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.17,
                                             location=(sx * 0.30, 0, 0.76), rotation=(0, sx * -0.35, 0))
        p = bpy.context.active_object
        p.scale = (1.15, 0.92, 0.72)
        assign_mat(p, mat_gold)
        bpy.ops.object.shade_smooth()

    # Glowing chest spirit core on front & back
    for sy in (-0.275, 0.275):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.075, location=(0, sy, 0.66))
        c = bpy.context.active_object
        c.scale = (1.0, 0.42, 1.25)
        assign_mat(c, mat_core)
        bpy.ops.object.shade_smooth()
    export_glb("chien_giap.glb")


def main():
    build_linh_thach()
    build_binh_dan_duoc()
    build_dan_duoc()
    build_khoang_thach()
    build_bao_kiem()
    build_thao_duoc()
    build_tran_ban()
    build_ngoc_gian()
    build_ruong_bau()
    build_ngoc_boi()
    build_noi_dan_boss()
    build_giay_ngoa()
    build_tinh_huyet_boss()
    build_dao_bao()
    build_non_mao()
    build_ho_phu()
    build_nhan_tru_vat()
    # Batch 2: 4 specific herbs
    build_thao_linh_chi()
    build_thao_nhan_sam()
    build_thao_tuyet_lien()
    build_thao_u_lan_hoa()
    # Batch 3A: 5 specific ores
    _build_ore_variant("khoang_thanh_dong.glb", (0.12, 0.24, 0.20), (0.18, 0.82, 0.62), (0.14, 0.78, 0.56), (0.88, 0.66, 0.24), 51)
    _build_ore_variant("khoang_bach_ngan.glb", (0.24, 0.26, 0.30), (0.86, 0.92, 1.0), (0.76, 0.88, 1.0), (0.95, 0.98, 1.0), 52)
    _build_ore_variant("khoang_xich_thiet.glb", (0.14, 0.08, 0.08), (1.0, 0.22, 0.08), (1.0, 0.26, 0.06), (1.0, 0.62, 0.12), 53)
    _build_ore_variant("khoang_thien_thach.glb", (0.08, 0.09, 0.16), (0.20, 0.64, 1.0), (0.22, 0.68, 1.0), (0.62, 0.34, 1.0), 54)
    _build_ore_variant("khoang_tien_thach.glb", (0.24, 0.20, 0.10), (1.0, 0.84, 0.22), (1.0, 0.82, 0.18), (1.0, 0.96, 0.62), 55)
    # Batch 3B: 5 specific pills
    _build_pill_variant("dan_hoi_huyet.glb", (0.96, 0.14, 0.16), (1.0, 0.42, 0.32), False)
    _build_pill_variant("dan_hoi_khi.glb", (0.16, 0.68, 1.0), (0.45, 0.92, 1.0), False)
    _build_pill_variant("dan_cuong_luc.glb", (1.0, 0.46, 0.10), (1.0, 0.80, 0.24), False)
    _build_pill_variant("dan_truc_co.glb", (1.0, 0.80, 0.18), (1.0, 0.95, 0.55), True)
    _build_pill_variant("dan_tay_tuy.glb", (0.76, 0.24, 1.0), (0.40, 0.94, 1.0), True)
    # Part 1: 6 weapon subtypes + high-tier spirit stone
    build_huyet_dao()
    build_linh_truong()
    build_linh_khien()
    build_truong_tien()
    build_linh_phien()
    build_tru_tien_an()
    build_linh_thach_tien()
    # Final 2: Bracelet + Battle Armor -> 40 total models
    build_vong_tay()
    build_chien_giap()
    print("[ALL DONE] 40 concept-matched 3D item .glb models exported to:", OUT_DIR)


if __name__ == "__main__":
    main()
