import os
from PIL import Image

raw_dir = os.path.normpath("Assets/raw_icons")
out_dir = os.path.normpath("Assets/icons")
os.makedirs(out_dir, exist_ok=True)

raw_files = sorted(
    [f for f in os.listdir(raw_dir) if f.lower().endswith(('.png', '.jpg', '.jpeg', '.webp'))],
    key=lambda x: os.path.getmtime(os.path.join(raw_dir, x))
)

MAPPINGS = [
    ("dan_hoi_huyet.png", False, "Hồi Huyết Đan"),
    ("dan_hoi_khi.png", False, "Hồi Khí Đan"),
    ("dan_truc_co.png", False, "Trúc Cơ Đan"),
    ("dan_tay_tuy.png", False, "Tẩy Tủy Đan"),
    ("thao_linh_thao.png", False, "Tiên Thảo Linh Cỏ"),
    ("thao_linh_chi.png", False, "Ngàn Năm Linh Chi"),
    ("thao_tuyet_lien.png", False, "Tuyết Liên Hoa"),
    ("khoang_linh_thach.png", False, "Linh Thạch Tiên Gia"),
    ("khoang_tien_thach.png", False, "Tiên Thiên Tiên Thạch"),
    ("khoang_huyen_thiet.png", False, "Huyền Thiết Quặng"),
    ("khoang_thien_thach.png", False, "Thiên Ngoại Vần Thạch"),
    ("item_dao_bao.png", False, "Tiên Y Đạo Bào"),
    ("item_nhan_tru_vat.png", False, "Nhẫn Trữ Vật"),
    ("item_ngoc_boi.png", False, "Ngọc Bội Hộ Mệnh"),
    ("item_ngoc_gian.png", False, "Ngọc Giản Bí Tịch"),
    ("item_tran_ban.png", False, "Bát Quái Trận Bàn"),
    ("skill_danh_thuong.png", True, "Nút Đánh Kiếm Thường"),
    ("skill_than_thong.png", True, "Nút Thi Triển Thần Thông"),
    ("skill_cuoi_may.png", True, "Nút Đằng Vân Cưỡi Mây"),
    ("skill_toa_thien.png", True, "Nút Tọa Thiền"),
    ("skill_thu_thap.png", True, "Nút Thu Thập & Đào Quặng")
]

def clean_and_center_icon(src_path: str, dst_path: str, is_circular: bool):
    im = Image.open(src_path).convert('RGBA')
    im = im.resize((256, 256), Image.Resampling.LANCZOS)
    w, h = im.size
    px = im.load()

    # 1. TRIỆT TIÊU TOÀN BỘ LOGO / WATERMARK Ở GÓC DƯỚI PHẢI VÀ 4 GÓC BIÊN
    # Khu vực logo sao của Gemini luôn nằm ở góc dưới phải (x >= 80%, y >= 80%)
    for y in range(int(h * 0.80), h):
        for x in range(int(w * 0.80), w):
            px[x, y] = (0, 0, 0, 0)

    # Xóa sạch viền 4 góc tránh bụi pixel
    corner_size = 22
    for y in range(corner_size):
        for x in range(corner_size):
            px[x, y] = (0, 0, 0, 0)
            px[w - 1 - x, y] = (0, 0, 0, 0)
            px[x, h - 1 - y] = (0, 0, 0, 0)

    if is_circular:
        cx, cy = 128.0, 128.0
        r_outer = 112.0
        for y in range(h):
            for x in range(w):
                d = ((x - cx)**2 + (y - cy)**2)**0.5
                if d > r_outer + 2.0:
                    px[x, y] = (0, 0, 0, 0)
                elif d > r_outer - 2.0:
                    fade = 1.0 - (d - (r_outer - 2.0)) / 4.0
                    r, g, b, a = px[x, y]
                    px[x, y] = (r, g, b, int(max(0, min(255, a * fade))))
    else:
        edge_pts = [(0, y) for y in range(h)] + [(w-1, y) for y in range(h)] + [(x, 0) for x in range(w)] + [(x, h-1) for x in range(w)]
        edge_lums = [(px[x, y][0]*0.299 + px[x, y][1]*0.587 + px[x, y][2]*0.114) for x, y in edge_pts]
        bg_thresh = max(18.0, min(42.0, sum(edge_lums)/len(edge_lums) * 1.45))

        visited = set(edge_pts)
        queue = edge_pts[:]
        to_alpha = {}

        while queue:
            cx, cy = queue.pop(0)
            r, g, b, a = px[cx, cy]
            lum = r * 0.299 + g * 0.587 + b * 0.114
            if lum <= bg_thresh:
                to_alpha[(cx, cy)] = 0
            elif lum <= bg_thresh + 32.0:
                to_alpha[(cx, cy)] = int(((lum - bg_thresh) / 32.0) * 255.0)
            else:
                continue

            for nx, ny in [(cx+1, cy), (cx-1, cy), (cx, cy+1), (cx, cy-1)]:
                if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in visited:
                    nlum = px[nx, ny][0]*0.299 + px[nx, ny][1]*0.587 + px[nx, ny][2]*0.114
                    if nlum <= bg_thresh + 32.0:
                        visited.add((nx, ny))
                        queue.append((nx, ny))

        for (x, y), a_val in to_alpha.items():
            r, g, b, _ = px[x, y]
            px[x, y] = (r, g, b, a_val)

    # 2. TÍNH BOUNDING BOX CHÍNH XÁC CỦA VẬT PHẨM VÀ CĂN GIỮA TUYỆT ĐỐI
    bbox = im.getbbox()
    final = Image.new('RGBA', (128, 128), (0, 0, 0, 0))
    if bbox:
        cropped = im.crop(bbox)
        # Giữ tỉ lệ và co về tối đa 114x114 trong khung 128x128
        cropped.thumbnail((114, 114), Image.Resampling.LANCZOS)
        # Căn giữa hoàn hảo: độ lệch 2 bên trái-phải và trên-dưới bằng nhau tuyệt đối
        ox = (128 - cropped.width) // 2
        oy = (128 - cropped.height) // 2
        final.paste(cropped, (ox, oy), cropped)
    else:
        final = im.resize((128, 128), Image.Resampling.LANCZOS)

    final.save(dst_path, 'PNG')

print(f"Xử lý xóa watermark và căn giữa cho {len(raw_files)} ảnh...")
for i, raw_name in enumerate(raw_files):
    if i < len(MAPPINGS):
        target_name, is_circ, title = MAPPINGS[i]
        src = os.path.join(raw_dir, raw_name)
        dst = os.path.join(out_dir, target_name)
        clean_and_center_icon(src, dst, is_circ)
        print(f"[{i+1:02d}/21] ✓ Đã xóa logo AI & căn giữa: {target_name:24} ({title})")

print("Hoàn tất 100%!")
