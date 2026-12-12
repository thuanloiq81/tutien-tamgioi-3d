class_name OutfitDye3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG NHUỘM TRANG PHỤC CHUẨN RGB MASK + 10 BỘ TRANG PHỤC CAO CẤP KÈM PHI PHONG
# - Đọc ảnh Mask RGB (res://assets_3d/masks/<ten_nhan_vat>_mask.png):
#     R = Áo chính | G = Quần / Áo lót | B = Viền / Hộ uyển / Đai lưng | Đen = Da & Tóc
# - Indices 0..8: 9 màu nhuộm cơ bản (gồm 6 màu mặc định đặc trưng theo từng Hệ Phái).
# - Indices 9..18: 10 bộ Thời Trang Cao Cấp bán trong Tiên Ngọc Shop — có hiệu ứng
#   viền kim tuyến phát sáng, ánh tơ lụa Fresnel (chỉ trên vùng vải, không lem da/tóc)
#   và tự động gắn Phi Phong 3D + Hộ Kiên Khóa Vai vào xương vai (OutfitCape3D).
# ==============================================================================

const BASE_DYE_COUNT: int = 9

const OUTFIT_PRESETS: Array[Dictionary] = [
	{"name": "Nguyên Bản (Mặc Định)", "main": Color(1.00, 1.00, 1.00), "sub": Color(1.00, 1.00, 1.00), "trim": Color(1.00, 0.85, 0.35), "enabled": false},
	# 1. ĐỎ RỰC — Xích Diễm Thần Bào (Mặc định Thể Tu)
	{"name": "1. Xích Diễm Thần Bào (Đỏ Rực)",     "main": Color(0.96, 0.09, 0.13), "sub": Color(0.13, 0.12, 0.15), "trim": Color(1.00, 0.82, 0.20), "enabled": true},
	# 2. VÀNG RÒNG — Hoàng Kim Đế Y (Mặc định Luyện Khí)
	{"name": "2. Hoàng Kim Đế Y (Vàng Ròng)",      "main": Color(1.00, 0.76, 0.06), "sub": Color(0.96, 0.93, 0.84), "trim": Color(0.82, 0.24, 0.10), "enabled": true},
	# 3. XANH BĂNG — Hàn Băng Tiên Y (Mặc định Pháp Tu)
	{"name": "3. Hàn Băng Tiên Y (Xanh Băng)",     "main": Color(0.05, 0.76, 1.00), "sub": Color(0.94, 0.98, 1.00), "trim": Color(0.76, 0.92, 1.00), "enabled": true},
	# 4. TÍM HUYỀN — Tử Cực Huyền Bào (Mặc định Trận Pháp)
	{"name": "4. Tử Cực Huyền Bào (Tím Huyền)",    "main": Color(0.62, 0.12, 0.98), "sub": Color(0.15, 0.11, 0.28), "trim": Color(1.00, 0.86, 0.38), "enabled": true},
	# 5. XANH LỤC BẢO — Bích Ngọc Thanh Sam (Mặc định Luyện Đan)
	{"name": "5. Bích Ngọc Thanh Sam (Xanh Lục)",  "main": Color(0.06, 0.82, 0.42), "sub": Color(0.92, 0.96, 0.88), "trim": Color(0.98, 0.80, 0.22), "enabled": true},
	# 6. HỒNG ĐÀO — Đào Hoa Tiên Y
	{"name": "6. Đào Hoa Tiên Y (Hồng Đào)",       "main": Color(0.98, 0.22, 0.64), "sub": Color(0.98, 0.93, 0.96), "trim": Color(1.00, 0.78, 0.48), "enabled": true},
	# 7. CAM LỬA — Liệt Hỏa Phượng Y
	{"name": "7. Liệt Hỏa Phượng Y (Cam Lửa)",     "main": Color(1.00, 0.38, 0.04), "sub": Color(0.17, 0.13, 0.12), "trim": Color(1.00, 0.90, 0.22), "enabled": true},
	# 8. TRẮNG BẠCH KIM — Tuyết Ngân Thánh Y (Mặc định Kiếm Tu)
	{"name": "8. Tuyết Ngân Thánh Y (Bạch Kim)",   "main": Color(0.96, 0.98, 1.00), "sub": Color(0.15, 0.24, 0.44), "trim": Color(0.35, 0.90, 1.00), "enabled": true},

	# ==========================================================================
	# 10 BỘ TRANG PHỤC CAO CẤP (SHOP TIÊN NGỌC) — CÓ HIỆU ỨNG KIM TUYẾN & PHI PHONG VAI
	# ==========================================================================
	# 9. Huyền Thiên Đế Bào (Hắc Kim Đế Vương + Phi Phong Đế Vương)
	{
		"name": "★ Huyền Thiên Đế Bào",
		"shop_id": "huyen_thien_de_bao",
		"cost": 680,
		"tier": "Hoàng Kim Đế Vương",
		"desc": "Hắc Kim quyền uy kết hợp lót đỏ hoàng gia & Phi Phong Đế Vương.",
		"main": Color(0.09, 0.10, 0.14),
		"sub": Color(0.34, 0.06, 0.11),
		"trim": Color(1.00, 0.83, 0.28),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.82,
		"trim_emission": 0.48,
		"rim_color": Color(1.00, 0.84, 0.34),
		"rim_strength": 0.26,
		"cape": {
			"style": "imperial",
			"outer": Color(0.08, 0.09, 0.13),
			"inner": Color(0.56, 0.06, 0.11),
			"trim": Color(1.00, 0.84, 0.30),
			"glow": Color(1.00, 0.82, 0.26),
			"length": 1.12,
			"flare": 2.40,
			"wind": 0.95,
			"glow_intensity": 0.95,
			"metallic": 0.28,
			"roughness": 0.42,
			"starfield": 0.0,
			"motes": false
		}
	},
	# 10. Cửu U Ma Tôn (Hắc Ma Huyết Nguyệt + Phi Phong Ma Tôn xẻ răng cưa)
	{
		"name": "★ Cửu U Ma Tôn",
		"shop_id": "cuu_u_ma_ton",
		"cost": 880,
		"tier": "Ma Đạo Huyết Nguyệt",
		"desc": "Chiến bào Hắc Ám viền Huyết Ma phát sáng & Phi Phong Ma Tôn xẻ tà.",
		"main": Color(0.09, 0.05, 0.11),
		"sub": Color(0.48, 0.04, 0.12),
		"trim": Color(1.00, 0.16, 0.32),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.62,
		"trim_emission": 0.72,
		"rim_color": Color(1.00, 0.14, 0.34),
		"rim_strength": 0.34,
		"cape": {
			"style": "tattered_demon",
			"outer": Color(0.07, 0.04, 0.09),
			"inner": Color(0.72, 0.04, 0.16),
			"trim": Color(1.00, 0.18, 0.34),
			"glow": Color(1.00, 0.14, 0.30),
			"length": 1.14,
			"flare": 2.35,
			"wind": 1.25,
			"glow_intensity": 1.18,
			"metallic": 0.18,
			"roughness": 0.50,
			"starfield": 0.0,
			"motes": true
		}
	},
	# 11. Thái Bạch Kiếm Tiên (Bạch Lam Thanh Nguyệt + Phi Phong Đuôi Én)
	{
		"name": "★ Thái Bạch Kiếm Tiên",
		"shop_id": "thai_bach_kiem_tien",
		"cost": 580,
		"tier": "Tiên Phong Thanh Nguyệt",
		"desc": "Tiên bào Bạch Ngọc phối Lam Đêm & Phi Phong Đuôi Én bay lượn.",
		"main": Color(0.92, 0.96, 1.00),
		"sub": Color(0.08, 0.20, 0.42),
		"trim": Color(0.30, 0.92, 1.00),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.70,
		"trim_emission": 0.52,
		"rim_color": Color(0.40, 0.95, 1.00),
		"rim_strength": 0.28,
		"cape": {
			"style": "swallowtail",
			"outer": Color(0.86, 0.94, 1.00),
			"inner": Color(0.08, 0.22, 0.48),
			"trim": Color(0.32, 0.92, 1.00),
			"glow": Color(0.38, 0.96, 1.00),
			"length": 1.10,
			"flare": 2.25,
			"wind": 1.15,
			"glow_intensity": 0.92,
			"metallic": 0.15,
			"roughness": 0.38,
			"starfield": 0.0,
			"motes": false
		}
	},
	# 12. Phượng Hoàng Niết Bàn (Đỏ Son Tro Phượng + Phi Phong 3 Vạt Lông Phượng)
	{
		"name": "★ Phượng Hoàng Niết Bàn",
		"shop_id": "phuong_hoang_niet_ban",
		"cost": 980,
		"tier": "Thần Hỏa Phượng Vũ",
		"desc": "Phượng bào Đỏ Thẫm ánh Lửa Vàng & Phi Phong 3 vạt Lông Phượng rực cháy.",
		"main": Color(0.58, 0.06, 0.09),
		"sub": Color(0.13, 0.08, 0.10),
		"trim": Color(1.00, 0.62, 0.12),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.78,
		"trim_emission": 0.68,
		"rim_color": Color(1.00, 0.52, 0.14),
		"rim_strength": 0.34,
		"cape": {
			"style": "phoenix_plume",
			"outer": Color(0.64, 0.07, 0.08),
			"inner": Color(1.00, 0.54, 0.10),
			"trim": Color(1.00, 0.78, 0.20),
			"glow": Color(1.00, 0.52, 0.12),
			"length": 1.15,
			"flare": 2.48,
			"wind": 1.22,
			"glow_intensity": 1.15,
			"metallic": 0.24,
			"roughness": 0.40,
			"starfield": 0.0,
			"motes": true
		}
	},
	# 13. Tinh Hà Đạo Tôn (Xanh Đêm Ngân Hà + Phi Phong Dải Sao Lấp Lánh)
	{
		"name": "★ Tinh Hà Đạo Tôn",
		"shop_id": "tinh_ha_dao_ton",
		"cost": 1200,
		"tier": "Ngân Hà Vũ Trụ",
		"desc": "Đạo bào Lam Tinh Tú & Phi Phong Ngân Hà ngàn sao lấp lánh thời gian thực.",
		"main": Color(0.06, 0.10, 0.28),
		"sub": Color(0.18, 0.10, 0.38),
		"trim": Color(0.56, 0.90, 1.00),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.85,
		"trim_emission": 0.64,
		"rim_color": Color(0.55, 0.85, 1.00),
		"rim_strength": 0.36,
		"cape": {
			"style": "celestial_star",
			"outer": Color(0.05, 0.08, 0.24),
			"inner": Color(0.22, 0.11, 0.44),
			"trim": Color(0.66, 0.92, 1.00),
			"glow": Color(0.52, 0.88, 1.00),
			"length": 1.16,
			"flare": 2.42,
			"wind": 1.08,
			"glow_intensity": 1.12,
			"metallic": 0.32,
			"roughness": 0.34,
			"starfield": 1.0,
			"motes": true
		}
	},
	# 14. Thanh Long Ngọc Y (Ngọc Lục Bảo Đậm + Phi Phong Long Văn Kim Quang)
	{
		"name": "★ Thanh Long Ngọc Y",
		"shop_id": "thanh_long_ngoc_y",
		"cost": 780,
		"tier": "Thần Long Lam Ngọc",
		"desc": "Long bào Lục Ngọc Thẫm viền Kim Lân & Phi Phong Thanh Long uy nghi.",
		"main": Color(0.05, 0.29, 0.26),
		"sub": Color(0.10, 0.50, 0.44),
		"trim": Color(0.98, 0.84, 0.36),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.80,
		"trim_emission": 0.46,
		"rim_color": Color(0.28, 0.95, 0.78),
		"rim_strength": 0.28,
		"cape": {
			"style": "imperial",
			"outer": Color(0.04, 0.25, 0.23),
			"inner": Color(0.84, 0.68, 0.24),
			"trim": Color(1.00, 0.86, 0.38),
			"glow": Color(0.32, 0.96, 0.76),
			"length": 1.10,
			"flare": 2.34,
			"wind": 1.02,
			"glow_intensity": 0.95,
			"metallic": 0.26,
			"roughness": 0.42,
			"starfield": 0.0,
			"motes": false
		}
	},
	# 15. Bạch Cốt Minh Vương (Bạch Cốt U Minh + Phi Phong Hồn Hỏa Xanh Ngọc)
	{
		"name": "★ Bạch Cốt Minh Vương",
		"shop_id": "bach_cot_minh_vuong",
		"cost": 920,
		"tier": "Minh Giới U Linh",
		"desc": "Giáp Bạch Cốt phối Hắc Minh & Phi Phong U Minh cháy ngọn Hồn Hỏa lục lam.",
		"main": Color(0.84, 0.88, 0.92),
		"sub": Color(0.08, 0.10, 0.14),
		"trim": Color(0.16, 1.00, 0.74),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.55,
		"trim_emission": 0.74,
		"rim_color": Color(0.18, 1.00, 0.76),
		"rim_strength": 0.35,
		"cape": {
			"style": "tattered_demon",
			"outer": Color(0.08, 0.11, 0.14),
			"inner": Color(0.10, 0.66, 0.54),
			"trim": Color(0.20, 1.00, 0.76),
			"glow": Color(0.16, 1.00, 0.74),
			"length": 1.12,
			"flare": 2.30,
			"wind": 1.24,
			"glow_intensity": 1.15,
			"metallic": 0.18,
			"roughness": 0.48,
			"starfield": 0.0,
			"motes": true
		}
	},
	# 16. Thiên Lôi Chiến Thần (Chàm Lôi Bạc Thép + Phi Phong Xẻ Đôi Lôi Đình)
	{
		"name": "★ Thiên Lôi Chiến Thần",
		"shop_id": "thien_loi_chien_than",
		"cost": 1100,
		"tier": "Lôi Đình Chiến Giáp",
		"desc": "Chiến giáp Chàm Thép viền Tử Lôi & Phi Phong Chiến Thần xẻ đôi chữ V.",
		"main": Color(0.11, 0.12, 0.26),
		"sub": Color(0.32, 0.38, 0.54),
		"trim": Color(0.62, 0.44, 1.00),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.86,
		"trim_emission": 0.70,
		"rim_color": Color(0.60, 0.48, 1.00),
		"rim_strength": 0.34,
		"cape": {
			"style": "battle_split",
			"outer": Color(0.10, 0.11, 0.24),
			"inner": Color(0.36, 0.22, 0.72),
			"trim": Color(0.70, 0.56, 1.00),
			"glow": Color(0.58, 0.44, 1.00),
			"length": 1.08,
			"flare": 2.28,
			"wind": 1.30,
			"glow_intensity": 1.16,
			"metallic": 0.34,
			"roughness": 0.36,
			"starfield": 0.25,
			"motes": true
		}
	},
	# 17. Nguyệt Ảnh Tiên Cơ (Bạch Nguyệt Tử Anh + Phi Phong Tiên Dải Đuôi Én)
	{
		"name": "★ Nguyệt Ảnh Tiên Cơ",
		"shop_id": "nguyet_anh_tien_co",
		"cost": 850,
		"tier": "Bạch Nguyệt Hoa Anh",
		"desc": "Tiên y Ánh Trăng phối Tử Anh mộng ảo & Phi Phong lụa Đuôi Én uyển chuyển.",
		"main": Color(0.97, 0.93, 1.00),
		"sub": Color(0.50, 0.24, 0.58),
		"trim": Color(1.00, 0.74, 0.88),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.64,
		"trim_emission": 0.52,
		"rim_color": Color(1.00, 0.74, 0.92),
		"rim_strength": 0.30,
		"cape": {
			"style": "swallowtail",
			"outer": Color(0.95, 0.88, 1.00),
			"inner": Color(0.56, 0.24, 0.62),
			"trim": Color(1.00, 0.76, 0.90),
			"glow": Color(1.00, 0.70, 0.92),
			"length": 1.12,
			"flare": 2.36,
			"wind": 1.12,
			"glow_intensity": 0.96,
			"metallic": 0.14,
			"roughness": 0.36,
			"starfield": 0.35,
			"motes": true
		}
	},
	# 18. Hỗn Độn Chí Tôn (Siêu Phẩm Đen Thần Hoàng Kim + Phi Phong Thần Đế 3 Vạt + Sao Kim)
	{
		"name": "★ Hỗn Độn Chí Tôn",
		"shop_id": "hon_don_chi_ton",
		"cost": 1680,
		"tier": "Chí Tôn Thần Đế",
		"desc": "Thần bào Hỗn Nguyên Hắc Kim phát sáng & Phi Phong 3 Vạt Chí Tôn rải tinh quang.",
		"main": Color(0.06, 0.05, 0.09),
		"sub": Color(0.42, 0.30, 0.10),
		"trim": Color(1.00, 0.90, 0.42),
		"enabled": true,
		"premium": true,
		"trim_metallic": 0.92,
		"trim_emission": 0.80,
		"rim_color": Color(1.00, 0.88, 0.42),
		"rim_strength": 0.38,
		"cape": {
			"style": "phoenix_plume",
			"outer": Color(0.05, 0.05, 0.09),
			"inner": Color(0.86, 0.64, 0.14),
			"trim": Color(1.00, 0.90, 0.44),
			"glow": Color(1.00, 0.86, 0.36),
			"length": 1.18,
			"flare": 2.55,
			"wind": 1.18,
			"glow_intensity": 1.28,
			"metallic": 0.38,
			"roughness": 0.32,
			"starfield": 0.75,
			"motes": true
		}
	},
]

# Màu nhuộm mặc định đặc trưng theo từng Hệ Phái (tách biệt rõ 6 hệ trên 2 model chuẩn 66 bone)
const CLASS_DEFAULT_DYE: Dictionary = {
	"Kiếm Tu": 8,    # 8. Tuyết Ngân Thánh Y (Bạch Kim)
	"Pháp Tu": 3,    # 3. Hàn Băng Tiên Y (Xanh Băng)
	"Thể Tu": 1,     # 1. Xích Diễm Thần Bào (Đỏ Rực)
	"Luyện Khí": 2,  # 2. Hoàng Kim Đế Y (Vàng Ròng)
	"Luyện Đan": 5,  # 5. Bích Ngọc Thanh Sam (Xanh Lục)
	"Trận Pháp": 4,  # 4. Tử Cực Huyền Bào (Tím Huyền)
}

static func get_class_default_dye(cls_name: String) -> int:
	if "Trận" in cls_name:
		return CLASS_DEFAULT_DYE["Trận Pháp"]
	if "Pháp" in cls_name:
		return CLASS_DEFAULT_DYE["Pháp Tu"]
	if "Thể" in cls_name:
		return CLASS_DEFAULT_DYE["Thể Tu"]
	if "Khí" in cls_name:
		return CLASS_DEFAULT_DYE["Luyện Khí"]
	if "Đan" in cls_name:
		return CLASS_DEFAULT_DYE["Luyện Đan"]
	return CLASS_DEFAULT_DYE["Kiếm Tu"]

static func is_premium_outfit(idx: int) -> bool:
	if idx < 0 or idx >= OUTFIT_PRESETS.size():
		return false
	return bool(OUTFIT_PRESETS[idx].get("premium", false))

const LEGACY_SHOP_ID_ALIASES: Dictionary = {
	"long_phung_hoang_y": "phuong_hoang_niet_ban",
	"thien_ma_chien_bao": "cuu_u_ma_ton",
}

static func get_preset_index_by_shop_id(shop_id: String) -> int:
	if shop_id.is_empty():
		return -1
	var resolved_id: String = str(LEGACY_SHOP_ID_ALIASES.get(shop_id, shop_id))
	for i in range(OUTFIT_PRESETS.size()):
		if str(OUTFIT_PRESETS[i].get("shop_id", "")) == resolved_id:
			return i
	return -1

static func get_premium_shop_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(OUTFIT_PRESETS.size()):
		var pr: Dictionary = OUTFIT_PRESETS[i]
		if bool(pr.get("premium", false)):
			out.append({
				"id": str(pr.get("shop_id", "")),
				"name": str(pr.get("name", "")),
				"cost": int(pr.get("cost", 500)),
				"tier": str(pr.get("tier", "Cao Cấp")),
				"desc": str(pr.get("desc", "")),
				"dye_index": i,
				"main": pr.get("main", Color.WHITE),
				"trim": pr.get("trim", Color(1.0, 0.85, 0.35)),
			})
	return out

static func get_premium_shop_costs() -> Dictionary:
	var costs: Dictionary = {}
	for pr in OUTFIT_PRESETS:
		if bool(pr.get("premium", false)):
			var sid: String = str(pr.get("shop_id", ""))
			if not sid.is_empty():
				costs[sid] = int(pr.get("cost", 500))
	return costs

static var _dye_shader: Shader = null

static func _ensure_shader() -> void:
	if _dye_shader != null:
		return
	_dye_shader = Shader.new()
	_dye_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D hide_mask_tex : hint_default_black, filter_linear, repeat_disable;

uniform bool has_normal = false;
uniform bool has_orm = false;
uniform bool use_rgb_mask = true;
uniform bool has_hide_mask = false;
uniform float dye_strength : hint_range(0.0, 1.0) = 0.0;
uniform float dye_brightness : hint_range(0.4, 2.0) = 1.0;
uniform vec3 dye_tint = vec3(1.0, 1.0, 1.0);
uniform vec4 main_color : source_color = vec4(1.0);
uniform vec4 sub_color : source_color = vec4(1.0);
uniform vec4 trim_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float base_roughness = 0.85;
uniform float base_metallic = 0.0;

// Tham số chất liệu Cao Cấp cho 10 bộ Thời Trang mới (mặc định 0.0 cho đồ thường)
uniform float trim_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float trim_emission : hint_range(0.0, 2.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.0;

// Luồng ẩn lưới gốc DUY NHẤT, thống nhất theo nam_mask.png / nu_mask.png (KHÔNG biến dạng / ép dẹp VERTEX!):
// - equip_hide_y_phuc: ẩn toàn bộ vùng màu R/G/B trên nam_mask/nu_mask (+ mép vạt đen sát sàn hm.r), CHỪA nguyên vùng đen Đầu-Cổ, Bàn Tay & Bàn Chân gốc!
// - equip_hide_hair:   chỉ khi đội Nón Mão Giáp Nặng -> ẩn vùng tóc đen trên đầu (hm.g), giữ nguyên khuôn mặt & cổ!
// - equip_hide_giay:   chỉ khi mang Giày -> ẩn vùng đen bàn chân gốc (hm.b); khi KHÔNG mang Giày thì bàn chân gốc hiển thị 100%!
uniform bool equip_hide_y_phuc = false;
uniform bool equip_hide_hair = false;
uniform bool equip_hide_giay = false;

void fragment() {
	vec3 m = use_rgb_mask ? texture(mask_tex, UV).rgb : vec3(0.0);
	float mask_sum = m.r + m.g + m.b;

	if (equip_hide_y_phuc || equip_hide_hair || equip_hide_giay) {
		vec3 hm = has_hide_mask ? texture(hide_mask_tex, UV).rgb : vec3(0.0);
		if (equip_hide_y_phuc && (mask_sum > 0.18 || hm.r > 0.45)) {
			discard;
		}
		if (equip_hide_hair && hm.g > 0.45) {
			discard;
		}
		if (equip_hide_giay && hm.b > 0.45) {
			discard;
		}
	}

	vec4 base = texture(albedo_tex, UV);
	vec3 final_col = base.rgb;

	// Phân vùng trực tiếp từ RGB Mask đã làm sạch (không dùng skin_guard cắt lỗ thủng trên nếp sáng của áo/đai!)
	// Dùng tổng m.r + m.g + m.b để vùng giáp ranh giữa Áo (R) - Quần (G) - Đai (B) luôn phủ 100% kín khít, không hở viền trắng!
	float cloth_cov = smoothstep(0.04, 0.62, mask_sum);
	vec3 w_norm = m / max(mask_sum, 0.0001);

	if (dye_strength > 0.01 && cloth_cov > 0.001) {
		float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		// Cân bằng độ sáng thích ứng: giúp vải gốc tối màu (xanh đêm/đen) khi nhuộm sang trắng bạch kim/vàng vẫn sáng rực,
		// còn khi nhuộm đen/đỏ trầm vẫn sâu màu và giữ trọn nếp gấp 3D tự nhiên!
		float lum_ad = mix(lum, pow(max(lum, 0.0001), 0.45), 0.65);
		float base_curve = 0.38 + 0.88 * smoothstep(0.04, 0.86, lum_ad);
		float micro_fold = (lum_ad - 0.42) * 0.20;
		float shade = clamp(base_curve + micro_fold, 0.22, 1.32);
		float silk_sheen = pow(smoothstep(0.66, 0.99, lum_ad), 1.8) * 0.09;

		vec3 dyed_main = main_color.rgb * (shade + silk_sheen);
		vec3 dyed_sub  = sub_color.rgb  * (shade + silk_sheen);
		vec3 dyed_trim = trim_color.rgb * clamp(shade * 1.06, 0.20, 1.42) + mix(trim_color.rgb, vec3(1.0), 0.35) * silk_sheen * 0.75;

		vec3 target_col = dyed_main * w_norm.r + dyed_sub * w_norm.g + dyed_trim * w_norm.b;
		final_col = mix(base.rgb, target_col, cloth_cov * dye_strength);
	}

	// Áp dụng độ sáng & sắc màu tinh chỉnh riêng cho vùng trang phục (vùng đen Đầu-Cổ/Tay/Chân giữ nguyên 100% màu gốc)
	vec3 tuned_cloth = clamp(final_col * dye_tint * dye_brightness, vec3(0.0), vec3(2.0));
	ALBEDO = mix(final_col, tuned_cloth, cloth_cov);

	float rough_out = base_roughness;
	float metal_out = base_metallic;
	if (has_orm) {
		vec3 orm = texture(orm_tex, UV).rgb;
		rough_out = orm.g;
		metal_out = orm.b;
	}
	float trim_zone = cloth_cov * w_norm.b * dye_strength;
	METALLIC = clamp(mix(metal_out, max(metal_out, trim_metallic), trim_zone), 0.0, 1.0);
	ROUGHNESS = clamp(mix(rough_out, min(rough_out, 0.26), trim_zone * step(0.05, trim_metallic)), 0.08, 1.0);

	if (trim_emission > 0.01 || rim_strength > 0.01) {
		float shimmer = 0.78 + 0.22 * sin(TIME * 2.4 + UV.y * 12.0);
		float fresnel = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.8) * cloth_cov;
		EMISSION = trim_color.rgb * trim_zone * trim_emission * shimmer
			+ rim_color.rgb * fresnel * rim_strength;
	}

	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
"""

static func get_preset(idx: int) -> Dictionary:
	return OUTFIT_PRESETS[clampi(idx, 0, OUTFIT_PRESETS.size() - 1)]

static func _resolve_masks_for_model(model_path: String) -> Array:
	var char_base := model_path.get_file().get_basename()
	var mask_path := "res://assets_3d/masks/%s_mask.png" % char_base
	if not ResourceLoader.exists(mask_path):
		if char_base.begins_with("nu_") or char_base == "nu" or ("nu" in char_base):
			mask_path = "res://assets_3d/masks/nu_mask.png"
		else:
			mask_path = "res://assets_3d/masks/nam_mask.png"
	var hide_path := "res://assets_3d/masks/%s_hide_mask.png" % char_base
	if not ResourceLoader.exists(hide_path):
		if char_base.begins_with("nu_") or char_base == "nu" or ("nu" in char_base):
			hide_path = "res://assets_3d/masks/nu_hide_mask.png"
		else:
			hide_path = "res://assets_3d/masks/nam_hide_mask.png"
	var mask_tex: Texture2D = load(mask_path) if ResourceLoader.exists(mask_path) else null
	var hide_tex: Texture2D = load(hide_path) if ResourceLoader.exists(hide_path) else null
	return [mask_tex, hide_tex]

static func apply_outfit_dye(model_root: Node, model_path: String, preset_idx: int, skip_branch: Node = null) -> void:
	if not is_instance_valid(model_root):
		return
	_ensure_shader()
	var preset := get_preset(preset_idx)
	var masks := _resolve_masks_for_model(model_path)
	var mask_tex: Texture2D = masks[0]
	var hide_tex: Texture2D = masks[1]

	model_root.set_meta("_last_dye_model_path", model_path)
	model_root.set_meta("_last_dye_preset_idx", preset_idx)
	_apply_recursive(model_root, model_root, preset, mask_tex, hide_tex, skip_branch)

	# Gắn / gỡ Phi Phong (Áo Choàng 3D) vào xương vai theo bộ trang phục
	if preset.has("cape"):
		OutfitCape3D.apply_cape(model_root, preset)
	else:
		OutfitCape3D.remove_cape(model_root)

static func set_equipment_underlay_mask(model_root: Node, has_y_phuc: bool, has_giay: bool, model_path: String = "", skip_branch: Node = null, has_heavy_non_mao: bool = false) -> void:
	if not is_instance_valid(model_root):
		return
	var eff_y: bool = has_y_phuc and EquipmentTuningConfig.get_bool("hide_under_y_phuc")
	var eff_h: bool = has_heavy_non_mao and EquipmentTuningConfig.get_bool("hide_hair_under_heavy_helm")
	var eff_g: bool = has_giay and EquipmentTuningConfig.get_bool("hide_under_giay")
	model_root.set_meta("equip_hide_y_phuc", eff_y)
	model_root.set_meta("equip_hide_hair", eff_h)
	model_root.set_meta("equip_hide_giay", eff_g)
	var use_path: String = model_path if not model_path.is_empty() else str(model_root.get_meta("_last_dye_model_path", "res://assets_3d/nam.glb"))
	var p_idx: int = int(model_root.get_meta("_last_dye_preset_idx", 0))
	_ensure_shader()
	var preset := get_preset(p_idx)
	var masks := _resolve_masks_for_model(use_path)
	_apply_recursive(model_root, model_root, preset, masks[0], masks[1], skip_branch)

static func _apply_recursive(root_owner: Node, node: Node, preset: Dictionary, mask_tex: Texture2D, hide_tex: Texture2D, skip_branch: Node) -> void:
	if node == skip_branch or node is BoneAttachment3D or node.is_in_group("aura") or node.has_meta("phap_tuong_root") or node.has_meta("phap_tuong_mesh") or node.has_meta("is_outfit_cape") or node.has_meta("is_worn_equip_slot"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var dye_enabled: bool = bool(preset.get("enabled", false))
			var hide_yp: bool = bool(root_owner.get_meta("equip_hide_y_phuc", false))
			var hide_hr: bool = bool(root_owner.get_meta("equip_hide_hair", false))
			var hide_gi: bool = bool(root_owner.get_meta("equip_hide_giay", false))
			var any_hide: bool = hide_yp or hide_hr or hide_gi
			var t_bright: float = VFXTuningConfig.get_float("dye_brightness")
			var t_r: float = VFXTuningConfig.get_float("dye_tint_r")
			var t_g: float = VFXTuningConfig.get_float("dye_tint_g")
			var t_b: float = VFXTuningConfig.get_float("dye_tint_b")
			var has_tuning: bool = absf(t_bright - 1.0) > 0.01 or absf(t_r - 1.0) > 0.01 or absf(t_g - 1.0) > 0.01 or absf(t_b - 1.0) > 0.01
			if (not dye_enabled and not has_tuning and not any_hide) or (mask_tex == null and hide_tex == null):
				for s_i in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(s_i, null)
			else:
				for s_i in range(mi.mesh.get_surface_count()):
					var smat := mi.get_surface_override_material(s_i)
					if not (smat is ShaderMaterial) or (smat as ShaderMaterial).shader != _dye_shader:
						var orig_mat := mi.mesh.surface_get_material(s_i)
						var new_mat := ShaderMaterial.new()
						new_mat.shader = _dye_shader
						if orig_mat is BaseMaterial3D:
							var bm := orig_mat as BaseMaterial3D
							if bm.albedo_texture:
								new_mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
							if bm.normal_enabled and bm.normal_texture:
								new_mat.set_shader_parameter("normal_tex", bm.normal_texture)
								new_mat.set_shader_parameter("has_normal", true)
							if bm.roughness_texture:
								new_mat.set_shader_parameter("orm_tex", bm.roughness_texture)
								new_mat.set_shader_parameter("has_orm", true)
							new_mat.set_shader_parameter("base_roughness", bm.roughness)
							new_mat.set_shader_parameter("base_metallic", bm.metallic)
						mi.set_surface_override_material(s_i, new_mat)
						smat = new_mat
					var sh_mat := smat as ShaderMaterial
					if mask_tex != null:
						sh_mat.set_shader_parameter("mask_tex", mask_tex)
						sh_mat.set_shader_parameter("use_rgb_mask", true)
					else:
						sh_mat.set_shader_parameter("use_rgb_mask", false)
					if hide_tex != null:
						sh_mat.set_shader_parameter("hide_mask_tex", hide_tex)
						sh_mat.set_shader_parameter("has_hide_mask", true)
					else:
						sh_mat.set_shader_parameter("has_hide_mask", false)
					# Bộ Cao Cấp ưu tiên giữ độ đậm màu rực chuẩn (>= 0.86) kể cả khi người chơi giảm nhẹ dye_strength chung
					var base_str: float = VFXTuningConfig.get_float("dye_strength")
					var eff_str: float = maxf(base_str, 0.88) if bool(preset.get("premium", false)) else base_str
					sh_mat.set_shader_parameter("dye_strength", eff_str if dye_enabled else 0.0)
					sh_mat.set_shader_parameter("dye_brightness", t_bright)
					sh_mat.set_shader_parameter("dye_tint", Vector3(t_r, t_g, t_b))
					sh_mat.set_shader_parameter("main_color", preset["main"])
					sh_mat.set_shader_parameter("sub_color", preset["sub"])
					sh_mat.set_shader_parameter("trim_color", preset["trim"])
					sh_mat.set_shader_parameter("trim_metallic", float(preset.get("trim_metallic", 0.0)))
					sh_mat.set_shader_parameter("trim_emission", float(preset.get("trim_emission", 0.0)))
					sh_mat.set_shader_parameter("rim_color", preset.get("rim_color", preset["trim"]))
					sh_mat.set_shader_parameter("rim_strength", float(preset.get("rim_strength", 0.0)))
					sh_mat.set_shader_parameter("equip_hide_y_phuc", hide_yp)
					sh_mat.set_shader_parameter("equip_hide_hair", hide_hr)
					sh_mat.set_shader_parameter("equip_hide_giay", hide_gi)
	for c in node.get_children():
		_apply_recursive(root_owner, c, preset, mask_tex, hide_tex, skip_branch)
