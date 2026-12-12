#!/usr/bin/env python3
"""Ghép 2 ảnh đối chiếu góc nhìn từ sân gạch tròn nhìn ra lối mòn, bụi cỏ xanh, cây và đá tảng."""
import os
import shutil
from PIL import Image, ImageDraw, ImageFont

PREVIEW_DIR = r"d:\Games\game-3d\assets_3d\dao_dong_bang\previews"
ARTIFACT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"

ITEMS = [
    ("plaza_to_trail_fix.png", "1. Góc nhìn từ sân gạch tròn ra lối mòn — Cỏ xanh tự nhiên (hết trắng bạc), cây & đá tảng"),
    ("plaza_rim_grass_closeup.png", "2. Cận cảnh rìa sân gạch tròn — Rãnh đá mịn chống răng cưa & chuyển tiếp đất/cỏ tự nhiên"),
]


def load_font(size):
    for p in [r"C:\Windows\Fonts\segoeui.ttf", r"C:\Windows\Fonts\arial.ttf"]:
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
        jpg = fname.replace(".png", ".jpg")
        im.save(os.path.join(PREVIEW_DIR, jpg), quality=93)
        shutil.copy2(os.path.join(PREVIEW_DIR, jpg), os.path.join(ARTIFACT_DIR, f"dao_dong_bang_{jpg}"))
        imgs.append((im, label))

    tw, th = 1040, 592
    hh = 42
    pad = 16
    w = pad * 3 + tw * 2
    h = pad * 2 + hh + th + 54
    sheet = Image.new("RGB", (w, h), (18, 22, 28))
    draw = ImageDraw.Draw(sheet)
    f_t = load_font(23)
    f_l = load_font(16)
    draw.text((pad, 14), "ĐẢO ĐỒNG BẰNG — ĐỐI CHIẾU SAU KHI SỬA CỎ XANH TỰ NHIÊN & SÂN GẠCH CHỐNG RĂNG CƯA", fill=(235, 244, 250), font=f_t)
    for i, (im, label) in enumerate(imgs):
        x = pad + i * (tw + pad)
        y = 54 + pad
        draw.rectangle([x, y, x + tw, y + hh], fill=(30, 38, 48))
        draw.text((x + 12, y + 11), label, fill=(230, 240, 248), font=f_l)
        sheet.paste(im.resize((tw, th), Image.Resampling.LANCZOS), (x, y + hh))

    out_p = os.path.join(PREVIEW_DIR, "dao_dong_bang_plaza_fix_preview.jpg")
    out_a = os.path.join(ARTIFACT_DIR, "dao_dong_bang_plaza_fix_preview.jpg")
    sheet.save(out_p, quality=93)
    shutil.copy2(out_p, out_a)
    print(f"[SHEET] Saved {out_p} and {out_a}")


if __name__ == "__main__":
    main()
