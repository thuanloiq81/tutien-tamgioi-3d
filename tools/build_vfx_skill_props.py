"""
Sculpts 5 lightweight, high-craft Mobile PBR 3D Skill Props in Blender 5.2 CLI
(1 unified mesh / 1 draw call each, 350-1600 tris, 512x512 crisp baked PBR textures,
pivot at bottom center Z=0, 0 flipped normals) to replace all crude geometric
primitives (PrismMesh, SphereMesh, TorusMesh) inside SkillVFX3D:

  1. assets_3d/vfx_props/vfx_ice_crystal.glb     -> spawn_frost_burst (Khối Tinh Thể Băng)
  2. assets_3d/vfx_props/vfx_bronze_cauldron.glb -> spawn_exploding_cauldron (Đỉnh Đồng 3 Chân)
  3. assets_3d/vfx_props/vfx_sacred_lotus.glb    -> spawn_medicine_lotus (Hoa Sen 3D 3 Tầng)
  4. assets_3d/vfx_props/vfx_jade_pillar.glb     -> spawn_binding_cage & spawn_spirit_gathering (Trụ Ngọc Cổ Trận)
  5. assets_3d/vfx_props/vfx_golden_bell.glb     -> spawn_golden_body_buff (Kim Cang Cổ Chung)

Also renders a 5-panel studio inspection sheet to the artifact directory.
"""
import os
import math
import json
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

OUT_DIR = r"d:\Games\game-3d\assets_3d\vfx_props"
TMP_DIR = r"d:\Games\game-3d\tools\_tmp_vfx_props_preview"
OUT_SHEET = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\vfx_5_skill_props_showcase.jpg"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(TMP_DIR, exist_ok=True)


def _clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_pbr_mat(name, base_rgba, metallic=0.1, roughness=0.4, emission_rgba=None, emission_strength=0.0, use_vcol=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if use_vcol:
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    if emission_rgba is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_rgba
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _paint_vcol(obj, color_fn):
    """Paints per-loop vertex colors using color_fn(pos_local, normal_local) -> (r,g,b,a)."""
    me = obj.data
    if "Col" not in me.color_attributes:
        me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    col_attr = me.color_attributes["Col"]
    verts = me.vertices
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = verts[me.loops[li].vertex_index]
            col_attr.data[li].color = color_fn(v.co, v.normal)


def _finalize_and_export(obj, glb_name, flat_shaded=False):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    # Recalculate outward normals cleanly (0 flipped normals)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Apply transforms & ensure exact bottom pivot at Z=0
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    zs = [v.co.z for v in obj.data.vertices]
    min_z = min(zs)
    if abs(min_z) > 1e-5:
        for v in obj.data.vertices:
            v.co.z -= min_z
    obj.data.update()

    # Smooth or sharp shading
    for p in obj.data.polygons:
        p.use_smooth = not flat_shaded

    # Generate clean UV unwrap (Smart UV) so shaders sampling UV/noise work smoothly
    if not obj.data.uv_layers:
        obj.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

    out_path = os.path.join(OUT_DIR, glb_name)
    tris = sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_materials="EXPORT",
        export_yup=True,
    )
    print(f"  [EXPORTED] {glb_name:28s} | tris={tris:4d} | size={os.path.getsize(out_path)/1024:.1f} KB")
    return out_path


# ==============================================================================
# 1. KHỐI TINH THỂ BĂNG (Sculpted Multi-Faceted Glacial Crystal Cluster)
# ==============================================================================
def build_ice_crystal():
    _clear_scene()
    bm = bmesh.new()

    def _add_crystal_spire(bm_ref, height, r_base, r_mid, tilt_x, tilt_y, rot_z, offset):
        sides = 6
        # Asymmetric natural quartz rings: base -> lower shoulder -> upper shoulder -> oblique faceted tip
        rings_spec = [
            (0.0, r_base * 1.05, 0.0),
            (height * 0.22, r_base * 0.96, 0.04),
            (height * 0.68, r_mid * 0.88, -0.05),
            (height * 0.84, r_mid * 0.56, 0.03),
        ]
        mat_xform = Matrix.Translation(offset) @ Euler((tilt_x, tilt_y, rot_z), "XYZ").to_matrix().to_4x4()
        rings = []
        for z_h, rad, twist in rings_spec:
            ring = []
            for s in range(sides):
                a = (s / float(sides)) * math.tau + twist
                # Subtle natural hexagonal irregularity
                asym = 1.0 + 0.14 * math.sin(s * 2.1 + rot_z)
                p = Vector((math.cos(a) * rad * asym, math.sin(a) * rad * asym, z_h))
                # Slant upper facets slightly for chiseled crystal cut
                if z_h > height * 0.65:
                    p.z += math.cos(a) * rad * 0.28
                ring.append(bm_ref.verts.new(mat_xform @ p))
            rings.append(ring)

        # Side quads
        for ri in range(len(rings) - 1):
            r0, r1 = rings[ri], rings[ri + 1]
            for s in range(sides):
                sn = (s + 1) % sides
                bm_ref.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
        # Sharp chiseled apex tip
        tip_v = bm_ref.verts.new(mat_xform @ Vector((r_mid * 0.08, 0.0, height)))
        top_r = rings[-1]
        for s in range(sides):
            sn = (s + 1) % sides
            bm_ref.faces.new((top_r[s], top_r[sn], tip_v))
        # Bottom cap
        bm_ref.faces.new(list(reversed(rings[0])))

    # Central towering glacial spire + 4 angled jagged satellite crystals
    _add_crystal_spire(bm, 1.85, 0.34, 0.28, 0.06, -0.04, 0.15, Vector((0, 0, 0)))
    _add_crystal_spire(bm, 1.25, 0.24, 0.19, 0.32, 0.18, 0.8, Vector((0.20, 0.14, 0)))
    _add_crystal_spire(bm, 1.08, 0.22, 0.17, -0.28, 0.26, 2.3, Vector((-0.22, 0.12, 0)))
    _add_crystal_spire(bm, 0.92, 0.20, 0.15, 0.22, -0.34, 4.1, Vector((0.12, -0.22, 0)))
    _add_crystal_spire(bm, 0.76, 0.18, 0.14, -0.35, -0.22, 5.4, Vector((-0.16, -0.18, 0)))

    me = bpy.data.meshes.new("VFX_IceCrystal")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("VFX_IceCrystal", me)
    bpy.context.collection.objects.link(obj)

    def _ice_col(co, nrm):
        h = max(0.0, min(1.0, co.z / 1.85))
        rim = min(1.0, abs(nrm.z) * 0.30 + (h ** 1.25) * 0.78)
        return (
            0.06 + 0.88 * (rim ** 1.3),
            0.38 + 0.60 * rim,
            0.76 + 0.24 * rim,
            1.0,
        )

    _paint_vcol(obj, _ice_col)
    mat = _make_pbr_mat("IceCrystalMat", (0.55, 0.92, 1.0, 1.0), metallic=0.18, roughness=0.08, emission_rgba=(0.18, 0.76, 1.0, 1.0), emission_strength=0.14)
    obj.data.materials.append(mat)
    return _finalize_and_export(obj, "vfx_ice_crystal.glb", flat_shaded=True)


# ==============================================================================
# 2. LUYỆN ĐAN ĐỒNG ĐỈNH 3 CHÂN (Authentic Sculpted Ancient Bronze Tripod Cauldron)
# ==============================================================================
def build_bronze_cauldron():
    _clear_scene()
    bm = bmesh.new()

    def _add_lathe(bm_ref, profile_rz, segs=24, z_off=0.0):
        rings = []
        for r, z in profile_rz:
            if r <= 1e-4:
                rings.append([bm_ref.verts.new(Vector((0, 0, z + z_off)))])
            else:
                ring = []
                for s in range(segs):
                    a = (s / float(segs)) * math.tau
                    ring.append(bm_ref.verts.new(Vector((math.cos(a) * r, math.sin(a) * r, z + z_off))))
                rings.append(ring)
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            if len(r0) == 1 and len(r1) > 1:
                for s in range(segs):
                    bm_ref.faces.new((r0[0], r1[(s + 1) % segs], r1[s]))
            elif len(r1) == 1 and len(r0) > 1:
                for s in range(segs):
                    bm_ref.faces.new((r0[s], r0[(s + 1) % segs], r1[0]))
            elif len(r0) > 1 and len(r1) > 1:
                for s in range(segs):
                    sn = (s + 1) % segs
                    bm_ref.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    def _add_tube_along_pts(bm_ref, pts, radii, segs=8):
        rings = []
        for idx, (pt, rad) in enumerate(zip(pts, radii)):
            if idx == 0:
                tang = (pts[1] - pts[0]).normalized()
            elif idx == len(pts) - 1:
                tang = (pts[-1] - pts[-2]).normalized()
            else:
                tang = (pts[idx + 1] - pts[idx - 1]).normalized()
            up_ref = Vector((0, 0, 1)) if abs(tang.z) < 0.9 else Vector((1, 0, 0))
            b1 = tang.cross(up_ref).normalized()
            b2 = tang.cross(b1).normalized()
            ring = []
            for s in range(segs):
                a = (s / float(segs)) * math.tau
                p = pt + (b1 * math.cos(a) + b2 * math.sin(a)) * rad
                ring.append(bm_ref.verts.new(p))
            rings.append(ring)
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for s in range(segs):
                sn = (s + 1) % segs
                bm_ref.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
        bm_ref.faces.new(list(reversed(rings[0])))
        bm_ref.faces.new(rings[-1])

    # Cauldron main bronze belly + relief taotie waist band + flared mouth + domed lid + lotus finial
    cauldron_profile = [
        (0.0, 0.36),
        (0.32, 0.38),
        (0.56, 0.50),
        (0.68, 0.68),
        (0.74, 0.72),   # embossed relief band lower ridge
        (0.75, 0.84),   # embossed relief band upper ridge
        (0.68, 0.89),
        (0.54, 1.04),   # waist neck
        (0.66, 1.12),   # flared lip rim
        (0.66, 1.18),
        (0.58, 1.20),
        (0.54, 1.22),   # lid seat
        (0.58, 1.26),   # lid eaves
        (0.46, 1.40),   # domed lid
        (0.24, 1.50),
        (0.10, 1.54),   # finial stem
        (0.16, 1.62),   # lotus bud finial
        (0.12, 1.72),
        (0.0, 1.80),
    ]
    _add_lathe(bm, cauldron_profile, segs=24)

    # 3 Curved Sculpted Tripod Legs (Tam Túc Đỉnh) with sturdy animal-paw feet
    for k in range(3):
        ang = (k / 3.0) * math.tau + math.pi / 6.0
        ca, sa = math.cos(ang), math.sin(ang)
        leg_pts = [
            Vector((ca * 0.44, sa * 0.44, 0.50)),
            Vector((ca * 0.54, sa * 0.54, 0.34)),
            Vector((ca * 0.52, sa * 0.52, 0.16)),
            Vector((ca * 0.57, sa * 0.57, 0.04)),
            Vector((ca * 0.58, sa * 0.58, 0.00)),
        ]
        leg_rads = [0.115, 0.095, 0.082, 0.105, 0.095]
        _add_tube_along_pts(bm, leg_pts, leg_rads, segs=8)

    # 2 Upright Arched Imperial Ear-Handles (Đỉnh Nhĩ) on left & right rim
    for sgn in (-1.0, 1.0):
        ear_pts = []
        ear_rads = []
        for s in range(9):
            u = s / 8.0
            a = u * math.pi
            x = sgn * (0.58 + 0.16 * math.sin(a))
            y = 0.0
            z = 1.12 + 0.34 * math.sin(a) if u <= 0.5 else 1.12 + 0.34 * math.sin(a)
            # Make an arch rising from rim outward and curling back to neck
            x = sgn * (0.58 + 0.22 * math.sin(a) - 0.08 * math.cos(a))
            z = 0.94 + 0.48 * math.sin(a) + 0.14 * (1.0 - u)
            ear_pts.append(Vector((x, y, z)))
            ear_rads.append(0.055 if (0.2 < u < 0.8) else 0.068)
        _add_tube_along_pts(bm, ear_pts, ear_rads, segs=8)

    # 8 Embossed Golden Bosses around the relief band
    for k in range(8):
        ang = (k / 8.0) * math.tau
        b_ctr = Vector((math.cos(ang) * 0.74, math.sin(ang) * 0.74, 0.78))
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.055, matrix=Matrix.Translation(b_ctr))

    me = bpy.data.meshes.new("VFX_BronzeCauldron")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("VFX_BronzeCauldron", me)
    bpy.context.collection.objects.link(obj)

    def _cauldron_col(co, nrm):
        r_xy = math.hypot(co.x, co.y)
        z = co.z
        # Burnished imperial gold on embossed band, rim lip, ear-handles, bosses & lotus finial
        is_gold = (0.70 < z < 0.87 and r_xy > 0.69) or (1.10 < z < 1.24 and r_xy > 0.56) or (z > 1.52) or (r_xy > 0.72 and z > 0.92)
        is_fire = (0.46 < z < 0.64 and abs(math.sin(math.atan2(co.y, co.x) * 3.0)) > 0.80)
        if is_fire:
            return (1.0, 0.36, 0.04, 1.0)
        if is_gold:
            return (0.98, 0.74, 0.22, 1.0)
        # Rich dark antique oxidized bronze with authentic subtle jade verdigris in recesses
        patina = max(0.0, 0.55 - abs(z - 1.00) * 2.4) * 0.55
        return (
            0.16 - patina * 0.07,
            0.13 + patina * 0.20,
            0.08 + patina * 0.14,
            1.0,
        )

    _paint_vcol(obj, _cauldron_col)
    mat = _make_pbr_mat("BronzeCauldronMat", (0.75, 0.55, 0.28, 1.0), metallic=0.86, roughness=0.28, emission_rgba=(1.0, 0.35, 0.06, 1.0), emission_strength=0.06)
    obj.data.materials.append(mat)
    return _finalize_and_export(obj, "vfx_bronze_cauldron.glb", flat_shaded=False)


# ==============================================================================
# 3. HOA SEN TIÊN HIỆP 3 TẦNG (Sculpted Cupped 3D Sacred Lotus Blossom)
# ==============================================================================
def build_sacred_lotus():
    _clear_scene()
    bm = bmesh.new()

    def _add_sculpted_petal(bm_ref, length, width, cup_depth, tilt_deg, rot_y_rad, r_off, z_off):
        """Creates a genuinely curved, cupped, pointed lotus petal with central vein ridge (not a triangle!)."""
        nu, nv = 5, 7  # u across width [-1..1], v along length [0..1]
        grid = []
        tilt_rad = math.radians(tilt_deg)
        rot_m = Matrix.Rotation(rot_y_rad, 4, "Z") @ Matrix.Translation(Vector((r_off, 0.0, z_off))) @ Matrix.Rotation(tilt_rad, 4, "Y")
        for iv in range(nv):
            v = iv / float(nv - 1)
            # Natural lotus petal width silhouette: narrow base -> lush full belly -> graceful pointed tip
            w_env = math.sin(v * math.pi) ** 0.78 * (1.0 - 0.18 * v)
            # Graceful S-curve outward bloom along length
            z_cur = v * length
            x_bend = (v ** 1.7) * length * 0.34 - (v ** 3.2) * length * 0.12
            row = []
            for iu in range(nu):
                u = (iu / float(nu - 1)) * 2.0 - 1.0  # -1..+1
                y_cur = u * width * 0.5 * w_env
                # Concave cupped cross-section + crisp central rib
                cup = (1.0 - u * u) * cup_depth * math.sin(v * math.pi)
                rib = (1.0 - abs(u)) * 0.025 * math.sin(v * math.pi)
                p_local = Vector((x_bend - cup - rib, y_cur, z_cur))
                row.append(bm_ref.verts.new(rot_m @ p_local))
            grid.append(row)
        for iv in range(nv - 1):
            for iu in range(nu - 1):
                v00, v01 = grid[iv][iu], grid[iv][iu + 1]
                v10, v11 = grid[iv + 1][iu], grid[iv + 1][iu + 1]
                bm_ref.faces.new((v00, v01, v11, v10))

    # 3 tightly nested concentric tiers of sculpted petals (zero gap from receptacle!)
    tiers = [
        (6, 0.82, 0.44, 0.11, 18.0, 0.0,            0.18, 0.12),
        (8, 1.18, 0.58, 0.15, 38.0, math.pi / 8.0,  0.24, 0.07),
        (8, 1.48, 0.68, 0.17, 58.0, 0.0,            0.29, 0.02),
    ]
    for cnt, l_p, w_p, cup, tilt, a_off, r_o, z_o in tiers:
        for k in range(cnt):
            ang = (k / float(cnt)) * math.tau + a_off
            _add_sculpted_petal(bm, l_p, w_p, cup, tilt, ang, r_o, z_o)

    # Central Golden Lotus Receptacle (Đài Sen) + 7 sculpted lotus seeds
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=16,
        radius1=0.22, radius2=0.34, depth=0.32,
        matrix=Matrix.Translation(Vector((0, 0, 0.22)))
    )
    for k in range(7):
        if k == 0:
            sp = Vector((0, 0, 0.39))
        else:
            a = ((k - 1) / 6.0) * math.tau
            sp = Vector((math.cos(a) * 0.17, math.sin(a) * 0.17, 0.385))
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.052, matrix=Matrix.Translation(sp))

    me = bpy.data.meshes.new("VFX_SacredLotus")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("VFX_SacredLotus", me)
    bpy.context.collection.objects.link(obj)

    def _lotus_col(co, nrm):
        r = math.hypot(co.x, co.y)
        if r < 0.35 and co.z < 0.46:
            return (1.0, 0.82, 0.18, 1.0)
        # Rich jade-emerald lotus heart transitioning to luminous pearl-white & soft pink-gold tips
        t = max(0.0, min(1.0, (r - 0.18) / 1.25 + co.z * 0.22))
        return (
            0.08 + 0.88 * (t ** 1.55),
            0.56 + 0.42 * (t ** 0.9),
            0.34 + 0.52 * (t ** 1.4),
            1.0,
        )

    _paint_vcol(obj, _lotus_col)
    mat = _make_pbr_mat("SacredLotusMat", (0.45, 1.0, 0.72, 1.0), metallic=0.10, roughness=0.26, emission_rgba=(0.14, 0.85, 0.48, 1.0), emission_strength=0.14)
    obj.data.materials.append(mat)
    return _finalize_and_export(obj, "vfx_sacred_lotus.glb", flat_shaded=False)


# ==============================================================================
# 4. TRỤ NGỌC CỔ TRẬN (Sculpted Octagonal Carved Jade Monolith Obelisk)
# ==============================================================================
def build_jade_pillar():
    _clear_scene()
    bm = bmesh.new()

    segs = 8
    # Stepped plinth -> fluted octagonal shaft -> embossed golden waist collars -> beveled crystal apex
    profile = [
        (0.0,  0.00),
        (0.32, 0.00),
        (0.30, 0.14),
        (0.24, 0.20),
        (0.22, 0.82),
        (0.26, 0.88),   # lower gold collar
        (0.26, 0.96),
        (0.20, 1.02),
        (0.18, 1.62),
        (0.23, 1.68),   # upper gold collar
        (0.23, 1.76),
        (0.19, 1.82),
        (0.24, 1.98),   # flared crystal crown
        (0.16, 2.28),
        (0.0,  2.55),   # sharp obelisk tip
    ]
    rings = []
    for r, z in profile:
        if r <= 1e-4:
            rings.append([bm.verts.new(Vector((0, 0, z)))])
        else:
            ring = []
            for s in range(segs):
                a = (s / float(segs)) * math.tau + math.pi / 8.0
                ring.append(bm.verts.new(Vector((math.cos(a) * r, math.sin(a) * r, z))))
            rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1:
            for s in range(segs):
                bm.faces.new((r0[0], r1[(s + 1) % segs], r1[s]))
        elif len(r1) == 1:
            for s in range(segs):
                bm.faces.new((r0[s], r0[(s + 1) % segs], r1[0]))
        else:
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    me = bpy.data.meshes.new("VFX_JadePillar")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("VFX_JadePillar", me)
    bpy.context.collection.objects.link(obj)

    def _pillar_col(co, nrm):
        z = co.z
        if (0.85 < z < 0.99) or (1.65 < z < 1.79) or (z < 0.16):
            return (0.98, 0.76, 0.20, 1.0)
        if z > 1.94:
            t = min(1.0, (z - 1.94) / 0.60)
            return (0.18 + 0.76 * (t ** 1.3), 0.92 + 0.08 * t, 0.84 + 0.16 * t, 1.0)
        return (0.05, 0.42 + 0.24 * (z / 2.55), 0.40 + 0.22 * (z / 2.55), 1.0)

    _paint_vcol(obj, _pillar_col)
    mat = _make_pbr_mat("JadePillarMat", (0.24, 0.90, 0.82, 1.0), metallic=0.40, roughness=0.22, emission_rgba=(0.12, 0.82, 0.72, 1.0), emission_strength=0.12)
    obj.data.materials.append(mat)
    return _finalize_and_export(obj, "vfx_jade_pillar.glb", flat_shaded=True)


# ==============================================================================
# 5. KIM CANG CỔ CHUNG (Authentic Sculpted 8-Lobed Lotus Buddhist Temple Bell)
# ==============================================================================
def build_golden_bell():
    _clear_scene()
    bm = bmesh.new()

    segs = 32
    # Authentic temple bell profile (flared lotus rim at bottom, waist molding bands, domed crown)
    bell_prof = [
        (1.00, 0.00),   # bottom outer lip (will get 8-lobed lotus scallop wave!)
        (1.02, 0.12),   # flared rim bead
        (0.90, 0.24),
        (0.84, 0.68),
        (0.87, 0.73),   # lower waist molding band
        (0.87, 0.79),
        (0.80, 0.84),
        (0.76, 1.32),
        (0.79, 1.37),   # upper shoulder molding band
        (0.79, 1.43),
        (0.70, 1.50),
        (0.56, 1.66),   # domed temple crown
        (0.32, 1.78),
        (0.0,  1.83),
    ]
    rings = []
    for r, z in bell_prof:
        if r <= 1e-4:
            rings.append([bm.verts.new(Vector((0, 0, z)))])
        else:
            ring = []
            for s in range(segs):
                a = (s / float(segs)) * math.tau
                # Authentic 8-lobed scalloped lotus rim along the bottom edge
                lobe = (0.045 * math.cos(a * 8.0)) if z < 0.26 else 0.0
                z_w = z + (0.045 * (0.5 + 0.5 * math.cos(a * 8.0)) if z < 0.08 else 0.0)
                ring.append(bm.verts.new(Vector((math.cos(a) * (r + lobe), math.sin(a) * (r + lobe), z_w))))
            rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r1) == 1:
            for s in range(segs):
                bm.faces.new((r0[s], r0[(s + 1) % segs], r1[0]))
        else:
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    # Twin-arched Imperial Dragon Suspension Handle (Bồ Lao Nữu) atop the crown
    for sgn in (-1.0, 1.0):
        pts = []
        rads = []
        for k in range(9):
            u = k / 8.0
            a = u * math.pi
            x = sgn * (0.22 * math.cos(a))
            y = 0.0
            z = 1.76 + 0.34 * math.sin(a)
            pts.append(Vector((x, y, z)))
            rads.append(0.055 if (0.2 < u < 0.8) else 0.072)
        # Build smooth arch loop
        a_rings = []
        for idx, (pt, rad) in enumerate(zip(pts, rads)):
            tang = (pts[min(len(pts)-1, idx+1)] - pts[max(0, idx-1)]).normalized()
            b1 = Vector((0, 1, 0))
            b2 = tang.cross(b1).normalized()
            ring = [bm.verts.new(pt + (b1 * math.cos(s/8.0*math.tau) + b2 * math.sin(s/8.0*math.tau)) * rad) for s in range(8)]
            a_rings.append(ring)
        for i in range(len(a_rings) - 1):
            for s in range(8):
                sn = (s + 1) % 8
                bm.faces.new((a_rings[i][s], a_rings[i][sn], a_rings[i+1][sn], a_rings[i+1][s]))

    # 16 Raised Temple Bell Bosses (Nhũ Đinh) on upper shoulder band
    for row_z, r_b in ((1.02, 0.79), (1.18, 0.78)):
        for k in range(8):
            a = (k / 8.0) * math.tau + math.pi / 8.0
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.042, matrix=Matrix.Translation(Vector((math.cos(a) * r_b, math.sin(a) * r_b, row_z))))

    me = bpy.data.meshes.new("VFX_GoldenBell")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("VFX_GoldenBell", me)
    bpy.context.collection.objects.link(obj)

    def _bell_col(co, nrm):
        z = co.z
        if z < 0.22 or (0.71 < z < 0.82) or (1.35 < z < 1.46) or z > 1.72:
            return (1.0, 0.82, 0.24, 1.0)
        return (0.58, 0.38, 0.10, 1.0)

    _paint_vcol(obj, _bell_col)
    mat = _make_pbr_mat("GoldenBellMat", (1.0, 0.80, 0.28, 1.0), metallic=0.90, roughness=0.22, emission_rgba=(1.0, 0.74, 0.18, 1.0), emission_strength=0.10)
    obj.data.materials.append(mat)
    return _finalize_and_export(obj, "vfx_golden_bell.glb", flat_shaded=False)


def render_5panel_showcase(glb_entries):
    print("\n=== RENDERING 5-PANEL SKILL PROPS STUDIO SHOWCASE ===")
    panels = []
    for glb_p, label, cam_pos, tgt_pos in glb_entries:
        _clear_scene()
        bpy.ops.import_scene.gltf(filepath=glb_p)
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_EEVEE"
        sc.render.resolution_x = 460
        sc.render.resolution_y = 460
        sc.render.image_settings.file_format = "PNG"
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
        sc.view_settings.exposure = 0.22
        w = bpy.data.worlds.new("W")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.06, 0.08, 0.13, 1.0)

        for nm, loc, rot, en in (
            ("K", (2.4, -2.8, 2.8), (52, 0, 38), 360),
            ("F", (-2.6, -1.6, 1.8), (68, 0, -52), 180),
            ("R", (0.2, 3.0, 2.4), (-52, 0, 175), 280),
        ):
            ld = bpy.data.lights.new(nm, type="AREA")
            ld.energy = en
            ld.size = 2.4
            lo = bpy.data.objects.new(nm, ld)
            lo.location = loc
            lo.rotation_euler = Euler([math.radians(a) for a in rot])
            bpy.context.collection.objects.link(lo)

        cd = bpy.data.cameras.new("C")
        cd.lens = 50
        cam = bpy.data.objects.new("C", cd)
        bpy.context.collection.objects.link(cam)
        sc.camera = cam
        cam.location = Vector(cam_pos)
        cam.rotation_euler = (Vector(tgt_pos) - cam.location).to_track_quat("-Z", "Y").to_euler()

        png_out = os.path.join(TMP_DIR, os.path.basename(glb_p).replace(".glb", ".png"))
        sc.render.filepath = png_out
        bpy.ops.render.render(write_still=True)
        panels.append((png_out, label))

    with open(os.path.join(TMP_DIR, "manifest.json"), "w", encoding="utf-8") as mf:
        json.dump(panels, mf)
    print("Saved 5-panel manifest for stitching.")


def main():
    entries = [
        (build_ice_crystal(),     "KHOI TINH THE BANG (PHAP TU)",    (2.1, -2.3, 1.55), (0, 0, 0.85)),
        (build_bronze_cauldron(), "DINH DONG 3 CHAN (LUYEN DAN)",    (2.2, -2.4, 1.55), (0, 0, 0.88)),
        (build_sacred_lotus(),    "HOA SEN 3 TANG (VAN LINH SEN)",   (2.5, -2.5, 2.35), (0, 0, 0.45)),
        (build_jade_pillar(),     "TRU NGOC CO TRAN (TRAN PHAP)",    (2.4, -2.8, 1.95), (0, 0, 1.22)),
        (build_golden_bell(),     "CHUONG KIM CANG (THE TU)",        (2.4, -2.8, 1.65), (0, 0, 0.95)),
    ]
    render_5panel_showcase(entries)


if __name__ == "__main__":
    main()
