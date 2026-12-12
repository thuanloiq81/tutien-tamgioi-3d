#!/usr/bin/env python3
r"""
Render lưới đối chiếu 6 góc nhìn (Trước, Sau, Trái, Phải, Trên, Dưới) + Cận cảnh cầm 4 vũ khí
cho `nam_unified.glb` và `nu_unified.glb` bằng Blender 5.2 (EEVEE / Workbench tốc độ cao, sắc nét).
"""

import os
import math
import bpy
from mathutils import Euler, Matrix, Vector

PROJECT_DIR = r"d:\Games\game-3d"
PROCESSED_DIR = os.path.join(PROJECT_DIR, "assets_3d", "raw_meshy", "processed")
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets_3d")
ARTIFACT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"
TMP_DIR = os.path.join(ARTIFACT_DIR, "scratch", "renders_6v")
os.makedirs(TMP_DIR, exist_ok=True)

# Exact Godot transforms computed from Skeleton3D RightHand rest frame (YXZ Godot Euler = Ry @ Rx @ Rz)
WEAPON_TRANSFORMS = {
    "nam": {
        "thanh_van_kiem": {"glb": "thanh_van_kiem.glb", "pos": (0.0855,  0.0474, 0.0513), "rot": (3.43, 130.70, -55.13), "scale": 1.15},
        "phat_tran":      {"glb": "phat_tran.glb",      "pos": (0.1225,  0.1719, 0.0829), "rot": (3.43, 130.70, -62.16), "scale": 1.05},
        "than_con":       {"glb": "than_con.glb",       "pos": (0.3887, -0.1285, 0.4087), "rot": (3.43, 130.70, -63.94), "scale": 1.85},
        "than_bua":       {"glb": "than_bua.glb",       "pos": (0.0828,  0.0643, 0.0467), "rot": (3.43, 130.70, -60.39), "scale": 1.25},
    },
    "nu": {
        "thanh_van_kiem": {"glb": "thanh_van_kiem.glb", "pos": (0.0690,  0.0374, 0.0592), "rot": (-3.61, 122.87, -52.97), "scale": 1.08},
        "phat_tran":      {"glb": "phat_tran.glb",      "pos": (0.0951,  0.1541, 0.1131), "rot": (-3.61, 122.87, -59.64), "scale": 1.05},
        "than_con":       {"glb": "than_con.glb",       "pos": (0.3212, -0.1495, 0.4148), "rot": (-3.61, 122.87, -61.33), "scale": 1.75},
        "than_bua":       {"glb": "than_bua.glb",       "pos": (0.0646,  0.0542, 0.0543), "rot": (-3.61, 122.87, -57.96), "scale": 1.15},
    },
}


def godot_local_matrix(pos, rot_deg, sc) -> Matrix:
    """Exact match for Godot Node3D transform (EULER_ORDER_YXZ = Ry @ Rx @ Rz)."""
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    R = Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")
    S = Matrix.Diagonal((sc, sc, sc, 1.0))
    T = Matrix.Translation(Vector(pos))
    return T @ R @ S


def setup_scene_render(w=420, h=480):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.studio_light = "studio.sl"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.show_specular_highlight = True
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.world = bpy.data.worlds.new("AuditWorld")
    sc.world.color = (0.10, 0.11, 0.14)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.15
    cam_obj = bpy.data.objects.new("Cam", cam_data)
    sc.collection.objects.link(cam_obj)
    sc.camera = cam_obj
    return cam_obj


def point_camera(cam_obj, loc, target, ortho_scale=2.15, up_axis="Z"):
    cam_obj.data.ortho_scale = ortho_scale
    cam_obj.location = Vector(loc)
    direction = Vector(target) - Vector(loc)
    rot_quat = direction.to_track_quat("-Z", "Y" if up_axis == "Y" else "Z")
    # For top/bottom views where direction is along +/-Z, align camera up to +Y (character back = screen top in Top view)
    if abs(direction.normalized().z) > 0.99:
        rot_quat = direction.to_track_quat("-Z", "Y")
    else:
        rot_quat = direction.to_track_quat("-Z", "Y")
    cam_obj.rotation_euler = rot_quat.to_euler()


def attach_weapon_objects(glb_path: str):
    """Import weapon GLB into a Godot-space parent root (with MeshModel +0.38 Y offset)."""
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    added = [o for o in bpy.context.scene.objects if o not in before]
    w_root = bpy.data.objects.new("WeaponGodotRoot", None)
    bpy.context.scene.collection.objects.link(w_root)
    # In Blender glTF import, Y-up (x,y,z) became Z-up (x,-z,y).
    # Rotate by RotX(-90°) to restore Godot local Y-up (x,y,z), then shift +0.38 along +Y (matching *.tscn)!
    mesh_holder = bpy.data.objects.new("MeshModel", None)
    bpy.context.scene.collection.objects.link(mesh_holder)
    mesh_holder.parent = w_root
    mesh_holder.location = Vector((0.0, 0.38, 0.0))
    mesh_holder.rotation_euler = Euler((math.radians(-90.0), 0.0, 0.0), "XYZ")
    roots = [o for o in added if o.parent is None]
    for r in roots:
        r.parent = mesh_holder
    return w_root, [w_root, mesh_holder] + added


def set_clip_frame(arm, clip_name: str, frac: float):
    """Assign exact Action `clip_name` directly (avoiding active action overriding NLA!) and jump to `frac`."""
    if not arm.animation_data:
        return
    # Mute all NLA tracks so active action cleanly drives the rig
    for tr in arm.animation_data.nla_tracks:
        tr.mute = True
    act = bpy.data.actions.get(clip_name)
    if act is None:
        # Match by strip name if action was renamed by glTF importer
        for tr in arm.animation_data.nla_tracks:
            if tr.name == clip_name and len(tr.strips) > 0:
                act = tr.strips[0].action
                break
    if act is not None:
        arm.animation_data.action = act
        f0, f1 = act.frame_range
        fr = int(round(f0 + (f1 - f0) * frac))
        bpy.context.scene.frame_set(fr)
    bpy.context.view_layer.update()


def position_weapon_on_hand(arm, w_root, w_cfg):
    pb = arm.pose.bones.get("mixamorig:RightHand")
    if not pb:
        return
    m_local = godot_local_matrix(w_cfg["pos"], w_cfg["rot"], w_cfg["scale"])
    w_root.matrix_world = arm.matrix_world @ pb.matrix @ m_local
    bpy.context.view_layer.update()


def render_6views_for_model(tag: str, glb_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cam = setup_scene_render(340, 380)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]

    # Attach Thanh Van Kiem for full 6-view animation audit
    w_cfg = WEAPON_TRANSFORMS[tag]["thanh_van_kiem"]
    w_root, _ = attach_weapon_objects(os.path.join(ASSETS_DIR, w_cfg["glb"]))

    # 10 key poses covering IDLE, WALK (2 phases: Mid-Swing & Heel-Strike), RUN (2 phases: Mid-Swing & Front Stride),
    # MEDITATE, SLASH, PALM_PUSH, OVERHEAD_SLAM, FLY_CLOUD, and RIDE_BEAST
    clips = [
        ("IDLE",          "idle",          0.12, 0.85, 2.20),
        ("WALK_SWING",    "walk",          0.00, 0.85, 2.25),
        ("WALK_STRIKE",   "walk",          0.25, 0.85, 2.25),
        ("RUN_SWING",     "run",           0.00, 0.82, 2.30),
        ("RUN_STRIDE",    "run",           0.25, 0.82, 2.30),
        ("MEDITATE",      "meditate",      0.25, 0.45, 1.70),
        ("SLASH",         "slash",         0.50, 0.85, 2.40),
        ("PALM_PUSH",     "palm_push",     0.54, 0.85, 2.35),
        ("OVERHEAD_SLAM", "overhead_slam", 0.32, 0.95, 2.55),
        ("RIDE_BEAST",    "ride_beast",    0.25, 0.85, 2.20),
    ]
    # 6 views: Trước (-Y), Sau (+Y), Trái (+X), Phải (-X), Trên (+Z), Dưới (-Z)
    views = [
        ("TRUOC (Front)", lambda cz: (0.0, -3.5, cz)),
        ("SAU (Back)",    lambda cz: (0.0,  3.5, cz)),
        ("TRAI (Left)",   lambda cz: (3.5,  0.0, cz)),
        ("PHAI (Right)",  lambda cz: (-3.5, 0.0, cz)),
        ("TREN (Top)",    lambda cz: (0.0,  0.0, cz + 3.5)),
        ("DUOI (Bottom)", lambda cz: (0.0,  0.0, cz - 3.5)),
    ]

    for ri, (label, clip_name, frac, cz, oscale) in enumerate(clips):
        set_clip_frame(arm, clip_name, frac)
        position_weapon_on_hand(arm, w_root, w_cfg)
        for vi, (v_lbl, loc_fn) in enumerate(views):
            loc = loc_fn(cz)
            point_camera(cam, loc, (0.0, 0.0, cz), ortho_scale=oscale)
            out_png = os.path.join(TMP_DIR, f"{tag}_6v_{ri:02d}_{vi}.png")
            bpy.context.scene.render.filepath = out_png
            bpy.ops.render.render(write_still=True)
    print(f"[RENDERED 6-VIEWS] {tag} ({len(clips)*len(views)} frames)")


def render_weapon_grips_closeup(tag: str, glb_path: str):
    """Render close-up of right hand holding all 4 weapons (Front + Side + Hand Macro) in IDLE pose."""
    for wk, w_title in [
        ("thanh_van_kiem", "THANH VAN KIEM"),
        ("phat_tran",      "PHAT TRAN"),
        ("than_con",       "THAN CON"),
        ("than_bua",       "THAN BUA"),
    ]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        cam = setup_scene_render(380, 420)
        bpy.ops.import_scene.gltf(filepath=glb_path)
        arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
        w_cfg = WEAPON_TRANSFORMS[tag][wk]
        w_root, _ = attach_weapon_objects(os.path.join(ASSETS_DIR, w_cfg["glb"]))
        set_clip_frame(arm, "idle", 0.12)
        position_weapon_on_hand(arm, w_root, w_cfg)

        pb_hand = arm.pose.bones["mixamorig:RightHand"]
        hand_pos = (arm.matrix_world @ pb_hand.matrix).translation

        # 1) Full-body 3/4 view showing weapon scale & angle
        point_camera(cam, (-1.6, -2.8, 0.95), (0.0, 0.0, 0.88), ortho_scale=2.25)
        bpy.context.scene.render.filepath = os.path.join(TMP_DIR, f"{tag}_wg_{wk}_0.png")
        bpy.ops.render.render(write_still=True)

        # 2) Tight macro close-up right on the fist & grip (Front-Right outer angle)
        point_camera(cam, (hand_pos.x - 0.55, hand_pos.y - 0.75, hand_pos.z - 0.04),
                     (hand_pos.x, hand_pos.y - 0.06, hand_pos.z - 0.06), ortho_scale=0.42)
        bpy.context.scene.render.filepath = os.path.join(TMP_DIR, f"{tag}_wg_{wk}_1.png")
        bpy.ops.render.render(write_still=True)

        # 3) Tight macro close-up from inside-front (showing curled fingers wrapping grip)
        point_camera(cam, (hand_pos.x + 0.55, hand_pos.y - 0.75, hand_pos.z - 0.04),
                     (hand_pos.x, hand_pos.y - 0.06, hand_pos.z - 0.06), ortho_scale=0.42)
        bpy.context.scene.render.filepath = os.path.join(TMP_DIR, f"{tag}_wg_{wk}_2.png")
        bpy.ops.render.render(write_still=True)
    print(f"[RENDERED WEAPON GRIPS] {tag} (12 frames)")


def main():
    for tag, fname in [("nam", "nam_unified.glb"), ("nu", "nu_unified.glb")]:
        glb_p = os.path.join(PROCESSED_DIR, fname)
        render_6views_for_model(tag, glb_p)
        render_weapon_grips_closeup(tag, glb_p)
    print("\n[AUDIT COMPLETE] All 6-view animation grids & weapon grip sheets rendered!")


if __name__ == "__main__":
    main()
