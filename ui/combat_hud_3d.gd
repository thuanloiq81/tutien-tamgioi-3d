extends CanvasLayer
# Giao diện chiến đấu & sinh tồn 3D Tiên Hiệp (Combat HUD 3D Toàn Diện)
# Tích hợp: Thanh Cảnh Giới/Tu Vi/HP/MP, Virtual Joystick, 24 Kỹ Năng 6 Phái,
# Khóa chiêu theo cảnh giới,
# Tọa Thiền [Z], Tương Tác/Khai Thác [E] và Phím tắt Túi Đồ/Luyện Chế.

var player: CharacterBody3D = null
var current_cached_class: String = ""

var btn_attack: Button = null
var btn_skill1: Button = null
var btn_skill2: Button = null
var btn_skill3: Button = null
var btn_skill4: Button = null
var btn_fly: Button = null
var btn_meditate: Button = null
var btn_interact: Button = null
var btn_jump: Button = null
var btn_dodge: Button = null
var cd_overlay_dodge: Panel = null
var cd_label_dodge: Label = null
var btn_vfx_quality: Button = null
var btn_pk_mode: Button = null
var btn_mount_panel: Button = null
var btn_mount_quick: Button = null
var btn_target_cycle: Button = null
var btn_bag_quick: Button = null
var btn_quest_quick: Button = null
var _pk_icon_lbl: Label = null
var _pk_hint_lbl: Label = null
var mount_panel: PanelContainer = null
var mount_list_vbox: VBoxContainer = null

var cd_overlay_s1: Panel = null
var cd_overlay_s2: Panel = null
var cd_overlay_s3: Panel = null
var cd_overlay_s4: Panel = null

var cd_label_s1: Label = null
var cd_label_s2: Label = null
var cd_label_s3: Label = null
var cd_label_s4: Label = null

var lock_overlay_s2: Panel = null
var lock_overlay_s3: Panel = null
var lock_overlay_s4: Panel = null

var evo_badge_s1: Label = null
var evo_badge_s2: Label = null
var evo_badge_s3: Label = null
var evo_badge_s4: Label = null
var _cached_evo_levels: Array[int] = [-1, -1, -1, -1]

# Nhấn giữ ô kỹ năng để xem thông số chi tiết (Tap < 0.28s = Xuất chiêu, Hold >= 0.28s = Xem chi tiết)
const HOLD_INSPECT_THRESHOLD: float = 0.28
var _hold_slot: int = -1
var _hold_elapsed: float = 0.0
var _hold_popup_shown: bool = false
var skill_detail_panel: PanelContainer = null
var skill_detail_icon: TextureRect = null
var skill_detail_title_lbl: Label = null
var skill_detail_tier_lbl: Label = null
var skill_detail_stats_lbl: RichTextLabel = null
var skill_detail_desc_lbl: RichTextLabel = null
var skill_detail_evo_lbl: Label = null

var class_title_label: Label = null

# Thanh trạng thái Chân Dung 2D (Top-Left), Tiền Tệ (Top-Right) & Tu Vi (Bottom)
var portrait_avatar_lbl: Label = null
var portrait_realm_sub_lbl: Label = null
var btn_phap_tuong_toggle: Button = null
var realm_banner_lbl: Label = null
var currency_plaque: PanelContainer = null
var currency_lbl: Label = null
var btn_sect_quick: Button = null
var top_center_stack: VBoxContainer = null
var _quest_tracker_body: VBoxContainer = null
var _quest_collapse_btn: Button = null
var _quest_collapsed: bool = false
var hp_bar: ProgressBar = null
var hp_lbl: Label = null
var mp_bar: ProgressBar = null
var mp_lbl: Label = null
var exp_bar: ProgressBar = null
var exp_lbl: Label = null
var _cached_pk_state: int = -1
var _cached_auto_state: int = -1
var _cached_target_kind: int = -1
var _cached_currency_str: String = ""
var _cached_char_ui: Node = null
var _cached_char_ui_scene_id: int = 0
var _slow_hud_accum: float = 1.0
var _cached_hp_val: int = -1
var _cached_hp_max: int = -1
var _cached_mp_val: int = -1
var _cached_mp_max: int = -1
var _cached_exp_val: int = -1
var _cached_exp_max: int = -1
var _cached_ready_trib: bool = false
var _cached_realm_sub_str: String = ""
var _cached_quest_sig: String = ""
var _cached_coord_str: String = ""
var _cached_hp_pill_cnt: int = -1
var _cached_mp_pill_cnt: int = -1

# Khung Mục Tiêu Đang Chỉ Định (Quái / Boss Vương / Người Chơi)
var target_hud_panel: PanelContainer = null
var target_name_lbl: Label = null
var target_info_lbl: Label = null
var target_hp_bar: ProgressBar = null
var target_hp_lbl: Label = null
var target_player_actions_hb: HBoxContainer = null
var target_btn_friend: Button = null
var target_btn_party: Button = null
var target_btn_duel: Button = null
var target_btn_whisper: Button = null
var _net_invite_panel: PanelContainer = null
var _net_invite_lbl: Label = null
var _pending_invite_data: Dictionary = {}

# Phím tắt Đan Dược Nhanh [F1]/[F2], Ngăn Công Cụ Test, Quest Tracker & Minimap Radar
var btn_quick_hp: Button = null
var btn_quick_mp: Button = null
var btn_auto_battle: Button = null
var lbl_quick_hp_cnt: Label = null
var lbl_quick_mp_cnt: Label = null
var test_drawer_panel: PanelContainer = null
var quest_tracker_panel: PanelContainer = null
var quest_tracker_title_lbl: Label = null
var quest_tracker_prog_lbl: Label = null
var quest_tracker_claim_btn: Button = null
var quest_tracker_nav_btn: Button = null
var _tracked_quest_id: String = ""
var _tracked_quest_dict: Dictionary = {}
var minimap_radar: MinimapRadar3D = null
var minimap_coord_lbl: Label = null
var day_night_lbl: Label = null
var btn_screen_lock: Button = null
var _cached_day_night_str: String = ""

# Virtual Joystick (Bottom-Left)
var joy_base: Panel = null
var joy_knob: Panel = null
var joy_center: Vector2 = Vector2.ZERO
var joy_radius: float = 58.0
var btn_fly_up: Button = null
var btn_fly_down: Button = null
var btn_guide_help: Button = null
var khi_linh_guide_ui: KhiLinhGuideUI = null
var guide_popup: PanelContainer = null
var joy_dragging: bool = false
var joy_touch_idx: int = -1

const CLASS_SKILLS_INFO: Dictionary = {
	"Kiếm Tu": {
		"color": Color(0.3, 0.85, 1.0),
		"s1": {"name": "Phi Kiếm", "icon": "res://Assets/icons/skill_kt_phi_kiem.png"},
		"s2": {"name": "Đa Trọng Kiếm", "icon": "res://Assets/icons/skill_kt_da_trong.png"},
		"s3": {"name": "Kiếm Trận", "icon": "res://Assets/icons/skill_kt_kiem_tran.png"},
		"s4": {"name": "Khai Thiên Môn", "icon": "res://Assets/icons/skill_kt_khai_thien.png"}
	},
	"Pháp Tu": {
		"color": Color(0.75, 0.35, 1.0),
		"s1": {"name": "Dẫn Lôi", "icon": "res://Assets/icons/skill_pt_dan_loi.png"},
		"s2": {"name": "Băng Sương", "icon": "res://Assets/icons/skill_pt_bang_suong.png"},
		"s3": {"name": "Bát Quái Hỏa", "icon": "res://Assets/icons/skill_pt_bat_quai_hoa.png"},
		"s4": {"name": "Thái Cổ Lôi", "icon": "res://Assets/icons/skill_pt_thai_co_loi.png"}
	},
	"Thể Tu": {
		"color": Color(1.0, 0.55, 0.15),
		"s1": {"name": "Phách Sơn Côn", "icon": "res://Assets/icons/skill_tt_phach_son.png"},
		"s2": {"name": "Kim Cang Thể", "icon": "res://Assets/icons/skill_tt_kim_cang.png"},
		"s3": {"name": "Man Hoang Xung", "icon": "res://Assets/icons/skill_tt_man_hoang.png"},
		"s4": {"name": "Định Hải Châm", "icon": "res://Assets/icons/skill_tt_dinh_hai.png"}
	},
	"Luyện Đan": {
		"color": Color(0.25, 0.95, 0.55),
		"s1": {"name": "Chân Hỏa", "icon": "res://Assets/icons/skill_ld_chan_hoa.png"},
		"s2": {"name": "Liệt Hỏa Đỉnh", "icon": "res://Assets/icons/skill_ld_bao_dinh.png"},
		"s3": {"name": "Cuồng Bạo Ấn", "icon": "res://Assets/icons/skill_ld_cuong_bao.png"},
		"s4": {"name": "Vạn Linh Sen", "icon": "res://Assets/icons/skill_ld_van_linh.png"}
	},
	"Luyện Khí": {
		"color": Color(1.0, 0.75, 0.25),
		"s1": {"name": "Phi Chùy", "icon": "res://Assets/icons/skill_lk_phi_chuy.png"},
		"s2": {"name": "Lôi Thần Búa", "icon": "res://Assets/icons/skill_lk_loi_bua.png"},
		"s3": {"name": "Giáp Hộ Thân", "icon": "res://Assets/icons/skill_lk_giap_ho_than.png"},
		"s4": {"name": "Vạn Binh Tông", "icon": "res://Assets/icons/skill_lk_van_binh.png"}
	},
	"Trận Pháp": {
		"color": Color(0.25, 0.90, 0.80),
		"s1": {"name": "Trận Ấn", "icon": "res://Assets/icons/skill_tp_tran_an.png"},
		"s2": {"name": "Định Thân Trận", "icon": "res://Assets/icons/skill_tp_dinh_than.png"},
		"s3": {"name": "Tụ Linh Trận", "icon": "res://Assets/icons/skill_tp_tu_linh.png"},
		"s4": {"name": "Cửu Cung Sát", "icon": "res://Assets/icons/skill_tp_cuu_cung.png"}
	},
	"Đan Tu": {
		"color": Color(0.25, 0.95, 0.55),
		"s1": {"name": "Chân Hỏa", "icon": "res://Assets/icons/skill_hoa_cau.png"},
		"s2": {"name": "Liệt Hỏa Đỉnh", "icon": "res://Assets/icons/item_noi_dan_boss.png"},
		"s3": {"name": "Cuồng Bạo Ấn", "icon": "res://Assets/icons/skill_cuong_bao.png"},
		"s4": {"name": "Vạn Linh Sen", "icon": "res://Assets/icons/thao_u_lan_hoa.png"}
	},
	"Khí Tu": {
		"color": Color(1.0, 0.75, 0.25),
		"s1": {"name": "Phi Chùy", "icon": "res://Assets/icons/khoang_huyen_thiet.png"},
		"s2": {"name": "Lôi Thần Búa", "icon": "res://Assets/icons/khoang_thanh_dong.png"},
		"s3": {"name": "Giáp Hộ Thân", "icon": "res://Assets/icons/item_dao_bao.png"},
		"s4": {"name": "Vạn Binh Tông", "icon": "res://Assets/icons/item_bao_kiem.png"}
	},
	"Trận Tu": {
		"color": Color(0.25, 0.90, 0.80),
		"s1": {"name": "Trận Ấn", "icon": "res://Assets/icons/item_tran_ban.png"},
		"s2": {"name": "Định Thân Trận", "icon": "res://Assets/icons/item_tran_ban.png"},
		"s3": {"name": "Tụ Linh Trận", "icon": "res://Assets/icons/khoang_linh_thach.png"},
		"s4": {"name": "Cửu Cung Sát", "icon": "res://Assets/icons/item_tran_ban.png"}
	}
}

func _ready() -> void:
	layer = 15
	_create_hud_elements()
	if get_viewport() and not get_viewport().size_changed.is_connected(_relayout_responsive_hud):
		get_viewport().size_changed.connect(_relayout_responsive_hud)
	_relayout_responsive_hud()
	_find_player.call_deferred()
	_init_khi_linh_guide_ui()
	var loc_h := get_node_or_null("/root/Loc")
	if loc_h and loc_h.has_signal("language_changed") and not loc_h.language_changed.is_connected(_on_hud_language_changed):
		loc_h.language_changed.connect(_on_hud_language_changed)

func _on_hud_language_changed(_lang: String) -> void:
	_refresh_phap_tuong_toggle_btn()
	var loc_h := get_node_or_null("/root/Loc")
	if loc_h and loc_h.has_method("apply_to_scene_tree"):
		loc_h.call("apply_to_scene_tree", self)

func _init_khi_linh_guide_ui() -> void:
	if is_instance_valid(khi_linh_guide_ui):
		return
	khi_linh_guide_ui = KhiLinhGuideUI.new()
	khi_linh_guide_ui.name = "KhiLinhGuideUI"
	add_child(khi_linh_guide_ui)
	khi_linh_guide_ui.setup_with_hud(self)

func _find_player() -> void:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is CharacterBody3D:
		player = players[0] as CharacterBody3D
	else:
		var scene = get_tree().current_scene
		if scene:
			player = scene.get_node_or_null("Player3D") as CharacterBody3D
	_refresh_class_ui()

func _make_round_style(diameter: int, bg_color: Color, border_color: Color, border_w: int = 3) -> StyleBoxFlat:
	return UITheme.make_round_style(diameter, bg_color, border_color, border_w)

func _make_bar_style(bg_col: Color, border_col: Color, corner: int = 7, border_w: int = 2) -> StyleBoxFlat:
	return UITheme.make_bar_style(bg_col, border_col, corner, border_w)

func _create_hud_elements() -> void:
	var root := Control.new()
	root.name = "CombatBarRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	# =========================================================================
	# A. GÓC TRÊN-TRÁI: KHUNG CHÂN DUNG + TÊN/CẢNH GIỚI + HP/MP 2D + PK + TÔNG MÔN
	# =========================================================================
	var status_panel := PanelContainer.new()
	status_panel.name = "TopStatusPanel"
	status_panel.custom_minimum_size = Vector2(304, 92)
	status_panel.anchor_left = 0.0
	status_panel.anchor_right = 0.0
	status_panel.offset_left = 12.0
	status_panel.offset_right = 316.0
	status_panel.offset_top = 8.0
	status_panel.offset_bottom = 100.0
	status_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_INK_DARK, 2, 10, 7))
	UITheme.decorate_xianxia_panel(status_panel, UITheme.GOLD_BRIGHT, 10.0, false)
	root.add_child(status_panel)

	var portrait_hb := HBoxContainer.new()
	portrait_hb.add_theme_constant_override("separation", 8)
	status_panel.add_child(portrait_hb)

	var avatar_col := VBoxContainer.new()
	avatar_col.name = "AvatarLogoCol"
	avatar_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_col.add_theme_constant_override("separation", 2)
	portrait_hb.add_child(avatar_col)

	var avatar_box := PanelContainer.new()
	avatar_box.custom_minimum_size = Vector2(50, 50)
	avatar_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	avatar_box.add_theme_stylebox_override("panel", UITheme.make_round_style(50, Color(0.08, 0.14, 0.24, 0.96), UITheme.GOLD_BRIGHT, 2))
	avatar_col.add_child(avatar_box)

	portrait_avatar_lbl = Label.new()
	portrait_avatar_lbl.text = "⚔"
	portrait_avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_avatar_lbl.add_theme_font_size_override("font_size", 23)
	portrait_avatar_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	avatar_box.add_child(portrait_avatar_lbl)

	# Nút ẩn/hiện Pháp Tướng gắn gọn ngay dưới vòng tròn logo nhân vật
	btn_phap_tuong_toggle = Button.new()
	btn_phap_tuong_toggle.name = "BtnPhapTuongToggle"
	btn_phap_tuong_toggle.custom_minimum_size = Vector2(62, 20)
	btn_phap_tuong_toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_phap_tuong_toggle.focus_mode = Control.FOCUS_NONE
	btn_phap_tuong_toggle.add_theme_font_size_override("font_size", _mfs(9, 10))
	btn_phap_tuong_toggle.pressed.connect(_on_toggle_phap_tuong_pressed)
	avatar_col.add_child(btn_phap_tuong_toggle)
	_refresh_phap_tuong_toggle_btn()

	var status_vbox := VBoxContainer.new()
	status_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_vbox.add_theme_constant_override("separation", 3)
	portrait_hb.add_child(status_vbox)

	realm_banner_lbl = Label.new()
	realm_banner_lbl.text = "Đạo Hữu"
	realm_banner_lbl.clip_text = true
	realm_banner_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	realm_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	realm_banner_lbl.add_theme_font_size_override("font_size", _mfs(13, 14))
	realm_banner_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48))
	realm_banner_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	realm_banner_lbl.add_theme_constant_override("outline_size", 3)
	status_vbox.add_child(realm_banner_lbl)

	portrait_realm_sub_lbl = Label.new()
	portrait_realm_sub_lbl.text = "Kiếm Tu · Luyện Khí Tầng 1"
	portrait_realm_sub_lbl.clip_text = true
	portrait_realm_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	portrait_realm_sub_lbl.add_theme_font_size_override("font_size", _mfs(10, 11))
	portrait_realm_sub_lbl.add_theme_color_override("font_color", UITheme.JADE_ACCENT)
	status_vbox.add_child(portrait_realm_sub_lbl)

	var hp_data := _create_progress_bar(UITheme.HP_RED, "HP: 100 / 100")
	hp_bar = hp_data[0]
	hp_lbl = hp_data[1]
	hp_bar.custom_minimum_size = Vector2(0, 16)
	hp_lbl.add_theme_font_size_override("font_size", _mfs(10, 11))
	status_vbox.add_child(hp_bar)

	var mp_data := _create_progress_bar(UITheme.MP_BLUE, "MP: 100 / 100")
	mp_bar = mp_data[0]
	mp_lbl = mp_data[1]
	mp_bar.custom_minimum_size = Vector2(0, 14)
	mp_lbl.add_theme_font_size_override("font_size", _mfs(10, 11))
	status_vbox.add_child(mp_bar)

	# Nút Tông Môn xếp ngang hàng ngay bên cạnh nút Tổ Đội [F5] (x = 124, y = 104)
	btn_sect_quick = Button.new()
	btn_sect_quick.name = "BtnSectQuick"
	btn_sect_quick.text = "⛩ Tông Môn"
	btn_sect_quick.tooltip_text = "Mở Giao Diện Tông Môn & Tàng Kinh Các"
	btn_sect_quick.position = Vector2(124, 104)
	btn_sect_quick.custom_minimum_size = Vector2(98, 32)
	btn_sect_quick.focus_mode = Control.FOCUS_NONE
	btn_sect_quick.add_theme_font_size_override("font_size", _mfs(11, 12))
	btn_sect_quick.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
	UITheme.apply_gold_button(btn_sect_quick, false, UITheme.JADE_ACCENT)
	btn_sect_quick.pressed.connect(func():
		var sm := get_node_or_null("/root/SectManager")
		if sm and sm.has_method("toggle_ui"):
			sm.call("toggle_ui")
	)
	root.add_child(btn_sect_quick)

	# Số 7: Thanh Tiền Tệ (Góc trên-phải, căn trái cách Minimap 10px để không bao giờ chồng viền)
	currency_plaque = PanelContainer.new()
	currency_plaque.name = "CurrencyPlaque"
	currency_plaque.anchor_left = 1.0
	currency_plaque.anchor_right = 1.0
	currency_plaque.offset_left = -494.0
	currency_plaque.offset_right = -206.0
	currency_plaque.offset_top = 8.0
	currency_plaque.offset_bottom = 42.0
	currency_plaque.mouse_filter = Control.MOUSE_FILTER_PASS
	currency_plaque.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_ANTIQUE, UITheme.BG_GLASS_INK, 2, 8, 6))
	root.add_child(currency_plaque)

	currency_lbl = Label.new()
	currency_lbl.text = "💎 0 LT  |  🔒 0 Khóa  |  ✦ 0 Ngọc"
	currency_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	currency_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	currency_lbl.add_theme_font_size_override("font_size", _mfs(11, 12))
	currency_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	currency_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	currency_lbl.add_theme_constant_override("outline_size", 2)
	currency_plaque.add_child(currency_lbl)

	# Thanh Tu Vi (EXP) có vùng đệm an toàn khỏi mép đáy (Safe Area Bottom)
	var exp_data := _create_progress_bar(UITheme.EXP_GOLD, "Tu Vi: 0.0%")
	exp_bar = exp_data[0]
	exp_lbl = exp_data[1]
	exp_bar.name = "BottomTuViBar"
	exp_bar.anchor_left = 0.0
	exp_bar.anchor_right = 1.0
	exp_bar.anchor_top = 1.0
	exp_bar.anchor_bottom = 1.0
	exp_bar.offset_left = 14.0
	exp_bar.offset_right = -14.0
	exp_bar.offset_top = -22.0
	exp_bar.offset_bottom = -8.0
	exp_bar.custom_minimum_size = Vector2(0, 14)
	exp_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(Color(0.03, 0.04, 0.08, 0.88), Color(0.56, 0.46, 0.22, 0.85), 4, 1, 1, 1))
	exp_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.EXP_GOLD, UITheme.EXP_GOLD, 3, 0, 0, 0))
	exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_lbl.add_theme_font_size_override("font_size", 10)
	root.add_child(exp_bar)

	# =========================================================================
	# B. CÁC NÚT CHỨC NĂNG QUANH CỤM CHIẾN ĐẤU PHẢI (ĐÃ XÓA DOCK GIỮA ĐÁY CŨ)
	# =========================================================================
	# Số 2: Trạng thái PK [F9] (cột phải nút Đánh Thường [J])
	btn_pk_mode = _create_round_utility_btn(root, 70, "🛡", "H.Bình", "Chuyển Trạng Thái PK / Hòa Bình [F9]", Color(0.45, 0.95, 0.72), func():
		if is_instance_valid(player) and player.has_method("toggle_pk_mode"):
			player.call("toggle_pk_mode")
			_refresh_pk_button()
	)
	_pk_icon_lbl = btn_pk_mode.get_node_or_null("UtilIcon") as Label
	_pk_hint_lbl = btn_pk_mode.get_node_or_null("UtilHint") as Label

	# Số 3: Thú Cưỡi nhanh [G] (xếp thẳng hàng ngay trên nút PK)
	btn_mount_quick = _create_round_utility_btn(root, 70, "🐉", "Cưỡi", "Triệu hồi / Xuống Thú Cưỡi Nhanh [G] (Kho Thú: [M])", Color(0.45, 0.96, 1.0), func():
		if is_instance_valid(player) and player.has_method("toggle_beast_mount"):
			player.call("toggle_beast_mount")
		else:
			_toggle_mount_panel()
	)

	# Số 8: Chọn Quái & Chuyển Đổi Mục Tiêu Nhanh [Tab] (xếp vòng cung trong cùng với Auto ngay phía trên [J])
	btn_target_cycle = _create_round_utility_btn(root, 70, "🎯", "M.Tiêu", "Chọn Quái / Chuyển Đổi Mục Tiêu Nhanh [Tab]", Color(1.0, 0.72, 0.36), func():
		if is_instance_valid(player) and player.has_method("cycle_combat_target"):
			player.call("cycle_combat_target")
	)

	# =========================================================================
	# B2. BẢNG THEO DÕI NHIỆM VỤ GỌN CHẶT (TOP-LEFT, KHÓA CHIỀU CAO KHÔNG GIÃN DỌC)
	# =========================================================================
	quest_tracker_panel = PanelContainer.new()
	quest_tracker_panel.name = "QuestTrackerHUD"
	quest_tracker_panel.anchor_left = 0.0
	quest_tracker_panel.anchor_right = 0.0
	quest_tracker_panel.anchor_top = 0.0
	quest_tracker_panel.anchor_bottom = 0.0
	quest_tracker_panel.offset_left = 12.0
	quest_tracker_panel.offset_top = 142.0
	quest_tracker_panel.offset_right = 304.0
	quest_tracker_panel.offset_bottom = 224.0
	quest_tracker_panel.custom_minimum_size = Vector2(292, 0)
	quest_tracker_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	quest_tracker_panel.clip_contents = true
	quest_tracker_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_GLASS_INK, 2, 9, 8))
	UITheme.decorate_xianxia_panel(quest_tracker_panel, UITheme.GOLD_BRIGHT, 9.0, false)
	root.add_child(quest_tracker_panel)

	var qt_vbox := VBoxContainer.new()
	qt_vbox.add_theme_constant_override("separation", 4)
	quest_tracker_panel.add_child(qt_vbox)

	var qt_hdr := HBoxContainer.new()
	qt_hdr.add_theme_constant_override("separation", 4)
	qt_vbox.add_child(qt_hdr)

	quest_tracker_title_lbl = Label.new()
	quest_tracker_title_lbl.text = "📜 Nhiệm Vụ Chính"
	quest_tracker_title_lbl.custom_minimum_size = Vector2(218, 20)
	quest_tracker_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_tracker_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	quest_tracker_title_lbl.clip_text = true
	quest_tracker_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quest_tracker_title_lbl.add_theme_font_size_override("font_size", _mfs(12, 13))
	quest_tracker_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	quest_tracker_title_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	quest_tracker_title_lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	quest_tracker_title_lbl.tooltip_text = "Nhấp để mở Sổ Nhiệm Vụ Chính Tuyến & Tông Môn [Q]"
	quest_tracker_title_lbl.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var qm := get_node_or_null("/root/QuestManager")
			if qm and qm.has_method("toggle_quest_ui"):
				qm.call("toggle_quest_ui")
	)
	qt_hdr.add_child(quest_tracker_title_lbl)

	_quest_collapse_btn = Button.new()
	_quest_collapse_btn.text = "▾"
	_quest_collapse_btn.tooltip_text = "Thu gọn / Mở rộng Bảng Nhiệm Vụ"
	_quest_collapse_btn.custom_minimum_size = Vector2(26, 24)
	_quest_collapse_btn.focus_mode = Control.FOCUS_NONE
	_quest_collapse_btn.add_theme_font_size_override("font_size", 12)
	UITheme.apply_gold_button(_quest_collapse_btn, false)
	_quest_collapse_btn.pressed.connect(func():
		_quest_collapsed = not _quest_collapsed
		if is_instance_valid(_quest_tracker_body):
			_quest_tracker_body.visible = not _quest_collapsed
		_quest_collapse_btn.text = "▸" if _quest_collapsed else "▾"
		_fit_quest_tracker_height()
	)
	qt_hdr.add_child(_quest_collapse_btn)

	_quest_tracker_body = VBoxContainer.new()
	_quest_tracker_body.add_theme_constant_override("separation", 4)
	qt_vbox.add_child(_quest_tracker_body)

	var qt_row := HBoxContainer.new()
	qt_row.add_theme_constant_override("separation", 6)
	_quest_tracker_body.add_child(qt_row)

	quest_tracker_prog_lbl = Label.new()
	quest_tracker_prog_lbl.text = "Tiến độ: 0/0"
	quest_tracker_prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_tracker_prog_lbl.add_theme_font_size_override("font_size", _mfs(11, 13))
	quest_tracker_prog_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
	qt_row.add_child(quest_tracker_prog_lbl)

	quest_tracker_claim_btn = Button.new()
	quest_tracker_claim_btn.text = "🎁 Nhận"
	quest_tracker_claim_btn.custom_minimum_size = Vector2(72, 24)
	quest_tracker_claim_btn.focus_mode = Control.FOCUS_NONE
	quest_tracker_claim_btn.visible = false
	quest_tracker_claim_btn.add_theme_font_size_override("font_size", _mfs(11, 13))
	quest_tracker_claim_btn.add_theme_color_override("font_color", Color(0.35, 1.0, 0.62))
	UITheme.apply_gold_button(quest_tracker_claim_btn, true, Color(0.35, 0.95, 0.62))
	quest_tracker_claim_btn.pressed.connect(func():
		var qm := get_node_or_null("/root/QuestManager")
		if qm and not _tracked_quest_id.is_empty() and qm.has_method("claim_reward"):
			qm.call("claim_reward", _tracked_quest_id)
	)
	qt_row.add_child(quest_tracker_claim_btn)

	quest_tracker_nav_btn = Button.new()
	quest_tracker_nav_btn.text = "🧭 Đi"
	quest_tracker_nav_btn.custom_minimum_size = Vector2(56, 24)
	quest_tracker_nav_btn.focus_mode = Control.FOCUS_NONE
	quest_tracker_nav_btn.tooltip_text = "Tự động dẫn đường tới mục tiêu nhiệm vụ hiện tại"
	quest_tracker_nav_btn.add_theme_font_size_override("font_size", _mfs(11, 13))
	quest_tracker_nav_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	UITheme.apply_gold_button(quest_tracker_nav_btn, false, Color(1.0, 0.85, 0.35))
	quest_tracker_nav_btn.pressed.connect(func():
		if is_instance_valid(player) and player.has_method("start_quest_auto_path"):
			player.call("start_quest_auto_path", _tracked_quest_dict)
	)
	qt_row.add_child(quest_tracker_nav_btn)

	# La Bàn Địa Hình Đảo Thật (Top-Right, cố định chiều rộng 184px & neo về bên trái để không bao giờ tràn ra khỏi mép phải!)
	var mini_box := VBoxContainer.new()
	mini_box.name = "MinimapRadarBox"
	mini_box.anchor_left = 1.0
	mini_box.anchor_right = 1.0
	mini_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	mini_box.offset_left = -196.0
	mini_box.offset_right = -12.0
	mini_box.offset_top = 8.0
	mini_box.offset_bottom = 224.0
	mini_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_box.add_theme_constant_override("separation", 4)
	root.add_child(mini_box)

	minimap_radar = MinimapRadar3D.new()
	minimap_radar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mini_box.add_child(minimap_radar)

	var coord_plaque := PanelContainer.new()
	coord_plaque.custom_minimum_size = Vector2(184.0, 0.0)
	coord_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coord_plaque.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_ANTIQUE, UITheme.BG_INK_DARK, 2, 6, 3))
	mini_box.add_child(coord_plaque)

	minimap_coord_lbl = Label.new()
	minimap_coord_lbl.text = "✦ Tiên Thành (0, 0)"
	minimap_coord_lbl.custom_minimum_size = Vector2(170.0, 0.0)
	minimap_coord_lbl.clip_text = true
	minimap_coord_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	minimap_coord_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_coord_lbl.add_theme_font_size_override("font_size", _mfs(10, 11))
	minimap_coord_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	minimap_coord_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	minimap_coord_lbl.add_theme_constant_override("outline_size", 3)
	coord_plaque.add_child(minimap_coord_lbl)

	# Thanh Thời Gian Ngày/Đêm (30p) + Nút Khóa Màn Hình Treo Máy ngay dưới Minimap (cố định gọn trong 184px!)
	var atmo_row := HBoxContainer.new()
	atmo_row.custom_minimum_size = Vector2(184.0, 0.0)
	atmo_row.add_theme_constant_override("separation", 4)
	atmo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_box.add_child(atmo_row)

	var dn_plaque := PanelContainer.new()
	dn_plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dn_plaque.custom_minimum_size = Vector2(106.0, 0.0)
	dn_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dn_plaque.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(0.55, 0.68, 0.85, 0.85), Color(0.05, 0.08, 0.14, 0.88), 1, 6, 3))
	atmo_row.add_child(dn_plaque)

	day_night_lbl = Label.new()
	day_night_lbl.text = "☀ Ngày"
	day_night_lbl.clip_text = true
	day_night_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	day_night_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_night_lbl.add_theme_font_size_override("font_size", _mfs(10, 11))
	day_night_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	day_night_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	day_night_lbl.add_theme_constant_override("outline_size", 2)
	dn_plaque.add_child(day_night_lbl)

	btn_screen_lock = Button.new()
	btn_screen_lock.name = "BtnScreenLockAFK"
	btn_screen_lock.text = "🔒 Khóa"
	btn_screen_lock.custom_minimum_size = Vector2(68, 30 if UITheme.is_mobile() else 26)
	btn_screen_lock.focus_mode = Control.FOCUS_NONE
	btn_screen_lock.tooltip_text = "Khóa màn hình treo máy (giảm sáng tối đa, chặn mọi nút bấm — trượt để mở khóa)"
	btn_screen_lock.add_theme_font_size_override("font_size", _mfs(10, 11))
	UITheme.apply_gold_button(btn_screen_lock, false, Color(0.75, 0.86, 1.0))
	btn_screen_lock.pressed.connect(func():
		var sl := get_node_or_null("/root/ScreenLockUI")
		if sl and sl.has_method("lock_screen"):
			sl.call("lock_screen")
	)
	atmo_row.add_child(btn_screen_lock)

	# =========================================================================
	# C. VIRTUAL JOYSTICK DI CHUYỂN 3D (BOTTOM-LEFT — CHUẨN MOBILE-FIRST ĐỒNG NHẤT!)
	# =========================================================================
	joy_radius = 74.0
	joy_center = Vector2(124.0, vp_size.y - 122.0)
	joy_base = Panel.new()
	joy_base.name = "VirtualJoystickBase"
	var base_d: int = int(joy_radius * 2.0)
	joy_base.size = Vector2(base_d, base_d)
	joy_base.position = joy_center - Vector2(joy_radius, joy_radius)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_theme_stylebox_override("panel", _make_round_style(base_d, Color(0.06, 0.10, 0.16, 0.52), Color(0.85, 0.72, 0.35, 0.65), 2))
	root.add_child(joy_base)

	var knob_d: int = 56
	joy_knob = Panel.new()
	joy_knob.name = "VirtualJoystickKnob"
	joy_knob.size = Vector2(knob_d, knob_d)
	joy_knob.position = Vector2(joy_radius - knob_d * 0.5, joy_radius - knob_d * 0.5)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override("panel", _make_round_style(knob_d, Color(0.95, 0.80, 0.32, 0.85), Color(1.0, 0.96, 0.75, 0.95), 2))
	joy_base.add_child(joy_knob)

	# =========================================================================
	# D. CỤM NÚT KỸ NĂNG CHIẾN ĐẤU & HÀNH ĐỘNG (BOTTOM-RIGHT — PHÓNG TO 1.5x CHUẨN MOBILE-FIRST!)
	# =========================================================================
	var center_x: float = vp_size.x - 166.0
	var center_y: float = vp_size.y - 156.0
	var atk_pos := Vector2(center_x, center_y)

	# 1. NÚT ĐÁNH THƯỜNG (108px dễ chạm ngón cái — bỏ chú thích phím PC [J] thừa trên Mobile)
	btn_attack = _create_action_btn(root, atk_pos, 108, "res://Assets/icons/skill_danh_thuong.png", "", Color(1.0, 0.85, 0.35, 1.0), 3)
	_bind_skill_hold_inspect(btn_attack, 0)

	# 2. VÒNG KỸ NĂNG VÒNG CUNG ĐỒNG ĐỀU QUANH NÚT ĐÁNH (Skill 1 -> 4, gọn sạch chuẩn Mobile)
	btn_skill1 = _create_action_btn(root, atk_pos + Vector2(-198.0, -14.0), 84, "res://Assets/icons/skill_kt_phi_kiem.png", "", Color(0.4, 0.85, 1.0, 1.0), 2)
	var s1_data := _add_cooldown_overlay(btn_skill1, 84)
	cd_overlay_s1 = s1_data[0]
	cd_label_s1 = s1_data[1]
	evo_badge_s1 = _add_evo_rank_badge(btn_skill1, 84)
	_bind_skill_hold_inspect(btn_skill1, 1)

	btn_skill2 = _create_action_btn(root, atk_pos + Vector2(-166.0, -112.0), 84, "res://Assets/icons/skill_kt_da_trong.png", "", Color(1.0, 0.85, 0.3, 1.0), 2)
	var s2_data := _add_cooldown_overlay(btn_skill2, 84)
	cd_overlay_s2 = s2_data[0]
	cd_label_s2 = s2_data[1]
	lock_overlay_s2 = _add_lock_overlay(btn_skill2, 84, "Trúc Cơ")
	evo_badge_s2 = _add_evo_rank_badge(btn_skill2, 84)
	_bind_skill_hold_inspect(btn_skill2, 2)

	btn_skill3 = _create_action_btn(root, atk_pos + Vector2(-88.0, -182.0), 84, "res://Assets/icons/skill_kt_kiem_tran.png", "", Color(0.3, 0.95, 0.75, 1.0), 2)
	var s3_data := _add_cooldown_overlay(btn_skill3, 84)
	cd_overlay_s3 = s3_data[0]
	cd_label_s3 = s3_data[1]
	lock_overlay_s3 = _add_lock_overlay(btn_skill3, 84, "Kim Đan")
	evo_badge_s3 = _add_evo_rank_badge(btn_skill3, 84)
	_bind_skill_hold_inspect(btn_skill3, 3)

	btn_skill4 = _create_action_btn(root, atk_pos + Vector2(14.0, -202.0), 92, "res://Assets/icons/skill_kt_khai_thien.png", "", Color(1.0, 0.3, 0.15, 1.0), 3)
	var s4_data := _add_cooldown_overlay(btn_skill4, 92)
	cd_overlay_s4 = s4_data[0]
	cd_label_s4 = s4_data[1]
	lock_overlay_s4 = _add_lock_overlay(btn_skill4, 92, "N.Anh")
	evo_badge_s4 = _add_evo_rank_badge(btn_skill4, 92)
	_bind_skill_hold_inspect(btn_skill4, 4)

	# 3. Nút Ngự Khí Phi Hành (70px)
	btn_fly = _create_action_btn(root, atk_pos + Vector2(-284.0, -84.0), 70, "res://Assets/icons/skill_cuoi_may.png", "Bay", Color(0.4, 0.9, 1.0, 0.94), 2)
	btn_fly.tooltip_text = "Ngự Khí Phi Hành"
	btn_fly.button_down.connect(func():
		if is_instance_valid(player) and player.has_method("toggle_flight"):
			player.call("toggle_flight")
	)

	# 4. Nút Tọa Thiền Tu Luyện (70px)
	btn_meditate = _create_action_btn(root, atk_pos + Vector2(-284.0, 92.0), 70, "res://Assets/icons/skill_toa_thien.png", "Thiền", Color(0.4, 1.0, 0.65, 0.94), 2)
	btn_meditate.tooltip_text = "Tọa Thiền Tu Luyện"
	btn_meditate.button_down.connect(func():
		if is_instance_valid(player) and player.has_method("toggle_meditation"):
			player.call("toggle_meditation")
	)

	# 5. Nút Thu Thập / Tương Tác (70px)
	btn_interact = _create_action_btn(root, atk_pos + Vector2(-284.0, 4.0), 70, "res://Assets/icons/skill_thu_thap.png", "Dùng", Color(1.0, 0.85, 0.35, 0.94), 2)
	btn_interact.tooltip_text = "Khai Thác / Trò Chuyện / Độ Kiếp"
	btn_interact.button_down.connect(_trigger_nearby_interaction)

	# 6. Nút Khinh Công Nhảy / Nhảy Đúp (70px)
	btn_jump = _create_action_btn(root, atk_pos + Vector2(-198.0, 92.0), 70, "res://Assets/icons/skill_nhay_khinh_cong.png", "Nhảy", Color(0.55, 0.95, 1.0, 0.94), 2)
	btn_jump.tooltip_text = "Khinh Công Nhảy / Chạm Lần 2 Để Nhảy Đúp"
	btn_jump.button_down.connect(func():
		if is_instance_valid(player) and player.has_method("perform_jump"):
			player.call("perform_jump")
	)

	# 6B. Nút Lướt Né Khinh Công (70px)
	btn_dodge = _create_action_btn(root, atk_pos + Vector2(-98.0, 92.0), 70, "res://Assets/icons/skill_luot_ne.png", "Lướt", Color(0.42, 1.0, 0.85, 0.94), 2)
	btn_dodge.tooltip_text = "Lướt Né Khinh Công (Miễn thương 0.34s)"
	btn_dodge.button_down.connect(func():
		if is_instance_valid(player) and not bool(player.get("is_flying")) and player.has_method("perform_dodge"):
			player.call("perform_dodge")
	)
	var dodge_cd := _add_cooldown_overlay(btn_dodge, 70)
	cd_overlay_dodge = dodge_cd[0]
	cd_label_dodge = dodge_cd[1]

	# 7. Hai Hồ Lô Đan Dược Nhanh: Đan HP & Đan MP (70px thẳng hàng đáy)
	btn_quick_hp = _create_action_btn(root, atk_pos + Vector2(24.0, 92.0), 70, "res://Assets/icons/dan_hoi_huyet.png", "HP", Color(1.0, 0.38, 0.36, 0.96), 2, 10)
	btn_quick_hp.tooltip_text = "Uống Nhanh Đan Hồi Sinh Lực"
	btn_quick_hp.button_down.connect(func(): _trigger_quick_pill("hp_restore"))
	lbl_quick_hp_cnt = _add_pill_count_badge(btn_quick_hp, 70, "❤ 0", Color(1.0, 0.56, 0.52))

	btn_quick_mp = _create_action_btn(root, atk_pos + Vector2(112.0, 92.0), 70, "res://Assets/icons/dan_hoi_khi.png", "MP", Color(0.36, 0.82, 1.0, 0.96), 2, 10)
	btn_quick_mp.tooltip_text = "Uống Nhanh Đan Hồi Linh Lực"
	btn_quick_mp.button_down.connect(func(): _trigger_quick_pill("mp_restore"))
	lbl_quick_mp_cnt = _add_pill_count_badge(btn_quick_mp, 70, "💧 0", Color(0.48, 0.90, 1.0))

	# 8. Tự Động Chiến Đấu / Treo Máy [F3] (70px — VỊ TRÍ SỐ 1 phía trên [J]!)
	btn_auto_battle = _create_round_utility_btn(root, 70, "⚡", "Auto", "Bật/Tắt Tự Động Chiến Đấu (Treo Máy) & Tự Uống Đan HP/MP [F3]", Color(0.95, 0.82, 0.38, 0.95), func():
		if is_instance_valid(player) and player.has_method("toggle_auto_battle"):
			player.call("toggle_auto_battle")
			_refresh_auto_battle_button()
	)

	# Ẩn nhãn môn phái rời rạc góc phải (đã gộp gọn lên bảng Đạo Hiệu trung tâm để không đè lên Chiêu 3 & 4)
	class_title_label = Label.new()
	class_title_label.visible = false
	root.add_child(class_title_label)

	_build_mount_stable_panel(root)
	_build_target_hud_panel(root)
	_build_skill_detail_popup(root)
	_build_mobile_flight_and_guide_ui(root)

func _fit_quest_tracker_height() -> void:
	if not is_instance_valid(quest_tracker_panel):
		return
	var target_h: float = 42.0 if _quest_collapsed else 84.0
	quest_tracker_panel.offset_right = quest_tracker_panel.offset_left + 292.0
	quest_tracker_panel.offset_bottom = quest_tracker_panel.offset_top + target_h
	quest_tracker_panel.size = Vector2(292.0, target_h)

func _place_btn_at_center(btn: Button, c_pos: Vector2) -> void:
	if is_instance_valid(btn):
		btn.position = c_pos - btn.size * 0.5

func _relayout_responsive_hud() -> void:
	var vp := get_viewport()
	if not vp:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x < 320.0 or vp_size.y < 240.0:
		return

	# Tự động cân chỉnh biên an toàn đồng nhất Mobile-First cho mọi tỷ lệ màn hình
	var extra_x: float = clampf((vp_size.x - 1440.0) * 0.08, 0.0, 22.0)
	var bottom_pad: float = 156.0

	joy_center = Vector2(118.0 + extra_x, vp_size.y - 122.0)
	if is_instance_valid(joy_base):
		joy_base.position = joy_center - Vector2(joy_radius, joy_radius)

	# Cụm chiến đấu 1.5x đồng trục chuẩn Mobile-First (0 chồng lấn · thẳng hàng dọc/ngang · Auto ở vị trí 1 · Lướt Né ở vị trí 2!)
	var atk_pos := Vector2(vp_size.x - (162.0 + extra_x), vp_size.y - bottom_pad)
	_place_btn_at_center(btn_attack, atk_pos)

	# Vòng cung 4 Kỹ Năng đều đặn quanh [J] (R ~ 198px, bước cung đồng nhất ~104px)
	var skill_offsets := [
		Vector2(-198.0, -14.0),   # Skill 1 [1]
		Vector2(-166.0, -112.0),  # Skill 2 [2]
		Vector2(-88.0, -182.0),   # Skill 3 [3]
		Vector2(14.0, -202.0),    # Skill 4 [4]
	]
	var skill_btns: Array[Button] = [btn_skill1, btn_skill2, btn_skill3, btn_skill4]
	for i in range(4):
		_place_btn_at_center(skill_btns[i], atk_pos + skill_offsets[i])

	# Vòng tiện ích nội tâm phía trên/trái [J]: M.Tiêu & Auto (Vị trí 1 ngay trên [J])
	_place_btn_at_center(btn_target_cycle, atk_pos + Vector2(-108.0, -32.0))
	_place_btn_at_center(btn_auto_battle, atk_pos + Vector2(-12.0, -104.0))

	# Cột tiện ích bên phải [J] thẳng hàng x = +112 (bước dọc đều 88px): Xuống · Lên · Cưỡi · H.Bình · F2
	_place_btn_at_center(btn_mount_quick, atk_pos + Vector2(112.0, -84.0))
	_place_btn_at_center(btn_pk_mode, atk_pos + Vector2(112.0, 4.0))

	# Hàng đáy thẳng hàng y = +92 sát trên thanh EXP: [Z] · [Space] · [Shift (Vị trí 2)] · [F1] · [F2]
	_place_btn_at_center(btn_quick_hp, atk_pos + Vector2(24.0, 92.0))
	_place_btn_at_center(btn_quick_mp, atk_pos + Vector2(112.0, 92.0))
	_place_btn_at_center(btn_dodge, atk_pos + Vector2(-98.0, 92.0))
	_place_btn_at_center(btn_jump, atk_pos + Vector2(-198.0, 92.0))
	_place_btn_at_center(btn_meditate, atk_pos + Vector2(-284.0, 92.0))

	# Cột hành động bên trái thẳng hàng trên [Z] (x = -284, bước dọc đều 88px): [V] · [E] · [Z]
	_place_btn_at_center(btn_interact, atk_pos + Vector2(-284.0, 4.0))
	_place_btn_at_center(btn_fly, atk_pos + Vector2(-284.0, -84.0))

	# Nút bay Lên/Xuống (chỉ hiện khi đang bay) xếp thẳng cột phải trên Thú Cưỡi (x = +112)
	_place_btn_at_center(btn_fly_up, atk_pos + Vector2(112.0, -172.0))
	_place_btn_at_center(btn_fly_down, atk_pos + Vector2(112.0, -260.0))

	_fit_quest_tracker_height()

	# Đảm bảo kích thước popup luôn nằm gọn trong màn hình Mobile (clamp 92% x 88%)
	if is_instance_valid(mount_panel):
		UITheme.fit_centered_window(mount_panel, Vector2(660, 490), 0.92, 0.88)
	if is_instance_valid(guide_popup):
		UITheme.fit_centered_window(guide_popup, Vector2(580, 400), 0.92, 0.86)
	if is_instance_valid(skill_detail_panel):
		var sd_w: float = minf(360.0, vp_size.x - 24.0)
		var sd_h: float = minf(228.0, vp_size.y * 0.42)
		skill_detail_panel.offset_left = -sd_w - 14.0
		skill_detail_panel.offset_right = -14.0
		skill_detail_panel.offset_top = -sd_h - 246.0
		skill_detail_panel.offset_bottom = -246.0

func _refresh_auto_battle_button() -> void:
	if not is_instance_valid(btn_auto_battle) or not is_instance_valid(player):
		return
	var is_on: bool = (player.get("auto_battle_enabled") == true)
	var next_state: int = 1 if is_on else 0
	if next_state == _cached_auto_state:
		return
	_cached_auto_state = next_state
	var border_col := Color(0.32, 1.0, 0.58, 1.0) if is_on else Color(0.95, 0.82, 0.38, 0.92)
	var bg_col := Color(0.08, 0.28, 0.16, 0.96) if is_on else Color(0.06, 0.10, 0.16, 0.94)
	btn_auto_battle.add_theme_stylebox_override("normal", UITheme.make_round_style(70, bg_col, border_col, 3))
	var icon_lbl := btn_auto_battle.get_node_or_null("UtilIcon") as Label
	var hint_lbl := btn_auto_battle.get_node_or_null("UtilHint") as Label
	if is_instance_valid(icon_lbl):
		icon_lbl.add_theme_color_override("font_color", border_col)
	if is_instance_valid(hint_lbl):
		hint_lbl.text = "Auto ON" if is_on else "Auto"
		hint_lbl.add_theme_color_override("font_color", border_col)

func _add_pill_count_badge(btn: Button, d: int, init_txt: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = init_txt
	lbl.position = Vector2(0, 3.0)
	lbl.size = Vector2(d, 16.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(lbl)
	return lbl

func _build_target_hud_panel(root: Control) -> void:
	# Container xếp tầng dọc ở chính giữa đỉnh (Target + Lời mời mạng không bao giờ đè nhau)
	top_center_stack = VBoxContainer.new()
	top_center_stack.name = "TopCenterStack"
	top_center_stack.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_center_stack.offset_left = -196.0
	top_center_stack.offset_right = 196.0
	top_center_stack.offset_top = 82.0
	top_center_stack.offset_bottom = 320.0
	top_center_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center_stack.add_theme_constant_override("separation", 6)
	root.add_child(top_center_stack)

	target_hud_panel = PanelContainer.new()
	target_hud_panel.name = "TargetHudPanel"
	target_hud_panel.visible = false
	target_hud_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(1.0, 0.48, 0.30, 0.95), Color(0.07, 0.05, 0.11, 0.94), 2, 8, 8))
	UITheme.decorate_xianxia_panel(target_hud_panel, Color(1.0, 0.65, 0.35, 0.9), 9.0, false)
	top_center_stack.add_child(target_hud_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	target_hud_panel.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	vb.add_child(top_hb)

	target_name_lbl = Label.new()
	target_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_name_lbl.text = "🎯 Mục tiêu"
	target_name_lbl.add_theme_font_size_override("font_size", _mfs(13, 15))
	target_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	top_hb.add_child(target_name_lbl)

	var btn_clr := Button.new()
	btn_clr.text = "✕"
	btn_clr.custom_minimum_size = Vector2(28, 26)
	btn_clr.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_clr, false, Color(1.0, 0.45, 0.38))
	btn_clr.tooltip_text = "Bỏ chỉ định mục tiêu [Esc]"
	btn_clr.pressed.connect(func():
		if is_instance_valid(player) and player.has_method("clear_target"):
			player.call("clear_target")
	)
	top_hb.add_child(btn_clr)

	var hp_pair := _create_progress_bar(Color(0.92, 0.22, 0.22, 0.96), "HP")
	target_hp_bar = hp_pair[0]
	target_hp_bar.custom_minimum_size = Vector2(280, 15)
	target_hp_lbl = hp_pair[1]
	vb.add_child(target_hp_bar)

	target_info_lbl = Label.new()
	target_info_lbl.text = ""
	target_info_lbl.add_theme_font_size_override("font_size", _mfs(11, 13))
	target_info_lbl.add_theme_color_override("font_color", Color(0.80, 0.88, 0.95))
	vb.add_child(target_info_lbl)

	target_player_actions_hb = HBoxContainer.new()
	target_player_actions_hb.add_theme_constant_override("separation", 6)
	target_player_actions_hb.visible = false
	vb.add_child(target_player_actions_hb)

	var act_btn_h: float = 36.0 if UITheme.is_mobile() else 30.0
	target_btn_friend = Button.new()
	target_btn_friend.text = "🤝 Kết Bạn"
	target_btn_friend.custom_minimum_size = Vector2(92, act_btn_h)
	target_btn_friend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_btn_friend.focus_mode = Control.FOCUS_NONE
	target_btn_friend.add_theme_font_size_override("font_size", _mfs(11, 12))
	UITheme.apply_gold_button(target_btn_friend, false)
	target_btn_friend.pressed.connect(_on_target_add_friend_pressed)
	target_player_actions_hb.add_child(target_btn_friend)

	target_btn_party = Button.new()
	target_btn_party.text = "👥 Tổ Đội"
	target_btn_party.custom_minimum_size = Vector2(92, act_btn_h)
	target_btn_party.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_btn_party.focus_mode = Control.FOCUS_NONE
	target_btn_party.add_theme_font_size_override("font_size", _mfs(11, 12))
	UITheme.apply_gold_button(target_btn_party, false)
	target_btn_party.pressed.connect(_on_target_invite_party_pressed)
	target_player_actions_hb.add_child(target_btn_party)

	target_btn_duel = Button.new()
	target_btn_duel.text = "⚔ Tỷ Thí"
	target_btn_duel.custom_minimum_size = Vector2(74, act_btn_h)
	target_btn_duel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_btn_duel.focus_mode = Control.FOCUS_NONE
	target_btn_duel.add_theme_font_size_override("font_size", _mfs(11, 12))
	UITheme.apply_gold_button(target_btn_duel, true, Color(1.0, 0.56, 0.24))
	target_btn_duel.pressed.connect(_on_target_duel_pressed)
	target_player_actions_hb.add_child(target_btn_duel)

	target_btn_whisper = Button.new()
	target_btn_whisper.text = "💬 Mật"
	target_btn_whisper.custom_minimum_size = Vector2(68, act_btn_h)
	target_btn_whisper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_btn_whisper.focus_mode = Control.FOCUS_NONE
	target_btn_whisper.add_theme_font_size_override("font_size", _mfs(11, 12))
	UITheme.apply_gold_button(target_btn_whisper, false)
	target_btn_whisper.pressed.connect(_on_target_whisper_pressed)
	target_player_actions_hb.add_child(target_btn_whisper)

	_build_net_invite_banner(root)

func _build_net_invite_banner(root: Control) -> void:
	_net_invite_panel = PanelContainer.new()
	_net_invite_panel.name = "NetInviteBanner"
	_net_invite_panel.visible = false
	_net_invite_panel.clip_contents = true
	_net_invite_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.JADE_ACCENT, UITheme.BG_INK_DARK, 2, 10, 10))
	UITheme.decorate_xianxia_panel(_net_invite_panel, UITheme.JADE_ACCENT, 10.0, false)
	if is_instance_valid(top_center_stack):
		top_center_stack.add_child(_net_invite_panel)
	else:
		root.add_child(_net_invite_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	_net_invite_panel.add_child(hb)

	_net_invite_lbl = Label.new()
	_net_invite_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_net_invite_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_invite_lbl.add_theme_font_size_override("font_size", _mfs(12, 14))
	_net_invite_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	hb.add_child(_net_invite_lbl)

	var btn_ok := Button.new()
	btn_ok.text = "✓ Đồng Ý"
	btn_ok.custom_minimum_size = Vector2(78, 30)
	btn_ok.focus_mode = Control.FOCUS_NONE
	btn_ok.pressed.connect(_on_net_invite_accept)
	hb.add_child(btn_ok)

	var btn_no := Button.new()
	btn_no.text = "✕"
	btn_no.custom_minimum_size = Vector2(34, 30)
	btn_no.focus_mode = Control.FOCUS_NONE
	btn_no.pressed.connect(func():
		var kind: String = str(_pending_invite_data.get("kind", ""))
		if kind == "duel":
			var nm_d := get_node_or_null("/root/NetworkManager")
			if nm_d and nm_d.has_method("request_respond_duel"):
				nm_d.call("request_respond_duel", int(_pending_invite_data.get("peer_id", -1)), false)
		_pending_invite_data.clear()
		if is_instance_valid(_net_invite_panel):
			_net_invite_panel.visible = false
	)
	hb.add_child(btn_no)

	var nm := get_node_or_null("/root/NetworkManager")
	if nm:
		if nm.has_signal("friend_request_received") and not nm.is_connected("friend_request_received", _on_net_friend_request_received):
			nm.connect("friend_request_received", _on_net_friend_request_received)
		if nm.has_signal("party_invite_received") and not nm.is_connected("party_invite_received", _on_net_party_invite_received):
			nm.connect("party_invite_received", _on_net_party_invite_received)
		if nm.has_signal("duel_invite_received") and not nm.is_connected("duel_invite_received", _on_net_duel_invite_received):
			nm.connect("duel_invite_received", _on_net_duel_invite_received)

func _on_net_friend_request_received(from_peer_id: int, from_name: String) -> void:
	_pending_invite_data = {"kind": "friend", "peer_id": from_peer_id, "name": from_name}
	if is_instance_valid(_net_invite_lbl):
		_net_invite_lbl.text = "🤝 %s muốn kết bạn với bạn!" % from_name
	if is_instance_valid(_net_invite_panel):
		_net_invite_panel.visible = true

func _on_net_party_invite_received(p_id: String, from_peer_id: int, from_name: String) -> void:
	_pending_invite_data = {"kind": "party", "party_id": p_id, "peer_id": from_peer_id, "name": from_name}
	if is_instance_valid(_net_invite_lbl):
		_net_invite_lbl.text = "👥 %s mời bạn vào Tổ Đội!" % from_name
	if is_instance_valid(_net_invite_panel):
		_net_invite_panel.visible = true

func _on_net_duel_invite_received(from_peer_id: int, from_name: String) -> void:
	_pending_invite_data = {"kind": "duel", "peer_id": from_peer_id, "name": from_name}
	if is_instance_valid(_net_invite_lbl):
		_net_invite_lbl.text = "⚔ %s mời bạn Tỷ Thí 1-1! (Dừng ở 10%% HP, không tử vong)" % from_name
	if is_instance_valid(_net_invite_panel):
		_net_invite_panel.visible = true

func _on_net_invite_accept() -> void:
	var kind: String = str(_pending_invite_data.get("kind", ""))
	if kind == "friend":
		var sm := get_node_or_null("/root/SocialManager")
		if sm and sm.has_method("accept_friend_request"):
			sm.call("accept_friend_request", str(_pending_invite_data.get("name", "")))
	elif kind == "party":
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("request_join_party"):
			nm.call("request_join_party", str(_pending_invite_data.get("party_id", "")))
	elif kind == "duel":
		var nm_d := get_node_or_null("/root/NetworkManager")
		if nm_d and nm_d.has_method("request_respond_duel"):
			nm_d.call("request_respond_duel", int(_pending_invite_data.get("peer_id", -1)), true)
	_pending_invite_data.clear()
	if is_instance_valid(_net_invite_panel):
		_net_invite_panel.visible = false

func _on_target_add_friend_pressed() -> void:
	if not is_instance_valid(player):
		return
	var tgt = player.get("current_target")
	if not is_instance_valid(tgt):
		return
	var t_name: String = str(player.call("get_target_display_name", tgt)) if player.has_method("get_target_display_name") else str(tgt.get("player_name"))
	var peer_id: int = int(tgt.get("peer_id")) if tgt.get("peer_id") != null else -1
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("send_friend_request"):
		var res: String = str(sm.call("send_friend_request", t_name, peer_id))
		if player.has_method("show_floating_text"):
			player.call("show_floating_text", player.global_position, res, Color(0.4, 1.0, 0.78))

func _on_target_invite_party_pressed() -> void:
	if not is_instance_valid(player):
		return
	var tgt = player.get("current_target")
	if not is_instance_valid(tgt):
		return
	var peer_id: int = int(tgt.get("peer_id")) if tgt.get("peer_id") != null else -1
	var t_name: String = str(player.call("get_target_display_name", tgt)) if player.has_method("get_target_display_name") else str(tgt.get("player_name"))
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and peer_id > 0 and nm.has_method("request_invite_party"):
		nm.call("request_invite_party", peer_id)
		if player.has_method("show_floating_text"):
			player.call("show_floating_text", player.global_position, "👥 Đã gửi lời mời Tổ Đội tới %s!" % t_name, Color(0.45, 0.90, 1.0))

func _on_target_duel_pressed() -> void:
	if not is_instance_valid(player):
		return
	var tgt = player.get("current_target")
	if not is_instance_valid(tgt) or tgt == player:
		return
	var peer_id: int = int(tgt.get("peer_id")) if tgt.get("peer_id") != null else -1
	var t_name: String = str(player.call("get_target_display_name", tgt)) if player.has_method("get_target_display_name") else str(tgt.get("player_name"))
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("request_duel"):
		var res: String = str(osm.call("request_duel", t_name, peer_id))
		if player.has_method("show_floating_text"):
			player.call("show_floating_text", player.global_position, res, Color(1.0, 0.78, 0.30))

func _on_target_whisper_pressed() -> void:
	if not is_instance_valid(player):
		return
	var tgt = player.get("current_target")
	if not is_instance_valid(tgt) or tgt == player:
		return
	var t_name: String = str(player.call("get_target_display_name", tgt)) if player.has_method("get_target_display_name") else str(tgt.get("player_name"))
	if t_name.is_empty():
		return
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("start_whisper"):
		cs.call("start_whisper", t_name)

func _bind_skill_hold_inspect(btn: Button, slot: int) -> void:
	if not btn:
		return
	var cap_slot: int = slot
	btn.button_down.connect(func():
		_hold_slot = cap_slot
		_hold_elapsed = 0.0
		_hold_popup_shown = false
	)
	btn.button_up.connect(func():
		var should_cast: bool = (_hold_slot == cap_slot) and (not _hold_popup_shown)
		_end_hold_inspect()
		if should_cast and is_instance_valid(player):
			match cap_slot:
				0:
					if player.has_method("perform_attack"):
						player.call("perform_attack")
				1:
					if player.has_method("cast_skill_1"):
						player.call("cast_skill_1")
				2:
					if player.has_method("cast_skill_2"):
						player.call("cast_skill_2")
				3:
					if player.has_method("cast_skill_3"):
						player.call("cast_skill_3")
				4:
					if player.has_method("cast_skill_4"):
						player.call("cast_skill_4")
	)

func _end_hold_inspect() -> void:
	_hold_slot = -1
	_hold_elapsed = 0.0
	_hold_popup_shown = false
	if is_instance_valid(skill_detail_panel):
		skill_detail_panel.visible = false

func _build_skill_detail_popup(root: Control) -> void:
	skill_detail_panel = PanelContainer.new()
	skill_detail_panel.name = "SkillDetailPopup"
	skill_detail_panel.clip_contents = true
	skill_detail_panel.anchor_left = 1.0
	skill_detail_panel.anchor_right = 1.0
	skill_detail_panel.anchor_top = 1.0
	skill_detail_panel.anchor_bottom = 1.0
	skill_detail_panel.offset_left = -510.0
	skill_detail_panel.offset_right = -160.0
	skill_detail_panel.offset_top = -556.0
	skill_detail_panel.offset_bottom = -356.0
	skill_detail_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skill_detail_panel.z_index = 25
	skill_detail_panel.visible = false
	skill_detail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_detail_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_INK_DARK, 3, 10, 11))
	UITheme.decorate_xianxia_panel(skill_detail_panel, UITheme.GOLD_BRIGHT, 14.0, true)
	root.add_child(skill_detail_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	skill_detail_panel.add_child(vb)

	# Dòng 1: Icon + Tên Chiêu + Huy hiệu Bậc / Khóa
	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	skill_detail_icon = TextureRect.new()
	skill_detail_icon.custom_minimum_size = Vector2(36, 36)
	skill_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skill_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skill_detail_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(skill_detail_icon)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_theme_constant_override("separation", 2)
	hdr.add_child(title_vb)

	skill_detail_title_lbl = Label.new()
	skill_detail_title_lbl.text = "✦ Kỹ Năng"
	skill_detail_title_lbl.add_theme_font_size_override("font_size", 14)
	skill_detail_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	skill_detail_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	skill_detail_title_lbl.add_theme_constant_override("outline_size", 3)
	skill_detail_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(skill_detail_title_lbl)

	skill_detail_tier_lbl = Label.new()
	skill_detail_tier_lbl.text = "Bậc I"
	skill_detail_tier_lbl.add_theme_font_size_override("font_size", 11)
	skill_detail_tier_lbl.add_theme_color_override("font_color", Color(0.68, 0.94, 1.0))
	skill_detail_tier_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(skill_detail_tier_lbl)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	# Dòng 2: Thông số thực chiến (Sát thương, MP, Hồi chiêu, Phạm vi)
	skill_detail_stats_lbl = RichTextLabel.new()
	skill_detail_stats_lbl.bbcode_enabled = true
	skill_detail_stats_lbl.fit_content = true
	skill_detail_stats_lbl.scroll_active = false
	skill_detail_stats_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_detail_stats_lbl.add_theme_font_size_override("normal_font_size", 11)
	vb.add_child(skill_detail_stats_lbl)

	# Dòng 3: Mô tả chiêu thức & hiệu ứng
	skill_detail_desc_lbl = RichTextLabel.new()
	skill_detail_desc_lbl.bbcode_enabled = true
	skill_detail_desc_lbl.fit_content = true
	skill_detail_desc_lbl.scroll_active = false
	skill_detail_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_detail_desc_lbl.add_theme_font_size_override("normal_font_size", 11)
	vb.add_child(skill_detail_desc_lbl)

	# Dòng 4: Bậc tiến hóa kế tiếp
	skill_detail_evo_lbl = Label.new()
	skill_detail_evo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_detail_evo_lbl.add_theme_font_size_override("font_size", 10)
	skill_detail_evo_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	skill_detail_evo_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(skill_detail_evo_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "✦ Thả tay để đóng · Nhấn nhanh để xuất chiêu"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.add_theme_font_size_override("font_size", 9)
	hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.86, 0.85))
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hint_lbl)

func _show_skill_detail_popup(slot: int) -> void:
	if not is_instance_valid(skill_detail_panel) or not is_instance_valid(player):
		return
	if not player.has_method("get_skill_detail_info"):
		return
	var info: Dictionary = player.call("get_skill_detail_info", slot)
	if info.is_empty():
		return

	var btns: Array[Button] = [btn_attack, btn_skill1, btn_skill2, btn_skill3, btn_skill4]
	var s_idx: int = clampi(slot, 0, 4)
	if btns[s_idx] and btns[s_idx].icon:
		skill_detail_icon.texture = btns[s_idx].icon

	var unlocked: bool = bool(info.get("unlocked", true))
	var evo_lvl: int = clampi(int(info.get("evo_lvl", 0)), 0, 2)
	var roman: Array[String] = ["I", "II", "III"]
	var title_txt: String = str(info.get("title", "Kỹ Năng"))
	var cls_txt: String = str(info.get("class_name", "Kiếm Tu"))
	var loc_sk := get_node_or_null("/root/Loc")

	var raw_title: String = title_txt
	var raw_tier: String = ""
	if s_idx == 0:
		raw_tier = "✦ Đánh Thường · %s" % cls_txt
		skill_detail_tier_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	elif not unlocked:
		raw_tier = "🔒 Chưa mở khóa · Cần đạt %s" % str(info.get("unlock_req", "Trúc Cơ"))
		skill_detail_tier_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	else:
		var evo_bonus: int = int(info.get("evo_bonus_pct", 0))
		var bonus_tag := (" (+%d%% ST Tiến Hóa)" % evo_bonus) if evo_bonus > 0 else " (Cơ Bản)"
		raw_tier = "✦ %s · Bậc %s%s" % [cls_txt, roman[evo_lvl], bonus_tag]
		var tier_cols := [Color(0.70, 0.94, 1.0), Color(1.0, 0.88, 0.34), Color(1.0, 0.48, 0.30)]
		skill_detail_tier_lbl.add_theme_color_override("font_color", tier_cols[evo_lvl])

	var est_dmg: int = int(info.get("damage", 0))
	var atk_pct: int = int(info.get("atk_ratio_pct", 100))
	var mp_cost: int = int(info.get("mp_cost", 0))
	var cd_sec: float = float(info.get("cd_sec", 1.0))
	var range_txt: String = str(info.get("range_text", ""))

	var raw_stats: String = (
		"[color=#ff8a65]⚔ Sát thương:[/color] [color=#fff3c4]~%d[/color] [color=#b0c4de](%d%% Công)[/color]   " +
		"[color=#4fc3f7]💧 MP:[/color] [color=#e1f5fe]%d[/color]\n" +
		"[color=#ffd54f]⏱ Hồi chiêu:[/color] [color=#fff8e1]%.1fs[/color]   " +
		"[color=#80cbc4]🎯 Phạm vi:[/color] [color=#e0f2f1]%s[/color]"
	) % [est_dmg, atk_pct, mp_cost, cd_sec, range_txt]
	var raw_desc: String = "[color=#e8edf5]%s[/color]" % str(info.get("effect_text", ""))
	var raw_evo: String = "⬆ " + str(info.get("next_evo_text", ""))

	if loc_sk and loc_sk.has_method("tx"):
		skill_detail_title_lbl.set_meta("_loc_orig_vi", raw_title)
		skill_detail_title_lbl.text = str(loc_sk.call("tx", raw_title))
		skill_detail_tier_lbl.set_meta("_loc_orig_vi", raw_tier)
		skill_detail_tier_lbl.text = str(loc_sk.call("tx", raw_tier))
		skill_detail_stats_lbl.set_meta("_loc_orig_vi", raw_stats)
		skill_detail_stats_lbl.text = str(loc_sk.call("tx", raw_stats))
		skill_detail_desc_lbl.set_meta("_loc_orig_vi", raw_desc)
		skill_detail_desc_lbl.text = str(loc_sk.call("tx", raw_desc))
		skill_detail_evo_lbl.set_meta("_loc_orig_vi", raw_evo)
		skill_detail_evo_lbl.text = str(loc_sk.call("tx", raw_evo))
	else:
		skill_detail_title_lbl.text = raw_title
		skill_detail_tier_lbl.text = raw_tier
		skill_detail_stats_lbl.text = raw_stats
		skill_detail_desc_lbl.text = raw_desc
		skill_detail_evo_lbl.text = raw_evo
	skill_detail_panel.visible = true

func _build_mount_stable_panel(root: Control) -> void:
	mount_panel = PanelContainer.new()
	mount_panel.name = "MountStablePanel"
	mount_panel.visible = false
	UITheme.fit_centered_window(mount_panel, Vector2(660, 490), 0.92, 0.88)
	mount_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_INK_DARK, 3, 10, 14))
	UITheme.decorate_xianxia_panel(mount_panel, UITheme.GOLD_BRIGHT, 14.0, true)
	root.add_child(mount_panel)
	UITheme.ensure_modal_backdrop(root, mount_panel)
	mount_panel.visibility_changed.connect(_sync_hud_popup_layer)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mount_panel.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var t_lbl := Label.new()
	t_lbl.text = "🐉 KHO LINH THÚ & THÚ CƯỠI TAM GIỚI (Nhấn [G] cưỡi nhanh · [V] Bay · [Space] Nhảy)"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	hdr.add_child(t_lbl)

	var btn_x := Button.new()
	UITheme.apply_close_button(btn_x)
	btn_x.pressed.connect(func(): mount_panel.visible = false)
	hdr.add_child(btn_x)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	vb.add_child(top_bar)

	var btn_cloud := _create_menu_pill_btn(top_bar, "☁ Dùng Đám Mây Mặc Định", Color(0.55, 0.95, 1.0), func():
		Global.active_mount_id = ""
		if is_instance_valid(player) and player.has_method("dismount_beast"):
			player.call("dismount_beast", false)
		_refresh_mount_panel()
	)
	btn_cloud.custom_minimum_size = Vector2(185, 30)

	var btn_dismount := _create_menu_pill_btn(top_bar, "⬇ Xuống Thú", Color(1.0, 0.62, 0.45), func():
		if is_instance_valid(player) and player.has_method("dismount_beast"):
			player.call("dismount_beast", false)
		_refresh_mount_panel()
	)
	btn_dismount.custom_minimum_size = Vector2(115, 30)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	mount_list_vbox = VBoxContainer.new()
	mount_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mount_list_vbox.add_theme_constant_override("separation", 6)
	sc.add_child(mount_list_vbox)

func _sync_hud_popup_layer() -> void:
	var any_modal: bool = (is_instance_valid(mount_panel) and mount_panel.visible) or (is_instance_valid(guide_popup) and guide_popup.visible)
	layer = 62 if any_modal else 15

func _toggle_mount_panel() -> void:
	if not mount_panel:
		return
	mount_panel.visible = not mount_panel.visible
	if mount_panel.visible:
		_refresh_mount_panel()
		mount_panel.move_to_front()
	_sync_hud_popup_layer()

func _refresh_mount_panel() -> void:
	if not mount_list_vbox:
		return
	for c in mount_list_vbox.get_children():
		c.queue_free()

	var test_mode: bool = is_instance_valid(player) and (player.get("test_unlock_all_skills") == true)
	var cur_riding_id: String = str(player.get("active_mount_id")) if (is_instance_valid(player) and (player.get("is_mounted_beast") == true)) else ""

	for mid in BiCanhConfig.MOUNT_ORDER:
		var cfg := BiCanhConfig.get_mount_info(mid)
		if cfg.is_empty():
			continue
		var owned: bool = mid in Global.unlocked_mounts
		var unlocked: bool = owned or test_mode
		var lv: int = int(Global.mount_upgrade_levels.get(mid, 1)) if owned else 1
		var tier: String = str(cfg.get("tier", "Hạ Giới"))
		var tier_col: Color = BiCanhConfig.get_realm_rule(tier).get("badge_color", Color.WHITE)
		var can_fly: bool = bool(cfg.get("can_fly", false))
		var tame_pct: int = int(round(float(cfg.get("tame_rate", 0.10)) * 100.0))

		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _make_bar_style(Color(0.08, 0.12, 0.18, 0.92), tier_col if unlocked else Color(0.35, 0.35, 0.40, 0.65), 6, 1))
		mount_list_vbox.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_vb)

		var title_l := Label.new()
		var fly_badge := " ✦ [BAY + ĐẠP VÂN]" if bool(cfg.get("hoof_clouds", false)) else (" ✦ [THẦN THÚ BAY]" if can_fly else " · [Chạy + Nhảy]")
		var lv_tag := (" (Cấp %d)" % lv) if owned else (" [Mở Test]" if test_mode else " [Chưa thu phục]")
		title_l.text = "%s [%s]%s%s" % [str(cfg["name"]), tier, fly_badge, lv_tag]
		title_l.add_theme_font_size_override("font_size", 12)
		title_l.add_theme_color_override("font_color", tier_col if unlocked else Color(0.60, 0.64, 0.70))
		info_vb.add_child(title_l)

		var sub_l := Label.new()
		var g_pct := int(round((float(cfg.get("ground_speed_mult", 1.45)) - 1.0) * 100.0))
		var f_txt := (" | Bay +%d%%" % int(round((float(cfg.get("fly_speed_mult", 1.35)) - 1.0) * 100.0))) if can_fly else ""
		sub_l.text = "Tốc chạy +%d%%%s | Đánh & Xuất Chiêu Trên Lưng Thú | Rơi từ Boss Vương Thú %s: %d%%" % [g_pct, f_txt, tier, tame_pct]
		sub_l.add_theme_font_size_override("font_size", 10)
		sub_l.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
		info_vb.add_child(sub_l)

		var stat_b: Dictionary = BiCanhConfig.get_mount_stat_bonuses(mid, lv, Global.active_realm_suppression)
		var sup_note := " [Áp Chế %s]" % Global.active_realm_suppression if (not Global.active_realm_suppression.is_empty() and float(stat_b.get("suppression_scale", 1.0)) < 0.999) else ""
		var stat_l := Label.new()
		stat_l.text = "✦ Cộng chỉ số khi cưỡi: +%d HP · +%d MP · +%d Công · +%d Thủ · +%d Tốc%s" % [
			int(stat_b.get("hp", 0)),
			int(stat_b.get("mp", 0)),
			int(stat_b.get("atk", 0)),
			int(stat_b.get("def", 0)),
			int(round(float(stat_b.get("speed", 0.0)))),
			sup_note
		]
		stat_l.add_theme_font_size_override("font_size", 10)
		stat_l.add_theme_color_override("font_color", Color(0.55, 1.0, 0.72) if unlocked else Color(0.55, 0.65, 0.60))
		info_vb.add_child(stat_l)

		var captured_id: String = mid
		var act_vb := VBoxContainer.new()
		act_vb.add_theme_constant_override("separation", 4)
		hb.add_child(act_vb)

		var row1 := HBoxContainer.new()
		row1.add_theme_constant_override("separation", 4)
		act_vb.add_child(row1)

		var btn_ride := Button.new()
		btn_ride.custom_minimum_size = Vector2(86, 28)
		btn_ride.disabled = not unlocked
		btn_ride.add_theme_font_size_override("font_size", 11)
		btn_ride.text = "✓ Đang Cưỡi" if cur_riding_id == mid else ("Cưỡi Ngay" if unlocked else "Chưa Có")
		btn_ride.pressed.connect(func():
			if is_instance_valid(player) and player.has_method("mount_beast"):
				player.call("mount_beast", captured_id, false)
				mount_panel.visible = false
		)
		row1.add_child(btn_ride)

		if can_fly:
			var btn_fly_m := Button.new()
			btn_fly_m.custom_minimum_size = Vector2(74, 28)
			btn_fly_m.disabled = not unlocked
			btn_fly_m.add_theme_font_size_override("font_size", 11)
			btn_fly_m.text = "Bay Ngay"
			btn_fly_m.pressed.connect(func():
				if is_instance_valid(player) and player.has_method("mount_beast"):
					player.call("mount_beast", captured_id, true)
					mount_panel.visible = false
			)
			row1.add_child(btn_fly_m)

		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 4)
		act_vb.add_child(row2)

		var upg_info: Dictionary = Global.get_mount_upgrade_info(mid)
		var is_max_lv: bool = bool(upg_info["is_max"])
		var is_bt: bool = bool(upg_info["is_breakthrough"])
		var req_yd_q: String = str(upg_info["req_quality"])
		var req_yd_qty: int = int(upg_info["req_yeo_dan"])
		var have_yd_qty: int = Global.count_boss_material_by_quality(req_yd_q) if not is_max_lv else 0
		var upg_cost: int = int(upg_info["lt_cost"])

		var req_l := Label.new()
		if is_max_lv:
			req_l.text = "✦ Đã đạt Đỉnh Phong Thú Vương Cấp %d/%d!" % [lv, Global.MAX_MOUNT_LEVEL]
			req_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		else:
			var act_txt := "⚡ Đột Phá C%d→C%d" % [lv, int(upg_info["next_lv"])] if is_bt else "⬆ Nâng C%d→C%d" % [lv, int(upg_info["next_lv"])]
			req_l.text = "%s: %d LT + %d Yêu Đan [%s] (Có %d)" % [act_txt, upg_cost, req_yd_qty, req_yd_q, have_yd_qty]
			req_l.add_theme_color_override("font_color", Color(1.0, 0.82, 0.32) if is_bt else Color(0.74, 0.88, 1.0))
		req_l.add_theme_font_size_override("font_size", 10)
		info_vb.add_child(req_l)

		var btn_upg := Button.new()
		btn_upg.custom_minimum_size = Vector2(106, 26)
		btn_upg.add_theme_font_size_override("font_size", 10)
		if is_max_lv:
			btn_upg.text = "✦ MAX C%d" % Global.MAX_MOUNT_LEVEL
			btn_upg.disabled = true
		else:
			var can_upg: bool = owned and (Global.count_all_linh_thach() >= upg_cost) and (have_yd_qty >= req_yd_qty)
			btn_upg.text = ("⚡ Đột Phá C%d" % int(upg_info["next_lv"])) if is_bt else ("⬆ Nâng C%d" % int(upg_info["next_lv"]))
			btn_upg.tooltip_text = "Cần %d LT + %d Yêu Đan [%s] (Hiện có: %d)" % [upg_cost, req_yd_qty, req_yd_q, have_yd_qty]
			btn_upg.disabled = not can_upg
			btn_upg.pressed.connect(func():
				var res: Dictionary = Global.feed_upgrade_mount(captured_id)
				if bool(res.get("success", false)):
					GameSFX.play("craft", -2.0)
					if is_instance_valid(player) and player.has_method("recalculate_stats"):
						player.call("recalculate_stats")
						player.call("save_data_to_global")
					var ui_bag := get_tree().current_scene.get_node_or_null("CharacterUI") if get_tree().current_scene else null
					if ui_bag and ui_bag.has_method("refresh_inventory_ui"):
						ui_bag.call("refresh_inventory_ui")
					_refresh_mount_panel()
			)
		row2.add_child(btn_upg)

		var cur_pet_id: String = str(player.get("companion_pet_id")) if is_instance_valid(player) else ""
		var btn_pet := Button.new()
		btn_pet.custom_minimum_size = Vector2(74, 26)
		btn_pet.add_theme_font_size_override("font_size", 10)
		btn_pet.disabled = not unlocked
		btn_pet.text = "✕ Thu Hồi" if cur_pet_id == mid else "🐾 Trợ Chiến"
		btn_pet.pressed.connect(func():
			if is_instance_valid(player):
				if str(player.get("companion_pet_id")) == captured_id and player.has_method("dismiss_companion_pet"):
					player.call("dismiss_companion_pet")
				elif player.has_method("summon_companion_pet"):
					player.call("summon_companion_pet", captured_id)
				_refresh_mount_panel()
		)
		row2.add_child(btn_pet)

func _refresh_pk_button() -> void:
	if not is_instance_valid(btn_pk_mode):
		return
	var next_state: int = 0
	if not Global.is_in_safe_zone:
		next_state = 2 if Global.pk_mode_enabled else 1
	if next_state == _cached_pk_state:
		return
	_cached_pk_state = next_state
	var col_border := Color(0.45, 0.95, 0.72)
	var col_bg := Color(0.06, 0.18, 0.14, 0.94)
	var icon_txt := "🛡"
	var hint_txt := "H.Bình"
	if next_state == 2:
		col_border = UITheme.CRIMSON_PK
		col_bg = Color(0.30, 0.08, 0.09, 0.96)
		icon_txt = "⚔"
		hint_txt = "Đồ Sát"
	elif next_state == 1:
		col_border = UITheme.GOLD_BRIGHT
		col_bg = Color(0.14, 0.14, 0.22, 0.94)
		icon_txt = "⚔"
		hint_txt = "H.Bình"
	btn_pk_mode.add_theme_stylebox_override("normal", UITheme.make_round_style(70, col_bg, col_border, 2))
	btn_pk_mode.add_theme_stylebox_override("hover", UITheme.make_round_style(70, col_bg.lightened(0.12), col_border, 2))
	btn_pk_mode.add_theme_stylebox_override("pressed", UITheme.make_round_style(70, col_bg.darkened(0.15), col_border, 2))
	if is_instance_valid(_pk_icon_lbl):
		_pk_icon_lbl.text = icon_txt
		_pk_icon_lbl.add_theme_color_override("font_color", col_border)
	if is_instance_valid(_pk_hint_lbl):
		_pk_hint_lbl.text = hint_txt
		_pk_hint_lbl.add_theme_color_override("font_color", col_border)

func _create_progress_bar(fill_col: Color, init_text: String) -> Array:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(180, 18)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.show_percentage = false
	bar.max_value = 100
	bar.value = 100
	bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.04, 0.06, 0.10, 0.92), Color(0.35, 0.35, 0.42, 0.8), 4, 1))
	bar.add_theme_stylebox_override("fill", _make_bar_style(fill_col, Color(1, 1, 1, 0.25), 4, 0))

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = init_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	bar.add_child(lbl)
	return [bar, lbl]

func _create_menu_pill_btn(parent: Control, txt: String, col: Color, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(72, 28)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", col)
	UITheme.apply_gold_button(btn, false, col)
	btn.pressed.connect(cb)
	parent.add_child(btn)
	return btn

func _toggle_scene_ui(node_name: String, scene_path: String) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var ui = scene.get_node_or_null(node_name)
	if not ui:
		ui = scene.find_child(node_name, true, false)
	if not ui and ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed:
			ui = packed.instantiate()
			ui.name = node_name
			scene.add_child(ui)
	if not ui:
		return

	if ui.has_method("toggle_ui"):
		ui.call("toggle_ui")
	elif ui.has_method("toggle_panel"):
		ui.call("toggle_panel")
	elif ui.has_node("Panel"):
		var p: Control = ui.get_node("Panel")
		p.visible = not p.visible
		if p.visible and ui.has_method("refresh_recipe_ui"):
			ui.call("refresh_recipe_ui")
		elif p.visible and ui.has_method("refresh_ui"):
			ui.call("refresh_ui")
	elif ui.has_method("open_ui"):
		ui.call("open_ui")

func _trigger_nearby_interaction() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev_up := InputEventKey.new()
	ev_up.keycode = KEY_E
	ev_up.physical_keycode = KEY_E
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

func _create_round_utility_btn(parent: Control, d: int, emoji_icon: String, hint_txt: String, tip: String, border_col: Color, cb: Callable) -> Button:
	var btn := _create_action_btn(parent, Vector2.ZERO, d, "", "", border_col, 2)
	btn.tooltip_text = tip
	btn.button_down.connect(cb)

	var ic := Label.new()
	ic.name = "UtilIcon"
	ic.text = emoji_icon
	ic.position = Vector2(0, 7)
	ic.size = Vector2(d, int(float(d) * 0.50))
	ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ic.add_theme_font_size_override("font_size", 24 if d >= 64 else 18)
	ic.add_theme_color_override("font_color", border_col)
	ic.add_theme_color_override("font_outline_color", Color.BLACK)
	ic.add_theme_constant_override("outline_size", 3)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(ic)

	var hl := Label.new()
	hl.name = "UtilHint"
	hl.text = hint_txt
	hl.position = Vector2(0, d - 24)
	hl.size = Vector2(d, 20)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.add_theme_font_size_override("font_size", 13 if d >= 64 else 11)
	hl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	hl.add_theme_color_override("font_outline_color", Color.BLACK)
	hl.add_theme_constant_override("outline_size", 3)
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hl)
	return btn

func _create_action_btn(parent: Control, center_pos: Vector2, d: int, icon_path: String, key_hint: String, border_col: Color, border_w: int, icon_pad: int = 2) -> Button:
	var btn := Button.new()
	btn.size = Vector2(d, d)
	btn.custom_minimum_size = Vector2(d, d)
	btn.position = center_pos - Vector2(d, d) * 0.5
	btn.focus_mode = Control.FOCUS_NONE
	btn.flat = false
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.mouse_filter = Control.MOUSE_FILTER_STOP

	var normal_st := _make_round_style(d, Color(0.055, 0.095, 0.165, 0.94), border_col, maxi(2, border_w))
	var hover_st := _make_round_style(d, Color(0.12, 0.19, 0.30, 0.98), Color(1.0, 0.94, 0.58, 1.0), maxi(2, border_w) + 1)
	if icon_pad > 0:
		normal_st = normal_st.duplicate() as StyleBoxFlat
		normal_st.set_content_margin_all(icon_pad)
		hover_st = hover_st.duplicate() as StyleBoxFlat
		hover_st.set_content_margin_all(icon_pad)
	btn.add_theme_stylebox_override("normal", normal_st)
	btn.add_theme_stylebox_override("hover", hover_st)
	btn.add_theme_stylebox_override("pressed", hover_st)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Vòng chỉ kim tuyến nội tâm tạo hiệu ứng ngọc bội viền kép Tu Tiên
	var inner_d: int = maxi(16, d - 10)
	var inner_ring := Panel.new()
	inner_ring.position = Vector2(5, 5)
	inner_ring.size = Vector2(inner_d, inner_d)
	inner_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ir_st := StyleBoxFlat.new()
	ir_st.bg_color = Color(0, 0, 0, 0)
	ir_st.border_color = Color(border_col.r, border_col.g, border_col.b, 0.36)
	ir_st.set_border_width_all(1)
	ir_st.set_corner_radius_all(int(float(inner_d) * 0.5))
	inner_ring.add_theme_stylebox_override("panel", ir_st)
	btn.add_child(inner_ring)

	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path)
		btn.expand_icon = true

	if not key_hint.is_empty():
		var hint_lbl := Label.new()
		hint_lbl.text = key_hint
		hint_lbl.position = Vector2(-6.0, d - 18.0)
		hint_lbl.size = Vector2(d + 12.0, 18.0)
		hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint_lbl.add_theme_font_size_override("font_size", 12 if d >= 68 else 10)
		hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
		hint_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		hint_lbl.add_theme_constant_override("outline_size", 3)
		hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hint_lbl)

	parent.add_child(btn)
	return btn

func _add_cooldown_overlay(btn: Button, d: int) -> Array:
	var overlay := Panel.new()
	overlay.name = "CDOverlay"
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(d, d)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_theme_stylebox_override("panel", _make_round_style(d, Color(0.04, 0.05, 0.08, 0.82), Color(0, 0, 0, 0), 0))
	overlay.visible = false
	btn.add_child(overlay)

	var lbl := Label.new()
	lbl.name = "CDLabel"
	lbl.position = Vector2.ZERO
	lbl.size = Vector2(d, d)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	overlay.add_child(lbl)

	return [overlay, lbl]

func _add_lock_overlay(btn: Button, d: int, req_realm_txt: String) -> Panel:
	var overlay := Panel.new()
	overlay.name = "LockOverlay"
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(d, d)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_theme_stylebox_override("panel", _make_round_style(d, Color(0.03, 0.04, 0.06, 0.86), Color(0.45, 0.45, 0.52, 0.8), 1))
	overlay.visible = false
	btn.add_child(overlay)

	var lbl := Label.new()
	lbl.text = "🔒\n" + req_realm_txt
	lbl.position = Vector2.ZERO
	lbl.size = Vector2(d, d)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.65, 0.55))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	overlay.add_child(lbl)
	return overlay

func _refresh_vfx_quality_button() -> void:
	if not btn_vfx_quality:
		return
	match SkillVFX3D.vfx_quality_level:
		0:
			btn_vfx_quality.text = "⚡ VFX: Nhẹ"
			btn_vfx_quality.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
			btn_vfx_quality.add_theme_stylebox_override("normal", _make_bar_style(Color(0.08, 0.22, 0.14, 0.94), Color(0.40, 0.95, 0.55), 6, 1))
		1:
			btn_vfx_quality.text = "✨ VFX: Vừa"
			btn_vfx_quality.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
			btn_vfx_quality.add_theme_stylebox_override("normal", _make_bar_style(Color(0.22, 0.16, 0.06, 0.94), Color(0.95, 0.78, 0.28), 6, 1))
		_:
			btn_vfx_quality.text = "✨ VFX: Cao"
			btn_vfx_quality.add_theme_color_override("font_color", Color(0.48, 0.94, 1.0))
			btn_vfx_quality.add_theme_stylebox_override("normal", _make_bar_style(Color(0.06, 0.18, 0.26, 0.94), Color(0.35, 0.85, 1.0), 6, 1))

func _refresh_class_ui() -> void:
	if not is_instance_valid(player):
		return
	var p_class := str(player.get("character_class"))
	if p_class == current_cached_class:
		return
	current_cached_class = p_class

	var base_class := "Kiếm Tu"
	if player.has_method("get_base_class"):
		base_class = player.call("get_base_class")

	var info: Dictionary = CLASS_SKILLS_INFO.get(base_class, CLASS_SKILLS_INFO["Kiếm Tu"])
	var col: Color = info["color"]

	if class_title_label:
		class_title_label.text = "Môn Phái: %s" % p_class
		class_title_label.add_theme_color_override("font_color", col)

	_apply_skill_btn_info(btn_skill1, info["s1"], col, 60, 2, 1)
	_apply_skill_btn_info(btn_skill2, info["s2"], col, 60, 2, 2)
	_apply_skill_btn_info(btn_skill3, info["s3"], col, 60, 2, 3)
	_apply_skill_btn_info(btn_skill4, info["s4"], Color(1.0, 0.35, 0.15), 70, 3, 4)

func _apply_skill_btn_info(btn: Button, s_data: Dictionary, col: Color, d: int, w: int, slot: int = 1) -> void:
	if not btn:
		return
	var path: String = s_data["icon"]
	if ResourceLoader.exists(path):
		btn.icon = load(path)
	var skill_title: String = s_data["name"]
	if is_instance_valid(player) and player.has_method("get_current_skill_name"):
		skill_title = str(player.call("get_current_skill_name", slot))
	btn.tooltip_text = skill_title
	btn.add_theme_stylebox_override("normal", _make_round_style(d, Color(0.08, 0.12, 0.18, 0.92), col, w))

func _add_evo_rank_badge(btn: Button, d: int) -> Label:
	var lbl := Label.new()
	lbl.name = "EvoRankBadge"
	lbl.text = "I"
	lbl.position = Vector2(float(d) - 24.0, -2.0)
	lbl.size = Vector2(24.0, 16.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color(0.75, 0.96, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.15, 0.90)
	st.border_color = Color(0.55, 0.88, 1.0, 0.92)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	lbl.add_theme_stylebox_override("normal", st)
	btn.add_child(lbl)
	return lbl

func _sync_evolved_skill_tooltips() -> void:
	if not is_instance_valid(player) or not player.has_method("get_current_skill_name"):
		return
	var btns: Array[Button] = [btn_skill1, btn_skill2, btn_skill3, btn_skill4]
	var badges: Array[Label] = [evo_badge_s1, evo_badge_s2, evo_badge_s3, evo_badge_s4]
	var roman := ["I", "II", "III"]
	var tier_desc := [
		"Bậc I (Cơ Bản)",
		"Bậc II (+35% ST · Đa Đòn / Tăng Hiệu Ứng)",
		"Bậc III (+70% ST · Tiên Quang Tối Thượng)"
	]
	var tier_cols := [
		Color(0.74, 0.95, 1.0),
		Color(1.0, 0.88, 0.34),
		Color(1.0, 0.45, 0.28)
	]
	for i in range(4):
		var slot: int = i + 1
		var unlocked: bool = bool(player.call("is_skill_unlocked", slot)) if player.has_method("is_skill_unlocked") else true
		var evo_lvl: int = clampi(int(player.call("get_skill_evolution_level", slot)), 0, 2) if (unlocked and player.has_method("get_skill_evolution_level")) else 0
		var s_name: String = str(player.call("get_current_skill_name", slot))
		if btns[i]:
			btns[i].tooltip_text = ("%s\n✦ %s" % [s_name, tier_desc[evo_lvl]]) if unlocked else s_name
		var b: Label = badges[i]
		if b:
			b.visible = unlocked
			if unlocked and _cached_evo_levels[i] != evo_lvl:
				_cached_evo_levels[i] = evo_lvl
				b.text = roman[evo_lvl]
				var col: Color = tier_cols[evo_lvl]
				b.add_theme_color_override("font_color", col)
				var st := StyleBoxFlat.new()
				st.bg_color = Color(0.18, 0.05, 0.05, 0.94) if evo_lvl == 2 else (Color(0.16, 0.12, 0.04, 0.94) if evo_lvl == 1 else Color(0.05, 0.09, 0.16, 0.90))
				st.border_color = col
				st.set_border_width_all(1 if evo_lvl == 0 else 2)
				st.set_corner_radius_all(6)
				b.add_theme_stylebox_override("normal", st)

func _mfs(pc_sz: int, mob_sz: int) -> int:
	return mob_sz if (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")) else pc_sz

func _is_typing_or_auth_active() -> bool:
	return Global.is_hotkey_blocked()

func _input(event: InputEvent) -> void:
	if Global.is_screen_locked:
		if joy_dragging:
			_reset_joystick()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if not _is_typing_or_auth_active():
			if event.keycode == KEY_M:
				_toggle_mount_panel()
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_Q:
				var qm := get_node_or_null("/root/QuestManager")
				if qm and qm.has_method("toggle_quest_ui"):
					qm.call("toggle_quest_ui")
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_F1:
				_trigger_quick_pill("hp_restore")
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_F2:
				_trigger_quick_pill("mp_restore")
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_F3:
				if is_instance_valid(player) and player.has_method("toggle_auto_battle"):
					player.call("toggle_auto_battle")
					_refresh_auto_battle_button()
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_ESCAPE:
				if mount_panel and mount_panel.visible:
					mount_panel.visible = false
					_sync_hud_popup_layer()
					get_viewport().set_input_as_handled()
					return
				if guide_popup and guide_popup.visible:
					guide_popup.visible = false
					_sync_hud_popup_layer()
					get_viewport().set_input_as_handled()
					return
	# Thả chuột / thả cảm ứng ở bất kỳ đâu trên màn hình đều đóng khung xem chi tiết kỹ năng
	if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed and _hold_popup_shown:
		_end_hold_inspect()
	elif event is InputEventMouseButton and not (event as InputEventMouseButton).pressed and _hold_popup_shown:
		_end_hold_inspect()
	if not Global.is_auth_screen_active():
		_try_consume_joystick_event(event)

func is_point_in_joystick(pos: Vector2) -> bool:
	return joy_dragging or pos.distance_to(joy_center) <= joy_radius * 1.5

func _handle_joystick_consumed() -> void:
	var vp := get_viewport()
	if vp:
		vp.set_input_as_handled()

# Xử lý kéo Virtual Joystick bằng chuột hoặc cảm ứng (chặn lọt xuống player_3d gây đánh nhầm)
func _try_consume_joystick_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and st.position.distance_to(joy_center) <= joy_radius * 1.45:
			joy_dragging = true
			joy_touch_idx = st.index
			_update_joystick(st.position)
			_handle_joystick_consumed()
			return true
		elif not st.pressed and st.index == joy_touch_idx:
			_reset_joystick()
			_handle_joystick_consumed()
			return true
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if joy_dragging and sd.index == joy_touch_idx:
			_update_joystick(sd.position)
			_handle_joystick_consumed()
			return true
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION and joy_touch_idx != -1:
			return false
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.position.distance_to(joy_center) <= joy_radius * 1.45:
				joy_dragging = true
				_update_joystick(mb.position)
				_handle_joystick_consumed()
				return true
			elif not mb.pressed and joy_dragging and joy_touch_idx == -1:
				_reset_joystick()
				_handle_joystick_consumed()
				return true
	elif event is InputEventMouseMotion and joy_dragging:
		if event.device == InputEvent.DEVICE_ID_EMULATION and joy_touch_idx != -1:
			return false
		var mm := event as InputEventMouseMotion
		_update_joystick(mm.position)
		_handle_joystick_consumed()
		return true
	return false

func _update_joystick(touch_pos: Vector2) -> void:
	var diff: Vector2 = touch_pos - joy_center
	var clamped: Vector2 = diff.limit_length(joy_radius)
	if joy_knob:
		var knob_r: float = joy_knob.size.x * 0.5
		joy_knob.position = Vector2(joy_radius - knob_r, joy_radius - knob_r) + clamped
	if is_instance_valid(player):
		player.set("mobile_move_input", clamped / joy_radius)

func _reset_joystick() -> void:
	joy_dragging = false
	joy_touch_idx = -1
	if joy_knob:
		var knob_r: float = joy_knob.size.x * 0.5
		joy_knob.position = Vector2(joy_radius - knob_r, joy_radius - knob_r)
	if is_instance_valid(player):
		player.set("mobile_move_input", Vector2.ZERO)

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		_find_player()
		return

	if _hold_slot >= 0 and not _hold_popup_shown:
		_hold_elapsed += delta
		if _hold_elapsed >= HOLD_INSPECT_THRESHOLD:
			_hold_popup_shown = true
			_show_skill_detail_popup(_hold_slot)

	var p_class := str(player.get("character_class"))
	if p_class != current_cached_class:
		_refresh_class_ui()

	_update_status_bars()
	_update_target_hud()
	var is_fly_now: bool = is_instance_valid(player) and (player.get("is_flying") == true)
	if is_instance_valid(btn_fly_up) and btn_fly_up.visible != is_fly_now:
		btn_fly_up.visible = is_fly_now
	if is_instance_valid(btn_fly_down) and btn_fly_down.visible != is_fly_now:
		btn_fly_down.visible = is_fly_now
	if is_instance_valid(btn_dodge) and btn_dodge.visible != (not is_fly_now):
		btn_dodge.visible = not is_fly_now

	_update_cd_display(cd_overlay_s1, cd_label_s1, float(player.get("cd_skill1_timer")))
	_update_cd_display(cd_overlay_s2, cd_label_s2, float(player.get("cd_skill2_timer")))
	_update_cd_display(cd_overlay_s3, cd_label_s3, float(player.get("cd_skill3_timer")))
	_update_cd_display(cd_overlay_s4, cd_label_s4, float(player.get("cd_skill4_timer")))
	_update_cd_display(cd_overlay_dodge, cd_label_dodge, float(player.get("cd_dodge_timer")))

	# Các thông tin HUD ít đổi (túi đan dược, tiền tệ, nhiệm vụ, tọa độ, khóa chiêu) cập nhật 5-8Hz để giảm 85% tải CPU!
	_slow_hud_accum += delta
	var slow_iv: float = 0.22 if UITheme.is_mobile() else 0.12
	if _slow_hud_accum >= slow_iv:
		_slow_hud_accum = 0.0
		_refresh_pk_button()
		_refresh_auto_battle_button()
		_sync_evolved_skill_tooltips()
		_update_currency_and_identity_labels()
		_update_skill_locks()
		_update_quick_pills_and_tracker_and_minimap()

func _update_target_hud() -> void:
	if not is_instance_valid(target_hud_panel) or not is_instance_valid(player):
		return
	var tgt = player.get("current_target")
	if not is_instance_valid(tgt) or not (tgt is Node3D) or not tgt.is_inside_tree() or not tgt.visible or tgt.get("current_state") == 6:
		target_hud_panel.visible = false
		return
	var t3 := tgt as Node3D
	var cur_hp: int = int(t3.get("current_hp")) if t3.get("current_hp") != null else 1
	var max_h: int = maxi(1, int(t3.get("max_hp")) if t3.get("max_hp") != null else (int(t3.get("MAX_HP")) if t3.get("MAX_HP") != null else cur_hp))
	if cur_hp <= 0:
		target_hud_panel.visible = false
		return

	target_hud_panel.visible = true
	var t_name: String = str(player.call("get_target_display_name", t3)) if player.has_method("get_target_display_name") else str(t3.name)
	var is_p: bool = t3.is_in_group("remote_player") or t3.is_in_group("player")
	var is_king: bool = (t3.get("is_corner_king") == true)
	var is_wb: bool = (t3.get("is_world_boss") == true)
	var is_boss: bool = is_king or is_wb
	var dist_m: float = t3.global_position.distance_to(player.global_position)

	var icon := "⚔ " if is_p else ("👑 " if is_boss else "🎯 ")
	target_name_lbl.text = "%s%s" % [icon, t_name]
	var t_kind: int = 2 if is_p else (1 if is_boss else 0)
	if t_kind != _cached_target_kind:
		_cached_target_kind = t_kind
		var border_col := Color(1.0, 0.30, 0.62, 0.95) if is_p else (Color(1.0, 0.84, 0.22, 0.98) if is_boss else Color(1.0, 0.42, 0.28, 0.92))
		target_hud_panel.add_theme_stylebox_override("panel", UITheme.make_bar_style(Color(0.08, 0.06, 0.12, 0.94), border_col, 8, 2, 10, 8))
		target_name_lbl.add_theme_color_override("font_color", border_col)

	target_hp_bar.max_value = max_h
	target_hp_bar.value = clampi(cur_hp, 0, max_h)
	target_hp_lbl.text = "%d / %d HP" % [cur_hp, max_h]

	if is_p:
		var r_txt := str(t3.get("realm_name")) if t3.get("realm_name") != null else ""
		var c_txt := str(t3.get("player_class")) if t3.get("player_class") != null else ""
		var osm := get_node_or_null("/root/OnlineSystemsManager")
		var is_dueling_this: bool = (osm != null and osm.has_method("is_dueling_node") and bool(osm.call("is_dueling_node", t3)))
		var pvp_txt := "⚔ Đang Tỷ Thí (10% HP dừng)" if is_dueling_this else ("🛡 Hòa Bình" if Global.is_in_safe_zone else "⚔ Có thể PK")
		target_info_lbl.text = "Đạo Hữu [%s · %s] | Khoảng cách: %.1fm | %s" % [c_txt, r_txt, dist_m, pvp_txt]
		if is_instance_valid(target_player_actions_hb):
			target_player_actions_hb.visible = (t3 != player)
		if is_instance_valid(target_btn_duel):
			target_btn_duel.text = "⚔ Đang Đấu" if is_dueling_this else "⚔ Tỷ Thí"
			target_btn_duel.disabled = is_dueling_this
	else:
		if is_instance_valid(target_player_actions_hb):
			target_player_actions_hb.visible = false
		var tier_txt := str(t3.get("realm_tier")) if t3.get("realm_tier") != null else ""
		var role_txt := "Boss Vương Thú (Rơi Thú Cưỡi)" if is_king else ("Boss Thế Giới" if is_wb else "Quái Bí Cảnh")
		target_info_lbl.text = "%s [%s] | Khoảng cách: %.1fm | [Tab] Đổi · [Esc] Bỏ chọn" % [role_txt, tier_txt, dist_m]

func _update_status_bars() -> void:
	var cur_hp: int = int(player.get("current_hp"))
	var max_h: int = maxi(1, int(player.get("MAX_HP")))
	var cur_mp: int = int(player.get("current_mp"))
	var max_m: int = maxi(1, int(player.get("MAX_MP")))
	var cur_exp: int = int(player.get("current_exp"))
	var max_e: int = maxi(1, int(player.get("max_exp")))
	var ready_trib: bool = (player.get("is_ready_for_tribulation") == true)

	if hp_bar and hp_lbl and (cur_hp != _cached_hp_val or max_h != _cached_hp_max):
		_cached_hp_val = cur_hp
		_cached_hp_max = max_h
		hp_bar.max_value = max_h
		hp_bar.value = cur_hp
		hp_lbl.text = "HP: %d / %d" % [cur_hp, max_h]

	if mp_bar and mp_lbl and (cur_mp != _cached_mp_val or max_m != _cached_mp_max):
		_cached_mp_val = cur_mp
		_cached_mp_max = max_m
		mp_bar.max_value = max_m
		mp_bar.value = cur_mp
		mp_lbl.text = "MP: %d / %d" % [cur_mp, max_m]

	if exp_bar and exp_lbl and (cur_exp != _cached_exp_val or max_e != _cached_exp_max or ready_trib != _cached_ready_trib):
		_cached_exp_val = cur_exp
		_cached_exp_max = max_e
		_cached_ready_trib = ready_trib
		exp_bar.max_value = max_e
		exp_bar.value = cur_exp
		var pct_val: float = 100.0 if ready_trib else clampf(float(cur_exp) * 100.0 / float(max_e), 0.0, 100.0)
		exp_lbl.text = "100%" if (ready_trib or pct_val >= 99.95) else ("%.1f%%" % pct_val)

func _update_currency_and_identity_labels() -> void:
	if realm_banner_lbl:
		var dao_hieu: String = Global.player_name if not Global.player_name.strip_edges().is_empty() else "Đạo Hữu"
		if realm_banner_lbl.text != dao_hieu:
			realm_banner_lbl.text = dao_hieu
	if is_instance_valid(portrait_realm_sub_lbl):
		var cls_str: String = str(player.get("selected_class")) if is_instance_valid(player) else Global.selected_class
		var realm_str: String = Global.get_realm_display_name()
		var sub_txt := "%s · %s" % [cls_str, realm_str]
		if sub_txt != _cached_realm_sub_str:
			_cached_realm_sub_str = sub_txt
			portrait_realm_sub_lbl.text = sub_txt
			if is_instance_valid(portrait_avatar_lbl):
				var glyph_map := {"Kiếm Tu": "⚔", "Pháp Tu": "⚡", "Thể Tu": "🛡", "Luyện Đan": "🧪", "Luyện Khí": "🔨", "Trận Pháp": "🌀"}
				portrait_avatar_lbl.text = str(glyph_map.get(cls_str, "⚔"))
	if is_instance_valid(currency_lbl):
		var bd: Dictionary = Global.get_linh_thach_breakdown()
		var unbound_lt: int = int(bd.get("unbound", 0))
		var bound_lt: int = int(bd.get("bound", 0))
		var tn_cnt: int = int(Global.tien_ngoc) if "tien_ngoc" in Global else 0
		var cur_txt := "💎 %d LT  |  🔒 %d Khóa  |  ✦ %d Ngọc" % [unbound_lt, bound_lt, tn_cnt]
		if cur_txt != _cached_currency_str:
			_cached_currency_str = cur_txt
			currency_lbl.text = cur_txt
			if is_instance_valid(currency_plaque):
				currency_plaque.tooltip_text = "Linh Thạch Không Khóa: %d\nLinh Thạch Khóa: %d\nTiên Ngọc: %d" % [unbound_lt, bound_lt, tn_cnt]

func _update_skill_locks() -> void:
	var s2_unlocked: bool = player.call("is_skill_unlocked", 2) if player.has_method("is_skill_unlocked") else true
	var s3_unlocked: bool = player.call("is_skill_unlocked", 3) if player.has_method("is_skill_unlocked") else true
	var s4_unlocked: bool = player.call("is_skill_unlocked", 4) if player.has_method("is_skill_unlocked") else true

	if lock_overlay_s2:
		lock_overlay_s2.visible = not s2_unlocked
	if lock_overlay_s3:
		lock_overlay_s3.visible = not s3_unlocked
	if lock_overlay_s4:
		lock_overlay_s4.visible = not s4_unlocked

func _update_cd_display(overlay: Panel, label: Label, cd: float) -> void:
	if not overlay or not label:
		return
	if cd > 0.05:
		overlay.visible = true
		label.text = "%.1fs" % cd
	else:
		overlay.visible = false

func _get_character_ui() -> Node:
	var sc := get_tree().current_scene
	if not sc:
		return null
	var sid: int = sc.get_instance_id()
	if sid == _cached_char_ui_scene_id and is_instance_valid(_cached_char_ui):
		return _cached_char_ui
	_cached_char_ui_scene_id = sid
	_cached_char_ui = sc.get_node_or_null("CharacterUI")
	if not is_instance_valid(_cached_char_ui):
		_cached_char_ui = sc.find_child("CharacterUI", true, false)
	return _cached_char_ui

func _trigger_quick_pill(stat_key: String) -> void:
	var ui := _get_character_ui()
	if ui and ui.has_method("quick_consume_pill"):
		ui.call("quick_consume_pill", stat_key)

func _update_quick_pills_and_tracker_and_minimap() -> void:
	var ui := _get_character_ui()
	if ui and ui.has_method("count_pills_by_stat"):
		var hp_cnt: int = int(ui.call("count_pills_by_stat", "hp_restore"))
		var mp_cnt: int = int(ui.call("count_pills_by_stat", "mp_restore"))
		if hp_cnt != _cached_hp_pill_cnt:
			_cached_hp_pill_cnt = hp_cnt
			if is_instance_valid(lbl_quick_hp_cnt):
				lbl_quick_hp_cnt.text = "❤ %d" % hp_cnt
		if mp_cnt != _cached_mp_pill_cnt:
			_cached_mp_pill_cnt = mp_cnt
			if is_instance_valid(lbl_quick_mp_cnt):
				lbl_quick_mp_cnt.text = "💧 %d" % mp_cnt

	# Cập nhật Quest Tracker nhanh (chỉ tính lại layout khi tiến độ/nhiệm vụ thay đổi!)
	var qm := get_node_or_null("/root/QuestManager")
	if qm and is_instance_valid(quest_tracker_panel):
		var prog_dict: Dictionary = qm.get("quest_progress") if qm.get("quest_progress") is Dictionary else {}
		var active_q: Dictionary = {}
		for q in QuestManagerNode.STORY_QUESTS:
			var st: Dictionary = prog_dict.get(q["id"], {"current": 0, "claimed": false})
			if not bool(st.get("claimed", false)):
				active_q = q
				break
		if active_q.is_empty():
			if _cached_quest_sig != "__empty__":
				_cached_quest_sig = "__empty__"
				quest_tracker_panel.visible = false
				_tracked_quest_id = ""
				_tracked_quest_dict = {}
		else:
			var qid: String = str(active_q["id"])
			var st_a: Dictionary = prog_dict.get(qid, {"current": 0, "claimed": false})
			var cur_v: int = int(st_a.get("current", 0))
			var tgt_v: int = int(active_q.get("target", 1))
			var q_sig := "%s|%d|%d|%d" % [qid, cur_v, tgt_v, int(_quest_collapsed)]
			if q_sig != _cached_quest_sig:
				_cached_quest_sig = q_sig
				quest_tracker_panel.visible = true
				_tracked_quest_id = qid
				_tracked_quest_dict = active_q
				quest_tracker_title_lbl.text = "📜 %s" % str(active_q.get("name", "Nhiệm Vụ Chính"))
				if cur_v >= tgt_v:
					quest_tracker_prog_lbl.text = "✦ Hoàn thành (%d/%d)!" % [cur_v, tgt_v]
					quest_tracker_prog_lbl.add_theme_color_override("font_color", Color(0.35, 1.0, 0.52))
					quest_tracker_claim_btn.visible = true
				else:
					quest_tracker_prog_lbl.text = "Tiến độ: %d / %d" % [cur_v, tgt_v]
					quest_tracker_prog_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
					quest_tracker_claim_btn.visible = false
				_fit_quest_tracker_height()

	# Cập nhật Minimap Radar 2D & tọa độ (diff-check chuỗi)
	if is_instance_valid(minimap_radar):
		minimap_radar.player_ref = player
	if is_instance_valid(minimap_coord_lbl) and is_instance_valid(player):
		var sc := get_tree().current_scene
		var map_lbl := "Tiên Thành"
		if sc and not sc.scene_file_path.is_empty():
			var sid := BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
			match sid:
				"great_island":
					map_lbl = BiCanhConfig.get_great_island_region_name(player.global_position)
				"plains": map_lbl = "Đồng Bằng"
				"forest": map_lbl = "Rừng Rậm"
				"swamp": map_lbl = "Đầm Lầy"
				"desert": map_lbl = "Sa Mạc"
				"boss": map_lbl = "Đảo Boss"
				_: map_lbl = "Tiên Thành"
		var realm_short: String = "An Toàn" if Global.is_in_safe_zone else (
			"Hạ" if Global.current_bi_canh_realm == "Hạ Giới" else ("Thượng" if Global.current_bi_canh_realm == "Thượng Giới" else "Tiên")
		)
		var coord_txt := "%s·%s (%d,%d)" % [map_lbl, realm_short, int(round(player.global_position.x)), int(round(player.global_position.z))]
		if coord_txt != _cached_coord_str:
			_cached_coord_str = coord_txt
			minimap_coord_lbl.text = coord_txt
	if is_instance_valid(day_night_lbl):
		var wa := get_node_or_null("/root/WorldAtmosphere")
		if wa and wa.has_method("get_compact_hud_text"):
			var dn_txt: String = str(wa.call("get_compact_hud_text"))
			if dn_txt != _cached_day_night_str:
				_cached_day_night_str = dn_txt
				day_night_lbl.text = dn_txt

func toggle_newbie_guide() -> void:
	if is_instance_valid(guide_popup):
		guide_popup.visible = not guide_popup.visible
		if guide_popup.visible:
			guide_popup.move_to_front()
		_sync_hud_popup_layer()

func _build_mobile_flight_and_guide_ui(root: Control) -> void:
	var fly_sz: int = 70

	btn_fly_up = Button.new()
	btn_fly_up.name = "BtnFlyUp"
	btn_fly_up.text = "▲\nLên"
	btn_fly_up.tooltip_text = "Bay Lên Cao [Space]"
	btn_fly_up.size = Vector2(fly_sz, fly_sz)
	btn_fly_up.custom_minimum_size = Vector2(fly_sz, fly_sz)
	btn_fly_up.focus_mode = Control.FOCUS_NONE
	btn_fly_up.visible = false
	btn_fly_up.add_theme_font_size_override("font_size", 14)
	btn_fly_up.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
	btn_fly_up.add_theme_stylebox_override("normal", _make_round_style(fly_sz, Color(0.06, 0.16, 0.28, 0.94), Color(0.42, 0.88, 1.0, 0.95), 2))
	btn_fly_up.add_theme_stylebox_override("pressed", _make_round_style(fly_sz, Color(0.12, 0.34, 0.52, 1.0), Color(0.75, 1.0, 1.0, 1.0), 3))
	btn_fly_up.button_down.connect(func():
		if is_instance_valid(player): player.set("mobile_fly_vertical", 1.0)
	)
	btn_fly_up.button_up.connect(func():
		if is_instance_valid(player): player.set("mobile_fly_vertical", 0.0)
	)
	root.add_child(btn_fly_up)

	btn_fly_down = Button.new()
	btn_fly_down.name = "BtnFlyDown"
	btn_fly_down.text = "▼\nXuống"
	btn_fly_down.tooltip_text = "Hạ Độ Cao Khi Bay [Shift / Ctrl]"
	btn_fly_down.size = Vector2(fly_sz, fly_sz)
	btn_fly_down.custom_minimum_size = Vector2(fly_sz, fly_sz)
	btn_fly_down.focus_mode = Control.FOCUS_NONE
	btn_fly_down.visible = false
	btn_fly_down.add_theme_font_size_override("font_size", 13)
	btn_fly_down.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	btn_fly_down.add_theme_stylebox_override("normal", _make_round_style(fly_sz, Color(0.16, 0.12, 0.24, 0.94), Color(0.95, 0.78, 0.35, 0.95), 2))
	btn_fly_down.add_theme_stylebox_override("pressed", _make_round_style(fly_sz, Color(0.32, 0.22, 0.40, 1.0), Color(1.0, 0.92, 0.55, 1.0), 3))
	btn_fly_down.button_down.connect(func():
		if is_instance_valid(player): player.set("mobile_fly_vertical", -1.0)
	)
	btn_fly_down.button_up.connect(func():
		if is_instance_valid(player): player.set("mobile_fly_vertical", 0.0)
	)
	root.add_child(btn_fly_down)

	# Nút Hướng Dẫn [?] đã được gộp gọn vào Ngăn Kéo Tính Năng góc trên-phải (giữ hàm toggle_newbie_guide())
	btn_guide_help = null

	guide_popup = PanelContainer.new()
	guide_popup.name = "NewbieGuidePopup"
	guide_popup.z_index = 95
	guide_popup.visible = false
	UITheme.attach_responsive_window(guide_popup, Vector2(740, 500), 0.92, 0.88)
	guide_popup.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_INK_DARK, 3, 10, 14))
	UITheme.decorate_xianxia_panel(guide_popup, UITheme.GOLD_BRIGHT, 12.0, true)
	root.add_child(guide_popup)
	UITheme.ensure_modal_backdrop(root, guide_popup)
	guide_popup.visibility_changed.connect(_sync_hud_popup_layer)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	guide_popup.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	var title_lbl := Label.new()
	title_lbl.text = "✦ CẨM NANG TÂN THỦ — TU TIÊN TAM GIỚI 3D ✦"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", UITheme.fs(16, 17))
	title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	hdr.add_child(title_lbl)

	var btn_guide_close := Button.new()
	UITheme.apply_close_button(btn_guide_close)
	btn_guide_close.pressed.connect(func(): guide_popup.visible = false)
	hdr.add_child(btn_guide_close)

	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 6)
	vb.add_child(tab_hb)

	var sc_guide := ScrollContainer.new()
	sc_guide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_guide.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc_guide)

	var body_lbl := RichTextLabel.new()
	body_lbl.bbcode_enabled = true
	body_lbl.fit_content = true
	body_lbl.scroll_active = false
	body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_lbl.add_theme_font_size_override("normal_font_size", UITheme.fs(13, 14))
	body_lbl.add_theme_color_override("default_color", Color(0.92, 0.96, 1.0))
	sc_guide.add_child(body_lbl)

	var guide_sections: Dictionary = {
		"roadmap": (
			"[color=#ffd54f][b]🎯 VÀO GAME NÊN LÀM GÌ NGAY? (4 BƯỚC CƠ BẢN)[/b][/color]\n\n" +
			"[color=#66ffcc][b]Bước 1 — Nhận Quà & Theo Dõi Nhiệm Vụ Chính:[/b][/color]\n" +
			"• Mở Ngăn Kéo góc trên-phải → bấm [b]🎁 Quà [K][/b] để Điểm Danh 7 Ngày & nhận Quà Online.\n" +
			"• Nhìn khung [b]📜 Nhiệm Vụ Chính[/b] ở góc trên-trái: bấm thẳng nút [b]🧭 Đi[/b] để nhân vật [b]tự chạy tới mục tiêu[/b] (hoặc bấm [b]📜 NV [Q][/b] xem toàn bộ nhiệm vụ).\n\n" +
			"[color=#66ffcc][b]Bước 2 — Sang Bí Cảnh Đánh Quái & Lên Cấp:[/b][/color]\n" +
			"• Lại gần [b]Đại Truyền Tống Trận[/b] ở Tiên Thành nhấn [b][E][/b] để chọn Bí Cảnh ([i]Đồng Bằng → Rừng Rậm → Đầm Lầy → Sa Mạc → Đảo Boss[/i]).\n" +
			"• Bật nút [b]⚡ Auto [F3][/b] bên trái nút Đánh để tự tìm quái, tự xuất chiêu & tự uống đan hồi máu/mana, hoặc bấm [b]🎯 M.Tiêu [Tab][/b] + nút Đánh [b][J][/b] & Chiêu [b]1..4[/b].\n\n" +
			"[color=#66ffcc][b]Bước 3 — Khai Thác Nguyên Liệu & Nâng Cấp Trang Bị:[/b][/color]\n" +
			"• Đứng cạnh mỏ [i]Thảo Dược / Khoáng Thạch / Linh Thạch[/i] nhấn [b][E][/b] để thu thập nguyên liệu chế tạo.\n" +
			"• Mở [b]🎒 Túi [C][/b] → chạm vào trang bị/đan dược để [b]Mặc / Dùng[/b], bấm [b]📖 Luyện Công Pháp[/b] đột phá tầng, hoặc sang tab [b]Ngoại Trang[/b] đổi áo & nhuộm màu.\n\n" +
			"[color=#66ffcc][b]Bước 4 — Tu Luyện Tọa Thiền, Độ Kiếp & Ngự Kiếm Bay:[/b][/color]\n" +
			"• Bấm [b]🧘 Tu Luyện [Z][/b] để ngồi thiền tăng Tu Vi (đứng tại Quảng Trường Tiên Thành được [b]x2 tốc độ[/b]).\n" +
			"• Khi đạt [b]Tầng 9 đầy 100% Tu Vi[/b], tới [b]Lôi Kiếp Đài[/b] nhấn [b][E][/b] để vượt Thiên Kiếp lên Đại Cảnh Giới! Đạt [b]Trúc Cơ Kỳ[/b] sẽ mở khóa [b]Ngự Kiếm Bay [V][/b] và quyền gia nhập [b]Tông Môn[/b]."
		),
		"controls": (
			"[color=#ffd54f][b]🎮 HƯỚNG DẪN TOÀN BỘ NÚT BẤM & PHÍM TẮT (MOBILE / PC)[/b][/color]\n\n" +
			"[color=#66ffcc][b]1. Di Chuyển & Giao Tiếp (Góc Trái):[/b][/color]\n" +
			"• [b]Joystick Trái[/b] (PC: [b]W A S D[/b] / Mũi tên): Di chuyển nhân vật; vuốt vùng trống màn hình để xoay góc nhìn.\n" +
			"• [b]✦ Truyền Âm[/b] (PC: [b]Enter[/b]): Mở khung Chat đa kênh ([i]Thế Giới / Tổ Đội / Khu Vực / Thế Lực / Mật[/i]).\n\n" +
			"[color=#66ffcc][b]2. Cụm Chiến Đấu & Sinh Tồn (Góc Dưới-Phải quanh nút Đánh):[/b][/color]\n" +
			"• [b]Đánh Thường [J][/b] & [b]4 Chiêu Thức [1]..[4][/b]: Tung đòn tấn công ([i]giữ lâu nút chiêu trên Mobile hoặc chuột phải để xem thông số sát thương & hồi chiêu[/i]).\n" +
			"• [b]⚡ Auto [F3][/b] (bên trái Đánh): Bật/tắt tự đánh quái & tự uống đan.\n" +
			"• [b]🎯 M.Tiêu [Tab][/b] (cạnh nút Đánh): Chọn nhanh quái/người chơi gần nhất; hiện khung Mục Tiêu trên đỉnh màn hình (kèm nút Kết Bạn / Mời Tổ Đội khi chọn người chơi).\n" +
			"• [b]🛡/⚔ PK [F9][/b] (trên-phải Đánh): Đổi Hòa Bình / Đồ Sát ở Bí Cảnh ([i]Tiên Thành luôn khóa Hòa Bình[/i]).\n" +
			"• [b]🐉 Cưỡi [G][/b] (trên nút PK): Triệu hồi / xuống Thú Cưỡi nhanh.\n" +
			"• [b]❤ Đan HP [F1][/b] & [b]💧 Đan MP [F2][/b] (góc dưới-phải Đánh): Uống nhanh đan hồi máu/linh lực.\n" +
			"• [b]Nhảy [Space][/b] (nhấn 2 lần để nhảy đúp) & [b]🧘 Tu Luyện [Z][/b] (trái nút Nhảy): Ngồi thiền tăng Tu Vi.\n" +
			"• [b]Tương tác [E][/b]: Nói chuyện NPC, hái thảo dược/đào khoáng, mở Cổng Truyền Tống & Lôi Kiếp Đài.\n" +
			"• [b]Bay [V][/b]: Bật Ngự Kiếm / Đằng Vân (từ Trúc Cơ), hiện 2 nút [b]▲ Lên / ▼ Xuống[/b] (PC: [b]Space[/b] bay lên / [b]Shift[/b] hạ độ cao; khi ở dưới đất: [b]Shift[/b] dùng để [b]Lướt Né Khinh Công[/b]).\n\n" +
			"[color=#66ffcc][b]3. Cụm Trên Màn Hình:[/b][/color]\n" +
			"• [b]Trên-Trái:[/b] Khung Chân Dung (HP/MP 2D), [b]✦ Tổ Đội [F5][/b], [b]⛩ Tông Môn[/b], Bảng Nhiệm Vụ (bấm [b]▾[/b] để thu gọn).\n" +
			"• [b]Trên-Phải:[/b] Thanh Tiền Tệ ([i]Linh Thạch Tự Do | Linh Thạch Khóa | Tiên Ngọc[/i]), [b]La Bàn Minimap[/b] (chạm để mở [b]Bản Đồ Lớn [N][/b]), và [b]Ngăn Kéo Tính Năng[/b] ([b]☰ Tính Năng / ✕ Thu Gọn[/b])."
		),
		"features": (
			"[color=#ffd54f][b]🏯 CẨM NANG TOÀN BỘ TÍNH NĂNG TRONG GAME[/b][/color]\n\n" +
			"[color=#66ffcc][b]1. Ngăn Kéo Tính Năng (14 nút góc trên-phải):[/b][/color]\n" +
			"• [b]🎒 Túi [C]:[/b] Xem chỉ số, tháo/mặc 7 ô trang bị, dùng/vứt đồ, [b]Luyện Công Pháp[/b] (+12%/tầng) & [b]Ngoại Trang / Nhuộm Màu[/b].\n" +
			"• [b]📜 NV [Q]:[/b] Xem nhiệm vụ Cốt Truyện & Nhiệm Vụ Tông Môn.\n" +
			"• [b]🐉 Thú [M]:[/b] Xem & chọn Thú Cưỡi / Linh Thú Đồng Hành (săn Boss Vương Thú tại các Bí Cảnh để mở khóa).\n" +
			"• [b]👥 Bạn [O] / 🏯 Bang [B] / ✉ Thư [I] / 🏆 BXH [L] / 🎁 Quà [K] / 👑 Danh [U]:[/b] Kết giao Đạo Hữu, Thế Lực, nhận thư thưởng, đua BXH, nhận Điểm Danh/Giftcode, đeo Danh Hiệu phát sáng trên đầu.\n" +
			"• [b]🧪 Đan [R] / 🔨 Khí [T] / 🌀 Trận [Y]:[/b] Bách Nghệ — Luyện Đan Dược, Rèn/Cường Hóa (+15)/Sửa Chữa/Phân Giải trang bị, Khắc Trận Bàn ([i]bậc Tiên Phẩm+ cần thêm Nguyên Liệu Boss[/i]).\n" +
			"• [b]⚙ Cài Đặt [ESC]:[/b] Chỉnh âm lượng, đổ bóng, ẩn/hiện tên 3D, [b]Giới Hạn Hiển Thị Người Chơi (5 / 10 / Toàn Bộ)[/b] & [b]Đổi Đạo Hiệu / Chọn Nhân Vật[/b].\n\n" +
			"[color=#66ffcc][b]2. NPC & Hoạt Động Lớn Tại Tiên Thành & Bí Cảnh:[/b][/color]\n" +
			"• [b]Thiên Cơ Phường Thị (NPC):[/b] Mua Công Pháp/Đan Dược theo cảnh giới, [b]Bán đồ thừa lấy Linh Thạch[/b], Đổi Tiên Ngọc, nhận Bảng Treo Thưởng.\n" +
			"• [b]Đấu Giá Hành (NPC):[/b] Giao dịch vật phẩm & đấu giá giữa người chơi bằng [b]Linh Thạch Không Khóa[/b].\n" +
			"• [b]Lôi Đài Luận Kiếm (NPC):[/b] Leo [b]Tháp 42 Tầng (PvE)[/b] & đấu [b]Top 100 PvP[/b] nhận lộc Linh Thạch mỗi ngày.\n" +
			"• [b]Tông Môn (NPC & ⛩):[/b] Gia nhập 1 trong 6 Tông Môn học nội tại & [b]Tuyệt Kỹ Tông Môn[/b].\n" +
			"• [b]Đại Truyền Tống Trận [E]:[/b] Chuyển kênh [b]Hạ / Thượng / Tiên Giới[/b] và dịch chuyển nhanh giữa 12 Bí Cảnh & Đảo Boss Thế Giới."
		)
	}

	var guide_tabs: Dictionary = {}
	var select_guide_tab := func(tab_key: String):
		body_lbl.text = str(guide_sections.get(tab_key, ""))
		sc_guide.scroll_vertical = 0
		for k in guide_tabs.keys():
			var tb := guide_tabs[k] as Button
			if is_instance_valid(tb):
				UITheme.apply_gold_button(tb, k == tab_key)

	var tab_defs := [
		["roadmap", "🧭 Lộ Trình Tân Thủ"],
		["controls", "🎮 Nút & Phím Tắt"],
		["features", "🏯 Toàn Bộ Tính Năng"]
	]
	var btn_ask_kl := Button.new()
	btn_ask_kl.text = "✨ Hỏi Khí Linh"
	btn_ask_kl.custom_minimum_size = Vector2(126, 36 if UITheme.is_mobile() else 32)
	btn_ask_kl.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_ask_kl, true)
	btn_ask_kl.pressed.connect(func():
		guide_popup.visible = false
		_sync_hud_popup_layer()
		if is_instance_valid(khi_linh_guide_ui):
			khi_linh_guide_ui.open_guide_menu()
	)
	tab_hb.add_child(btn_ask_kl)
	var th: float = 40.0 if UITheme.is_mobile() else 34.0
	for td in tab_defs:
		var tb := Button.new()
		tb.text = td[1]
		tb.custom_minimum_size = Vector2(0, th)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		var cap_k: String = td[0]
		tb.pressed.connect(func(): select_guide_tab.call(cap_k))
		tab_hb.add_child(tb)
		guide_tabs[cap_k] = tb

	select_guide_tab.call("roadmap")

	var btn_ok := Button.new()
	btn_ok.text = "✦ Đã Hiểu — Bắt Đầu Tu Tiên ✦"
	btn_ok.custom_minimum_size = Vector2(260, 42 if UITheme.is_mobile() else 38)
	btn_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_ok.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_ok, true, Color(1.0, 0.88, 0.35))
	btn_ok.pressed.connect(func():
		guide_popup.visible = false
		var f := FileAccess.open("user://tutorial_seen.flag", FileAccess.WRITE)
		if f:
			f.store_string("1")
			f.close()
	)
	vb.add_child(btn_ok)

	if not FileAccess.file_exists("user://tutorial_seen.flag") and not OS.has_feature("dedicated_server"):
		get_tree().create_timer(2.0).timeout.connect(func():
			if is_instance_valid(guide_popup) and not _is_typing_or_auth_active():
				guide_popup.visible = true
				guide_popup.move_to_front()
		)

func _refresh_phap_tuong_toggle_btn() -> void:
	if not is_instance_valid(btn_phap_tuong_toggle):
		return
	var is_on: bool = VFXTuningConfig.get_bool("enable_phap_tuong")
	if is_on:
		btn_phap_tuong_toggle.text = "✦ PT:Bật"
		btn_phap_tuong_toggle.tooltip_text = "Đang HIỆN Pháp Tướng — Nhấn để ẩn (chỉ khai mở từ cảnh giới Hóa Thần trở lên)"
		btn_phap_tuong_toggle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48))
		UITheme.apply_gold_button(btn_phap_tuong_toggle, true, UITheme.GOLD_BRIGHT)
	else:
		btn_phap_tuong_toggle.text = "✧ PT:Tắt"
		btn_phap_tuong_toggle.tooltip_text = "Đang ẨN Pháp Tướng — Nhấn để bật hiện lại (yêu cầu Hóa Thần Kỳ)"
		btn_phap_tuong_toggle.add_theme_color_override("font_color", Color(0.68, 0.75, 0.84))
		UITheme.apply_gold_button(btn_phap_tuong_toggle, false, Color(0.42, 0.50, 0.62))

func _on_toggle_phap_tuong_pressed() -> void:
	if not is_instance_valid(player):
		_find_player()
	var next_on: bool = not VFXTuningConfig.get_bool("enable_phap_tuong")
	VFXTuningConfig.set_val("enable_phap_tuong", next_on)
	VFXTuningConfig.save_to_user()
	_refresh_phap_tuong_toggle_btn()
	GameSFX.play("click", -4.0)
	if is_instance_valid(player):
		if player.has_method("apply_vfx_tuning_live"):
			player.call("apply_vfx_tuning_live")
		elif player.get("realm_aura_3d") != null and is_instance_valid(player.get("realm_aura_3d")):
			player.get("realm_aura_3d").call("apply_tuning_live")
		if player.has_method("show_floating_text"):
			var msg: String = ("✦ Đã HIỆN Pháp Tướng Hóa Thần" if Global.realm_index >= 4 else "✦ Đã BẬT Pháp Tướng (khai mở khi đạt Hóa Thần Kỳ)") if next_on else "✧ Đã ẨN Pháp Tướng"
			player.call("show_floating_text", player.global_position, msg, Color(1.0, 0.90, 0.42) if next_on else Color(0.72, 0.80, 0.90))
	var tree := get_tree()
	if tree:
		for rp in tree.get_nodes_in_group("remote_player"):
			if is_instance_valid(rp):
				var ra = rp.get("_remote_realm_aura")
				if is_instance_valid(ra) and ra.has_method("apply_tuning_live"):
					ra.call("apply_tuning_live")
