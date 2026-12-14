"""
Professional Xianxia / Co Phong Architectural Generator for all 9 Tien Thanh Buildings.
Uses Blender 5.2 bmesh geometry with true concave-swept upturned eaves (phi diem),
sculpted hip/crest ridges, golden Chiwen dragon finials, dougong bracket friezes,
stepped Sumi-za carved stone plinths, stone balustrades, tapered crimson pillars with
drum bases, carved lattice doors/windows, hanging silk lanterns, and custom hero props.

Coordinate convention:
  Blender +X -> Godot +X
  Blender +Z -> Godot +Y (Up, minZ = 0.0)
  Blender -Y -> Godot +Z (Front facade facing the Grand Square)
  (Special: Loi Dai Arena has rot_y = -2.75 + PI in tien_thanh_builder.gd,
   so Blender +Y = Godot -Z faces the Grand Square -> grand stairs on +Y,
   Imperial Martial Archway on -Y!)

Run via Blender 5.2 CLI:
  blender --background --python tools/build_tien_thanh_buildings.py
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

TEX_DIR = r"d:\Games\game-3d\tools\_arch_tex_cache"
OUT_DIR = r"d:\Games\game-3d\assets_3d\tien_thanh\buildings"
os.makedirs(OUT_DIR, exist_ok=True)


# ==============================================================================
# MATERIAL FACTORY (Shared PBR Materials with Clean Textures, Low Draw Calls)
# ==============================================================================
def _load_img(filename: str, is_srgb: bool = True):
    path = os.path.join(TEX_DIR, filename)
    if not os.path.exists(path):
        raise FileNotFoundError(f"Missing texture: {path}")
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
    return img


def make_pbr_mat(name: str, tex_prefix: str, metallic: float = 0.0,
                 emission_prefix: str = "", emission_strength: float = 0.0,
                 tint=(1.0, 1.0, 1.0, 1.0), rough_mult: float = 1.0,
                 normal_strength: float = 1.0, flat_emissive_col=None):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if flat_emissive_col is not None:
        bsdf.inputs["Base Color"].default_value = (flat_emissive_col[0], flat_emissive_col[1], flat_emissive_col[2], 1.0)
        bsdf.inputs["Roughness"].default_value = 0.25
        bsdf.inputs["Emission Color"].default_value = (flat_emissive_col[0], flat_emissive_col[1], flat_emissive_col[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        return mat

    # Albedo
    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.image = _load_img(f"{tex_prefix}_alb.jpg", is_srgb=True)
    if tint != (1.0, 1.0, 1.0, 1.0):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = tint
        nt.links.new(tex_alb.outputs["Color"], mix.inputs["A"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness
    rgh_path = os.path.join(TEX_DIR, f"{tex_prefix}_rgh.jpg")
    if os.path.exists(rgh_path):
        tex_rgh = nt.nodes.new("ShaderNodeTexImage")
        tex_rgh.image = _load_img(f"{tex_prefix}_rgh.jpg", is_srgb=False)
        if abs(rough_mult - 1.0) > 0.01:
            math_n = nt.nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.inputs[1].default_value = rough_mult
            nt.links.new(tex_rgh.outputs["Color"], math_n.inputs[0])
            nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    # Normal (256x256 compact JPEG or PNG for ultra-light Mobile VRAM!)
    nrm_file = f"{tex_prefix}_nrm.jpg" if os.path.exists(os.path.join(TEX_DIR, f"{tex_prefix}_nrm.jpg")) else f"{tex_prefix}_nrm.png"
    if os.path.exists(os.path.join(TEX_DIR, nrm_file)):
        tex_nrm = nt.nodes.new("ShaderNodeTexImage")
        tex_nrm.image = _load_img(nrm_file, is_srgb=False)
        nrm_map = nt.nodes.new("ShaderNodeNormalMap")
        nrm_map.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_nrm.outputs["Color"], nrm_map.inputs["Color"])
        nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    # Emission map (lattice windows, Bagua floor runes)
    if emission_prefix and emission_strength > 0.0:
        emi_path = os.path.join(TEX_DIR, f"{emission_prefix}_emi.jpg")
        if os.path.exists(emi_path):
            tex_emi = nt.nodes.new("ShaderNodeTexImage")
            tex_emi.image = _load_img(f"{emission_prefix}_emi.jpg", is_srgb=True)
            nt.links.new(tex_emi.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


# ==============================================================================
# ARCHITECTURAL BMESH BUILDER (Clean UVs, Sharp/Smooth Control, 0 Flipped Normals)
# ==============================================================================
class ArchBuilder:
    def __init__(self, name: str):
        self.name = name
        self.bm = bmesh.new()
        self.uv_layer = self.bm.loops.layers.uv.new("UVMap")
        self.materials = []
        self.mat_idx = {}

    def mat(self, m) -> int:
        if m.name not in self.mat_idx:
            self.mat_idx[m.name] = len(self.materials)
            self.materials.append(m)
        return self.mat_idx[m.name]

    def _box_uv_faces(self, faces, uv_scale: float = 0.35):
        for f in faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for l in f.loops:
                co = l.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * uv_scale, co.y * uv_scale
                elif ax >= ay:
                    u, v = co.y * uv_scale, co.z * uv_scale
                else:
                    u, v = co.x * uv_scale, co.z * uv_scale
                l[self.uv_layer].uv = (u, v)

    def add_box(self, center, size, mat_id: int, rot_z: float = 0.0,
                uv_scale: float = 0.35, bevel: float = 0.0, smooth: bool = False):
        cx, cy, cz = center
        sx, sy, sz = size
        prev_faces = set(self.bm.faces)
        m = Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(rot_z, 4, 'Z') @ Matrix.Diagonal((sx, sy, sz, 1.0))
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        vset = set(ret["verts"])
        faces = [f for f in self.bm.faces if f not in prev_faces]
        if bevel > 0.0:
            edges = list({e for f in faces for e in f.edges})
            bmesh.ops.bevel(
                self.bm, geom=edges, offset=bevel, offset_type='OFFSET',
                segments=1, profile=0.5, affect='EDGES', clamp_overlap=True
            )
            faces = [f for f in self.bm.faces if f not in prev_faces]
        for f in faces:
            if not f.is_valid:
                continue
            f.material_index = mat_id
            f.smooth = smooth
        self._box_uv_faces([f for f in faces if f.is_valid], uv_scale)
        return faces

    def add_sloped_ramp(self, x: float, y_top: float, y_bot: float, z_top: float, z_bot: float,
                        width: float, mat_id: int, uv_scale: float = 0.45):
        """Solid sloped Imperial Dragon Ramp (Đan Bệ) aligned flush with stone stairs."""
        hw = width * 0.5
        pts = [
            (x - hw, y_top, z_bot), (x + hw, y_top, z_bot),
            (x + hw, y_bot, z_bot), (x - hw, y_bot, z_bot),
            (x - hw, y_top, z_top), (x + hw, y_top, z_top),
            (x + hw, y_bot, z_bot + 0.16), (x - hw, y_bot, z_bot + 0.16),
        ]
        vs = [self.bm.verts.new(p) for p in pts]
        quads = [
            (4, 5, 6, 7),  # Sloped top carved face
            (0, 3, 2, 1),  # Bottom
            (0, 1, 5, 4),  # Top back
            (3, 7, 6, 2),  # Front lip
            (0, 4, 7, 3),  # Left side
            (1, 2, 6, 5),  # Right side
        ]
        faces = []
        for q in quads:
            f = self.bm.faces.new([vs[i] for i in q])
            f.material_index = mat_id
            f.smooth = False
            faces.append(f)
        self._box_uv_faces(faces, uv_scale)

    def add_fitted_panel(self, center, width: float, height: float, depth: float,
                         mat_id: int, rot_z: float = 0.0):
        """A vertical architectural panel (lattice door/window) with UVs mapped exactly [0,1] on front/back."""
        cx, cy, cz = center
        hw, hd, hh = width * 0.5, depth * 0.5, height * 0.5
        R = Matrix.Rotation(rot_z, 4, 'Z')
        T = Matrix.Translation((cx, cy, cz))
        X = T @ R
        pts = [
            Vector((-hw, -hd, -hh)), Vector((hw, -hd, -hh)),
            Vector((hw, -hd, hh)),   Vector((-hw, -hd, hh)),
            Vector((-hw, hd, -hh)),  Vector((hw, hd, -hh)),
            Vector((hw, hd, hh)),    Vector((-hw, hd, hh)),
        ]
        vs = [self.bm.verts.new(X @ p) for p in pts]
        # Front (-Y), Back (+Y), Left, Right, Top, Bottom
        specs = [
            ((0, 1, 2, 3), [(0, 0), (1, 0), (1, 1), (0, 1)]),
            ((5, 4, 7, 6), [(0, 0), (1, 0), (1, 1), (0, 1)]),
            ((4, 0, 3, 7), [(0, 0), (0.08, 0), (0.08, 1), (0, 1)]),
            ((1, 5, 6, 2), [(0.92, 0), (1, 0), (1, 1), (0.92, 1)]),
            ((3, 2, 6, 7), [(0, 0.94), (1, 0.94), (1, 1), (0, 1)]),
            ((4, 5, 1, 0), [(0, 0), (1, 0), (1, 0.06), (0, 0.06)]),
        ]
        for idx4, uvs in specs:
            f = self.bm.faces.new([vs[i] for i in idx4])
            f.material_index = mat_id
            f.smooth = False
            for loop, uv in zip(f.loops, uvs):
                loop[self.uv_layer].uv = uv

    def add_cylinder(self, center, r_bot: float, r_top: float, height: float,
                     segs: int, mat_id: int, smooth: bool = True, rot_z: float = 0.0,
                     uv_scale_u: float = 1.0, uv_scale_v: float = 0.35, cap: bool = True,
                     planar_top_uv: bool = False):
        cx, cy, cz = center
        m = Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(rot_z, 4, 'Z')
        ret = bmesh.ops.create_cone(
            self.bm, cap_ends=cap, cap_tris=False, segments=segs,
            radius1=r_bot, radius2=r_top, depth=height, matrix=m
        )
        vset = set(ret["verts"])
        faces = [f for f in self.bm.faces if all(v in vset for v in f.verts)]
        inv_m = m.inverted()
        for f in faces:
            f.material_index = mat_id
            is_cap = abs(f.normal.z) > 0.85
            f.smooth = (smooth and not is_cap)
            for l in f.loops:
                local = inv_m @ l.vert.co
                if is_cap:
                    if planar_top_uv:
                        rr = max(r_bot, r_top, 0.01)
                        l[self.uv_layer].uv = (local.x / (2.0 * rr) + 0.5, local.y / (2.0 * rr) + 0.5)
                    else:
                        l[self.uv_layer].uv = (local.x * uv_scale_v, local.y * uv_scale_v)
                else:
                    ang = math.atan2(local.y, local.x) / (2.0 * math.pi) + 0.5
                    l[self.uv_layer].uv = (ang * uv_scale_u, (local.z + height * 0.5) * uv_scale_v)
        return faces

    def add_lathe(self, center, profile_rz, segs: int, mat_id: int, smooth: bool = True,
                  uv_scale_u: float = 1.0, uv_scale_v: float = 0.4):
        """Revolved profile [(radius, z_local), ...] around Z axis for cauldrons, finials, lanterns, drums."""
        cx, cy, cz = center
        rings = []
        for r, zl in profile_rz:
            ring = []
            for i in range(segs):
                a = i * 2.0 * math.pi / segs
                ring.append(self.bm.verts.new((cx + r * math.cos(a), cy + r * math.sin(a), cz + zl)))
            rings.append((ring, zl))
        for k in range(len(rings) - 1):
            r0, z0 = rings[k]
            r1, z1 = rings[k + 1]
            for i in range(segs):
                ni = (i + 1) % segs
                f = self.bm.faces.new([r0[i], r0[ni], r1[ni], r1[i]])
                f.material_index = mat_id
                f.smooth = smooth
                u0 = (i / segs) * uv_scale_u
                u1 = ((i + 1) / segs) * uv_scale_u
                for loop, uv in zip(f.loops, [(u0, z0 * uv_scale_v), (u1, z0 * uv_scale_v), (u1, z1 * uv_scale_v), (u0, z1 * uv_scale_v)]):
                    loop[self.uv_layer].uv = uv
        # Cap top and bottom if open
        if profile_rz[0][0] > 0.005:
            f = self.bm.faces.new(list(reversed(rings[0][0])))
            f.material_index = mat_id
            f.smooth = False
            self._box_uv_faces([f], 0.4)
        if profile_rz[-1][0] > 0.005:
            f = self.bm.faces.new(rings[-1][0])
            f.material_index = mat_id
            f.smooth = False
            self._box_uv_faces([f], 0.4)

    def add_tube_path(self, points, radius: float, segs: int, mat_id: int,
                      taper_end: float = 1.0, smooth: bool = True, uv_scale: float = 0.5):
        """Sweep a circular/hexagonal molding along a 3D curve (roof hip ridges, dragon eaves horns, railings)."""
        if len(points) < 2:
            return
        pts = [Vector(p) for p in points]
        rings = []
        cum_len = 0.0
        for idx, p in enumerate(pts):
            if idx > 0:
                cum_len += (p - pts[idx - 1]).length
            if idx == 0:
                tang = (pts[1] - pts[0]).normalized()
            elif idx == len(pts) - 1:
                tang = (pts[-1] - pts[-2]).normalized()
            else:
                tang = (pts[idx + 1] - pts[idx - 1]).normalized()
            up = Vector((0, 0, 1)) if abs(tang.z) < 0.92 else Vector((1, 0, 0))
            side = tang.cross(up).normalized()
            norm = side.cross(tang).normalized()
            t = idx / max(1, len(pts) - 1)
            rad = radius * (1.0 * (1.0 - t) + taper_end * t)
            ring = []
            for s in range(segs):
                a = s * 2.0 * math.pi / segs
                v = p + (side * math.cos(a) + norm * math.sin(a)) * rad
                ring.append(self.bm.verts.new(v))
            rings.append((ring, cum_len))
        for k in range(len(rings) - 1):
            r0, l0 = rings[k]
            r1, l1 = rings[k + 1]
            for s in range(segs):
                ns = (s + 1) % segs
                f = self.bm.faces.new([r0[s], r0[ns], r1[ns], r1[s]])
                f.material_index = mat_id
                f.smooth = smooth
                u0, u1 = s / segs, (s + 1) / segs
                for loop, uv in zip(f.loops, [(u0, l0 * uv_scale), (u1, l0 * uv_scale), (u1, l1 * uv_scale), (u0, l1 * uv_scale)]):
                    loop[self.uv_layer].uv = uv
        # End caps
        for cap_verts in (list(reversed(rings[0][0])), rings[-1][0]):
            f = self.bm.faces.new(cap_verts)
            f.material_index = mat_id
            f.smooth = False
            self._box_uv_faces([f], 0.5)

    # --------------------------------------------------------------------------
    # SIGNATURE XIANXIA ARCHITECTURAL ASSEMBLIES
    # --------------------------------------------------------------------------
    def add_sumiza_plinth(self, center, w: float, d: float, h: float,
                          mat_stone: int, mat_trim: int, stair_sides=("front",),
                          stair_w: float = 3.2, with_balustrade: bool = True):
        """Imperial multi-stepped Sumi-za marble/granite terrace with molded waist, stairs & carved balustrades."""
        cx, cy, cz = center
        # Bottom foundation flare
        self.add_box((cx, cy, cz + h * 0.14), (w + 0.55, d + 0.55, h * 0.28), mat_stone, uv_scale=0.28, bevel=0.04)
        # Recessed waist molding
        self.add_box((cx, cy, cz + h * 0.52), (w + 0.12, d + 0.12, h * 0.48), mat_stone, uv_scale=0.28)
        # Projecting upper terrace cornice deck
        self.add_box((cx, cy, cz + h * 0.88), (w + 0.48, d + 0.48, h * 0.24), mat_trim, uv_scale=0.30, bevel=0.04)

        top_z = cz + h
        # Grand steps on requested sides ("front" = -Y, "back" = +Y, "left" = -X, "right" = +X)
        n_steps = max(4, int(round(h / 0.22)))
        run_tot = max(1.4, h * 1.45)
        for side in stair_sides:
            for si in range(n_steps):
                frac = (si + 1) / n_steps
                step_h = h * (1.0 - si / n_steps)
                step_d = run_tot * (1.0 / n_steps) + 0.08
                off_out = run_tot * ((si + 0.5) / n_steps)
                if side == "front":
                    self.add_box((cx, cy - d * 0.5 - 0.20 - off_out, cz + step_h * 0.5), (stair_w, step_d, step_h), mat_stone, uv_scale=0.32)
                elif side == "back":
                    self.add_box((cx, cy + d * 0.5 + 0.20 + off_out, cz + step_h * 0.5), (stair_w, step_d, step_h), mat_stone, uv_scale=0.32)
                elif side == "left":
                    self.add_box((cx - w * 0.5 - 0.20 - off_out, cy, cz + step_h * 0.5), (step_d, stair_w, step_h), mat_stone, uv_scale=0.32)
                elif side == "right":
                    self.add_box((cx + w * 0.5 + 0.20 + off_out, cy, cz + step_h * 0.5), (step_d, stair_w, step_h), mat_stone, uv_scale=0.32)
            # Sloped carved stone cheek railings flanking stairs
            for sgn in (-1.0, 1.0):
                if side == "front":
                    y0, y1 = cy - d * 0.5 - 0.15, cy - d * 0.5 - 0.22 - run_tot
                    x_c = cx + sgn * (stair_w * 0.5 + 0.16)
                    self.add_tube_path([(x_c, y0, top_z + 0.58), (x_c, y1, cz + 0.42)], 0.14, 6, mat_trim, smooth=False)
                    self.add_box((x_c, (y0 + y1) * 0.5, cz + h * 0.35), (0.24, run_tot + 0.18, h * 0.70), mat_stone, uv_scale=0.34)
                    # Lotus newel post at foot of stairs
                    self.add_box((x_c, y1 - 0.06, cz + 0.36), (0.30, 0.30, 0.72), mat_trim, uv_scale=0.4, bevel=0.03)
                    self.add_lathe((x_c, y1 - 0.06, cz + 0.72), [(0.11, 0.0), (0.16, 0.10), (0.13, 0.22), (0.04, 0.30)], 8, mat_trim, smooth=True)
                elif side == "back":
                    y0, y1 = cy + d * 0.5 + 0.15, cy + d * 0.5 + 0.22 + run_tot
                    x_c = cx + sgn * (stair_w * 0.5 + 0.16)
                    self.add_tube_path([(x_c, y0, top_z + 0.58), (x_c, y1, cz + 0.42)], 0.14, 6, mat_trim, smooth=False)
                    self.add_box((x_c, (y0 + y1) * 0.5, cz + h * 0.35), (0.24, run_tot + 0.18, h * 0.70), mat_stone, uv_scale=0.34)
                    self.add_box((x_c, y1 + 0.06, cz + 0.36), (0.30, 0.30, 0.72), mat_trim, uv_scale=0.4, bevel=0.03)
                    self.add_lathe((x_c, y1 + 0.06, cz + 0.72), [(0.11, 0.0), (0.16, 0.10), (0.13, 0.22), (0.04, 0.30)], 8, mat_trim, smooth=True)

        # Carved perimeter marble balustrades (with gaps where stairs meet)
        if with_balustrade:
            hw, hd = w * 0.5 + 0.08, d * 0.5 + 0.08
            rail_h = 0.62
            gap_h = stair_w * 0.5 + 0.26
            def _rail_seg(p0, p1):
                p0v, p1v = Vector(p0), Vector(p1)
                dist = (p1v - p0v).length
                if dist < 0.4:
                    return
                mid = (p0v + p1v) * 0.5
                ang = math.atan2(p1v.y - p0v.y, p1v.x - p0v.x)
                # Top handrail + recessed carved panel + bottom sill
                self.add_box((mid.x, mid.y, top_z + rail_h), (dist, 0.18, 0.12), mat_trim, rot_z=ang, uv_scale=0.4, bevel=0.02)
                self.add_box((mid.x, mid.y, top_z + rail_h * 0.46), (dist - 0.16, 0.10, rail_h * 0.62), mat_stone, rot_z=ang, uv_scale=0.4)
                # Corner/interval lotus posts (clean low-poly for Mobile FPS!)
                n_p = max(2, int(round(dist / 2.6)) + 1)
                for pi in range(n_p):
                    pt = p0v.lerp(p1v, pi / max(1, n_p - 1))
                    self.add_box((pt.x, pt.y, top_z + rail_h * 0.55), (0.24, 0.24, rail_h * 1.15), mat_trim, uv_scale=0.45)
                    self.add_cylinder((pt.x, pt.y, top_z + rail_h * 1.20), 0.13, 0.05, 0.20, 6, mat_trim, smooth=True)

            # Front (-Y)
            if "front" in stair_sides:
                _rail_seg((cx - hw, cy - hd, 0), (cx - gap_h, cy - hd, 0))
                _rail_seg((cx + gap_h, cy - hd, 0), (cx + hw, cy - hd, 0))
            else:
                _rail_seg((cx - hw, cy - hd, 0), (cx + hw, cy - hd, 0))
            # Back (+Y)
            if "back" in stair_sides:
                _rail_seg((cx - hw, cy + hd, 0), (cx - gap_h, cy + hd, 0))
                _rail_seg((cx + gap_h, cy + hd, 0), (cx + hw, cy + hd, 0))
            else:
                _rail_seg((cx - hw, cy + hd, 0), (cx + hw, cy + hd, 0))
            # Left (-X) & Right (+X)
            _rail_seg((cx - hw, cy - hd, 0), (cx - hw, cy + hd, 0))
            _rail_seg((cx + hw, cy - hd, 0), (cx + hw, cy + hd, 0))

    def add_crimson_pillar(self, x: float, y: float, z0: float, height: float,
                           radius: float, mat_wood: int, mat_stone: int, mat_gold: int):
        """Authentic tapered crimson lacquer pillar with carved octagonal drum base & gold collars."""
        # Carved marble drum plinth (chân tảng)
        self.add_cylinder((x, y, z0 + 0.14), radius * 1.65, radius * 1.42, 0.28, 8, mat_stone, smooth=False, uv_scale_v=0.5)
        self.add_cylinder((x, y, z0 + 0.34), radius * 1.28, radius * 1.06, 0.14, 8, mat_gold, smooth=True, uv_scale_v=0.6)
        # Main lacquered crimson column (subtle entasis taper, 8 smooth sides = crisp & fast on Mobile!)
        shaft_h = max(0.5, height - 0.38)
        self.add_cylinder((x, y, z0 + 0.38 + shaft_h * 0.5), radius, radius * 0.91, shaft_h, 8, mat_wood, smooth=True, uv_scale_u=1.0, uv_scale_v=0.35)
        # Upper gold collar & dougong capital block
        self.add_cylinder((x, y, z0 + height - 0.16), radius * 1.12, radius * 1.18, 0.16, 8, mat_gold, smooth=True, uv_scale_v=0.6)
        self.add_box((x, y, z0 + height - 0.04), (radius * 2.7, radius * 2.7, 0.16), mat_gold, uv_scale=0.5)

    def add_dougong_frieze(self, center, w: float, d: float, z_top: float,
                           mat_ebony: int, mat_gold: int, step_spacing: float = 1.65):
        """Rhythmic carved Dougong bracket clusters & timber architrave beam supporting overhanging eaves."""
        cx, cy = center[0], center[1]
        # Main architrave fascia beam + gold trim strip
        self.add_box((cx, cy, z_top - 0.24), (w + 0.24, d + 0.24, 0.28), mat_ebony, uv_scale=0.35)
        self.add_box((cx, cy, z_top - 0.06), (w + 0.42, d + 0.42, 0.12), mat_gold, uv_scale=0.45)
        # Stepped bracket corbels around all 4 sides
        nx = max(3, int(round(w / step_spacing)))
        ny = max(3, int(round(d / step_spacing)))
        for i in range(nx):
            t = (i + 0.5) / nx - 0.5
            bx = cx + t * (w - 0.4)
            for sgn in (-1.0, 1.0):
                by = cy + sgn * (d * 0.5 + 0.16)
                self.add_box((bx, by, z_top - 0.16), (0.34, 0.44, 0.22), mat_ebony, uv_scale=0.5)
                self.add_box((bx, by + sgn * 0.12, z_top - 0.02), (0.48, 0.54, 0.12), mat_gold, uv_scale=0.5)
        for j in range(ny):
            t = (j + 0.5) / ny - 0.5
            by = cy + t * (d - 0.4)
            for sgn in (-1.0, 1.0):
                bx = cx + sgn * (w * 0.5 + 0.16)
                self.add_box((bx, by, z_top - 0.16), (0.44, 0.34, 0.22), mat_ebony, uv_scale=0.5)
                self.add_box((bx + sgn * 0.12, by, z_top - 0.02), (0.54, 0.48, 0.12), mat_gold, uv_scale=0.5)

    def add_curved_hip_roof(self, center, eave_w: float, eave_d: float,
                            ridge_w: float, height: float,
                            mat_tile: int, mat_ridge: int, mat_soffit: int,
                            corner_lift: float = 0.72, corner_flare: float = 0.70,
                            add_chiwen: bool = True, add_central_pearl: bool = False):
        """
        Authentic Chinese Xieshan / Wudian curved concave hip-and-ridge roof:
        - Concave downward sweep (t^1.52)
        - Sweeping upturned flying-eave corners (phi diem)
        - Thick curved ridge beams + corner dragon-tail eaves horns
        - Dark timber soffit underside (so looking from low angles never sees hollow air!)
        - Golden Chiwen finials on main ridge ends
        """
        cx, cy, z0 = center
        hw, hd = eave_w * 0.5, eave_d * 0.5
        hrw = min(ridge_w * 0.5, hw - 0.6)
        hrd = 0.06  # Narrow top ridge thickness

        nu = 6   # Silky curved sweep while keeping Mobile triangle count super light!
        nv = 4   # Smooth concave downward curve (ridge -> eaves)

        def eval_roof_pt(side: str, u_norm: float, v_norm: float) -> Vector:
            """u_norm in [-1, 1] along eaves width, v_norm in [0, 1] from ridge(0) to eaves(1)."""
            # Concave sag curve: steep near ridge, sweeping flat near eaves
            z_base = z0 + height * ((1.0 - v_norm) ** 1.48)
            # Corner upturned phi diem sweep strongest near |u_norm|=1 and v_norm=1
            corner_w = (abs(u_norm) ** 2.4) * (v_norm ** 1.85)
            z = z_base + corner_lift * corner_w
            flare = 1.0 + (corner_flare / max(hw, hd)) * corner_w
            if side == "front":
                x_r = u_norm * hrw
                x_e = u_norm * hw
                y_r = -hrd
                y_e = -hd
                x = (x_r * (1.0 - v_norm) + x_e * v_norm) * flare
                y = (y_r * (1.0 - v_norm) + y_e * v_norm) * flare
            elif side == "back":
                x_r = -u_norm * hrw
                x_e = -u_norm * hw
                y_r = hrd
                y_e = hd
                x = (x_r * (1.0 - v_norm) + x_e * v_norm) * flare
                y = (y_r * (1.0 - v_norm) + y_e * v_norm) * flare
            elif side == "left":
                x_r = -hrw
                x_e = -hw
                y_r = -u_norm * hrd
                y_e = -u_norm * hd
                x = (x_r * (1.0 - v_norm) + x_e * v_norm) * flare
                y = (y_r * (1.0 - v_norm) + y_e * v_norm) * flare
            else:  # right
                x_r = hrw
                x_e = hw
                y_r = u_norm * hrd
                y_e = u_norm * hd
                x = (x_r * (1.0 - v_norm) + x_e * v_norm) * flare
                y = (y_r * (1.0 - v_norm) + y_e * v_norm) * flare
            return Vector((cx + x, cy + y, z))

        # 1. Four concave tiled slopes (top surface + dark timber soffit underside thickness)
        thick = Vector((0.0, 0.0, -0.22))
        for side in ("front", "back", "left", "right"):
            span = eave_w if side in ("front", "back") else eave_d
            slope_len = math.hypot(height, (eave_d if side in ("front", "back") else eave_w) * 0.5)
            uv_u_rep = max(1.5, span * 0.42)
            uv_v_rep = max(1.0, slope_len * 0.45)

            top_grid = []
            bot_grid = []
            for iv in range(nv + 1):
                vn = iv / nv
                t_row = []
                b_row = []
                for iu in range(nu + 1):
                    un = (iu / nu) * 2.0 - 1.0
                    p = eval_roof_pt(side, un, vn)
                    t_row.append(self.bm.verts.new(p))
                    b_row.append(self.bm.verts.new(p + thick))
                top_grid.append(t_row)
                bot_grid.append(b_row)

            for iv in range(nv):
                v0 = (iv / nv) * uv_v_rep
                v1 = ((iv + 1) / nv) * uv_v_rep
                for iu in range(nu):
                    u0 = (iu / nu) * uv_u_rep
                    u1 = ((iu + 1) / nu) * uv_u_rep
                    # Top glazed tile face
                    ft = self.bm.faces.new([top_grid[iv][iu], top_grid[iv + 1][iu], top_grid[iv + 1][iu + 1], top_grid[iv][iu + 1]])
                    ft.material_index = mat_tile
                    ft.smooth = True
                    for loop, uv in zip(ft.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                        loop[self.uv_layer].uv = uv
                    # Underside soffit face
                    fb = self.bm.faces.new([bot_grid[iv][iu], bot_grid[iv][iu + 1], bot_grid[iv + 1][iu + 1], bot_grid[iv + 1][iu]])
                    fb.material_index = mat_soffit
                    fb.smooth = False
                    for loop, uv in zip(fb.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                        loop[self.uv_layer].uv = uv
            # Eave fascia front lip closing top & bottom at vn=1
            for iu in range(nu):
                fl = self.bm.faces.new([top_grid[nv][iu], bot_grid[nv][iu], bot_grid[nv][iu + 1], top_grid[nv][iu + 1]])
                fl.material_index = mat_ridge
                fl.smooth = False
                self._box_uv_faces([fl], 0.5)

        # 2. Main top crest ridge beam (chính tích)
        ridge_pts = [Vector((cx - hrw - 0.15, cy, z0 + height + 0.14)),
                     Vector((cx, cy, z0 + height + 0.10)),
                     Vector((cx + hrw + 0.15, cy, z0 + height + 0.14))]
        self.add_tube_path(ridge_pts, 0.22, 6, mat_ridge, smooth=False)

        # 3. Four sweeping diagonal corner hip ridges ending in upturned dragon-tail tips (đầu đao)
        for sx in (-1.0, 1.0):
            for sy in (-1.0, 1.0):
                hip_pts = []
                for iv in range(nv + 1):
                    vn = iv / nv
                    p = eval_roof_pt("front" if sy < 0 else "back", sx if sy < 0 else -sx, vn)
                    hip_pts.append(p + Vector((0, 0, 0.12)))
                # Dramatic upturned curved eaves horn extension!
                tip = hip_pts[-1]
                out_dir = Vector((sx, sy, 0.0)).normalized()
                hip_pts.append(tip + out_dir * 0.45 + Vector((0, 0, 0.32)))
                hip_pts.append(tip + out_dir * 0.62 + Vector((0, 0, 0.66)))
                self.add_tube_path(hip_pts, 0.16, 6, mat_ridge, taper_end=0.30, smooth=True)

        # 4. Sculpted Golden Chiwen (Kìm Nóc) dragon ridge ornaments at both ends of main ridge
        if add_chiwen:
            for sgn in (-1.0, 1.0):
                rx = cx + sgn * (hrw + 0.08)
                rz = z0 + height + 0.14
                chi_pts = [
                    (rx, cy, rz),
                    (rx + sgn * 0.16, cy, rz + 0.38),
                    (rx - sgn * 0.06, cy, rz + 0.72),
                    (rx - sgn * 0.22, cy, rz + 0.94),
                ]
                self.add_tube_path(chi_pts, 0.22, 6, mat_ridge, taper_end=0.35, smooth=True)

        # 5. Optional Celestial Lotus-Pearl Finial (Bảo Đảnh) at roof center
        if add_central_pearl:
            self.add_lathe(
                (cx, cy, z0 + height + 0.14),
                [(0.34, 0.0), (0.44, 0.16), (0.20, 0.36), (0.32, 0.58),
                 (0.26, 0.80), (0.10, 0.96), (0.16, 1.12), (0.02, 1.38)],
                10, mat_ridge, smooth=True
            )

    def add_curved_octagonal_roof(self, center, radius: float, height: float,
                                  mat_tile: int, mat_ridge: int, mat_soffit: int,
                                  corner_lift: float = 0.62, corner_flare: float = 0.55,
                                  add_spire: bool = True, rot_offset: float = math.pi / 8.0,
                                  hollow_top_radius: float = 0.0):
        """Sweeping 8-sided upturned pagoda / pavilion roof (Cửu Trọng Bảo Tháp / Bát Giác Đình)."""
        cx, cy, z0 = center
        sides = 8
        nu = 2
        nv = 4
        thick = Vector((0.0, 0.0, -0.20))

        def eval_oct_pt(side_i: int, u_frac: float, vn: float) -> Vector:
            a0 = rot_offset + side_i * (2.0 * math.pi / sides)
            a1 = rot_offset + (side_i + 1) * (2.0 * math.pi / sides)
            p0_e = Vector((math.cos(a0) * radius, math.sin(a0) * radius))
            p1_e = Vector((math.cos(a1) * radius, math.sin(a1) * radius))
            p0_r = Vector((math.cos(a0) * hollow_top_radius, math.sin(a0) * hollow_top_radius))
            p1_r = Vector((math.cos(a1) * hollow_top_radius, math.sin(a1) * hollow_top_radius))
            e_xy = p0_e.lerp(p1_e, u_frac)
            r_xy = p0_r.lerp(p1_r, u_frac)
            xy = r_xy.lerp(e_xy, vn)
            u_edge = abs(u_frac * 2.0 - 1.0)
            cw = (u_edge ** 2.2) * (vn ** 1.8)
            xy *= (1.0 + (corner_flare / max(radius, 0.5)) * cw)
            z = z0 + height * ((1.0 - vn) ** 1.48) + corner_lift * cw
            return Vector((cx + xy.x, cy + xy.y, z))

        edge_len = 2.0 * radius * math.sin(math.pi / sides)
        slope_len = math.hypot(height, radius - hollow_top_radius)
        uv_u_rep = max(1.2, edge_len * 0.45)
        uv_v_rep = max(1.0, slope_len * 0.48)

        for si in range(sides):
            t_grid, b_grid = [], []
            for iv in range(nv + 1):
                vn = iv / nv
                tr, br = [], []
                for iu in range(nu + 1):
                    uf = iu / nu
                    p = eval_oct_pt(si, uf, vn)
                    tr.append(self.bm.verts.new(p))
                    br.append(self.bm.verts.new(p + thick))
                t_grid.append(tr)
                b_grid.append(br)
            for iv in range(nv):
                v0, v1 = (iv / nv) * uv_v_rep, ((iv + 1) / nv) * uv_v_rep
                for iu in range(nu):
                    u0, u1 = (iu / nu) * uv_u_rep, ((iu + 1) / nu) * uv_u_rep
                    ft = self.bm.faces.new([t_grid[iv][iu], t_grid[iv + 1][iu], t_grid[iv + 1][iu + 1], t_grid[iv][iu + 1]])
                    ft.material_index = mat_tile
                    ft.smooth = True
                    for loop, uv in zip(ft.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                        loop[self.uv_layer].uv = uv
                    fb = self.bm.faces.new([b_grid[iv][iu], b_grid[iv][iu + 1], b_grid[iv + 1][iu + 1], b_grid[iv + 1][iu]])
                    fb.material_index = mat_soffit
                    fb.smooth = False
                    for loop, uv in zip(fb.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                        loop[self.uv_layer].uv = uv
            for iu in range(nu):
                fl = self.bm.faces.new([t_grid[nv][iu], b_grid[nv][iu], b_grid[nv][iu + 1], t_grid[nv][iu + 1]])
                fl.material_index = mat_ridge
                fl.smooth = False
                self._box_uv_faces([fl], 0.5)

            # Sweeping diagonal ridge with upturned eaves tip at each of the 8 corners
            hip = [eval_oct_pt(si, 0.0, iv / nv) + Vector((0, 0, 0.10)) for iv in range(nv + 1)]
            a0 = rot_offset + si * (2.0 * math.pi / sides)
            out_dir = Vector((math.cos(a0), math.sin(a0), 0.0))
            tip = hip[-1]
            hip.append(tip + out_dir * 0.36 + Vector((0, 0, 0.28)))
            hip.append(tip + out_dir * 0.48 + Vector((0, 0, 0.54)))
            self.add_tube_path(hip, 0.13, 5, mat_ridge, taper_end=0.28, smooth=True)

        if add_spire and hollow_top_radius < 0.1:
            self.add_lathe(
                (cx, cy, z0 + height - 0.05),
                [(0.52, 0.0), (0.36, 0.22), (0.46, 0.40), (0.20, 0.68),
                 (0.30, 0.94), (0.14, 1.24), (0.22, 1.46), (0.08, 1.72), (0.015, 2.05)],
                10, mat_ridge, smooth=True
            )

    def add_lantern(self, x: float, y: float, z_top: float, mat_gold: int, mat_glow: int, scale: float = 1.0):
        """Hanging ribbed silk palace lantern (emissive warm glow for Night cycle!)."""
        s = scale
        # Suspension rod
        self.add_cylinder((x, y, z_top - 0.18 * s), 0.025 * s, 0.025 * s, 0.36 * s, 6, mat_gold, smooth=False)
        # Top cap
        self.add_cylinder((x, y, z_top - 0.38 * s), 0.16 * s, 0.12 * s, 0.09 * s, 8, mat_gold, smooth=False)
        # Glowing silk body
        self.add_lathe(
            (x, y, z_top - 0.92 * s),
            [(0.14 * s, 0.0), (0.27 * s, 0.12 * s), (0.30 * s, 0.26 * s),
             (0.27 * s, 0.40 * s), (0.14 * s, 0.52 * s)],
            8, mat_glow, smooth=True
        )
        # Bottom cap & golden tassel
        self.add_cylinder((x, y, z_top - 0.96 * s), 0.11 * s, 0.15 * s, 0.08 * s, 8, mat_gold, smooth=False)
        self.add_cylinder((x, y, z_top - 1.15 * s), 0.03 * s, 0.06 * s, 0.30 * s, 6, mat_gold, smooth=False)

    def add_plaque(self, x: float, y: float, z: float, w: float, h: float,
                   mat_ebony: int, mat_gold: int, rot_z: float = 0.0):
        """Ornate gold-framed Imperial Plaque (Hoành Phi) above entrance."""
        self.add_box((x, y, z), (w + 0.26, 0.16, h + 0.22), mat_gold, rot_z=rot_z, uv_scale=0.5, bevel=0.03)
        self.add_box((x, y - 0.03 * math.cos(rot_z), z), (w, 0.14, h), mat_ebony, rot_z=rot_z, uv_scale=0.5)

    def add_bronze_cauldron(self, x: float, y: float, z0: float, scale: float,
                            mat_bronze: int, mat_gold: int, mat_fire: int):
        """Sculpted 3-legged Imperial Bronze Alchemy Cauldron / Incense Tripod (Đan Đỉnh)."""
        s = scale
        # 3 curved bronze legs
        for i in range(3):
            a = i * 2.0 * math.pi / 3.0 + math.pi / 6.0
            pts = [
                (x + math.cos(a) * 0.62 * s, y + math.sin(a) * 0.62 * s, z0),
                (x + math.cos(a) * 0.54 * s, y + math.sin(a) * 0.54 * s, z0 + 0.45 * s),
                (x + math.cos(a) * 0.46 * s, y + math.sin(a) * 0.46 * s, z0 + 0.85 * s),
            ]
            self.add_tube_path(pts, 0.12 * s, 6, mat_bronze, taper_end=0.85, smooth=True)
        # Main belly & rim
        self.add_lathe(
            (x, y, z0 + 0.60 * s),
            [(0.32 * s, 0.0), (0.76 * s, 0.25 * s), (0.86 * s, 0.60 * s),
             (0.72 * s, 0.96 * s), (0.82 * s, 1.12 * s), (0.64 * s, 1.14 * s)],
            12, mat_bronze, smooth=True
        )
        # Gold belly relief ring
        self.add_cylinder((x, y, z0 + 1.22 * s), 0.89 * s, 0.89 * s, 0.14 * s, 12, mat_gold, smooth=True)
        # Twin vertical dragon-ear handles
        for sgn in (-1.0, 1.0):
            pts = [
                (x + sgn * 0.78 * s, y, z0 + 1.56 * s),
                (x + sgn * 0.96 * s, y, z0 + 1.84 * s),
                (x + sgn * 0.88 * s, y, z0 + 2.12 * s),
                (x + sgn * 0.68 * s, y, z0 + 2.06 * s),
            ]
            self.add_tube_path(pts, 0.075 * s, 6, mat_gold, smooth=True)
        # Glowing spiritual flame core inside cauldron mouth
        self.add_lathe(
            (x, y, z0 + 1.62 * s),
            [(0.52 * s, 0.0), (0.46 * s, 0.18 * s), (0.28 * s, 0.42 * s), (0.04 * s, 0.68 * s)],
            8, mat_fire, smooth=True
        )

    def add_core_hall_body(self, center, w: float, d: float, h: float,
                           mat_plaster: int, mat_crimson: int, mat_ebony: int,
                           mat_gold: int, mat_stone: int, mat_window: int,
                           n_front_bays: int = 3, with_veranda_pillars: bool = True,
                           veranda_pad: float = 1.05):
        """Detailed Xianxia hall body: plastered walls, timber framing, recessed carved lattice doors & colonnade."""
        cx, cy, z0 = center
        # Main enclosed hall core (with timber wainscoting base & upper timber frieze)
        self.add_box((cx, cy, z0 + h * 0.14), (w + 0.06, d + 0.06, h * 0.28), mat_crimson, uv_scale=0.35)
        self.add_box((cx, cy, z0 + h * 0.58), (w, d, h * 0.64), mat_plaster, uv_scale=0.32)
        self.add_box((cx, cy, z0 + h * 0.94), (w + 0.12, d + 0.12, h * 0.14), mat_ebony, uv_scale=0.35)

        # Front carved lattice double doors & side lattice windows
        bay_w = (w - 0.8) / max(1, n_front_bays)
        for bi in range(n_front_bays):
            bx = cx + (bi + 0.5 - n_front_bays * 0.5) * bay_w
            is_center = (bi == n_front_bays // 2)
            pw = bay_w * (0.76 if is_center else 0.68)
            ph = h * (0.76 if is_center else 0.56)
            pz = z0 + (ph * 0.5 + 0.04 if is_center else h * 0.56)
            # Carved ebony window/door surround frame
            self.add_box((bx, cy - d * 0.5 - 0.04, pz), (pw + 0.20, 0.14, ph + 0.18), mat_ebony, uv_scale=0.45)
            self.add_fitted_panel((bx, cy - d * 0.5 - 0.07, pz), pw, ph, 0.10, mat_window, rot_z=0.0)
            # Back facade matching lattice window
            self.add_box((bx, cy + d * 0.5 + 0.04, z0 + h * 0.56), (pw * 0.86 + 0.18, 0.14, h * 0.50 + 0.16), mat_ebony, uv_scale=0.45)
            self.add_fitted_panel((bx, cy + d * 0.5 + 0.07, z0 + h * 0.56), pw * 0.86, h * 0.50, 0.10, mat_window, rot_z=math.pi)

        # Side facade lattice windows
        n_side = max(1, int(round(d / 3.8)))
        sbay = (d - 0.8) / n_side
        for si in range(n_side):
            sy = cy + (si + 0.5 - n_side * 0.5) * sbay
            sw = sbay * 0.64
            sh = h * 0.52
            for sgn, rz in ((-1.0, math.pi * 0.5), (1.0, -math.pi * 0.5)):
                self.add_box((cx + sgn * (w * 0.5 + 0.04), sy, z0 + h * 0.56), (0.14, sw + 0.18, sh + 0.16), mat_ebony, uv_scale=0.45)
                self.add_fitted_panel((cx + sgn * (w * 0.5 + 0.07), sy, z0 + h * 0.56), sw, sh, 0.10, mat_window, rot_z=rz)

        # Exterior colonnade of tapered crimson pillars
        if with_veranda_pillars:
            pw_col = w * 0.5 + veranda_pad
            pd_col = d * 0.5 + veranda_pad
            n_px = max(4, n_front_bays + 1)
            for ix in range(n_px):
                px = cx + (ix / max(1, n_px - 1) - 0.5) * (pw_col * 2.0)
                for sy in (-pd_col, pd_col):
                    self.add_crimson_pillar(px, cy + sy, z0, h, 0.21, mat_crimson, mat_stone, mat_gold)
            # Intermediate side pillars
            n_py = max(2, int(round(d / 4.2)))
            for iy in range(1, n_py):
                py = cy + (iy / n_py - 0.5) * (pd_col * 2.0)
                for sx in (-pw_col, pw_col):
                    self.add_crimson_pillar(cx + sx, py, z0, h, 0.21, mat_crimson, mat_stone, mat_gold)

    def build_object(self):
        # Ensure 100% outward consistent normals (0 flipped normals!)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        # Shift so minZ == 0.0 cleanly
        min_z = min(v.co.z for v in self.bm.verts)
        if abs(min_z) > 1e-5:
            bmesh.ops.translate(self.bm, verts=self.bm.verts, vec=(0.0, 0.0, -min_z))

        mesh = bpy.data.meshes.new(self.name + "_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m in self.materials:
            mesh.materials.append(m)

        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        return obj


# ==============================================================================
# SHARED PALETTE INITIALIZER PER FRESH SCENE
# ==============================================================================
def get_mats():
    return {
        "roof_gold":     make_pbr_mat("M_RoofGold",     "roof_gold",     metallic=0.22, rough_mult=0.95, normal_strength=1.25),
        "roof_azure":    make_pbr_mat("M_RoofAzure",    "roof_azure",    metallic=0.10, rough_mult=0.95, normal_strength=1.25),
        "roof_jade":     make_pbr_mat("M_RoofJade",     "roof_jade",     metallic=0.10, rough_mult=0.95, normal_strength=1.25),
        "roof_crimson":  make_pbr_mat("M_RoofCrimson",  "roof_crimson",  metallic=0.08, rough_mult=0.95, normal_strength=1.25),
        "roof_slate":    make_pbr_mat("M_RoofSlate",    "roof_slate",    metallic=0.18, rough_mult=0.95, normal_strength=1.25),
        "stone_marble":  make_pbr_mat("M_StoneMarble",  "stone_marble",  metallic=0.0,  rough_mult=1.0,  normal_strength=1.10),
        "stone_granite": make_pbr_mat("M_StoneGranite", "stone_granite", metallic=0.0,  rough_mult=1.0,  normal_strength=1.15),
        "wood_crimson":  make_pbr_mat("M_WoodCrimson",  "wood_crimson",  metallic=0.04, rough_mult=0.95, normal_strength=0.95),
        "wood_ebony":    make_pbr_mat("M_WoodEbony",    "wood_ebony",    metallic=0.02, rough_mult=1.0,  normal_strength=0.95),
        "plaster_ivory": make_pbr_mat("M_PlasterIvory", "plaster_ivory", metallic=0.0,  rough_mult=1.0,  normal_strength=0.80),
        "metal_gold":    make_pbr_mat("M_MetalGold",    "metal_gold",    metallic=0.86, rough_mult=0.92, normal_strength=1.05),
        "metal_bronze":  make_pbr_mat("M_MetalBronze",  "metal_bronze",  metallic=0.78, rough_mult=1.0,  normal_strength=1.10),
        "window_warm":   make_pbr_mat("M_WindowWarm",   "window_warm",   metallic=0.05, emission_prefix="window_warm", emission_strength=0.72, normal_strength=1.15),
        "window_jade":   make_pbr_mat("M_WindowJade",   "window_jade",   metallic=0.05, emission_prefix="window_jade", emission_strength=0.78, normal_strength=1.15),
        "bagua_gold":    make_pbr_mat("M_BaguaGold",    "bagua_gold",    metallic=0.08, emission_prefix="bagua_gold",  emission_strength=0.65, normal_strength=1.10),
        "bagua_azure":   make_pbr_mat("M_BaguaAzure",   "bagua_azure",   metallic=0.08, emission_prefix="bagua_azure", emission_strength=0.95, normal_strength=1.10),
        "glow_lantern":  make_pbr_mat("M_GlowLantern",  "",              flat_emissive_col=(1.0, 0.56, 0.18), emission_strength=2.2),
        "glow_jade":     make_pbr_mat("M_GlowJade",     "",              flat_emissive_col=(0.24, 0.96, 0.78), emission_strength=2.4),
        "glow_azure":    make_pbr_mat("M_GlowAzure",    "",              flat_emissive_col=(0.25, 0.84, 1.00), emission_strength=2.6),
        "glow_forge":    make_pbr_mat("M_GlowForge",    "",              flat_emissive_col=(1.0, 0.42, 0.08), emission_strength=3.0),
    }


# ==============================================================================
# 1. ĐẠI ĐIỆN CHƯỞNG MÔN — IMPERIAL GRAND PATRIARCH HALL (20.4m x 16.4m x 11.2m)
# ==============================================================================
def build_dai_dien_tong_mon(mats):
    b = ArchBuilder("DaiDienTongMon")
    m_roof = b.mat(mats["roof_gold"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_gran = b.mat(mats["stone_granite"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_warm"])
    m_brnz = b.mat(mats["metal_bronze"])
    m_lant = b.mat(mats["glow_lantern"])

    # Grand 2-tier Imperial Marble Sumi-za Plinth
    b.add_sumiza_plinth((0, 0, 0.0), 18.6, 13.4, 1.55, m_stone, m_stone, stair_sides=("front",), stair_w=5.6, with_balustrade=True)
    # Sloped Imperial Carved Dragon Ramp (Đan Bệ) cleanly above the central staircase!
    b.add_sloped_ramp(0.0, -6.78, -9.28, 1.72, 0.14, 1.48, m_gold, uv_scale=0.45)

    z1 = 1.55
    # Ground Floor Grand Hall (5 wide bays + perimeter crimson colonnade)
    b.add_core_hall_body((0, 0.2, z1), 13.8, 8.6, 3.65, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=5, veranda_pad=1.25)
    b.add_dougong_frieze((0, 0.2), 16.4, 11.2, z1 + 3.65, m_ebon, m_gold, step_spacing=1.85)
    # Lower Sweeping Eaves Skirt Roof (joins seamlessly into 2nd floor waist!)
    b.add_curved_hip_roof((0, 0.2, z1 + 3.62), 19.6, 14.2, 9.6, 1.92, m_roof, m_gold, m_ebon,
                          corner_lift=0.82, corner_flare=0.78, add_chiwen=False)

    # Upper Imperial Clerestory Hall Tier (2nd Story)
    z2 = z1 + 4.98
    b.add_core_hall_body((0, 0.2, z2), 9.8, 5.8, 2.30, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=0.82)
    b.add_dougong_frieze((0, 0.2), 11.5, 7.5, z2 + 2.30, m_ebon, m_gold, step_spacing=1.65)
    # Grand Upper Imperial Gold Roof with Golden Chiwen & Celestial Lotus Pearl
    b.add_curved_hip_roof((0, 0.2, z2 + 2.28), 14.8, 10.6, 7.6, 2.45, m_roof, m_gold, m_ebon,
                          corner_lift=0.92, corner_flare=0.85, add_chiwen=True, add_central_pearl=True)

    # Imperial Horizontal Plaque (Hoành Phi) clearly visible under front eaves & 4 Hanging Palace Lanterns
    b.add_plaque(0.0, -5.82, z1 + 2.86, 3.6, 0.86, m_ebon, m_gold)
    for lx in (-6.8, -3.2, 3.2, 6.8):
        b.add_lantern(lx, -6.15, z1 + 3.55, m_gold, m_lant, scale=1.05)

    # Twin Ceremonial Bronze Incense Tripods flanking the grand entrance stairs
    for sx in (-4.4, 4.4):
        b.add_cylinder((sx, -7.8, 0.22), 0.98, 0.88, 0.44, 8, m_gran, smooth=False)
        b.add_bronze_cauldron(sx, -7.8, 0.44, 0.78, m_brnz, m_gold, m_lant)

    return b.build_object()


# ==============================================================================
# 2. TÀNG KINH CÁC — 3-TIER OCTAGONAL SCRIPTURE PAGODA (12.2m x 12.2m x 11.4m)
# ==============================================================================
def build_tang_kinh_cac(mats):
    b = ArchBuilder("TangKinhCac")
    m_roof = b.mat(mats["roof_azure"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_jade"])
    m_lant = b.mat(mats["glow_jade"])

    # Octagonal Carved Marble Terrace + Front Grand Steps
    b.add_cylinder((0, 0, 0.22), 6.05, 5.85, 0.44, 8, m_stone, smooth=False, rot_z=math.pi / 8.0)
    b.add_cylinder((0, 0, 0.72), 5.65, 5.65, 0.58, 8, m_stone, smooth=False, rot_z=math.pi / 8.0)
    b.add_cylinder((0, 0, 1.12), 5.85, 5.85, 0.22, 8, m_stone, smooth=False, rot_z=math.pi / 8.0)
    # Front stone stairs (-Y)
    for si in range(5):
        sh = 1.22 * (1.0 - si / 5.0)
        b.add_box((0, -5.55 - si * 0.34, sh * 0.5), (2.7, 0.42, sh), m_stone, uv_scale=0.34)
    for sgn in (-1.0, 1.0):
        b.add_tube_path([(sgn * 1.48, -5.45, 1.72), (sgn * 1.48, -7.12, 0.45)], 0.12, 6, m_stone, smooth=False)

    # 3 Tapering Octagonal Pagoda Tiers (Ground, Mid, Crown)
    tiers = [
        (1.22, 4.35, 3.15, 6.25, 1.75, False),
        (4.95, 3.45, 2.35, 5.15, 1.55, False),
        (7.72, 2.55, 1.75, 4.15, 1.78, True),
    ]
    rot0 = math.pi / 8.0
    for idx, (tz, body_r, wall_h, roof_r, roof_h, is_top) in enumerate(tiers):
        # Octagonal hall core
        b.add_cylinder((0, 0, tz + wall_h * 0.5), body_r, body_r, wall_h, 8, m_plas, smooth=False, rot_z=rot0, uv_scale_u=4.0, uv_scale_v=0.35)
        b.add_cylinder((0, 0, tz + wall_h * 0.14), body_r + 0.06, body_r + 0.06, wall_h * 0.26, 8, m_crim, smooth=False, rot_z=rot0)
        # Carved Jade-Glowing Lattice Windows on all 8 faces
        face_dist = body_r * math.cos(math.pi / 8.0) + 0.04
        face_w = 2.0 * body_r * math.sin(math.pi / 8.0) * 0.62
        for fi in range(8):
            ang = fi * (math.pi / 4.0) - math.pi * 0.5  # fi=0 -> -Y front
            wx = math.cos(ang) * face_dist
            wy = math.sin(ang) * face_dist
            b.add_fitted_panel((wx, wy, tz + wall_h * 0.54), face_w, wall_h * 0.64, 0.12, m_win, rot_z=ang + math.pi * 0.5)
        # 8 Exterior Crimson Pillars & Wrap-around Wooden Balcony Railings
        col_r = body_r + 0.78
        for ci in range(8):
            ca = rot0 + ci * (math.pi / 4.0)
            px, py = math.cos(ca) * col_r, math.sin(ca) * col_r
            b.add_crimson_pillar(px, py, tz, wall_h, 0.17 - idx * 0.02, m_crim, m_stone, m_gold)
            # Balcony balustrade between adjacent corners (skip front ground entrance)
            na = rot0 + ((ci + 1) % 8) * (math.pi / 4.0)
            p0 = Vector((px, py, 0))
            p1 = Vector((math.cos(na) * col_r, math.sin(na) * col_r, 0))
            mid = (p0 + p1) * 0.5
            if idx == 0 and mid.y < -col_r * 0.7:
                continue
            ang_e = math.atan2(p1.y - p0.y, p1.x - p0.x)
            dist = (p1 - p0).length
            b.add_box((mid.x, mid.y, tz + 0.58), (dist, 0.12, 0.10), m_gold, rot_z=ang_e, uv_scale=0.4)
            b.add_box((mid.x, mid.y, tz + 0.28), (dist - 0.12, 0.08, 0.44), m_crim, rot_z=ang_e, uv_scale=0.4)
        # Eave architrave ring
        b.add_cylinder((0, 0, tz + wall_h - 0.12), col_r + 0.22, col_r + 0.22, 0.24, 8, m_ebon, smooth=False, rot_z=rot0)
        b.add_cylinder((0, 0, tz + wall_h + 0.04), col_r + 0.34, col_r + 0.34, 0.10, 8, m_gold, smooth=False, rot_z=rot0)
        # Sweeping 8-corner curved azure roof
        b.add_curved_octagonal_roof((0, 0, tz + wall_h + 0.02), roof_r, roof_h, m_roof, m_gold, m_ebon,
                                    corner_lift=0.60 - idx * 0.08, corner_flare=0.52 - idx * 0.06,
                                    add_spire=is_top, rot_offset=rot0,
                                    hollow_top_radius=(0.0 if is_top else body_r * 0.62))

    # Front Plaque & 2 Jade Spirit Lanterns
    b.add_plaque(0.0, -5.02, 4.08, 2.3, 0.68, m_ebon, m_gold)
    for sx in (-2.45, 2.45):
        b.add_lantern(sx, -5.15, 4.35, m_gold, m_lant, scale=0.88)

    return b.build_object()


# ==============================================================================
# 3. ĐẤU GIÁ CÁC — OPULENT GOLDEN AUCTION PAVILION (12.8m x 12.2m x 8.8m)
# ==============================================================================
def build_dau_gia_cac(mats):
    b = ArchBuilder("DauGiaCac")
    m_roof = b.mat(mats["roof_gold"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_warm"])
    m_lant = b.mat(mats["glow_lantern"])

    # Ornate Stepped Marble Plinth
    b.add_sumiza_plinth((0, 0, 0.0), 11.4, 10.2, 1.15, m_stone, m_stone, stair_sides=("front",), stair_w=3.8, with_balustrade=True)
    z1 = 1.15

    # Ground Hall with Golden Trim & Wide Grand Entrance
    b.add_core_hall_body((0, 0.2, z1), 8.2, 6.8, 3.05, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=1.05)
    b.add_dougong_frieze((0, 0.2), 10.4, 9.0, z1 + 3.05, m_ebon, m_gold, step_spacing=1.55)
    b.add_curved_hip_roof((0, 0.2, z1 + 3.02), 12.6, 11.0, 5.4, 1.75, m_roof, m_gold, m_ebon,
                          corner_lift=0.68, corner_flare=0.62, add_chiwen=False)

    # Upper VIP Octagonal Golden Rotunda Tier (distinct silhouette from Dai Dien!)
    z2 = z1 + 4.30
    rot0 = math.pi / 8.0
    b.add_cylinder((0, 0.2, z2 + 1.15), 3.45, 3.45, 2.30, 8, m_plas, smooth=False, rot_z=rot0)
    b.add_cylinder((0, 0.2, z2 + 0.30), 3.52, 3.52, 0.60, 8, m_crim, smooth=False, rot_z=rot0)
    for fi in range(8):
        ang = fi * (math.pi / 4.0) - math.pi * 0.5
        wx = math.cos(ang) * 3.24
        wy = 0.2 + math.sin(ang) * 3.24
        b.add_fitted_panel((wx, wy, z2 + 1.25), 1.72, 1.48, 0.12, m_win, rot_z=ang + math.pi * 0.5)
    for ci in range(8):
        ca = rot0 + ci * (math.pi / 4.0)
        b.add_crimson_pillar(math.cos(ca) * 4.15, 0.2 + math.sin(ca) * 4.15, z2, 2.30, 0.16, m_crim, m_stone, m_gold)
    b.add_cylinder((0, 0.2, z2 + 2.24), 4.35, 4.35, 0.22, 8, m_ebon, smooth=False, rot_z=rot0)
    b.add_cylinder((0, 0.2, z2 + 2.38), 4.48, 4.48, 0.10, 8, m_gold, smooth=False, rot_z=rot0)
    b.add_curved_octagonal_roof((0, 0.2, z2 + 2.36), 5.65, 2.15, m_roof, m_gold, m_ebon,
                                corner_lift=0.68, corner_flare=0.58, add_spire=True, rot_offset=rot0)

    # Grand Golden Plaque, Twin Imperial Lanterns & Golden Treasure Urns flanking steps
    b.add_plaque(0.0, -4.45, z1 + 2.72, 2.9, 0.78, m_ebon, m_gold)
    for lx in (-4.4, -2.0, 2.0, 4.4):
        b.add_lantern(lx, -4.85, z1 + 3.00, m_gold, m_lant, scale=0.92)
    for sx in (-2.9, 2.9):
        b.add_lathe((sx, -6.10, 0.0), [(0.45, 0.0), (0.38, 0.22), (0.58, 0.62), (0.42, 0.98), (0.50, 1.12), (0.28, 1.24)], 10, m_gold, smooth=True)

    return b.build_object()


# ==============================================================================
# 4. ĐAN DƯỢC ĐIỆN — JADE ALCHEMY PILL SANCTUARY (12.6m x 12.2m x 8.6m)
# ==============================================================================
def build_dan_duoc_dien(mats):
    b = ArchBuilder("DanDuocDien")
    m_roof = b.mat(mats["roof_jade"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_gran = b.mat(mats["stone_granite"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_jade"])
    m_brnz = b.mat(mats["metal_bronze"])
    m_fire = b.mat(mats["glow_jade"])

    # Stepped Marble Terrace + Front Circular Cauldron Forecourt
    b.add_sumiza_plinth((0, 0.7, 0.0), 11.2, 9.2, 1.05, m_stone, m_stone, stair_sides=("front",), stair_w=3.6, with_balustrade=True)
    z1 = 1.05

    # Ground Sanctuary Hall (Emerald Jade Roof & Spirit Windows)
    b.add_core_hall_body((0, 0.9, z1), 8.2, 6.2, 2.95, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=0.95)
    b.add_dougong_frieze((0, 0.9), 10.2, 8.2, z1 + 2.95, m_ebon, m_gold, step_spacing=1.55)
    b.add_curved_hip_roof((0, 0.9, z1 + 2.92), 12.4, 10.4, 5.2, 1.72, m_roof, m_gold, m_ebon,
                          corner_lift=0.68, corner_flare=0.62, add_chiwen=False)

    # Upper Pill-Refining Pavilion Tier
    z2 = z1 + 4.18
    b.add_core_hall_body((0, 0.9, z2), 5.8, 4.4, 1.92, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=0.60)
    b.add_dougong_frieze((0, 0.9), 7.1, 5.7, z2 + 1.92, m_ebon, m_gold, step_spacing=1.45)
    b.add_curved_hip_roof((0, 0.9, z2 + 1.90), 9.6, 8.0, 4.4, 1.85, m_roof, m_gold, m_ebon,
                          corner_lift=0.72, corner_flare=0.65, add_chiwen=True, add_central_pearl=True)

    # HERO PROP: Sculpted Grand 3-Legged Bronze Alchemy Cauldron on Carved Stone Hearth in front!
    b.add_cylinder((0.0, -5.65, 0.24), 1.65, 1.48, 0.48, 12, m_gran, smooth=False)
    b.add_bronze_cauldron(0.0, -5.65, 0.48, 1.15, m_brnz, m_gold, m_fire)
    # Flanking Celadon Herbal Medicine Urns
    for sx in (-3.6, 3.6):
        b.add_lathe((sx, -5.10, 0.0), [(0.36, 0.0), (0.52, 0.45), (0.34, 0.92), (0.42, 1.10), (0.18, 1.38)], 10, m_roof, smooth=True)
        b.add_cylinder((sx, -5.10, 0.94), 0.37, 0.37, 0.10, 10, m_gold, smooth=True)

    b.add_plaque(0.0, -3.35, z1 + 2.62, 2.7, 0.72, m_ebon, m_gold)
    for lx in (-3.8, 3.8):
        b.add_lantern(lx, -3.65, z1 + 2.90, m_gold, m_fire, scale=0.90)

    return b.build_object()


# ==============================================================================
# 5. THẦN BINH CÁC — DIVINE ARMORY & SPIRIT FORGE HALL (12.8m x 12.0m x 8.3m)
# ==============================================================================
def build_than_binh_cac(mats):
    b = ArchBuilder("ThanBinhCac")
    m_roof = b.mat(mats["roof_slate"])
    m_gold = b.mat(mats["metal_gold"])
    m_gran = b.mat(mats["stone_granite"])
    m_stone = b.mat(mats["stone_marble"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_warm"])
    m_brnz = b.mat(mats["metal_bronze"])
    m_forge = b.mat(mats["glow_forge"])

    # Heavy Dark-Granite Fortified Foundation Plinth
    b.add_sumiza_plinth((0, 0.6, 0.0), 11.4, 9.2, 1.05, m_gran, m_stone, stair_sides=("front",), stair_w=3.4, with_balustrade=True)
    z1 = 1.05

    # Ground Armory Hall (Heavy Timber & Dark Iron-Slate Roof)
    b.add_core_hall_body((0, 0.8, z1), 8.4, 6.2, 2.95, m_plas, m_crim, m_ebon, m_gold, m_gran, m_win, n_front_bays=3, veranda_pad=0.98)
    b.add_dougong_frieze((0, 0.8), 10.5, 8.3, z1 + 2.95, m_ebon, m_gold, step_spacing=1.55)
    b.add_curved_hip_roof((0, 0.8, z1 + 2.92), 12.6, 10.4, 5.6, 1.65, m_roof, m_gold, m_ebon,
                          corner_lift=0.66, corner_flare=0.60, add_chiwen=False)

    # Upper Armory Roof Tier
    z2 = z1 + 4.10
    b.add_core_hall_body((0, 0.8, z2), 5.8, 4.2, 1.80, m_plas, m_crim, m_ebon, m_gold, m_gran, m_win, n_front_bays=3, veranda_pad=0.58)
    b.add_dougong_frieze((0, 0.8), 7.0, 5.4, z2 + 1.80, m_ebon, m_gold, step_spacing=1.45)
    b.add_curved_hip_roof((0, 0.8, z2 + 1.78), 9.6, 7.8, 4.8, 1.78, m_roof, m_gold, m_ebon,
                          corner_lift=0.72, corner_flare=0.65, add_chiwen=True)

    # HERO PROP 1 (Front-Right): Glowing Spirit Forge Furnace + Iron Anvil!
    fx, fy = 3.55, -5.05
    b.add_box((fx, fy, 0.58), (1.75, 1.55, 1.16), m_gran, uv_scale=0.45, bevel=0.04)
    b.add_box((fx, fy + 0.12, 1.48), (1.35, 1.25, 0.72), m_gran, uv_scale=0.45)
    # Chimney flue rising neatly
    b.add_cylinder((fx, fy + 0.20, 2.55), 0.42, 0.30, 1.55, 8, m_gran, smooth=False)
    b.add_cylinder((fx, fy + 0.20, 3.35), 0.48, 0.42, 0.14, 8, m_gold, smooth=False)
    # Glowing ember furnace mouth
    b.add_box((fx, fy - 0.56, 0.85), (0.88, 0.45, 0.56), m_forge)
    # Forging Anvil beside furnace
    ax, ay = 1.95, -5.45
    b.add_cylinder((ax, ay, 0.30), 0.32, 0.28, 0.60, 8, m_ebon, smooth=False)
    b.add_box((ax, ay, 0.72), (0.86, 0.34, 0.24), m_brnz, uv_scale=0.6, bevel=0.03)

    # HERO PROP 2 (Front-Left): Carved Divine Sword & Halberd Display Rack (Giá Thần Binh)
    rx, ry = -3.45, -5.15
    b.add_box((rx - 0.95, ry, 0.95), (0.16, 0.28, 1.90), m_ebon, uv_scale=0.5)
    b.add_box((rx + 0.95, ry, 0.95), (0.16, 0.28, 1.90), m_ebon, uv_scale=0.5)
    b.add_box((rx, ry, 0.48), (2.10, 0.14, 0.14), m_gold, uv_scale=0.5)
    b.add_box((rx, ry, 1.55), (2.25, 0.18, 0.18), m_gold, uv_scale=0.5)
    # 3 Standing Spirit Blades in the rack
    for si, sx_off in enumerate((-0.55, 0.0, 0.55)):
        b.add_box((rx + sx_off, ry, 1.25), (0.11, 0.04, 1.65), m_gold if si == 1 else m_brnz, uv_scale=0.6)
        b.add_box((rx + sx_off, ry, 0.62), (0.36, 0.08, 0.09), m_gold, uv_scale=0.6)

    b.add_plaque(0.0, -3.50, z1 + 2.62, 2.7, 0.72, m_ebon, m_gold)
    for lx in (-4.0, 4.0):
        b.add_lantern(lx, -3.85, z1 + 2.90, m_gold, m_forge, scale=0.90)

    return b.build_object()


# ==============================================================================
# 6. TRẬN PHÁP ĐÀI — OCTAGONAL FORMATION ARRAY SANCTUARY (12.6m x 12.6m x 8.4m)
# ==============================================================================
def build_tran_phap_dai(mats):
    b = ArchBuilder("TranPhapDai")
    m_roof = b.mat(mats["roof_azure"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_gran = b.mat(mats["stone_granite"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_bagua = b.mat(mats["bagua_azure"])
    m_crys = b.mat(mats["glow_azure"])

    rot0 = math.pi / 8.0
    # 2-Tier Octagonal Carved Granite & Marble Altar Platform
    b.add_cylinder((0, 0, 0.28), 6.20, 6.00, 0.56, 8, m_gran, smooth=False, rot_z=rot0)
    b.add_cylinder((0, 0, 0.82), 5.45, 5.35, 0.54, 8, m_stone, smooth=False, rot_z=rot0)
    # Glowing Azure Bagua Formation Stone Deck inlay on top!
    b.add_cylinder((0, 0, 1.12), 4.95, 4.95, 0.08, 16, m_bagua, smooth=False, planar_top_uv=True)

    # Grand Front Stone Steps (-Y)
    for si in range(5):
        sh = 1.12 * (1.0 - si / 5.0)
        b.add_box((0, -5.45 - si * 0.34, sh * 0.5), (3.0, 0.42, sh), m_stone, uv_scale=0.35)

    # 8 Tall Open Airy Crimson Colonnade Pillars around the Formation Ring (no blocking walls!)
    z1 = 1.12
    col_r = 4.45
    wall_h = 3.85
    for ci in range(8):
        ca = rot0 + ci * (math.pi / 4.0)
        b.add_crimson_pillar(math.cos(ca) * col_r, math.sin(ca) * col_r, z1, wall_h, 0.20, m_crim, m_stone, m_gold)
    # Octagonal Carved Eaves Ring Beam
    b.add_cylinder((0, 0, z1 + wall_h - 0.12), col_r + 0.24, col_r + 0.24, 0.28, 8, m_ebon, smooth=False, rot_z=rot0)
    b.add_cylinder((0, 0, z1 + wall_h + 0.06), col_r + 0.36, col_r + 0.36, 0.12, 8, m_gold, smooth=False, rot_z=rot0)

    # Sweeping Double-Eave Octagonal Celestial Roof
    b.add_curved_octagonal_roof((0, 0, z1 + wall_h + 0.04), 6.25, 2.25, m_roof, m_gold, m_ebon,
                                corner_lift=0.72, corner_flare=0.60, add_spire=True, rot_offset=rot0)

    # HERO PROP 1: Central Sculpted Formation Pedestal + Floating Glowing Azure Array Core!
    b.add_cylinder((0, 0, z1 + 0.35), 1.05, 0.85, 0.70, 8, m_gran, smooth=False, rot_z=rot0)
    b.add_cylinder((0, 0, z1 + 0.74), 0.96, 0.96, 0.10, 8, m_gold, smooth=False, rot_z=rot0)
    # Floating crystal octahedron
    b.add_lathe((0, 0, z1 + 1.25), [(0.02, 0.0), (0.48, 0.55), (0.02, 1.10)], 6, m_crys, smooth=False)
    # Orbiting Golden Armillary Ring around crystal
    ring_pts = [(math.cos(i * math.pi / 8.0) * 0.92, math.sin(i * math.pi / 8.0) * 0.92, z1 + 1.80 + math.sin(i * math.pi / 8.0) * 0.22) for i in range(17)]
    b.add_tube_path(ring_pts, 0.055, 5, m_gold, smooth=True)

    # HERO PROP 2: 4 Outer Rune Obelisk Pillars seated 100% inside the octagonal stone edge (R=5.25 < apothem 5.54m!)
    for oi in range(4):
        oa = oi * math.pi * 0.5 + math.pi * 0.25
        ox, oy = math.cos(oa) * 5.25, math.sin(oa) * 5.25
        b.add_box((ox, oy, 1.15), (0.62, 0.62, 2.30), m_gran, rot_z=oa, uv_scale=0.45, bevel=0.04)
        b.add_box((ox, oy, 2.35), (0.74, 0.74, 0.14), m_gold, rot_z=oa, uv_scale=0.5)
        b.add_lathe((ox, oy, 2.52), [(0.02, 0.0), (0.24, 0.34), (0.02, 0.68)], 6, m_crys, smooth=False)

    b.add_plaque(0.0, -4.55, z1 + wall_h - 0.20, 2.5, 0.68, m_ebon, m_gold)
    return b.build_object()


# ==============================================================================
# 7. PHƯỜNG THỊ — BUSTLING XIANXIA GRAND EMPORIUM (13.0m x 12.2m x 8.3m)
# ==============================================================================
def build_phuong_thi_shop(mats):
    b = ArchBuilder("PhuongThiShop")
    m_roof = b.mat(mats["roof_crimson"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_warm"])
    m_jade = b.mat(mats["roof_jade"])
    m_lant = b.mat(mats["glow_lantern"])

    # Wide Welcoming Market Terrace (low accessible steps)
    b.add_sumiza_plinth((0, 0.6, 0.0), 11.8, 9.2, 0.92, m_stone, m_stone, stair_sides=("front",), stair_w=4.4, with_balustrade=True)
    z1 = 0.92

    # Ground Emporium Hall (Warm Crimson Roof & Wide Shopfront)
    b.add_core_hall_body((0, 0.8, z1), 8.8, 6.2, 3.00, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=1.05)
    b.add_dougong_frieze((0, 0.8), 11.0, 8.4, z1 + 3.00, m_ebon, m_gold, step_spacing=1.55)
    b.add_curved_hip_roof((0, 0.8, z1 + 2.98), 13.0, 10.6, 6.0, 1.68, m_roof, m_gold, m_ebon,
                          corner_lift=0.66, corner_flare=0.60, add_chiwen=False)

    # Upper Merchant Gallery Tier
    z2 = z1 + 4.18
    b.add_core_hall_body((0, 0.8, z2), 6.2, 4.4, 1.82, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=0.60)
    b.add_dougong_frieze((0, 0.8), 7.4, 5.6, z2 + 1.82, m_ebon, m_gold, step_spacing=1.45)
    b.add_curved_hip_roof((0, 0.8, z2 + 1.80), 9.8, 8.0, 5.0, 1.75, m_roof, m_gold, m_ebon,
                          corner_lift=0.70, corner_flare=0.62, add_chiwen=True)

    # HERO PROPS: Twin Bustling Wooden Market Display Stalls flanking the front steps!
    for sgn in (-1.0, 1.0):
        sx, sy = sgn * 3.85, -5.05
        # Wooden counter table
        b.add_box((sx, sy, 0.48), (2.20, 1.15, 0.96), m_ebon, uv_scale=0.45, bevel=0.02)
        b.add_box((sx, sy, 0.98), (2.34, 1.28, 0.08), m_crim, uv_scale=0.45)
        # 2 Stall awning posts + pitched crimson silk canopy
        for px_o in (-1.02, 1.02):
            b.add_cylinder((sx + px_o, sy - 0.52, 1.48), 0.06, 0.055, 1.96, 6, m_crim, smooth=True)
            b.add_cylinder((sx + px_o, sy + 0.52, 1.56), 0.06, 0.055, 2.12, 6, m_crim, smooth=True)
        b.add_curved_hip_roof((sx, sy, 2.38), 2.75, 1.75, 1.6, 0.55, m_roof, m_gold, m_ebon,
                              corner_lift=0.16, corner_flare=0.12, add_chiwen=False)
        # Jade Spirit Jars & Gold Ingot Caskets on counter
        b.add_lathe((sx - 0.55, sy, 1.02), [(0.16, 0.0), (0.24, 0.18), (0.14, 0.38), (0.18, 0.44)], 8, m_jade, smooth=True)
        b.add_box((sx + 0.45, sy, 1.18), (0.58, 0.36, 0.32), m_gold, uv_scale=0.6, bevel=0.02)
        b.add_lantern(sx, sy - 0.72, 2.38, m_gold, m_lant, scale=0.65)

    b.add_plaque(0.0, -3.55, z1 + 2.66, 3.0, 0.76, m_ebon, m_gold)
    for lx in (-4.4, -1.8, 1.8, 4.4):
        b.add_lantern(lx, -3.95, z1 + 2.95, m_gold, m_lant, scale=0.88)

    return b.build_object()


# ==============================================================================
# 8. SẢNH TREO THƯỞNG — IMPERIAL BOUNTY & QUEST HALL (12.4m x 11.8m x 8.1m)
# ==============================================================================
def build_bounty_office(mats):
    b = ArchBuilder("BountyOffice")
    m_roof = b.mat(mats["roof_azure"])
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_gran = b.mat(mats["stone_granite"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_plas = b.mat(mats["plaster_ivory"])
    m_win = b.mat(mats["window_warm"])
    m_lant = b.mat(mats["glow_lantern"])

    # Clean Martial Administration Plinth
    b.add_sumiza_plinth((0, 0.7, 0.0), 10.8, 8.8, 0.98, m_stone, m_stone, stair_sides=("front",), stair_w=3.4, with_balustrade=True)
    z1 = 0.98

    # Ground Hall
    b.add_core_hall_body((0, 0.9, z1), 7.8, 5.8, 2.90, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=0.95)
    b.add_dougong_frieze((0, 0.9), 9.8, 7.8, z1 + 2.90, m_ebon, m_gold, step_spacing=1.55)
    b.add_curved_hip_roof((0, 0.9, z1 + 2.88), 12.0, 10.0, 5.2, 1.62, m_roof, m_gold, m_ebon,
                          corner_lift=0.64, corner_flare=0.58, add_chiwen=False)

    # Upper Dispatch Pavilion Tier
    z2 = z1 + 4.02
    b.add_core_hall_body((0, 0.9, z2), 5.4, 4.0, 1.75, m_plas, m_crim, m_ebon, m_gold, m_stone, m_win, n_front_bays=3, veranda_pad=0.55)
    b.add_dougong_frieze((0, 0.9), 6.6, 5.2, z2 + 1.75, m_ebon, m_gold, step_spacing=1.45)
    b.add_curved_hip_roof((0, 0.9, z2 + 1.72), 9.2, 7.4, 4.4, 1.72, m_roof, m_gold, m_ebon,
                          corner_lift=0.68, corner_flare=0.62, add_chiwen=True)

    # HERO PROP 1 (Front-Left): Roofed Carved Timber Bounty Notice Board Pavilion (Bảng Cáo Thị)
    bx, by = -3.35, -4.95
    for sx in (-1.15, 1.15):
        b.add_cylinder((bx + sx, by, 0.16), 0.24, 0.20, 0.32, 8, m_gran, smooth=False)
        b.add_cylinder((bx + sx, by, 1.48), 0.12, 0.11, 2.35, 8, m_crim, smooth=True)
    # Main dark wooden notice board with 6 glowing/golden bounty mission plaques pinned to it!
    b.add_box((bx, by, 1.58), (2.20, 0.16, 1.38), m_ebon, uv_scale=0.45, bevel=0.02)
    b.add_box((bx, by, 1.58), (2.34, 0.12, 1.50), m_gold, uv_scale=0.5)
    for row in (-0.30, 0.30):
        for col in (-0.65, 0.0, 0.65):
            b.add_box((bx + col, by - 0.10, 1.58 + row), (0.44, 0.05, 0.42), m_plas, uv_scale=0.6)
            b.add_box((bx + col, by - 0.11, 1.58 + row + 0.14), (0.28, 0.05, 0.07), m_crim, uv_scale=0.6)
    b.add_curved_hip_roof((bx, by, 2.55), 3.15, 1.55, 2.1, 0.65, m_roof, m_gold, m_ebon,
                          corner_lift=0.22, corner_flare=0.18, add_chiwen=False)

    # HERO PROP 2 (Front-Right): Martial Expedition War Drum on Carved Stand (Trống Xuất Quân)
    dx, dy = 3.25, -4.95
    b.add_box((dx, dy, 0.38), (1.35, 0.90, 0.76), m_ebon, uv_scale=0.5)
    # Tilted cylindrical crimson war drum with cream drumhead
    b.add_cylinder((dx, dy, 1.25), 0.66, 0.66, 0.78, 12, m_crim, smooth=True)
    b.add_cylinder((dx, dy, 1.25), 0.68, 0.68, 0.14, 12, m_gold, smooth=True)
    b.add_cylinder((dx, dy, 1.65), 0.60, 0.60, 0.05, 12, m_plas, smooth=True)

    b.add_plaque(0.0, -3.30, z1 + 2.58, 2.8, 0.72, m_ebon, m_gold)
    for lx in (-3.6, 3.6):
        b.add_lantern(lx, -3.65, z1 + 2.86, m_gold, m_lant, scale=0.88)

    return b.build_object()


# ==============================================================================
# 9. LÔI ĐÀI TỶ THÍ — GRAND OCTAGONAL MARTIAL ARTS ARENA (17.0m x 17.0m x 8.6m)
# NOTE: In tien_thanh_builder.gd, Building_LoiDaiArena has rot_y = -2.75 + PI.
#   Therefore Blender +Y (= Godot -Z) faces the Grand Square!
#   -> Main entry stairs on +Y (and side stairs on +/-X)
#   -> Grand Imperial Martial Archway on -Y (far backdrop)
#   -> Open sky above center (Z = 1.15m walkable deck) so get_arena_center() raycast hits floor cleanly!
# ==============================================================================
def build_loi_dai_arena(mats):
    """
    9. LÔI ĐÀI TỶ THÍ — UNOBSTRUCTED OPEN-AIR OCTAGONAL MARTIAL ARENA (17.0m x 17.0m x 4.5m)
    - ZERO tall overhead archway/roof blocking the South (+Z world / -Y Blender) top-down camera!
    - All 4 corner dragon-flame pillars sit 100% INSIDE the octagonal stone deck (R=6.20 < apothem 7.07m)
      on full-height solid granite corner piers grounded to Z=0.0 (ZERO half-in-air overhang!).
    - Smooth walkable stone stairs on Square-facing (+Y) & side (+/-X) entries -> deck at Z = +1.15m.
    """
    b = ArchBuilder("LoiDaiArena")
    m_gold = b.mat(mats["metal_gold"])
    m_stone = b.mat(mats["stone_marble"])
    m_gran = b.mat(mats["stone_granite"])
    m_crim = b.mat(mats["wood_crimson"])
    m_ebon = b.mat(mats["wood_ebony"])
    m_bagua = b.mat(mats["bagua_gold"])
    m_brnz = b.mat(mats["metal_bronze"])
    m_fire = b.mat(mats["glow_forge"])

    rot0 = math.pi / 8.0
    deck_z = 1.15

    # 1. Monumental Stepped Octagonal Stone Arena Base (solid walkable trimesh!)
    b.add_cylinder((0, 0, 0.26), 8.35, 8.15, 0.52, 8, m_gran, smooth=False, rot_z=rot0)
    b.add_cylinder((0, 0, 0.78), 7.80, 7.70, 0.54, 8, m_stone, smooth=False, rot_z=rot0)
    # Carved Golden Taiji / Bagua Martial Arts Fighting Deck (top exactly at Z = 1.15m!)
    b.add_cylinder((0, 0, deck_z - 0.05), 7.45, 7.45, 0.10, 16, m_bagua, smooth=False, planar_top_uv=True)

    # 2. Smooth Walkable Grand Entry Ramps/Steps on Square-facing (+Y) & Sides (+/-X)
    n_s = 7
    run = 2.40
    ramp_w = 4.4
    for si in range(n_s):
        sh = deck_z * (1.0 - si / n_s)
        off = 7.22 + (si + 0.5) * (run / n_s)
        sd = (run / n_s) + 0.14
        b.add_box((0.0, off, sh * 0.5), (ramp_w, sd, sh), m_stone, uv_scale=0.34)
        b.add_box((-off, 0.0, sh * 0.5), (sd, 3.2, sh), m_stone, uv_scale=0.34)
        b.add_box((off, 0.0, sh * 0.5), (sd, 3.2, sh), m_stone, uv_scale=0.34)
    # Solid stone cheek curbs flanking main +Y stairs
    for sgn in (-1.0, 1.0):
        xc = sgn * (ramp_w * 0.5 + 0.18)
        b.add_sloped_ramp(xc, 7.20, 7.20 + run, deck_z + 0.42, 0.0, 0.32, m_stone, uv_scale=0.4)
        b.add_box((xc, 7.20 + run + 0.06, 0.30), (0.36, 0.36, 0.60), m_stone, uv_scale=0.45)
        b.add_cylinder((xc, 7.20 + run + 0.06, 0.70), 0.16, 0.05, 0.22, 6, m_gold, smooth=True)

    # 3. 4 Carved Corner Dragon-Flame Pillars seated 100% INSIDE the octagon (R=6.20m < apothem 7.11m!)
    # Sleek height (2.45m pillar + bronze brazier = ~4.2m total) so top-down combat is 100% unobstructed!
    for di in range(4):
        da = di * math.pi * 0.5 + math.pi * 0.25
        px, py = math.cos(da) * 6.20, math.sin(da) * 6.20
        # Full-height solid corner granite pier grounded to Z=0.0 + upper stone pedestal on deck
        b.add_cylinder((px, py, deck_z * 0.5), 0.86, 0.78, deck_z, 8, m_gran, smooth=False)
        b.add_cylinder((px, py, deck_z + 0.20), 0.68, 0.58, 0.40, 8, m_stone, smooth=False)
        b.add_crimson_pillar(px, py, deck_z + 0.40, 2.35, 0.22, m_crim, m_stone, m_gold)
        b.add_bronze_cauldron(px, py, deck_z + 2.70, 0.56, m_brnz, m_gold, m_fire)

    # 4. Low Ornate Carved Stone & Gold Perimeter Curbs along the 4 diagonal edges & far (-Y) edge
    # (Frames the octagonal arena crisply without EVER blocking the camera view!)
    for edge_deg in (45.0, 135.0, 225.0, 315.0, 270.0):
        ea = math.radians(edge_deg)
        er = 6.92
        ex, ey = math.cos(ea) * er, math.sin(ea) * er
        curb_len = 4.6 if abs(edge_deg - 270.0) < 1.0 else 3.2
        b.add_box((ex, ey, deck_z + 0.24), (0.34, curb_len, 0.48), m_stone, rot_z=ea, uv_scale=0.45)
        b.add_box((ex, ey, deck_z + 0.50), (0.40, curb_len + 0.08, 0.10), m_gold, rot_z=ea, uv_scale=0.5)

    # Low sculpted Martial Honor Stele Base on the far edge (-Y, height only 1.35m above deck — ZERO camera block!)
    b.add_box((0.0, -6.75, deck_z + 0.42), (3.4, 0.56, 0.84), m_gran, uv_scale=0.42, bevel=0.03)
    b.add_box((0.0, -6.75, deck_z + 0.90), (3.6, 0.66, 0.14), m_gold, uv_scale=0.5)
    b.add_box((0.0, -6.75, deck_z + 1.18), (2.2, 0.36, 0.42), m_ebon, uv_scale=0.45)

    return b.build_object()


# ==============================================================================
# EXPORT ALL 9 BUILDINGS + STATS SUMMARY
# ==============================================================================
BUILDERS = [
    ("dai_dien_tong_mon_opt.glb", build_dai_dien_tong_mon),
    ("tang_kinh_cac_opt.glb",     build_tang_kinh_cac),
    ("dau_gia_cac_opt.glb",       build_dau_gia_cac),
    ("dan_duoc_dien_opt.glb",     build_dan_duoc_dien),
    ("than_binh_cac_opt.glb",     build_than_binh_cac),
    ("tran_phap_dai_opt.glb",     build_tran_phap_dai),
    ("phuong_thi_shop_opt.glb",   build_phuong_thi_shop),
    ("bounty_office_opt.glb",     build_bounty_office),
    ("loi_dai_arena_opt.glb",     build_loi_dai_arena),
]


def main():
    total_kb = 0.0
    total_tris = 0
    print("=" * 88)
    print(f"{'Building GLB':28s} {'Tris':>7s} {'Mats':>5s} {'SizeKB':>8s} {'W x D x H (m)':>24s}")
    print("-" * 88)
    for fname, fn in BUILDERS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = get_mats()
        obj = fn(mats)

        # Clean unused data blocks before export
        for m in list(bpy.data.materials):
            if m.users == 0:
                bpy.data.materials.remove(m)
        for img in list(bpy.data.images):
            if img.users == 0:
                bpy.data.images.remove(img)

        obj.data.calc_loop_triangles()
        tris = len(obj.data.loop_triangles)
        xs = [v.co.x for v in obj.data.vertices]
        ys = [v.co.y for v in obj.data.vertices]
        zs = [v.co.z for v in obj.data.vertices]
        w, d, h = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)

        out_path = os.path.join(OUT_DIR, fname)
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj

        bpy.ops.export_scene.gltf(
            filepath=out_path,
            export_format='GLB',
            use_selection=True,
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_materials='EXPORT',
            export_image_format='JPEG',
            export_image_quality=85,
            export_yup=True,
        )
        kb = os.path.getsize(out_path) / 1024.0
        total_kb += kb
        total_tris += tris
        print(f"{fname:28s} {tris:7d} {len(obj.data.materials):5d} {kb:8.1f} {w:6.2f} x {d:6.2f} x {h:6.2f}")
    print("-" * 88)
    print(f"{'TOTAL (9 Buildings)':28s} {total_tris:7d} {'-':>5s} {total_kb:8.1f} KB ({total_kb/1024.0:.2f} MB)")
    print("=" * 88)


if __name__ == "__main__":
    main()
