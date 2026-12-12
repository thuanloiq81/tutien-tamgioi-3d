#!/usr/bin/env python3
"""Ghép 4 góc nhìn Đảo Đồng Bằng thành bảng đối chiếu 2x2 có nhãn rõ ràng và copy sang thư mục artifact."""
import os
import shutil
from PIL import Image, ImageDraw, ImageFont

PREVIEW_DIR = r"d:\Games\game-3d\assets_3d\dao_dong_bang\previews"
ARTIFACT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"

ITEMS = [
    ("overview_aerial.png", "1. Toàn cảnh góc cao — Đảo Đồng Bằng 3 lớp (Sân, Đường, Hồ, Cầu Đá, Bến Gỗ)"),
    ("view_shore_bridge.png", "2. Góc ngang mép nước — Hồ Thanh Nguyên, Rạch Suối & Cầu Đá Vòm (Mực nước Y = -0.85m)"),
    ("view_ground_meadow.png", "3. Góc mặt đất — Sân trung tâm (Y = 0.00m) nhìn ra thảm cỏ, cây đồng bằng & đồi"),
    ("closeup_pbr_props.png", "4. Cận cảnh PBR & Asset Lớp 2 — Cỏ (30-36 tris), Đá bờ (240), Đá tảng (960), Cây (1.3k-4.3k)"),
]


def load_font(size):
    for p in [
        r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\tahoma.ttf",
    ]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def main():
    imgs = []
    for fname, label in ITEMS:
        p = os.path.join(PREVIEW_DIR, fname)
        im = Image.open(p).convert("RGB")
        # Lưu bản JPG gọn cho từng góc nhìn
        jpg_name = fname.replace(".png", ".jpg")
        im.save(os.path.join(PREVIEW_DIR, jpg_name), quality=92)
        shutil.copy2(os.path.join(PREVIEW_DIR, jpg_name), os.path.join(ARTIFACT_DIR, f"dao_dong_bang_{jpg_name}"))
        imgs.append((im, label))

    tw, th = 960, 570
    header_h = 44
    pad = 16
    sheet_w = pad * 3 + tw * 2
    sheet_h = pad * 3 + (th + header_h) * 2 + 54
    sheet = Image.new("RGB", (sheet_w, sheet_h), (18, 22, 28))
    draw = ImageDraw.Draw(sheet)
    f_title = load_font(24)
    f_label = load_font(17)

    draw.text((pad, 14), "ĐẢO ĐỒNG BẰNG — KIẾN TRÚC 3 LỚP TÁCH RỜI (BLENDER 5.2 + GODOT 4.7)", fill=(235, 242, 248), font=f_title)

    for idx, (im, label) in enumerate(imgs):
        col = idx % 2
        row = idx // 2
        x = pad + col * (tw + pad)
        y = 54 + pad + row * (th + header_h + pad)
        draw.rectangle([x, y, x + tw, y + header_h], fill=(30, 38, 48))
        draw.text((x + 12, y + 11), label, fill=(230, 240, 248), font=f_label)
        resized = im.resize((tw, th), Image.Resampling.LANCZOS)
        sheet.paste(resized, (x, y + header_h))

    out_proj = os.path.join(PREVIEW_DIR, "dao_dong_bang_preview_sheet.jpg")
    out_art = os.path.join(ARTIFACT_DIR, "dao_dong_bang_preview_sheet.jpg")
    sheet.save(out_proj, quality=92)
    shutil.copy2(out_proj, out_art)
    print(f"[SHEET] Saved {out_proj} and {out_art}")


if __name__ == "__main__":
    main()
