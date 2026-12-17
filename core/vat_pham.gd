class_name VatPham
extends RefCounted

# ==============================================================================
# HỆ THỐNG ĐỊNH NGHĨA VẬT PHẨM TOÀN CỤC (CENTRALIZED ITEM SYSTEM)
# ==============================================================================

const QUALITY_TIERS: Array[String] = [
	"Hạ phẩm",
	"Trung phẩm",
	"Thượng phẩm",
	"Cực phẩm",
	"Tiên phẩm",
	"Hậu Thiên Linh Bảo",
	"Tiên Thiên Linh Bảo",
	"Thánh Khí"
]

const IMMORTAL_TIER_INDEX: int = 4

const QUALITY_COLORS: Dictionary = {
	"Hạ phẩm": Color.WHITE,
	"Trung phẩm": Color(0.18, 0.8, 0.44),
	"Thượng phẩm": Color(0.2, 0.6, 1.0),
	"Cực phẩm": Color(0.61, 0.35, 0.71),
	"Tiên phẩm": Color(1.0, 0.84, 0.0),
	"Hậu Thiên Linh Bảo": Color(1.0, 0.50, 0.12),
	"Tiên Thiên Linh Bảo": Color(1.0, 0.22, 0.28),
	"Thánh Khí": Color(0.20, 0.98, 0.92)
}

const CRAFT_STAT_SCALES: Dictionary = {
	"Hạ phẩm": 1.0,
	"Trung phẩm": 2.5,
	"Thượng phẩm": 6.0,
	"Cực phẩm": 14.0,
	"Tiên phẩm": 35.0,
	"Hậu Thiên Linh Bảo": 85.0,
	"Tiên Thiên Linh Bảo": 210.0,
	"Thánh Khí": 520.0
}

const REPAIRABLE_TYPES: Array[String] = [
	"Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn"
]

const EQUIP_MAX_DURABILITY: Dictionary = {
	"Hạ phẩm": 100,
	"Trung phẩm": 140,
	"Thượng phẩm": 180,
	"Cực phẩm": 230,
	"Tiên phẩm": 300,
	"Hậu Thiên Linh Bảo": 380,
	"Tiên Thiên Linh Bảo": 480,
	"Thánh Khí": 600
}

const REPAIR_COST_PER_POINT: Dictionary = {
	"Hạ phẩm": 0.15,
	"Trung phẩm": 0.25,
	"Thượng phẩm": 0.50,
	"Cực phẩm": 1.00,
	"Tiên phẩm": 2.00,
	"Hậu Thiên Linh Bảo": 3.50,
	"Tiên Thiên Linh Bảo": 5.50,
	"Thánh Khí": 8.00
}

static func is_repairable_equipment(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	return str(item.get("type", "")) in REPAIRABLE_TYPES

static func get_max_durability_for_quality(quality: String) -> int:
	var norm_q := normalize_quality(quality)
	return int(EQUIP_MAX_DURABILITY.get(norm_q, 100))

static func ensure_durability(item: Dictionary) -> Dictionary:
	if not is_repairable_equipment(item):
		return item
	var default_max: int = get_max_durability_for_quality(str(item.get("quality", "Hạ phẩm")))
	if not item.has("max_durability") or int(item.get("max_durability", 0)) <= 0:
		item["max_durability"] = default_max
	var max_d: int = int(item["max_durability"])
	if not item.has("durability"):
		item["durability"] = max_d
	else:
		item["durability"] = clampi(int(item["durability"]), 0, max_d)
	return item

static func get_durability_ratio(item: Dictionary) -> float:
	if not is_repairable_equipment(item):
		return 1.0
	ensure_durability(item)
	var max_d: int = maxi(1, int(item.get("max_durability", 100)))
	var cur_d: int = clampi(int(item.get("durability", max_d)), 0, max_d)
	return float(cur_d) / float(max_d)

static func get_durability_stat_multiplier(item: Dictionary) -> float:
	if not is_repairable_equipment(item):
		return 1.0
	var ratio: float = get_durability_ratio(item)
	if ratio <= 0.0:
		return 0.0
	if ratio <= 0.20:
		return 0.75
	return 1.0

static func get_repair_cost(item: Dictionary) -> int:
	if not is_repairable_equipment(item):
		return 0
	ensure_durability(item)
	var max_d: int = int(item.get("max_durability", 100))
	var cur_d: int = int(item.get("durability", max_d))
	var missing: int = maxi(0, max_d - cur_d)
	if missing <= 0:
		return 0
	var norm_q := normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var rate: float = float(REPAIR_COST_PER_POINT.get(norm_q, 0.25))
	return maxi(1, int(ceil(float(missing) * rate)))

static func repair_equipment(item: Dictionary) -> void:
	if not is_repairable_equipment(item):
		return
	ensure_durability(item)
	item["durability"] = int(item["max_durability"])

static func _loc_node() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("Loc")
	return null

static func _lt(key: String, args: Array = []) -> String:
	var ln := _loc_node()
	if ln and ln.has_method("t"):
		return str(ln.call("t", key, args))
	return key

static func _ltx(vi_s: String) -> String:
	var ln := _loc_node()
	if ln and ln.has_method("tx"):
		return str(ln.call("tx", vi_s))
	return vi_s

static func format_durability_text(item: Dictionary) -> String:
	if not is_repairable_equipment(item):
		return ""
	ensure_durability(item)
	var cur_d: int = int(item["durability"])
	var max_d: int = int(item["max_durability"])
	var pct: int = int(round(float(cur_d) * 100.0 / float(maxi(1, max_d))))
	if cur_d <= 0:
		return _lt("VP_DURA_BROKEN", [max_d])
	if pct <= 20:
		return _lt("VP_DURA_LOW", [cur_d, max_d, pct])
	return "⚒ %s %d/%d (%d%%)" % [_ltx("Độ bền:"), cur_d, max_d, pct]

const EQUIP_BASE_VALUES: Dictionary = {
	"atk_bonus": 5,
	"hp_bonus": 40,
	"def_bonus": 4,
	"mp_bonus": 30,
	"atk_speed_bonus": 0.05,
	"speed_bonus": 25.0,
	"crit_chance_bonus": 0.015,
	"crit_dmg_bonus": 0.08
}

const TRAN_BAN_BASE_VALUES: Dictionary = {
	"atk_bonus": 4,
	"hp_bonus": 35,
	"def_bonus": 3,
	"mp_bonus": 25,
	"atk_speed_bonus": 0.05,
	"speed_bonus": 20.0,
	"crit_chance_bonus": 0.015,
	"crit_dmg_bonus": 0.08
}

const EQUIP_SUBTYPES_DB: Dictionary = {
	"Pháp Bảo": [
		{"sub_name": "Thanh Vân Kiếm",       "stat": "atk_bonus",         "label": "Tăng ATK (Sát Thương)",      "weapon_base": "Thanh Vân Kiếm"},
		{"sub_name": "Tử Lôi Kiếm",          "stat": "crit_chance_bonus", "label": "Tăng Tỷ Lệ Chí Mạng",        "weapon_base": "Thanh Vân Kiếm"},
		{"sub_name": "Hàn Băng Phất Trần",   "stat": "mp_bonus",          "label": "Tăng MAX_MP (Linh Lực)",     "weapon_base": "Phất Trần"},
		{"sub_name": "Thanh Phong Phất Trần","stat": "atk_speed_bonus",   "label": "Tăng ATK_SPEED (Tốc Đánh)",  "weapon_base": "Phất Trần"},
		{"sub_name": "Xích Huyết Thần Côn",  "stat": "hp_bonus",          "label": "Tăng MAX_HP (Sinh Lực)",     "weapon_base": "Thần Côn"},
		{"sub_name": "Kim Cang Thần Côn",    "stat": "def_bonus",         "label": "Tăng DEF (Phòng Thủ)",       "weapon_base": "Thần Côn"},
		{"sub_name": "Liệt Diễm Thần Búa",   "stat": "crit_dmg_bonus",    "label": "Tăng Sát Thương Chí Mạng",   "weapon_base": "Thần Búa"},
		{"sub_name": "Tinh Hà Thần Búa",     "stat": "speed_bonus",       "label": "Tăng MOVE_SPEED (Tốc Chạy)", "weapon_base": "Thần Búa"}
	],
	"Y Phục": [
		{"sub_name": "Giáp Huyết Long",  "set_name": "Huyết Long",  "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Giáp Kim Long",    "set_name": "Kim Long",    "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Giáp Chu Tước",    "set_name": "Chu Tước",    "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Giáp Huyền Vũ",    "set_name": "Huyền Vũ",    "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Giáp Tử Lôi",      "set_name": "Tử Lôi",      "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Giáp Thanh Phong", "set_name": "Thanh Phong", "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"}
	],
	"Nón Mão": [
		{"sub_name": "Mũ Kim Long",      "set_name": "Kim Long",    "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Mũ Huyết Long",    "set_name": "Huyết Long",  "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Mũ Chu Tước",      "set_name": "Chu Tước",    "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Mũ Huyền Vũ",      "set_name": "Huyền Vũ",    "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Mũ Tử Lôi",        "set_name": "Tử Lôi",      "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Mũ Thanh Phong",   "set_name": "Thanh Phong", "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"}
	],
	"Phụ Kiện": [
		{"sub_name": "Ngọc Bội Huyền Vũ",   "set_name": "Huyền Vũ",    "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Ngọc Bội Huyết Long", "set_name": "Huyết Long",  "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Vòng Tay Chu Tước",   "set_name": "Chu Tước",    "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Ngọc Bội Kim Long",   "set_name": "Kim Long",    "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Vòng Tay Tử Lôi",     "set_name": "Tử Lôi",      "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Vòng Tay Thanh Phong","set_name": "Thanh Phong", "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"}
	],
	"Giày": [
		{"sub_name": "Giày Thanh Phong", "set_name": "Thanh Phong", "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"},
		{"sub_name": "Giày Huyết Long",  "set_name": "Huyết Long",  "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Giày Kim Long",    "set_name": "Kim Long",    "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Giày Chu Tước",    "set_name": "Chu Tước",    "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Giày Huyền Vũ",    "set_name": "Huyền Vũ",    "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Giày Tử Lôi",      "set_name": "Tử Lôi",      "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"}
	],
	"Trận Bàn": [
		{"sub_name": "Sát Thần Trận Bàn",    "stat": "atk_bonus",         "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Bát Hoang Trận Bàn",   "stat": "hp_bonus",          "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Bát Quái Trận Bàn",    "stat": "def_bonus",         "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Tụ Linh Trận Bàn",     "stat": "mp_bonus",          "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Cửu Cung Trận Bàn",    "stat": "atk_speed_bonus",   "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Phong Sương Trận Bàn", "stat": "speed_bonus",       "label": "Tăng MOVE_SPEED (Tốc Chạy)"},
		{"sub_name": "Thiên Cơ Trận Bàn",    "stat": "crit_chance_bonus", "label": "Tăng Tỷ Lệ Chí Mạng"},
		{"sub_name": "Tru Tiên Trận Bàn",    "stat": "crit_dmg_bonus",    "label": "Tăng Sát Thương Chí Mạng"}
	]
}

# 12 Mảnh Thiên Đạo (rơi từ 12 Vương Thú Tam Giới — thu thập đủ để chấn hưng Thiên Đạo Đỉnh!)
const THIEN_DAO_SHARDS_DB: Array[Dictionary] = [
	{"id": "shard_01", "idx": 1,  "name": "Mảnh Thiên Đạo · Thanh Phong", "realm": "Hạ Giới",     "island": "plains", "quality": "Cực phẩm",            "icon": "res://Assets/items/thien_dao_shard_01.png", "lore": "Kết tinh phong linh cổ sơ từ Đồng Bằng Hạ Giới, ẩn chứa đạo vận Ngự Phong."},
	{"id": "shard_02", "idx": 2,  "name": "Mảnh Thiên Đạo · Hậu Thổ",     "realm": "Hạ Giới",     "island": "forest", "quality": "Cực phẩm",            "icon": "res://Assets/items/thien_dao_shard_02.png", "lore": "Kết tinh linh mộc và đại địa từ Cổ Lâm Hạ Giới, trầm hậu bất động."},
	{"id": "shard_03", "idx": 3,  "name": "Mảnh Thiên Đạo · Xích Sa",     "realm": "Hạ Giới",     "island": "desert", "quality": "Cực phẩm",            "icon": "res://Assets/items/thien_dao_shard_03.png", "lore": "Kết tinh hỏa sa chước nhiệt từ Sa Mạc Hạ Giới, đốt cháy vạn vật."},
	{"id": "shard_04", "idx": 4,  "name": "Mảnh Thiên Đạo · Huyền Thủy",  "realm": "Hạ Giới",     "island": "swamp",  "quality": "Cực phẩm",            "icon": "res://Assets/items/thien_dao_shard_04.png", "lore": "Kết tinh u thủy ngàn năm từ Đầm Lầy Hạ Giới, nhu hòa mà sắc bén."},
	{"id": "shard_05", "idx": 5,  "name": "Mảnh Thiên Đạo · Lôi Đình",    "realm": "Thượng Giới", "island": "plains", "quality": "Tiên phẩm",           "icon": "res://Assets/items/thien_dao_shard_05.png", "lore": "Mảnh thiên lôi Thượng Giới, ẩn chứa uy áp thiên phạt đánh tan ma khí."},
	{"id": "shard_06", "idx": 6,  "name": "Mảnh Thiên Đạo · Băng Phách",  "realm": "Thượng Giới", "island": "forest", "quality": "Tiên phẩm",           "icon": "res://Assets/items/thien_dao_shard_06.png", "lore": "Tinh phách hàn băng vạn năm Thượng Giới, đóng băng cả thần thức."},
	{"id": "shard_07", "idx": 7,  "name": "Mảnh Thiên Đạo · Liệt Diễm",   "realm": "Thượng Giới", "island": "desert", "quality": "Tiên phẩm",           "icon": "res://Assets/items/thien_dao_shard_07.png", "lore": "Chân hỏa Thái Dương Thượng Giới, tinh luyện vạn bảo thành Tiên Khí."},
	{"id": "shard_08", "idx": 8,  "name": "Mảnh Thiên Đạo · Hư Không",    "realm": "Thượng Giới", "island": "swamp",  "quality": "Hậu Thiên Linh Bảo",  "icon": "res://Assets/items/thien_dao_shard_08.png", "lore": "Khe nứt không gian Thượng Giới, chứa đựng pháp tắc xuyên giới."},
	{"id": "shard_09", "idx": 9,  "name": "Mảnh Thiên Đạo · Kim Cang",    "realm": "Tiên Giới",   "island": "plains", "quality": "Tiên Thiên Linh Bảo", "icon": "res://Assets/items/thien_dao_shard_09.png", "lore": "Thần vận bất hoại của Tiên Giới, vạn kiếp bất ma."},
	{"id": "shard_10", "idx": 10, "name": "Mảnh Thiên Đạo · Sinh Mệnh",   "realm": "Tiên Giới",   "island": "forest", "quality": "Tiên Thiên Linh Bảo", "icon": "res://Assets/items/thien_dao_shard_10.png", "lore": "Cội nguồn sinh cơ Tiên Giới, tái tạo huyết mạch vạn linh."},
	{"id": "shard_11", "idx": 11, "name": "Mảnh Thiên Đạo · Thời Gian",   "realm": "Tiên Giới",   "island": "desert", "quality": "Thánh Khí",           "icon": "res://Assets/items/thien_dao_shard_11.png", "lore": "Sợi quang âm lưu chuyển của Tiên Giới, thoáng chốc nghìn năm."},
	{"id": "shard_12", "idx": 12, "name": "Mảnh Thiên Đạo · Hỗn Độn",     "realm": "Tiên Giới",   "island": "swamp",  "quality": "Thánh Khí",           "icon": "res://Assets/items/thien_dao_shard_12.png", "lore": "Mảnh bản nguyên tối thượng của Thiên Đạo Đỉnh — hợp nhất 12 mảnh để chứng Thánh!"}
]

const WORN_EQUIP_SLOTS: Array[String] = ["Pháp Bảo", "Nón Mão", "Y Phục", "Phụ Kiện", "Giày"]
const HEAVY_ARMOR_STATS: Array[String] = ["hp_bonus", "mp_bonus", "def_bonus"]
const LIGHT_ARMOR_STATS: Array[String] = ["atk_speed_bonus", "speed_bonus", "atk_bonus"]

const PHAP_BAO_WEAPON_CLASSES: Dictionary = {
	"Thanh Vân Kiếm": ["Kiếm Tu", "Luyện Đan", "Trận Pháp"],
	"Phất Trần": ["Pháp Tu"],
	"Thần Côn": ["Thể Tu"],
	"Thần Búa": ["Luyện Khí"],
}

const PHAP_BAO_WEAPON_GLBS: Dictionary = {
	"Thanh Vân Kiếm": "res://assets_3d/thanh_van_kiem.glb",
	"Phất Trần": "res://assets_3d/phat_tran.glb",
	"Thần Côn": "res://assets_3d/than_con.glb",
	"Thần Búa": "res://assets_3d/than_bua.glb",
}

const PHAP_BAO_WEAPON_SCENES: Dictionary = {
	"Thanh Vân Kiếm": "res://player/thanh_van_kiem_weapon.tscn",
	"Phất Trần": "res://player/phat_tran_weapon.tscn",
	"Thần Côn": "res://player/than_con_weapon.tscn",
	"Thần Búa": "res://player/than_bua_weapon.tscn",
}

const PHAP_BAO_WEAPON_ICONS: Dictionary = {
	"Thanh Vân Kiếm": "res://Assets/icons_3d/wp_thanh_van_kiem.png",
	"Phất Trần": "res://Assets/icons_3d/wp_phat_tran.png",
	"Thần Côn": "res://Assets/icons_3d/wp_than_con.png",
	"Thần Búa": "res://Assets/icons_3d/wp_than_bua.png",
}

# Bảng phối màu phân tầng đồng nhất 3 chặng (Rơi đất <-> Kho đồ/Icon <-> Mặc trên người 3D)
# - tint:   Màu giáp chính / vải chính (giữ trọn khối & độ sâu bóng)
# - sub:    Màu lớp lót / dây đai / khe hở (tối hơn để tách mảng giáp rõ ràng, không bị bệt 1 màu)
# - accent: Màu viền kim loại / hoa văn chạm khắc (tách lớp ánh kim rõ nét)
const VARIANT_PALETTES: Dictionary = {
	# --- SLOT 1: PHÁP BẢO (4 vũ khí nền x 2 phối màu đặc trưng cao cấp) ---
	"Pháp Bảo|atk_bonus":         {"name": "Bạch Kim Thanh Vân",   "tint": Color(0.90, 0.96, 1.00), "sub": Color(0.11, 0.20, 0.36), "accent": Color(0.24, 0.92, 1.00), "metal": 0.24, "rough": 0.80},
	"Pháp Bảo|crit_chance_bonus": {"name": "Tử Lôi Phá Quân",      "tint": Color(0.64, 0.26, 0.98), "sub": Color(0.14, 0.07, 0.24), "accent": Color(1.00, 0.82, 0.26), "metal": 0.28, "rough": 0.78},
	"Pháp Bảo|mp_bonus":          {"name": "Hàn Băng Linh Trần",   "tint": Color(0.22, 0.78, 1.00), "sub": Color(0.07, 0.19, 0.36), "accent": Color(0.90, 0.98, 1.00), "metal": 0.18, "rough": 0.82},
	"Pháp Bảo|atk_speed_bonus":   {"name": "Thanh Phong Bích Trần", "tint": Color(0.14, 0.86, 0.58), "sub": Color(0.06, 0.22, 0.18), "accent": Color(1.00, 0.86, 0.30), "metal": 0.20, "rough": 0.82},
	"Pháp Bảo|hp_bonus":          {"name": "Xích Huyết Thần Côn",  "tint": Color(0.88, 0.16, 0.18), "sub": Color(0.18, 0.05, 0.08), "accent": Color(1.00, 0.80, 0.24), "metal": 0.26, "rough": 0.78},
	"Pháp Bảo|def_bonus":         {"name": "Hoàng Kim Kim Cang",   "tint": Color(0.98, 0.76, 0.18), "sub": Color(0.22, 0.12, 0.06), "accent": Color(1.00, 0.93, 0.54), "metal": 0.34, "rough": 0.72},
	"Pháp Bảo|crit_dmg_bonus":    {"name": "Liệt Diễm Thần Búa",   "tint": Color(0.98, 0.34, 0.10), "sub": Color(0.20, 0.07, 0.06), "accent": Color(1.00, 0.84, 0.24), "metal": 0.28, "rough": 0.76},
	"Pháp Bảo|speed_bonus":       {"name": "Lưu Ly Tinh Hà Búa",   "tint": Color(0.22, 0.54, 0.98), "sub": Color(0.08, 0.13, 0.30), "accent": Color(0.68, 0.94, 1.00), "metal": 0.26, "rough": 0.78},

	# --- SLOT 2: NÓN MÃO (Giáp Nặng: hp/mp/def | Giáp Nhẹ: atk_speed/speed/atk) ---
	"Nón Mão|def_bonus":          {"name": "Huyền Thiết Kim Khôi", "tint": Color(0.24, 0.28, 0.36), "sub": Color(0.10, 0.11, 0.16), "accent": Color(1.00, 0.82, 0.26), "metal": 0.30, "rough": 0.76},
	"Nón Mão|hp_bonus":           {"name": "Xích Huyết Chiến Khôi","tint": Color(0.84, 0.14, 0.18), "sub": Color(0.18, 0.06, 0.09), "accent": Color(1.00, 0.82, 0.28), "metal": 0.24, "rough": 0.78},
	"Nón Mão|mp_bonus":           {"name": "Hàn Lam Huyền Khôi",   "tint": Color(0.18, 0.56, 0.96), "sub": Color(0.07, 0.14, 0.30), "accent": Color(0.82, 0.95, 1.00), "metal": 0.24, "rough": 0.78},
	"Nón Mão|atk_bonus":          {"name": "Hỏa Diễm Kim Quan",    "tint": Color(0.95, 0.36, 0.12), "sub": Color(0.20, 0.08, 0.06), "accent": Color(1.00, 0.86, 0.28), "metal": 0.26, "rough": 0.76},
	"Nón Mão|atk_speed_bonus":    {"name": "Tử Lôi Linh Quan",     "tint": Color(0.58, 0.24, 0.94), "sub": Color(0.14, 0.07, 0.24), "accent": Color(0.98, 0.82, 0.34), "metal": 0.24, "rough": 0.78},
	"Nón Mão|speed_bonus":        {"name": "Thanh Phong Bích Quan","tint": Color(0.14, 0.78, 0.56), "sub": Color(0.06, 0.20, 0.17), "accent": Color(0.98, 0.88, 0.36), "metal": 0.20, "rough": 0.80},

	# --- SLOT 3: Y PHỤC (Giáp Nặng: hp/mp/def | Giáp Nhẹ: atk_speed/speed/atk) ---
	"Y Phục|def_bonus":           {"name": "Hắc Kim Trọng Giáp",   "tint": Color(0.20, 0.24, 0.32), "sub": Color(0.28, 0.07, 0.10), "accent": Color(1.00, 0.82, 0.26), "metal": 0.30, "rough": 0.76},
	"Y Phục|hp_bonus":            {"name": "Chu Sa Hoàng Kim Giáp","tint": Color(0.82, 0.14, 0.16), "sub": Color(0.16, 0.06, 0.08), "accent": Color(1.00, 0.82, 0.28), "metal": 0.24, "rough": 0.78},
	"Y Phục|mp_bonus":            {"name": "Thiên Lam Vương Giáp", "tint": Color(0.16, 0.52, 0.94), "sub": Color(0.07, 0.14, 0.28), "accent": Color(0.84, 0.96, 1.00), "metal": 0.24, "rough": 0.78},
	"Y Phục|atk_bonus":           {"name": "Tử Điện Chiến Y",      "tint": Color(0.56, 0.22, 0.92), "sub": Color(0.13, 0.07, 0.24), "accent": Color(1.00, 0.82, 0.32), "metal": 0.22, "rough": 0.80},
	"Y Phục|atk_speed_bonus":     {"name": "Bích Ngọc Thanh Y",    "tint": Color(0.12, 0.76, 0.54), "sub": Color(0.06, 0.20, 0.17), "accent": Color(0.98, 0.86, 0.34), "metal": 0.18, "rough": 0.82},
	"Y Phục|speed_bonus":         {"name": "Lưu Ly Thủy Thần Y",   "tint": Color(0.18, 0.72, 0.94), "sub": Color(0.08, 0.18, 0.32), "accent": Color(0.92, 0.97, 1.00), "metal": 0.18, "rough": 0.82},

	# --- SLOT 4: PHỤ KIỆN (ngoc_boi.glb: mp/hp | vong_tay.glb: atk_speed/speed/atk/def) ---
	"Phụ Kiện|mp_bonus":          {"name": "Thanh Bích Linh Ngọc Bội", "tint": Color(0.14, 0.86, 0.72), "sub": Color(0.76, 0.14, 0.20), "accent": Color(1.00, 0.86, 0.34), "metal": 0.18, "rough": 0.68},
	"Phụ Kiện|hp_bonus":          {"name": "Huyết Ngọc Hộ Tâm Bội",    "tint": Color(0.92, 0.16, 0.24), "sub": Color(0.24, 0.05, 0.09), "accent": Color(1.00, 0.84, 0.30), "metal": 0.20, "rough": 0.68},
	"Phụ Kiện|atk_speed_bonus":   {"name": "Tử Quang Linh Hoàn",       "tint": Color(0.66, 0.26, 0.98), "sub": Color(0.16, 0.08, 0.28), "accent": Color(1.00, 0.84, 0.36), "metal": 0.26, "rough": 0.66},
	"Phụ Kiện|speed_bonus":       {"name": "Phong Vân Tật Hoàn",       "tint": Color(0.20, 0.78, 1.00), "sub": Color(0.08, 0.20, 0.34), "accent": Color(0.90, 0.97, 1.00), "metal": 0.24, "rough": 0.68},
	"Phụ Kiện|atk_bonus":         {"name": "Xích Diễm Chiến Hoàn",     "tint": Color(0.98, 0.34, 0.12), "sub": Color(0.24, 0.08, 0.06), "accent": Color(1.00, 0.84, 0.28), "metal": 0.28, "rough": 0.66},
	"Phụ Kiện|def_bonus":         {"name": "Hoàng Kim Hộ Thể Hoàn",    "tint": Color(0.98, 0.76, 0.20), "sub": Color(0.24, 0.14, 0.06), "accent": Color(1.00, 0.94, 0.56), "metal": 0.34, "rough": 0.64},

	# --- SLOT 5: GIÀY (Giáp Nặng: hp/mp/def | Giáp Nhẹ: atk_speed/speed/atk) ---
	"Giày|def_bonus":             {"name": "Huyền Thiết Chiến Ngoa",   "tint": Color(0.24, 0.28, 0.35), "sub": Color(0.10, 0.11, 0.15), "accent": Color(1.00, 0.82, 0.26), "metal": 0.28, "rough": 0.78},
	"Giày|hp_bonus":              {"name": "Xích Kim Trọng Ngoa",      "tint": Color(0.84, 0.15, 0.18), "sub": Color(0.18, 0.06, 0.08), "accent": Color(1.00, 0.82, 0.28), "metal": 0.24, "rough": 0.78},
	"Giày|mp_bonus":              {"name": "Hàn Băng Linh Ngoa",       "tint": Color(0.18, 0.56, 0.96), "sub": Color(0.08, 0.15, 0.30), "accent": Color(0.84, 0.96, 1.00), "metal": 0.22, "rough": 0.78},
	"Giày|speed_bonus":           {"name": "Thanh Phong Thần Hành Ngoa","tint": Color(0.14, 0.80, 0.56), "sub": Color(0.06, 0.20, 0.17), "accent": Color(0.98, 0.88, 0.36), "metal": 0.18, "rough": 0.80},
	"Giày|atk_bonus":             {"name": "Hỏa Liệt Phá Cực Ngoa",    "tint": Color(0.95, 0.36, 0.12), "sub": Color(0.20, 0.08, 0.06), "accent": Color(1.00, 0.84, 0.28), "metal": 0.22, "rough": 0.78},
	"Giày|atk_speed_bonus":       {"name": "Tử Lôi Tật Ngoa",          "tint": Color(0.58, 0.24, 0.94), "sub": Color(0.14, 0.08, 0.24), "accent": Color(0.98, 0.82, 0.34), "metal": 0.22, "rough": 0.78},

	# --- SLOT 6: TRẬN BÀN (8 biến thể chỉ số đồng bộ phối màu riêng) ---
	"Trận Bàn|atk_bonus":         {"name": "Sát Thần Huyết Trận",   "tint": Color(0.92, 0.18, 0.20), "sub": Color(0.18, 0.06, 0.08), "accent": Color(1.00, 0.82, 0.28), "metal": 0.26, "rough": 0.74},
	"Trận Bàn|hp_bonus":          {"name": "Bát Hoang Sinh Mệnh",   "tint": Color(0.16, 0.84, 0.46), "sub": Color(0.06, 0.20, 0.12), "accent": Color(1.00, 0.88, 0.36), "metal": 0.22, "rough": 0.76},
	"Trận Bàn|def_bonus":         {"name": "Bát Quái Kim Cang",     "tint": Color(0.98, 0.76, 0.20), "sub": Color(0.22, 0.13, 0.06), "accent": Color(1.00, 0.94, 0.56), "metal": 0.32, "rough": 0.72},
	"Trận Bàn|mp_bonus":          {"name": "Tụ Linh Thiên Hà",      "tint": Color(0.18, 0.66, 1.00), "sub": Color(0.07, 0.16, 0.32), "accent": Color(0.88, 0.97, 1.00), "metal": 0.24, "rough": 0.74},
	"Trận Bàn|atk_speed_bonus":   {"name": "Cửu Cung Tử Điện",      "tint": Color(0.66, 0.26, 0.98), "sub": Color(0.14, 0.07, 0.26), "accent": Color(1.00, 0.84, 0.34), "metal": 0.24, "rough": 0.74},
	"Trận Bàn|speed_bonus":       {"name": "Phong Sương Bích Trận", "tint": Color(0.14, 0.86, 0.78), "sub": Color(0.06, 0.20, 0.22), "accent": Color(0.92, 0.98, 1.00), "metal": 0.22, "rough": 0.76},
	"Trận Bàn|crit_chance_bonus": {"name": "Thiên Cơ Tinh Tú",      "tint": Color(0.32, 0.48, 1.00), "sub": Color(0.09, 0.12, 0.30), "accent": Color(1.00, 0.88, 0.34), "metal": 0.26, "rough": 0.72},
	"Trận Bàn|crit_dmg_bonus":    {"name": "Tru Tiên Liệt Diễm",    "tint": Color(1.00, 0.40, 0.10), "sub": Color(0.22, 0.08, 0.06), "accent": Color(1.00, 0.86, 0.26), "metal": 0.28, "rough": 0.72},

	# --- SLOT 7: CÔNG PHÁP (6 biến thể thuộc tính chuyên tu riêng) ---
	"Công Pháp|hp_bonus":         {"name": "Huyết Long Luyện Thể",  "tint": Color(0.92, 0.18, 0.20), "sub": Color(0.20, 0.06, 0.08), "accent": Color(1.00, 0.84, 0.28), "metal": 0.20, "rough": 0.74},
	"Công Pháp|atk_bonus":        {"name": "Tru Tiên Kiếm Ý",       "tint": Color(0.90, 0.96, 1.00), "sub": Color(0.12, 0.20, 0.36), "accent": Color(0.28, 0.92, 1.00), "metal": 0.24, "rough": 0.74},
	"Công Pháp|def_bonus":        {"name": "Kim Cang Huyền Giáp",   "tint": Color(0.98, 0.78, 0.22), "sub": Color(0.22, 0.14, 0.06), "accent": Color(1.00, 0.94, 0.54), "metal": 0.28, "rough": 0.72},
	"Công Pháp|mp_bonus":         {"name": "Thái Thanh Tụ Linh",    "tint": Color(0.18, 0.68, 1.00), "sub": Color(0.07, 0.16, 0.32), "accent": Color(0.88, 0.97, 1.00), "metal": 0.20, "rough": 0.74},
	"Công Pháp|speed_bonus":      {"name": "Ngự Phong Thần Hành",   "tint": Color(0.14, 0.86, 0.58), "sub": Color(0.06, 0.20, 0.16), "accent": Color(1.00, 0.88, 0.36), "metal": 0.18, "rough": 0.76},
	"Công Pháp|exp_regen":        {"name": "Hỗn Độn Ngộ Đạo",       "tint": Color(0.68, 0.28, 1.00), "sub": Color(0.15, 0.07, 0.26), "accent": Color(1.00, 0.86, 0.32), "metal": 0.22, "rough": 0.72},
}

static var _tinted_icon_cache: Dictionary = {}

const PILL_SUBTYPES_DB: Array[Dictionary] = [
	{"sub_name": "Tụ Nguyên Đan",  "stat": "hp_restore",       "label": "Hồi Sinh Lực (HP) & Tăng Tu Vi"},
	{"sub_name": "Bổ Linh Đan",    "stat": "mp_restore",       "label": "Hồi Linh Lực (MP) & Tăng Tu Vi"},
	{"sub_name": "Cuồng Lực Đan",  "stat": "perm_atk",         "label": "Tăng vĩnh viễn ATK (Sát Thương)"},
	{"sub_name": "Kim Cang Đan",   "stat": "perm_def",         "label": "Tăng vĩnh viễn DEF (Phòng Thủ)"},
	{"sub_name": "Tụ Khí Đan",     "stat": "perm_atk_speed",   "label": "Tăng vĩnh viễn ATK_SPEED (Tốc Đánh)"},
	{"sub_name": "Thần Hành Đan",  "stat": "perm_speed",       "label": "Tăng vĩnh viễn MOVE_SPEED (Tốc Chạy)"},
	{"sub_name": "Bạo Kích Đan",   "stat": "temp_crit_chance", "label": "Tăng tạm thời % Chí Mạng (hết giờ suy yếu 120s)"},
	{"sub_name": "Cuồng Bạo Đan",  "stat": "temp_crit_dmg",    "label": "Tăng tạm thời % ST Chí Mạng (hết giờ suy yếu 120s)"}
]

const PILL_EXP_MAP: Dictionary = {
	"Hạ phẩm": 50,
	"Trung phẩm": 150,
	"Thượng phẩm": 450,
	"Cực phẩm": 1200,
	"Tiên phẩm": 4000,
	"Hậu Thiên Linh Bảo": 12000,
	"Tiên Thiên Linh Bảo": 36000,
	"Thánh Khí": 100000
}

const PILL_BASE_VALUES: Dictionary = {
	"hp_restore": 35,
	"mp_restore": 30,
	"perm_atk": 1,
	"perm_def": 1,
	"perm_atk_speed": 0.02,
	"perm_speed": 5.0,
	"temp_crit_chance": 0.06,
	"temp_crit_dmg": 0.25
}

const CONG_PHAP_SUBTYPES_DB: Array[Dictionary] = [
	{"id": "luyen_the",  "sub_name": "Huyết Long", "stat": "hp_bonus",    "label": "Chuyên Sinh Lực (MAX_HP & Hồi HP)"},
	{"id": "kiem_y",     "sub_name": "Tru Tiên",   "stat": "atk_bonus",   "label": "Chuyên Sát Thương (ATK & Chí Mạng)"},
	{"id": "huyen_giap", "sub_name": "Kim Cang",   "stat": "def_bonus",   "label": "Chuyên Phòng Thủ (DEF & Hộ Thể)"},
	{"id": "tu_linh",    "sub_name": "Thái Thanh", "stat": "mp_bonus",    "label": "Chuyên Linh Lực (MAX_MP & Hồi MP)"},
	{"id": "than_hanh",  "sub_name": "Ngự Phong",  "stat": "speed_bonus", "label": "Chuyên Thân Pháp (Tốc Chạy & Tốc Đánh)"},
	{"id": "ngo_dao",    "sub_name": "Hỗn Độn",    "stat": "exp_regen",   "label": "Chuyên Ngộ Đạo (+55% Tu Vi Tọa Thiền)"},
]

const CONG_PHAP_NAMES_BY_QUALITY: Dictionary = {
	"Hạ phẩm": ["Khí Cảm Quyết", "Dưỡng Khí Kinh", "Quy Nguyên Quyết", "Tụ Linh Pháp"],
	"Trung phẩm": ["Quy Nguyên Kinh", "Ngũ Hành Chân Quyết", "Bồi Nguyên Điển", "Thanh Tâm Quyết"],
	"Thượng phẩm": ["Hỗn Nguyên Công", "Tử Hà Tâm Pháp", "Huyền Minh Quyết", "Hóa Nguyên Chân Kinh"],
	"Cực phẩm": ["Thuần Dương Điển", "Cửu Chuyển Huyền Công", "Thiên Cương Bí Điển", "Thái Cực Chân Quyết"],
	"Tiên phẩm": ["Thái Thanh Tâm Pháp", "Bát Hoang Thần Quyết", "Thái Cổ Thần Quyết", "Hư Không Tiên Kinh"],
	"Hậu Thiên Linh Bảo": ["Vạn Kiếp Bất Diệt Kinh", "Hư Không Đại Diễn Điển", "Chân Vũ Thần Điển", "Cửu U Linh Bảo Điển"],
	"Tiên Thiên Linh Bảo": ["Chu Thiên Tinh Đẩu Quyết", "Hỗn Độn Tiên Thiên Điển", "Vạn Hóa Thần Quyết", "Vô Thượng Tiên Quyết"],
	"Thánh Khí": ["Hồng Mông Khai Thiên Điển", "Thái Sơ Vô Thượng Kinh", "Hỗn Độn Bất Diệt Thánh Điển", "Chư Thiên Vạn Đạo Quyết"]
}

const SHOP_ITEMS: Array[Dictionary] = [
	{"tab": "Hạ Giới", "min_realm": 0, "cost": 25, "desc": "Hồi 87 HP & +150 Tu Vi.", "item": {"type": "Đan Dược", "name": "Trung phẩm Tụ Nguyên Đan", "quality": "Trung phẩm", "exp_gain": 150, "stat_label": "Hồi 87 HP & +150 EXP", "hp_restore": 87.5}},
	{"tab": "Hạ Giới", "min_realm": 0, "cost": 25, "desc": "Hồi 75 MP & +150 Tu Vi.", "item": {"type": "Đan Dược", "name": "Trung phẩm Bổ Linh Đan", "quality": "Trung phẩm", "exp_gain": 150, "stat_label": "Hồi 75 MP & +150 EXP", "mp_restore": 75.0}},
	{"tab": "Hạ Giới", "min_realm": 0, "cost": 80, "desc": "Tăng vĩnh viễn +6 ATK.", "item": {"type": "Đan Dược", "name": "Thượng phẩm Cuồng Lực Đan", "quality": "Thượng phẩm", "exp_gain": 450, "stat_label": "+6 ATK Vĩnh Viễn | +450 EXP", "perm_atk": 6.0}},
	{"tab": "Hạ Giới", "min_realm": 0, "cost": 110, "desc": "Pháp bảo Hạ Giới (+30 ATK).", "item": {"type": "Pháp Bảo", "name": "Thượng phẩm Thanh Vân Kiếm", "quality": "Thượng phẩm", "stat_type": "atk_bonus", "stat_label": "+30 ATK", "atk_bonus": 30.0}},

	{"tab": "Thượng Giới", "min_realm": 5, "cost": 300, "desc": "Tăng vĩnh viễn +14 ATK.", "item": {"type": "Đan Dược", "name": "Cực phẩm Cuồng Lực Đan", "quality": "Cực phẩm", "exp_gain": 1200, "stat_label": "+14 ATK Vĩnh Viễn | +1200 EXP", "perm_atk": 14.0}},
	{"tab": "Thượng Giới", "min_realm": 5, "cost": 500, "desc": "Chiến giáp bộ Huyết Long (+560 MAX_HP).", "item": {"type": "Y Phục", "name": "Cực phẩm Giáp Huyết Long", "quality": "Cực phẩm", "stat_type": "hp_bonus", "stat_label": "+560 HP", "hp_bonus": 560.0}},
	{"tab": "Thượng Giới", "min_realm": 5, "cost": 600, "desc": "Trận bàn cường hóa (+56 ATK).", "item": {"type": "Trận Bàn", "name": "Cực phẩm Sát Thần Trận Bàn", "quality": "Cực phẩm", "stat_type": "atk_bonus", "stat_label": "+56 ATK", "atk_bonus": 56.0}},
	{"tab": "Thượng Giới", "min_realm": 5, "cost": 1000, "desc": "Nguyên liệu Boss hợp luyện Tiên Phẩm!", "item": {"type": "Nguyên Liệu Boss", "name": "Tiên phẩm Yêu Hoàng Nội Đan", "quality": "Tiên phẩm", "stat_label": "Nguyên liệu Boss dùng hợp luyện bậc Tiên Phẩm+"}},

	{"tab": "Tiên Giới", "min_realm": 10, "cost": 2000, "desc": "Tiên đan tăng vĩnh viễn +35 ATK.", "item": {"type": "Đan Dược", "name": "Tiên phẩm Cuồng Lực Đan", "quality": "Tiên phẩm", "exp_gain": 4000, "stat_label": "+35 ATK Vĩnh Viễn | +4000 EXP", "perm_atk": 35.0}},
	{"tab": "Tiên Giới", "min_realm": 10, "cost": 5000, "desc": "Linh bảo Tiên Giới (+425 ATK).", "item": {"type": "Pháp Bảo", "name": "Hậu Thiên Linh Bảo Thanh Vân Kiếm", "quality": "Hậu Thiên Linh Bảo", "stat_type": "atk_bonus", "stat_label": "+425 ATK", "atk_bonus": 425.0}},
	{"tab": "Tiên Giới", "min_realm": 10, "cost": 10000, "desc": "Tinh huyết Thần Thú rèn Thánh Khí!", "item": {"type": "Nguyên Liệu Boss", "name": "Tiên Thiên Linh Bảo Chân Long Tinh Huyết", "quality": "Tiên Thiên Linh Bảo", "stat_label": "Nguyên liệu Boss đỉnh cấp rèn Linh Bảo & Thánh Khí"}}
]

# ==============================================================================
# HÀM XỬ LÝ PHẨM CẤP & HIỂN THỊ STAT
# ==============================================================================

static func normalize_quality(q: String) -> String:
	var clean := q.strip_edges()
	if clean == "Pháp Khí":
		return "Tiên phẩm"
	if clean in QUALITY_TIERS:
		return clean
	return "Hạ phẩm"

static func get_quality_color(q: String) -> Color:
	var norm := normalize_quality(q)
	return QUALITY_COLORS.get(norm, Color.WHITE)

const REALM_TIER_MAX_QUALITY: Dictionary = {
	"Hạ Giới": "Cực phẩm",
	"Thượng Giới": "Hậu Thiên Linh Bảo",
	"Tiên Giới": "Thánh Khí"
}

static func _get_active_realm_suppression() -> String:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var g = (ml as SceneTree).root.get_node_or_null("Global")
		if g and "active_realm_suppression" in g:
			var r := str(g.get("active_realm_suppression"))
			if not r.is_empty():
				return r
	return "Tiên Giới"

static func clamp_quality_to_realm(quality: String, realm: String) -> String:
	var q_clean := normalize_quality(quality)
	var realm_key := realm.strip_edges()
	if realm_key.is_empty() or not REALM_TIER_MAX_QUALITY.has(realm_key):
		realm_key = _get_active_realm_suppression()
	var max_q: String = REALM_TIER_MAX_QUALITY.get(realm_key, "Thánh Khí")
	var q_idx := QUALITY_TIERS.find(q_clean)
	var max_idx := QUALITY_TIERS.find(max_q)
	if q_idx == -1: return "Hạ phẩm"
	if max_idx != -1 and q_idx > max_idx:
		return max_q
	return q_clean

static func format_stat_piece(stat_key: String, val: float) -> String:
	match stat_key:
		"atk_bonus":
			return "+%d ATK" % int(round(val))
		"hp_bonus":
			return "+%d MAX_HP" % int(round(val))
		"def_bonus":
			return "+%d DEF" % int(round(val))
		"mp_bonus":
			return "+%d MAX_MP" % int(round(val))
		"atk_speed_bonus":
			return "+%.2f Tốc Đánh" % snappedf(val, 0.01)
		"speed_bonus":
			return "+%d Tốc Chạy" % int(round(val))
		"crit_chance_bonus":
			return "+%.1f%% Chí Mạng" % snappedf(val * 100.0, 0.1)
		"crit_dmg_bonus":
			return "+%.0f%% ST Chí Mạng" % snappedf(val * 100.0, 1.0)
		"armor_pierce_bonus":
			return "+%.0f%% Xuyên Giáp" % snappedf(val * 100.0, 1.0)
	return ""

static func calc_crit_stat_value(stat_key: String, base_val: float, norm_q: String, scale_factor: float = 1.0) -> float:
	var q_idx: int = maxi(0, QUALITY_TIERS.find(norm_q))
	if stat_key == "crit_chance_bonus":
		var raw_c: float = base_val * (1.0 + float(q_idx) * 0.65) * scale_factor
		return snappedf(clampf(raw_c, 0.005, 0.16), 0.005)
	elif stat_key == "crit_dmg_bonus":
		var raw_d: float = base_val * (1.0 + float(q_idx) * 0.55) * scale_factor
		return snappedf(clampf(raw_d, 0.04, 0.85), 0.005)
	elif stat_key == "atk_speed_bonus":
		var raw_as: float = base_val * (1.0 + float(q_idx) * 0.45) * scale_factor
		return snappedf(clampf(raw_as, 0.01, 0.30), 0.005)
	elif stat_key == "speed_bonus":
		var raw_sp: float = base_val * (1.0 + float(q_idx) * 0.35) * scale_factor
		return float(int(round(clampf(raw_sp, 10.0, 120.0))))
	return snappedf(base_val * CRAFT_STAT_SCALES.get(norm_q, 1.0) * scale_factor, 0.005)

# ==============================================================================
# HÀM KHỞI TẠO VẬT PHẨM (FACTORY METHODS)
# ==============================================================================

static func create_equipment(category: String, quality: String, sub_override: Dictionary = {}, is_boss_relic: bool = false, boss_title: String = "") -> Dictionary:
	var norm_q: String = normalize_quality(quality)
	var chosen_cat: String = category if EQUIP_SUBTYPES_DB.has(category) else "Pháp Bảo"
	var sub_list: Array = EQUIP_SUBTYPES_DB[chosen_cat]
	var sub: Dictionary = sub_override if (not sub_override.is_empty() and sub_override.has("stat")) else sub_list[randi() % sub_list.size()]
	if not sub_override.is_empty() and not sub_override.has("stat"):
		# Hỗ trợ override cục bộ (vd: {"required_class": "Kiếm Tu"}) mà không lỗi thiếu khóa "stat"
		var req_cls: String = str(sub_override.get("required_class", ""))
		var matched_sub: Dictionary = {}
		if not req_cls.is_empty():
			for cand in sub_list:
				if str(cand.get("required_class", "")) == req_cls or str(cand.get("class_req", "")) == req_cls:
					matched_sub = (cand as Dictionary).duplicate(true)
					break
		sub = matched_sub if not matched_sub.is_empty() else (sub as Dictionary).duplicate(true)
		for k in sub_override.keys():
			sub[k] = sub_override[k]

	var mult: float = float(CRAFT_STAT_SCALES.get(norm_q, 1.0))
	var relic_scale: float = 1.25 if is_boss_relic else 1.0
	mult *= relic_scale

	var base_map: Dictionary = TRAN_BAN_BASE_VALUES if chosen_cat == "Trận Bàn" else EQUIP_BASE_VALUES
	var stat_key: String = str(sub["stat"])

	var final_val: Variant
	if stat_key in ["crit_chance_bonus", "crit_dmg_bonus", "atk_speed_bonus"]:
		final_val = calc_crit_stat_value(stat_key, float(base_map[stat_key]), norm_q, relic_scale)
	elif stat_key == "speed_bonus":
		final_val = int(calc_crit_stat_value(stat_key, float(base_map[stat_key]), norm_q, relic_scale))
	else:
		final_val = int(round(float(base_map[stat_key]) * mult))

	var item_name: String = "%s %s" % [norm_q, sub["sub_name"]]
	if is_boss_relic and not boss_title.is_empty():
		item_name = "%s · %s" % [boss_title, item_name]

	var label_parts: Array[String] = ["%s (%s)" % [format_stat_piece(stat_key, float(final_val)), sub["label"]]]

	var max_dur: int = get_max_durability_for_quality(norm_q)
	var gear: Dictionary = {
		"type": chosen_cat,
		"name": item_name,
		"quality": norm_q,
		"stat_type": stat_key,
		"stackable": false,
		"durability": max_dur,
		"max_durability": max_dur,
		stat_key: final_val
	}

	if is_boss_relic and sub_list.size() > 1:
		var extra_sub: Dictionary = sub
		for _try in range(5):
			var cand: Dictionary = sub_list[randi() % sub_list.size()]
			if cand["stat"] != stat_key:
				extra_sub = cand
				break
		if extra_sub["stat"] != stat_key:
			var ex_key: String = str(extra_sub["stat"])
			var ex_val: Variant
			if ex_key in ["crit_chance_bonus", "crit_dmg_bonus", "atk_speed_bonus"]:
				ex_val = calc_crit_stat_value(ex_key, float(base_map[ex_key]), norm_q, 0.5)
			elif ex_key == "speed_bonus":
				ex_val = int(calc_crit_stat_value(ex_key, float(base_map[ex_key]), norm_q, 0.5))
			else:
				ex_val = max(1, int(round(float(base_map[ex_key]) * float(CRAFT_STAT_SCALES.get(norm_q, 1.0)) * 0.5)))

			if ex_key in ["atk_speed_bonus", "crit_chance_bonus", "crit_dmg_bonus"]:
				gear[ex_key] = float(gear.get(ex_key, 0.0)) + float(ex_val)
			else:
				gear[ex_key] = int(gear.get(ex_key, 0)) + int(ex_val)
			label_parts.append("Phụ: %s" % format_stat_piece(ex_key, float(ex_val)))

	# Chỉ Pháp Bảo bậc mạnh (Tiên phẩm+ hoặc Pháp Bảo Cực phẩm rớt từ Boss) mới mang dòng đặc hữu Xuyên Giáp!
	if chosen_cat == "Pháp Bảo":
		var ap_val: float = get_phap_bao_armor_pierce(norm_q, is_boss_relic)
		if ap_val > 0.0:
			gear["armor_pierce_bonus"] = ap_val
			label_parts.append("Đặc Hữu: %s" % format_stat_piece("armor_pierce_bonus", ap_val))

	gear["stat_label"] = " | ".join(label_parts)
	# Gắn nhãn biến thể đồng bộ 3 chặng (Rơi đất <-> Kho đồ <-> Mặc lên người)
	var vis_meta: Dictionary = resolve_equipment_visual(gear, "nam")
	if not vis_meta.is_empty():
		gear["visual_branch"] = str(vis_meta.get("branch", ""))
		gear["variant_color_id"] = str(vis_meta.get("palette_key", ""))
		if chosen_cat == "Pháp Bảo":
			gear["weapon_base"] = str(vis_meta.get("weapon_base", "Thanh Vân Kiếm"))
			gear["required_classes"] = vis_meta.get("required_classes", []).duplicate()
	elif chosen_cat == "Trận Bàn":
		gear["variant_color_id"] = "Trận Bàn|%s" % stat_key
	return gear

static func get_default_weapon_base_for_class(player_class: String) -> String:
	var norm_cls: String = normalize_class_key(player_class)
	match norm_cls:
		"Pháp Tu":
			return "Phất Trần"
		"Thể Tu":
			return "Thần Côn"
		"Luyện Khí":
			return "Thần Búa"
		_:
			return "Thanh Vân Kiếm"

static func create_class_matched_phap_bao(quality: String, player_class: String, prefer_primary: bool = true) -> Dictionary:
	var wb: String = get_default_weapon_base_for_class(player_class)
	var sub_list: Array = EQUIP_SUBTYPES_DB.get("Pháp Bảo", [])
	var matching: Array[Dictionary] = []
	for s in sub_list:
		if str(s.get("weapon_base", "")) == wb:
			matching.append(s)
	var chosen_sub: Dictionary = {}
	if not matching.is_empty():
		chosen_sub = matching[0] if prefer_primary else matching[randi() % matching.size()]
	return create_equipment("Pháp Bảo", quality, chosen_sub)

static func normalize_equipment_item(item_dict: Dictionary) -> Dictionary:
	if item_dict.is_empty():
		return {}
	var out: Dictionary = item_dict.duplicate(true)
	if out.has("quality"):
		out["quality"] = normalize_quality(str(out["quality"]))
	var item_type: String = str(out.get("type", ""))
	if (item_type in WORN_EQUIP_SLOTS) or item_type == "Trận Bàn":
		out["stackable"] = false
		if not out.has("quality") or str(out.get("quality", "")).is_empty():
			out["quality"] = "Hạ phẩm"
		ensure_durability(out)
		var st: String = infer_item_stat_key(out)
		if str(out.get("stat_type", "")).is_empty():
			out["stat_type"] = st
		if item_type == "Trận Bàn":
			out["variant_color_id"] = "Trận Bàn|%s" % st
		if item_type in WORN_EQUIP_SLOTS:
			# Loại bỏ đường dẫn icon tĩnh cũ (nếu có từ bản lưu cũ) để luôn dùng icon 3D phối màu 1:1
			if out.has("icon"):
				out.erase("icon")
			var vis_meta: Dictionary = resolve_equipment_visual(out, "nam")
			if not vis_meta.is_empty():
				out["visual_branch"] = str(vis_meta.get("branch", ""))
				out["variant_color_id"] = str(vis_meta.get("palette_key", ""))
				if item_type == "Pháp Bảo":
					out["weapon_base"] = str(vis_meta.get("weapon_base", "Thanh Vân Kiếm"))
					out["required_classes"] = vis_meta.get("required_classes", []).duplicate()
					if not out.has("armor_pierce_bonus"):
						var nm_pb: String = str(out.get("name", ""))
						var is_boss_pb: bool = ("Yêu Vương" in nm_pb) or ("Thế Giới" in nm_pb) or (" · " in nm_pb)
						var back_ap: float = get_phap_bao_armor_pierce(str(out.get("quality", "Hạ phẩm")), is_boss_pb)
						if back_ap > 0.0:
							out["armor_pierce_bonus"] = back_ap
							var sl: String = str(out.get("stat_label", ""))
							if not ("Xuyên Giáp" in sl):
								out["stat_label"] = (sl + " | " if not sl.is_empty() else "") + "Đặc Hữu: %s" % format_stat_piece("armor_pierce_bonus", back_ap)
	elif item_type == "Công Pháp":
		out["stackable"] = false
		if not out.has("quality") or str(out.get("quality", "")).is_empty():
			out["quality"] = "Hạ phẩm"
		if str(out.get("cong_phap_variant_id", "")).is_empty() or str(out.get("variant_color_id", "")).is_empty():
			var nm_cp: String = str(out.get("name", ""))
			var picked_sub: Dictionary = CONG_PHAP_SUBTYPES_DB[absi(nm_cp.hash()) % CONG_PHAP_SUBTYPES_DB.size()]
			for cand_s in CONG_PHAP_SUBTYPES_DB:
				if str(cand_s.get("sub_name", "")) in nm_cp:
					picked_sub = cand_s
					break
			var st_cp: String = str(picked_sub.get("stat", "exp_regen"))
			out["stat_type"] = st_cp
			out["cong_phap_variant_id"] = str(picked_sub.get("id", "ngo_dao"))
			out["cong_phap_variant_name"] = str(picked_sub.get("sub_name", "Hỗn Độn"))
			out["variant_color_id"] = "Công Pháp|%s" % st_cp
	return out

static func generate_synced_equipment(quality: String, is_boss_relic: bool = false, boss_title: String = "") -> Dictionary:
	var categories: Array = EQUIP_SUBTYPES_DB.keys()
	var chosen_cat: String = categories[randi() % categories.size()]
	return create_equipment(chosen_cat, quality, {}, is_boss_relic, boss_title)

static func create_pill(quality: String, sub_override: Dictionary = {}) -> Dictionary:
	var norm_q: String = normalize_quality(quality)
	var tier_idx: int = maxi(0, QUALITY_TIERS.find(norm_q))
	var sub: Dictionary = sub_override if not sub_override.is_empty() else PILL_SUBTYPES_DB[randi() % PILL_SUBTYPES_DB.size()]

	var stat_key: String = str(sub["stat"])
	var exp_val: int = int(PILL_EXP_MAP.get(norm_q, 50))
	var mult: float = float(CRAFT_STAT_SCALES.get(norm_q, 1.0))
	var dur: float = 30.0 + float(tier_idx) * 5.0

	var new_pill: Dictionary = {
		"type": "Đan Dược",
		"name": "%s %s" % [norm_q, sub["sub_name"]],
		"quality": norm_q,
		"exp_gain": exp_val
	}

	if stat_key == "temp_crit_chance":
		var c_val: float = snappedf(clampf(float(PILL_BASE_VALUES[stat_key]) * (1.0 + float(tier_idx) * 0.25), 0.05, 0.35), 0.005)
		var d_val: float = snappedf(clampf(0.15 * (1.0 + float(tier_idx) * 0.25), 0.10, 0.90), 0.01)
		new_pill["temp_crit_chance"] = c_val
		new_pill["temp_crit_dmg"] = d_val
		new_pill["crit_duration"] = dur
		new_pill["stat_label"] = "+%.1f%% Chí Mạng, +%.0f%% STCM (%.0fs, hết giờ suy yếu 120s)" % [c_val * 100.0, d_val * 100.0, dur]
	elif stat_key == "temp_crit_dmg":
		var d_val: float = snappedf(clampf(float(PILL_BASE_VALUES[stat_key]) * (1.0 + float(tier_idx) * 0.25), 0.20, 1.20), 0.01)
		var c_val: float = snappedf(clampf(0.04 * (1.0 + float(tier_idx) * 0.20), 0.03, 0.20), 0.005)
		new_pill["temp_crit_dmg"] = d_val
		new_pill["temp_crit_chance"] = c_val
		new_pill["crit_duration"] = dur
		new_pill["stat_label"] = "+%.0f%% STCM, +%.1f%% Chí Mạng (%.0fs, hết giờ suy yếu 120s)" % [d_val * 100.0, c_val * 100.0, dur]
	else:
		var final_val: Variant
		if stat_key == "perm_atk_speed":
			# Cân bằng tốc đánh vĩnh viễn theo bậc (0.02..0.10/viên), không nhân 520x gây vỡ trần
			var raw_as: float = float(PILL_BASE_VALUES[stat_key]) * (1.0 + float(tier_idx) * 0.45)
			final_val = snappedf(clampf(raw_as, 0.01, 0.10), 0.005)
		elif stat_key == "perm_speed":
			# Cân bằng tốc chạy vĩnh viễn theo bậc (5..25/viên), không nhân 520x gây vỡ trần
			var raw_sp: float = float(PILL_BASE_VALUES[stat_key]) * (1.0 + float(tier_idx) * 0.45)
			final_val = maxi(1, int(round(clampf(raw_sp, 5.0, 25.0))))
		else:
			var raw_val: float = float(PILL_BASE_VALUES[stat_key]) * mult
			final_val = maxi(1, int(round(raw_val)))
		new_pill[stat_key] = final_val
		match stat_key:
			"hp_restore":
				new_pill["stat_label"] = "Hồi %d HP & +%d Tu Vi" % [int(final_val), exp_val]
			"mp_restore":
				new_pill["stat_label"] = "Hồi %d MP & +%d Tu Vi" % [int(final_val), exp_val]
			"perm_atk":
				new_pill["stat_label"] = "+%d ATK vĩnh viễn & +%d Tu Vi" % [int(final_val), exp_val]
			"perm_def":
				new_pill["stat_label"] = "+%d DEF vĩnh viễn & +%d Tu Vi" % [int(final_val), exp_val]
			"perm_atk_speed":
				new_pill["stat_label"] = "+%.2f Tốc Đánh vĩnh viễn & +%d Tu Vi" % [float(final_val), exp_val]
			"perm_speed":
				new_pill["stat_label"] = "+%d Tốc Chạy vĩnh viễn & +%d Tu Vi" % [int(final_val), exp_val]
			_:
				new_pill["stat_label"] = "+%d Tu Vi" % exp_val

	return new_pill

static func create_cong_phap(quality: String, specific_name: String = "", realm_tier: String = "", sub_override: Dictionary = {}) -> Dictionary:
	var norm_q: String = normalize_quality(quality)
	if not realm_tier.is_empty():
		norm_q = clamp_quality_to_realm(norm_q, realm_tier)
	else:
		norm_q = clamp_quality_to_realm(norm_q, _get_active_realm_suppression())

	var mult: float = float(CRAFT_STAT_SCALES.get(norm_q, 1.0))

	var chosen_sub: Dictionary = sub_override
	if chosen_sub.is_empty():
		chosen_sub = CONG_PHAP_SUBTYPES_DB[randi() % CONG_PHAP_SUBTYPES_DB.size()]
	var v_id: String = str(chosen_sub.get("id", "ngo_dao"))
	var v_name: String = str(chosen_sub.get("sub_name", "Hỗn Độn"))
	var v_stat: String = str(chosen_sub.get("stat", "exp_regen"))

	var book_title := specific_name
	if book_title.is_empty():
		var pool: Array = CONG_PHAP_NAMES_BY_QUALITY.get(norm_q, ["Huyền Môn Quy Nguyên Điển"])
		book_title = pool[randi() % pool.size()]

	var item_name := "%s %s · %s" % [norm_q, book_title, v_name] if not (v_name in book_title) else "%s %s" % [norm_q, book_title]

	var hp_reg: int = maxi(1, int(round(1.0 * pow(mult, 0.65))))
	var mp_reg: int = maxi(2, int(round(2.0 * pow(mult, 0.68))))
	var exp_reg: int = maxi(1, int(round(1.0 * pow(mult, 0.62))))

	var atk_bonus: int = maxi(2, int(round(2.0 * mult)))
	var def_bonus: int = maxi(1, int(round(1.0 * mult)))
	var hp_bonus: int = maxi(25, int(round(25.0 * mult)))
	var mp_bonus: int = maxi(20, int(round(20.0 * mult)))

	var extra_speed: float = 0.0
	var extra_atk_speed: float = 0.0
	var extra_crit_chance: float = 0.0
	var extra_label_parts: Array[String] = []

	# Áp dụng hệ số chuyên tu riêng biệt theo từng biến thể Công Pháp
	match v_stat:
		"hp_bonus":
			hp_bonus = int(round(float(hp_bonus) * 1.65))
			hp_reg = maxi(hp_reg + 1, int(round(float(hp_reg) * 1.45)))
		"atk_bonus":
			atk_bonus = int(round(float(atk_bonus) * 1.65))
			extra_crit_chance = calc_crit_stat_value("crit_chance_bonus", 0.012, norm_q, 0.65)
			extra_label_parts.append(format_stat_piece("crit_chance_bonus", extra_crit_chance))
		"def_bonus":
			def_bonus = int(round(float(def_bonus) * 1.75))
			hp_bonus = int(round(float(hp_bonus) * 1.20))
		"mp_bonus":
			mp_bonus = int(round(float(mp_bonus) * 1.65))
			mp_reg = maxi(mp_reg + 1, int(round(float(mp_reg) * 1.45)))
		"speed_bonus":
			extra_speed = calc_crit_stat_value("speed_bonus", 15.0, norm_q, 0.72)
			extra_atk_speed = calc_crit_stat_value("atk_speed_bonus", 0.03, norm_q, 0.65)
			extra_label_parts.append(format_stat_piece("speed_bonus", extra_speed))
			extra_label_parts.append(format_stat_piece("atk_speed_bonus", extra_atk_speed))
		"exp_regen":
			exp_reg = maxi(exp_reg + 1, int(round(float(exp_reg) * 1.55)))
			atk_bonus = int(round(float(atk_bonus) * 1.15))
			def_bonus = int(round(float(def_bonus) * 1.15))
			hp_bonus = int(round(float(hp_bonus) * 1.15))
			mp_bonus = int(round(float(mp_bonus) * 1.15))

	var base_parts := "+%d ATK, +%d HP, +%d DEF, +%d MP" % [atk_bonus, hp_bonus, def_bonus, mp_bonus]
	if not extra_label_parts.is_empty():
		base_parts += ", " + ", ".join(extra_label_parts)
	var stat_label := "[%s] %s | Hồi %d HP, %d MP, %d EXP/s" % [
		v_name, base_parts, hp_reg, mp_reg, exp_reg
	]

	var cp_item: Dictionary = {
		"type": "Công Pháp",
		"name": item_name,
		"quality": norm_q,
		"stackable": false,
		"stat_type": v_stat,
		"cong_phap_variant_id": v_id,
		"cong_phap_variant_name": v_name,
		"variant_color_id": "Công Pháp|%s" % v_stat,
		"stat_label": stat_label,
		"atk_bonus": atk_bonus,
		"def_bonus": def_bonus,
		"hp_bonus": hp_bonus,
		"mp_bonus": mp_bonus,
		"hp_regen": hp_reg,
		"mp_regen": mp_reg,
		"exp_regen": exp_reg,
		"cong_phap_tier": 1,
		"cong_phap_exp": 0
	}
	if extra_speed > 0.0:
		cp_item["speed_bonus"] = extra_speed
	if extra_atk_speed > 0.0:
		cp_item["atk_speed_bonus"] = extra_atk_speed
	if extra_crit_chance > 0.0:
		cp_item["crit_chance_bonus"] = extra_crit_chance
	return cp_item

# ==============================================================================
# HỆ THỐNG CƯỜNG HÓA TRANG BỊ (+1 -> +15), PHÂN GIẢI & TẦNG CÔNG PHÁP (1 -> 9)
# ==============================================================================
const MAX_ENHANCE_LEVEL: int = 15
const MAX_CONG_PHAP_TIER: int = 9

static func get_enhance_level(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	return clampi(int(item.get("enhance_level", 0)), 0, MAX_ENHANCE_LEVEL)

static func get_enhance_stat_multiplier(item: Dictionary) -> float:
	if item.is_empty() or not is_repairable_equipment(item):
		return 1.0
	var lv: int = get_enhance_level(item)
	return 1.0 + float(lv) * 0.05

static func get_enhance_glow_info(item: Dictionary) -> Dictionary:
	var lv: int = get_enhance_level(item)
	if lv >= 15:
		return {"tier": 4, "name": "Tiên Quang Đế Tôn", "color": Color(1.0, 0.38, 0.22), "energy": 3.4, "particles": true}
	elif lv >= 12:
		return {"tier": 3, "name": "Hoàng Kim Hào Quang", "color": Color(1.0, 0.86, 0.22), "energy": 2.6, "particles": true}
	elif lv >= 9:
		return {"tier": 2, "name": "Tử Quang Linh Khí", "color": Color(0.82, 0.42, 1.0), "energy": 2.0, "particles": false}
	elif lv >= 5:
		return {"tier": 1, "name": "Thanh Lam Quang", "color": Color(0.30, 0.88, 1.0), "energy": 1.5, "particles": false}
	return {"tier": 0, "name": "", "color": Color.TRANSPARENT, "energy": 0.0, "particles": false}

const ENHANCE_SUCCESS_RATES: Array[float] = [
	1.00, # +0 (unused)
	1.00, # +1
	1.00, # +2
	1.00, # +3
	0.85, # +4
	0.75, # +5
	0.62, # +6
	0.50, # +7
	0.40, # +8
	0.32, # +9
	0.25, # +10
	0.20, # +11
	0.16, # +12
	0.12, # +13
	0.09, # +14
	0.06  # +15
]

static func get_enhance_success_rate(next_lv: int) -> float:
	var lv: int = clampi(next_lv, 1, MAX_ENHANCE_LEVEL)
	return ENHANCE_SUCCESS_RATES[lv]

static func get_enhance_cost(item: Dictionary) -> Dictionary:
	var cur_lv: int = get_enhance_level(item)
	var next_lv: int = mini(MAX_ENHANCE_LEVEL, cur_lv + 1)
	var norm_q: String = normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var q_idx: int = maxi(0, QUALITY_TIERS.find(norm_q))
	var lt_cost: int = int(round((20.0 + float(next_lv * next_lv) * 14.0) * (1.0 + float(q_idx) * 0.45)))
	var ore_qty: int = 1 + int(floor(float(next_lv - 1) / 3.0))
	# Từ +6 trở lên yêu cầu thêm Yêu Đan (Nguyên Liệu Boss) cùng bậc trang bị!
	var boss_qty: int = 0
	if next_lv >= 13:
		boss_qty = 3
	elif next_lv >= 10:
		boss_qty = 2
	elif next_lv >= 6:
		boss_qty = 1
	return {
		"cur_lv": cur_lv,
		"next_lv": next_lv,
		"quality": norm_q,
		"lt": lt_cost,
		"ore_quality": norm_q,
		"ore_qty": ore_qty,
		"boss_quality": norm_q,
		"boss_qty": boss_qty,
		"rate": get_enhance_success_rate(next_lv)
	}

static func get_dismantle_yield(item: Dictionary) -> Dictionary:
	var norm_q: String = normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var q_idx: int = maxi(0, QUALITY_TIERS.find(norm_q))
	var enh_lv: int = get_enhance_level(item)
	var is_tran_ban: bool = (str(item.get("type", "")) == "Trận Bàn")
	# Chống tuyệt đối vòng lặp nhân bản nguyên liệu & đẻ tiền:
	# 1) LT thu hồi luôn < Giá Bán NPC < 35% Giá Mua Phường Thị & < chi phí khắc Trận Bàn
	# 2) Trận Bàn (rèn từ Linh Thạch) & đồ Hạ phẩm KHÔNG sinh Khoáng Thạch khi phân giải
	# 3) Trang bị Trung phẩm trở lên chỉ thu hồi tối đa 1 Khoáng Thạch bậc THẤP HƠN 1 CẤP (Q-1) — không bao giờ >= chi phí rèn (2 khoáng bậc Q) và không lợi dụng cường hóa để nâng bậc khoáng!
	var lt_gain: int = int(round((1.0 + pow(float(q_idx + 1), 1.75) * 2.5) + float(enh_lv) * 6.0))
	var ore_qty: int = 0 if (is_tran_ban or q_idx <= 0) else 1
	var ore_qual: String = QUALITY_TIERS[q_idx - 1] if ore_qty > 0 else ""
	return {
		"lt": lt_gain,
		"ore_quality": ore_qual,
		"ore_qty": ore_qty
	}

static func get_cong_phap_tier(item: Dictionary) -> int:
	if item.is_empty() or str(item.get("type", "")) != "Công Pháp":
		return 1
	return clampi(int(item.get("cong_phap_tier", 1)), 1, MAX_CONG_PHAP_TIER)

static func get_cong_phap_exp(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	return maxi(0, int(item.get("cong_phap_exp", 0)))

static func get_cong_phap_req_exp(tier: int) -> int:
	var t: int = clampi(tier, 1, MAX_CONG_PHAP_TIER)
	return 100 * t * t

static func get_cong_phap_stat_multiplier(item: Dictionary) -> float:
	if item.is_empty() or str(item.get("type", "")) != "Công Pháp":
		return 1.0
	var tier: int = get_cong_phap_tier(item)
	return 1.0 + float(tier - 1) * 0.12

static func get_display_name(item: Dictionary) -> String:
	var base_n: String = str(item.get("name", "Vật Phẩm"))
	if str(item.get("type", "")) == "Công Pháp":
		var t: int = get_cong_phap_tier(item)
		return "%s [Tầng %d/%d]" % [base_n, t, MAX_CONG_PHAP_TIER]
	var lv: int = get_enhance_level(item)
	if lv > 0:
		return "%s [+%d]" % [base_n, lv]
	return base_n

const SPIRIT_STONE_TIERS: Array[String] = ["Hạ phẩm", "Trung phẩm", "Thượng phẩm", "Cực phẩm", "Tiên phẩm"]

static func clamp_spirit_stone_quality(quality: String) -> String:
	var norm_q := normalize_quality(quality)
	if norm_q in SPIRIT_STONE_TIERS:
		return norm_q
	return "Tiên phẩm"

static func format_linh_thach_price(base_lt: int) -> String:
	if base_lt >= 10000:
		var v: float = float(base_lt) / 10000.0
		return ("%d Tiên phẩm LT" % int(round(v))) if is_equal_approx(v, round(v)) else ("%.1f Tiên phẩm LT" % v)
	if base_lt >= 1000:
		var v: float = float(base_lt) / 1000.0
		return ("%d Cực phẩm LT" % int(round(v))) if is_equal_approx(v, round(v)) else ("%.1f Cực phẩm LT" % v)
	if base_lt >= 100:
		var v: float = float(base_lt) / 100.0
		return ("%d Thượng phẩm LT" % int(round(v))) if is_equal_approx(v, round(v)) else ("%.1f Thượng phẩm LT" % v)
	if base_lt >= 10:
		var v: float = float(base_lt) / 10.0
		return ("%d Trung phẩm LT" % int(round(v))) if is_equal_approx(v, round(v)) else ("%.1f Trung phẩm LT" % v)
	return "%d Hạ phẩm LT" % base_lt

static func create_spirit_stone(quality: String, count: int = 1, desc: String = "", is_bound: bool = false) -> Dictionary:
	var norm_q := clamp_spirit_stone_quality(quality)
	var default_desc := "Linh thạch Khóa dùng mua đồ NPC, cường hóa & tu luyện" if is_bound else "Linh thạch Không Khóa dùng giao dịch Sàn Đấu Giá & tu luyện"
	var stone_label := desc if not desc.is_empty() else default_desc
	return {
		"type": "Linh Thạch",
		"name": "%s Linh Thạch%s" % [norm_q, " (Khóa)" if is_bound else ""],
		"quality": norm_q,
		"count": maxi(1, count),
		"is_bound": is_bound,
		"stat_label": stone_label
	}

static func create_herb(quality: String, name_suffix: String = "Tiên Thảo", count: int = 1, realm_tag: String = "") -> Dictionary:
	var norm_q := normalize_quality(quality)
	var tag_desc := " [%s]" % realm_tag if not realm_tag.is_empty() else ""
	return {
		"type": "Thảo Dược",
		"name": "%s %s" % [norm_q, name_suffix],
		"quality": norm_q,
		"count": maxi(1, count),
		"stat_label": "Thảo dược quý%s dùng để Luyện Đan" % tag_desc
	}

static func create_ore(quality: String, name_suffix: String = "Thần Thiết", count: int = 1, realm_tag: String = "") -> Dictionary:
	var norm_q := normalize_quality(quality)
	var tag_desc := " [%s]" % realm_tag if not realm_tag.is_empty() else ""
	return {
		"type": "Khoáng Thạch",
		"name": "%s %s" % [norm_q, name_suffix],
		"quality": norm_q,
		"count": maxi(1, count),
		"stat_label": "Khoáng thạch quý%s dùng để Luyện Khí" % tag_desc
	}

static func create_boss_material(quality: String, specific_name: String = "", count: int = 1) -> Dictionary:
	var norm_q := normalize_quality(quality)
	var mat_name := specific_name if not specific_name.is_empty() else ("%s Yêu Đan" % norm_q)
	return {
		"type": "Nguyên Liệu Boss",
		"name": mat_name,
		"quality": norm_q,
		"count": maxi(1, count),
		"stat_label": "Yêu Đan cốt lõi dùng Rèn Trang Bị, Luyện Trận, Cường Hóa (+6↑) & Đột Phá Thú Cưỡi"
	}

static func get_thien_dao_shard_def_for_king(realm_tier: String, island_id: String) -> Dictionary:
	var r_clean: String = realm_tier.strip_edges()
	var i_clean: String = island_id.strip_edges().to_lower()
	for s_def in THIEN_DAO_SHARDS_DB:
		if str(s_def.get("realm", "")) == r_clean and str(s_def.get("island", "")) == i_clean:
			return s_def
	return THIEN_DAO_SHARDS_DB[0]

static func create_thien_dao_shard(shard_index: int, count: int = 1) -> Dictionary:
	var idx: int = clampi(shard_index, 1, THIEN_DAO_SHARDS_DB.size()) - 1
	var s_def: Dictionary = THIEN_DAO_SHARDS_DB[idx]
	return {
		"type": "Mảnh Thiên Đạo",
		"shard_id": str(s_def["id"]),
		"shard_index": int(s_def["idx"]),
		"name": str(s_def["name"]),
		"quality": str(s_def["quality"]),
		"icon": str(s_def["icon"]),
		"realm_origin": str(s_def["realm"]),
		"island_origin": str(s_def["island"]),
		"count": maxi(1, count),
		"stackable": true,
		"stat_label": "Mảnh Thiên Đạo [%d/12] · %s (%s)" % [int(s_def["idx"]), str(s_def["realm"]), str(s_def["lore"])]
	}

static func create_thien_dao_shard_for_king(realm_tier: String, island_id: String, count: int = 1) -> Dictionary:
	var s_def: Dictionary = get_thien_dao_shard_def_for_king(realm_tier, island_id)
	return create_thien_dao_shard(int(s_def.get("idx", 1)), count)

const FALLBACK_ICON_PATH: String = "res://Assets/thieuanh.png"

static func normalize_class_key(cls_name: String) -> String:
	var s: String = cls_name.strip_edges()
	if "Pháp" in s and not ("Trận" in s):
		return "Pháp Tu"
	if "Thể" in s:
		return "Thể Tu"
	if "Khí" in s:
		return "Luyện Khí"
	if "Đan" in s:
		return "Luyện Đan"
	if "Trận" in s:
		return "Trận Pháp"
	return "Kiếm Tu"

static func get_active_player_gender() -> String:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var g = (ml as SceneTree).root.get_node_or_null("Global")
		if g:
			var gen: String = str(g.get("gender")) if "gender" in g else ""
			if "Nữ" in gen or gen.to_lower() == "nu" or gen.to_lower() == "female":
				return "nu"
			var cls: String = str(g.get("selected_class")) if "selected_class" in g else ""
			if "Nữ" in cls:
				return "nu"
	return "nam"

static func infer_item_stat_key(item_dict: Dictionary) -> String:
	var st: String = str(item_dict.get("stat_type", "")).strip_edges()
	if not st.is_empty():
		return st
	var item_type: String = str(item_dict.get("type", ""))
	var item_name: String = str(item_dict.get("name", ""))
	if EQUIP_SUBTYPES_DB.has(item_type):
		for sub in EQUIP_SUBTYPES_DB[item_type]:
			if str(sub["sub_name"]) in item_name:
				return str(sub["stat"])
	# Tương thích ngược tên trang bị cũ từ bản lưu trước khi chuẩn hóa bộ Kim Long / Huyết Long / Huyền Vũ / Chu Tước / Tử Lôi / Thanh Phong
	if "Bảo Kiếm" in item_name or "Lôi Giáp" in item_name or "Cuồng Mão" in item_name or "Nhẫn Lực" in item_name or "Phá Cực" in item_name:
		return "atk_bonus"
	if "Phá Quân" in item_name:
		return "crit_chance_bonus"
	if "Tru Tiên Ấn" in item_name:
		return "crit_dmg_bonus"
	if "Đạo Y" in item_name or "Thần Mão" in item_name or "Hộ Phù" in item_name or "Trọng Ngoa" in item_name or "Huyết Đao" in item_name:
		return "hp_bonus"
	if "Chiến Giáp" in item_name or "Cổ Mão" in item_name or "Hộ Thể" in item_name or "Chiến Ngoa" in item_name or "Linh Khiên" in item_name:
		return "def_bonus"
	if "Vương Y" in item_name or "Linh Mão" in item_name or "Linh Ngoa" in item_name or "Linh Trượng" in item_name or ("Ngọc Bội" in item_name and not ("Huyết Long" in item_name) and not ("Kim Long" in item_name)):
		return "mp_bonus"
	if "Phong Y" in item_name or "Pháp Mão" in item_name or "Linh Nhẫn" in item_name or "Lôi Ngoa" in item_name or "Trường Tiên" in item_name:
		return "atk_speed_bonus"
	if "Thủy Thần Y" in item_name or "Tật Phong Mão" in item_name or "Thần Hành" in item_name or "Linh Phiên" in item_name:
		return "speed_bonus"
	for k in ["atk_bonus", "hp_bonus", "def_bonus", "mp_bonus", "atk_speed_bonus", "speed_bonus", "crit_chance_bonus", "crit_dmg_bonus"]:
		if float(item_dict.get(k, 0.0)) > 0.0:
			return k
	match item_type:
		"Pháp Bảo": return "atk_bonus"
		"Y Phục": return "hp_bonus"
		"Nón Mão": return "def_bonus"
		"Phụ Kiện": return "mp_bonus"
		"Giày": return "speed_bonus"
	return "atk_bonus"

static func resolve_phap_bao_weapon_base(item_dict: Dictionary) -> String:
	var wb: String = str(item_dict.get("weapon_base", "")).strip_edges()
	if PHAP_BAO_WEAPON_GLBS.has(wb):
		return wb
	var item_name: String = str(item_dict.get("name", ""))
	if "Phất Trần" in item_name or "Trượng" in item_name or "Trường Tiên" in item_name or "Roi" in item_name:
		return "Phất Trần"
	if "Thần Côn" in item_name or "Huyết Đao" in item_name or "Khiên" in item_name:
		return "Thần Côn"
	if "Thần Búa" in item_name or "Tru Tiên Ấn" in item_name or "Linh Phiên" in item_name or "Búa" in item_name:
		return "Thần Búa"
	if "Kiếm" in item_name:
		return "Thanh Vân Kiếm"
	var st: String = infer_item_stat_key(item_dict)
	match st:
		"mp_bonus", "atk_speed_bonus":
			return "Phất Trần"
		"hp_bonus", "def_bonus":
			return "Thần Côn"
		"crit_dmg_bonus", "speed_bonus":
			return "Thần Búa"
		_:
			return "Thanh Vân Kiếm"

static func can_class_equip(item_dict: Dictionary, player_class: String) -> Dictionary:
	if item_dict.is_empty():
		return {"ok": true, "reason": "", "required_classes": []}
	var item_type: String = str(item_dict.get("type", ""))
	# Chỉ slot Pháp Bảo giới hạn hệ phái; Nón Mão, Y Phục, Phụ Kiện, Giày, Trận Bàn, Công Pháp KHÔNG hạn chế hệ phái!
	if item_type != "Pháp Bảo":
		return {"ok": true, "reason": "", "required_classes": []}
	var wb: String = resolve_phap_bao_weapon_base(item_dict)
	var req_arr: Array = PHAP_BAO_WEAPON_CLASSES.get(wb, ["Kiếm Tu", "Luyện Đan", "Trận Pháp"])
	var norm_cls: String = normalize_class_key(player_class)
	if norm_cls in req_arr:
		return {"ok": true, "reason": "", "required_classes": req_arr, "weapon_base": wb}
	var req_str: String = " / ".join(req_arr)
	return {
		"ok": false,
		"weapon_base": wb,
		"required_classes": req_arr,
		"reason": _lt("VP_EQUIP_MISMATCH", [wb, req_str])
	}

static func format_class_requirement_text(item_dict: Dictionary, player_class: String = "") -> String:
	var item_type: String = str(item_dict.get("type", ""))
	if item_type == "Pháp Bảo":
		var wb: String = resolve_phap_bao_weapon_base(item_dict)
		var req_arr: Array = PHAP_BAO_WEAPON_CLASSES.get(wb, ["Kiếm Tu", "Luyện Đan", "Trận Pháp"])
		var req_str: String = " / ".join(req_arr)
		if not player_class.is_empty():
			var chk := can_class_equip(item_dict, player_class)
			if not bool(chk["ok"]):
				return _lt("VP_REQ_CLS_MISMATCH", [req_str])
		return _lt("VP_REQ_CLS_OK", [req_str, wb])
	if item_type in ["Nón Mão", "Y Phục", "Phụ Kiện", "Giày"]:
		var vis := resolve_equipment_visual(item_dict)
		return _lt("VP_REQ_ALL_GEAR", [str(vis.get("branch_label", "")), str(vis.get("palette_name", ""))])
	if item_type == "Trận Bàn":
		var tb_st: String = infer_item_stat_key(item_dict)
		var tb_pal: Dictionary = VARIANT_PALETTES.get("Trận Bàn|%s" % tb_st, {})
		return _lt("VP_REQ_ALL_ARRAY", [str(tb_pal.get("name", "Hộ Pháp Trận"))])
	if item_type == "Công Pháp":
		var cp_pal_key: String = str(item_dict.get("variant_color_id", ""))
		if cp_pal_key.is_empty():
			cp_pal_key = "Công Pháp|%s" % str(item_dict.get("stat_type", "exp_regen"))
		var cp_pal: Dictionary = VARIANT_PALETTES.get(cp_pal_key, {})
		return _lt("VP_REQ_ALL_CP", [str(cp_pal.get("name", "Hỗn Độn Ngộ Đạo"))])
	return ""

## Hàm ánh xạ duy nhất đồng bộ 100% 3 chặng: Rơi đất (LootDrop3D) <-> Kho đồ/Icon <-> Mặc lên người (Player3D & CharacterUI Preview)
static func resolve_equipment_visual(item_dict: Dictionary, gender: String = "") -> Dictionary:
	if item_dict.is_empty():
		return {}
	var item_type: String = str(item_dict.get("type", ""))
	if not (item_type in WORN_EQUIP_SLOTS):
		return {}
	var g_tag: String = gender.strip_edges().to_lower()
	if g_tag != "nam" and g_tag != "nu":
		g_tag = get_active_player_gender()
	var stat_key: String = infer_item_stat_key(item_dict)
	var pal_key: String = str(item_dict.get("variant_color_id", ""))
	if pal_key.is_empty() or not VARIANT_PALETTES.has(pal_key):
		pal_key = "%s|%s" % [item_type, stat_key]
	var pal: Dictionary = VARIANT_PALETTES.get(pal_key, {"name": "Nguyên Bản", "tint": Color.WHITE, "accent": Color(1.0, 0.85, 0.35), "metal": 0.1, "rough": 0.9})

	if item_type == "Pháp Bảo":
		var wb: String = resolve_phap_bao_weapon_base(item_dict)
		var req: Array = PHAP_BAO_WEAPON_CLASSES.get(wb, ["Kiếm Tu", "Luyện Đan", "Trận Pháp"])
		return {
			"slot": item_type,
			"branch": wb,
			"branch_label": wb,
			"gender": g_tag,
			"weapon_base": wb,
			"required_classes": req,
			"glb_path": str(PHAP_BAO_WEAPON_GLBS.get(wb, "res://assets_3d/thanh_van_kiem.glb")),
			"weapon_scene": str(PHAP_BAO_WEAPON_SCENES.get(wb, "res://player/thanh_van_kiem_weapon.tscn")),
			"icon_path": str(PHAP_BAO_WEAPON_ICONS.get(wb, "res://Assets/icons_3d/wp_thanh_van_kiem.png")),
			"palette_key": pal_key,
			"palette_name": str(pal.get("name", wb)),
			"tint": pal.get("tint", Color.WHITE),
			"sub": pal.get("sub", Color(0.16, 0.18, 0.22)),
			"accent": pal.get("accent", Color(1.0, 0.85, 0.35)),
			"metallic_add": float(pal.get("metal", 0.12)),
			"roughness_mult": float(pal.get("rough", 0.88)),
		}

	if item_type == "Phụ Kiện":
		# 3 bộ giáp nặng (mp/hp/def: Huyền Vũ, Huyết Long, Kim Long) dùng ngoc_boi.glb | 3 bộ giáp nhẹ (atk_speed/speed/atk: Tử Lôi, Thanh Phong, Chu Tước) dùng vong_tay.glb
		var is_jade: bool = (stat_key in HEAVY_ARMOR_STATS)
		var acc_id: String = "ngoc_boi" if is_jade else "vong_tay"
		return {
			"slot": item_type,
			"branch": acc_id,
			"branch_label": "Ngọc Bội" if is_jade else "Vòng Tay",
			"gender": g_tag,
			"weapon_base": "",
			"required_classes": [],
			"glb_path": "res://assets_3d/items/%s.glb" % acc_id,
			"weapon_scene": "",
			"icon_path": "res://Assets/icons_3d/%s.png" % acc_id,
			"palette_key": pal_key,
			"palette_name": str(pal.get("name", "Linh Bội")),
			"tint": pal.get("tint", Color.WHITE),
			"sub": pal.get("sub", Color(0.14, 0.18, 0.22)),
			"accent": pal.get("accent", Color(0.4, 0.95, 0.88)),
			"metallic_add": float(pal.get("metal", 0.14)),
			"roughness_mult": float(pal.get("rough", 0.76)),
		}

	# 3 slot giáp tách _nam / _nu & giap_nang (hp/mp/def) / giap_nhe (atk_speed/speed/atk):
	var is_heavy: bool = (stat_key in HEAVY_ARMOR_STATS)
	var branch: String = "giap_nang" if is_heavy else "giap_nhe"
	var branch_label: String = "Giáp Nặng" if is_heavy else "Giáp Nhẹ"
	var slot_prefix: String = "non_mao"
	if item_type == "Y Phục":
		slot_prefix = "y_phuc"
	elif item_type == "Giày":
		slot_prefix = "giay"
	var model_key: String = "%s_%s_%s" % [slot_prefix, branch, g_tag]
	return {
		"slot": item_type,
		"branch": branch,
		"branch_label": branch_label,
		"gender": g_tag,
		"weapon_base": "",
		"required_classes": [],
		"glb_path": "res://assets_3d/equipment/%s.glb" % model_key,
		"weapon_scene": "",
		"icon_path": "res://Assets/icons_3d/eq_%s.png" % model_key,
		"palette_key": pal_key,
		"palette_name": str(pal.get("name", branch_label)),
		"tint": pal.get("tint", Color.WHITE),
		"sub": pal.get("sub", Color(0.15, 0.16, 0.20)),
		"accent": pal.get("accent", Color(1.0, 0.85, 0.35)),
		"metallic_add": float(pal.get("metal", 0.14)),
		"roughness_mult": float(pal.get("rough", 0.86)),
	}

static func _get_tinted_icon_texture(icon_path: String, tint: Color, sub: Color = Color(0.16, 0.18, 0.22), accent: Color = Color(0.95, 0.80, 0.36)) -> Texture2D:
	if not ResourceLoader.exists(icon_path):
		return null
	var base_tex := load(icon_path) as Texture2D
	if not base_tex:
		return null
	var cache_key := "%s|%d_%d_%d|%d_%d_%d" % [
		icon_path,
		int(round(tint.r * 100.0)), int(round(tint.g * 100.0)), int(round(tint.b * 100.0)),
		int(round(accent.r * 100.0)), int(round(accent.g * 100.0)), int(round(accent.b * 100.0))
	]
	if _tinted_icon_cache.has(cache_key):
		return _tinted_icon_cache[cache_key] as Texture2D
	var img: Image = base_tex.get_image()
	if img == null:
		return base_tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	# Giảm kích thước icon xử lý về tối đa 96x96 (ô túi đồ hiển thị ~56x56px -> vẫn sắc nét HiDPI nhưng giảm >7x số pixel CPU!)
	if img.get_width() > 96 or img.get_height() > 96:
		img.resize(mini(96, img.get_width()), mini(96, img.get_height()), Image.INTERPOLATE_BILINEAR)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var data: PackedByteArray = img.get_data()
	var inv255: float = 1.0 / 255.0
	var tint_r: float = tint.r
	var tint_g: float = tint.g
	var tint_b: float = tint.b
	var sub_r: float = sub.r
	var sub_g: float = sub.g
	var sub_b: float = sub.b
	var acc_r: float = accent.r
	var acc_g: float = accent.g
	var acc_b: float = accent.b
	var total_bytes: int = w * h * 4
	var idx: int = 0
	while idx < total_bytes:
		var a_byte: int = data[idx + 3]
		if a_byte > 2:
			var cr: float = float(data[idx]) * inv255
			var cg: float = float(data[idx + 1]) * inv255
			var cb: float = float(data[idx + 2]) * inv255
			var lum: float = cr * 0.299 + cg * 0.587 + cb * 0.114
			var max_c: float = cr if cr > cg else cg
			if cb > max_c: max_c = cb
			var min_c: float = cr if cr < cg else cg
			if cb < min_c: min_c = cb
			var sat: float = (max_c - min_c) / (max_c if max_c > 0.001 else 0.001)
			var sat_s: float = clampf((sat - 0.18) / 0.37, 0.0, 1.0)
			sat_s = sat_s * sat_s * (3.0 - 2.0 * sat_s)
			var warm_gold: float = clampf((cr - cb) * 2.2, 0.0, 1.0) * sat_s
			var lum_hi: float = clampf((lum - 0.72) / 0.22, 0.0, 1.0)
			lum_hi = lum_hi * lum_hi * (3.0 - 2.0 * lum_hi)
			var trim_w: float = warm_gold if warm_gold > (lum_hi * 0.65) else (lum_hi * 0.65)
			var lum_lo: float = clampf((lum - 0.10) / 0.24, 0.0, 1.0)
			var dark_w: float = 1.0 - (lum_lo * lum_lo * (3.0 - 2.0 * lum_lo))
			var shade: float = clampf(0.34 + pow(clampf(lum, 0.0, 1.0), 0.62) * 1.14, 0.22, 1.42)
			var sub_k: float = 0.60 + lum * 1.05
			var acc_k: float = clampf(shade * 1.10, 0.36, 1.42)
			var dw: float = dark_w * 0.74
			var tw: float = trim_w * 0.88
			var lr: float = lerpf(lerpf(tint_r * shade, sub_r * sub_k, dw), acc_r * acc_k, tw)
			var lg: float = lerpf(lerpf(tint_g * shade, sub_g * sub_k, dw), acc_g * acc_k, tw)
			var lb: float = lerpf(lerpf(tint_b * shade, sub_b * sub_k, dw), acc_b * acc_k, tw)
			data[idx] = clampi(int(lerpf(cr, lr, 0.86) * 255.0 + 0.5), 0, 255)
			data[idx + 1] = clampi(int(lerpf(cg, lg, 0.86) * 255.0 + 0.5), 0, 255)
			data[idx + 2] = clampi(int(lerpf(cb, lb, 0.86) * 255.0 + 0.5), 0, 255)
		idx += 4
	var out_img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	var out_tex := ImageTexture.create_from_image(out_img)
	_tinted_icon_cache[cache_key] = out_tex
	return out_tex

## Hàm ánh xạ cho vật phẩm không thuộc 5 slot mặc trên người (giữ nguyên Trận Bàn, Công Pháp, Đan Dược, Khoáng, Thảo Dược...)
static func resolve_item_asset_id(item_dict: Dictionary) -> String:
	var item_name: String = str(item_dict.get("name", ""))
	var item_type: String = str(item_dict.get("type", ""))
	var qual_idx: int = QUALITY_TIERS.find(normalize_quality(str(item_dict.get("quality", "Hạ phẩm"))))

	# 5 slot trang bị hiển thị trên người ưu tiên đi qua resolve_equipment_visual()
	if item_type in WORN_EQUIP_SLOTS:
		var vis := resolve_equipment_visual(item_dict)
		if item_type == "Phụ Kiện":
			return str(vis.get("branch", "ngoc_boi"))
		if item_type == "Pháp Bảo":
			return str(vis.get("icon_path", "")).get_file().get_basename()
		return str(vis.get("icon_path", "")).get_file().get_basename()

	if "Linh Thạch" in item_name:
		return "linh_thach_tien" if qual_idx >= 4 else "linh_thach"

	# 2. Thảo Dược, Khoáng Thạch, Đan Dược, Nguyên Liệu Boss & 2 slot phụ (Trận Bàn, Công Pháp)
	if "Linh Chi" in item_name: return "thao_linh_chi"
	if "Nhân Sâm" in item_name or "Sâm" in item_name: return "thao_nhan_sam"
	if "Tuyết Liên" in item_name: return "thao_tuyet_lien"
	if "U Lan" in item_name: return "thao_u_lan_hoa"
	if "Thanh Đồng" in item_name: return "khoang_thanh_dong"
	if "Bạch Ngân" in item_name: return "khoang_bach_ngan"
	if "Xích Thiết" in item_name or "Xích Hỏa" in item_name: return "khoang_xich_thiet"
	if "Thiên Thạch" in item_name or "Thiên Ngoại" in item_name: return "khoang_thien_thach"
	if "Tiên Thạch" in item_name: return "khoang_tien_thach"
	if "Hồi Huyết" in item_name or "Tụ Nguyên" in item_name: return "dan_hoi_huyet"
	if "Hồi Khí" in item_name or "Bổ Linh" in item_name: return "dan_hoi_khi"
	if "Cường Lực" in item_name or "Cuồng Lực" in item_name or "Cuồng Bạo" in item_name: return "dan_cuong_luc"
	if "Trúc Cơ" in item_name or "Kim Cang" in item_name or "Tụ Khí" in item_name: return "dan_truc_co"
	if "Tẩy Tủy" in item_name or "Thần Hành Đan" in item_name or "Bạo Kích" in item_name: return "dan_tay_tuy"
	if "Tinh Huyết" in item_name or "Chân Long" in item_name: return "tinh_huyet_boss"
	if "Nội Đan" in item_name or "Yêu Đan" in item_name or "Tinh Hồn" in item_name: return "noi_dan_boss"

	# 3. Ánh xạ theo nhóm loại (type)
	match item_type:
		"Linh Thạch": return "linh_thach_tien" if qual_idx >= 4 else "linh_thach"
		"Đan Dược": return "binh_dan_duoc"
		"Khoáng Thạch": return "khoang_thach"
		"Thảo Dược": return "thao_duoc"
		"Trận Bàn": return "tran_ban"
		"Công Pháp", "Tâm Pháp": return "ngoc_gian"
		"Nguyên Liệu Boss": return "noi_dan_boss"

	if "Đan" in item_name: return "dan_duoc"
	if "Thảo" in item_name: return "thao_duoc"
	if "Khoáng" in item_name or "Thiết" in item_name or "Ngân" in item_name: return "khoang_thach"
	if "Trận Bàn" in item_name: return "tran_ban"
	if "Bí Tịch" in item_name or "Kinh" in item_name: return "ngoc_gian"
	return "ruong_bau"

static func get_item_texture(item_dict: Dictionary) -> Texture2D:
	# 5 slot trang bị hiển thị trên người: LUÔN ưu tiên icon render trực tiếp từ 4 vũ khí + 12 GLB + 2 phụ kiện KÈM phối màu biến thể 1:1!
	if str(item_dict.get("type", "")) in WORN_EQUIP_SLOTS:
		var prof := EquipmentColorSystem.resolve_color_profile(item_dict)
		var ipath: String = str(prof.get("icon_path", ""))
		var tint: Color = prof.get("primary_color", Color.WHITE)
		var sub_c: Color = prof.get("secondary_color", Color(0.15, 0.16, 0.20))
		var acc_c: Color = prof.get("trim_color", Color(0.95, 0.80, 0.35))
		var enh_t: int = int(prof.get("enhance_tier", 0))
		if enh_t >= 1:
			var ec: Color = prof.get("enhance_color", acc_c)
			acc_c = acc_c.lerp(ec, clampf(0.18 + float(enh_t) * 0.08, 0.0, 0.50))
		var tinted := _get_tinted_icon_texture(ipath, tint, sub_c, acc_c)
		if tinted != null:
			return tinted

	var item_type_tex: String = str(item_dict.get("type", ""))
	if item_type_tex == "Trận Bàn" or item_type_tex == "Công Pháp":
		var pal_k2: String = str(item_dict.get("variant_color_id", ""))
		if pal_k2.is_empty() or not VARIANT_PALETTES.has(pal_k2):
			var st2: String = str(item_dict.get("stat_type", ""))
			if st2.is_empty():
				st2 = infer_item_stat_key(item_dict) if item_type_tex == "Trận Bàn" else "exp_regen"
			pal_k2 = "%s|%s" % [item_type_tex, st2]
		if VARIANT_PALETTES.has(pal_k2):
			var pal2: Dictionary = VARIANT_PALETTES[pal_k2]
			var base_ico: String = "res://Assets/icons_3d/tran_ban.png" if item_type_tex == "Trận Bàn" else "res://Assets/icons_3d/ngoc_gian.png"
			var tinted2 := _get_tinted_icon_texture(base_ico, pal2.get("tint", Color.WHITE), pal2.get("sub", Color(0.15, 0.16, 0.20)), pal2.get("accent", Color(0.95, 0.80, 0.35)))
			if tinted2 != null:
				return tinted2

	var path: String = str(item_dict.get("icon", "")).strip_edges()
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D

	if item_type_tex == "Mảnh Thiên Đạo" or ("Mảnh Thiên Đạo" in str(item_dict.get("name", ""))):
		var s_idx: int = int(item_dict.get("shard_index", 0))
		if s_idx <= 0:
			var s_nm: String = str(item_dict.get("name", ""))
			for s_def in THIEN_DAO_SHARDS_DB:
				if str(s_def.get("name", "")) in s_nm:
					s_idx = int(s_def.get("idx", 1))
					break
		var s_path: String = "res://Assets/items/thien_dao_shard_%02d.png" % clampi(s_idx if s_idx > 0 else 1, 1, 12)
		if ResourceLoader.exists(s_path):
			return load(s_path) as Texture2D

	# Ưu tiên ảnh icon render trực tiếp từ mô hình 3D cho các vật phẩm còn lại (Trận Bàn, Công Pháp, Đan, Khoáng, Thảo Dược...)
	var asset_id: String = resolve_item_asset_id(item_dict)
	var icon_3d_path: String = "res://Assets/icons_3d/%s.png" % asset_id
	if ResourceLoader.exists(icon_3d_path):
		return load(icon_3d_path) as Texture2D

	# Fallback về thư mục res://Assets/icons/ cũ nếu chưa import xong
	var item_name: String = str(item_dict.get("name", ""))
	var item_type: String = str(item_dict.get("type", ""))
	var cand_path: String = ""
	
	if "Hồi Huyết" in item_name or "Máu" in item_name:
		cand_path = "res://Assets/icons/dan_hoi_huyet.png"
	elif "Hồi Khí" in item_name or "Linh Khí" in item_name:
		cand_path = "res://Assets/icons/dan_hoi_khi.png"
	elif "Trúc Cơ" in item_name or "Kim Đan" in item_name or "Hóa Thần" in item_name:
		cand_path = "res://Assets/icons/dan_truc_co.png"
	elif "Tẩy Tủy" in item_name:
		cand_path = "res://Assets/icons/dan_tay_tuy.png"
	elif "Cuồng Lực" in item_name or "Kim Cang" in item_name or "Tụ Khí" in item_name or "Thần Hành" in item_name or "Bạo Kích" in item_name or "Cuồng Bạo" in item_name:
		cand_path = "res://Assets/icons/dan_cuong_luc.png"
	elif item_type == "Đan Dược":
		cand_path = "res://Assets/icons/dan_cuong_luc.png" if ("Lực" in item_name or "Cang" in item_name) else "res://Assets/icons/dan_hoi_huyet.png"
	elif "Nhân Sâm" in item_name or "Sâm" in item_name:
		cand_path = "res://Assets/icons/thao_nhan_sam.png"
	elif "U Lan" in item_name or "Hoa" in item_name:
		cand_path = "res://Assets/icons/thao_u_lan_hoa.png"
	elif "Linh Chi" in item_name:
		cand_path = "res://Assets/icons/thao_linh_chi.png"
	elif "Tuyết Liên" in item_name or "Liên" in item_name:
		cand_path = "res://Assets/icons/thao_tuyet_lien.png"
	elif "Linh Thảo" in item_name or "Cỏ" in item_name or item_type == "Thảo Dược":
		cand_path = "res://Assets/icons/thao_linh_thao.png"
	elif "Thanh Đồng" in item_name or "Đồng" in item_name:
		cand_path = "res://Assets/icons/khoang_thanh_dong.png"
	elif "Xích Hỏa" in item_name or "Xích Thiết" in item_name or "Hỏa Thiết" in item_name:
		cand_path = "res://Assets/icons/khoang_xich_thiet.png"
	elif "Bạch Ngân" in item_name or "Ngân" in item_name:
		cand_path = "res://Assets/icons/khoang_bach_ngan.png"
	elif "Tiên Thạch" in item_name:
		cand_path = "res://Assets/icons/khoang_tien_thach.png"
	elif "Linh Thạch" in item_name:
		cand_path = "res://Assets/icons/khoang_linh_thach.png"
	elif "Thiên Ngoại" in item_name:
		cand_path = "res://Assets/icons/khoang_thien_thach.png"
	elif "Nội Đan" in item_name or "Yêu Đan" in item_name or "Tinh Hồn" in item_name:
		cand_path = "res://Assets/icons/item_noi_dan_boss.png"
	elif "Huyết Châu" in item_name or "Hồng Ngọc" in item_name or "Linh Châu" in item_name:
		cand_path = "res://Assets/icons/skill_huyet_chau.png"
	elif "Hỏa Cầu" in item_name or "Chân Hỏa" in item_name:
		cand_path = "res://Assets/icons/skill_hoa_cau.png"
	elif "Cuồng Bạo" in item_name:
		cand_path = "res://Assets/icons/skill_cuong_bao.png"
	elif "Tinh Huyết" in item_name or "Chân Long" in item_name or item_type == "Nguyên Liệu Boss":
		cand_path = "res://Assets/icons/item_tinh_huyet_boss.png"
	elif "Huyền Thiết" in item_name or item_type == "Khoáng Thạch":
		cand_path = "res://Assets/icons/khoang_huyen_thiet.png"
	elif item_type == "Trận Bàn" or "Trận Bàn" in item_name:
		cand_path = "res://Assets/icons/item_tran_ban.png"
	elif "Bảo Kiếm" in item_name or "Kiếm" in item_name or "Thanh Vân" in item_name or item_type == "Pháp Bảo":
		cand_path = "res://Assets/icons/item_bao_kiem.png"
	elif "Mão" in item_name or "Nón" in item_name or item_type == "Nón Mão":
		cand_path = "res://Assets/icons/item_non_mao.png"
	elif "Ngoa" in item_name or "Giày" in item_name or item_type == "Giày":
		cand_path = "res://Assets/icons/item_giay_ngoa.png"
	elif "Ngọc Bội" in item_name or "Hộ Phù" in item_name or item_type == "Phụ Kiện":
		cand_path = "res://Assets/icons_3d/ngoc_boi.png" if ("Ngọc" in item_name or "Hộ Phù" in item_name) else "res://Assets/icons_3d/vong_tay.png"
	elif "Bí Tịch" in item_name or "Kinh" in item_name or item_type == "Công Pháp":
		cand_path = "res://Assets/icons/item_ngoc_gian.png"
	elif "Đạo Bào" in item_name or "Đạo Y" in item_name or "Chiến Giáp" in item_name or item_type == "Y Phục":
		cand_path = "res://Assets/icons/item_dao_bao.png"
	elif "Phi Kiếm" in item_name:
		cand_path = "res://Assets/icons/skill_kt_phi_kiem.png"
	elif "Đa Trọng" in item_name:
		cand_path = "res://Assets/icons/skill_kt_da_trong.png"
	elif "Kiếm Trận" in item_name:
		cand_path = "res://Assets/icons/skill_kt_kiem_tran.png"
	elif "Khai Thiên" in item_name:
		cand_path = "res://Assets/icons/skill_kt_khai_thien.png"
	elif item_type in ["Pháp Khí", "Trang Bị"]:
		cand_path = "res://Assets/icons/item_bao_kiem.png"

	if not cand_path.is_empty() and ResourceLoader.exists(cand_path):
		return load(cand_path) as Texture2D

	return load(FALLBACK_ICON_PATH) as Texture2D

# ==============================================================================
# HỆ THỐNG NÉ TRÁNH / ĐÁNH HỤT THEO CHÊNH LỆCH TỐC ĐỘ (THÂN PHÁP)
# - Mục tiêu có Tốc Độ (Thân Pháp) cao hơn người tấn công:
#   >= 2x -> 25% hụt | >= 3x -> 50% hụt | >= 4x -> 75% hụt | >= 5x -> 100% hụt (không mất máu)
# ==============================================================================
const SPEED_REALM_NAMES: Array[String] = [
	"Luyện Khí", "Trúc Cơ", "Kim Đan", "Nguyên Anh", "Hóa Thần",
	"Luyện Hư", "Hợp Thể", "Đại Thừa", "Độ Kiếp", "Tán Tiên",
	"Chân Tiên", "Kim Tiên", "Đại La Kim Tiên", "Thánh Nhân"
]

static func calc_realm_base_combat_speed(realm_index: int, sub_layer: int = 1) -> float:
	var r_idx: int = clampi(realm_index, 0, SPEED_REALM_NAMES.size() - 1)
	var sub_l: int = clampi(sub_layer, 1, 9)
	var steps: int = r_idx * 9 + (sub_l - 1)
	return 100.0 + float(steps) * 5.0 + floor(pow(float(r_idx), 1.65) * 18.0)

static func estimate_combat_speed_from_realm_text(realm_text: String) -> float:
	var txt: String = realm_text.strip_edges()
	var r_idx: int = 0
	for i in range(SPEED_REALM_NAMES.size() - 1, -1, -1):
		if SPEED_REALM_NAMES[i] in txt:
			r_idx = i
			break
	var sub_l: int = 1
	var t_pos: int = txt.find("Tầng ")
	if t_pos >= 0:
		var tail: String = txt.substr(t_pos + 5).strip_edges()
		var digits: String = ""
		for ch_i in range(tail.length()):
			var ch: String = tail.substr(ch_i, 1)
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				break
		if not digits.is_empty():
			sub_l = clampi(int(digits), 1, 9)
	return calc_realm_base_combat_speed(r_idx, sub_l)

static func get_phap_bao_armor_pierce(quality: String, is_boss_relic: bool = false) -> float:
	var norm_q: String = normalize_quality(quality)
	match norm_q:
		"Thánh Khí":
			return 0.48 if is_boss_relic else 0.40
		"Tiên Thiên Linh Bảo":
			return 0.35 if is_boss_relic else 0.28
		"Hậu Thiên Linh Bảo":
			return 0.24 if is_boss_relic else 0.18
		"Tiên phẩm":
			return 0.15 if is_boss_relic else 0.10
		"Cực phẩm":
			return 0.08 if is_boss_relic else 0.0
		_:
			return 0.0

static func get_entity_armor_pierce(entity: Node) -> float:
	if not is_instance_valid(entity):
		return 0.0
	if entity.has_method("get_total_armor_pierce"):
		return clampf(float(entity.call("get_total_armor_pierce")), 0.0, 0.60)
	var raw_ap = entity.get("armor_pierce_value")
	if raw_ap != null:
		return clampf(float(raw_ap), 0.0, 0.60)
	return 0.0

static func get_entity_combat_speed(entity: Node) -> float:
	if not is_instance_valid(entity):
		return 100.0
	if entity.has_method("get_combat_speed"):
		return maxf(1.0, float(entity.call("get_combat_speed")))
	var raw_cs = entity.get("combat_speed")
	if raw_cs != null and float(raw_cs) > 0.0:
		return maxf(1.0, float(raw_cs))
	if entity.has_method("get_total_move_speed"):
		return maxf(1.0, float(entity.call("get_total_move_speed")))
	return 100.0

static func calc_speed_miss_chance(attacker_speed: float, defender_speed: float) -> float:
	var ratio: float = maxf(0.0, defender_speed) / maxf(1.0, attacker_speed)
	if ratio >= 5.0:
		return 1.00
	if ratio >= 4.0:
		return 0.75
	if ratio >= 3.0:
		return 0.50
	if ratio >= 2.0:
		return 0.25
	return 0.0

static func roll_speed_evasion(attacker: Node, defender: Node) -> Dictionary:
	if not is_instance_valid(attacker) or not is_instance_valid(defender) or attacker == defender:
		return {"missed": false, "chance": 0.0, "ratio": 1.0, "attacker_speed": 100.0, "defender_speed": 100.0}
	var a_spd: float = get_entity_combat_speed(attacker)
	var d_spd: float = get_entity_combat_speed(defender)
	var ratio: float = d_spd / maxf(1.0, a_spd)
	var chance: float = calc_speed_miss_chance(a_spd, d_spd)
	var missed: bool = (chance >= 1.0) or (chance > 0.0 and randf() < chance)
	return {
		"missed": missed,
		"chance": chance,
		"ratio": ratio,
		"attacker_speed": a_spd,
		"defender_speed": d_spd
	}

# ==============================================================================
# HÀNH VI THỰC THỂ RƠI DƯỚI ĐẤT (DROPPED ITEM WORLD NODE BEHAVIOR)
# ==============================================================================
