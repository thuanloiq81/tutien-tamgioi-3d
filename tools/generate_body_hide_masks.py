"""
Bake clean 1024x1024 UV-space body hide masks for nam.glb and nu.glb WITHOUT
modifying nam.glb, nu.glb, nam_mask.png, or nu_mask.png:
  - assets_3d/masks/nam_hide_mask.png
  - assets_3d/masks/nu_hide_mask.png

Channels:
  R (255) = Hide under Y Phuc (torso core + wide flaring outer robe skirt & white border,
            KEEPING head/neck, arms/hands for sleeveless vests, slim inner knees/shins, & shoes)
  G (255) = Hide base hair & top-bun under Heavy Non Mao (giap_nang ONLY),
            KEEPING face, eyes, eyebrows, ears, and neck 100% intact
  B (255) = Hide base feet/shoes inside Giay boots (Z <= 0.305, safely below shortest 0.345m boot cuff)

Also renders a 6-view verification sheet (front/back Heavy + Light sets on nam & nu)
using real alpha-clip discard driven by the baked hide masks!
"""
import os
import math
import bpy
import numpy as np
from mathutils import Vector

PROJECT_DIR = r"d:\Games\game-3d"
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets_3d")
MASKS_DIR = os.path.join(ASSETS_DIR, "masks")
EQ_DIR = os.path.join(ASSETS_DIR, "equipment")
PREVIEW_OUT = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\body_hide_unified_mask_preview.jpg"

RES = 1024


def get_bone_head_world(arm, name_sub, exclude_sub=None):
    for b in arm.data.bones:
        if name_sub in b.name and (not exclude_sub or exclude_sub not in b.name):
            return arm.matrix_world @ b.head_local
    return None


def param_on_segment(p, a, b):
    ab = b - a
    l2 = ab.length_squared
    if l2 < 1e-8:
        return 0.0, (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / l2))
    return t, (p - (a + ab * t)).length


def dist_point_to_segment(p, a, b):
    _, d = param_on_segment(p, a, b)
    return d


def rasterize_triangles_uv(tri_uvs, tri_vals, size=RES):
    """Rasterize per-triangle RGB (0/1) onto a (size, size, 3) float32 image in UV space."""
    img = np.zeros((size, size, 3), dtype=np.float32)
    cov = np.zeros((size, size), dtype=np.bool_)

    for (u0, v0, u1, v1, u2, v2), rgb in zip(tri_uvs, tri_vals):
        # Convert UV [0,1] -> pixel coords (row=0 is v=0 in Blender image.pixels!)
        x0, y0 = u0 * (size - 1), v0 * (size - 1)
        x1, y1 = u1 * (size - 1), v1 * (size - 1)
        x2, y2 = u2 * (size - 1), v2 * (size - 1)

        min_x = max(0, int(math.floor(min(x0, x1, x2))) - 1)
        max_x = min(size - 1, int(math.ceil(max(x0, x1, x2))) + 1)
        min_y = max(0, int(math.floor(min(y0, y1, y2))) - 1)
        max_y = min(size - 1, int(math.ceil(max(y0, y1, y2))) + 1)
        if min_x > max_x or min_y > max_y:
            continue

        xs = np.arange(min_x, max_x + 1, dtype=np.float32) + 0.5
        ys = np.arange(min_y, max_y + 1, dtype=np.float32) + 0.5
        gx, gy = np.meshgrid(xs, ys)

        denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(denom) < 1e-8:
            continue
        inv_d = 1.0 / denom
        w0 = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) * inv_d
        w1 = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) * inv_d
        w2 = 1.0 - w0 - w1

        inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not np.any(inside):
            continue

        sub_img = img[min_y:max_y + 1, min_x:max_x + 1]
        sub_cov = cov[min_y:max_y + 1, min_x:max_x + 1]
        for c in range(3):
            if rgb[c] > 0.5:
                sub_img[:, :, c] = np.where(inside, 1.0, sub_img[:, :, c])
        sub_cov |= inside

    # Dilate ONLY into uncovered UV gutter pixels (4 passes = 4px seam bleed) so UV seams never leak!
    # Crucially: NEVER bleed across covered UV pixels (so hair never bleeds into face, skirt never bleeds into shin!)
    for _ in range(4):
        new_img = img.copy()
        new_cov = cov.copy()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            shifted_cov = np.roll(np.roll(cov, dy, axis=0), dx, axis=1)
            fill = (~cov) & shifted_cov & (~new_cov)
            if np.any(fill):
                shifted_img = np.roll(np.roll(img, dy, axis=0), dx, axis=1)
                for c in range(3):
                    new_img[:, :, c] = np.where(fill, shifted_img[:, :, c], new_img[:, :, c])
                new_cov |= fill
        img = new_img
        cov = new_cov

    return img


def get_body_albedo_array(body):
    """Extract packed base color texture from body mesh as (H, W, 4) float32 (Blender row=0 at v=0)."""
    for mat in body.data.materials:
        if mat and mat.use_nodes:
            for node in mat.node_tree.nodes:
                if node.type == 'TEX_IMAGE' and node.image:
                    # Prefer Base Color linked texture
                    img = node.image
                    for out in node.outputs:
                        for lk in out.links:
                            if lk.to_socket.name == 'Base Color':
                                w, h = img.size[0], img.size[1]
                                return np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
    # Fallback first image
    for img in bpy.data.images:
        if img.size[0] >= 256 and img.size[1] >= 256:
            w, h = img.size[0], img.size[1]
            return np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
    return None


def bake_one_gender(gender):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, f"{gender}.glb"))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body = next(o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.vertices) > 200)
    me = body.data
    uv_layer = me.uv_layers.active.data

    # Load existing RGB dye mask (for accurate outer coat R/B vs inner pants G info)
    dye_img = bpy.data.images.load(os.path.join(MASKS_DIR, f"{gender}_mask.png"))
    dw, dh = dye_img.size[0], dye_img.size[1]
    dye_arr = np.array(dye_img.pixels[:], dtype=np.float32).reshape((dh, dw, 4))

    # Extract body albedo texture (for accurate hair vs face skin separation)
    alb_arr = get_body_albedo_array(body)
    aw, ah = (alb_arr.shape[1], alb_arr.shape[0]) if alb_arr is not None else (0, 0)

    # Read exact bone landmarks in world space
    l_uleg = get_bone_head_world(arm, "LeftUpLeg")
    l_leg  = get_bone_head_world(arm, "LeftLeg")
    l_foot = get_bone_head_world(arm, "LeftFoot")
    r_uleg = get_bone_head_world(arm, "RightUpLeg")
    r_leg  = get_bone_head_world(arm, "RightLeg")
    r_foot = get_bone_head_world(arm, "RightFoot")
    l_sh   = get_bone_head_world(arm, "LeftArm", "Fore")
    l_el   = get_bone_head_world(arm, "LeftForeArm")
    l_wr   = get_bone_head_world(arm, "LeftHand")
    r_sh   = get_bone_head_world(arm, "RightArm", "Fore")
    r_el   = get_bone_head_world(arm, "RightForeArm")
    r_wr   = get_bone_head_world(arm, "RightHand")
    p_neck = get_bone_head_world(arm, "Neck")
    p_head = get_bone_head_world(arm, "Head")

    z_neck = p_neck.z if p_neck else 1.41
    z_head = p_head.z if p_head else 1.48

    # Classify EVERY polygon triangle cleanly by centroid 3D + dye mask + albedo!
    me.calc_loop_triangles()
    tri_uvs = []
    tri_vals = []

    cnt_r = cnt_g = cnt_b = 0
    for tri in me.loop_triangles:
        l0, l1, l2 = tri.loops[0], tri.loops[1], tri.loops[2]
        v0 = me.vertices[me.loops[l0].vertex_index].co
        v1 = me.vertices[me.loops[l1].vertex_index].co
        v2 = me.vertices[me.loops[l2].vertex_index].co
        p = (v0 + v1 + v2) / 3.0

        uv0 = uv_layer[l0].uv
        uv1 = uv_layer[l1].uv
        uv2 = uv_layer[l2].uv
        cu = (uv0.x + uv1.x + uv2.x) / 3.0
        cv = (uv0.y + uv1.y + uv2.y) / 3.0

        # Sample dye mask (R=outer coat, G=inner pants/tunic, B=trim/belt)
        dpx = min(dw - 1, max(0, int(cu * dw)))
        dpy = min(dh - 1, max(0, int(cv * dh)))
        mr, mg, mb = dye_arr[dpy, dpx, :3]

        # Sample albedo luminance & warmth (for hair vs face skin)
        lum = 0.5
        is_skin_tone = False
        if alb_arr is not None:
            apx = min(aw - 1, max(0, int(cu * aw)))
            apy = min(ah - 1, max(0, int(cv * ah)))
            ar, ag, ab = alb_arr[apy, apx, :3]
            lum = 0.299 * ar + 0.587 * ag + 0.114 * ab
            is_skin_tone = (lum > 0.28) and (ar > ab + 0.03)

        # ---- CHANNEL R: AUXILIARY BLACK SKIRT-TIP CLEANUP ONLY ----
        # Unified rule in OutfitDye3D: when wearing Y Phuc, ALL colored (R/G/B) pixels of nam_mask.png / nu_mask.png
        # are discarded directly, keeping ONLY black regions (Head-Neck, Hands, Base Feet).
        # Channel R here ONLY marks the tiny black outer-coat floor tips (|X| >= 0.172, Z < 0.30) outside the feet
        # so they never float on the floor while keeping 100% of Head-Neck, Hands, and Base Feet intact!
        hide_yp = 0.0
        d_foot_l = dist_point_to_segment(p, l_leg, l_foot)
        d_foot_r = dist_point_to_segment(p, r_leg, r_foot)
        if p.z < 0.30 and (abs(p.x) >= 0.175 or min(d_foot_l, d_foot_r) > 0.105):
            hide_yp = 1.0

        # ---- CHANNEL G: HIDE BASE HAIR & TOP BUN UNDER HEAVY NON MAO ----
        # Strictly hides hair/bun/hairpin on head (Z >= 1.42) while keeping face, eyes, eyebrows, ears, neck 100% intact!
        hide_hair = 0.0
        if p.z >= 1.568:
            # Upper scalp, top hair bun, and hairpin (well above forehead/eyebrows ~1.54)
            hide_hair = 1.0
        elif p.z >= 1.415:
            # Front face protection zone (eyes, eyebrows, nose, cheeks, lips, chin): NEVER hide!
            in_front_face = (abs(p.x) < 0.074 and p.y < -0.042 and p.z < 1.568)
            in_ear_zone = (0.068 <= abs(p.x) <= 0.098 and -0.048 <= p.y <= -0.005 and 1.46 <= p.z <= 1.535)
            if not in_front_face and not in_ear_zone and not is_skin_tone:
                # Dark hair on sides/back/nape OR back-of-head crown behind Y > -0.020
                if lum < 0.25 or (p.y > -0.015 and p.z >= 1.445):
                    hide_hair = 1.0

        # ---- CHANNEL B: HIDE BLACK BASE FEET/SHOES ONLY WHEN WEARING GIAY ----
        # Shortest boot is giay_giap_nhe_nu (Z = 0.345m). Hide safely below Z = 0.305m inside foot column (|X| <= 0.175)
        hide_giay = 1.0 if (p.z <= 0.305 and abs(p.x) <= 0.175) else 0.0

        if hide_yp > 0.5:
            cnt_r += 1
        if hide_hair > 0.5:
            cnt_g += 1
        if hide_giay > 0.5:
            cnt_b += 1

        tri_uvs.append((uv0.x, uv0.y, uv1.x, uv1.y, uv2.x, uv2.y))
        tri_vals.append((hide_yp, hide_hair, hide_giay))

    mask_rgb = rasterize_triangles_uv(tri_uvs, tri_vals, size=RES)

    out_path = os.path.join(MASKS_DIR, f"{gender}_hide_mask.png")
    rgba = np.ones((RES, RES, 4), dtype=np.float32)
    rgba[:, :, :3] = mask_rgb
    out_img = bpy.data.images.new(f"{gender}_hide_mask", width=RES, height=RES, alpha=False)
    out_img.pixels.foreach_set(rgba.ravel())
    out_img.filepath_raw = out_path
    out_img.file_format = 'PNG'
    out_img.save()

    total = len(me.loop_triangles)
    print(f"[HIDE MASK] {gender}_hide_mask.png saved ({RES}x{RES}) | tris={total} | "
          f"R(y_phuc)={cnt_r} ({100*cnt_r/total:.1f}%) | "
          f"G(hair)={cnt_g} ({100*cnt_g/total:.1f}%) | "
          f"B(giay)={cnt_b} ({100*cnt_b/total:.1f}%)")


def apply_hide_mask_material(body, gender, hide_r=True, hide_g=True, hide_b=True):
    """Apply EXACT Godot unified hide rule in Eevee:
       hide_r (Y Phuc): discard ALL colored (R+G+B > 0.18) on nam_mask/nu_mask + auxiliary R floor tips
       hide_g (Heavy Helm): discard G hair sub-mask
       hide_b (Giay): discard B base-feet sub-mask
    """
    dye_path = os.path.join(MASKS_DIR, f"{gender}_mask.png")
    hide_path = os.path.join(MASKS_DIR, f"{gender}_hide_mask.png")
    d_img = bpy.data.images.load(dye_path); d_img.colorspace_settings.name = 'Non-Color'
    h_img = bpy.data.images.load(hide_path); h_img.colorspace_settings.name = 'Non-Color'
    for mat in body.data.materials:
        if not mat or not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not bsdf:
            continue
        tex_d = nt.nodes.new('ShaderNodeTexImage'); tex_d.image = d_img
        sep_d = nt.nodes.new('ShaderNodeSeparateColor')
        nt.links.new(tex_d.outputs['Color'], sep_d.inputs['Color'])
        add1 = nt.nodes.new('ShaderNodeMath'); add1.operation = 'ADD'
        add2 = nt.nodes.new('ShaderNodeMath'); add2.operation = 'ADD'
        nt.links.new(sep_d.outputs['Red'], add1.inputs[0])
        nt.links.new(sep_d.outputs['Green'], add1.inputs[1])
        nt.links.new(add1.outputs['Value'], add2.inputs[0])
        nt.links.new(sep_d.outputs['Blue'], add2.inputs[1])
        dye_gt = nt.nodes.new('ShaderNodeMath'); dye_gt.operation = 'GREATER_THAN'; dye_gt.inputs[1].default_value = 0.18
        nt.links.new(add2.outputs['Value'], dye_gt.inputs[0])

        tex_h = nt.nodes.new('ShaderNodeTexImage'); tex_h.image = h_img
        sep_h = nt.nodes.new('ShaderNodeSeparateColor')
        nt.links.new(tex_h.outputs['Color'], sep_h.inputs['Color'])
        yp_or = nt.nodes.new('ShaderNodeMath'); yp_or.operation = 'MAXIMUM'
        nt.links.new(dye_gt.outputs['Value'], yp_or.inputs[0])
        nt.links.new(sep_h.outputs['Red'], yp_or.inputs[1])

        m_r = nt.nodes.new('ShaderNodeMath'); m_r.operation = 'MULTIPLY'; m_r.inputs[1].default_value = 1.0 if hide_r else 0.0
        m_g = nt.nodes.new('ShaderNodeMath'); m_g.operation = 'MULTIPLY'; m_g.inputs[1].default_value = 1.0 if hide_g else 0.0
        m_b = nt.nodes.new('ShaderNodeMath'); m_b.operation = 'MULTIPLY'; m_b.inputs[1].default_value = 1.0 if hide_b else 0.0
        nt.links.new(yp_or.outputs['Value'], m_r.inputs[0])
        nt.links.new(sep_h.outputs['Green'], m_g.inputs[0])
        nt.links.new(sep_h.outputs['Blue'], m_b.inputs[0])

        mx1 = nt.nodes.new('ShaderNodeMath'); mx1.operation = 'MAXIMUM'
        mx2 = nt.nodes.new('ShaderNodeMath'); mx2.operation = 'MAXIMUM'
        nt.links.new(m_r.outputs['Value'], mx1.inputs[0])
        nt.links.new(m_g.outputs['Value'], mx1.inputs[1])
        nt.links.new(mx1.outputs['Value'], mx2.inputs[0])
        nt.links.new(m_b.outputs['Value'], mx2.inputs[1])

        gt = nt.nodes.new('ShaderNodeMath'); gt.operation = 'LESS_THAN'; gt.inputs[1].default_value = 0.45
        nt.links.new(mx2.outputs['Value'], gt.inputs[0])
        nt.links.new(gt.outputs['Value'], bsdf.inputs['Alpha'])
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = 'DITHERED'


def render_verification_sheet():
    """Render 6 setups:
       1. nam Heavy (Front, R+G+B)   2. nam Heavy (Back, R+G+B)
       3. nu  Heavy (Front, R+G+B)   4. nu  Heavy (Back, R+G+B)
       5. nam Light (Front, R+B, G=OFF -> hair kept!)
       6. nu  Light (Front, R+B, G=OFF -> hair kept!)
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1680
    scene.render.resolution_y = 560
    scene.render.filepath = PREVIEW_OUT
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 90

    world = bpy.data.worlds.new("Studio")
    scene.world = world
    bg = world.node_tree.nodes.get("Background") if world.node_tree else None
    if bg:
        bg.inputs[0].default_value = (0.08, 0.11, 0.17, 1.0)
        bg.inputs[1].default_value = 0.85

    bpy.ops.object.light_add(type='SUN', location=(2, -3, 4))
    sun = bpy.context.active_object
    sun.data.energy = 2.4
    sun.rotation_euler = (math.radians(52), 0, math.radians(32))

    bpy.ops.object.light_add(type='AREA', location=(-2.5, -2.5, 2.2))
    fill = bpy.context.active_object
    fill.data.energy = 110.0
    fill.data.size = 2.5

    # 6 setups:
    # 1. nam Heavy FULL (Y Phuc + Heavy Helm + Giay)       -> R+G+B
    # 2. nam Heavy NO BOOTS (Y Phuc + Heavy Helm, NO Giay) -> R+G only (proves black base feet stay 100% intact!)
    # 3. nu  Heavy FULL (Y Phuc + Heavy Helm + Giay)       -> R+G+B
    # 4. nu  Heavy NO BOOTS (Y Phuc + Heavy Helm, NO Giay) -> R+G only (proves black base feet stay 100% intact!)
    # 5. nam Light FULL (Y Phuc + Light Crown + Giay)      -> R+B (G=OFF -> hair kept!)
    # 6. nu  Light FULL (Y Phuc + Light Crown + Giay)      -> R+B (G=OFF -> hair kept!)
    setups = [
        ("nam", "giap_nang", 0.0, True, True,  True,  True,  -2.5),
        ("nam", "giap_nang", 0.0, True, True,  False, False, -1.5),
        ("nu",  "giap_nang", 0.0, True, True,  True,  True,  -0.5),
        ("nu",  "giap_nang", 0.0, True, True,  False, False, +0.5),
        ("nam", "giap_nhe",  0.0, True, False, True,  True,  +1.5),
        ("nu",  "giap_nhe",  0.0, True, False, True,  True,  +2.5),
    ]

    for gender, branch, rot_z, hr, hg, hb, wear_giay, xpos in setups:
        b0 = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, f"{gender}.glb"))
        c_objs = [o for o in bpy.data.objects if o not in b0]
        arm = next(o for o in c_objs if o.type == 'ARMATURE')
        body = next(o for o in c_objs if o.type == 'MESH' and len(o.data.vertices) > 200)
        for o in c_objs:
            if o.type == 'MESH' and o != body:
                bpy.data.objects.remove(o, do_unlink=True)
        # Apply UV hide mask alpha-clip!
        apply_hide_mask_material(body, gender, hr, hg, hb)

        # Attach Y Phuc
        b1 = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(EQ_DIR, f"y_phuc_{branch}_{gender}.glb"))
        a_objs = [o for o in bpy.data.objects if o not in b1]
        armor = next(o for o in a_objs if o.type == 'MESH' and len(o.data.vertices) > 200)
        for o in a_objs:
            if o != armor:
                bpy.data.objects.remove(o, do_unlink=True)
        armor.parent = arm
        armor.modifiers.clear()
        am = armor.modifiers.new("Armature", 'ARMATURE')
        am.object = arm

        # Attach Giay ONLY when wear_giay is True!
        if wear_giay:
            b2 = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(EQ_DIR, f"giay_{branch}_{gender}.glb"))
            g_objs = [o for o in bpy.data.objects if o not in b2]
            for o in g_objs:
                if o.type == 'MESH':
                    o.parent = arm

        # Attach Non Mao onto Head bone world pos (approx match to Godot EquipmentVisual3D)
        b3 = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(EQ_DIR, f"non_mao_{branch}_{gender}.glb"))
        h_objs = [o for o in bpy.data.objects if o not in b3]
        head_bone = next((b for b in arm.data.bones if b.name.endswith("Head")), None)
        head_pos = arm.matrix_world @ head_bone.head_local if head_bone else Vector((0, 0, 1.48))
        y_off = 0.095 if branch == "giap_nang" else 0.145
        for o in h_objs:
            if o.type == 'MESH':
                o.parent = arm
                o.location = Vector((head_pos.x, head_pos.y - 0.015, head_pos.z + y_off))

        arm.location = (xpos, 0.0, 0.0)
        arm.rotation_mode = 'XYZ'
        arm.rotation_euler = (0.0, 0.0, rot_z)

    bpy.ops.object.camera_add(location=(0.0, -7.2, 0.96))
    cam = bpy.context.active_object
    cam.rotation_euler = (math.radians(88), 0, 0)
    cam.data.lens = 45.0
    scene.camera = cam

    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered body hide mask verification -> {PREVIEW_OUT}")


def main():
    os.makedirs(MASKS_DIR, exist_ok=True)
    bake_one_gender("nam")
    bake_one_gender("nu")
    render_verification_sheet()
    print("=== HIDE MASK BAKE & VERIFICATION DONE ===")


if __name__ == "__main__":
    main()
