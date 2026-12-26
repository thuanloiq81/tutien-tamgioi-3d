extends CanvasLayer
## Cửa Sổ Đăng Nhập & Tạo Nhân Vật Đầu Game Chuẩn Game Online
## Quản lý đăng nhập/đăng ký, chọn Đạo Hiệu, Căn Cốt Giới Tính, và Thức Tỉnh Tiên Thiên Thể Chất.

signal login_completed()

const PHYSIQUES: Dictionary = {
	"Kiếm Tu": {
		"name": "⚔️ Hỗn Nguyên Kiếm Thể",
		"tag": "Vạn Kiếm Triều Tông",
		"desc": "Sinh ra đã ngưng tụ Kiếm Cốt, kiếm ý sắc bén xé rách hư không.\n• Tăng 15% Sát Thương Tấn Công (ATK).\n• Tăng 20% Tốc Độ Ngự Kiếm Phi Hành."
	},
	"Pháp Tu": {
		"name": "⚡ Cửu Tiêu Linh Thể",
		"tag": "Thống Lĩnh Lôi Băng",
		"desc": "Thân hòa cùng thiên địa linh khí, ngưng tụ phong lôi sương hỏa pháp thuật.\n• Tăng 25% Linh Lực Tối Đa (MAX_MP).\n• Tăng 15% Tầm Thi Triển Pháp Thuật."
	},
	"Thể Tu": {
		"name": "🛡️ Bất Diệt Hoang Thể",
		"tag": "Khí Huyết Như Long",
		"desc": "Nhục thân tôi luyện từ thời thượng cổ, mình đồng da sắt, bách chiến bất bại.\n• Tăng 25% Khí Huyết Tối Đa (MAX_HP).\n• Tăng 25% Khả Năng Phòng Ngự (DEF)."
	},
	"Luyện Đan": {
		"name": "🧪 Dược Vương Thánh Thể",
		"tag": "Diệu Thủ Hồi Xuân",
		"desc": "Bẩm sinh đan hỏa thuần dương, hiểu rõ vạn linh dược thảo, bách độc bất xâm.\n• Tăng 30% Hiệu Quả Hồi Phục của Đan Dược.\n• Tăng 20% Tỷ Lệ Đột Biến Nhảy Bậc khi Luyện Đan."
	},
	"Luyện Khí": {
		"name": "🔨 Thần Công Khôi Thể",
		"tag": "Bách Luyện Thành Thần",
		"desc": "Bẩm sinh cảm ứng kim thạch linh khoáng, rèn binh đúc khí bậc nhất thiên hạ.\n• Tăng 25% Thuộc Tính Gia Tăng từ Mọi Trang Bị.\n• Tăng 20% Tỷ Lệ Thăng Phẩm khi Luyện Khí."
	},
	"Trận Pháp": {
		"name": "🌀 Thiên Cơ Đạo Thể",
		"tag": "Di Tinh Hoán Đẩu",
		"desc": "Minh ngộ quy luật âm dương ngũ hành, mượn càn khôn đại trận trấn áp cường địch.\n• Tăng 30% Thuộc Tính Kích Hoạt từ Trận Bàn.\n• Tăng 0.15 Tốc Độ Đánh & 20% Tỷ Lệ Thăng Cấp Luyện Trận."
	}
}

const RANDOM_FIRST_NAMES: Array[String] = [
	"Tiêu", "Diệp", "Lâm", "Sở", "Cố", "Bạch", "Thẩm", "Lạc", "Mộ Dung", "Nam Cung", "Đông Phương", "Âu Dương", "Hạ Hầu", "Lục"
]

const RANDOM_LAST_NAMES_MALE: Array[String] = [
	"Phong", "Vô Trần", "Nhất", "Hằng", "Vân", "Tiêu", "Dạ", "Thương", "Minh", "Hạo Thiên", "Huyền", "Viêm", "Trường Sinh", "Phi Dương"
]

const RANDOM_LAST_NAMES_FEMALE: Array[String] = [
	"Thiển", "Nhi", "Thanh Ca", "Tuyết", "Linh", "Nguyệt", "Tâm Lan", "Dao", "Mộng", "U Lan", "Vân Hy", "Tố Y", "Thu Thủy", "Ánh Nguyệt"
]

@onready var root_control: Control = $RootControl if has_node("RootControl") else self
@onready var backdrop: Control = find_child("Backdrop", true, false)
@onready var login_panel: PanelContainer = find_child("LoginPanel", true, false)
@onready var account_input: LineEdit = find_child("AccountInput", true, false)
@onready var pass_input: LineEdit = find_child("PassInput", true, false)
@onready var status_label: Label = find_child("StatusLabel", true, false)
@onready var btn_login: Button = find_child("BtnLogin", true, false)
@onready var btn_register: Button = find_child("BtnRegister", true, false)
@onready var btn_guest: Button = find_child("BtnGuest", true, false)

@onready var creation_panel: PanelContainer = find_child("CreationPanel", true, false)
@onready var name_input: LineEdit = find_child("NameInput", true, false)
@onready var btn_random_name: Button = find_child("BtnRandomName", true, false)
@onready var btn_gender_male: Button = find_child("BtnGenderMale", true, false)
@onready var btn_gender_female: Button = find_child("BtnGenderFemale", true, false)
@onready var physique_grid: GridContainer = find_child("PhysiqueGrid", true, false)
@onready var physique_desc_lbl: Label = find_child("PhysiqueDescLabel", true, false)
@onready var creation_error_lbl: Label = find_child("CreationErrorLabel", true, false)
@onready var btn_start_journey: Button = find_child("BtnStartJourney", true, false)

const SERVER_CFG_PATH: String = "user://server_config.json"
const DEFAULT_SERVER_ADDR: String = "wss://tutien-tamgioi-server.onrender.com"

# Quy định giới tính bắt buộc theo môn phái
const LOCKED_CLASS_GENDER: Dictionary = {
	"Pháp Tu": "Nữ",
	"Thể Tu": "Nam",
	"Luyện Khí": "Nam"
}

var current_gender: String = "Nam"
var current_selected_class: String = "Kiếm Tu"
var physique_buttons: Dictionary = {}

var server_input: LineEdit = null
var _pending_acc: String = ""
var _pending_pass_hash: String = ""
var _pending_is_register: bool = false
var _auth_in_flight: bool = false
var _auth_attempt_id: int = 0
var _preview_studio: CharacterPreviewStudio = null
var _preview_from_in_game: bool = false
var _cli_server_url: String = ""
var _cli_auto_acc: String = ""
var _cli_auto_pass: String = ""
var _cli_auto_name: String = ""
var _cli_auto_class: String = ""
var _cli_auto_gender: String = ""
var _cli_auto_offset_x: float = 0.0

func _ready() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--server" in all_args or OS.has_feature("dedicated_server"):
		visible = false
		return

	# Nếu đang chạy scene thử nghiệm 3D thì ẩn toàn bộ UI đăng nhập 2D
	var current_scene = get_tree().current_scene
	if current_scene and current_scene.name == "TestWorld3D":
		visible = false
		return

	# Hỗ trợ tham số dòng lệnh tùy chọn để test đa màn hình Online (không ghi đè cấu hình mặc định của người dùng!)
	for arg in all_args:
		if arg.begins_with("--server-url="):
			_cli_server_url = arg.substr(13).strip_edges()
		elif arg.begins_with("--auto-acc="):
			_cli_auto_acc = arg.substr(11).strip_edges()
		elif arg.begins_with("--auto-pass="):
			_cli_auto_pass = arg.substr(12).strip_edges()
		elif arg.begins_with("--auto-name="):
			_cli_auto_name = arg.substr(12).strip_edges()
		elif arg.begins_with("--auto-class="):
			var raw_cls: String = arg.substr(13).strip_edges()
			var cls_alias: Dictionary = {
				"kiem_tu": "Kiếm Tu", "phap_tu": "Pháp Tu", "the_tu": "Thể Tu",
				"luyen_dan": "Luyện Đan", "luyen_khi": "Luyện Khí", "tran_phap": "Trận Pháp"
			}
			_cli_auto_class = str(cls_alias.get(raw_cls.to_lower(), raw_cls))
		elif arg.begins_with("--auto-gender="):
			var raw_g: String = arg.substr(14).strip_edges()
			_cli_auto_gender = "Nữ" if (raw_g == "Nữ" or raw_g.to_lower() in ["nu", "female", "f"]) else "Nam"
		elif arg.begins_with("--auto-offset-x="):
			_cli_auto_offset_x = float(arg.substr(16).strip_edges())

	layer = 90
	_ensure_server_input()
	if not _cli_server_url.is_empty() and is_instance_valid(server_input):
		server_input.text = _cli_server_url
	_apply_xianxia_auth_styling()
	_build_auth_language_bar()
	_setup_network_signals()
	_setup_login_signals()
	_setup_creation_signals()
	_build_physique_buttons()
	_randomize_name()
	_select_gender("Nam")
	_select_physique("Kiếm Tu")
	_relayout_responsive()
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_relayout_responsive):
		vp.size_changed.connect(_relayout_responsive)
	if not _cli_auto_acc.is_empty():
		call_deferred("_run_cli_auto_login")

	# Luôn kiểm tra đăng nhập Online trừ khi vừa đăng nhập thành công trong phiên hiện tại
	var nm := get_node_or_null("/root/NetworkManager")
	var online_now: bool = nm != null and nm.has_method("is_online_connected") and nm.call("is_online_connected") == true
	var has_saved_data: bool = Global.has_meta("has_authenticated") and bool(Global.get_meta("has_authenticated")) and online_now
	if has_saved_data:
		_hide_all()
	else:
		_show_login()

func _setup_login_signals() -> void:
	btn_login.pressed.connect(_on_login_pressed)
	btn_register.pressed.connect(_on_register_pressed)
	btn_guest.pressed.connect(_on_guest_pressed)
	if is_instance_valid(pass_input) and not pass_input.text_submitted.is_connected(_on_pass_submitted):
		pass_input.text_submitted.connect(_on_pass_submitted)

func _on_pass_submitted(_txt: String) -> void:
	_on_login_pressed()

func _setup_creation_signals() -> void:
	btn_random_name.pressed.connect(_randomize_name)
	btn_gender_male.pressed.connect(func(): _select_gender("Nam"))
	btn_gender_female.pressed.connect(func(): _select_gender("Nữ"))
	btn_start_journey.pressed.connect(_on_start_journey_pressed)
	if is_instance_valid(name_input) and not name_input.text_submitted.is_connected(_on_name_submitted):
		name_input.text_submitted.connect(_on_name_submitted)

func _on_name_submitted(_txt: String) -> void:
	_on_start_journey_pressed()

func _apply_xianxia_auth_styling() -> void:
	var is_mob: bool = UITheme.is_mobile()
	var input_h: float = 42.0 if is_mob else 38.0
	var btn_h: float = 46.0 if is_mob else 42.0
	var sub_btn_h: float = 42.0 if is_mob else 38.0

	if is_instance_valid(backdrop):
		backdrop.add_theme_stylebox_override("panel", UITheme.make_bar_style(Color(0.025, 0.042, 0.072, 0.96), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 0, 0))
		var splash_tex := UITheme.load_ui_tex(UITheme.TEX_BG_LOGIN_SPLASH)
		if splash_tex != null and not backdrop.get_node_or_null("LoginKeyArtBackdrop"):
			var art := TextureRect.new()
			art.name = "LoginKeyArtBackdrop"
			art.texture = splash_tex
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.set_anchors_preset(Control.PRESET_FULL_RECT)
			art.modulate = Color(0.84, 0.87, 0.92, 1.0)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			backdrop.add_child(art)
			backdrop.move_child(art, 0)

	# 1. Cửa sổ Đăng Nhập (Khung 9-slice Cổ Phong Lưu Kim UITheme v4)
	if is_instance_valid(login_panel):
		login_panel.clip_contents = true
		login_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(22, 18, Color(1.0, 1.0, 1.0, 0.93)))

	var login_vbox := find_child("LoginVBox", true, false) as VBoxContainer
	if login_vbox:
		login_vbox.add_theme_constant_override("separation", 8 if is_mob else 9)
		if not login_vbox.get_node_or_null("XianxiaHeaderDivider"):
			var div_l := UITheme.make_header_divider()
			login_vbox.add_child(div_l)
			var sub_t := find_child("SubTitle", true, false)
			if sub_t and sub_t.get_parent() == login_vbox:
				login_vbox.move_child(div_l, sub_t.get_index() + 1)

	var game_title := find_child("GameTitle", true, false) as Label
	if game_title:
		game_title.add_theme_font_size_override("font_size", UITheme.fs(23, 25))
		game_title.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	var sub_title := find_child("SubTitle", true, false) as Label
	if sub_title:
		sub_title.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		sub_title.add_theme_color_override("font_color", UITheme.JADE_ACCENT)

	for lbl_name in ["AccountLabel", "PassLabel", "ServerLabel"]:
		var l := find_child(lbl_name, true, false) as Label
		if l:
			l.add_theme_font_size_override("font_size", UITheme.fs(12, 14))
			l.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))

	for le in [server_input, account_input, pass_input]:
		if is_instance_valid(le):
			le.custom_minimum_size = Vector2(0, input_h)
			le.add_theme_font_size_override("font_size", UITheme.fs(13, 15))
			UITheme.apply_input_style(le, UITheme.GOLD_BRIGHT)

	if is_instance_valid(status_label):
		status_label.custom_minimum_size = Vector2(0, 20)
		status_label.add_theme_font_size_override("font_size", UITheme.fs(12, 13))

	if is_instance_valid(btn_login):
		btn_login.custom_minimum_size = Vector2(0, btn_h)
		btn_login.focus_mode = Control.FOCUS_NONE
		btn_login.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
		btn_login.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		UITheme.apply_gold_button(btn_login, true, UITheme.GOLD_BRIGHT)

	if is_instance_valid(btn_register):
		btn_register.custom_minimum_size = Vector2(0, sub_btn_h)
		btn_register.focus_mode = Control.FOCUS_NONE
		btn_register.add_theme_font_size_override("font_size", UITheme.fs(13, 14))
		btn_register.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0))
		UITheme.apply_gold_button(btn_register, false, UITheme.JADE_ACCENT)

	if is_instance_valid(btn_guest):
		btn_guest.flat = false
		btn_guest.custom_minimum_size = Vector2(0, 36.0 if is_mob else 32.0)
		btn_guest.focus_mode = Control.FOCUS_NONE
		btn_guest.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		btn_guest.add_theme_color_override("font_color", UITheme.TEXT_SUBTLE)
		UITheme.apply_gold_button(btn_guest, false, Color(0.45, 0.56, 0.72, 0.85))

	# 2. Cửa sổ Tạo Nhân Vật (Khung 9-slice Cổ Phong Lưu Kim UITheme v4 đồng bộ LoginPanel)
	if is_instance_valid(creation_panel):
		creation_panel.clip_contents = true
		creation_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(22, 18, Color(1.0, 1.0, 1.0, 0.94)))
		if UITheme.load_ui_tex(UITheme.TEX_FRAME_DARK_GOLD) == null:
			UITheme.decorate_xianxia_panel(creation_panel, UITheme.GOLD_BRIGHT, 16.0, true)

	var creation_vbox := find_child("CreationVBox", true, false) as VBoxContainer
	if creation_vbox:
		creation_vbox.add_theme_constant_override("separation", 8 if is_mob else 9)
		if not creation_vbox.get_node_or_null("XianxiaHeaderDivider"):
			var div_c := UITheme.make_header_divider()
			creation_vbox.add_child(div_c)
			var ct_n := find_child("CreationTitle", true, false)
			if ct_n and ct_n.get_parent() == creation_vbox:
				creation_vbox.move_child(div_c, ct_n.get_index() + 1)

	var c_title := find_child("CreationTitle", true, false) as Label
	if c_title:
		c_title.add_theme_font_size_override("font_size", UITheme.fs(19, 20))
		c_title.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)

	for lbl_name in ["NameLabel", "GenderLabel", "PhysiqueLabel"]:
		var l := find_child(lbl_name, true, false) as Label
		if l:
			l.add_theme_font_size_override("font_size", UITheme.fs(13, 14))
			l.add_theme_color_override("font_color", Color(0.96, 0.88, 0.62))

	if is_instance_valid(name_input):
		name_input.custom_minimum_size = Vector2(0, input_h)
		name_input.add_theme_font_size_override("font_size", UITheme.fs(14, 15))
		UITheme.apply_input_style(name_input, UITheme.GOLD_BRIGHT)

	if is_instance_valid(btn_random_name):
		btn_random_name.custom_minimum_size = Vector2(112 if is_mob else 102, input_h)
		btn_random_name.focus_mode = Control.FOCUS_NONE
		btn_random_name.add_theme_font_size_override("font_size", UITheme.fs(12, 14))
		btn_random_name.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		UITheme.apply_gold_button(btn_random_name, false, UITheme.GOLD_BRIGHT)

	for g_btn in [btn_gender_male, btn_gender_female]:
		if is_instance_valid(g_btn):
			g_btn.custom_minimum_size = Vector2(128 if is_mob else 120, 40 if is_mob else 36)
			g_btn.focus_mode = Control.FOCUS_NONE
			g_btn.add_theme_font_size_override("font_size", UITheme.fs(13, 14))

	if is_instance_valid(physique_grid):
		physique_grid.add_theme_constant_override("h_separation", 8)
		physique_grid.add_theme_constant_override("v_separation", 8)

	var desc_box := find_child("DescBox", true, false) as PanelContainer
	if desc_box:
		desc_box.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.JADE_ACCENT, 2))

	if is_instance_valid(physique_desc_lbl):
		physique_desc_lbl.add_theme_font_size_override("font_size", UITheme.fs(13, 14))
		physique_desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 0.92))

	if is_instance_valid(creation_error_lbl):
		creation_error_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))

	if is_instance_valid(btn_start_journey):
		btn_start_journey.custom_minimum_size = Vector2(0, btn_h)
		btn_start_journey.focus_mode = Control.FOCUS_NONE
		btn_start_journey.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
		btn_start_journey.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		UITheme.apply_gold_button(btn_start_journey, true, UITheme.GOLD_BRIGHT)

func _relayout_responsive() -> void:
	var vp := get_viewport()
	if not vp:
		return
	var sz: Vector2 = vp.get_visible_rect().size
	if sz.x < 320.0 or sz.y < 240.0:
		return

	if is_instance_valid(login_panel):
		var lw: float = clampf(sz.x * 0.44, 380.0, minf(480.0, sz.x - 24.0))
		var lh: float = minf(530.0, sz.y - 24.0)
		login_panel.offset_left = -lw * 0.5
		login_panel.offset_right = lw * 0.5
		login_panel.offset_top = -lh * 0.5
		login_panel.offset_bottom = lh * 0.5

	if is_instance_valid(creation_panel):
		var cw: float = minf(800.0, sz.x - 24.0)
		var ch: float = minf(520.0, sz.y - 24.0)
		creation_panel.offset_left = -cw * 0.5
		creation_panel.offset_right = cw * 0.5
		creation_panel.offset_top = -ch * 0.5
		creation_panel.offset_bottom = ch * 0.5
		if is_instance_valid(physique_grid):
			physique_grid.columns = 2 if cw < 560.0 else 3

func _show_login() -> void:
	Global.bring_ui_to_front(self)
	_relayout_responsive()
	if root_control: root_control.visible = true
	if backdrop: backdrop.visible = true
	if login_panel: login_panel.visible = true
	if creation_panel: creation_panel.visible = false
	if status_label: status_label.text = ""

func _show_creation() -> void:
	Global.bring_ui_to_front(self)
	_relayout_responsive()
	if root_control: root_control.visible = true
	if backdrop: backdrop.visible = true
	if login_panel: login_panel.visible = false
	if creation_panel: creation_panel.visible = true
	if creation_error_lbl: creation_error_lbl.text = ""

func _hide_all() -> void:
	if root_control: root_control.visible = false
	if backdrop: backdrop.visible = false
	if login_panel: login_panel.visible = false
	if creation_panel: creation_panel.visible = false
	Global.set_meta("has_authenticated", true)
	login_completed.emit()

# ================= KẾT NỐI SERVER ONLINE & XỬ LÝ ĐĂNG NHẬP =================
func _ensure_server_input() -> void:
	if is_instance_valid(server_input):
		return
	var login_vbox := find_child("LoginVBox", true, false) as VBoxContainer
	if not login_vbox:
		return
	if is_instance_valid(login_panel):
		login_panel.offset_top = -245.0
		login_panel.offset_bottom = 245.0

	var is_mobile_prod: bool = (OS.has_feature("android") or OS.has_feature("mobile")) and _cli_server_url.is_empty()
	var srv_lbl := Label.new()
	srv_lbl.name = "ServerLabel"
	var loc_a := get_node_or_null("/root/Loc")
	if loc_a and loc_a.has_method("set_text"):
		loc_a.call("set_text", srv_lbl, "AUTH_SRV_PROD" if is_mobile_prod else "AUTH_SRV_DEV")
	else:
		srv_lbl.text = "🌐 Máy Chủ: Tam Giới Online (Yêu cầu Internet 100%)" if is_mobile_prod else "🌐 Máy Chủ Online (Link wss:// hoặc IP:Cổng):"
	srv_lbl.add_theme_font_size_override("font_size", 12)
	srv_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.78) if is_mobile_prod else Color(0.75, 0.92, 1.0))

	server_input = LineEdit.new()
	server_input.name = "ServerInput"
	if loc_a and loc_a.has_method("set_placeholder"):
		loc_a.call("set_placeholder", server_input, "AUTH_SRV_PH")
	else:
		server_input.placeholder_text = "VD: ten-server.onrender.com hoặc 127.0.0.1:8910"
	server_input.text = DEFAULT_SERVER_ADDR if is_mobile_prod else _load_saved_server_addr()
	server_input.max_length = 96
	server_input.visible = not is_mobile_prod
	server_input.add_theme_font_size_override("font_size", 13)
	if is_instance_valid(account_input):
		var st := account_input.get_theme_stylebox("normal")
		if st:
			server_input.add_theme_stylebox_override("normal", st)

	var insert_idx: int = mini(3, login_vbox.get_child_count())
	login_vbox.add_child(srv_lbl)
	login_vbox.move_child(srv_lbl, insert_idx)
	login_vbox.add_child(server_input)
	login_vbox.move_child(server_input, insert_idx + 1)

func _load_saved_server_addr() -> String:
	if FileAccess.file_exists(SERVER_CFG_PATH):
		var f := FileAccess.open(SERVER_CFG_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary and not str(parsed.get("addr", "")).strip_edges().is_empty():
				return str(parsed["addr"]).strip_edges()
	return DEFAULT_SERVER_ADDR

func _save_server_addr(addr: String) -> void:
	var f := FileAccess.open(SERVER_CFG_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"addr": addr}))

func _get_server_url() -> String:
	var raw: String = server_input.text.strip_edges() if is_instance_valid(server_input) else DEFAULT_SERVER_ADDR
	var nm_script: GDScript = load("res://core/network_manager.gd") as GDScript
	var url: String = str(nm_script.call("normalize_server_url", raw)) if nm_script else ("ws://127.0.0.1:8910" if raw.is_empty() else raw)
	if _cli_server_url.is_empty():
		_save_server_addr(url)
	return url

func _run_cli_auto_login() -> void:
	if _cli_auto_acc.is_empty():
		return
	if is_instance_valid(account_input):
		account_input.text = _cli_auto_acc
	var pwd: String = _cli_auto_pass if not _cli_auto_pass.is_empty() else "123456"
	if is_instance_valid(pass_input):
		pass_input.text = pwd
	_begin_online_auth(_cli_auto_acc, pwd, false)

func _build_auth_language_bar() -> void:
	if not is_instance_valid(root_control) or root_control.get_node_or_null("AuthLangBar") != null:
		return
	var loc := get_node_or_null("/root/Loc")
	var hb := HBoxContainer.new()
	hb.name = "AuthLangBar"
	hb.anchor_left = 1.0
	hb.anchor_right = 1.0
	hb.anchor_top = 0.0
	hb.anchor_bottom = 0.0
	hb.offset_left = -268.0
	hb.offset_right = -14.0
	hb.offset_top = 12.0
	hb.offset_bottom = 46.0
	hb.add_theme_constant_override("separation", 6)
	root_control.add_child(hb)

	var cur_l: String = str(loc.call("get_language")) if (loc and loc.has_method("get_language")) else "vi"
	var btns: Dictionary = {}
	for row in [["vi", "VI"], ["en", "EN"], ["zh_TW", "繁中"]]:
		var lc: String = str(row[0])
		var b := Button.new()
		b.text = str(row[1])
		b.set_meta("loc_skip", true)
		b.custom_minimum_size = Vector2(76, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_gold_button(b, cur_l == lc, UITheme.JADE_ACCENT if cur_l == lc else UITheme.GOLD_BRIGHT)
		btns[lc] = b
		b.pressed.connect(func():
			if loc and loc.has_method("set_language"):
				loc.call("set_language", lc)
			for k in btns.keys():
				var tb := btns[k] as Button
				if is_instance_valid(tb):
					UITheme.apply_gold_button(tb, str(k) == lc, UITheme.JADE_ACCENT if str(k) == lc else UITheme.GOLD_BRIGHT)
		)
		hb.add_child(b)

func _setup_network_signals() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm:
		return
	if not nm.connection_succeeded.is_connected(_on_net_connected):
		nm.connection_succeeded.connect(_on_net_connected)
	if not nm.connection_failed.is_connected(_on_net_failed):
		nm.connection_failed.connect(_on_net_failed)
	if nm.has_signal("connection_retrying") and not nm.connection_retrying.is_connected(_on_net_retrying):
		nm.connection_retrying.connect(_on_net_retrying)
	if not nm.player_data_loaded.is_connected(_on_net_data_loaded):
		nm.player_data_loaded.connect(_on_net_data_loaded)
	if nm.has_signal("login_rejected") and not nm.login_rejected.is_connected(_on_net_login_rejected):
		nm.login_rejected.connect(_on_net_login_rejected)

func _set_auth_busy(busy: bool) -> void:
	_auth_in_flight = busy
	if is_instance_valid(btn_login): btn_login.disabled = busy
	if is_instance_valid(btn_register): btn_register.disabled = busy
	if is_instance_valid(btn_guest): btn_guest.disabled = busy

func _begin_online_auth(acc: String, pass_str: String, is_register: bool) -> void:
	if _auth_in_flight:
		return
	var nm := get_node_or_null("/root/NetworkManager")
	var loc_a := get_node_or_null("/root/Loc")
	if not nm:
		if loc_a and loc_a.has_method("set_text"):
			loc_a.call("set_text", status_label, "AUTH_ERR_NO_NM")
		else:
			status_label.text = "Không tìm thấy NetworkManager!"
		return
	var url: String = _get_server_url()
	_pending_acc = acc
	Global.current_account_id = acc.strip_edges().validate_filename()
	_pending_pass_hash = pass_str.sha256_text()
	_pending_is_register = is_register
	_auth_attempt_id += 1
	var my_attempt: int = _auth_attempt_id
	_set_auth_busy(true)
	status_label.modulate = Color(0.55, 0.92, 1.0)
	if loc_a and loc_a.has_method("set_text"):
		loc_a.call("set_text", status_label, "AUTH_STATUS_CONNECTING", [url])
	else:
		status_label.text = "⏳ Đang kết nối %s... (Server Render ngủ đông có thể mất 45–60s để khởi động)" % url

	if nm.has_method("cancel_auto_retry"):
		nm.call("cancel_auto_retry", true)
	elif multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	nm.call("connect_to_server", url, NetworkManager.DEFAULT_PORT, true)

	get_tree().create_timer(75.0).timeout.connect(func():
		if _auth_in_flight and _auth_attempt_id == my_attempt:
			_set_auth_busy(false)
			if nm.has_method("cancel_auto_retry"):
				nm.call("cancel_auto_retry", true)
			elif multiplayer.multiplayer_peer != null:
				multiplayer.multiplayer_peer.close()
				multiplayer.multiplayer_peer = null
			status_label.modulate = Color(1.0, 0.45, 0.4)
			var loc_t := get_node_or_null("/root/Loc")
			if loc_t and loc_t.has_method("set_text"):
				loc_t.call("set_text", status_label, "AUTH_STATUS_TIMEOUT", [url])
			else:
				status_label.text = "❌ Hết thời gian kết nối %s! Server có thể vẫn đang khởi động, hãy thử Đăng Nhập lại." % url
	)

func _on_net_retrying(attempt: int, max_attempts: int, wait_seconds: float) -> void:
	if not _auth_in_flight:
		return
	status_label.modulate = Color(1.0, 0.85, 0.35)
	var loc_a := get_node_or_null("/root/Loc")
	if loc_a and loc_a.has_method("set_text"):
		loc_a.call("set_text", status_label, "AUTH_STATUS_RETRY", [attempt, max_attempts, "%.1f" % wait_seconds])
	else:
		status_label.text = "🔄 Server Render đang khởi động (45–60s)... Tự thử kết nối lại lần %d/%d (sau %.1fs)" % [attempt, max_attempts, wait_seconds]

func _on_net_connected() -> void:
	if not _auth_in_flight:
		return
	status_label.modulate = Color(0.45, 1.0, 0.72)
	var loc_a := get_node_or_null("/root/Loc")
	if loc_a and loc_a.has_method("set_text"):
		loc_a.call("set_text", status_label, "AUTH_STATUS_CONNECTED")
	else:
		status_label.text = "✦ Đã nối mạng! Đang xác thực tài khoản..."
	var nm := get_node_or_null("/root/NetworkManager")
	if nm:
		if nm.has_method("remember_login_credentials"):
			nm.call("remember_login_credentials", _pending_acc, _pending_pass_hash)
		nm.rpc_id(1, "rpc_login", _pending_acc, _pending_pass_hash)

func _on_net_failed() -> void:
	if not _auth_in_flight:
		return
	_set_auth_busy(false)
	status_label.modulate = Color(1.0, 0.45, 0.4)
	var loc_a := get_node_or_null("/root/Loc")
	if loc_a and loc_a.has_method("set_text"):
		loc_a.call("set_text", status_label, "AUTH_STATUS_FAILED")
	else:
		status_label.text = "❌ Không thể kết nối tới Server sau nhiều lần thử! Hãy kiểm tra mạng hoặc thử Đăng Nhập lại."

func _on_net_login_rejected(msg: String) -> void:
	if not _auth_in_flight:
		return
	_set_auth_busy(false)
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("cancel_auto_retry"):
		nm.call("cancel_auto_retry", true)
	elif multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	status_label.modulate = Color(1.0, 0.45, 0.4)
	status_label.remove_meta("_loc_key")
	var loc_a := get_node_or_null("/root/Loc")
	status_label.text = "❌ " + (str(loc_a.call("tx", msg)) if (loc_a and loc_a.has_method("tx")) else msg)

func _on_net_data_loaded() -> void:
	if not _auth_in_flight:
		return
	_set_auth_busy(false)
	var cur_name: String = str(Global.player_name).strip_edges()
	if _pending_is_register or cur_name.is_empty() or cur_name == "Đạo Hữu":
		if not _cli_auto_acc.is_empty():
			# Tự động tạo nhân vật test đa màn hình & vào thẳng thế giới (không chặn bởi Phòng Xem Trước)
			var target_cls: String = _cli_auto_class if (not _cli_auto_class.is_empty() and PHYSIQUES.has(_cli_auto_class)) else "Kiếm Tu"
			var locked_g2: String = _get_locked_gender_for_class(target_cls)
			var target_g: String = locked_g2 if not locked_g2.is_empty() else (_cli_auto_gender if (_cli_auto_gender == "Nam" or _cli_auto_gender == "Nữ") else "Nam")
			Global.player_name = _cli_auto_name if not _cli_auto_name.is_empty() else _cli_auto_acc
			Global.selected_class = target_cls
			Global.gender = target_g
			Global.outfit_dye_index = -1
			Global.set_meta("has_authenticated", true)
			_apply_character_to_world(true)
			Global.bump_save_revision()
			Global.save_online_cache(true)
			var nm_a := get_node_or_null("/root/NetworkManager")
			if nm_a and nm_a.has_method("request_sync_player_snapshot"):
				nm_a.call("request_sync_player_snapshot")
			_notify_player_online_join()
			_hide_all()
			return
		_show_creation()
	else:
		var locked_g: String = _get_locked_gender_for_class(Global.selected_class)
		if not locked_g.is_empty():
			Global.gender = locked_g
		Global.set_meta("has_authenticated", true)
		# Tài khoản đã có nhân vật: nạp dữ liệu và vào thẳng game (Phòng Xem Trước 3D chỉ mở 1 lần khi tạo nhân vật mới)
		_apply_character_to_world(false)
		var qm_load := get_node_or_null("/root/QuestManager")
		if qm_load and qm_load.has_method("reload_quest_data"):
			qm_load.call("reload_quest_data")
		_notify_player_online_join()
		_hide_all()

func _notify_player_online_join() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			if absf(_cli_auto_offset_x) > 0.01 and p is Node3D:
				(p as Node3D).global_position.x += _cli_auto_offset_x
				_cli_auto_offset_x = 0.0
			if p.has_method("_notify_network_join_map"):
				p.call("_notify_network_join_map")

func _on_login_pressed() -> void:
	var acc: String = account_input.text.strip_edges()
	var pass_str: String = pass_input.text.strip_edges()
	if acc.is_empty() or pass_str.is_empty():
		status_label.modulate = Color(1.0, 0.45, 0.4)
		var loc_a := get_node_or_null("/root/Loc")
		if loc_a and loc_a.has_method("set_text"):
			loc_a.call("set_text", status_label, "AUTH_ERR_EMPTY")
		else:
			status_label.text = "Vui lòng nhập đầy đủ tài khoản và mật khẩu!"
		return
	_begin_online_auth(acc, pass_str, false)

func _on_register_pressed() -> void:
	var acc: String = account_input.text.strip_edges()
	var pass_str: String = pass_input.text.strip_edges()
	if acc.length() < 3 or pass_str.length() < 3:
		status_label.modulate = Color(1.0, 0.45, 0.4)
		var loc_a := get_node_or_null("/root/Loc")
		if loc_a and loc_a.has_method("set_text"):
			loc_a.call("set_text", status_label, "AUTH_ERR_SHORT")
		else:
			status_label.text = "Tài khoản và mật khẩu cần tối thiểu 3 ký tự!"
		return
	_begin_online_auth(acc, pass_str, true)

func _on_guest_pressed() -> void:
	var guest_acc := "dao_huu_%d" % (randi() % 9000 + 1000)
	account_input.text = guest_acc
	pass_input.text = "123456"
	_begin_online_auth(guest_acc, "123456", true)

# ================= XỬ LÝ TẠO NHÂN VẬT =================
func _build_physique_buttons() -> void:
	for child in physique_grid.get_children():
		child.queue_free()
	physique_buttons.clear()

	for cls_name in PHYSIQUES.keys():
		var info = PHYSIQUES[cls_name]
		var btn = Button.new()
		btn.text = info["name"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(150, 44 if UITheme.is_mobile() else 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		_style_physique_button(btn, false)
		var captured_cls = cls_name
		btn.pressed.connect(func(): _select_physique(captured_cls))
		physique_grid.add_child(btn)
		physique_buttons[cls_name] = btn

func _get_locked_gender_for_class(cls_name: String) -> String:
	return str(LOCKED_CLASS_GENDER.get(cls_name, ""))

func _select_gender(g: String) -> void:
	var locked_g: String = _get_locked_gender_for_class(current_selected_class)
	if not locked_g.is_empty():
		g = locked_g
	current_gender = g
	var loc_a := get_node_or_null("/root/Loc")
	var is_male: bool = (g == "Nam")
	if is_instance_valid(btn_gender_male):
		btn_gender_male.disabled = (locked_g == "Nữ")
		if locked_g == "Nữ" and loc_a and loc_a.has_method("set_tooltip"):
			loc_a.call("set_tooltip", btn_gender_male, "AUTH_LOCK_FEMALE_ONLY")
		else:
			btn_gender_male.remove_meta("_loc_tip_key")
			btn_gender_male.tooltip_text = "Pháp Tu chỉ dành cho nhân vật Nữ" if locked_g == "Nữ" else ""
		_style_gender_btn(btn_gender_male, is_male, Color(0.4, 0.85, 1.0))
	if is_instance_valid(btn_gender_female):
		btn_gender_female.disabled = (locked_g == "Nam")
		if locked_g == "Nam" and loc_a and loc_a.has_method("set_tooltip"):
			loc_a.call("set_tooltip", btn_gender_female, "AUTH_LOCK_MALE_ONLY", [current_selected_class])
		else:
			btn_gender_female.remove_meta("_loc_tip_key")
			btn_gender_female.tooltip_text = "%s chỉ dành cho nhân vật Nam" % current_selected_class if locked_g == "Nam" else ""
		_style_gender_btn(btn_gender_female, not is_male, Color(1.0, 0.6, 0.85))

func _select_physique(cls_name: String) -> void:
	current_selected_class = cls_name
	for k in physique_buttons.keys():
		var btn = physique_buttons[k] as Button
		_style_physique_button(btn, k == cls_name)

	var locked_g: String = _get_locked_gender_for_class(cls_name)
	if not locked_g.is_empty():
		_select_gender(locked_g)
	else:
		_select_gender(current_gender)

	var info = PHYSIQUES.get(cls_name, {})
	if not info.is_empty():
		var loc_p := get_node_or_null("/root/Loc")
		var nm_s: String = str(loc_p.call("tx", str(info["name"]))) if (loc_p and loc_p.has_method("tx")) else str(info["name"])
		var tg_s: String = str(loc_p.call("tx", str(info["tag"]))) if (loc_p and loc_p.has_method("tx")) else str(info["tag"])
		var ds_s: String = str(loc_p.call("tx", str(info["desc"]))) if (loc_p and loc_p.has_method("tx")) else str(info["desc"])
		var desc_txt: String = "【%s】— %s\n%s" % [nm_s, tg_s, ds_s]
		if not locked_g.is_empty():
			if loc_p and loc_p.has_method("t"):
				desc_txt += str(loc_p.call("t", "AUTH_LOCK_RULE", [locked_g]))
			else:
				desc_txt += "\n🔒 Quy định môn phái: Chỉ dành cho nhân vật %s." % locked_g
		physique_desc_lbl.set_meta("_loc_orig_vi", "【%s】— %s\n%s%s" % [
			info["name"], info["tag"], info["desc"],
			("\n🔒 Quy định môn phái: Chỉ dành cho nhân vật %s." % locked_g) if not locked_g.is_empty() else ""
		])
		physique_desc_lbl.text = desc_txt

func _randomize_name() -> void:
	var fn = RANDOM_FIRST_NAMES[randi() % RANDOM_FIRST_NAMES.size()]
	var list = RANDOM_LAST_NAMES_MALE if current_gender == "Nam" else RANDOM_LAST_NAMES_FEMALE
	var ln = list[randi() % list.size()]
	name_input.text = fn + " " + ln

func _on_start_journey_pressed() -> void:
	var p_name = name_input.text.strip_edges()
	var loc_a := get_node_or_null("/root/Loc")
	if p_name.length() < 2:
		if loc_a and loc_a.has_method("set_text"):
			loc_a.call("set_text", creation_error_lbl, "AUTH_ERR_NAME_MIN")
		else:
			creation_error_lbl.text = "Đạo hiệu tối thiểu 2 ký tự!"
		return
	if p_name.length() > 14:
		if loc_a and loc_a.has_method("set_text"):
			loc_a.call("set_text", creation_error_lbl, "AUTH_ERR_NAME_MAX")
		else:
			creation_error_lbl.text = "Đạo hiệu tối đa 14 ký tự!"
		return

	var locked_g: String = _get_locked_gender_for_class(current_selected_class)
	if not locked_g.is_empty():
		current_gender = locked_g

	Global.player_name = p_name
	Global.gender = current_gender
	Global.selected_class = current_selected_class
	Global.outfit_dye_index = -1
	Global.set_meta("has_authenticated", true)
	_apply_character_to_world(true)
	Global.bump_save_revision()
	Global.save_online_cache(true)

	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("request_sync_player_snapshot"):
		nm.call("request_sync_player_snapshot")

	GameSFX.play("rune", -3.0)
	_open_preview_before_world()

func _ensure_preview_studio() -> CharacterPreviewStudio:
	if not is_instance_valid(_preview_studio):
		_preview_studio = CharacterPreviewStudio.new()
		_preview_studio.name = "CharacterPreviewStudio"
		add_child(_preview_studio)
		_preview_studio.enter_game_requested.connect(_on_preview_enter_game)
	return _preview_studio

func _open_preview_before_world() -> void:
	_preview_from_in_game = false
	if is_instance_valid(login_panel): login_panel.visible = false
	if is_instance_valid(creation_panel): creation_panel.visible = false
	if is_instance_valid(root_control): root_control.visible = false
	visible = true
	var studio := _ensure_preview_studio()
	studio.open_preview()

func open_preview_studio_from_game() -> void:
	_preview_from_in_game = true
	visible = true
	if is_instance_valid(root_control): root_control.visible = false
	var studio := _ensure_preview_studio()
	studio.open_preview()

func _on_preview_enter_game() -> void:
	if not _preview_from_in_game:
		_apply_character_to_world()
		_notify_player_online_join()
	_preview_from_in_game = false
	_hide_all()

func save_current_character() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("request_sync_player_snapshot"):
		nm.call("request_sync_player_snapshot")

func open_auth_screen() -> void:
	_set_auth_busy(false)
	if is_instance_valid(_preview_studio):
		_preview_studio.close_preview()
	var nm := get_node_or_null("/root/NetworkManager")
	if Global.get_meta("has_authenticated", false) and nm and nm.has_method("flush_and_logout_gracefully"):
		# Chờ gói đồng bộ cuối cùng được Server & Cloud Firestore xác nhận trước khi đóng kết nối WebSocket!
		nm.call("flush_and_logout_gracefully", Callable(self, "_complete_logout_and_show_login"))
		return
	_complete_logout_and_show_login()

func _complete_logout_and_show_login() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if Global.get_meta("has_authenticated", false):
		if nm and nm.has_method("flush_all_local_progress_to_global"):
			nm.call("flush_all_local_progress_to_global")
	Global.set_meta("has_authenticated", false)
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			p.set("_has_loaded_authenticated_data", false)
	# Dọn sạch toàn bộ trạng thái phiên tài khoản cũ (Tổ Đội, Boss Thế Giới, Bang/Hòm Thư, Nhiệm Vụ, Remote Players)
	var pm := get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("leave_party"):
		pm.call("leave_party")
	var wbm := get_node_or_null("/root/WorldBossManager")
	if wbm:
		if wbm.get("damage_records") is Dictionary:
			(wbm.get("damage_records") as Dictionary).clear()
		if wbm.has_method("_hide_leaderboard_ui"):
			wbm.call("_hide_leaderboard_ui")
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("reset_session_state"):
		sm.call("reset_session_state")
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("reset_session_state"):
		osm.call("reset_session_state")
	Global.reset_session_state_for_login()
	var qm := get_node_or_null("/root/QuestManager")
	if qm and qm.has_method("reload_quest_data"):
		qm.call("reload_quest_data")
	if nm:
		if nm.has_method("clear_login_credentials"):
			nm.call("clear_login_credentials")
		if nm.has_method("clear_all_remote_players"):
			nm.call("clear_all_remote_players")
	if nm and nm.has_method("cancel_auto_retry"):
		nm.call("cancel_auto_retry", true)
	elif multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_show_login()

func _apply_character_to_world(silent: bool = false) -> void:
	var scene = get_tree().current_scene
	if not scene: return
	var players = get_tree().get_nodes_in_group("player")
	var p = players[0] if players.size() > 0 else scene.find_child("player", true, false)
	if p:
		if p.has_method("load_data_from_global"):
			p.load_data_from_global()
		if p.has_method("set_class"):
			p.set_meta("_skip_net_sync", true)
			p.set_class(Global.selected_class)
			p.remove_meta("_skip_net_sync")
		if p.has_method("recalculate_stats"):
			p.recalculate_stats()
		if p.has_method("update_canh_gioi_name"):
			p.update_canh_gioi_name()
		if p.has_method("update_player_overhead_ui"):
			p.update_player_overhead_ui()
		if not silent and p.has_method("show_floating_text"):
			var p_info = PHYSIQUES.get(Global.selected_class, {})
			var th_name = p_info.get("name", Global.selected_class)
			var f_pos: Variant = p.global_position if p is Node3D else (p.global_position + Vector2(0, -170))
			var loc_aw := get_node_or_null("/root/Loc")
			var aw_msg: String = str(loc_aw.call("t", "AUTH_AWAKEN_FLOAT", [th_name])) if (loc_aw and loc_aw.has_method("t")) else ("✦ Giác ngộ: " + th_name + "!")
			p.show_floating_text(f_pos, aw_msg, Color(1.0, 0.9, 0.4))

	var char_ui = scene.find_child("CharacterUI", true, false)
	if char_ui:
		if char_ui.has_method("refresh_inventory_ui"):
			char_ui.refresh_inventory_ui()
		if char_ui.has_method("refresh_equipment_ui"):
			char_ui.refresh_equipment_ui()
		if char_ui.has_method("refresh_class_ui"):
			char_ui.refresh_class_ui()
		if char_ui.has_method("update_player_info"):
			char_ui.update_player_info()

# ================= HỖ TRỢ STYLE UI =================
func _style_physique_button(btn: Button, selected: bool) -> void:
	if selected:
		UITheme.apply_gold_button(btn, true, UITheme.GOLD_BRIGHT)
		btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.52))
	else:
		UITheme.apply_gold_button(btn, false, Color(0.45, 0.58, 0.76, 0.78))
		btn.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))

func _style_gender_btn(btn: Button, active: bool, col: Color) -> void:
	if btn.disabled:
		UITheme.apply_gold_button(btn, false, Color(0.30, 0.34, 0.42, 0.45))
		btn.add_theme_color_override("font_color", Color(0.45, 0.50, 0.56))
		btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.56))
	elif active:
		UITheme.apply_gold_button(btn, true, col)
		btn.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))
	else:
		UITheme.apply_gold_button(btn, false, Color(0.38, 0.48, 0.62, 0.65))
		btn.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88))
