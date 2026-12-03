# BẢNG CẤU HÌNH & CHỈNH SỬA 24 KỸ NĂNG 3D (+ 6 ĐÒN ĐÁNH THƯỜNG)
> **Hướng dẫn:** Bạn có thể sửa trực tiếp các thông số (Tên chiêu, Clip hoạt ảnh nhân vật `.glb`, Tốc độ động tác, Màu sắc, Bán kính/Tốc độ bay, Sát thương, Hồi chiêu) hoặc ghi yêu cầu hiệu ứng mới vào dòng **`Yêu cầu chỉnh sửa:`** của từng chiêu rồi gửi lại cho tôi nhé!

## Danh sách các Clip Hoạt Ảnh có sẵn trong file `.glb` nhân vật hiện tại:
- `Short_Breathe_and_Look_Around` (Đứng chờ - Idle)
- `Running` (Chạy)
- `Walking` (Đi bộ)
- `Right_Hand_Sword_Slash` (Chém kiếm / Đánh thường)
- `mage_soell_cast_7` (Thi triển phép / Xuất chiêu)
- `Attack` (Bổ mạnh / Đào mỏ)
- `Collect_Object` (Thu thập)
- `Sit_Cross_Legged_on_Floor` (Ngồi tọa thiền)
- `Hit_Reaction_1` (Bị đánh trúng)
- `Dead` (Trọng thương ngã xuống)
*(Nếu bạn bổ sung thêm clip hoạt ảnh mới từ Meshy/Mixamo vào file `.glb`, chỉ cần điền tên clip mới vào mục `Clip hoạt ảnh nhân vật` bên dưới).*

---

## 1. HỆ KIẾM TU (`Kiếm Tu (Nam)`, `Kiếm Tu (Nữ)`)

### [KT-0] Đánh Thường: Kiếm Khí Nguyệt Nha
- **Clip hoạt ảnh nhân vật:** `Right_Hand_Sword_Slash` (Tốc độ: `1.6`)
- **Hàm VFX 3D:** `spawn_sword_slash`
- **Màu sắc (R, G, B):** `(0.20, 0.75, 1.00)` (Lam ngọc)
- **Thông số 3D:** Rộng `2.6m` | Bay tới trước `3.2m` trong `0.25s` | Tầm trúng `4.5m`
- **Sát thương & Hồi chiêu:** Base `30` + `100% ATK` | MP: `3` | CD: `1.0s`
- **Mô tả hiệu ứng hiện tại:** Vầng kiếm khí bán nguyệt màu lam ngọc lướt ngang phía trước.
- **Yêu cầu chỉnh sửa:** 

### [KT-1] Chiêu 1 (Phím 1/U - Mở sẵn): Ngự Kiếm Thuật (Phi Kiếm)
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.3`)
- **Hàm VFX 3D:** `spawn_flying_sword`
- **Màu sắc (R, G, B):** `(0.20, 0.80, 1.00)` (Lam sáng)
- **Thông số 3D:** Tốc độ bay `14.0 m/s` | Tầm xa `28.0m` | Xoay `12.0 rad/s` | Nổ `2.2m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `75` + `145% ATK` | MP: `15` | CD: `1.5s`
- **Mô tả hiệu ứng hiện tại:** Phóng 1 thanh phi kiếm xoay tròn kéo đuôi hạt sáng, tự dẫn đường lao trúng quái và phát nổ.
- **Yêu cầu chỉnh sửa:** phóng thanh_van_kiem.glb bay thẳng mũi kiếm chỉ vào quái, kéo đuôi hạt sáng, tự dẫn đường lao trúng quái và phát nổ.

### [KT-2] Chiêu 2 (Phím 2/I - Mở ở Trúc Cơ): Đa Trọng Phi Kiếm (Vạn Kiếm Quy Tông)
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_fan_swords`
- **Màu sắc (R, G, B):** `(1.00, 0.85, 0.25)` (Hoàng kim)
- **Thông số 3D:** Số kiếm `5 thanh` | Góc tỏa `[-18°, -9°, 0°, 9°, 18°]` | Tốc độ `13.5 m/s` | Tầm xa `15.0m` | Tự hội tụ vào quái: `Có`
- **Sát thương & Hồi chiêu:** Base `90` + `165% ATK` (Mỗi kiếm gây `45%` tổng sát thương, 5 kiếm hội tụ = `225%`) | MP: `24` | CD: `3.2s`
- **Mô tả hiệu ứng hiện tại:** Phóng 5 thanh phi kiếm hoàng kim tỏa quạt rồi cùng bẻ góc hội tụ đâm vào mục tiêu đã khóa.
- **Yêu cầu chỉnh sửa:** phóng 5 thanh_van_kiem.glb bay thẳng mũi kiếm chỉ vào quái tỏa quạt rồi cùng bẻ góc hội tụ đâm vào mục tiêu đã khóa.

### [KT-3] Chiêu 3 (Phím 3/O - Mở ở Kim Đan): Kiếm Trận Bát Quái
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_sword_array`
- **Màu sắc (R, G, B):** `(0.20, 0.85, 0.70)` (Ngọc lục bảo)
- **Thông số 3D:** Bán kính trận `5.5m` | Thời gian `4.5s` | Nhịp giật `0.5s/lần` | Số kiếm cắm `8 thanh Thần Kiếm 3D`
- **Sát thương & Hồi chiêu:** Base `110` + `195% ATK` (Mỗi nhịp giật `25%` sát thương x 9 nhịp) | MP: `35` | CD: `5.5s`
- **Mô tả hiệu ứng hiện tại:** Triệu hồi pháp trận xoay dưới chân mục tiêu + 8 thanh thần kiếm từ độ cao 4m giáng xuống cắm quanh vòng trận, giật sát thương liên tục.
- **Yêu cầu chỉnh sửa:** Triệu hồi pháp trận xoay dưới chân mục tiêu + 8 thanh_van_kiem.glb từ độ cao 4m giáng xuống cắm quanh vòng trận và 8 thanh_van_kiem.glb bay liên tục hình ngôi sao trong trận, giật sát thương 2 lần.

### [KT-4] Chiêu 4 (Phím 4/P - Mở ở Nguyên Anh): Khai Thiên Môn
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.15`)
- **Hàm VFX 3D:** `spawn_colossal_greatsword`
- **Màu sắc (R, G, B):** `(1.00, 0.45, 0.15)` (Hỏa hoàng kim)
- **Thông số 3D:** Cự Kiếm cao `12.0m` | Giáng từ độ cao `16.0m` trong `0.38s` | Bán kính nổ `7.5m`
- **Sát thương & Hồi chiêu:** Base `280` + `310% ATK` | MP: `60` | CD: `8.5s`
- **Mô tả hiệu ứng hiện tại:** Cự kiếm khổng lồ 12m từ tầng mây bổ thẳng xuống đầu mục tiêu, nổ sóng xung kích 7.5m.
- **Yêu cầu chỉnh sửa:** thanh_van_kiem.glb khổng lồ 12m từ tầng mây bổ thẳng xuống đầu mục tiêu, nổ sóng xung kích 7.5m.

---

## 2. HỆ PHÁP TU (`Pháp Tu (Nữ)`)

### [PT-0] Đánh Thường: Linh Đạn
- **Clip hoạt ảnh nhân vật:** `Right_Hand_Sword_Slash` (Tốc độ: `1.6`)
- **Hàm VFX 3D:** `spawn_magic_bullet`
- **Màu sắc (R, G, B):** `(0.75, 0.35, 1.00)` (Tím lôi linh)
- **Thông số 3D:** Cầu linh lực bán kính `0.28m` | Tốc độ `14.0 m/s` | Tầm xa `15.0m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `30` + `100% ATK` | MP: `3` | CD: `1.0s`
- **Mô tả hiệu ứng hiện tại:** Bắn cầu linh lực tím kèm đuôi hạt sáng tự dẫn đường vào quái.
- **Yêu cầu chỉnh sửa:** 

### [PT-1] Chiêu 1 (Phím 1/U - Mở sẵn): Phất Trần Dẫn Lôi
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.3`)
- **Hàm VFX 3D:** `spawn_lightning_strike`
- **Màu sắc (R, G, B):** `(0.85, 0.45, 1.00)` (Tím lôi điện)
- **Thông số 3D:** Cột sét cao `16.0m`, bán kính `0.35m` | Bán kính nổ `3.8m` | Thời gian chớp `0.3s`
- **Sát thương & Hồi chiêu:** Base `75` + `145% ATK` | MP: `15` | CD: `1.5s`
- **Mô tả hiệu ứng hiện tại:** Cột sét tím giáng thẳng từ bầu trời xuống vị trí mục tiêu đã khóa.
- **Yêu cầu chỉnh sửa:** 

### [PT-2] Chiêu 2 (Phím 2/I - Mở ở Trúc Cơ): Băng Sương Cực Địa
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_frost_burst`
- **Màu sắc (R, G, B):** `(0.30, 0.85, 1.00)` (Lam băng giá)
- **Thông số 3D:** Bán kính vùng băng `4.5m` | Thời gian tồn tại `1.2s`
- **Sát thương & Hồi chiêu:** Base `90` + `165% ATK` | MP: `24` | CD: `3.2s`
- **Mô tả hiệu ứng hiện tại:** Kết tinh mặt băng hàn khí bán kính 4.5m dưới chân mục tiêu và nổ sóng băng.
- **Yêu cầu chỉnh sửa:** 

### [PT-3] Chiêu 3 (Phím 3/O - Mở ở Kim Đan): Bát Quái Hỏa Quang
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_fire_ring`
- **Màu sắc (R, G, B):** `(1.00, 0.45, 0.10)` (Đỏ cam hỏa diệm)
- **Thông số 3D:** Vòng lửa bán kính `3.0m` | Tốc độ xoay `3.0 rad/s` | Thời gian `4.0s` | Nhịp đốt `0.5s/lần`
- **Sát thương & Hồi chiêu:** Base `110` + `195% ATK` (Mỗi nhịp đốt `25%` sát thương) | MP: `35` | CD: `5.5s`
- **Mô tả hiệu ứng hiện tại:** Vòng lửa Bát Quái xoay quanh thân và di chuyển theo nhân vật, đốt cháy mọi quái lại gần.
- **Yêu cầu chỉnh sửa:** 

### [PT-4] Chiêu 4 (Phím 4/P - Mở ở Nguyên Anh): Thái Cổ Thần Lôi
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.15`)
- **Hàm VFX 3D:** `spawn_ancient_thunder`
- **Màu sắc (R, G, B):** `(0.85, 0.45, 1.00)` (Tím thần lôi)
- **Thông số 3D:** Số cột sét `5 cột cao 16m` | Vùng giáng `±4.0m` quanh mục tiêu | Mỗi cột nổ `3.8m`
- **Sát thương & Hồi chiêu:** Base `280` + `310% ATK` | MP: `60` | CD: `8.5s`
- **Mô tả hiệu ứng hiện tại:** Giáng liên tiếp 5 cột Thần Lôi khổng lồ dội nát khu vực quanh mục tiêu.
- **Yêu cầu chỉnh sửa:** 

---

## 3. HỆ THỂ TU (`Thể Tu (Nam)`)

### [TT-0] Đánh Thường: Hoành Tảo Thiên Quân
- **Clip hoạt ảnh nhân vật:** `Right_Hand_Sword_Slash` (Tốc độ: `1.6`)
- **Hàm VFX 3D:** `spawn_heavy_swing`
- **Màu sắc (R, G, B):** `(1.00, 0.75, 0.20)` (Vàng kim cương)
- **Thông số 3D:** Vệt côn kình rộng `3.0m` | Tầm đánh `3m`
- **Sát thương & Hồi chiêu:** Base `30` + `100% ATK` | MP: `3` | CD: `1.0s`
- **Mô tả hiệu ứng hiện tại:** Quét ngang kình lực côn pháp màu vàng kim 360 độ.
- **Yêu cầu chỉnh sửa:** 

### [TT-1] Chiêu 1 (Phím 1/U - Mở sẵn): Phách Sơn Côn
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.3`)
- **Hàm VFX 3D:** `spawn_ground_slam`
- **Màu sắc (R, G, B):** `(1.00, 0.65, 0.15)` (Cam hoàng kim)
- **Thông số 3D:** Tâm nổ cách mặt `2.8m` | Bán kính chấn địa `3.8m`
- **Sát thương & Hồi chiêu:** Base `75` + `145% ATK` | MP: `15` | CD: `1.5s`
- **Mô tả hiệu ứng hiện tại:** Nện côn chấn vỡ mặt đất phía trước tạo sóng xung kích 3.8m.
- **Yêu cầu chỉnh sửa:** Nện than_con.glb chấn vỡ mặt đất phía trước tạo sóng xung kích 3.8m.

### [TT-2] Chiêu 2 (Phím 2/I - Mở ở Trúc Cơ): Kim Cang Thần Thể
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_golden_body_buff`
- **Màu sắc (R, G, B):** `(1.00, 0.85, 0.20)` (Hoàng kim Phật quang)
- **Thông số 3D:** Vòm Kim Chung Tráo cao `2.2m`, bán kính `1.2m` | Hiển thị `2.5s` | Buff `+50% DEF` trong `6.0s`
- **Sát thương & Hồi chiêu:** Buff phòng ngự `x1.5 DEF` | MP: `24` | CD: `3.2s`
- **Mô tả hiệu ứng hiện tại:** Bung nổ hào quang vàng và dựng vòm chuông Kim Chung Tráo hộ thể quanh nhân vật.
- **Yêu cầu chỉnh sửa:** 

### [TT-3] Chiêu 3 (Phím 3/O - Mở ở Kim Đan): Man Hoang Xung Kích
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_savage_dash`
- **Màu sắc (R, G, B):** `(1.00, 0.25, 0.10)` (Đỏ huyết chiến)
- **Thông số 3D:** Lướt tới `1.6x tốc chạy` | Tầm đâm `4.0m` | Bán kính nổ `3.5m`
- **Sát thương & Hồi chiêu:** Base `110` + `195% ATK` | MP: `35` | CD: `5.5s`
- **Mô tả hiệu ứng hiện tại:** Nhân vật lao vọt tới mục tiêu kèm kình lực đỏ rực, húc nổ quái trên đường lao.
- **Yêu cầu chỉnh sửa:** 

### [TT-4] Chiêu 4 (Phím 4/P - Mở ở Nguyên Anh): Định Hải Thần Châm
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.15`)
- **Hàm VFX 3D:** `spawn_colossal_staff`
- **Màu sắc (R, G, B):** `(1.00, 0.75, 0.15)` (Kim箍 thần trụ)
- **Thông số 3D:** Đại Côn cao `14.0m`, đường kính `1.3m` | Giáng từ độ cao `15.0m` trong `0.35s` | Bán kính nổ `6.5m`
- **Sát thương & Hồi chiêu:** Base `280` + `310% ATK` | MP: `60` | CD: `8.5s`
- **Mô tả hiệu ứng hiện tại:** Đại Côn khổng lồ 14m từ tầng mây nện thẳng xuống đầu mục tiêu, chấn nổ 6.5m.
- **Yêu cầu chỉnh sửa:** than_con.glb khổng lồ 14m từ tầng mây nện thẳng xuống đầu mục tiêu, chấn nổ 6.5m.

---

## 4. HỆ LUYỆN ĐAN (`Đan Tu (Nam)`, `Đan Tu (Nữ)`)

### [LD-0] Đánh Thường: Hỏa Tinh
- **Clip hoạt ảnh nhân vật:** `Right_Hand_Sword_Slash` (Tốc độ: `1.6`)
- **Hàm VFX 3D:** `spawn_fire_spark`
- **Màu sắc (R, G, B):** `(1.00, 0.50, 0.10)` (Cam đan hỏa)
- **Thông số 3D:** Cầu lửa nhỏ bán kính `0.28m` | Tốc độ `14.0 m/s` | Tầm xa `15.0m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `30` + `100% ATK` | MP: `3` | CD: `1.0s`
- **Mô tả hiệu ứng hiện tại:** Phóng đạn đan hỏa tự dẫn đường vào quái.
- **Yêu cầu chỉnh sửa:** 

### [LD-1] Chiêu 1 (Phím 1/U - Mở sẵn): Tam Muội Chân Hỏa
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.3`)
- **Hàm VFX 3D:** `spawn_fire_orb`
- **Màu sắc (R, G, B):** `(1.00, 0.35, 0.08)` (Đỏ rực chân hỏa)
- **Thông số 3D:** Cầu lửa lớn bán kính `0.38m` | Tốc độ `13.0 m/s` | Tầm xa `15.0m` | Bán kính nổ `3.0m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `75` + `145% ATK` | MP: `15` | CD: `1.5s`
- **Mô tả hiệu ứng hiện tại:** Phóng cầu lửa Tam Muội rực rỡ kèm 16 hạt tàn lửa bám đuổi mục tiêu và phát nổ lớn.
- **Yêu cầu chỉnh sửa:** 

### [LD-2] Chiêu 2 (Phím 2/I - Mở ở Trúc Cơ): Liệt Hỏa Bạo Đỉnh
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_exploding_cauldron`
- **Màu sắc (R, G, B):** `(1.00, 0.35, 0.10)` (Đỏ cam lò đan)
- **Thông số 3D:** Đan Đỉnh đường kính `2.0m` | Rơi từ độ cao `4.0m` xuống mục tiêu trong `0.35s` | Bán kính nổ `5.5m`
- **Sát thương & Hồi chiêu:** Base `90` + `165% ATK` | MP: `24` | CD: `3.2s`
- **Mô tả hiệu ứng hiện tại:** Triệu hồi Đan Đỉnh từ trên không nện xuống đầu mục tiêu và kích nổ biển lửa 5.5m.
- **Yêu cầu chỉnh sửa:** 

### [LD-3] Chiêu 3 (Phím 3/O - Mở ở Kim Đan): Cuồng Bạo Đan Ấn
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_alchemy_buff`
- **Màu sắc (R, G, B):** `(1.00, 0.45, 0.10)` (Hỏa ấn)
- **Thông số 3D:** Vòng đan hỏa bán kính `3.0m` xoay quanh người `4.0s` | Buff `+40% ATK` trong `7.0s`
- **Sát thương & Hồi chiêu:** Buff `x1.4 ATK` + đốt quái xung quanh mỗi `0.5s` | MP: `35` | CD: `5.5s`
- **Mô tả hiệu ứng hiện tại:** Kích hoạt vòng đan hỏa hộ thân vừa tăng 40% công kích vừa thiêu đốt quái áp sát.
- **Yêu cầu chỉnh sửa:** 

### [LD-4] Chiêu 4 (Phím 4/P - Mở ở Nguyên Anh): Dược Hương Vạn Linh
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.15`)
- **Hàm VFX 3D:** `spawn_medicine_lotus`
- **Màu sắc (R, G, B):** `(0.20, 0.95, 0.55)` (Lục bảo linh dược)
- **Thông số 3D:** Đài sen linh dược bán kính `5.5m` | Hồi ngay `35% MAX_HP` cho nhân vật | Tồn tại `1.5s`
- **Sát thương & Hồi chiêu:** Hồi `35% HP` + Gây Base `280` + `310% ATK` lên quái trong vùng `5.5m` | MP: `60` | CD: `8.5s`
- **Mô tả hiệu ứng hiện tại:** Nở rộ đài sen linh dược lục bảo hồi 35% máu cho bản thân và thanh tẩy toàn bộ quái trong bán kính 5.5m.
- **Yêu cầu chỉnh sửa:** 

---

## 5. HỆ LUYỆN KHÍ (`Khí Tu (Nam)`)

### [LK-0] Đánh Thường: Chùy Kích
- **Clip hoạt ảnh nhân vật:** `Right_Hand_Sword_Slash` (Tốc độ: `1.6`)
- **Hàm VFX 3D:** `spawn_hammer_strike`
- **Màu sắc (R, G, B):** `(1.00, 0.75, 0.25)` (Vàng kim thiết)
- **Thông số 3D:** Sóng búa rộng `2.6m` | Tầm đánh `4.5m`
- **Sát thương & Hồi chiêu:** Base `30` + `100% ATK` | MP: `3` | CD: `1.0s`
- **Mô tả hiệu ứng hiện tại:** Quét sóng kình lực thần búa màu vàng kim phía trước.
- **Yêu cầu chỉnh sửa:** 

### [LK-1] Chiêu 1 (Phím 1/U - Mở sẵn): Phi Chùy Trấn Kích
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.3`)
- **Hàm VFX 3D:** `spawn_flying_hammer`
- **Màu sắc (R, G, B):** `(1.00, 0.75, 0.25)` (Vàng huyền thiết)
- **Thông số 3D:** Mô hình Búa 3D xoay `14.0 rad/s` | Tốc độ `13.0 m/s` | Tầm xa `15.0m` | Nổ `2.5m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `75` + `145% ATK` | MP: `15` | CD: `1.5s`
- **Mô tả hiệu ứng hiện tại:** Ném Thần Chùy 3D xoay tít tự dẫn đường đập trúng mục tiêu và phát nổ.
- **Yêu cầu chỉnh sửa:** Ném than_bua.glb xoay tít tự dẫn đường đập trúng mục tiêu và phát nổ.

### [LK-2] Chiêu 2 (Phím 2/I - Mở ở Trúc Cơ): Lôi Đình Thần Búa
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_lightning_anvil`
- **Màu sắc (R, G, B):** `(1.00, 0.80, 0.20)` (Lôi kim)
- **Thông số 3D:** Tâm nổ cách mặt `3.5m` | Bán kính nổ `4.2m`
- **Sát thương & Hồi chiêu:** Base `90` + `165% ATK` | MP: `24` | CD: `3.2s`
- **Mô tả hiệu ứng hiện tại:** Nện búa kích nổ lôi hỏa lò rèn phía trước mặt bán kính 4.2m.
- **Yêu cầu chỉnh sửa:** Nện than_bua.glb kích nổ lôi hỏa lò rèn phía trước mặt bán kính 4.2m.

### [LK-3] Chiêu 3 (Phím 3/O - Mở ở Kim Đan): Giáp Hộ Thân
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_shield_barrier`
- **Màu sắc (R, G, B):** `(1.00, 0.45, 0.10)` (Vòng hộ thuẫn)
- **Thông số 3D:** Vòng khiên xoay quanh người `4.5s` | Tạo Khiên hấp thụ sát thương `30% MAX_HP` trong `7.0s`
- **Sát thương & Hồi chiêu:** Khiên `+30% MAX_HP` + sát thương vòng xoay mỗi `0.5s` | MP: `35` | CD: `5.5s`
- **Mô tả hiệu ứng hiện tại:** Tạo lớp giáp linh khí hấp thụ 30% máu tối đa và vòng hộ thuẫn xoay quanh thân.
- **Yêu cầu chỉnh sửa:** 

### [LK-4] Chiêu 4 (Phím 4/P - Mở ở Nguyên Anh): Vạn Binh Triều Tông
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.15`)
- **Hàm VFX 3D:** `spawn_thousand_weapons`
- **Màu sắc (R, G, B):** `(1.00, 0.85, 0.30)` (Hoàng kim thần binh)
- **Thông số 3D:** Mưa `10 thanh thần binh` | Rơi từ độ cao `8m..12m` với tốc độ `18.0 m/s` trong vùng `±3.5m` quanh mục tiêu
- **Sát thương & Hồi chiêu:** Base `280` + `310% ATK` | MP: `60` | CD: `8.5s`
- **Mô tả hiệu ứng hiện tại:** Triệu hồi mưa 10 thanh thần binh hoàng kim từ bầu trời cắm thẳng xuống khu vực mục tiêu.
- **Yêu cầu chỉnh sửa:** Triệu hồi mưa 10 thanh thầnthan_bua.glb từ bầu trời cắm thẳng xuống khu vực mục tiêu.

---

## 6. HỆ TRẬN PHÁP (`Trận Tu (Nam)`)

### [TP-0] Đánh Thường: Phù Ấn Bát Quái
- **Clip hoạt ảnh nhân vật:** `Right_Hand_Sword_Slash` (Tốc độ: `1.6`)
- **Hàm VFX 3D:** `spawn_formation_sigil`
- **Màu sắc (R, G, B):** `(0.25, 0.90, 0.80)` (Ngọc bích trận văn)
- **Thông số 3D:** Phù ấn bán kính `0.28m` | Tốc độ `14.0 m/s` | Tầm xa `15.0m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `30` + `100% ATK` | MP: `3` | CD: `1.0s`
- **Mô tả hiệu ứng hiện tại:** Phóng phù ấn ngọc bích tự dẫn đường vào mục tiêu.
- **Yêu cầu chỉnh sửa:** 

### [TP-1] Chiêu 1 (Phím 1/U - Mở sẵn): Linh Lực Trận Ấn
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.3`)
- **Hàm VFX 3D:** `spawn_formation_disk`
- **Màu sắc (R, G, B):** `(0.20, 0.95, 0.75)` (Lục ngọc trận bàn)
- **Thông số 3D:** Đĩa Trận Bàn bán kính `0.45m` xoay `15.0 rad/s` | Tốc độ `13.0 m/s` | Tầm xa `15.0m` | Nổ `2.5m` | Tự khóa mục tiêu: `Có`
- **Sát thương & Hồi chiêu:** Base `75` + `145% ATK` | MP: `15` | CD: `1.5s`
- **Mô tả hiệu ứng hiện tại:** Phóng đĩa Trận Bàn 3D xoay tít tự dẫn đường cắt vào mục tiêu và nổ trận quang.
- **Yêu cầu chỉnh sửa:** 

### [TP-2] Chiêu 2 (Phím 2/I - Mở ở Trúc Cơ): Định Thân Trận
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_binding_cage`
- **Màu sắc (R, G, B):** `(0.20, 0.85, 0.80)` (Thanh ngọc)
- **Thông số 3D:** Bán kính trận khóa `3.8m` ngay tại vị trí mục tiêu
- **Sát thương & Hồi chiêu:** Base `90` + `165% ATK` | MP: `24` | CD: `3.2s`
- **Mô tả hiệu ứng hiện tại:** Kích nổ pháp trận trói buộc bán kính 3.8m ngay dưới chân mục tiêu.
- **Yêu cầu chỉnh sửa:** 

### [TP-3] Chiêu 3 (Phím 3/O - Mở ở Kim Đan): Tụ Linh Trận
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.2`)
- **Hàm VFX 3D:** `spawn_spirit_gathering`
- **Màu sắc (R, G, B):** `(0.30, 0.95, 0.85)` (Bích ngọc linh khí)
- **Thông số 3D:** Pháp trận bán kính `5.0m` tồn tại `4.0s` | Hồi ngay `25% MAX_MP` + giật sát thương mỗi `0.5s`
- **Sát thương & Hồi chiêu:** Hồi `25% MP` + sát thương trận đồ liên tục `4.0s` | MP: `35` | CD: `5.5s`
- **Mô tả hiệu ứng hiện tại:** Khai mở Tụ Linh Trận dưới chân hồi 25% linh lực tối đa và giật kiếm trận bảo vệ xung quanh.
- **Yêu cầu chỉnh sửa:** 

### [TP-4] Chiêu 4 (Phím 4/P - Mở ở Nguyên Anh): Cửu Cung Sát Trận
- **Clip hoạt ảnh nhân vật:** `mage_soell_cast_7` (Tốc độ: `1.15`)
- **Hàm VFX 3D:** `spawn_nine_pillars`
- **Màu sắc (R, G, B):** `(0.30, 0.90, 0.80)` (Thánh trụ ngọc bích)
- **Thông số 3D:** `9 Cột Trụ Thánh Thần cao 7.0m` xếp vòng tròn bán kính `5.5m` quanh mục tiêu + Cột Thần Lôi giáng giữa tâm trận | Tồn tại `1.2s`
- **Sát thương & Hồi chiêu:** Base `280` + `310% ATK` | MP: `60` | CD: `8.5s`
- **Mô tả hiệu ứng hiện tại:** Dựng 9 cột trụ khổng lồ phong tỏa mục tiêu và giáng sấm sét hủy diệt ngay chính giữa tâm trận.
- **Yêu cầu chỉnh sửa:** 
