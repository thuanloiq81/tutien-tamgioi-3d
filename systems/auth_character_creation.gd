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

	layer = 90
	_ensure_server_input()
	_setup_network_signals()
	_setup_login_signals()
	_setup_creation_signals()
	_build_physique_buttons()
	_randomize_name()
	_select_gender("Nam")
	_select_physique("Kiếm Tu")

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

func _setup_creation_signals() -> void:
	btn_random_name.pressed.connect(_randomize_name)
	btn_gender_male.pressed.connect(func(): _select_gender("Nam"))
	btn_gender_female.pressed.connect(func(): _select_gender("Nữ"))
	btn_start_journey.pressed.connect(_on_start_journey_pressed)

func _show_login() -> void:
	Global.bring_ui_to_front(self)
	if root_control: root_control.visible = true
	if backdrop: backdrop.visible = true
	if login_panel: login_panel.visible = true
	if creation_panel: creation_panel.visible = false
	if status_label: status_label.text = ""

func _show_creation() -> void:
	Global.bring_ui_to_front(self)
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

	var srv_lbl := Label.new()
	srv_lbl.name = "ServerLabel"
	srv_lbl.text = "🌐 Máy Chủ Online (Link wss:// hoặc IP:Cổng):"
	srv_lbl.add_theme_font_size_override("font_size", 12)
	srv_lbl.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))

	server_input = LineEdit.new()
	server_input.name = "ServerInput"
	server_input.placeholder_text = "VD: ten-server.onrender.com hoặc 127.0.0.1:8910"
	server_input.text = _load_saved_server_addr()
	server_input.max_length = 96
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
	var nm := get_node_or_null("/root/NetworkManager")
	var url: String = NetworkManager.normalize_server_url(raw) if nm else ("ws://127.0.0.1:8910" if raw.is_empty() else raw)
	_save_server_addr(url)
	return url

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
	if not nm:
		status_label.text = "Không tìm thấy NetworkManager!"
		return
	var url: String = _get_server_url()
	_pending_acc = acc
	_pending_pass_hash = pass_str.sha256_text()
	_pending_is_register = is_register
	_auth_attempt_id += 1
	var my_attempt: int = _auth_attempt_id
	_set_auth_busy(true)
	status_label.modulate = Color(0.55, 0.92, 1.0)
	status_label.text = "⏳ Đang kết nối %s... (Server Render có thể mất 15–25s để khởi động)" % url

	if nm.has_method("cancel_auto_retry"):
		nm.call("cancel_auto_retry", true)
	elif multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	nm.call("connect_to_server", url, NetworkManager.DEFAULT_PORT, true)

	get_tree().create_timer(35.0).timeout.connect(func():
		if _auth_in_flight and _auth_attempt_id == my_attempt:
			_set_auth_busy(false)
			if nm.has_method("cancel_auto_retry"):
				nm.call("cancel_auto_retry", true)
			elif multiplayer.multiplayer_peer != null:
				multiplayer.multiplayer_peer.close()
				multiplayer.multiplayer_peer = null
			status_label.modulate = Color(1.0, 0.45, 0.4)
			status_label.text = "❌ Hết thời gian kết nối %s! Server có thể vẫn đang khởi động, hãy thử Đăng Nhập lại." % url
	)

func _on_net_retrying(attempt: int, max_attempts: int, wait_seconds: float) -> void:
	if not _auth_in_flight:
		return
	status_label.modulate = Color(1.0, 0.85, 0.35)
	status_label.text = "🔄 Server Render đang khởi động (15–25s)... Tự thử kết nối lại lần %d/%d (sau %.1fs)" % [attempt, max_attempts, wait_seconds]

func _on_net_connected() -> void:
	if not _auth_in_flight:
		return
	status_label.modulate = Color(0.45, 1.0, 0.72)
	status_label.text = "✦ Đã nối mạng! Đang xác thực tài khoản..."
	var nm := get_node_or_null("/root/NetworkManager")
	if nm:
		nm.rpc_id(1, "rpc_login", _pending_acc, _pending_pass_hash)

func _on_net_failed() -> void:
	if not _auth_in_flight:
		return
	_set_auth_busy(false)
	status_label.modulate = Color(1.0, 0.45, 0.4)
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
	status_label.text = "❌ " + msg

func _on_net_data_loaded() -> void:
	if not _auth_in_flight:
		return
	_set_auth_busy(false)
	var cur_name: String = str(Global.player_name).strip_edges()
	if _pending_is_register or cur_name.is_empty() or cur_name == "Đạo Hữu":
		_show_creation()
	else:
		var locked_g: String = _get_locked_gender_for_class(Global.selected_class)
		if not locked_g.is_empty():
			Global.gender = locked_g
		Global.set_meta("has_authenticated", true)
		_apply_character_to_world()
		_notify_player_online_join()
		_hide_all()

func _notify_player_online_join() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p.has_method("_notify_network_join_map"):
			p.call("_notify_network_join_map")

func _on_login_pressed() -> void:
	var acc: String = account_input.text.strip_edges()
	var pass_str: String = pass_input.text.strip_edges()
	if acc.is_empty() or pass_str.is_empty():
		status_label.modulate = Color(1.0, 0.45, 0.4)
		status_label.text = "Vui lòng nhập đầy đủ tài khoản và mật khẩu!"
		return
	_begin_online_auth(acc, pass_str, false)

func _on_register_pressed() -> void:
	var acc: String = account_input.text.strip_edges()
	var pass_str: String = pass_input.text.strip_edges()
	if acc.length() < 3 or pass_str.length() < 3:
		status_label.modulate = Color(1.0, 0.45, 0.4)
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
		btn.custom_minimum_size = Vector2(160, 36)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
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
	var is_male: bool = (g == "Nam")
	if is_instance_valid(btn_gender_male):
		btn_gender_male.disabled = (locked_g == "Nữ")
		btn_gender_male.tooltip_text = "Pháp Tu chỉ dành cho nhân vật Nữ" if locked_g == "Nữ" else ""
		_style_gender_btn(btn_gender_male, is_male, Color(0.4, 0.85, 1.0))
	if is_instance_valid(btn_gender_female):
		btn_gender_female.disabled = (locked_g == "Nam")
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
		var desc_txt: String = "【%s】— %s\n%s" % [info["name"], info["tag"], info["desc"]]
		if not locked_g.is_empty():
			desc_txt += "\n🔒 Quy định môn phái: Chỉ dành cho nhân vật %s." % locked_g
		physique_desc_lbl.text = desc_txt

func _randomize_name() -> void:
	var fn = RANDOM_FIRST_NAMES[randi() % RANDOM_FIRST_NAMES.size()]
	var list = RANDOM_LAST_NAMES_MALE if current_gender == "Nam" else RANDOM_LAST_NAMES_FEMALE
	var ln = list[randi() % list.size()]
	name_input.text = fn + " " + ln

func _on_start_journey_pressed() -> void:
	var p_name = name_input.text.strip_edges()
	if p_name.length() < 2:
		creation_error_lbl.text = "Đạo hiệu tối thiểu 2 ký tự!"
		return
	if p_name.length() > 14:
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
	Global.save_online_cache()

	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("request_sync_player_snapshot"):
		nm.call("request_sync_player_snapshot")

	GameSFX.play("rune", -3.0)
	_apply_character_to_world()
	_notify_player_online_join()
	_hide_all()

func save_current_character() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("request_sync_player_snapshot"):
		nm.call("request_sync_player_snapshot")

func open_auth_screen() -> void:
	_set_auth_busy(false)
	Global.set_meta("has_authenticated", false)
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("cancel_auto_retry"):
		nm.call("cancel_auto_retry", true)
	elif multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_show_login()

func _apply_character_to_world() -> void:
	var scene = get_tree().current_scene
	if not scene: return
	var players = get_tree().get_nodes_in_group("player")
	var p = players[0] if players.size() > 0 else scene.find_child("player", true, false)
	if p:
		if p.has_method("load_data_from_global"):
			p.load_data_from_global()
		if p.has_method("set_class"):
			p.set_class(Global.selected_class)
		if p.has_method("recalculate_stats"):
			p.recalculate_stats()
		if p.has_method("update_canh_gioi_name"):
			p.update_canh_gioi_name()
		if p.has_method("update_player_overhead_ui"):
			p.update_player_overhead_ui()
		if p.has_method("show_floating_text"):
			var p_info = PHYSIQUES.get(Global.selected_class, {})
			var th_name = p_info.get("name", Global.selected_class)
			var f_pos: Variant = p.global_position if p is Node3D else (p.global_position + Vector2(0, -170))
			p.show_floating_text(f_pos, "✦ Giác ngộ: " + th_name + "!", Color(1.0, 0.9, 0.4))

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
	var sb = StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(2 if selected else 1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if selected:
		sb.bg_color = Color(0.20, 0.18, 0.10, 0.98)
		sb.border_color = Color(1.0, 0.85, 0.35, 1.0)
		btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	else:
		sb.bg_color = Color(0.08, 0.11, 0.17, 0.90)
		sb.border_color = Color(0.35, 0.45, 0.60, 0.60)
		btn.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	btn.add_theme_stylebox_override("normal", sb)

func _style_gender_btn(btn: Button, active: bool, col: Color) -> void:
	var sb = StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(2 if active else 1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if btn.disabled:
		sb.bg_color = Color(0.05, 0.06, 0.09, 0.65)
		sb.border_color = Color(0.25, 0.28, 0.35, 0.4)
		btn.add_theme_color_override("font_color", Color(0.42, 0.46, 0.52))
		btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.52))
		btn.add_theme_stylebox_override("disabled", sb)
	elif active:
		sb.bg_color = col.lerp(Color.BLACK, 0.7)
		sb.border_color = col
		btn.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.3))
	else:
		sb.bg_color = Color(0.07, 0.1, 0.15, 0.9)
		sb.border_color = Color(0.3, 0.4, 0.5, 0.5)
		btn.add_theme_color_override("font_color", Color(0.6, 0.7, 0.8))
	btn.add_theme_stylebox_override("normal", sb)
