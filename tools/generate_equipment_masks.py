"""
Generate clean, denoised, zero-bleed 1024x1024 RGB Region Masks for all 16 textured
equipment GLBs (4 default weapons + 12 armor GLBs) without modifying any source .glb!

Canonical RGB Mask Standard (EquipmentColorSystem):
  R (Red)   = Vùng Chính (Primary: thân giáp, phiến giáp chính, lưỡi/đầu vũ khí)
  G (Green) = Vùng Phụ (Secondary: dây da, lớp lót vải tối, khe giáp, cán cầm)
  B (Blue)  = Vùng Viền & Chi Tiết Nhấn (Trim: viền kim loại, hoa văn chạm khắc, khóa, hộ thủ)

Runs inside Blender 5.2 CLI:
  blender --background --python tools/generate_equipment_masks.py
"""
import os
import bpy
import numpy as np

PROJECT_DIR = r"d:\Games\game-3d"
MASK_OUT_DIR = os.path.join(PROJECT_DIR, "assets_3d", "masks", "equip")
ARTIFACT_SHEET = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\equipment_masks_audit.jpg"
MASK_SIZE = 1024

TARGETS = [
    # 4 Vũ khí nền (Pháp Bảo)
    ("thanh_van_kiem", os.path.join(PROJECT_DIR, "assets_3d", "thanh_van_kiem.glb"), "weapon"),
    ("phat_tran",      os.path.join(PROJECT_DIR, "assets_3d", "phat_tran.glb"),      "weapon"),
    ("than_con",       os.path.join(PROJECT_DIR, "assets_3d", "than_con.glb"),       "weapon"),
    ("than_bua",       os.path.join(PROJECT_DIR, "assets_3d", "than_bua.glb"),       "weapon"),
    # 12 Trang bị giáp tách _nam / _nu
    ("non_mao_giap_nang_nam", os.path.join(PROJECT_DIR, "assets_3d", "equipment", "non_mao_giap_nang_nam.glb"), "armor_heavy"),
    ("non_mao_giap_nang_nu",  os.path.join(PROJECT_DIR, "assets_3d", "equipment", "non_mao_giap_nang_nu.glb"),  "armor_heavy"),
    ("non_mao_giap_nhe_nam",  os.path.join(PROJECT_DIR, "assets_3d", "equipment", "non_mao_giap_nhe_nam.glb"),  "armor_light"),
    ("non_mao_giap_nhe_nu",   os.path.join(PROJECT_DIR, "assets_3d", "equipment", "non_mao_giap_nhe_nu.glb"),   "armor_light"),
    ("y_phuc_giap_nang_nam",  os.path.join(PROJECT_DIR, "assets_3d", "equipment", "y_phuc_giap_nang_nam.glb"),  "armor_heavy"),
    ("y_phuc_giap_nang_nu",   os.path.join(PROJECT_DIR, "assets_3d", "equipment", "y_phuc_giap_nang_nu.glb"),   "armor_heavy"),
    ("y_phuc_giap_nhe_nam",   os.path.join(PROJECT_DIR, "assets_3d", "equipment", "y_phuc_giap_nhe_nam.glb"),   "armor_light"),
    ("y_phuc_giap_nhe_nu",    os.path.join(PROJECT_DIR, "assets_3d", "equipment", "y_phuc_giap_nhe_nu.glb"),    "armor_light"),
    ("giay_giap_nang_nam",    os.path.join(PROJECT_DIR, "assets_3d", "equipment", "giay_giap_nang_nam.glb"),    "armor_heavy"),
    ("giay_giap_nang_nu",     os.path.join(PROJECT_DIR, "assets_3d", "equipment", "giay_giap_nang_nu.glb"),     "armor_heavy"),
    ("giay_giap_nhe_nam",     os.path.join(PROJECT_DIR, "assets_3d", "equipment", "giay_giap_nhe_nam.glb"),     "armor_light"),
    ("giay_giap_nhe_nu",      os.path.join(PROJECT_DIR, "assets_3d", "equipment", "giay_giap_nhe_nu.glb"),      "armor_light"),
]


def img_to_numpy(bl_img, target_size=MASK_SIZE):
    w, h = bl_img.size[0], bl_img.size[1]
    px = np.empty(w * h * 4, dtype=np.float32)
    bl_img.pixels.foreach_get(px)
    arr = px.reshape((h, w, 4))
    # Flip vertically because Blender image origin is bottom-left, Godot/PNG is top-left
    arr = np.flipud(arr)
    if w != target_size or h != target_size:
        # Fast box downsample / nearest resize in pure numpy
        yi = (np.arange(target_size) * h) // target_size
        xi = (np.arange(target_size) * w) // target_size
        arr = arr[np.ix_(yi, xi)]
    return arr


def extract_pbr_maps(glb_path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    albedo_img = None
    orm_img = None
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        bsdf = None
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                bsdf = n
                break
        if bsdf is None:
            continue

        def trace_image(sock, depth=0):
            if depth > 6 or not sock or not sock.is_linked:
                return None
            for lk in sock.links:
                nd = lk.from_node
                if nd.type == 'TEX_IMAGE' and nd.image:
                    return nd.image
                for inp in nd.inputs:
                    found = trace_image(inp, depth + 1)
                    if found:
                        return found
            return None

        if albedo_img is None:
            albedo_img = trace_image(bsdf.inputs.get("Base Color"))
        if orm_img is None:
            orm_img = trace_image(bsdf.inputs.get("Metallic"))
        if orm_img is None:
            orm_img = trace_image(bsdf.inputs.get("Roughness"))
        if albedo_img is not None:
            break

    albedo = img_to_numpy(albedo_img, MASK_SIZE)[:, :, :3] if albedo_img else np.full((MASK_SIZE, MASK_SIZE, 3), 0.5, dtype=np.float32)
    if orm_img:
        orm = img_to_numpy(orm_img, MASK_SIZE)[:, :, :3]
    else:
        orm = np.zeros((MASK_SIZE, MASK_SIZE, 3), dtype=np.float32)
        orm[:, :, 1] = 0.65
        orm[:, :, 2] = 0.15
    return albedo, orm


def box_blur_3x3(arr):
    p = np.pad(arr, ((1, 1), (1, 1)), mode='edge')
    return (
        p[0:-2, 0:-2] + p[0:-2, 1:-1] + p[0:-2, 2:] +
        p[1:-1, 0:-2] + p[1:-1, 1:-1] * 2.0 + p[1:-1, 2:] +
        p[2:,   0:-2] + p[2:,   1:-1] + p[2:,   2:]
    ) / 10.0


def majority_denoise(cls_map, iterations=2):
    """3x3 majority filter to remove isolated pixel speckles & jagged edges without blurring real seams."""
    cur = cls_map.copy()
    for _ in range(iterations):
        p = np.pad(cur, ((1, 1), (1, 1)), mode='edge')
        counts = np.zeros((3, cur.shape[0], cur.shape[1]), dtype=np.int16)
        for dy in range(3):
            for dx in range(3):
                nb = p[dy:dy + cur.shape[0], dx:dx + cur.shape[1]]
                w = 2 if (dy == 1 and dx == 1) else 1
                for c in range(3):
                    counts[c] += (nb == c).astype(np.int16) * w
        cur = np.argmax(counts, axis=0).astype(np.uint8)
    return cur


def classify_equipment_mask(albedo, orm, kind, asset_key=""):
    """
    Segment texels into 3 clean, non-bleeding zones tuned to each asset's true PBR palette:
      0 -> R (Primary body / main plates / weapon core/blade)
      1 -> G (Secondary / dark straps / leather / cloth liner / handle wrap)
      2 -> B (Trim / gold-or-silver filigree / buckles / metallic ornaments / guard)
    """
    r, g, b = albedo[:, :, 0], albedo[:, :, 1], albedo[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    diff = mx - mn
    sat = np.where(mx > 1e-4, diff / np.maximum(mx, 1e-4), 0.0)

    # HSV Hue in [0, 360)
    hue = np.zeros_like(mx)
    mask_d = diff > 1e-4
    m_r = mask_d & (mx == r)
    m_g = mask_d & (mx == g) & (~m_r)
    m_b = mask_d & (~m_r) & (~m_g)
    hue[m_r] = (60.0 * ((g[m_r] - b[m_r]) / diff[m_r])) % 360.0
    hue[m_g] = 60.0 * ((b[m_g] - r[m_g]) / diff[m_g]) + 120.0
    hue[m_b] = 60.0 * ((r[m_b] - g[m_b]) / diff[m_b]) + 240.0

    rough = orm[:, :, 1]
    metal = orm[:, :, 2]

    valid = lum > 0.015
    if np.any(valid):
        p18 = float(np.percentile(lum[valid], 18))
        p26 = float(np.percentile(lum[valid], 26))
        p78 = float(np.percentile(lum[valid], 78))
        p86 = float(np.percentile(lum[valid], 86))
        m75 = float(np.percentile(metal[valid], 75))
    else:
        p18, p26, p78, p86, m75 = 0.14, 0.22, 0.62, 0.74, 0.50

    is_gold = (hue >= 16.0) & (hue <= 64.0) & (sat >= 0.22) & (lum >= 0.20)
    gold_ratio = float(np.mean(is_gold))

    # --- 1. TRIM / METALLIC FILIGREE (Channel B = class 2) ---
    if asset_key == "thanh_van_kiem":
        # Lưỡi kiếm ngọc bích/xanh dương = R; hộ thủ & chuôi vàng = B; khe tối & bọc cán = G
        is_blade = (hue >= 120.0) & (hue <= 225.0) & (sat >= 0.12)
        is_trim = (~is_blade) & (is_gold | ((metal >= 0.55) & (lum >= 0.42)))
        is_secondary = (~is_blade) & (~is_trim) | ((~is_blade) & (lum <= p18))
        is_trim = is_trim & (~is_secondary)
    elif asset_key == "phat_tran":
        # Chùm phất trắng sáng = R; cán gỗ tối = G; vòng khảm xanh/vàng = B
        is_ornament = ((hue >= 90.0) & (hue <= 195.0) & (sat >= 0.18)) | (is_gold & (lum >= 0.34))
        is_secondary = (~is_ornament) & (lum <= 0.46) & (sat >= 0.12)
        is_trim = is_ornament
    elif asset_key == "than_con":
        # Thân côn đỏ/sắt = R; khe/dây quấn tối = G; đai vàng chạm rồng = B
        is_crimson = ((hue <= 20.0) | (hue >= 335.0)) & (sat >= 0.25) & (lum >= 0.12)
        is_trim = (~is_crimson) & (is_gold | ((metal >= 0.65) & (lum >= 0.52)))
        is_secondary = (~is_trim) & (~is_crimson) & (lum <= p26)
    elif asset_key == "than_bua":
        # Đầu búa thép rèn = R; cán/khe tối = G; hoa văn đồng/vàng = B
        is_trim = is_gold | ((metal >= 0.72) & (rough <= 0.38) & (lum >= p86))
        is_secondary = (~is_trim) & (lum <= p26) & (metal <= 0.50)
    else:
        # 12 món Giáp (Nón Mão, Y Phục, Giày): phân tách thông minh cho cả giáp ánh vàng lẫn giáp bạc/lam/trắng!
        trim_score = metal * 0.55 + lum * 0.35 + (1.0 - rough) * 0.10
        ts84 = float(np.percentile(trim_score[valid], 84)) if np.any(valid) else 0.62
        if gold_ratio > 0.38:
            # Món toàn thân tông đồng/vàng (VD: non_mao_giap_nhe_nam): chỉ lấy gờ sáng/ánh kim nổi làm B (~18%), giữ thân chính R!
            is_trim = (trim_score >= ts84) & (lum >= p78)
        elif gold_ratio >= 0.06:
            # Món có viền vàng rõ rệt trên nền giáp sắt/đỏ/xám: lấy đúng viền vàng + điểm kim loại nổi
            is_trim = is_gold | ((metal >= max(0.65, m75)) & (rough <= 0.40) & (lum >= p86))
        else:
            # Món tông bạc/xanh lam/trắng không có vàng (VD: y_phuc_giap_nhe_nam, y_phuc_giap_nhe_nu):
            # Lấy hoa văn nổi/viền ánh kim sáng nhất (top ~15%) làm B để viền & cường hóa cực sắc nét!
            is_trim = (trim_score >= ts84) & (lum >= p78)

        # Vùng Phụ G: lớp lót tối, dây buộc da, khe giáp (thích ứng theo phân vị thực tế của từng bộ)
        if asset_key in ("y_phuc_giap_nhe_nu", "non_mao_giap_nhe_nu"):
            # Đồ trắng-lam: các mảng xanh xám đậm / dây đai tối (dưới phân vị 26%) -> G
            is_secondary = (~is_trim) & (lum <= p26)
        else:
            dark_thresh = min(0.28, max(0.12, p26))
            is_dark_matte = (lum <= dark_thresh) & (metal <= 0.52)
            is_leather = (hue >= 8.0) & (hue <= 42.0) & (sat >= 0.16) & (lum < 0.28) & (rough >= 0.45)
            is_liner = (rough >= 0.72) & (metal <= 0.24) & (lum <= p26 * 1.15)
            is_secondary = (~is_trim) & (is_dark_matte | is_leather | is_liner)

    cls = np.zeros((MASK_SIZE, MASK_SIZE), dtype=np.uint8)  # 0 = R (Primary)
    cls[is_secondary] = 1  # 1 = G (Secondary)
    cls[is_trim] = 2       # 2 = B (Trim)

    # Khử nhiễu chấm rời & răng cưa bằng bộ lọc majority 3x3 (2 lượt)
    cls = majority_denoise(cls, iterations=2)

    # Làm mịn nhẹ 1px duy nhất tại đường biên chuyển tiếp (không lem sâu vào giữa vùng)
    r_w = box_blur_3x3((cls == 0).astype(np.float32))
    g_w = box_blur_3x3((cls == 1).astype(np.float32))
    b_w = box_blur_3x3((cls == 2).astype(np.float32))
    total = np.maximum(r_w + g_w + b_w, 1e-5)
    mask_rgb = np.stack([r_w / total, g_w / total, b_w / total], axis=-1)

    stats = (
        float(np.mean(cls == 0) * 100.0),
        float(np.mean(cls == 1) * 100.0),
        float(np.mean(cls == 2) * 100.0),
    )
    return mask_rgb, stats


def save_rgb_png(rgb_float, out_path):
    h, w, _ = rgb_float.shape
    bl_img = bpy.data.images.new(name="MaskExport", width=w, height=h, alpha=False)
    # Flip back to Blender bottom-left origin before saving PNG
    flipped = np.flipud(np.clip(rgb_float, 0.0, 1.0))
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = flipped
    bl_img.pixels.foreach_set(rgba.ravel())
    bl_img.filepath_raw = out_path
    bl_img.file_format = 'PNG'
    bl_img.save()
    bpy.data.images.remove(bl_img)


def main():
    os.makedirs(MASK_OUT_DIR, exist_ok=True)
    thumbs = []
    print("=== GENERATING 16 CLEAN 1024x1024 EQUIPMENT RGB MASKS ===")
    for key, glb_path, kind in TARGETS:
        if not os.path.exists(glb_path):
            print(f"[SKIP] Missing {glb_path}")
            continue
        albedo, orm = extract_pbr_maps(glb_path)
        mask_rgb, (pr, pg, pb) = classify_equipment_mask(albedo, orm, kind, key)
        out_png = os.path.join(MASK_OUT_DIR, f"{key}_mask.png")
        save_rgb_png(mask_rgb, out_png)
        print(f"  {key:24s} -> R(Chính)={pr:5.1f}% | G(Phụ/Lót)={pg:5.1f}% | B(Viền/Kim)={pb:5.1f}% | {out_png}")

        # Downsample 128x128 side-by-side thumbnail (Albedo | Mask) for audit contact sheet
        step = MASK_SIZE // 128
        th_a = albedo[::step, ::step, :]
        th_m = mask_rgb[::step, ::step, :]
        pair = np.concatenate([th_a, th_m], axis=1)  # 128 x 256
        thumbs.append(pair)

    # Build 4x4 contact sheet (512 x 1024) of all 16 (Albedo | RGB Mask) pairs
    if len(thumbs) == 16:
        rows = []
        for r_i in range(4):
            row = np.concatenate(thumbs[r_i * 4:(r_i + 1) * 4], axis=1)
            rows.append(row)
        sheet = np.concatenate(rows, axis=0)
        sh_h, sh_w, _ = sheet.shape
        bl_sh = bpy.data.images.new(name="AuditSheet", width=sh_w, height=sh_h, alpha=False)
        rgba = np.ones((sh_h, sh_w, 4), dtype=np.float32)
        rgba[:, :, :3] = np.flipud(np.clip(sheet, 0.0, 1.0))
        bl_sh.pixels.foreach_set(rgba.ravel())
        bl_sh.filepath_raw = ARTIFACT_SHEET
        bl_sh.file_format = 'JPEG'
        bl_sh.save()
        bpy.data.images.remove(bl_sh)
        print(f"[SHEET] Saved visual audit sheet -> {ARTIFACT_SHEET}")

    print("=== DONE GENERATING 16 EQUIPMENT RGB MASKS ===")


if __name__ == "__main__":
    main()
