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

static func format_durability_text(item: Dictionary) -> String:
	if not is_repairable_equipment(item):
		return ""
	ensure_durability(item)
	var cur_d: int = int(item["durability"])
	var max_d: int = int(item["max_durability"])
	var pct: int = int(round(float(cur_d) * 100.0 / float(maxi(1, max_d))))
	if cur_d <= 0:
		return "❌ ĐỘ BỀN: 0/%d (ĐÃ HỎNG — Mất chỉ số! Mang tới Tiệm Rèn [T] sửa)" % max_d
	if pct <= 20:
		return "⚠ Độ bền: %d/%d (%d%% — Sắp hỏng, còn 75%% chỉ số!)" % [cur_d, max_d, pct]
	return "⚒ Độ bền: %d/%d (%d%%)" % [cur_d, max_d, pct]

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
		{"sub_name": "Bảo Kiếm",       "stat": "atk_bonus",         "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Linh Khiên",     "stat": "def_bonus",         "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Trường Tiên",    "stat": "atk_speed_bonus",   "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Linh Trượng",    "stat": "mp_bonus",          "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Huyết Đao",      "stat": "hp_bonus",          "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Linh Phiên",     "stat": "speed_bonus",       "label": "Tăng MOVE_SPEED (Tốc Chạy)"},
		{"sub_name": "Phá Quân Kiếm",  "stat": "crit_chance_bonus", "label": "Tăng Tỷ Lệ Chí Mạng"},
		{"sub_name": "Tru Tiên Ấn",    "stat": "crit_dmg_bonus",    "label": "Tăng Sát Thương Chí Mạng"}
	],
	"Y Phục": [
		{"sub_name": "Đạo Y",          "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Chiến Giáp",     "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Lôi Giáp",       "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Vương Y",        "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Phong Y",        "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Thủy Thần Y",    "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"}
	],
	"Nón Mão": [
		{"sub_name": "Cổ Mão",         "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Thần Mão",       "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Cuồng Mão",      "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Linh Mão",       "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Pháp Mão",       "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Tật Phong Mão",  "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"}
	],
	"Phụ Kiện": [
		{"sub_name": "Ngọc Bội",       "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Hộ Phù",         "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Nhẫn Lực",       "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Vòng Hộ Thể",    "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Linh Nhẫn",      "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"},
		{"sub_name": "Vòng Thần Hành", "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"}
	],
	"Giày": [
		{"sub_name": "Thần Hành Ngoa", "stat": "speed_bonus",     "label": "Tăng MOVE_SPEED (Tốc Chạy)"},
		{"sub_name": "Trọng Ngoa",     "stat": "hp_bonus",        "label": "Tăng MAX_HP (Sinh Lực)"},
		{"sub_name": "Chiến Ngoa",     "stat": "def_bonus",       "label": "Tăng DEF (Phòng Thủ)"},
		{"sub_name": "Phá Cực Ngoa",   "stat": "atk_bonus",       "label": "Tăng ATK (Sát Thương)"},
		{"sub_name": "Linh Ngoa",      "stat": "mp_bonus",        "label": "Tăng MAX_MP (Linh Lực)"},
		{"sub_name": "Lôi Ngoa",       "stat": "atk_speed_bonus", "label": "Tăng ATK_SPEED (Tốc Đánh)"}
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
	{"tab": "Hạ Giới", "min_realm": 0, "cost": 110, "desc": "Pháp bảo Hạ Giới (+30 ATK).", "item": {"type": "Pháp Bảo", "name": "Thượng phẩm Bảo Kiếm", "quality": "Thượng phẩm", "stat_type": "atk_bonus", "stat_label": "+30 ATK", "atk_bonus": 30.0}},

	{"tab": "Thượng Giới", "min_realm": 5, "cost": 300, "desc": "Tăng vĩnh viễn +14 ATK.", "item": {"type": "Đan Dược", "name": "Cực phẩm Cuồng Lực Đan", "quality": "Cực phẩm", "exp_gain": 1200, "stat_label": "+14 ATK Vĩnh Viễn | +1200 EXP", "perm_atk": 14.0}},
	{"tab": "Thượng Giới", "min_realm": 5, "cost": 500, "desc": "Đạo bào phòng ngự (+560 MAX_HP).", "item": {"type": "Y Phục", "name": "Cực phẩm Đạo Y", "quality": "Cực phẩm", "stat_type": "hp_bonus", "stat_label": "+560 HP", "hp_bonus": 560.0}},
	{"tab": "Thượng Giới", "min_realm": 5, "cost": 600, "desc": "Trận bàn cường hóa (+56 ATK).", "item": {"type": "Trận Bàn", "name": "Cực phẩm Sát Thần Trận Bàn", "quality": "Cực phẩm", "stat_type": "atk_bonus", "stat_label": "+56 ATK", "atk_bonus": 56.0}},
	{"tab": "Thượng Giới", "min_realm": 5, "cost": 1000, "desc": "Nguyên liệu Boss hợp luyện Tiên Phẩm!", "item": {"type": "Nguyên Liệu Boss", "name": "Tiên phẩm Yêu Hoàng Nội Đan", "quality": "Tiên phẩm", "stat_label": "Nguyên liệu Boss dùng hợp luyện bậc Tiên Phẩm+"}},

	{"tab": "Tiên Giới", "min_realm": 10, "cost": 2000, "desc": "Tiên đan tăng vĩnh viễn +35 ATK.", "item": {"type": "Đan Dược", "name": "Tiên phẩm Cuồng Lực Đan", "quality": "Tiên phẩm", "exp_gain": 4000, "stat_label": "+35 ATK Vĩnh Viễn | +4000 EXP", "perm_atk": 35.0}},
	{"tab": "Tiên Giới", "min_realm": 10, "cost": 5000, "desc": "Linh bảo Tiên Giới (+425 ATK).", "item": {"type": "Pháp Bảo", "name": "Hậu Thiên Linh Bảo Bảo Kiếm", "quality": "Hậu Thiên Linh Bảo", "stat_type": "atk_bonus", "stat_label": "+425 ATK", "atk_bonus": 425.0}},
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
	var sub: Dictionary = sub_override if not sub_override.is_empty() else sub_list[randi() % sub_list.size()]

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

	gear["stat_label"] = " | ".join(label_parts)
	return gear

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
		var raw_val: float = float(PILL_BASE_VALUES[stat_key]) * mult
		var final_val: Variant
		if stat_key == "perm_atk_speed":
			final_val = snappedf(raw_val, 0.005)
		else:
			final_val = int(round(raw_val))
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

static func create_cong_phap(quality: String, specific_name: String = "", realm_tier: String = "") -> Dictionary:
	var norm_q: String = normalize_quality(quality)
	if not realm_tier.is_empty():
		norm_q = clamp_quality_to_realm(norm_q, realm_tier)
	else:
		norm_q = clamp_quality_to_realm(norm_q, _get_active_realm_suppression())

	var mult: float = float(CRAFT_STAT_SCALES.get(norm_q, 1.0))

	var book_title := specific_name
	if book_title.is_empty():
		var pool: Array = CONG_PHAP_NAMES_BY_QUALITY.get(norm_q, ["Huyền Môn Quy Nguyên Điển"])
		book_title = pool[randi() % pool.size()]

	var item_name := "%s %s" % [norm_q, book_title]

	var hp_reg: int = maxi(1, int(round(1.0 * pow(mult, 0.65))))
	var mp_reg: int = maxi(2, int(round(2.0 * pow(mult, 0.68))))
	var exp_reg: int = maxi(1, int(round(1.0 * pow(mult, 0.62))))

	var atk_bonus: int = maxi(2, int(round(2.0 * mult)))
	var def_bonus: int = maxi(1, int(round(1.0 * mult)))
	var hp_bonus: int = maxi(25, int(round(25.0 * mult)))
	var mp_bonus: int = maxi(20, int(round(20.0 * mult)))

	var stat_label := "+%d ATK, +%d HP, +%d DEF, +%d MP | Hồi %d HP, %d MP, %d EXP/s" % [
		atk_bonus, hp_bonus, def_bonus, mp_bonus, hp_reg, mp_reg, exp_reg
	]

	return {
		"type": "Công Pháp",
		"name": item_name,
		"quality": norm_q,
		"stackable": false,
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

static func get_enhance_success_rate(next_lv: int) -> float:
	if next_lv <= 5:
		return 1.0
	return clampf(1.0 - float(next_lv - 5) * 0.055, 0.45, 0.95)

static func get_enhance_cost(item: Dictionary) -> Dictionary:
	var cur_lv: int = get_enhance_level(item)
	var next_lv: int = mini(MAX_ENHANCE_LEVEL, cur_lv + 1)
	var q_idx: int = maxi(0, QUALITY_TIERS.find(normalize_quality(str(item.get("quality", "Hạ phẩm")))))
	var lt_cost: int = int(round((20.0 + float(next_lv * next_lv) * 14.0) * (1.0 + float(q_idx) * 0.45)))
	var ore_qty: int = 1 + int(floor(float(next_lv - 1) / 3.0))
	return {
		"cur_lv": cur_lv,
		"next_lv": next_lv,
		"lt": lt_cost,
		"ore_qty": ore_qty,
		"rate": get_enhance_success_rate(next_lv)
	}

static func get_dismantle_yield(item: Dictionary) -> Dictionary:
	var norm_q: String = normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var q_idx: int = maxi(0, QUALITY_TIERS.find(norm_q))
	var enh_lv: int = get_enhance_level(item)
	var lt_gain: int = int(round((8.0 + pow(float(q_idx + 1), 2.1) * 9.0) + float(enh_lv) * 12.0))
	var ore_qty: int = 1 + int(floor(float(q_idx) / 2.0)) + int(floor(float(enh_lv) / 4.0))
	return {
		"lt": lt_gain,
		"ore_quality": norm_q,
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
		"stat_label": "Thảo dược quý%s dùng để Luyện Đan [R]" % tag_desc
	}

static func create_ore(quality: String, name_suffix: String = "Thần Thiết", count: int = 1, realm_tag: String = "") -> Dictionary:
	var norm_q := normalize_quality(quality)
	var tag_desc := " [%s]" % realm_tag if not realm_tag.is_empty() else ""
	return {
		"type": "Khoáng Thạch",
		"name": "%s %s" % [norm_q, name_suffix],
		"quality": norm_q,
		"count": maxi(1, count),
		"stat_label": "Khoáng thạch quý%s dùng để Luyện Khí [T]" % tag_desc
	}

static func create_boss_material(quality: String, specific_name: String = "", count: int = 1) -> Dictionary:
	var norm_q := normalize_quality(quality)
	var mat_name := specific_name if not specific_name.is_empty() else ("%s Tinh Hồn Boss" % norm_q)
	return {
		"type": "Nguyên Liệu Boss",
		"name": mat_name,
		"quality": norm_q,
		"count": maxi(1, count),
		"stat_label": "Nguyên liệu cốt lõi từ Boss dùng chế tạo từ Tiên phẩm trở lên"
	}

const FALLBACK_ICON_PATH: String = "res://Assets/thieuanh.png"

## Hàm ánh xạ duy nhất cho CẢ mô hình 3D rơi ra đất (assets_3d/items/<id>.glb)
## VÀ icon 2D trong túi đồ/kho/shop/đấu giá (Assets/icons_3d/<id>.png) -> đồng bộ 100%!
static func resolve_item_asset_id(item_dict: Dictionary) -> String:
	var item_name: String = str(item_dict.get("name", ""))
	var item_type: String = str(item_dict.get("type", ""))
	var qual_idx: int = QUALITY_TIERS.find(normalize_quality(str(item_dict.get("quality", "Hạ phẩm"))))

	# 1. Vũ khí / Pháp Bảo chi tiết & Linh Thạch bậc Tiên trở lên
	if "Đao" in item_name: return "huyet_dao"
	if "Trượng" in item_name: return "linh_truong"
	if "Khiên" in item_name: return "linh_khien"
	if "Tiên" in item_name and ("Trường" in item_name or "Roi" in item_name): return "truong_tien"
	if "Phiên" in item_name: return "linh_phien"
	if "Ấn" in item_name: return "tru_tien_an"
	if "Linh Thạch" in item_name:
		return "linh_thach_tien" if qual_idx >= 4 else "linh_thach"

	# 2. Thảo Dược, Khoáng Thạch, Đan Dược, Nguyên Liệu Boss & Trang Bị đặc thù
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
	if "Hộ Phù" in item_name or "Phù" in item_name: return "ho_phu"
	if "Nhẫn" in item_name: return "nhan_tru_vat"
	if "Vòng" in item_name: return "vong_tay"
	if "Giáp" in item_name: return "chien_giap"

	# 3. Ánh xạ theo nhóm loại (type)
	match item_type:
		"Linh Thạch": return "linh_thach_tien" if qual_idx >= 4 else "linh_thach"
		"Đan Dược": return "binh_dan_duoc"
		"Khoáng Thạch": return "khoang_thach"
		"Thảo Dược": return "thao_duoc"
		"Pháp Bảo", "Pháp Khí", "Trang Bị": return "bao_kiem"
		"Y Phục": return "dao_bao"
		"Nón Mão": return "non_mao"
		"Giày": return "giay_ngoa"
		"Phụ Kiện": return "ngoc_boi"
		"Trận Bàn": return "tran_ban"
		"Công Pháp", "Tâm Pháp": return "ngoc_gian"
		"Nguyên Liệu Boss": return "noi_dan_boss"

	if "Đan" in item_name: return "dan_duoc"
	if "Thảo" in item_name: return "thao_duoc"
	if "Khoáng" in item_name or "Thiết" in item_name or "Ngân" in item_name: return "khoang_thach"
	if "Kiếm" in item_name: return "bao_kiem"
	if "Trận Bàn" in item_name: return "tran_ban"
	if "Mão" in item_name or "Nón" in item_name: return "non_mao"
	if "Ngoa" in item_name or "Giày" in item_name: return "giay_ngoa"
	if "Bí Tịch" in item_name or "Kinh" in item_name: return "ngoc_gian"
	return "ruong_bau"

static func get_item_texture(item_dict: Dictionary) -> Texture2D:
	var path: String = str(item_dict.get("icon", "")).strip_edges()
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D

	# Ưu tiên tuyệt đối ảnh icon render trực tiếp từ 40 mô hình 3D (đồng bộ 100% với vật phẩm rơi ra đất!)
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
	elif "Hộ Phù" in item_name or "Phù" in item_name:
		cand_path = "res://Assets/icons/item_ho_phu.png"
	elif "Nhẫn" in item_name:
		cand_path = "res://Assets/icons/item_nhan_tru_vat.png"
	elif "Ngọc Bội" in item_name or item_type == "Phụ Kiện":
		cand_path = "res://Assets/icons/item_ngoc_boi.png"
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
# HÀNH VI THỰC THỂ RƠI DƯỚI ĐẤT (DROPPED ITEM WORLD NODE BEHAVIOR)
# ==============================================================================
