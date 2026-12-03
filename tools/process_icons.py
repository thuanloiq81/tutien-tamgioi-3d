import os, sys
from PIL import Image

def remove_background(image_path: str, output_path: str, bg_mode: str = "auto") -> bool:
    try:
        img = Image.open(image_path).convert("RGBA")
        width, height = img.size
        
        # Lấy màu tại 4 góc để xác định màu nền
        corners = [
            img.getpixel((0, 0)),
            img.getpixel((width - 1, 0)),
            img.getpixel((0, height - 1)),
            img.getpixel((width - 1, height - 1))
        ]
        
        # Tính độ sáng trung bình 4 góc
        avg_brightness = sum((c[0] + c[1] + c[2]) / 3 for c in corners) / 4.0
        is_dark_bg = avg_brightness < 80.0
        
        datas = img.getdata()
        new_data = []
        
        if is_dark_bg:
            # Tách nền tối/đen (Vignette dark background)
            for item in datas:
                # Độ sáng pixel
                lum = (item[0] * 0.299 + item[1] * 0.587 + item[2] * 0.114)
                if lum < 18.0:
                    new_data.append((item[0], item[1], item[2], 0))
                elif lum < 55.0:
                    # Mượt mà viền chuyển sắc
                    alpha = int(((lum - 18.0) / 37.0) * 255.0)
                    new_data.append((item[0], item[1], item[2], alpha))
                else:
                    new_data.append(item)
        else:
            # Tách nền sáng/trắng
            for item in datas:
                lum = (item[0] * 0.299 + item[1] * 0.587 + item[2] * 0.114)
                if lum > 240.0:
                    new_data.append((item[0], item[1], item[2], 0))
                elif lum > 215.0:
                    alpha = int(((240.0 - lum) / 25.0) * 255.0)
                    new_data.append((item[0], item[1], item[2], alpha))
                else:
                    new_data.append(item)
                    
        img.putdata(new_data)
        
        # Bbox crop gọn viền nếu cần và resize chuẩn 128x128
        bbox = img.getbbox()
        if bbox:
            img_cropped = img.crop(bbox)
            # Tạo ảnh vuông 128x128 có viền padding
            final_img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
            img_cropped.thumbnail((112, 112), Image.Resampling.LANCZOS)
            offset = ((128 - img_cropped.width) // 2, (128 - img_cropped.height) // 2)
            final_img.paste(img_cropped, offset, img_cropped)
            final_img.save(output_path, "PNG")
        else:
            img.resize((128, 128), Image.Resampling.LANCZOS).save(output_path, "PNG")
            
        print(f"[OK] Đã tách nền và lưu: {output_path}")
        return True
    except Exception as e:
        print(f"[ERROR] Không thể xử lý {image_path}: {e}")
        return False

if __name__ == "__main__":
    raw_dir = "Assets/raw_icons"
    out_dir = "Assets/icons"
    os.makedirs(out_dir, exist_ok=True)
    
    if len(sys.argv) > 2:
        src = sys.argv[1]
        dst = sys.argv[2]
        remove_background(src, dst)
    else:
        # Tự động quét toàn bộ ảnh trong raw_icons
        files = [f for f in os.listdir(raw_dir) if f.lower().endswith(('.png', '.jpg', '.jpeg', '.webp'))]
        if not files:
            print("Không tìm thấy ảnh nào trong thư mục Assets/raw_icons/")
        for f in files:
            src = os.path.join(raw_dir, f)
            name_no_ext = os.path.splitext(f)[0]
            dst = os.path.join(out_dir, f"{name_no_ext}.png")
            remove_background(src, dst)
