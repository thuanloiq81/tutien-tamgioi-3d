"""
Generates high-craft packed VFX textures for Xianxia combat (mobile-optimized 1-draw-call shaders):
  1. Assets/vfx/rune_formation_1024.png (1024x1024 RGB, supersampled from 2048x2048):
     - R: Outer Bagua (8 Trigrams) + 16 Seal-Script Calligraphic Glyphs + Lotus Scallop Filigree (CCW layer)
     - G: Interlaced 8-Point Daoist Star + Cloud Scrolls + 16-Petal Sacred Lotus & Taiji Core (CW layer)
     - B: Soft Etched Halo + 8 Logarithmic Qi Spirals + Ethereal Mist (living energy pulse mask)
  2. Assets/vfx/impact_flare_512.png (512x512 RGB, supersampled from 1024x1024):
     - R: Sharp 8-point Xianxia Crit Cross-Flare + luminous star core
     - G: Organic brush-eroded Shockwave / Hit Splash ring (replaces plain circle!)
     - B: Organic branched Tectonic Ground Fracture / Shatter cracks (replaces sine cracks!)

Also outputs a 6-panel visual inspection sheet to the artifact directory.
"""
import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_VFX_DIR = r"d:\Games\game-3d\Assets\vfx"
OUT_PREVIEW = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\vfx_rune_and_impact_preview.jpg"
os.makedirs(OUT_VFX_DIR, exist_ok=True)

VIET_RUNE_WORDS = [
    "THIEN", "DIA", "CAN", "KHON",
    "DAO", "PHAP", "LINH", "TRAN",
    "KIEM", "LOI", "HOA", "BANG",
    "PHONG", "HUYEN", "CUC", "TIEN",
]


def _load_engraved_font(size_px: int):
    for fn in ("palab.ttf", "constanb.ttf", "georgiab.ttf", "timesbd.ttf"):
        p = os.path.join(r"C:\Windows\Fonts", fn)
        if os.path.exists(p):
            return ImageFont.truetype(p, size_px)
    return ImageFont.load_default()


def _draw_curved_viet_word(base_img, radius, center_angle, word, half, font):
    """Renders an accentless Vietnamese cultivation word curved smoothly along the circular arc
    with exact proportional per-character kerning so wide letters (H, M, N, O) never collide."""
    tile_sz = 160
    tmp_d = ImageDraw.Draw(Image.new("L", (tile_sz, tile_sz), 0))
    arc_r_px = radius * half
    # Measure exact proportional advance width for each glyph
    adv_angs = []
    bboxes = []
    for ch in word:
        bb = tmp_d.textbbox((0, 0), ch, font=font, stroke_width=1)
        bboxes.append(bb)
        cw = max(24.0, float(bb[2] - bb[0]))
        adv_angs.append((cw + 12.0) / arc_r_px)
    total_ang = sum(adv_angs)
    # Gently compress only if a 5-letter word ever exceeds its 1/16 sector budget
    max_sector = (math.tau / 16.0) * 0.78
    scale_a = min(1.0, max_sector / max(1e-5, total_ang))
    adv_angs = [a * scale_a for a in adv_angs]
    cur_ang = center_angle - sum(adv_angs) * 0.5

    for idx, ch in enumerate(word):
        a = cur_ang + adv_angs[idx] * 0.5
        cur_ang += adv_angs[idx]
        tile = Image.new("L", (tile_sz, tile_sz), 0)
        td = ImageDraw.Draw(tile)
        bb = bboxes[idx]
        tw = bb[2] - bb[0]
        th = bb[3] - bb[1]
        tx = (tile_sz - tw) * 0.5 - bb[0]
        ty = (tile_sz - th) * 0.5 - bb[1]
        td.text((tx, ty), ch, fill=255, font=font, stroke_width=1, stroke_fill=235)
        rot_deg = -math.degrees(a + math.pi * 0.5)
        rot_tile = tile.rotate(rot_deg, resample=Image.Resampling.BICUBIC, expand=False)
        px, py = _to_px(math.cos(a) * radius, math.sin(a) * radius, half)
        x0 = int(round(px - tile_sz * 0.5))
        y0 = int(round(py - tile_sz * 0.5))
        region = base_img.crop((x0, y0, x0 + tile_sz, y0 + tile_sz))
        merged = Image.fromarray(np.maximum(np.asarray(region), np.asarray(rot_tile)))
        base_img.paste(merged, (x0, y0))


def _rot_pt(x, y, ang):
    ca, sa = math.cos(ang), math.sin(ang)
    return x * ca - y * sa, x * sa + y * ca


def _to_px(x, y, half):
    return (half + x * half, half + y * half)


def _draw_tapered_stroke(draw, pts_norm, w_start, w_mid, w_end, half, fill=255):
    """Draws a smooth calligraphic brush stroke with tapered tips along normalized points."""
    if len(pts_norm) < 2:
        return
    # Catmull-Rom / dense linear subdivision for silky calligraphic curves
    dense = []
    for i in range(len(pts_norm) - 1):
        x0, y0 = pts_norm[i]
        x1, y1 = pts_norm[i + 1]
        steps = max(4, int(math.hypot(x1 - x0, y1 - y0) * half * 0.5))
        for s in range(steps):
            t = s / float(steps)
            dense.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    dense.append(pts_norm[-1])
    n = max(1, len(dense) - 1)
    for i, (xn, yn) in enumerate(dense):
        u = i / float(n)
        if u < 0.5:
            r = (w_start + (w_mid - w_start) * (u * 2.0)) * half
        else:
            r = (w_mid + (w_end - w_mid) * ((u - 0.5) * 2.0)) * half
        px, py = _to_px(xn, yn, half)
        r = max(1.0, r)
        draw.ellipse([px - r, py - r, px + r, py + r], fill=fill)


def _draw_circle_ring(draw, rad, width, half, fill=255, steps=360):
    pts = []
    for i in range(steps + 1):
        a = (i / float(steps)) * math.tau
        pts.append(_to_px(math.cos(a) * rad, math.sin(a) * rad, half))
    w_px = max(1, int(round(width * half)))
    draw.line(pts, fill=fill, width=w_px, joint="curve")


def _draw_seal_glyph(draw, radius, angle, glyph_idx, half):
    """Draws one of 16 intricate Taoist seal-script (Triện Thư / Phù Văn) calligraphic glyphs
    tangentially positioned at (radius, angle)."""
    # Local glyph coordinate system: u in [-1, 1] tangential, v in [-1, 1] radial (outward = +v)
    su = 0.056  # tangential half-width
    sv = 0.048  # radial half-height

    def map_pts(local_pts):
        out = []
        for u, v in local_pts:
            # Place on +Y axis at radius, then rotate by angle
            lx = u * su
            ly = radius + v * sv
            rx, ry = _rot_pt(lx, ly, angle)
            out.append((rx, ry))
        return out

    # 16 distinct Taoist/Xianxia seal-script stroke templates (authentic calligraphic balance)
    templates = [
        # 0: 敕 / Command Seal
        [[(-0.8, 0.7), (0.8, 0.7)], [(0.0, 0.9), (0.0, -0.85)], [(-0.65, 0.25), (0.65, 0.25), (0.55, -0.25), (-0.55, -0.25), (-0.65, 0.25)], [(-0.7, -0.75), (0.0, -0.35), (0.75, -0.78)]],
        # 1: 雷 / Thunder Seal
        [[(-0.85, 0.78), (0.85, 0.78)], [(-0.85, 0.42), (-0.85, 0.65), (0.85, 0.65), (0.85, 0.42)], [(0.0, 0.78), (0.0, -0.8)], [(-0.6, 0.1), (0.6, 0.1), (0.55, -0.7), (-0.55, -0.7), (-0.6, 0.1)], [(-0.55, -0.3), (0.55, -0.3)]],
        # 2: 劍 / Sword Seal
        [[(-0.75, 0.35), (0.0, 0.9), (0.75, 0.35)], [(-0.45, 0.3), (0.45, 0.3)], [(-0.55, -0.05), (0.55, -0.05)], [(0.0, 0.65), (0.0, -0.85)], [(-0.55, -0.55), (-0.15, -0.2), (-0.15, -0.75)], [(0.55, -0.55), (0.2, -0.2), (0.35, -0.78)]],
        # 3: 道 / Dao Seal
        [[(-0.85, 0.6), (-0.55, 0.25), (-0.75, -0.25), (-0.45, -0.75), (0.85, -0.75)], [(-0.2, 0.85), (0.15, 0.55)], [(0.55, 0.85), (0.25, 0.55)], [(-0.35, 0.5), (0.75, 0.5)], [(-0.2, 0.25), (0.6, 0.25), (0.6, -0.45), (-0.2, -0.45), (-0.2, 0.25)], [(-0.18, -0.1), (0.58, -0.1)]],
        # 4: 玄 / Xuan Mystic Knot
        [[(0.0, 0.92), (0.0, 0.62)], [(-0.8, 0.62), (0.8, 0.62)], [(0.15, 0.58), (-0.45, 0.15), (0.35, 0.05)], [(0.55, 0.22), (-0.55, -0.48), (0.65, -0.58)], [(0.45, -0.28), (0.78, -0.82)]],
        # 5: 靈 / Spirit Seal
        [[(-0.8, 0.78), (0.8, 0.78)], [(0.0, 0.78), (0.0, 0.25)], [(-0.65, 0.45), (-0.25, 0.45)], [(0.25, 0.45), (0.65, 0.45)], [(-0.65, 0.0), (-0.35, 0.0), (-0.35, -0.32), (-0.65, -0.32), (-0.65, 0.0)], [(0.35, 0.0), (0.65, 0.0), (0.65, -0.32), (0.35, -0.32), (0.35, 0.0)], [(-0.78, -0.68), (0.78, -0.68)], [(-0.25, -0.35), (-0.25, -0.68)], [(0.25, -0.35), (0.25, -0.68)]],
        # 6: 鎮 / Suppress Formation Seal
        [[(-0.75, 0.72), (0.75, 0.72)], [(0.0, 0.88), (0.0, 0.4)], [(-0.55, 0.4), (0.55, 0.4), (0.55, -0.45), (-0.55, -0.45), (-0.55, 0.4)], [(-0.52, 0.12), (0.52, 0.12)], [(-0.52, -0.16), (0.52, -0.16)], [(-0.75, -0.78), (-0.25, -0.52)], [(0.25, -0.52), (0.75, -0.78)]],
        # 7: 炎 / Blazing Flame Seal
        [[(0.0, 0.9), (0.0, 0.12)], [(-0.55, 0.65), (-0.25, 0.35)], [(0.55, 0.65), (0.25, 0.35)], [(-0.65, 0.12), (0.0, 0.45), (0.65, 0.12)], [(0.0, 0.05), (0.0, -0.82)], [(-0.65, -0.25), (-0.28, -0.5)], [(0.65, -0.25), (0.28, -0.5)], [(-0.78, -0.82), (0.0, -0.38), (0.78, -0.82)]],
        # 8: 罡 / Astral Star Seal
        [[(-0.78, 0.78), (0.78, 0.78), (0.78, 0.32), (-0.78, 0.32), (-0.78, 0.78)], [(-0.26, 0.78), (-0.26, 0.32)], [(0.26, 0.78), (0.26, 0.32)], [(-0.72, 0.02), (0.72, 0.02)], [(0.0, 0.02), (0.0, -0.78)], [(0.0, -0.38), (0.62, -0.38)], [(-0.82, -0.78), (0.82, -0.78)]],
        # 9: 冰 / Frost Crystal Seal
        [[(0.0, 0.9), (0.0, -0.85), (-0.28, -0.65)], [(-0.78, 0.38), (-0.25, 0.38), (-0.65, -0.35)], [(0.65, 0.45), (0.12, 0.05)], [(0.08, 0.02), (0.78, -0.68)], [(-0.78, 0.72), (-0.52, 0.56)]],
        # 10: 乾 / Heaven Seal
        [[(-0.78, 0.68), (0.78, 0.68)], [(-0.5, 0.85), (-0.5, 0.48)], [(0.5, 0.85), (0.5, 0.48)], [(-0.62, 0.25), (0.62, 0.25), (0.62, -0.18), (-0.62, -0.18), (-0.62, 0.25)], [(-0.8, -0.46), (0.8, -0.46)], [(0.0, 0.48), (0.0, -0.85)], [(-0.42, -0.82), (0.42, -0.82)]],
        # 11: 坤 / Earth Seal
        [[(-0.82, 0.22), (-0.28, 0.22)], [(-0.55, 0.72), (-0.55, -0.58)], [(-0.82, -0.48), (-0.22, -0.68)], [(-0.08, 0.48), (0.78, 0.48), (0.78, -0.32), (-0.08, -0.32), (-0.08, 0.48)], [(-0.06, 0.08), (0.76, 0.08)], [(0.35, 0.86), (0.35, -0.85)]],
        # 12: 封 / Seal Binding
        [[(-0.78, 0.56), (-0.08, 0.56)], [(-0.42, 0.86), (-0.42, 0.22)], [(-0.82, 0.22), (-0.05, 0.22)], [(-0.78, -0.22), (-0.08, -0.22)], [(-0.42, 0.08), (-0.42, -0.62)], [(-0.82, -0.68), (-0.02, -0.48)], [(0.12, 0.28), (0.85, 0.28)], [(0.58, 0.84), (0.58, -0.82), (0.28, -0.62)], [(0.2, -0.1), (0.42, -0.35)]],
        # 13: 陣 / Array Formation
        [[(-0.82, 0.75), (-0.42, 0.75), (-0.62, 0.32), (-0.38, -0.08), (-0.62, -0.35)], [(-0.82, 0.75), (-0.82, -0.82)], [(-0.18, 0.62), (0.8, 0.62)], [(-0.12, 0.28), (0.72, 0.28), (0.72, -0.28), (-0.12, -0.28), (-0.12, 0.28)], [(-0.18, -0.58), (0.82, -0.58)], [(0.3, 0.86), (0.3, -0.84)]],
        # 14: 破 / Shatter Seal
        [[(-0.82, 0.68), (-0.15, 0.68)], [(-0.48, 0.65), (-0.82, -0.15)], [(-0.68, 0.05), (-0.22, 0.05), (-0.22, -0.65), (-0.68, -0.65), (-0.68, 0.05)], [(0.05, 0.52), (0.8, 0.52), (0.68, 0.22)], [(0.05, 0.52), (-0.02, -0.78)], [(0.42, 0.85), (0.42, 0.1)], [(0.1, 0.08), (0.72, 0.08), (0.12, -0.75)], [(0.18, -0.05), (0.82, -0.78)]],
        # 15: 極 / Apex Taiji Seal
        [[(-0.82, 0.72), (0.82, 0.72)], [(-0.62, 0.35), (0.62, 0.35)], [(0.0, 0.72), (0.0, -0.84)], [(-0.68, -0.05), (0.68, -0.05)], [(-0.48, 0.35), (-0.68, -0.68)], [(0.48, 0.35), (0.68, -0.68)], [(-0.82, -0.82), (0.82, -0.82)]],
    ]
    strokes = templates[glyph_idx % len(templates)]
    for st in strokes:
        _draw_tapered_stroke(draw, map_pts(st), 0.0022, 0.0046, 0.0024, half, fill=248)


def _draw_bagua_trigram(draw, radius, angle, bits, half):
    """Draws one authentic Bagua trigram (3 bars, each solid=1 or broken=0) with calligraphic tapered ends."""
    bar_w = 0.105
    gap_w = 0.017
    bar_dr = 0.024
    for row, bit in enumerate(bits):
        r = radius + (row - 1) * bar_dr
        if bit == 1:
            p0 = _rot_pt(-bar_w * 0.5, r, angle)
            p1 = _rot_pt(+bar_w * 0.5, r, angle)
            _draw_tapered_stroke(draw, [p0, p1], 0.0048, 0.0068, 0.0048, half, fill=255)
        else:
            p0 = _rot_pt(-bar_w * 0.5, r, angle)
            p1 = _rot_pt(-gap_w * 0.5, r, angle)
            p2 = _rot_pt(+gap_w * 0.5, r, angle)
            p3 = _rot_pt(+bar_w * 0.5, r, angle)
            _draw_tapered_stroke(draw, [p0, p1], 0.0048, 0.0068, 0.0042, half, fill=255)
            _draw_tapered_stroke(draw, [p2, p3], 0.0042, 0.0068, 0.0048, half, fill=255)


def build_rune_formation_1024():
    S = 2048
    H = S * 0.5

    # --- R CHANNEL: Outer Filigree + 16 Taoist Seal Glyphs + 8 Bagua Trigrams ---
    img_r = Image.new("L", (S, S), 0)
    dr = ImageDraw.Draw(img_r)

    # Outer ornate filigree borders
    _draw_circle_ring(dr, 0.962, 0.0055, H, 240)
    _draw_circle_ring(dr, 0.940, 0.0028, H, 190)
    _draw_circle_ring(dr, 0.912, 0.0062, H, 255)
    _draw_circle_ring(dr, 0.766, 0.0062, H, 255)
    _draw_circle_ring(dr, 0.742, 0.0030, H, 200)
    _draw_circle_ring(dr, 0.616, 0.0050, H, 235)

    # 32 scalloped lotus-arch filigree waves between r=0.912 and r=0.962
    for i in range(32):
        a0 = (i / 32.0) * math.tau
        a1 = ((i + 1) / 32.0) * math.tau
        pts = []
        for s in range(13):
            u = s / 12.0
            a = a0 + (a1 - a0) * u
            r = 0.916 + 0.040 * math.sin(u * math.pi)
            pts.append(_to_px(math.cos(a) * r, math.sin(a) * r, H))
        dr.line(pts, fill=215, width=5, joint="curve")
        # Fine pearl bead at each scallop valley
        px, py = _to_px(math.cos(a0) * 0.946, math.sin(a0) * 0.946, H)
        dr.ellipse([px - 5, py - 5, px + 5, py + 5], fill=255)

    # 8 cardinal sword-tip medallions on outer rim + radial divider spokes for Bagua sectors
    bagua_bits = [
        (1, 1, 1),  # Càn (Thiên)
        (0, 1, 1),  # Đoài (Trạch)
        (1, 0, 1),  # Ly (Hỏa)
        (0, 0, 1),  # Chấn (Lôi)
        (1, 1, 0),  # Tốn (Phong)
        (0, 1, 0),  # Khảm (Thủy)
        (1, 0, 0),  # Cấn (Sơn)
        (0, 0, 0),  # Khôn (Địa)
    ]
    for k in range(8):
        ang = (k / 8.0) * math.tau
        _draw_bagua_trigram(dr, 0.680, ang, bagua_bits[k], H)

        # Sector divider line between Bagua trigrams
        da = ang + math.pi / 8.0
        p_in = _to_px(math.cos(da) * 0.620, math.sin(da) * 0.620, H)
        p_out = _to_px(math.cos(da) * 0.762, math.sin(da) * 0.762, H)
        dr.line([p_in, p_out], fill=200, width=5)
        # Small diamond knot on the divider
        dm = _to_px(math.cos(da) * 0.690, math.sin(da) * 0.690, H)
        dr.polygon([
            (dm[0], dm[1] - 11), (dm[0] + 11, dm[1]),
            (dm[0], dm[1] + 11), (dm[0] - 11, dm[1])
        ], fill=245)

        # Outer cardinal lotus-lance medallion
        tip = _to_px(math.cos(ang) * 0.992, math.sin(ang) * 0.992, H)
        base = _to_px(math.cos(ang) * 0.912, math.sin(ang) * 0.912, H)
        side_l = _to_px(math.cos(ang - 0.048) * 0.948, math.sin(ang - 0.048) * 0.948, H)
        side_r = _to_px(math.cos(ang + 0.048) * 0.948, math.sin(ang + 0.048) * 0.948, H)
        dr.polygon([tip, side_l, base, side_r], outline=255, fill=140)
        dr.line([tip, side_l, base, side_r, tip], fill=255, width=5)

    # 16 Accentless Vietnamese Cultivation Inscriptions curved around r = 0.838
    viet_font = _load_engraved_font(74)
    for g_idx, word in enumerate(VIET_RUNE_WORDS):
        ang = -math.pi * 0.5 + (g_idx / 16.0) * math.tau
        _draw_curved_viet_word(img_r, 0.838, ang, word, H, viet_font)
        # Ornate diamond-star separator between adjacent Vietnamese words
        sa = ang + math.pi / 16.0
        dm = _to_px(math.cos(sa) * 0.838, math.sin(sa) * 0.838, H)
        dr.polygon([
            (dm[0], dm[1] - 10), (dm[0] + 10, dm[1]),
            (dm[0], dm[1] + 10), (dm[0] - 10, dm[1])
        ], fill=245)
        for rr in (0.798, 0.878):
            bx, by = _to_px(math.cos(sa) * rr, math.sin(sa) * rr, H)
            dr.ellipse([bx - 3, by - 3, bx + 3, by + 3], fill=200)

    # --- G CHANNEL: Inner 8-Point Daoist Star + Cloud Scrolls + 16-Petal Lotus + Taiji Core ---
    img_g = Image.new("L", (S, S), 0)
    dg = ImageDraw.Draw(img_g)

    # Interlaced double-lined 8-point Celestial Star (two rotated squares, r=0.605 & r=0.578)
    for rot_off in (0.0, math.pi / 4.0):
        for r_sq, w_sq, col_sq in ((0.606, 7, 255), (0.574, 4, 200)):
            sq_pts = []
            for k in range(5):
                a = rot_off + (k % 4) * (math.pi * 0.5)
                sq_pts.append(_to_px(math.cos(a) * r_sq, math.sin(a) * r_sq, H))
            dg.line(sq_pts, fill=col_sq, width=w_sq, joint="miter")
        # Concave star sweeping arcs connecting the 4 tips
        for k in range(4):
            a0 = rot_off + k * (math.pi * 0.5)
            a1 = a0 + math.pi * 0.5
            arc_pts = []
            for s in range(25):
                u = s / 24.0
                a = a0 + (a1 - a0) * u
                r = 0.606 - 0.145 * math.sin(u * math.pi)
                arc_pts.append(_to_px(math.cos(a) * r, math.sin(a) * r, H))
            dg.line(arc_pts, fill=215, width=4, joint="curve")

    # 8 Xianxia Cloud Scrolls (Vân Văn) nestled in the star valleys (r=0.45..0.55)
    for k in range(8):
        ang = (k / 8.0) * math.tau + math.pi / 8.0
        for sgn in (-1.0, 1.0):
            c_pts = []
            for s in range(19):
                u = s / 18.0
                # Graceful S-curl cloud scroll
                t_ang = ang + sgn * (0.02 + 0.16 * u - 0.06 * math.sin(u * math.pi * 2.0))
                r = 0.435 + 0.105 * u + 0.022 * math.sin(u * math.pi * 2.5)
                c_pts.append((math.cos(t_ang) * r, math.sin(t_ang) * r))
            _draw_tapered_stroke(dg, c_pts, 0.0018, 0.0042, 0.0022, H, fill=225)

    # Middle Constellation Ring (Tinh Đẩu Liên Châu)
    _draw_circle_ring(dg, 0.422, 0.0048, H, 240)
    _draw_circle_ring(dg, 0.392, 0.0026, H, 195)
    for k in range(16):
        a = (k / 16.0) * math.tau
        px, py = _to_px(math.cos(a) * 0.407, math.sin(a) * 0.407, H)
        rad = 7 if (k % 2 == 0) else 4
        dg.ellipse([px - rad, py - rad, px + rad, py + rad], fill=250 if k % 2 == 0 else 190)

    # Sacred 16-Petal Xianxia Lotus (8 outer + 8 inner offset petals with fine vein ribs!)
    for layer_i, (r_base, r_tip, ang_off, width_rad, col_p) in enumerate((
        (0.185, 0.382, 0.0, 0.255, 250),
        (0.155, 0.325, math.pi / 8.0, 0.220, 225),
    )):
        for k in range(8):
            ca = (k / 8.0) * math.tau + ang_off
            for sgn in (-1.0, 1.0):
                p_pts = []
                for s in range(17):
                    u = s / 16.0
                    # Pointed lotus petal curve
                    r = r_base + (r_tip - r_base) * u
                    spread = width_rad * math.sin(u * math.pi) * (1.0 - 0.32 * u)
                    a = ca + sgn * spread
                    p_pts.append((math.cos(a) * r, math.sin(a) * r))
                _draw_tapered_stroke(dg, p_pts, 0.0020, 0.0044, 0.0018, H, fill=col_p)
            # Central petal vein
            v0 = (math.cos(ca) * (r_base + 0.025), math.sin(ca) * (r_base + 0.025))
            v1 = (math.cos(ca) * (r_tip - 0.025), math.sin(ca) * (r_tip - 0.025))
            _draw_tapered_stroke(dg, [v0, v1], 0.0014, 0.0024, 0.0012, H, fill=185)

    # Central Taiji (Yin-Yang) Seal Core (r = 0.168)
    _draw_circle_ring(dg, 0.168, 0.0055, H, 255)
    _draw_circle_ring(dg, 0.148, 0.0022, H, 180)
    # S-curve bisecting Taiji
    s_pts = []
    for s in range(33):
        u = s / 32.0
        if u <= 0.5:
            a = -math.pi * 0.5 + (u * 2.0) * math.pi
            x = math.cos(a) * 0.084
            y = 0.084 + math.sin(a) * 0.084
        else:
            a = math.pi * 0.5 - ((u - 0.5) * 2.0) * math.pi
            x = -math.cos(a) * 0.084
            y = -0.084 + math.sin(a) * 0.084
        s_pts.append((x, y))
    _draw_tapered_stroke(dg, s_pts, 0.0025, 0.0052, 0.0025, H, fill=255)
    # Two Taiji eyes (Yin-Yang seeds)
    for ey in (-0.084, 0.084):
        ex_px, ey_px = _to_px(0.0, ey, H)
        dg.ellipse([ex_px - 22, ey_px - 22, ex_px + 22, ey_px + 22], outline=255, width=6, fill=135)
        dg.ellipse([ex_px - 8, ey_px - 8, ex_px + 8, ey_px + 8], fill=255)

    # --- B CHANNEL: Etched Spiritual Glow + 8 Logarithmic Qi Veins ---
    img_b_veins = Image.new("L", (S, S), 0)
    db = ImageDraw.Draw(img_b_veins)
    for k in range(8):
        a_start = (k / 8.0) * math.tau
        pts = []
        for s in range(41):
            u = s / 40.0
            r = 0.16 + 0.78 * u
            a = a_start + u * 0.92
            pts.append((math.cos(a) * r, math.sin(a) * r))
        _draw_tapered_stroke(db, pts, 0.0020, 0.0060, 0.0020, H, fill=160)

    # Downsample crisp R & G with Lanczos (2048 -> 1024 = super crisp anti-aliased strokes!)
    r_1024 = img_r.resize((1024, 1024), Image.Resampling.LANCZOS)
    g_1024 = img_g.resize((1024, 1024), Image.Resampling.LANCZOS)
    v_1024 = img_b_veins.resize((1024, 1024), Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(radius=4.5))

    # Build soft halo in B channel from blurred R+G + qi veins + radial ethereal mist
    r_np = np.asarray(r_1024, dtype=np.float32) / 255.0
    g_np = np.asarray(g_1024, dtype=np.float32) / 255.0
    comb_img = Image.fromarray(np.clip(np.maximum(r_np, g_np) * 255.0, 0, 255).astype(np.uint8))
    halo_tight = np.asarray(comb_img.filter(ImageFilter.GaussianBlur(radius=6.0)), dtype=np.float32) / 255.0
    halo_wide = np.asarray(comb_img.filter(ImageFilter.GaussianBlur(radius=18.0)), dtype=np.float32) / 255.0
    vein_np = np.asarray(v_1024, dtype=np.float32) / 255.0

    yy, xx = np.mgrid[0:1024, 0:1024].astype(np.float32)
    nx = (xx / 511.5) - 1.0
    ny = (yy / 511.5) - 1.0
    rad = np.sqrt(nx * nx + ny * ny)
    rad_mask = np.clip((1.0 - rad) / 0.06, 0.0, 1.0)
    center_glow = np.exp(-rad * rad * 8.0) * 0.45

    b_np = np.clip((halo_tight * 0.70 + halo_wide * 0.45 + vein_np * 0.65 + center_glow) * rad_mask, 0.0, 1.0)
    b_1024 = Image.fromarray((b_np * 255.0).astype(np.uint8))

    packed = Image.merge("RGB", (r_1024, g_1024, b_1024))
    out_rune = os.path.join(OUT_VFX_DIR, "rune_formation_1024.png")
    packed.save(out_rune, optimize=True)
    print(f"[SAVED] {out_rune} ({os.path.getsize(out_rune)/1024:.1f} KB)")
    return r_np, g_np, b_np


def build_impact_flare_512():
    """Creates 512x512 RGB packed texture:
      R = Sharp 8-point Xianxia Crit Star Cross-Flare
      G = Organic brush-splashed Shockwave / Hit Impact Ring
      B = Organic branched Tectonic Ground Fracture / Shatter Crack Map
    """
    S = 1024
    H = S * 0.5
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    nx = (xx - H) / H
    ny = (yy - H) / H
    r = np.sqrt(nx * nx + ny * ny) + 1e-6
    ang = np.arctan2(ny, nx)

    # --- R CHANNEL: Crisp 8-point Xianxia Crit Cross-Flare ---
    # Primary horizontal + vertical razor spikes (slightly tilted 12 deg for dynamic manga/xianxia flair)
    t_ang = math.radians(12.0)
    rx = nx * math.cos(t_ang) - ny * math.sin(t_ang)
    ry = nx * math.sin(t_ang) + ny * math.cos(t_ang)
    spike_h = np.exp(-np.abs(ry) * 34.0) * np.exp(-np.abs(rx) * 2.1)
    spike_v = np.exp(-np.abs(rx) * 34.0) * np.exp(-np.abs(ry) * 2.4)
    # Secondary diagonal razor spikes (45 deg)
    d1 = (rx + ry) * 0.7071
    d2 = (rx - ry) * 0.7071
    diag1 = np.exp(-np.abs(d1) * 42.0) * np.exp(-np.abs(d2) * 3.8) * 0.65
    diag2 = np.exp(-np.abs(d2) * 42.0) * np.exp(-np.abs(d1) * 3.8) * 0.65
    core = np.exp(-r * r * 22.0) * 1.15
    inner_halo = np.exp(-r * r * 5.5) * 0.35
    # Subtle radial rays
    rays = (0.5 + 0.5 * np.cos(ang * 16.0)) ** 4 * np.exp(-r * 3.2) * 0.35
    r_ch = np.clip((spike_h + spike_v + diag1 + diag2 + core + inner_halo + rays) * np.clip((0.98 - r) / 0.14, 0.0, 1.0), 0.0, 1.0)

    # --- G CHANNEL: Organic Ink-Brush Splashed Impact / Shockwave Ring ---
    rng = np.random.default_rng(2026)
    # Multi-frequency angular turbulence so the ring looks like raging qi, NOT a clean donut
    wob = (
        0.045 * np.sin(ang * 5.0 + 0.4)
        + 0.032 * np.cos(ang * 9.0 - 1.1)
        + 0.022 * np.sin(ang * 17.0 + 2.0)
        + 0.014 * np.cos(ang * 29.0 + r * 12.0)
    )
    rr = r + wob
    main_ring = np.exp(-((rr - 0.70) ** 2) / 0.0055)
    # Trailing directional splash streaks bursting outward from the ring
    streaks = (0.5 + 0.5 * np.sin(ang * 23.0 + 0.7 * np.sin(ang * 7.0))) ** 3
    outer_splash = streaks * np.clip((0.94 - rr) / 0.28, 0.0, 1.0) * np.clip((rr - 0.54) / 0.16, 0.0, 1.0) * 0.85
    inner_whisp = np.exp(-((rr - 0.46) ** 2) / 0.0030) * (0.45 + 0.55 * np.sin(ang * 11.0 + 1.2) ** 2) * 0.55
    g_ch = np.clip((main_ring + outer_splash + inner_whisp) * np.clip((0.98 - r) / 0.08, 0.0, 1.0), 0.0, 1.0)

    # --- B CHANNEL: Organic Branched Tectonic Ground Fracture Cracks ---
    crack_img = Image.new("L", (S, S), 0)
    dc = ImageDraw.Draw(crack_img)

    def _draw_jagged_crack(x0, y0, theta, length, width, depth):
        segs = 14 if depth == 0 else 8
        cx, cy = x0, y0
        cur_a = theta
        for s in range(segs):
            u = s / float(segs)
            step = (length / segs) * float(rng.uniform(0.82, 1.18))
            cur_a += float(rng.uniform(-0.26, 0.26))
            nx1 = cx + math.cos(cur_a) * step
            ny1 = cy + math.sin(cur_a) * step
            if math.hypot(nx1, ny1) > 0.94:
                break
            w_now = max(1, int(round(width * (1.0 - 0.72 * u))))
            val = int(255 * (1.0 - 0.35 * u))
            dc.line([_to_px(cx, cy, H), _to_px(nx1, ny1, H)], fill=val, width=w_now)
            # Spawn sharp forked sub-cracks
            if depth < 2 and s >= 2 and s <= segs - 2 and rng.random() < (0.42 if depth == 0 else 0.28):
                fork_sgn = 1.0 if rng.random() > 0.5 else -1.0
                _draw_jagged_crack(
                    nx1, ny1,
                    cur_a + fork_sgn * float(rng.uniform(0.38, 0.82)),
                    length * float(rng.uniform(0.32, 0.55)),
                    max(2.0, width * 0.55),
                    depth + 1,
                )
            cx, cy = nx1, ny1

    # 11 primary tectonic fault cracks radiating from shattered impact crater
    n_main = 11
    for i in range(n_main):
        a = (i / float(n_main)) * math.tau + float(rng.uniform(-0.18, 0.18))
        _draw_jagged_crack(0.0, 0.0, a, float(rng.uniform(0.68, 0.90)), float(rng.uniform(10.0, 15.0)), 0)

    # Shattered polygonal crater ring around center (r ~ 0.18..0.30)
    crater_pts = []
    for i in range(14):
        a = (i / 14.0) * math.tau
        cr = float(rng.uniform(0.16, 0.28))
        crater_pts.append(_to_px(math.cos(a) * cr, math.sin(a) * cr, H))
    crater_pts.append(crater_pts[0])
    dc.line(crater_pts, fill=210, width=7)

    # Add soft heat glow along the fracture edges
    b_sharp = np.asarray(crack_img, dtype=np.float32) / 255.0
    b_glow = np.asarray(crack_img.filter(ImageFilter.GaussianBlur(radius=9.0)), dtype=np.float32) / 255.0
    b_ch = np.clip((b_sharp * 0.95 + b_glow * 0.55 + np.exp(-r * r * 18.0) * 0.45) * np.clip((0.97 - r) / 0.10, 0.0, 1.0), 0.0, 1.0)

    r_img = Image.fromarray((r_ch * 255.0).astype(np.uint8)).resize((512, 512), Image.Resampling.LANCZOS)
    g_img = Image.fromarray((g_ch * 255.0).astype(np.uint8)).resize((512, 512), Image.Resampling.LANCZOS)
    b_img = Image.fromarray((b_ch * 255.0).astype(np.uint8)).resize((512, 512), Image.Resampling.LANCZOS)

    packed = Image.merge("RGB", (r_img, g_img, b_img))
    out_imp = os.path.join(OUT_VFX_DIR, "impact_flare_512.png")
    packed.save(out_imp, optimize=True)
    print(f"[SAVED] {out_imp} ({os.path.getsize(out_imp)/1024:.1f} KB)")
    return (
        np.asarray(r_img, dtype=np.float32) / 255.0,
        np.asarray(g_img, dtype=np.float32) / 255.0,
        np.asarray(b_img, dtype=np.float32) / 255.0,
    )


def render_preview_sheet(rune_rgb, imp_rgb):
    r_np, g_np, b_np = rune_rgb
    ir_np, ig_np, ib_np = imp_rgb

    def _tint_rune(core, mid, edge):
        H, W = r_np.shape
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        rad = np.sqrt(((xx / (W * 0.5)) - 1.0) ** 2 + ((yy / (H * 0.5)) - 1.0) ** 2)
        fg = np.clip(r_np * 1.15 + g_np * 1.08, 0.0, 1.0)
        glow = b_np * 0.72
        img = np.zeros((H, W, 3), dtype=np.float32)
        for c in range(3):
            bg_c = 0.05 + 0.04 * (1.0 - np.clip(rad, 0.0, 1.0))
            col = edge[c] * (1.0 - np.clip(1.0 - rad, 0.0, 1.0)) + mid[c] * np.clip(1.0 - rad, 0.0, 1.0)
            col = col * (1.0 - fg * 0.65) + core[c] * (fg * 0.65)
            val = bg_c + col * np.clip(fg * 1.25 + glow * 0.75, 0.0, 1.35)
            img[:, :, c] = np.clip(val, 0.0, 1.0)
        return Image.fromarray((img * 255.0).astype(np.uint8)).resize((420, 420), Image.Resampling.LANCZOS)

    def _tint_mono(ch, core, mid, edge):
        H, W = ch.shape
        img = np.zeros((H, W, 3), dtype=np.float32)
        for c in range(3):
            col = edge[c] * 0.5 + mid[c] * ch + core[c] * (ch ** 2.2)
            img[:, :, c] = np.clip(0.04 + col * ch * 1.45, 0.0, 1.0)
        return Image.fromarray((img * 255.0).astype(np.uint8)).resize((420, 420), Image.Resampling.LANCZOS)

    panels = [
        (_tint_rune((1.0, 0.98, 0.85), (1.0, 0.82, 0.22), (0.85, 0.36, 0.06)), "VONG TRAN CO NGU - HOANG KIM (KIEM TU)"),
        (_tint_rune((0.92, 1.0, 0.98), (0.18, 0.95, 0.82), (0.08, 0.42, 0.88)), "VONG TRAN CO NGU - THANH NGOC (TRAN PHAP)"),
        (_tint_rune((0.95, 0.90, 1.0), (0.68, 0.35, 1.0), (0.22, 0.12, 0.85)), "VONG TRAN CO NGU - TU LOI (PHAP TU)"),
        (_tint_mono(ir_np, (1.0, 1.0, 0.96), (1.0, 0.78, 0.20), (1.0, 0.28, 0.08)), "TIA CHOP BAO KICH (CRIT CROSS-FLARE)"),
        (_tint_mono(ig_np, (1.0, 0.98, 0.92), (0.28, 0.92, 1.0), (0.15, 0.32, 0.95)), "SONG XUNG KICH VA CHAM (ORGANIC SPLASH)"),
        (_tint_mono(ib_np, (1.0, 0.96, 0.78), (1.0, 0.45, 0.10), (0.65, 0.12, 0.04)), "VET NUT DIA CHAN (BRANCHED CRACK)"),
    ]
    cols, rows = 3, 2
    cw, ch = 436, 464
    sheet = Image.new("RGB", (cols * cw + 20, rows * ch + 20), (16, 20, 28))
    dr = ImageDraw.Draw(sheet)
    for idx, (im, title) in enumerate(panels):
        r_i, c_i = divmod(idx, cols)
        x0, y0 = 10 + c_i * cw, 10 + r_i * ch
        dr.rectangle([x0 + 2, y0 + 2, x0 + cw - 4, y0 + ch - 4], fill=(24, 30, 40), outline=(84, 104, 134), width=2)
        sheet.paste(im, (x0 + 8, y0 + 34))
        dr.text((x0 + 14, y0 + 10), title, fill=(248, 224, 136))
    sheet.save(OUT_PREVIEW, quality=93)
    print(f"[PREVIEW] {OUT_PREVIEW}")


def main():
    rune_rgb = build_rune_formation_1024()
    imp_rgb = build_impact_flare_512()
    render_preview_sheet(rune_rgb, imp_rgb)


if __name__ == "__main__":
    main()
