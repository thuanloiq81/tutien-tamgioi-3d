# Hướng Dẫn Bật Server Online Miễn Phí 0đ (Render / Koyeb — Không Cần Thẻ)

Game đã được chuyển sang **WebSocket (`WebSocketMultiplayerPeer`)**, chạy được trên các dịch vụ Cloud miễn phí qua Internet (4G/Wi-Fi ở đâu cũng kết nối chung được, không cần mở port Router).

---

## Cách Đưa Lên Render (Miễn Phí, Dễ Nhất)

### Bước 1: Đưa thư mục dự án lên GitHub
1. Tạo 1 repository trên GitHub (có thể để **Private**).
2. Push toàn bộ thư mục `d:\Games\game-2d` lên GitHub (file `.dockerignore` đã tự lọc bỏ `.apk`, `.exe`, `.blend`, `.godot` cho nhẹ).

### Bước 2: Tạo Server miễn phí trên Render
1. Vào **https://render.com** → đăng nhập bằng GitHub (không cần nhập thẻ).
2. Chọn **New + → Blueprint** (hoặc **Web Service**).
3. Chọn repo GitHub của bạn (Render sẽ tự đọc sẵn file `render.yaml` và `Dockerfile`, chọn **Free** plan, khu vực **Singapore**).
4. Đợi Render build xong (~3–5 phút), bạn sẽ nhận được đường link dạng:
   ```
   https://tutien-tamgioi-server.onrender.com
   ```

### Bước 3: Kết nối từ Game (PC hoặc Điện Thoại APK)
1. Mở game lên, tại ô **🌐 Máy Chủ Online**, dán thẳng tên miền Server (không cần ghi cổng):
   ```
   wss://tutien-tamgioi-server.onrender.com
   ```
   *(Hoặc chỉ cần gõ `tutien-tamgioi-server.onrender.com` — game tự hiểu dùng `wss://`).*
2. Bấm **Tạo Đạo Hiệu Mới (Đăng Ký)** hoặc **Vào Tiên Giới (Đăng Nhập)**.

> **Lưu ý gói Render Free:** Nếu 15 phút không có ai online, Render tự cho Server ngủ; lần đầu bạn đăng nhập lại sau khi ngủ sẽ mất khoảng **15–25 giây** để Server tự thức dậy (nếu timeout lần đầu chỉ cần bấm Đăng Nhập lại 1 lần là vào ngay). Dữ liệu tài khoản trên Render Free cũng sẽ bị reset mỗi lần Server ngủ/khởi động lại — nếu muốn lưu nhân vật vĩnh viễn sau này có thể nối thêm **Firebase Firestore**.
