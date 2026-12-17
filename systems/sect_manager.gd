extends CanvasLayer
## Hệ thống Tông Môn (6 tông môn ứng với 6 hệ nhân vật).
## Khung giao diện nằm trong sect_manager.tscn; script chỉ đổ nội dung động vào ListVBox.
## Dữ liệu lưu trong Global meta "sect_data" (ghi/đọc cùng file save của Global).
##
## API cho hệ thống chiến đấu (player_stats.gd / player_combat.gd):
##   get_evo_bonus(class)      -> +1 cấp tiến hóa kỹ năng nếu cùng hệ sở trường
##   get_skill_dmg_mult(slot)  -> hệ số sát thương theo Tâm Pháp đã đổi
##   get_skill_cd_mult(slot)   -> hệ số hồi chiêu theo Tâm Pháp đã đổi
##   get_passive_value(stat)   -> bị động trấn phái theo chức vị: crit, mp_save, lifesteal
##   cast_ultimate()           -> Tuyệt Kỹ tông môn (từ Chân Truyền)

signal sect_joined(sect_id: String)
signal sect_left(sect_id: String)
signal contribution_changed(amount: int)

const MIN_JOIN_REALM: int = 1            # Trúc Cơ
const REJOIN_COOLDOWN_SEC: int = 86400   # Phản xuất: 24h
const GRACEFUL_COOLDOWN_SEC: int = 3600  # Xuất sư: 1h
const GRACEFUL_MIN_CONTRIB: int = 500
const GRACEFUL_MIN_REALM: int = 2
const GRACEFUL_REFUND_RATE: float = 0.2
const SPECIALTY_DISCOUNT: float = 0.8    # Đúng hệ sở trường: giảm 20% giá Tàng Kinh Các

const ULT_MIN_RANK: int = 2              # Chân Truyền
const ULT_COOLDOWN: float = 45.0
const ULT_MP_PCT: float = 0.3

const SECTS: Dictionary = {
	"thanh_van": {
		"name": "Kiếm Đường — Thanh Vân Tiên Tông", "align": "Thanh Vân Tiên Tông", "class": "Kiếm Tu", "color": Color(0.45, 0.85, 1.0),
		"desc": "Kiếm Đường thuộc Thanh Vân Tiên Tông, chuyên tu kiếm đạo trảm yêu trừ ma.",
		"roster": [["Đường Chủ", "Thanh Vân Đạo Tổ"], ["Trưởng Lão", "Lục Kiếm Tiên"], ["Chân Truyền", "Diệp Phi Dương"], ["Nội Môn", "Lâm Tiểu Vũ"], ["Ngoại Môn", "Hạ Thanh Phong"]],
		"passives": [
			{"rank": 1, "stat": "crit", "val": 0.03, "text": "Kiếm Tâm: +3% bạo kích"},
			{"rank": 2, "stat": "mp_save", "val": 0.08, "text": "Kiếm Ý Thông Minh: -8% hao linh lực kỹ năng"},
			{"rank": 3, "stat": "crit", "val": 0.04, "text": "Vạn Kiếm Triều Tông: +4% bạo kích"}
		],
		"ult": {"name": "Vạn Kiếm Quy Tông", "radius": 300.0, "mult": 6.0, "heal_dmg": 0.0, "heal_hp": 0.0}
	},
	"tu_tieu": {
		"name": "Pháp Đường — Thanh Vân Tiên Tông", "align": "Thanh Vân Tiên Tông", "class": "Pháp Tu", "color": Color(0.75, 0.6, 1.0),
		"desc": "Pháp Đường thuộc Thanh Vân Tiên Tông, tinh thông lôi, băng, hỏa pháp diện rộng.",
		"roster": [["Đường Chủ", "Vô Nhai Trưởng Lão"], ["Trưởng Lão", "Lôi Đình Đạo Trưởng"], ["Chân Truyền", "Phong Vân Tử"], ["Nội Môn", "Ngô Thanh Huyền"], ["Ngoại Môn", "Trần Tiểu Đạo"]],
		"passives": [
			{"rank": 1, "stat": "mp_save", "val": 0.08, "text": "Tụ Linh Quán Đỉnh: -8% hao linh lực kỹ năng"},
			{"rank": 2, "stat": "crit", "val": 0.03, "text": "Lôi Phạt Thiên Uy: +3% bạo kích"},
			{"rank": 3, "stat": "mp_save", "val": 0.10, "text": "Cửu Tiêu Linh Hải: -10% hao linh lực kỹ năng"}
		],
		"ult": {"name": "Cửu Thiên Lôi Phạt", "radius": 420.0, "mult": 5.0, "heal_dmg": 0.0, "heal_hp": 0.0}
	},
	"huyet_sat": {
		"name": "Thể Đường — Thanh Vân Tiên Tông", "align": "Thanh Vân Tiên Tông", "class": "Thể Tu", "color": Color(1.0, 0.4, 0.4),
		"desc": "Thể Đường thuộc Thanh Vân Tiên Tông, lấy chiến đấu và rèn luyện nhục thân làm gốc.",
		"roster": [["Đường Chủ", "Thiết Diện Bổ Đầu"], ["Trưởng Lão", "Quỷ Diện Bà Bà"], ["Chân Truyền", "Mạc Vô Thương"], ["Nội Môn", "Tần Sát Nhi"], ["Ngoại Môn", "Ô Lão Tam"]],
		"passives": [
			{"rank": 1, "stat": "lifesteal", "val": 0.02, "text": "Huyết Khí Hồi Sinh: hút 2% sát thương thành máu"},
			{"rank": 2, "stat": "crit", "val": 0.03, "text": "Sát Ý Ngập Trời: +3% bạo kích"},
			{"rank": 3, "stat": "lifesteal", "val": 0.03, "text": "Huyết Hải Vô Biên: hút thêm 3% sát thương"}
		],
		"ult": {"name": "Huyết Hải Ma Công", "radius": 340.0, "mult": 5.0, "heal_dmg": 0.15, "heal_hp": 0.0}
	},
	"tieu_dao": {
		"name": "Đan Đường — Thanh Vân Tiên Tông", "align": "Thanh Vân Tiên Tông", "class": "Luyện Đan", "color": Color(0.5, 1.0, 0.7),
		"desc": "Đan Đường thuộc Thanh Vân Tiên Tông, thông thạo luyện đan, hồi phục và hỏa công.",
		"roster": [["Đường Chủ", "Dược Lão"], ["Trưởng Lão", "Dược Vương Cốc Chủ"], ["Chân Truyền", "Bạch Linh Nhi"], ["Nội Môn", "Cố Thanh Hà"], ["Ngoại Môn", "Mộc Tiểu Thảo"]],
		"passives": [
			{"rank": 1, "stat": "mp_save", "val": 0.08, "text": "Dược Khí Dưỡng Thần: -8% hao linh lực kỹ năng"},
			{"rank": 2, "stat": "lifesteal", "val": 0.02, "text": "Hồi Xuân Thuật: hút 2% sát thương thành máu"},
			{"rank": 3, "stat": "mp_save", "val": 0.08, "text": "Đan Hỏa Thuần Thanh: -8% hao linh lực kỹ năng"}
		],
		"ult": {"name": "Đan Hỏa Phần Thiên", "radius": 340.0, "mult": 4.5, "heal_dmg": 0.0, "heal_hp": 0.2}
	},
	"thien_cong": {
		"name": "Khí Đường — Thanh Vân Tiên Tông", "align": "Thanh Vân Tiên Tông", "class": "Luyện Khí", "color": Color(1.0, 0.8, 0.35),
		"desc": "Khí Đường thuộc Thanh Vân Tiên Tông, chuyên rèn pháp bảo, thần binh bậc nhất.",
		"roster": [["Đường Chủ", "Thiết Tâm Chân Nhân"], ["Trưởng Lão", "Thần Binh Đại Sư"], ["Chân Truyền", "Cơ Quan Tử"], ["Nội Môn", "Đồng Tiểu Thiết"], ["Ngoại Môn", "Lô Tiểu Hỏa"]],
		"passives": [
			{"rank": 1, "stat": "crit", "val": 0.03, "text": "Thần Binh Cộng Minh: +3% bạo kích"},
			{"rank": 2, "stat": "lifesteal", "val": 0.02, "text": "Linh Giáp Hộ Thể: hút 2% sát thương thành máu"},
			{"rank": 3, "stat": "crit", "val": 0.03, "text": "Bách Luyện Thành Cương: +3% bạo kích"}
		],
		"ult": {"name": "Vạn Binh Triều Tông", "radius": 340.0, "mult": 5.5, "heal_dmg": 0.0, "heal_hp": 0.0}
	},
	"huyen_co": {
		"name": "Trận Đường — Thanh Vân Tiên Tông", "align": "Thanh Vân Tiên Tông", "class": "Trận Pháp", "color": Color(0.35, 0.95, 0.8),
		"desc": "Trận Đường thuộc Thanh Vân Tiên Tông, bày trận khóa địa, lấy trí thắng lực.",
		"roster": [["Đường Chủ", "Huyền Cơ Trưởng Lão"], ["Trưởng Lão", "Bát Quái Đạo Nhân"], ["Chân Truyền", "Gia Cát Minh Nguyệt"], ["Nội Môn", "Vân Tiểu Trận"], ["Ngoại Môn", "Triệu Tiểu Phù"]],
		"passives": [
			{"rank": 1, "stat": "mp_save", "val": 0.08, "text": "Trận Văn Tiết Linh: -8% hao linh lực kỹ năng"},
			{"rank": 2, "stat": "crit", "val": 0.03, "text": "Thiên Cơ Diệu Toán: +3% bạo kích"},
			{"rank": 3, "stat": "mp_save", "val": 0.08, "text": "Cửu Cung Tụ Linh: -8% hao linh lực kỹ năng"}
		],
		"ult": {"name": "Cửu Cung Đại Trận", "radius": 480.0, "mult": 4.5, "heal_dmg": 0.0, "heal_hp": 0.0}
	}
}

const RANKS: Array[Dictionary] = [
	{"name": "Ngoại Môn Đệ Tử", "min": 0},
	{"name": "Nội Môn Đệ Tử", "min": 300},
	{"name": "Chân Truyền Đệ Tử", "min": 1500},
	{"name": "Trưởng Lão", "min": 6000}
]

const DAILY_MISSIONS: Array[Dictionary] = [
	{"id": "sm_kill", "name": "Trừ Yêu Hộ Tông", "desc": "Tiêu diệt 10 yêu thú.", "type": "kill_monster", "target": 10, "contribution": 40, "exp": 120},
	{"id": "sm_boss", "name": "Trảm Yêu Vương", "desc": "Tiêu diệt 1 Boss.", "type": "kill_boss", "target": 1, "contribution": 90, "exp": 300},
	{"id": "sm_gather", "name": "Thu Thập Linh Liệu", "desc": "Thu thập 8 nguyên liệu.", "type": "gather", "target": 8, "contribution": 30, "exp": 80},
	{"id": "sm_craft", "name": "Luyện Chế Cống Phẩm", "desc": "Luyện chế 3 vật phẩm.", "type": "craft", "target": 3, "contribution": 50, "exp": 150}
]

# Mục có "buff" là Tâm Pháp: mua 1 lần, lưu trong dữ liệu tông môn và cộng vào chiến đấu vĩnh viễn
# (chỉ có hiệu lực khi còn ở đúng tông môn). buff.slot = kỹ năng 1-4, buff.dmg = +% sát thương, buff.cd = +% hồi chiêu (âm = nhanh hơn).
# Mục không có "buff" là vật phẩm bỏ vào túi. sect = "" nghĩa là mọi tông môn.
const SHOP: Array[Dictionary] = [
	{"id": "all_pill", "sect": "", "name": "Tụ Khí Đan", "cost": 20, "min_rank": 0, "limit": -1,
		"item": {"name": "Hạ phẩm Tụ Khí Đan", "type": "Đan Dược", "quality": "Hạ phẩm", "count": 1, "hp_restore": 80, "mp_restore": 50, "exp_gain": 60, "stat_label": "Hồi 80 HP, 50 MP & +60 EXP"}},
	{"id": "all_pill2", "sect": "", "name": "Trúc Cơ Đan", "cost": 150, "min_rank": 1, "limit": -1,
		"item": {"name": "Trung phẩm Trúc Cơ Đan", "type": "Đan Dược", "quality": "Trung phẩm", "count": 1, "hp_restore": 220, "mp_restore": 140, "exp_gain": 260, "stat_label": "Hồi 220 HP, 140 MP & +260 EXP"}},
	{"id": "tv_tp1", "sect": "thanh_van", "name": "Thanh Vân Kiếm Quyết", "cost": 400, "min_rank": 1, "limit": 1, "buff": {"slot": 2, "dmg": 0.12}},
	{"id": "tv_tp2", "sect": "thanh_van", "name": "Vạn Kiếm Quy Tông Quyết", "cost": 900, "min_rank": 2, "limit": 1, "buff": {"slot": 4, "cd": -0.10}},
	{"id": "tt_tp1", "sect": "tu_tieu", "name": "Tử Tiêu Lôi Điển", "cost": 400, "min_rank": 1, "limit": 1, "buff": {"slot": 1, "dmg": 0.12}},
	{"id": "tt_tp2", "sect": "tu_tieu", "name": "Cửu Thiên Huyền Băng Quyết", "cost": 900, "min_rank": 2, "limit": 1, "buff": {"slot": 4, "cd": -0.10}},
	{"id": "hs_tp1", "sect": "huyet_sat", "name": "Huyết Sát Ma Công", "cost": 400, "min_rank": 1, "limit": 1, "buff": {"slot": 3, "dmg": 0.12}},
	{"id": "hs_tp2", "sect": "huyet_sat", "name": "Bất Diệt Ma Thể Quyết", "cost": 900, "min_rank": 2, "limit": 1, "buff": {"slot": 2, "cd": -0.10}},
	{"id": "td_tp1", "sect": "tieu_dao", "name": "Tiêu Dao Du Kinh", "cost": 400, "min_rank": 1, "limit": 1, "buff": {"slot": 1, "dmg": 0.12}},
	{"id": "td_tp2", "sect": "tieu_dao", "name": "Hồi Xuân Đan Kinh", "cost": 900, "min_rank": 2, "limit": 1, "buff": {"slot": 4, "cd": -0.10}},
	{"id": "tc_tp1", "sect": "thien_cong", "name": "Thiên Công Khai Vật Kinh", "cost": 400, "min_rank": 1, "limit": 1, "buff": {"slot": 1, "dmg": 0.12}},
	{"id": "tc_tp2", "sect": "thien_cong", "name": "Thần Binh Bách Luyện Quyết", "cost": 900, "min_rank": 2, "limit": 1, "buff": {"slot": 3, "cd": -0.10}},
	{"id": "hc_tp1", "sect": "huyen_co", "name": "Huyền Cơ Trận Kinh", "cost": 400, "min_rank": 1, "limit": 1, "buff": {"slot": 1, "dmg": 0.12}},
	{"id": "hc_tp2", "sect": "huyen_co", "name": "Cửu Cung Diệt Trận Quyết", "cost": 900, "min_rank": 2, "limit": 1, "buff": {"slot": 3, "cd": -0.10}}
]

@onready var btn_sect: Button = $BtnSect
@onready var btn_ult: Button = $BtnUlt
@onready var window: PanelContainer = $SectWindow
@onready var info_label: Label = $SectWindow/MainVBox/InfoLabel
@onready var btn_close: Button = $SectWindow/MainVBox/HeaderHBox/CloseBtn
@onready var btn_tab_hall: Button = $SectWindow/MainVBox/TabHBox/BtnTabHall
@onready var btn_tab_mission: Button = $SectWindow/MainVBox/TabHBox/BtnTabMission
@onready var btn_tab_library: Button = $SectWindow/MainVBox/TabHBox/BtnTabLibrary
@onready var list_vbox: VBoxContainer = $SectWindow/MainVBox/ScrollList/ListVBox
@onready var confirm_panel: PanelContainer = $ConfirmPanel
@onready var confirm_label: Label = $ConfirmPanel/ConfirmVBox/ConfirmLabel
@onready var btn_confirm_yes: Button = $ConfirmPanel/ConfirmVBox/ConfirmButtons/BtnConfirmYes
@onready var btn_confirm_no: Button = $ConfirmPanel/ConfirmVBox/ConfirmButtons/BtnConfirmNo

var is_ui_open: bool = false
var current_tab: String = "hall"
var _pending_confirm: Callable = Callable()
var _ult_cd: float = 0.0
var _ult_poll: float = 0.0

func _lt(key: String, fallback: String = "", args: Array = []) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		var r: String = str(loc.call("t", key, args))
		if not r.is_empty() and r != key:
			return r
	var out: String = fallback if not fallback.is_empty() else key
	for i in range(args.size()):
		out = out.replace("{%d}" % i, str(args[i]))
	return out

func _ltx(text: String) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _apply_static_localized_labels() -> void:
	if is_instance_valid(btn_sect):
		btn_sect.text = _lt("SM_BTN_SECT", "Tông")
	if is_instance_valid(window):
		var t_lbl := window.get_node_or_null("MainVBox/HeaderHBox/Title") as Label
		if t_lbl:
			t_lbl.text = _lt("SM_WIN_TITLE", "✦ TÔNG MÔN ✦")
	if is_instance_valid(btn_tab_hall):
		btn_tab_hall.text = _lt("SM_BTN_HALL", "🏯 Đại Điện")
	if is_instance_valid(btn_tab_mission):
		btn_tab_mission.text = _lt("SM_BTN_MISSION", "📜 Nhiệm Vụ Tông Môn")
	if is_instance_valid(btn_tab_library):
		btn_tab_library.text = _lt("SM_BTN_LIBRARY", "📚 Tàng Kinh Các")
	if is_instance_valid(btn_confirm_yes):
		btn_confirm_yes.text = _lt("SM_CONF_YES", "Xác Nhận")
	if is_instance_valid(btn_confirm_no):
		btn_confirm_no.text = _lt("SM_CONF_NO", "Hủy")

func _on_language_changed(_lang: String) -> void:
	_apply_static_localized_labels()
	_update_ult_button()
	if is_ui_open:
		_refresh()

func _ready() -> void:
	layer = 53
	if is_instance_valid(window):
		UITheme.apply_ancient_window(window, Vector2(760, 500))
		UITheme.ensure_modal_backdrop(self, window)
		Global.register_focusable_ui(self, window)
		var smv := window.get_node_or_null("MainVBox") as VBoxContainer
		if smv and not smv.get_node_or_null("XianxiaHeaderDivider"):
			var div := UITheme.make_header_divider()
			smv.add_child(div)
			var shb := smv.get_node_or_null("HeaderHBox")
			if shb:
				smv.move_child(div, shb.get_index() + 1)
	if is_instance_valid(confirm_panel):
		UITheme.attach_responsive_window(confirm_panel, Vector2(440, 220), 0.88, 0.72)
		confirm_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_INK_DARK, 3, 10, 16))
		UITheme.decorate_xianxia_panel(confirm_panel, UITheme.GOLD_BRIGHT, 14.0, true)
		if is_instance_valid(btn_confirm_yes):
			UITheme.apply_gold_button(btn_confirm_yes, true, Color(0.35, 0.96, 0.65))
		if is_instance_valid(btn_confirm_no):
			UITheme.apply_gold_button(btn_confirm_no, false, Color(1.0, 0.45, 0.40))
	if is_instance_valid(btn_close):
		UITheme.apply_close_button(btn_close)
	var th: float = 40.0 if UITheme.is_mobile() else 34.0
	for tb in [btn_tab_hall, btn_tab_library]:
		if is_instance_valid(tb):
			tb.custom_minimum_size = Vector2(0, th)
			tb.focus_mode = Control.FOCUS_NONE
			UITheme.apply_gold_button(tb, false)
	if is_instance_valid(btn_sect):
		btn_sect.visible = false
	if is_instance_valid(btn_tab_mission):
		btn_tab_mission.visible = false
	btn_sect.pressed.connect(toggle_ui)
	btn_ult.pressed.connect(cast_ultimate)
	btn_close.pressed.connect(close_ui)
	btn_tab_hall.pressed.connect(_switch_tab.bind("hall"))
	btn_tab_mission.pressed.connect(_switch_tab.bind("mission"))
	btn_tab_library.pressed.connect(_switch_tab.bind("library"))
	btn_confirm_yes.pressed.connect(_on_confirm_yes)
	btn_confirm_no.pressed.connect(_hide_confirm)
	_apply_static_localized_labels()
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)

func _process(delta: float) -> void:
	if _ult_cd > 0.0:
		_ult_cd = maxf(0.0, _ult_cd - delta)
	_ult_poll -= delta
	if _ult_poll <= 0.0:
		_ult_poll = 0.25
		_update_ult_button()

# ==============================================================================
# DỮ LIỆU
# ==============================================================================
func _default_data() -> Dictionary:
	return {
		"sect_id": "", "contribution": 0, "total_contribution": 0,
		"join_time": 0, "cooldown_until": 0, "daily_date": "",
		"daily": {}, "bought": {}
	}

func _data() -> Dictionary:
	var d: Dictionary
	if Global.has_meta("sect_data") and Global.get_meta("sect_data") is Dictionary:
		d = Global.get_meta("sect_data")
	else:
		d = _default_data()
		Global.set_meta("sect_data", d)
	var defaults: Dictionary = _default_data()
	for k in defaults.keys():
		if not d.has(k):
			d[k] = defaults[k]
	_check_daily_reset(d)
	return d

func _check_daily_reset(d: Dictionary) -> void:
	var today: String = Time.get_date_string_from_system()
	var prev_date: String = str(d.get("daily_date", ""))
	if prev_date.is_empty() or today > prev_date:
		d["daily_date"] = today
		d["daily"] = {}

func is_in_sect() -> bool:
	return str(_data()["sect_id"]) != ""

func get_sect_id() -> String:
	return str(_data()["sect_id"])

func get_contribution() -> int:
	return int(_data()["contribution"])

func get_rank_index() -> int:
	var total: int = int(_data()["total_contribution"])
	var idx: int = 0
	for i in range(RANKS.size()):
		if total >= int(RANKS[i]["min"]):
			idx = i
	return idx

func get_rank_name() -> String:
	if not is_in_sect():
		return "Tán Tu"
	return str(RANKS[get_rank_index()]["name"])

func _get_player() -> Node:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("player", true, false)

func _toast(text: String, color: Color) -> void:
	var p: Node = _get_player()
	if p != null and p.has_method("show_floating_text"):
		var pos: Variant = p.global_position if p is Node3D else (p.global_position + Vector2(0, -170))
		p.show_floating_text(pos, text, color)

func _mission_state(d: Dictionary, m_id: String) -> Dictionary:
	var daily: Dictionary = d["daily"]
	if not daily.has(m_id):
		daily[m_id] = {"current": 0, "claimed": false}
	return daily[m_id]

# ==============================================================================
# API CHIẾN ĐẤU: TIẾN HÓA / TÂM PHÁP / BỊ ĐỘNG
# ==============================================================================
func get_specialty_class() -> String:
	var sid: String = get_sect_id()
	if sid == "" or not SECTS.has(sid):
		return ""
	return str(SECTS[sid]["class"])

func is_specialty(player_class: String) -> bool:
	return get_specialty_class() != "" and get_specialty_class() == player_class

func get_evo_bonus(player_class: String) -> int:
	return 1 if is_specialty(player_class) else 0

func _owned_buffs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var d: Dictionary = _data()
	var sid: String = str(d["sect_id"])
	if sid == "":
		return result
	var bought: Dictionary = d["bought"]
	for entry in SHOP:
		if not entry.has("buff") or str(entry["sect"]) != sid:
			continue
		if int(bought.get(str(entry["id"]), 0)) > 0:
			result.append(entry["buff"])
	return result

func get_skill_dmg_mult(slot: int) -> float:
	var bonus: float = 0.0
	for b in _owned_buffs():
		if int(b["slot"]) == slot:
			bonus += float(b.get("dmg", 0.0))
	return 1.0 + bonus

func get_skill_cd_mult(slot: int) -> float:
	var bonus: float = 0.0
	for b in _owned_buffs():
		if int(b["slot"]) == slot:
			bonus += float(b.get("cd", 0.0))
	return maxf(0.5, 1.0 + bonus)

func get_passive_value(stat: String) -> float:
	var sid: String = get_sect_id()
	if sid == "" or not SECTS.has(sid):
		return 0.0
	var rank_idx: int = get_rank_index()
	var total: float = 0.0
	for pas in (SECTS[sid]["passives"] as Array):
		if str(pas["stat"]) == stat and rank_idx >= int(pas["rank"]):
			total += float(pas["val"])
	return total

# ==============================================================================
# TUYỆT KỸ TÔNG MÔN
# ==============================================================================
func can_use_ult() -> bool:
	return is_in_sect() and get_rank_index() >= ULT_MIN_RANK

func _update_ult_button() -> void:
	var p: Node = _get_player()
	var should_show: bool = p != null and can_use_ult()
	btn_ult.visible = should_show
	if not should_show:
		return
	var ult: Dictionary = SECTS[get_sect_id()]["ult"]
	btn_ult.tooltip_text = _ltx(str(ult["name"]))
	btn_ult.text = _ltx("Tuyệt Kỹ") if _ult_cd <= 0.0 else str(int(ceil(_ult_cd)))
	btn_ult.modulate = Color.WHITE if _ult_cd <= 0.0 else Color(0.6, 0.6, 0.6)

func cast_ultimate() -> void:
	if not can_use_ult() or _ult_cd > 0.0:
		return
	var p: Node = _get_player()
	if p == null:
		return
	var cost: int = int(float(p.MAX_MP) * ULT_MP_PCT)
	if int(p.current_mp) < cost:
		_toast(_lt("SM_ULT_LOW_MP", "Linh lực không đủ để thi triển Tuyệt Kỹ!"), Color(0.3, 0.7, 1.0))
		return
	var ult: Dictionary = SECTS[get_sect_id()]["ult"]
	var radius: float = float(ult["radius"])
	var color: Color = SECTS[get_sect_id()]["color"]
	var dmg: int = int(float(p.get_total_atk()) * float(ult["mult"]))
	p.current_mp = int(p.current_mp) - cost
	p.update_player_overhead_ui()
	_ult_cd = ULT_COOLDOWN
	GameSFX.play("slam", -3.0)

	var total_dealt: int = 0
	if p is Node3D:
		var p3d := p as Node3D
		var r3d: float = maxf(6.5, radius / 45.0)
		SkillVFX3D.spawn_explosion(p3d.get_parent(), p3d.global_position, color, r3d)
		for m in get_tree().get_nodes_in_group("monster"):
			if is_instance_valid(m) and m is Node3D and p3d.global_position.distance_to(m.global_position) <= r3d:
				if m.has_method("take_damage"):
					m.call("take_damage", dmg)
					SkillVFX3D.spawn_damage_text(p3d.get_parent(), m.global_position + Vector3(0, 1.4, 0), dmg, true)
					total_dealt += dmg
	var heal: int = int(float(total_dealt) * float(ult["heal_dmg"])) + int(float(p.MAX_HP) * float(ult["heal_hp"]))
	if heal > 0:
		p.current_hp = mini(int(p.MAX_HP), int(p.current_hp) + heal)
		p.update_player_overhead_ui()
	_toast("✦ " + _ltx(str(ult["name"])) + "!", color)
	_update_ult_button()

func _sync_quest_tracker() -> void:
	var qm: Node = get_node_or_null("/root/QuestManager")
	if qm != null and qm.has_method("refresh_sect_tracker"):
		qm.refresh_sect_tracker()

func get_tracker_mission_info() -> Dictionary:
	if not is_in_sect():
		return {}
	var d: Dictionary = _data()
	# Ưu tiên nhiệm vụ đã hoàn thành (đủ nhận) chưa nhận
	for m in DAILY_MISSIONS:
		var st: Dictionary = _mission_state(d, str(m["id"]))
		if not bool(st["claimed"]) and int(st["current"]) >= int(m["target"]):
			return {
				"name": str(m["name"]),
				"current": int(st["current"]),
				"target": int(m["target"]),
				"ready": true
			}
	# Nếu không có cái nào đủ nhận, lấy nhiệm vụ đang làm đầu tiên
	for m in DAILY_MISSIONS:
		var st: Dictionary = _mission_state(d, str(m["id"]))
		if not bool(st["claimed"]):
			return {
				"name": str(m["name"]),
				"current": int(st["current"]),
				"target": int(m["target"]),
				"ready": false
			}
	# Toàn bộ nhiệm vụ trong ngày đã nhận thưởng hết
	return {
		"name": _lt("SM_TRK_ALL_DONE", "Toàn bộ hoàn thành!"),
		"current": 4,
		"target": 4,
		"all_done": true
	}

# ==============================================================================
# LOGIC: GIA NHẬP / RỜI / CỐNG HIẾN
# ==============================================================================
func can_join_error(sect_id: String) -> String:
	if not SECTS.has(sect_id):
		return _lt("SM_ERR_NO_SECT", "Tông môn không tồn tại.")
	var d: Dictionary = _data()
	if str(d["sect_id"]) != "":
		return _lt("SM_ERR_HAS_SECT", "Bạn đã có tông môn, hãy rời khỏi trước.")
	if Global.realm_index < MIN_JOIN_REALM:
		return _lt("SM_ERR_REALM_JOIN", "Cần đạt Trúc Cơ Kỳ mới được bái nhập tông môn.")
	var remain: int = int(d["cooldown_until"]) - int(Time.get_unix_time_from_system())
	if remain > 0:
		return _lt("SM_ERR_JOIN_CD", "Chưa thể bái sư mới, còn {0}.", [_format_time(remain)])
	return ""

func join_sect(sect_id: String) -> bool:
	var err: String = can_join_error(sect_id)
	if err != "":
		_toast(err, Color(1.0, 0.5, 0.4))
		return false
	var d: Dictionary = _data()
	d["sect_id"] = sect_id
	d["contribution"] = 0
	d["total_contribution"] = 0
	d["join_time"] = int(Time.get_unix_time_from_system())
	d["daily"] = {}
	var p: Node = _get_player()
	if p and p.has_method("set_class"):
		p.call("set_class", str(SECTS[sect_id]["class"]))
	GameSFX.play("heal", -2.0)
	_toast(_lt("SM_JOIN_OK", "✦ Bái nhập {0}!", [_ltx(str(SECTS[sect_id]["name"]))]), Color(0.5, 0.95, 1.0))
	sect_joined.emit(sect_id)
	_refresh_player_skill_names()
	_refresh()
	_sync_quest_tracker()
	return true

func get_switch_hall_cost() -> int:
	return 100 * (Global.realm_index + 1)

func switch_hall(new_sect_id: String, use_linh_thach: bool) -> bool:
	if not SECTS.has(new_sect_id):
		return false
	var d: Dictionary = _data()
	var old_id: String = str(d["sect_id"])
	if old_id == "":
		return join_sect(new_sect_id)
	if old_id == new_sect_id:
		_toast(_lt("SM_ALREADY_HALL", "Bạn đã thuộc {0} rồi!", [_ltx(str(SECTS[new_sect_id]["name"]))]), Color(1.0, 0.85, 0.3))
		return false

	var p: Node = _get_player()
	if use_linh_thach:
		var cost: int = get_switch_hall_cost()
		if not Global.spend_linh_thach(cost):
			GameSFX.play("slam", -6.0)
			_toast(_lt("SM_ERR_SWITCH_LT", "Không đủ {0} Linh Thạch để nhờ Chưởng Môn hộ pháp!", [cost]), Color(1.0, 0.35, 0.35))
			return false
	else:
		if Global.realm_index > 0:
			Global.realm_index -= 1
		Global.sub_layer = 1
		Global.player_exp = 0
		if p:
			p.set("realm_index", Global.realm_index)
			p.set("sub_layer", 1)
			p.set("current_exp", 0)
			if p.has_method("update_canh_gioi_name"):
				p.call("update_canh_gioi_name")
			if p.has_method("recalculate_stats"):
				p.call("recalculate_stats")
			if p.has_method("save_data_to_global"):
				p.call("save_data_to_global")

	d["contribution"] = int(float(int(d["contribution"])) * 0.5)
	d["sect_id"] = new_sect_id
	if p and p.has_method("set_class"):
		p.call("set_class", str(SECTS[new_sect_id]["class"]))

	GameSFX.play("rune", -2.0)
	var msg: String = _lt("SM_SWITCH_OK", "✦ Đổi sang {0}! (-50% Cống Hiến{1})", [
		_ltx(str(SECTS[new_sect_id]["name"])),
		_lt("SM_SWITCH_KEEP", ", Chưởng Môn hộ pháp giữ nguyên Tu Vi") if use_linh_thach else _lt("SM_SWITCH_DROP", ", Giảm 1 Đại Cảnh Giới")
	])
	_toast(msg, Color(0.45, 0.95, 1.0) if use_linh_thach else Color(1.0, 0.55, 0.25))
	sect_joined.emit(new_sect_id)
	_refresh_player_skill_names()
	_refresh()
	_sync_quest_tracker()
	return true

func can_graceful_leave() -> bool:
	return get_contribution() >= GRACEFUL_MIN_CONTRIB and Global.realm_index >= GRACEFUL_MIN_REALM

func leave_sect(graceful: bool) -> void:
	var d: Dictionary = _data()
	var old_id: String = str(d["sect_id"])
	if old_id == "":
		return
	if graceful and not can_graceful_leave():
		_toast(_lt("SM_ERR_GRACEFUL", "Chưa đủ điều kiện Xuất Sư."), Color(1.0, 0.5, 0.4))
		return
	var now: int = int(Time.get_unix_time_from_system())
	if graceful:
		var refund: int = int(float(int(d["contribution"])) * GRACEFUL_REFUND_RATE)
		d["cooldown_until"] = now + GRACEFUL_COOLDOWN_SEC
		if refund > 0:
			_give_item({"name": "Hạ phẩm Linh Thạch (Khóa)", "type": "Linh Thạch", "quality": "Hạ phẩm", "count": refund, "is_bound": true, "stackable": true})
		_toast(_lt("SM_LEAVE_OK", "Xuất sư thành công, hoàn {0} Linh Thạch.", [refund]), Color(0.6, 0.95, 0.7))
	else:
		d["cooldown_until"] = now + REJOIN_COOLDOWN_SEC
		_toast(_lt("SM_DEFECT_OK", "Bạn đã phản xuất tông môn!"), Color(1.0, 0.4, 0.3))
	d["sect_id"] = ""
	d["contribution"] = 0
	d["total_contribution"] = 0
	d["daily"] = {}
	d["bought"] = {}
	_ult_cd = 0.0
	GameSFX.play("equip", -6.0)
	sect_left.emit(old_id)
	_refresh_player_skill_names()
	_refresh()
	_sync_quest_tracker()

func _refresh_player_skill_names() -> void:
	var p: Node = _get_player()
	if p == null:
		return
	var hud: Node = p.get("hud_node") if p.get("hud_node") != null else null
	if hud != null and hud.has_method("refresh_skill_hud_names"):
		hud.refresh_skill_hud_names()

func add_contribution(amount: int) -> void:
	if amount <= 0 or not is_in_sect():
		return
	var d: Dictionary = _data()
	d["contribution"] = int(d["contribution"]) + amount
	d["total_contribution"] = int(d["total_contribution"]) + amount
	contribution_changed.emit(int(d["contribution"]))

# Được QuestManager gọi mỗi khi có tiến độ (kill_monster, kill_boss, gather, craft, ...)
func on_progress(target_type: String, amount: int) -> void:
	if not is_in_sect():
		return
	var d: Dictionary = _data()
	var changed: bool = false
	for m in DAILY_MISSIONS:
		if str(m["type"]) != target_type:
			continue
		var st: Dictionary = _mission_state(d, str(m["id"]))
		if bool(st["claimed"]) or int(st["current"]) >= int(m["target"]):
			continue
		st["current"] = mini(int(m["target"]), int(st["current"]) + amount)
		changed = true
		if int(st["current"]) >= int(m["target"]):
			GameSFX.play("rune", -3.0)
			_toast(_lt("SM_MISSION_DONE", "✦ Hoàn thành nhiệm vụ tông môn: {0}", [_ltx(str(m["name"]))]), Color(0.5, 0.95, 1.0))
	if changed:
		_sync_quest_tracker()
		if is_ui_open:
			_refresh()

# Phần thưởng nhiệm vụ tông môn tăng theo giới vực của người chơi (Hạ / Thượng / Tiên Giới)
const MISSION_TIER_EXP_MULT: Array[float] = [1.3, 13.0, 65.0]
const MISSION_TIER_STONE_QUAL: Array[String] = ["Hạ phẩm", "Trung phẩm", "Thượng phẩm"]
const MISSION_STONES: Dictionary = {
	"sm_kill": [18, 8, 3],
	"sm_boss": [30, 15, 6],
	"sm_gather": [15, 6, 3],
	"sm_craft": [24, 10, 4]
}

func _mission_tier_idx() -> int:
	var r: int = int(Global.realm_index)
	return 0 if r <= 4 else (1 if r <= 9 else 2)

func get_mission_exp(m: Dictionary) -> int:
	return int(round(float(int(m["exp"])) * MISSION_TIER_EXP_MULT[_mission_tier_idx()]))

func get_mission_stone_count(m: Dictionary) -> int:
	var arr: Array = MISSION_STONES.get(str(m["id"]), [10, 5, 2])
	return int(arr[_mission_tier_idx()])

func get_mission_stone_quality() -> String:
	return MISSION_TIER_STONE_QUAL[_mission_tier_idx()]

func claim_mission(m_id: String) -> void:
	var d: Dictionary = _data()
	for m in DAILY_MISSIONS:
		if str(m["id"]) != m_id:
			continue
		var st: Dictionary = _mission_state(d, m_id)
		if bool(st["claimed"]) or int(st["current"]) < int(m["target"]):
			return
		var m_exp: int = get_mission_exp(m)
		var m_stone: int = get_mission_stone_count(m)
		var m_qual: String = get_mission_stone_quality()
		var st_item: Dictionary = VatPham.create_spirit_stone(m_qual, m_stone, "", true) if m_stone > 0 else {}
		if m_stone > 0 and not Global.can_add_item_to_inventory(st_item):
			GameSFX.play("slam", -6.0)
			_toast(_lt("SM_MISSION_BAG_FULL", "Túi đồ đã đầy (49/49 ô), hãy dọn túi trước khi nhận thưởng Tông Môn!"), Color(1.0, 0.38, 0.35))
			return
		st["claimed"] = true
		var old_rank: int = get_rank_index()
		add_contribution(int(m["contribution"]))
		var p: Node = _get_player()
		if p != null and p.has_method("add_exp"):
			p.add_exp(m_exp)
		if m_stone > 0:
			st_item["_skip_gather_quest"] = true
			_give_item(st_item)
		GameSFX.play("heal", -2.0)
		_toast(_lt("SM_MISSION_CLAIM_OK", "✦ +{0} Cống Hiến, +{1} Tu Vi, +{2} {3} Linh Thạch (Khóa)", [int(m["contribution"]), m_exp, m_stone, _ltx(m_qual)]), Color(0.5, 1.0, 0.7))
		if get_rank_index() > old_rank:
			_toast(_lt("SM_RANK_UP", "✦ Thăng chức: {0}", [_ltx(get_rank_name())]), Color(1.0, 0.9, 0.4))
		_sync_quest_tracker()
		_refresh()
		return

func get_item_cost(entry: Dictionary) -> int:
	var cost: int = int(entry["cost"])
	var p: Node = _get_player()
	if p != null and str(entry["sect"]) != "" and is_specialty(str(p.get("selected_class"))):
		cost = int(round(float(cost) * SPECIALTY_DISCOUNT))
	return cost

func buy_item(shop_id: String) -> void:
	var d: Dictionary = _data()
	for entry in SHOP:
		if str(entry["id"]) != shop_id:
			continue
		var sid: String = str(entry["sect"])
		if sid != "" and sid != str(d["sect_id"]):
			return
		if get_rank_index() < int(entry["min_rank"]):
			_toast(_lt("SM_SHOP_LOW_RANK", "Chức vị chưa đủ để đổi vật phẩm này."), Color(1.0, 0.5, 0.4))
			return
		var bought: Dictionary = d["bought"]
		var times: int = int(bought.get(shop_id, 0))
		var limit: int = int(entry["limit"])
		if limit >= 0 and times >= limit:
			_toast(_lt("SM_SHOP_LIMIT", "Đã đạt giới hạn đổi."), Color(1.0, 0.5, 0.4))
			return
		var cost: int = get_item_cost(entry)
		if int(d["contribution"]) < cost:
			_toast(_lt("SM_SHOP_LOW_CONTRIB", "Không đủ Cống Hiến."), Color(1.0, 0.5, 0.4))
			return
		d["contribution"] = int(d["contribution"]) - cost
		bought[shop_id] = times + 1
		if not entry.has("buff"):
			_give_item((entry["item"] as Dictionary).duplicate(true))
		GameSFX.play("craft", -3.0)
		_toast(_lt("SM_SHOP_OK", "✦ Đã đổi: {0}", [_ltx(str(entry["name"]))]), Color(1.0, 0.9, 0.4))
		contribution_changed.emit(int(d["contribution"]))
		_refresh()
		return

func _give_item(item: Dictionary) -> void:
	var p: Node = _get_player()
	if p != null and p.has_method("collect_item"):
		p.collect_item(item)
	elif Global.has_method("add_item_to_inventory"):
		Global.add_item_to_inventory(item)

func _format_time(sec: int) -> String:
	var h: int = floori(sec / 3600.0)
	var m: int = floori((sec % 3600) / 60.0)
	return _lt("SM_TIME_HM", "{0} giờ {1} phút", [h, m])

func _buff_text(buff: Dictionary) -> String:
	var parts: Array[String] = []
	if buff.has("dmg"):
		parts.append(_lt("SM_BUFF_DMG", "+{0}% sát thương", [int(round(float(buff["dmg"]) * 100.0))]))
	if buff.has("cd"):
		parts.append(_lt("SM_BUFF_CD", "{0}% hồi chiêu", [int(round(float(buff["cd"]) * 100.0))]))
	return _lt("SM_BUFF_SKILL", "Kỹ năng {0}: {1}", [int(buff["slot"]), ", ".join(parts)])

# ==============================================================================
# UI
# ==============================================================================
func toggle_ui() -> void:
	if is_ui_open:
		close_ui()
	else:
		open_ui()

func open_ui() -> void:
	is_ui_open = true
	window.visible = true
	Global.bring_ui_to_front(self)
	GameSFX.play("equip", -6.0)
	_refresh()

func close_ui() -> void:
	is_ui_open = false
	window.visible = false
	_hide_confirm()
	GameSFX.play("equip", -8.0)

func _switch_tab(tab_name: String) -> void:
	current_tab = tab_name
	_refresh()

func _ask_confirm(text: String, action: Callable) -> void:
	confirm_label.text = text
	_pending_confirm = action
	confirm_panel.visible = true

func _on_confirm_yes() -> void:
	var action: Callable = _pending_confirm
	_hide_confirm()
	if action.is_valid():
		action.call()

func _hide_confirm() -> void:
	confirm_panel.visible = false
	_pending_confirm = Callable()

func _refresh() -> void:
	if not is_ui_open:
		return
	var tab_names: Array[String] = ["hall", "mission", "library"]
	var tab_btns: Array[Button] = [btn_tab_hall, btn_tab_mission, btn_tab_library]
	for i in range(tab_btns.size()):
		tab_btns[i].add_theme_color_override("font_color", Color(0.6, 0.95, 1.0) if tab_names[i] == current_tab else Color(0.7, 0.8, 0.9))
	for child in list_vbox.get_children():
		list_vbox.remove_child(child)
		child.queue_free()

	var d: Dictionary = _data()
	if is_in_sect():
		var s: Dictionary = SECTS[str(d["sect_id"])]
		info_label.text = _lt("SM_INFO_IN", "{0} ({1})  |  Chức vị: {2}  |  Cống Hiến: {3}", [_ltx(str(s["name"])), _ltx(str(s["align"])), _ltx(get_rank_name()), int(d["contribution"])])
	else:
		info_label.text = _lt("SM_INFO_OUT", "Tán Tu  |  Cần đạt Trúc Cơ Kỳ để bái nhập tông môn")

	match current_tab:
		"hall":
			_build_hall(d)
		"mission":
			_build_missions(d)
		"library":
			_build_library(d)

func _make_card(border: Color) -> HBoxContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.14, 0.20, 0.90)
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	list_vbox.add_child(card)
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)
	return hbox

func _make_info_vbox(hbox: HBoxContainer) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(v)
	return v

func _add_label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(lbl)
	return lbl

func _add_action_button(hbox: HBoxContainer, text: String, color: Color, enabled: bool, action: Callable) -> void:
	var btn: Button = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(140, 40)
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = not enabled
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.18, 0.95)
	sb.border_color = color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.3))
	btn.add_theme_font_size_override("font_size", 13)
	if enabled:
		btn.pressed.connect(action)
	hbox.add_child(btn)

func _build_hall(d: Dictionary) -> void:
	if not is_in_sect():
		var cd: int = int(d["cooldown_until"]) - int(Time.get_unix_time_from_system())
		if cd > 0:
			var warn_box: HBoxContainer = _make_card(Color(1.0, 0.5, 0.4, 0.6))
			_add_label(_make_info_vbox(warn_box), _lt("SM_CD_WARN", "Đang trong thời gian chờ bái sư mới: còn {0}.", [_format_time(cd)]), 12, Color(1.0, 0.6, 0.5))
		for sid in SECTS.keys():
			var s: Dictionary = SECTS[sid]
			var hbox: HBoxContainer = _make_card((s["color"] as Color))
			var v: VBoxContainer = _make_info_vbox(hbox)
			_add_label(v, _lt("SM_HALL_CARD_HDR", "{0}  [{1}]  -  Sở trường: {2}", [_ltx(str(s["name"])), _ltx(str(s["align"])), _ltx(str(s["class"]))]), 15, (s["color"] as Color))
			_add_label(v, _ltx(str(s["desc"])), 12, Color(0.75, 0.82, 0.9))
			_add_label(v, _lt("SM_HALL_ULT_LINE", "Tuyệt Kỹ trấn phái: {0} (Chân Truyền)", [_ltx(str((s["ult"] as Dictionary)["name"]))]), 11, Color(1.0, 0.82, 0.35))
			var captured: String = str(sid)
			_add_action_button(hbox, _lt("SM_BTN_JOIN", "Bái Nhập"), (s["color"] as Color), can_join_error(captured) == "", func(): join_sect(captured))
		var tip_box: HBoxContainer = _make_card(Color(0.4, 0.45, 0.55, 0.5))
		_add_label(_make_info_vbox(tip_box), _lt("SM_HALL_TIP", "Điều kiện: Trúc Cơ Kỳ trở lên. Vào đúng tông sở trường của hệ mình: +1 cấp tiến hóa kỹ năng và giảm 20% giá Tàng Kinh Các. Khi chưa có tông môn, bạn dùng bộ kỹ năng Tán Tu cơ bản."), 11, Color(0.7, 0.8, 0.9))
		return

	var s2: Dictionary = SECTS[str(d["sect_id"])]
	var info_box: HBoxContainer = _make_card((s2["color"] as Color))
	var iv: VBoxContainer = _make_info_vbox(info_box)
	_add_label(iv, _lt("SM_MY_HALL_HDR", "{0}  -  Sở trường: {1}", [_ltx(str(s2["name"])), _ltx(str(s2["class"]))]), 16, (s2["color"] as Color))
	_add_label(iv, _ltx(str(s2["desc"])), 12, Color(0.75, 0.82, 0.9))
	var rank_idx: int = get_rank_index()
	var next_txt: String = _lt("SM_MAX_RANK", "Đã đạt chức vị tối cao.")
	if rank_idx + 1 < RANKS.size():
		next_txt = _lt("SM_NEXT_RANK", "Tổng cống hiến: {0} / {1} để lên {2}", [int(d["total_contribution"]), int(RANKS[rank_idx + 1]["min"]), _ltx(str(RANKS[rank_idx + 1]["name"]))])
	_add_label(iv, next_txt, 11, Color(0.65, 0.92, 1.0))
	var p: Node = _get_player()
	if p != null and is_specialty(str(p.get("selected_class"))):
		_add_label(iv, _lt("SM_SPEC_YES", "Đúng hệ sở trường: +1 cấp tiến hóa kỹ năng, giảm 20% giá Tàng Kinh Các."), 11, Color(0.5, 1.0, 0.7))
	else:
		_add_label(iv, _lt("SM_SPEC_NO", "Khác hệ sở trường ({0}): không có thưởng tiến hóa và giảm giá.", [_ltx(str(s2["class"]))]), 11, Color(1.0, 0.75, 0.5))

	var pas_box: HBoxContainer = _make_card(Color(0.85, 0.75, 0.35, 0.5))
	var pv: VBoxContainer = _make_info_vbox(pas_box)
	_add_label(pv, _lt("SM_PASSIVE_HDR", "Bị động trấn phái & Tuyệt Kỹ"), 13, Color(1.0, 0.88, 0.45))
	for pas in (s2["passives"] as Array):
		var unlocked: bool = rank_idx >= int(pas["rank"])
		_add_label(pv, "%s %s (%s)" % ["✓" if unlocked else "🔒", _ltx(str(pas["text"])), _ltx(str(RANKS[int(pas["rank"])]["name"]))], 12, Color(0.5, 1.0, 0.7) if unlocked else Color(0.6, 0.6, 0.6))
	var ult: Dictionary = s2["ult"]
	var ult_ok: bool = rank_idx >= ULT_MIN_RANK
	_add_label(pv, _lt("SM_ULT_DESC", "{0} Tuyệt Kỹ: {1} (nút ở góc dưới phải, hồi {2}s, tốn {3}% linh lực) ({4})", ["✓" if ult_ok else "🔒", _ltx(str(ult["name"])), int(ULT_COOLDOWN), int(ULT_MP_PCT * 100.0), _ltx(str(RANKS[ULT_MIN_RANK]["name"]))]), 12, Color(0.5, 1.0, 0.7) if ult_ok else Color(0.6, 0.6, 0.6))

	var roster_box: HBoxContainer = _make_card(Color(0.4, 0.45, 0.55, 0.5))
	var rv: VBoxContainer = _make_info_vbox(roster_box)
	_add_label(rv, _lt("SM_ROSTER_HDR", "Danh sách đệ tử"), 13, Color(1.0, 0.88, 0.45))
	for entry in (s2["roster"] as Array):
		_add_label(rv, "• %s: %s" % [_ltx(str(entry[0])), _ltx(str(entry[1]))], 12, Color(0.85, 0.9, 0.95))
	_add_label(rv, _lt("SM_ROSTER_SELF", "• {0}: Bản thân (Cống Hiến {1})", [_ltx(get_rank_name()), int(d["total_contribution"])]), 12, Color(0.5, 1.0, 0.7))

	var leave_box: HBoxContainer = _make_card(Color(1.0, 0.5, 0.4, 0.5))
	var lv: VBoxContainer = _make_info_vbox(leave_box)
	_add_label(lv, _lt("SM_LEAVE_HDR", "Rời Tông Môn"), 13, Color(1.0, 0.7, 0.5))
	_add_label(lv, _lt("SM_LEAVE_DESC", "Xuất Sư: cần {0} Cống Hiến và Kim Đan, hoàn {1}% Cống Hiến thành Linh Thạch, chờ 1 giờ. Phản Xuất: mất toàn bộ Cống Hiến, chờ 24 giờ. Rời phái sẽ mất Tâm Pháp đã đổi.", [GRACEFUL_MIN_CONTRIB, int(GRACEFUL_REFUND_RATE * 100.0)]), 11, Color(0.75, 0.82, 0.9))
	_add_action_button(leave_box, _lt("SM_BTN_GRACEFUL", "Xuất Sư"), Color(0.5, 0.95, 0.6), can_graceful_leave(), func(): _ask_confirm(_lt("SM_CONF_GRACEFUL", "Xuất Sư khỏi tông môn? Tâm Pháp đã đổi sẽ mất."), func(): leave_sect(true)))
	_add_action_button(leave_box, _lt("SM_BTN_DEFECT", "Phản Xuất"), Color(1.0, 0.4, 0.3), true, func(): _ask_confirm(_lt("SM_CONF_DEFECT", "Phản xuất sẽ mất toàn bộ Cống Hiến, Tâm Pháp và bị cấm bái sư 24 giờ. Tiếp tục?"), func(): leave_sect(false)))

func _build_missions(d: Dictionary) -> void:
	if not is_in_sect():
		var box: HBoxContainer = _make_card(Color(0.4, 0.45, 0.55, 0.5))
		_add_label(_make_info_vbox(box), _lt("SM_MIS_NO_SECT", "Gia nhập tông môn để nhận nhiệm vụ hàng ngày."), 13, Color(0.8, 0.85, 0.9))
		return
	for m in DAILY_MISSIONS:
		var st: Dictionary = _mission_state(d, str(m["id"]))
		var cur: int = int(st["current"])
		var target: int = int(m["target"])
		var done: bool = cur >= target
		var claimed: bool = bool(st["claimed"])
		var hbox: HBoxContainer = _make_card(Color(0.35, 1.0, 0.65, 0.8) if done else Color(0.55, 0.85, 1.0, 0.5))
		var v: VBoxContainer = _make_info_vbox(hbox)
		_add_label(v, _ltx(str(m["name"])), 15, Color(0.45, 1.0, 0.7) if done else Color(0.7, 0.92, 1.0))
		_add_label(v, _ltx(str(m["desc"])), 12, Color(0.75, 0.82, 0.9))
		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(260, 14)
		bar.max_value = target
		bar.value = cur
		bar.show_percentage = false
		v.add_child(bar)
		_add_label(v, _lt("SM_MIS_PROG_RWD", "Tiến độ: {0} / {1}  |  Thưởng: +{2} Cống Hiến, +{3} Tu Vi, +{4} {5} Linh Thạch (Khóa)", [cur, target, int(m["contribution"]), get_mission_exp(m), get_mission_stone_count(m), _ltx(get_mission_stone_quality())]), 11, Color(1.0, 0.82, 0.35))
		var captured: String = str(m["id"])
		if claimed:
			_add_action_button(hbox, _lt("OH_WF_CLAIMED_BTN", "✓ Đã Nhận"), Color(0.4, 0.4, 0.4), false, Callable())
		elif done:
			_add_action_button(hbox, _lt("QM_BTN_CLAIM", "✦ Nhận Thưởng"), Color(0.45, 1.0, 0.55), true, func(): claim_mission(captured))
		else:
			_add_action_button(hbox, _lt("QM_BTN_DOING", "Đang Làm..."), Color(0.25, 0.35, 0.45), false, Callable())

func _build_library(d: Dictionary) -> void:
	if not is_in_sect():
		var box: HBoxContainer = _make_card(Color(0.4, 0.45, 0.55, 0.5))
		_add_label(_make_info_vbox(box), _lt("SM_LIB_NO_SECT", "Gia nhập tông môn để vào Tàng Kinh Các."), 13, Color(0.8, 0.85, 0.9))
		return
	var my_sect: String = str(d["sect_id"])
	var rank_idx: int = get_rank_index()
	var bought: Dictionary = d["bought"]
	for entry in SHOP:
		var sid: String = str(entry["sect"])
		if sid != "" and sid != my_sect:
			continue
		var cost: int = get_item_cost(entry)
		var min_rank: int = int(entry["min_rank"])
		var limit: int = int(entry["limit"])
		var times: int = int(bought.get(str(entry["id"]), 0))
		var sold_out: bool = limit >= 0 and times >= limit
		var rank_ok: bool = rank_idx >= min_rank
		var affordable: bool = int(d["contribution"]) >= cost
		var hbox: HBoxContainer = _make_card(Color(0.85, 0.75, 0.35, 0.5))
		var v: VBoxContainer = _make_info_vbox(hbox)
		var meta: String = ""
		if entry.has("buff"):
			_add_label(v, _lt("SM_LIB_MIND_HDR", "{0} (Tâm Pháp)", [_ltx(str(entry["name"]))]), 15, Color(1.0, 0.88, 0.45))
			meta = _lt("SM_LIB_MIND_META", "{0}  |  Giá: {1} Cống Hiến  |  Yêu cầu: {2}", [_buff_text(entry["buff"]), cost, _ltx(str(RANKS[min_rank]["name"]))])
		else:
			var item: Dictionary = entry["item"]
			_add_label(v, "%s (%s)" % [_ltx(str(entry["name"])), _ltx(str(item.get("quality", "")))], 15, Color(1.0, 0.88, 0.45))
			meta = _lt("SM_LIB_ITEM_META", "Loại: {0}  |  Giá: {1} Cống Hiến  |  Yêu cầu: {2}", [_ltx(str(item.get("type", ""))), cost, _ltx(str(RANKS[min_rank]["name"]))])
		if limit >= 0:
			meta += _lt("SM_LIB_EXCH_CNT", "  |  Đã đổi {0}/{1}", [times, limit])
		_add_label(v, meta, 11, Color(0.65, 0.92, 1.0))
		var captured: String = str(entry["id"])
		if sold_out:
			_add_action_button(hbox, _lt("SM_LIB_SOLD_OUT", "Đã Đổi"), Color(0.4, 0.4, 0.4), false, Callable())
		elif not rank_ok:
			_add_action_button(hbox, _lt("SM_LIB_LOW_RANK", "Chưa Đủ Chức Vị"), Color(0.4, 0.4, 0.4), false, Callable())
		else:
			_add_action_button(hbox, _lt("SM_LIB_BUY", "Đổi"), Color(0.95, 0.75, 0.2) if affordable else Color(0.5, 0.5, 0.5), affordable, func(): buy_item(captured))
