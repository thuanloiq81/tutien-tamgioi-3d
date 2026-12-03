import os
import math
import zlib
import struct
import bpy
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion

ASSETS_DIR = r"d:\Games\game-2d\assets_3d"
SCRATCH_DIR = r"C:\Users\PC\.gemini\antigravity\brain\baf6c9a4-8e84-43e8-862c-959ea61fbc5a\scratch"
OUT_PNG = os.path.join(SCRATCH_DIR, "beast_anims_3view.png")


def write_png_rgba(filepath: str, rgba_u8: np.ndarray) -> None:
    h, w, _ = rgba_u8.shape
    raw_rows = b"".join(b"\x00" + rgba_u8[y].tobytes() for y in range(h))
    compressed = zlib.compress(raw_rows, level=6)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", compressed)
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    with open(filepath, "wb") as f:
        f.write(png_bytes)


def godot_euler_to_blender_mat3(deg_xyz: Vector) -> Matrix:
    """Convert Godot BeastAnimations3D model-space Euler (X=pitch, Y=yaw, Z=roll; +X=Left,+Y=Up,+Z=Front)
    into Blender world-space 3x3 rotation matrix (+X=Left, -Y=Front, +Z=Up)."""
    qx = Quaternion(Vector((1.0, 0.0, 0.0)), math.radians(deg_xyz.x))
    qy = Quaternion(Vector((0.0, 0.0, 1.0)), math.radians(deg_xyz.y))  # Godot +Y == Blender +Z
    qz = Quaternion(Vector((0.0, -1.0, 0.0)), math.radians(deg_xyz.z)) # Godot +Z == Blender -Y
    return (qy @ qx @ qz).to_matrix()


def set_bone_godot_rot(arm, bn: str, deg_xyz: Vector) -> None:
    if bn not in arm.pose.bones:
        return
    pb = arm.pose.bones[bn]
    pb.rotation_mode = "QUATERNION"
    r_bone = (arm.matrix_world.to_3x3() @ pb.bone.matrix_local.to_3x3()).normalized()
    d_w = godot_euler_to_blender_mat3(deg_xyz)
    pb.rotation_quaternion = (r_bone.transposed() @ d_w @ r_bone).to_quaternion()


def set_root_godot_pos(arm, bn: str, godot_dp: Vector) -> None:
    if bn not in arm.pose.bones:
        return
    pb = arm.pose.bones[bn]
    r_bone = (arm.matrix_world.to_3x3() @ pb.bone.matrix_local.to_3x3()).normalized()
    # Godot (x, y, z) -> Blender (x, -z, y)
    b_dp = Vector((godot_dp.x, -godot_dp.z, godot_dp.y))
    pb.location = r_bone.transposed() @ b_dp


def eval_gait_phase(ph: float, duty: float = 0.65) -> dict:
    u = (ph % math.tau) / math.tau
    d = max(0.25, min(0.80, duty))
    if u < d:
        st = u / d
        return {
            "swing_pos": 1.0 - 2.0 * st,
            "lift": 0.0,
            "lift_early": (max(0.0, (st - 0.55) / 0.45) ** 1.35) * 0.25,
            "bear": math.sin(st * math.pi),
            "push": max(0.0, (st - 0.55) / 0.45) ** 1.35,
        }
    sw = (u - d) / (1.0 - d)
    ease_s = sw * sw * (3.0 - 2.0 * sw)
    return {
        "swing_pos": -1.0 + 2.0 * ease_s,
        "lift": math.sin(max(0.0, min(1.0, sw)) * math.pi) ** 0.78,
        "lift_early": math.sin(max(0.0, min(1.0, sw * 1.15)) * math.pi) ** 0.68,
        "bear": 0.0,
        "push": 0.0,
    }


def eval_wing_figure8(ph: float, wing_amp: float = 1.0) -> dict:
    u = (ph % math.tau) / math.tau
    down_frac = 0.55
    if u < down_frac:
        p = u / down_frac
        sw = 0.5 - 0.5 * math.cos(p * math.pi)
        stroke = math.sin(p * math.pi)
        return {
            "inner_up": (46.0 + (-34.0 - 46.0) * sw) * wing_amp,
            "mid_up": (6.0 + stroke * 10.0) * wing_amp,
            "tip_up": (-4.0 + math.sin(max(0.0, p - 0.15) * math.pi) * 18.0) * wing_amp,
            "inner_back": 8.0 + (-14.0 - 8.0) * sw,
            "mid_back": 10.0 + (2.0 - 10.0) * sw,
            "twist_pitch": -20.0 * stroke,
            "lift_wave": math.sin(p * math.pi - 0.3),
        }
    r = (u - down_frac) / (1.0 - down_frac)
    sw = 0.5 - 0.5 * math.cos(r * math.pi)
    fold = math.sin(r * math.pi)
    return {
        "inner_up": (-34.0 + (46.0 - (-34.0)) * sw) * wing_amp,
        "mid_up": (-6.0 + (-38.0 - (-6.0)) * fold) * wing_amp,
        "tip_up": (-8.0 + (-24.0 - (-8.0)) * fold) * wing_amp,
        "inner_back": -14.0 + (8.0 - (-14.0)) * sw,
        "mid_back": 4.0 + fold * 22.0,
        "twist_pitch": 18.0 * fold,
        "lift_wave": -math.sin(r * math.pi) * 0.75,
    }


def set_front_leg(arm, fmap: dict, shoulder_deg: float, elbow_flex: float, wrist_tuck: float, paw_deg: float = 0.0) -> None:
    if fmap.get("shoulder"):
        set_bone_godot_rot(arm, fmap["shoulder"], Vector((shoulder_deg, 0.0, 0.0)))
    if fmap.get("elbow"):
        set_bone_godot_rot(arm, fmap["elbow"], Vector((-elbow_flex, 0.0, 0.0)))
    if fmap.get("wrist"):
        set_bone_godot_rot(arm, fmap["wrist"], Vector((wrist_tuck, 0.0, 0.0)))
    if fmap.get("paw"):
        set_bone_godot_rot(arm, fmap["paw"], Vector((paw_deg, 0.0, 0.0)))


def set_back_leg(arm, bmap: dict, hip_deg: float, knee_flex: float, hock_flex: float, paw_deg: float = 0.0) -> None:
    if bmap.get("hip"):
        set_bone_godot_rot(arm, bmap["hip"], Vector((hip_deg, 0.0, 0.0)))
    if bmap.get("knee"):
        set_bone_godot_rot(arm, bmap["knee"], Vector((knee_flex, 0.0, 0.0)))
    if bmap.get("hock"):
        set_bone_godot_rot(arm, bmap["hock"], Vector((-hock_flex, 0.0, 0.0)))
    if bmap.get("paw"):
        set_bone_godot_rot(arm, bmap["paw"], Vector((paw_deg, 0.0, 0.0)))


def apply_front_gait(arm, fmap: dict, ph: float, stride: float, lift_s: float, duty: float) -> None:
    g = eval_gait_phase(ph, duty)
    sh = -g["swing_pos"] * stride + g["lift_early"] * lift_s * 14.0
    el = g["lift"] * lift_s * 66.0 + g["bear"] * 6.0
    wr = g["lift_early"] * lift_s * 86.0 - g["push"] * 12.0
    pw = g["lift_early"] * lift_s * 16.0 + g["push"] * 18.0
    set_front_leg(arm, fmap, sh, el, wr, pw)


def apply_back_gait(arm, bmap: dict, ph: float, stride: float, lift_s: float, duty: float) -> None:
    g = eval_gait_phase(ph, duty)
    hp = -g["swing_pos"] * stride
    kn = g["lift_early"] * lift_s * 50.0 + g["bear"] * 7.0 - g["push"] * lift_s * 14.0
    hk = g["lift_early"] * lift_s * 58.0 + g["bear"] * 6.0 - g["push"] * lift_s * 18.0
    pw = -g["lift"] * lift_s * 12.0 + g["push"] * lift_s * 20.0
    set_back_leg(arm, bmap, hp, kn, hk, pw)


def apply_wings(arm, wl: list, wr: list, cfg: dict) -> None:
    for wing, sgn in ((wl, 1.0), (wr, -1.0)):
        n = len(wing)
        if n == 0:
            continue
        b_in = max(1, int(round(n * 0.34)))
        b_mid = max(b_in + 1, int(round(n * 0.68)))
        for i, bn in enumerate(wing):
            if i < b_in:
                up = cfg["inner_up"] / b_in
                bk = cfg["inner_back"] / b_in
                pt = cfg["twist_pitch"] * 0.4 / b_in
            elif i < b_mid:
                c = max(1, b_mid - b_in)
                up = cfg["mid_up"] / c
                bk = cfg["mid_back"] / c
                pt = cfg["twist_pitch"] * 0.6 / c
            else:
                c = max(1, n - b_mid)
                up = cfg["tip_up"] / c
                bk = (cfg["mid_back"] * 0.25) / c
                pt = 0.0
            set_bone_godot_rot(arm, bn, Vector((pt, bk * sgn, up * sgn)))


def load_rig_and_setup_scene(glb_name: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, glb_name))
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.image_settings.file_format = "PNG"
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]

    # Floor plane at Z=0
    bpy.ops.mesh.primitive_plane_add(size=6.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object
    mat = bpy.data.materials.new("BFloor")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.18, 0.20, 0.24, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.9
    fl.data.materials.append(mat)

    for nm, rot, en in [("KL", (48, 0, 32), 3.0), ("FL", (65, 0, -135), 1.6)]:
        ld = bpy.data.lights.new(nm, type="SUN")
        ld.energy = en
        lo = bpy.data.objects.new(nm, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(lo)

    cam_d = bpy.data.cameras.new("BCam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("BCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    return scene, arm, cam


def get_mesh_center_and_span(arm):
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    if not meshes:
        return Vector((0, 0, 0.8)), 2.5
    pts = [meshes[0].matrix_world @ v.co for m in meshes for v in m.data.vertices]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    ctr = Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (min(zs) + max(zs)) * 0.5))
    span = max(max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)) * 1.25
    return ctr, span


def render_3_views(scene, arm, cam, tile_w=260, tile_h=240) -> list:
    scene.render.resolution_x = tile_w
    scene.render.resolution_y = tile_h
    ctr, span = get_mesh_center_and_span(arm)
    views = []
    tmp_p = os.path.join(SCRATCH_DIR, "_tmp_beast.png")
    cam.data.ortho_scale = span
    configs = [
        ((ctr.x, ctr.y - 6.0, ctr.z), (90.0, 0.0, 0.0)),      # Front
        ((ctr.x - 6.0, ctr.y, ctr.z), (90.0, 0.0, -90.0)),    # Left Side
        ((ctr.x, ctr.y, ctr.z + 6.0), (0.0, 0.0, 0.0)),       # Top
    ]
    for loc, rot in configs:
        cam.location = loc
        cam.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.render.filepath = tmp_p
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp_p, check_existing=False)
        px = np.array(img.pixels[:], dtype=np.float32).reshape((tile_h, tile_w, 4))
        views.append(np.clip(np.flipud(px) * 255.0, 0, 255).astype(np.uint8))
        bpy.data.images.remove(img)
    if os.path.exists(tmp_p):
        os.remove(tmp_p)
    return views


def main():
    bach_fl = {"shoulder": "Bone_034", "elbow": "Bone_033", "wrist": "Bone_032", "paw": "Bone_031"}
    bach_fr = {"shoulder": "Bone_029", "elbow": "Bone_028", "wrist": "Bone_027", "paw": "Bone_026"}
    bach_bl = {"hip": "Bone_014", "knee": "Bone_013", "hock": "Bone_012", "paw": "Bone_011"}
    bach_br = {"hip": "Bone_009", "knee": "Bone_008", "hock": "Bone_007", "paw": "Bone_006"}

    chu_bl = {"hip": "Bone_019", "knee": "Bone_018", "hock": "Bone_017"}  # Check fallback via code below
    # Build helper to find bird/dragon chains dynamically by X/Y/Z
    rows = []

    # --- 1. Bach Ho Walk Mid-Swing ---
    scene, arm, cam = load_rig_and_setup_scene("bach_ho.glb")
    ph = 0.72 * math.tau
    apply_back_gait(arm, bach_bl, ph, 26.0, 0.96, 0.65)
    apply_front_gait(arm, bach_fl, ph + math.pi * 0.5, 26.0, 0.96, 0.65)
    apply_back_gait(arm, bach_br, ph + math.pi, 26.0, 0.96, 0.65)
    apply_front_gait(arm, bach_fr, ph + math.pi * 1.5, 26.0, 0.96, 0.65)
    bpy.context.evaluated_depsgraph_get().update()
    rows.append(render_3_views(scene, arm, cam))

    # --- 2. Bach Ho Gallop Gathered (ph = PI/2) ---
    scene, arm, cam = load_rig_and_setup_scene("bach_ho.glb")
    ph = math.pi * 0.5
    apply_front_gait(arm, bach_fl, ph, 38.0, 1.25, 0.38)
    apply_front_gait(arm, bach_fr, ph - 0.90, 38.0, 1.25, 0.38)
    apply_back_gait(arm, bach_bl, ph + math.pi, 38.0, 1.25, 0.38)
    apply_back_gait(arm, bach_br, ph + math.pi - 0.90, 38.0, 1.25, 0.38)
    set_root_godot_pos(arm, "Bone_000", Vector((0, 0.08, 0)))
    set_bone_godot_rot(arm, "Bone_000", Vector((11.0, 0, 0)))
    for bn in ("Bone_001", "Bone_004", "Bone_003"):
        set_bone_godot_rot(arm, bn, Vector((-6.0, 0, 0)))
    set_bone_godot_rot(arm, "Bone_024", Vector((12.0, 0, 0)))
    bpy.context.evaluated_depsgraph_get().update()
    rows.append(render_3_views(scene, arm, cam))

    # --- 3. Bach Ho Gallop Extended (ph = 1.5*PI) ---
    scene, arm, cam = load_rig_and_setup_scene("bach_ho.glb")
    ph = math.pi * 1.5
    apply_front_gait(arm, bach_fl, ph, 38.0, 1.25, 0.38)
    apply_front_gait(arm, bach_fr, ph - 0.90, 38.0, 1.25, 0.38)
    apply_back_gait(arm, bach_bl, ph + math.pi, 38.0, 1.25, 0.38)
    apply_back_gait(arm, bach_br, ph + math.pi - 0.90, 38.0, 1.25, 0.38)
    set_root_godot_pos(arm, "Bone_000", Vector((0, 0.11, 0)))
    set_bone_godot_rot(arm, "Bone_000", Vector((-11.0, 0, 0)))
    for bn in ("Bone_001", "Bone_004", "Bone_003"):
        set_bone_godot_rot(arm, bn, Vector((6.0, 0, 0)))
    set_bone_godot_rot(arm, "Bone_024", Vector((-12.0, 0, 0)))
    bpy.context.evaluated_depsgraph_get().update()
    rows.append(render_3_views(scene, arm, cam))

    # --- 4 & 5. Chu Tuoc Power Downstroke vs Folded Upstroke ---
    for phase_u in (0.25, 0.78):
        scene, arm, cam = load_rig_and_setup_scene("chu_tuoc.glb")
        # Detect wing chains (Bone_012 -> Bone_011 -> Bone_010; Bone_015 -> Bone_014 -> Bone_013)
        wl = ["Bone_012", "Bone_011", "Bone_010", "Bone_035", "Bone_034"]
        wr = ["Bone_015", "Bone_014", "Bone_013"] + [b.name for b in arm.data.bones if b.head_local.x < -0.45 and b.parent and "013" in b.parent.name][:2]
        w8 = eval_wing_figure8(phase_u * math.tau, 1.0)
        apply_wings(arm, wl, wr, {"inner_up": 4.0 + w8["inner_up"], **w8})
        set_bone_godot_rot(arm, "Bone_000", Vector((18.0, 0, 0)))
        bpy.context.evaluated_depsgraph_get().update()
        rows.append(render_3_views(scene, arm, cam))

    # --- 6. Ung Long Flight Downstroke ---
    scene, arm, cam = load_rig_and_setup_scene("ung_long.glb")
    wl = ["Bone_046", "Bone_045", "Bone_044", "Bone_043"]
    wr = ["Bone_050", "Bone_049", "Bone_048", "Bone_047"]
    w8 = eval_wing_figure8(0.25 * math.tau, 0.86)
    apply_wings(arm, wl, wr, {"inner_up": 8.0 + w8["inner_up"], **w8})
    set_front_leg(arm, {"shoulder": "Bone_042", "elbow": "Bone_041", "wrist": "Bone_040"}, 22.0, 40.0, 56.0)
    set_front_leg(arm, {"shoulder": "Bone_037", "elbow": "Bone_036", "wrist": "Bone_035"}, 22.0, 40.0, 56.0)
    set_back_leg(arm, {"hip": "Bone_010", "knee": "Bone_009", "hock": "Bone_008"}, 34.0, 44.0, 42.0)
    bpy.context.evaluated_depsgraph_get().update()
    rows.append(render_3_views(scene, arm, cam))

    tile_h, tile_w, _ = rows[0][0].shape
    sheet = np.zeros((len(rows) * tile_h, 3 * tile_w, 4), dtype=np.uint8)
    for r_i, v_list in enumerate(rows):
        for c_i, tile in enumerate(v_list):
            sheet[r_i * tile_h : (r_i + 1) * tile_h, c_i * tile_w : (c_i + 1) * tile_w] = tile
    for c in range(1, 3):
        sheet[:, c * tile_w - 1 : c * tile_w + 1, :3] = 95
    for r in range(1, len(rows)):
        sheet[r * tile_h - 1 : r * tile_h + 1, :, :3] = 95

    write_png_rgba(OUT_PNG, sheet)
    print(f"Saved beast 3-angle sheet: {OUT_PNG}")


if __name__ == "__main__":
    main()
