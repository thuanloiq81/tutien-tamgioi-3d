class_name BiCanhConfig
extends RefCounted

# ==============================================================================
# CẤU HÌNH TRUNG TÂM: 12 BÍ CẢNH TAM GIỚI, VƯƠNG THÚ 20X, TÀ TU & 12 THÚ CƯỠI
# - Cách B: 4 Scene địa hình (Đồng Bằng, Rừng Rậm, Đầm Lầy, Sa Mạc) x 3 Giới Vực
#   động (Hạ Giới, Thượng Giới, Tiên Giới) = 12 Bí Cảnh hoàn chỉnh.
# - Vị trí ngồi cưỡi (seat_z, back_top_y, half_w, mount_scale) được đo trực tiếp
#   từ lưới 3D & xương thực tế của từng loài trong 12 file .glb.
# ==============================================================================

const REALM_ORDER: Array[String] = ["Hạ Giới", "Thượng Giới", "Tiên Giới"]

const REALM_RULES: Dictionary = {
	"Hạ Giới": {
		"min_realm": 0,         # Luyện Khí trở lên
		"cap_realm": 4,         # Áp chế tối đa Hóa Thần Tầng 9
		"tame_rate": 0.10,      # 10% thu phục thú cưỡi khi hạ Boss Vương Thú
		"has_ta_tu": false,     # Hạ Giới: Thuần Yêu Thú
		"sky_color": Color(0.42, 0.65, 0.88, 1.0),
		"mote_color": Color(0.55, 0.96, 0.72, 0.85),
		"mote_emission": Color(0.40, 0.95, 0.68, 1.0),
		"ambient_color": Color(0.74, 0.79, 0.86, 1.0),
		"fog_color": Color(0.62, 0.76, 0.92, 1.0),
		"sun_color": Color(1.0, 0.98, 0.92, 1.0),
		"badge_color": Color(0.45, 0.95, 0.65),
		"desc": "4 Bí Cảnh Hạ Giới (Luyện Khí → Hóa Thần). Thuần Yêu Thú, Áp chế ≤ Hóa Thần Tầng 9, Boss Vương Thú rơi Thú Cưỡi 10%."
	},
	"Thượng Giới": {
		"min_realm": 5,         # Phi Thăng Luyện Hư trở lên
		"cap_realm": 8,         # Áp chế tối đa Độ Kiếp Tầng 9
		"tame_rate": 0.05,      # 5% thu phục thú cưỡi khi hạ Boss Vương Thú
		"has_ta_tu": true,      # Thượng Giới: Yêu Thú + các bãi Tà Tu
		"sky_color": Color(0.28, 0.20, 0.52, 1.0),
		"mote_color": Color(0.80, 0.56, 1.0, 0.90),
		"mote_emission": Color(0.74, 0.44, 1.0, 1.0),
		"ambient_color": Color(0.74, 0.79, 0.86, 1.0),
		"fog_color": Color(0.62, 0.76, 0.92, 1.0),
		"sun_color": Color(1.0, 0.98, 0.92, 1.0),
		"badge_color": Color(0.72, 0.48, 1.0),
		"desc": "4 Bí Cảnh Thượng Giới (Cần Phi Thăng Luyện Hư+). Yêu Thú + Tà Tu, Áp chế ≤ Độ Kiếp Tầng 9, Boss Vương Thú rơi Thú Cưỡi 5%."
	},
	"Tiên Giới": {
		"min_realm": 9,         # Phi Thăng Tán Tiên trở lên (khớp REALM_TIER_MAX_INDEX["Thượng Giới"] = 8)
		"cap_realm": 13,        # Không áp chế (Thánh Nhân)
		"tame_rate": 0.01,      # 1% thu phục Thần Thú Bay khi hạ Boss Vương Thú
		"has_ta_tu": true,      # Tiên Giới: Thần Thú Bay + Tà Tu Tiên Giới
		"sky_color": Color(0.62, 0.48, 0.20, 1.0),
		"mote_color": Color(1.0, 0.90, 0.42, 0.92),
		"mote_emission": Color(1.0, 0.84, 0.30, 1.0),
		"ambient_color": Color(0.74, 0.79, 0.86, 1.0),
		"fog_color": Color(0.62, 0.76, 0.92, 1.0),
		"sun_color": Color(1.0, 0.98, 0.92, 1.0),
		"badge_color": Color(1.0, 0.86, 0.28),
		"desc": "4 Bí Cảnh Tiên Giới (Cần Phi Thăng Tán Tiên+). Tứ Đại Thần Thú Bay + Tà Tu, Không áp chế, Boss Vương Thú rơi Thú Cưỡi 1%."
	}
}

# Bảng 12 Thú Cưỡi & Quái Thú (vị trí yên cưỡi đo chuẩn từ đỉnh lưng 3D từng model)
const MOUNT_DB: Dictionary = {
	# === HẠ GIỚI (4 loài chạy bộ + nhảy, tỷ lệ thu phục 10%) ===
	"soi": {
		"id": "soi",
		"name": "Thanh Phong Yêu Lang",
		"king_name": "👑 Huyền Phong Lang Vương",
		"tier": "Hạ Giới",
		"island_id": "plains",
		"model_path": "res://assets_3d/soi.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.08,
		"mob_scale": 1.05,
		"king_scale": 1.65,
		"seat_z": 0.56,
		"back_top_y": 1.46,
		"half_w": 0.30,
		"wide_legs": false,
		"ground_speed_mult": 1.45,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.10,
		"bonus_hp": 120, "bonus_mp": 60, "bonus_atk": 18, "bonus_def": 8, "bonus_speed": 25.0
	},
	"cu_hung": {
		"id": "cu_hung",
		"name": "Hoàng Thổ Cự Hùng",
		"king_name": "👑 Bàn Thạch Hùng Vương",
		"tier": "Hạ Giới",
		"island_id": "forest",
		"model_path": "res://assets_3d/cu_hung.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.15,
		"mob_scale": 1.12,
		"king_scale": 1.72,
		"seat_z": 0.04,
		"back_top_y": 1.52,
		"half_w": 0.44,
		"wide_legs": true,
		"ground_speed_mult": 1.42,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.10,
		"bonus_hp": 240, "bonus_mp": 40, "bonus_atk": 14, "bonus_def": 18, "bonus_speed": 12.0
	},
	"thiet_tru": {
		"id": "thiet_tru",
		"name": "Độc Giác Thiết Trư",
		"king_name": "👑 Hắc Thiết Yêu Vương",
		"tier": "Hạ Giới",
		"island_id": "swamp",
		"model_path": "res://assets_3d/thiet_tru.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.12,
		"mob_scale": 1.08,
		"king_scale": 1.68,
		"seat_z": -0.10,
		"back_top_y": 1.52,
		"half_w": 0.43,
		"wide_legs": true,
		"ground_speed_mult": 1.44,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.10,
		"bonus_hp": 180, "bonus_mp": 50, "bonus_atk": 20, "bonus_def": 14, "bonus_speed": 16.0
	},
	"man_nguu": {
		"id": "man_nguu",
		"name": "Thanh Mộc Man Ngưu",
		"king_name": "👑 Đại Lực Ngưu Ma Vương",
		"tier": "Hạ Giới",
		"island_id": "desert",
		"model_path": "res://assets_3d/man_nguu.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.14,
		"mob_scale": 1.10,
		"king_scale": 1.70,
		"seat_z": -0.28,
		"back_top_y": 1.48,
		"half_w": 0.38,
		"wide_legs": true,
		"ground_speed_mult": 1.44,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.10,
		"bonus_hp": 220, "bonus_mp": 70, "bonus_atk": 16, "bonus_def": 16, "bonus_speed": 15.0
	},
	# === THƯỢNG GIỚI (4 loài chạy bộ + nhảy, tỷ lệ thu phục 5%) ===
	"su_tu": {
		"id": "su_tu",
		"name": "Xích Diễm Liệt Sư",
		"king_name": "👑 Xích Diễm Sư Hoàng",
		"tier": "Thượng Giới",
		"island_id": "plains",
		"model_path": "res://assets_3d/su_tu.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.12,
		"mob_scale": 1.10,
		"king_scale": 1.72,
		"seat_z": 0.44,
		"back_top_y": 1.46,
		"half_w": 0.41,
		"wide_legs": true,
		"ground_speed_mult": 1.65,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.05,
		"bonus_hp": 520, "bonus_mp": 240, "bonus_atk": 78, "bonus_def": 36, "bonus_speed": 38.0
	},
	"bach_ho": {
		"id": "bach_ho",
		"name": "Canh Kim Bạch Hổ",
		"king_name": "👑 Sát Thần Bạch Hổ Vương",
		"tier": "Thượng Giới",
		"island_id": "forest",
		"model_path": "res://assets_3d/bach_ho.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.10,
		"mob_scale": 1.08,
		"king_scale": 1.70,
		"seat_z": 0.34,
		"back_top_y": 1.46,
		"half_w": 0.35,
		"wide_legs": false,
		"ground_speed_mult": 1.68,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.05,
		"bonus_hp": 480, "bonus_mp": 220, "bonus_atk": 92, "bonus_def": 34, "bonus_speed": 45.0
	},
	"hac_bao": {
		"id": "hac_bao",
		"name": "U Minh Hắc Báo",
		"king_name": "👑 U Minh Ảnh Báo Vương",
		"tier": "Thượng Giới",
		"island_id": "swamp",
		"model_path": "res://assets_3d/hac_bao.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.06,
		"mob_scale": 1.05,
		"king_scale": 1.65,
		"seat_z": 0.76,
		"back_top_y": 1.48,
		"half_w": 0.35,
		"wide_legs": false,
		"ground_speed_mult": 1.72,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.05,
		"bonus_hp": 420, "bonus_mp": 260, "bonus_atk": 84, "bonus_def": 28, "bonus_speed": 55.0
	},
	"nham_tich": {
		"id": "nham_tich",
		"name": "Hoàng Sa Nham Tích",
		"king_name": "👑 Phần Sa Long Tích Vương",
		"tier": "Thượng Giới",
		"island_id": "desert",
		"model_path": "res://assets_3d/nham_tich.glb",
		"can_fly": false,
		"hoof_clouds": false,
		"mount_scale": 1.06,
		"mob_scale": 1.06,
		"king_scale": 1.66,
		"seat_z": 0.88,
		"back_top_y": 1.54,
		"half_w": 0.45,
		"wide_legs": true,
		"ground_speed_mult": 1.62,
		"fly_speed_mult": 1.0,
		"tame_rate": 0.05,
		"bonus_hp": 680, "bonus_mp": 200, "bonus_atk": 66, "bonus_def": 56, "bonus_speed": 32.0
	},
	# === TIÊN GIỚI (4 Tứ Đại Thần Thú BAY ĐƯỢC, tỷ lệ thu phục 1%) ===
	"ky_lan": {
		"id": "ky_lan",
		"name": "Mặc Ngọc Kỳ Lân",
		"king_name": "👑 Thái Ất Kỳ Lân Thần Thú",
		"tier": "Tiên Giới",
		"island_id": "plains",
		"model_path": "res://assets_3d/ky_lan.glb",
		"can_fly": true,
		"hoof_clouds": true,
		"mount_scale": 1.14,
		"mob_scale": 1.12,
		"king_scale": 1.75,
		"seat_z": 0.48,
		"back_top_y": 1.48,
		"half_w": 0.31,
		"wide_legs": false,
		"ground_speed_mult": 1.85,
		"fly_speed_mult": 1.35,
		"tame_rate": 0.01,
		"bonus_hp": 1850, "bonus_mp": 1100, "bonus_atk": 240, "bonus_def": 150, "bonus_speed": 80.0
	},
	"ung_long": {
		"id": "ung_long",
		"name": "Thái Cổ Ứng Long",
		"king_name": "👑 Cửu Tiêu Ứng Long Vương",
		"tier": "Tiên Giới",
		"island_id": "forest",
		"model_path": "res://assets_3d/ung_long.glb",
		"can_fly": true,
		"hoof_clouds": false,
		"mount_scale": 1.32,
		"mob_scale": 1.25,
		"king_scale": 1.85,
		"seat_z": 1.00,
		"back_top_y": 1.06,
		"half_w": 0.44,
		"wide_legs": true,
		"ground_speed_mult": 1.82,
		"fly_speed_mult": 1.45,
		"tame_rate": 0.01,
		"bonus_hp": 2100, "bonus_mp": 1000, "bonus_atk": 295, "bonus_def": 165, "bonus_speed": 85.0
	},
	"cung_ky": {
		"id": "cung_ky",
		"name": "Huyết Dực Cùng Kỳ",
		"king_name": "👑 Thái Cổ Cùng Kỳ Ma Vương",
		"tier": "Tiên Giới",
		"island_id": "swamp",
		"model_path": "res://assets_3d/cung_ky.glb",
		"can_fly": true,
		"hoof_clouds": false,
		"mount_scale": 1.20,
		"mob_scale": 1.16,
		"king_scale": 1.78,
		"seat_z": 0.44,
		"back_top_y": 1.24,
		"half_w": 0.43,
		"wide_legs": true,
		"ground_speed_mult": 1.85,
		"fly_speed_mult": 1.38,
		"tame_rate": 0.01,
		"bonus_hp": 1650, "bonus_mp": 920, "bonus_atk": 320, "bonus_def": 125, "bonus_speed": 95.0
	},
	"chu_tuoc": {
		"id": "chu_tuoc",
		"name": "Nam Minh Chu Tước",
		"king_name": "👑 Phần Thiên Chu Tước Thần Hoàng",
		"tier": "Tiên Giới",
		"island_id": "desert",
		"model_path": "res://assets_3d/chu_tuoc.glb",
		"can_fly": true,
		"hoof_clouds": false,
		"mount_scale": 1.24,
		"mob_scale": 1.18,
		"king_scale": 1.80,
		"seat_z": 0.30,
		"back_top_y": 1.24,
		"half_w": 0.25,
		"wide_legs": false,
		"ground_speed_mult": 1.80,
		"fly_speed_mult": 1.45,
		"tame_rate": 0.01,
		"bonus_hp": 1550, "bonus_mp": 1450, "bonus_atk": 280, "bonus_def": 120, "bonus_speed": 95.0
	}
}

const MOUNT_ORDER: Array[String] = [
	"soi", "cu_hung", "thiet_tru", "man_nguu",
	"su_tu", "bach_ho", "hac_bao", "nham_tich",
	"ky_lan", "ung_long", "cung_ky", "chu_tuoc"
]

# 3 Map Đại Đảo 5 Vùng tách sẵn theo Tam Giới (Hạ / Thượng / Tiên Giới)
const GREAT_ISLAND_SCENES: Dictionary = {
	"Hạ Giới": "res://world/maps/map_dai_dao_ha_gioi.tscn",
	"Thượng Giới": "res://world/maps/map_dai_dao_thuong_gioi.tscn",
	"Tiên Giới": "res://world/maps/map_dai_dao_tien_gioi.tscn",
}

const GREAT_ISLAND_ZONE_SPAWNS: Dictionary = {
	"plains": Vector3(-195.0, 1.2, 190.0),
	"forest": Vector3(-200.0, 1.8, -195.0),
	"swamp":  Vector3(200.0, 0.8, -195.0),
	"desert": Vector3(200.0, 1.8, 195.0),
	"boss":   Vector3(0.0, 3.75, 25.0),
}

# Bảng 12 Bí Cảnh: BI_CANH_TABLE[realm_tier][island_id] -> ánh xạ sang 3 Map Đại Đảo 5 Vùng Tam Giới (1.000m x 1.000m)
const BI_CANH_TABLE: Dictionary = {
	"Hạ Giới": {
		"plains": {"name": "Đại Đảo · Đồng Bằng Thanh Nguyên", "beast_id": "soi",      "scene": "res://world/maps/map_dai_dao_ha_gioi.tscn", "spawn": Vector3(-195.0, 1.2, 190.0)},
		"forest": {"name": "Đại Đảo · Rừng Rậm Cổ Lâm",       "beast_id": "cu_hung",  "scene": "res://world/maps/map_dai_dao_ha_gioi.tscn", "spawn": Vector3(-200.0, 1.8, -195.0)},
		"swamp":  {"name": "Đại Đảo · Đầm Lầy Độc Đầm",       "beast_id": "thiet_tru","scene": "res://world/maps/map_dai_dao_ha_gioi.tscn", "spawn": Vector3(200.0, 0.8, -195.0)},
		"desert": {"name": "Đại Đảo · Sa Mạc Hoàng Sa",       "beast_id": "man_nguu", "scene": "res://world/maps/map_dai_dao_ha_gioi.tscn", "spawn": Vector3(200.0, 1.8, 195.0)}
	},
	"Thượng Giới": {
		"plains": {"name": "Đại Đảo · Đồng Bằng Liệt Diễm",   "beast_id": "su_tu",    "scene": "res://world/maps/map_dai_dao_thuong_gioi.tscn", "spawn": Vector3(-195.0, 1.2, 190.0)},
		"forest": {"name": "Đại Đảo · Rừng Rậm Bạch Hổ",      "beast_id": "bach_ho",  "scene": "res://world/maps/map_dai_dao_thuong_gioi.tscn", "spawn": Vector3(-200.0, 1.8, -195.0)},
		"swamp":  {"name": "Đại Đảo · Đầm Lầy U Minh",        "beast_id": "hac_bao",  "scene": "res://world/maps/map_dai_dao_thuong_gioi.tscn", "spawn": Vector3(200.0, 0.8, -195.0)},
		"desert": {"name": "Đại Đảo · Sa Mạc Nham Thạch",     "beast_id": "nham_tich","scene": "res://world/maps/map_dai_dao_thuong_gioi.tscn", "spawn": Vector3(200.0, 1.8, 195.0)}
	},
	"Tiên Giới": {
		"plains": {"name": "Tiên Đảo · Đồng Bằng Ngọc Kỳ",    "beast_id": "ky_lan",   "scene": "res://world/maps/map_dai_dao_tien_gioi.tscn", "spawn": Vector3(-195.0, 1.2, 190.0)},
		"forest": {"name": "Tiên Đảo · Rừng Rậm Ứng Long",    "beast_id": "ung_long", "scene": "res://world/maps/map_dai_dao_tien_gioi.tscn", "spawn": Vector3(-200.0, 1.8, -195.0)},
		"swamp":  {"name": "Tiên Đảo · Đầm Lầy Hung Uyên",    "beast_id": "cung_ky",  "scene": "res://world/maps/map_dai_dao_tien_gioi.tscn", "spawn": Vector3(200.0, 0.8, -195.0)},
		"desert": {"name": "Tiên Đảo · Sa Mạc Phần Thiên",    "beast_id": "chu_tuoc", "scene": "res://world/maps/map_dai_dao_tien_gioi.tscn", "spawn": Vector3(200.0, 1.8, 195.0)}
	}
}

# Các phái Tà Tu xuất hiện xen kẽ ở Thượng Giới & Tiên Giới (màu đồng bộ theo hệ phái qua OutfitDye3D)
const TA_TU_TEMPLATES: Array[Dictionary] = [
	{"title": "Huyết Kiếm Tà Tu",    "class": "Kiếm Tu",   "model": "res://assets_3d/nam.glb", "dye": 8},
	{"title": "U Minh Ma Pháp Sư",   "class": "Pháp Tu",   "model": "res://assets_3d/nu.glb", "dye": 3},
	{"title": "Hắc Thiết Cuồng Ma",  "class": "Thể Tu",    "model": "res://assets_3d/nam.glb", "dye": 1},
	{"title": "Độc Đan Yêu Tu",      "class": "Luyện Đan", "model": "res://assets_3d/nu.glb", "dye": 5},
	{"title": "Sát Trận Tà Đạo",     "class": "Trận Pháp", "model": "res://assets_3d/nam.glb", "dye": 4},
	{"title": "Huyết Sát Nữ Kiếm",   "class": "Kiếm Tu",   "model": "res://assets_3d/nu.glb", "dye": 8}
]

static func scene_path_to_island_id(scene_path: String) -> String:
	var p := scene_path.to_lower()
	if "map_tien_thanh" in p or "tien_thanh" in p:
		return "tien_thanh"
	if "map_dai_dao" in p or "dai_dao" in p:
		return "great_island"
	if "map_dong_bang" in p or "dong_bang" in p:
		return "plains"
	if "map_rung_ram" in p or "rung_ram" in p:
		return "forest"
	if "map_dam_lay" in p or "dam_lay" in p:
		return "swamp"
	if "map_sa_mac" in p or "sa_mac" in p:
		return "desert"
	if "map_dao_boss" in p or "dao_boss" in p:
		return "boss"
	return ""

static func scene_path_to_realm_tier(scene_path: String) -> String:
	var p := scene_path.to_lower()
	if "tien_gioi" in p:
		return "Tiên Giới"
	if "thuong_gioi" in p:
		return "Thượng Giới"
	if "ha_gioi" in p:
		return "Hạ Giới"
	return ""

static func monster_type_to_island_id(mtype: String) -> String:
	match mtype:
		"Quái Đồng Bằng": return "plains"
		"Quái Rừng Rậm": return "forest"
		"Quái Đầm Lầy": return "swamp"
		"Quái Sa Mạc": return "desert"
		_: return ""

static func is_bi_canh_island(island_id: String) -> bool:
	return island_id in ["plains", "forest", "swamp", "desert", "great_island"]

static func get_great_island_region_name(pos: Vector3) -> String:
	if Vector2(pos.x, pos.z).length() <= 42.0:
		return "Thiên Ma Huyết Đài"
	if pos.x < 0.0 and pos.z >= 0.0:
		return "Đồng Bằng"
	if pos.x < 0.0 and pos.z < 0.0:
		return "Rừng Rậm"
	if pos.x >= 0.0 and pos.z < 0.0:
		return "Đầm Lầy"
	return "Sa Mạc"

static func get_map_bounds_info(island_id: String) -> Dictionary:
	match island_id:
		"great_island":
			return {
				"world_half": 500.0,
				"island_radius": 458.0,
				"radar_range": 115.0,
				"fullmap_ortho_h": 960.0,
				"min_zoom": 80.0,
				"max_zoom": 1080.0,
				"cam_y": 260.0,
				"cam_far": 560.0,
				"boss_arena_pos": Vector3(0.0, 3.65, 0.0),
				"boss_arena_radius": 32.0,
			}
		"tien_thanh":
			return {
				"world_half": 118.0,
				"island_radius": 101.0,
				"radar_range": 68.0,
				"fullmap_ortho_h": 220.0,
				"min_zoom": 45.0,
				"max_zoom": 260.0,
				"cam_y": 160.0,
				"cam_far": 380.0,
				"boss_arena_pos": Vector3.ZERO,
				"boss_arena_radius": 0.0,
			}
		_:
			return {
				"world_half": 120.0,
				"island_radius": 100.0,
				"radar_range": 70.0,
				"fullmap_ortho_h": 220.0,
				"min_zoom": 45.0,
				"max_zoom": 320.0,
				"cam_y": 160.0,
				"cam_far": 380.0,
				"boss_arena_pos": Vector3.ZERO,
				"boss_arena_radius": 0.0,
			}

static func get_bi_canh_info(realm_tier: String, island_id: String) -> Dictionary:
	var tier_map: Dictionary = BI_CANH_TABLE.get(realm_tier, BI_CANH_TABLE["Hạ Giới"])
	return tier_map.get(island_id, {})

static func get_beast_for_bi_canh(realm_tier: String, island_id: String) -> Dictionary:
	var info := get_bi_canh_info(realm_tier, island_id)
	var bid: String = str(info.get("beast_id", ""))
	if bid.is_empty():
		return {}
	return MOUNT_DB.get(bid, {})

static func get_mount_info(mount_id: String) -> Dictionary:
	return MOUNT_DB.get(mount_id, {})

static func get_mount_stat_bonuses(mount_id: String, level: int = 1, suppression_tier: String = "") -> Dictionary:
	var cfg := get_mount_info(mount_id)
	if cfg.is_empty():
		return {"hp": 0, "mp": 0, "atk": 0, "def": 0, "speed": 0.0}
	var lv: int = clampi(level, 1, 32)
	var bt_tiers: int = int(floor(float(lv - 1) / 4.0))
	var lv_mult: float = 1.0 + float(lv - 1) * 0.08 + float(bt_tiers) * 0.10
	# Nếu vào Bí Cảnh cấp thấp hơn phẩm thú cưỡi -> áp chế chỉ số thú cưỡi tương ứng giới vực!
	var sup_scale: float = 1.0
	if not suppression_tier.is_empty() and suppression_tier != "none":
		var m_tier: String = str(cfg.get("tier", "Hạ Giới"))
		if suppression_tier == "Hạ Giới":
			if m_tier == "Tiên Giới":
				sup_scale = 0.22
			elif m_tier == "Thượng Giới":
				sup_scale = 0.45
		elif suppression_tier == "Thượng Giới":
			if m_tier == "Tiên Giới":
				sup_scale = 0.48
	var mult := lv_mult * sup_scale
	return {
		"hp": int(round(float(cfg.get("bonus_hp", 0)) * mult)),
		"mp": int(round(float(cfg.get("bonus_mp", 0)) * mult)),
		"atk": int(round(float(cfg.get("bonus_atk", 0)) * mult)),
		"def": int(round(float(cfg.get("bonus_def", 0)) * mult)),
		"speed": snappedf(float(cfg.get("bonus_speed", 0.0)) * mult, 0.5),
		"suppression_scale": sup_scale
	}

static func get_tame_rate(realm_tier: String) -> float:
	var rule: Dictionary = REALM_RULES.get(realm_tier, REALM_RULES["Hạ Giới"])
	return float(rule.get("tame_rate", 0.10))

static func get_realm_rule(realm_tier: String) -> Dictionary:
	return REALM_RULES.get(realm_tier, REALM_RULES["Hạ Giới"])

static func get_server_channel_id(island_id: String, realm_tier: String = "Hạ Giới") -> String:
	# 1 Thành Chính duy nhất (không áp chế) + 5 đảo x 3 giới (Hạ/Thượng/Tiên) = 16 kênh.
	# Người chơi cùng đảo VÀ cùng giới vực thì thấy nhau; khác giới thì tách kênh.
	if island_id == "tien_thanh":
		return "tien_thanh_tam_gioi"
	var tier_slug := "ha_gioi"
	if realm_tier == "Thượng Giới":
		tier_slug = "thuong_gioi"
	elif realm_tier == "Tiên Giới":
		tier_slug = "tien_gioi"
	if island_id == "great_island":
		return "dai_dao_5_vung_%s" % tier_slug
	if is_bi_canh_island(island_id):
		return "bicanh_%s_%s" % [island_id, tier_slug]
	if island_id == "boss":
		return "cam_dia_boss_%s" % tier_slug
	return "world_default"
