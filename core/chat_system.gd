extends CanvasLayer

signal chat_message_received(channel: int, sender: String, msg: String)

enum Channel { WORLD, PARTY, NEARBY, GUILD, WHISPER }

const NEARBY_RADIUS_3D: float = 38.0
const MAX_MESSAGES: int = 60
const WORLD_CHAT_COOLDOWN: float = 2.0

var current_channel: Channel = Channel.WORLD
var whisper_target: String = ""
var is_typing: bool = false
var is_chat_hidden: bool = true
var unread_count: int = 0
var world_cd_timer: float = 0.0
var ambient_timer: float = 18.0

var chat_panel: PanelContainer
var header_title: Label
var latest_preview_lbl: Label
var btn_toggle_chat: Button
var chat_log: RichTextLabel
var input_hbox: HBoxContainer
var btn_channel: Button
var input_line: LineEdit
var btn_send: Button
var _last_preview_plain: String = "[Hệ Thống] Chào mừng đạo hữu bước vào tiên đồ!"

const WORLD_RUMORS: Array[String] = [
	"Nghe nói tại Bí Cảnh Khoáng Thạch vừa xuất hiện mạch Linh Thạch cực phẩm!",
	"Đạo hữu nào dư Thảo Dược Tiên Phẩm có thể tới Phường Thị trao đổi.",
	"Thiên kiếp dạo này uy lực tăng mạnh, chư vị nhớ luyện thêm Trận Bàn hộ thân trước khi độ kiếp!",
	"Luyện Đan sư đạt cảnh giới cao có tỷ lệ nhảy bậc đan dược cực kỳ đáng gờm."
]

func _ready() -> void:
	layer = 40
	_build_chat_ui()
	if get_viewport() and not get_viewport().size_changed.is_connected(_on_vp_resized):
		get_viewport().size_changed.connect(_on_vp_resized)
	Global.register_focusable_ui(self, chat_panel)
	add_system_message("Chào mừng đạo hữu bước vào tiên đồ!")

func _on_vp_resized() -> void:
	_position_chat_panel(not is_chat_hidden)

func _process(delta: float) -> void:
	if world_cd_timer > 0.0:
		world_cd_timer -= delta

	ambient_timer -= delta
	if ambient_timer <= 0.0:
		ambient_timer = randf_range(35.0, 65.0)
		var rumor: String = WORLD_RUMORS.pick_random()
		_append_formatted_line("[color=#ffaa44][Thiên Cơ][/color] [color=#d8e2f0]%s[/color]" % rumor)

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func _apply_input_style(line_edit: LineEdit) -> void:
	UITheme.apply_input_style(line_edit, UITheme.GOLD_BRIGHT)

func _position_chat_panel(expanded: bool) -> void:
	if not is_instance_valid(chat_panel):
		return
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp else 1600.0
	var vp_h: float = vp.get_visible_rect().size.y if vp else 720.0
	# Vị trí số 3: căn giữa-dưới ngay sát phía trên thanh EXP (rộng thoáng giữa Joystick trái và Cụm Kỹ Năng phải!)
	var center_shift_x: float = -75.0 if vp_w >= 1360.0 else -50.0
	var base_bottom: float = -26.0
	chat_panel.anchor_left = 0.5
	chat_panel.anchor_right = 0.5
	chat_panel.anchor_top = 1.0
	chat_panel.anchor_bottom = 1.0
	chat_panel.clip_contents = true
	if not expanded:
		var bar_w: float = clampf(vp_w * 0.28, 300.0, 420.0)
		var bar_h: float = 36.0
		chat_panel.custom_minimum_size = Vector2(bar_w, bar_h)
		chat_panel.offset_left = center_shift_x - bar_w * 0.5
		chat_panel.offset_right = center_shift_x + bar_w * 0.5
		chat_panel.offset_top = base_bottom - bar_h
		chat_panel.offset_bottom = base_bottom
		chat_panel.size = Vector2(bar_w, bar_h)
		chat_panel.add_theme_stylebox_override("panel", UITheme.make_bar_style(Color(0.05, 0.08, 0.14, 0.78), Color(0.88, 0.74, 0.34, 0.65), 1, 7, 8, 4))
		var ov := chat_panel.get_node_or_null("XianxiaOrnamentOverlay") as Control
		if ov:
			ov.visible = false
	else:
		var panel_w: float = clampf(vp_w * 0.34, 380.0, 500.0)
		var panel_h: float = clampf(vp_h * 0.27, 168.0, 206.0)
		chat_panel.custom_minimum_size = Vector2(panel_w, panel_h)
		chat_panel.offset_left = center_shift_x - panel_w * 0.5
		chat_panel.offset_right = center_shift_x + panel_w * 0.5
		chat_panel.offset_top = base_bottom - panel_h
		chat_panel.offset_bottom = base_bottom
		chat_panel.size = Vector2(panel_w, panel_h)
		chat_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, Color(0.05, 0.08, 0.14, 0.88), 2, 9, 8))
		UITheme.decorate_xianxia_panel(chat_panel, UITheme.GOLD_BRIGHT, 10.0, false)
		var ov := chat_panel.get_node_or_null("XianxiaOrnamentOverlay") as Control
		if ov:
			ov.visible = true

func _build_chat_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Đặt Truyền Âm ở góc dưới-trái ngay trên Joystick để KHÔNG bao giờ che Quest Tracker / Chân Dung
	chat_panel = PanelContainer.new()
	chat_panel.name = "ChatPanel"
	root.add_child(chat_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	chat_panel.add_child(vbox)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(header_hbox)

	header_title = Label.new()
	header_title.text = "✦ TRUYỀN ÂM NGỌC GIẢN"
	header_title.visible = false
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.clip_text = true
	header_title.add_theme_font_size_override("font_size", 13)
	header_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	header_hbox.add_child(header_title)

	# Dòng xem nhanh tin nhắn mới nhất khi thu gọn sát thanh EXP (nhấp vào để mở rộng ngay!)
	latest_preview_lbl = Label.new()
	latest_preview_lbl.text = "💬 " + _last_preview_plain
	latest_preview_lbl.visible = true
	latest_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	latest_preview_lbl.clip_text = true
	latest_preview_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	latest_preview_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	latest_preview_lbl.add_theme_font_size_override("font_size", 12)
	latest_preview_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	latest_preview_lbl.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and is_chat_hidden:
			_toggle_chat_visibility()
	)
	header_hbox.add_child(latest_preview_lbl)

	btn_toggle_chat = Button.new()
	btn_toggle_chat.text = "▲ Hiện"
	btn_toggle_chat.custom_minimum_size = Vector2(86, 28)
	btn_toggle_chat.focus_mode = Control.FOCUS_NONE
	btn_toggle_chat.add_theme_font_size_override("font_size", 12)
	btn_toggle_chat.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	_apply_gold_button_style(btn_toggle_chat, false)
	btn_toggle_chat.pressed.connect(_toggle_chat_visibility)
	header_hbox.add_child(btn_toggle_chat)

	var log_frame := PanelContainer.new()
	log_frame.visible = false
	log_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var log_bg := StyleBoxFlat.new()
	log_bg.bg_color = Color(0.08, 0.12, 0.20, 0.65)
	log_bg.border_color = Color(0.85, 0.68, 0.28, 0.35)
	log_bg.set_border_width_all(1)
	log_bg.set_corner_radius_all(5)
	log_bg.set_content_margin_all(6)
	log_frame.add_theme_stylebox_override("panel", log_bg)
	vbox.add_child(log_frame)

	chat_log = RichTextLabel.new()
	chat_log.bbcode_enabled = true
	chat_log.scroll_following = true
	chat_log.selection_enabled = true
	chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_log.add_theme_font_size_override("normal_font_size", 12)
	log_frame.add_child(chat_log)

	input_hbox = HBoxContainer.new()
	input_hbox.visible = false
	input_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(input_hbox)

	btn_channel = Button.new()
	btn_channel.text = "[Thế Giới]"
	btn_channel.custom_minimum_size = Vector2(84, 28)
	btn_channel.focus_mode = Control.FOCUS_NONE
	btn_channel.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(btn_channel, false)
	btn_channel.modulate = Color(1.0, 0.88, 0.38)
	btn_channel.pressed.connect(_toggle_channel)
	input_hbox.add_child(btn_channel)

	input_line = LineEdit.new()
	input_line.placeholder_text = "Nhập lời truyền âm..."
	input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_line.max_length = 120
	input_line.add_theme_font_size_override("font_size", 12)
	_apply_input_style(input_line)
	input_line.text_submitted.connect(_on_text_submitted)
	input_line.focus_entered.connect(func(): is_typing = true)
	input_line.focus_exited.connect(func(): is_typing = false)
	input_hbox.add_child(input_line)

	btn_send = Button.new()
	btn_send.text = "Gửi"
	btn_send.custom_minimum_size = Vector2(50, 28)
	btn_send.focus_mode = Control.FOCUS_NONE
	btn_send.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(btn_send, true)
	btn_send.pressed.connect(func(): _on_text_submitted(input_line.text))
	input_hbox.add_child(btn_send)
	_position_chat_panel(false)

func _toggle_chat_visibility() -> void:
	is_chat_hidden = not is_chat_hidden
	if get_node_or_null("/root/GameSFX"):
		GameSFX.play("equip", -7.0)

	var log_frame := chat_log.get_parent() as Control
	if is_chat_hidden:
		is_typing = false
		layer = 40
		input_line.release_focus()
		if log_frame: log_frame.visible = false
		input_hbox.visible = false
		header_title.visible = false
		if is_instance_valid(latest_preview_lbl):
			latest_preview_lbl.visible = true
			latest_preview_lbl.text = "💬 " + _last_preview_plain
		btn_toggle_chat.custom_minimum_size = Vector2(86, 28)
		btn_toggle_chat.text = "▲ Hiện" if unread_count <= 0 else ("▲ (%d)" % unread_count)
		btn_toggle_chat.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
		_position_chat_panel(false)
	else:
		unread_count = 0
		Global.bring_ui_to_front(self)
		if log_frame: log_frame.visible = true
		input_hbox.visible = true
		header_title.visible = true
		if is_instance_valid(latest_preview_lbl):
			latest_preview_lbl.visible = false
		btn_toggle_chat.custom_minimum_size = Vector2(74, 28)
		btn_toggle_chat.text = "▼ Ẩn"
		btn_toggle_chat.add_theme_color_override("font_color", Color.WHITE)
		_position_chat_panel(true)

func _input(event: InputEvent) -> void:
	if is_chat_hidden or Global.is_auth_screen_active():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and input_line.has_focus():
			input_line.release_focus()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if not input_line.has_focus() and not Global.is_text_input_focused():
				input_line.grab_focus()
				get_viewport().set_input_as_handled()

func _toggle_channel() -> void:
	if get_node_or_null("/root/GameSFX"):
		GameSFX.play("equip", -7.0)
	match current_channel:
		Channel.WORLD:
			_set_channel(Channel.PARTY)
		Channel.PARTY:
			_set_channel(Channel.NEARBY)
		Channel.NEARBY:
			_set_channel(Channel.GUILD)
		Channel.GUILD:
			_set_channel(Channel.WHISPER)
		_:
			_set_channel(Channel.WORLD)

func _set_channel(ch: Channel) -> void:
	current_channel = ch
	if not is_instance_valid(btn_channel):
		return
	match current_channel:
		Channel.WORLD:
			btn_channel.text = "[Thế Giới]"
			btn_channel.modulate = Color(1.0, 0.88, 0.38)
			if input_line: input_line.placeholder_text = "Nhập lời truyền âm..."
		Channel.PARTY:
			btn_channel.text = "[Tổ Đội]"
			btn_channel.modulate = Color(0.35, 0.92, 1.0)
			if input_line: input_line.placeholder_text = "Nhắn tới đồng đội..."
		Channel.NEARBY:
			btn_channel.text = "[Khu Vực]"
			btn_channel.modulate = Color(0.45, 1.0, 0.55)
			if input_line: input_line.placeholder_text = "Nói với người xung quanh..."
		Channel.GUILD:
			btn_channel.text = "[Bang Phái]"
			btn_channel.modulate = Color(0.85, 0.45, 1.0)
			if input_line: input_line.placeholder_text = "Nhắn kênh Thế Lực / Bang Phái..."
		Channel.WHISPER:
			var t_lbl := whisper_target if not whisper_target.is_empty() else "Mật Ngữ"
			btn_channel.text = "[%s]" % t_lbl.substr(0, mini(10, t_lbl.length()))
			btn_channel.modulate = Color(1.0, 0.55, 0.82)
			if input_line:
				input_line.placeholder_text = ("Mật ngữ tới %s..." % whisper_target) if not whisper_target.is_empty() else "Gõ: /w Tên Nội_dung"

func start_whisper(target_name: String) -> void:
	whisper_target = target_name.strip_edges()
	if is_chat_hidden:
		_toggle_chat_visibility()
	_set_channel(Channel.WHISPER)
	if is_instance_valid(input_line):
		input_line.grab_focus()

func _on_text_submitted(raw_text: String) -> void:
	var msg := raw_text.strip_edges()
	input_line.clear()
	input_line.release_focus()
	if msg.is_empty():
		return

	var target_channel := current_channel
	var custom_whisper_to := whisper_target
	if msg.begins_with("/tg "):
		target_channel = Channel.WORLD
		msg = msg.substr(4).strip_edges()
	elif msg.begins_with("/td "):
		target_channel = Channel.PARTY
		msg = msg.substr(4).strip_edges()
	elif msg.begins_with("/kv "):
		target_channel = Channel.NEARBY
		msg = msg.substr(4).strip_edges()
	elif msg.begins_with("/bp "):
		target_channel = Channel.GUILD
		msg = msg.substr(4).strip_edges()
	elif msg.begins_with("/w "):
		target_channel = Channel.WHISPER
		var rest := msg.substr(3).strip_edges()
		var sp := rest.find(" ")
		if sp > 0:
			custom_whisper_to = rest.substr(0, sp).strip_edges()
			whisper_target = custom_whisper_to
			msg = rest.substr(sp + 1).strip_edges()
		else:
			add_system_message("Cú pháp Mật Ngữ: /w <Tên> <Nội dung>")
			return

	if msg.is_empty():
		return

	var player := _get_local_player()
	var sender_name: String = str(Global.get("player_name")).strip_edges() if "player_name" in Global else "Đạo Hữu"
	if sender_name.is_empty():
		sender_name = "Đạo Hữu"
	var realm_str: String = Global.get_realm_display_name()
	var sender_pos: Vector2 = Vector2.ZERO
	if is_instance_valid(player):
		if player is Node3D:
			var p3: Vector3 = (player as Node3D).global_position
			sender_pos = Vector2(p3.x, p3.z)
		elif player is Node2D:
			sender_pos = (player as Node2D).global_position
	var scene_path: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""

	if target_channel == Channel.WORLD:
		if world_cd_timer > 0.0:
			add_system_message("Truyền âm Thế Giới cần hồi %.1fs!" % world_cd_timer)
			return
		world_cd_timer = WORLD_CHAT_COOLDOWN
		_dispatch_world_chat(sender_name, realm_str, msg)
	elif target_channel == Channel.PARTY:
		var pm := get_node_or_null("/root/PartyManager")
		var my_party_id: String = str(pm.get("party_id")) if pm and pm.get("party_id") != null else ""
		if my_party_id.is_empty():
			add_system_message("Bạn chưa gia nhập Tổ Đội nào!")
			return
		_dispatch_party_chat(my_party_id, sender_name, realm_str, msg)
	elif target_channel == Channel.GUILD:
		var sm := get_node_or_null("/root/SocialManager")
		if not sm or not sm.has_method("has_guild") or not sm.has_guild():
			add_system_message("Bạn chưa gia nhập Thế Lực / Bang Phái nào!")
			return
		_dispatch_guild_chat(sm.get_guild_name(), sender_name, realm_str, msg)
	elif target_channel == Channel.WHISPER:
		if custom_whisper_to.is_empty():
			add_system_message("Chưa chọn đối tượng Mật Ngữ! Hãy chọn từ danh sách Đạo Hữu hoặc gõ /w <Tên> <Lời nhắn>.")
			return
		_dispatch_whisper_chat(sender_name, custom_whisper_to, msg)
	else:
		_dispatch_nearby_chat(sender_name, realm_str, msg, sender_pos, scene_path)

func _is_online_enet_client() -> bool:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not nm.has_method("is_online_connected"):
		return false
	return nm.call("is_online_connected") == true and not bool(nm.get("is_server"))

func _dispatch_guild_chat(guild_name: String, sender: String, realm: String, msg: String) -> void:
	if _is_online_enet_client():
		rpc_id(1, "rpc_server_route_chat", int(Channel.GUILD), guild_name, msg, Vector2.ZERO, "")
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		rpc("receive_guild_chat", guild_name, sender, realm, msg)
	else:
		receive_guild_chat(guild_name, sender, realm, msg)

@rpc("any_peer", "call_local", "reliable")
func receive_guild_chat(target_guild: String, sender: String, realm: String, msg: String) -> void:
	var sm := get_node_or_null("/root/SocialManager")
	if not sm or not sm.has_method("has_guild") or not sm.has_guild() or sm.get_guild_name() != target_guild:
		return
	var safe_msg := msg.replace("[", "(").replace("]", ")")
	var line := "[color=#d87eff][Bang Phái][/color] [color=#a8e6cf][%s][/color] [b]%s:[/b] %s" % [realm, sender, safe_msg]
	_append_formatted_line(line)
	chat_message_received.emit(int(Channel.GUILD), sender, safe_msg)

func _dispatch_whisper_chat(sender: String, target_name: String, msg: String) -> void:
	if _is_online_enet_client():
		rpc_id(1, "rpc_server_route_chat", int(Channel.WHISPER), target_name, msg, Vector2.ZERO, "")
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		rpc("receive_whisper_chat", sender, target_name, msg)
	else:
		receive_whisper_chat(sender, target_name, msg)
		# Phản hồi giả lập của Đạo Hữu khi test solo
		var sm := get_node_or_null("/root/SocialManager")
		if sm and target_name != sender:
			var reply := "Đa tạ đạo hữu đã truyền âm! Lát nữa chúng ta cùng tổ đội đi săn Boss nhé."
			if "giao dịch" in msg.to_lower() or "mua" in msg.to_lower():
				reply = "Được thôi, đạo hữu mở khung Giao Dịch Trực Tiếp đi!"
			elif "tỷ thí" in msg.to_lower() or "solo" in msg.to_lower():
				reply = "Hay lắm! Ta sẵn sàng tiếp chiêu, đạo hữu cứ gửi chiến thư Tỷ Thí!"
			sm.record_whisper(target_name, target_name, reply)
			_append_formatted_line("[color=#ff88cc][Mật Ngữ từ %s][/color] %s" % [target_name, reply])

@rpc("any_peer", "call_local", "reliable")
func receive_whisper_chat(sender: String, target_name: String, msg: String) -> void:
	var my_name: String = Global.player_name
	if sender != my_name and target_name != my_name:
		return
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("is_blocked") and sm.is_blocked(sender):
		return
	var safe_msg := msg.replace("[", "(").replace("]", ")")
	if sender == my_name:
		if sm: sm.record_whisper(target_name, sender, safe_msg)
		_append_formatted_line("[color=#ff88cc][Mật Ngữ -> %s][/color] %s" % [target_name, safe_msg])
	else:
		if sm: sm.record_whisper(sender, sender, safe_msg)
		_append_formatted_line("[color=#ff88cc][Mật Ngữ từ %s][/color] %s" % [sender, safe_msg])
	chat_message_received.emit(int(Channel.WHISPER), sender, safe_msg)

func _dispatch_world_chat(sender: String, realm: String, msg: String) -> void:
	if _is_online_enet_client():
		rpc_id(1, "rpc_server_route_chat", int(Channel.WORLD), "", msg, Vector2.ZERO, "")
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		rpc("receive_world_chat", sender, realm, msg)
	else:
		receive_world_chat(sender, realm, msg)

@rpc("any_peer", "call_local", "reliable")
func receive_world_chat(sender: String, realm: String, msg: String) -> void:
	var safe_msg := msg.replace("[", "(").replace("]", ")")
	var line := "[color=#ffd24c][Thế Giới][/color] [color=#8ceeff][%s][/color] [b]%s:[/b] %s" % [realm, sender, safe_msg]
	_append_formatted_line(line)
	chat_message_received.emit(int(Channel.WORLD), sender, safe_msg)

func _dispatch_party_chat(party_id: String, sender: String, realm: String, msg: String) -> void:
	if _is_online_enet_client():
		rpc_id(1, "rpc_server_route_chat", int(Channel.PARTY), party_id, msg, Vector2.ZERO, "")
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		rpc("receive_party_chat", party_id, sender, realm, msg)
	else:
		receive_party_chat(party_id, sender, realm, msg)

@rpc("any_peer", "call_local", "reliable")
func receive_party_chat(target_party_id: String, sender: String, realm: String, msg: String) -> void:
	var pm := get_node_or_null("/root/PartyManager")
	var my_party_id: String = str(pm.get("party_id")) if pm and pm.get("party_id") != null else ""
	if my_party_id.is_empty() or my_party_id != target_party_id:
		return
	var safe_msg := msg.replace("[", "(").replace("]", ")")
	var line := "[color=#4deeea][Tổ Đội][/color] [color=#a8e6cf][%s][/color] [b]%s:[/b] %s" % [realm, sender, safe_msg]
	_append_formatted_line(line)
	chat_message_received.emit(int(Channel.PARTY), sender, safe_msg)

func _dispatch_nearby_chat(sender: String, realm: String, msg: String, pos: Vector2, scene_path: String) -> void:
	if _is_online_enet_client():
		rpc_id(1, "rpc_server_route_chat", int(Channel.NEARBY), "", msg, pos, scene_path)
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		rpc("receive_nearby_chat", sender, realm, msg, pos, scene_path)
	else:
		receive_nearby_chat(sender, realm, msg, pos, scene_path)

@rpc("any_peer", "call_local", "reliable")
func receive_nearby_chat(sender: String, realm: String, msg: String, sender_pos: Vector2, scene_path: String) -> void:
	var cur_scene := get_tree().current_scene
	if not cur_scene or cur_scene.scene_file_path != scene_path:
		return

	var local_player := _get_local_player()
	if is_instance_valid(local_player):
		var local_pos_2d := Vector2.ZERO
		if local_player is Node3D:
			var p3: Vector3 = (local_player as Node3D).global_position
			local_pos_2d = Vector2(p3.x, p3.z)
		elif local_player is Node2D:
			local_pos_2d = (local_player as Node2D).global_position
		if local_pos_2d.distance_to(sender_pos) > NEARBY_RADIUS_3D:
			return
		if sender == Global.player_name or local_pos_2d.distance_to(sender_pos) < 1.5:
			spawn_overhead_bubble(local_player, msg)
		else:
			# Hiện bong bóng chat 3D ngay trên đầu RemotePlayer3D người nói!
			for rp in get_tree().get_nodes_in_group("remote_player"):
				if is_instance_valid(rp) and str(rp.get("player_name")) == sender:
					spawn_overhead_bubble(rp, msg)
					break

	var safe_msg := msg.replace("[", "(").replace("]", ")")
	var line := "[color=#73ff8c][Khu Vực][/color] [color=#a8e6cf][%s][/color] [b]%s:[/b] %s" % [realm, sender, safe_msg]
	_append_formatted_line(line)
	chat_message_received.emit(int(Channel.NEARBY), sender, safe_msg)
	_trigger_nearby_npc_reply(sender_pos, msg)

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_route_chat(channel_id: int, target_key: String, raw_msg: String, sender_pos: Vector2, scene_path: String) -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not bool(nm.get("is_server")):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var connected: Dictionary = nm.get("connected_players")
	if not connected.has(sender_id):
		return
	var msg: String = raw_msg.strip_edges().substr(0, 120)
	if msg.is_empty():
		return
	var s_info: Dictionary = connected[sender_id]
	var real_sender: String = str(s_info.get("name", "Đạo Hữu"))
	var real_realm: String = str(s_info.get("realm", "Luyện Khí"))

	if channel_id == int(Channel.WORLD):
		var now_ms: int = Time.get_ticks_msec()
		var last_ms: int = int(s_info.get("last_chat_ms", 0))
		if now_ms - last_ms < 1500:
			return
		s_info["last_chat_ms"] = now_ms
		for pid in connected.keys():
			rpc_id(int(pid), "rpc_client_receive_chat", channel_id, "", real_sender, real_realm, msg, sender_pos, scene_path)
	elif channel_id == int(Channel.PARTY):
		var party_id: String = str(nm.call("_get_peer_party_id", sender_id)) if nm.has_method("_get_peer_party_id") else ""
		var parties: Dictionary = nm.get("active_parties")
		if party_id.is_empty() or not parties.has(party_id):
			return
		for m_id in parties[party_id]["members"]:
			rpc_id(int(m_id), "rpc_client_receive_chat", channel_id, party_id, real_sender, real_realm, msg, sender_pos, scene_path)
	elif channel_id == int(Channel.WHISPER):
		var target_pid: int = int(nm.call("_find_peer_by_player_name", target_key)) if nm.has_method("_find_peer_by_player_name") else -1
		rpc_id(sender_id, "rpc_client_receive_chat", channel_id, target_key, real_sender, real_realm, msg, sender_pos, scene_path)
		if target_pid > 0 and target_pid != sender_id:
			rpc_id(target_pid, "rpc_client_receive_chat", channel_id, target_key, real_sender, real_realm, msg, sender_pos, scene_path)
	else:
		var s_ch: String = str(s_info.get("channel", ""))
		for pid in connected.keys():
			if str(connected[pid].get("channel", "")) == s_ch:
				rpc_id(int(pid), "rpc_client_receive_chat", channel_id, target_key, real_sender, real_realm, msg, sender_pos, scene_path)

@rpc("authority", "call_remote", "reliable")
func rpc_client_receive_chat(channel_id: int, target_key: String, sender: String, realm: String, msg: String, sender_pos: Vector2, scene_path: String) -> void:
	match channel_id:
		int(Channel.WORLD):
			receive_world_chat(sender, realm, msg)
		int(Channel.PARTY):
			receive_party_chat(target_key, sender, realm, msg)
		int(Channel.GUILD):
			receive_guild_chat(target_key, sender, realm, msg)
		int(Channel.WHISPER):
			receive_whisper_chat(sender, target_key, msg)
		int(Channel.NEARBY):
			receive_nearby_chat(sender, realm, msg, sender_pos, scene_path)

func announce_world_event(text: String) -> void:
	var line := "[color=#ff5959][Thiên Địa Dị Tượng][/color] [color=#ffe066]%s[/color]" % text
	_append_formatted_line(line)

func add_system_message(text: String) -> void:
	_append_formatted_line("[color=#8ceeff][Hệ Thống] %s[/color]" % text)

func _append_formatted_line(bbcode_line: String) -> void:
	if not is_instance_valid(chat_log):
		return
	chat_log.append_text(bbcode_line + "\n")
	if chat_log.get_paragraph_count() > MAX_MESSAGES:
		chat_log.remove_paragraph(0)

	var rx := RegEx.new()
	rx.compile("\\[/?[^\\]]+\\]")
	_last_preview_plain = rx.sub(bbcode_line, "", true).strip_edges()
	if is_instance_valid(latest_preview_lbl):
		latest_preview_lbl.text = "💬 " + _last_preview_plain

	if is_chat_hidden and is_instance_valid(btn_toggle_chat):
		unread_count += 1
		btn_toggle_chat.text = "▲ (%d)" % unread_count
		btn_toggle_chat.modulate = Color(1.0, 0.88, 0.38)

func spawn_overhead_bubble(target_node: Node, text: String) -> void:
	if not is_instance_valid(target_node):
		return
	if target_node is Node3D:
		var old_3d := target_node.get_node_or_null("ChatBubble3D")
		if old_3d:
			old_3d.queue_free()
		var lbl3d := Label3D.new()
		lbl3d.name = "ChatBubble3D"
		lbl3d.text = text
		lbl3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl3d.position = Vector3(0, 2.85, 0)
		lbl3d.font_size = 20
		lbl3d.outline_size = 6
		lbl3d.modulate = Color(1.0, 0.96, 0.85)
		lbl3d.outline_modulate = Color.BLACK
		target_node.add_child(lbl3d)
		var tw3 := lbl3d.create_tween()
		tw3.tween_interval(3.0)
		tw3.tween_property(lbl3d, "modulate:a", 0.0, 0.6)
		tw3.tween_callback(lbl3d.queue_free)
		return
	var old_bubble := target_node.get_node_or_null("ChatBubble")
	if old_bubble:
		old_bubble.queue_free()

	var bubble := PanelContainer.new()
	bubble.name = "ChatBubble"
	bubble.z_index = 500
	bubble.position = Vector2(-95, -305)
	bubble.custom_minimum_size = Vector2(190, 0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.16, 0.26, 0.94)
	sb.border_color = Color(0.95, 0.78, 0.35, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(7)
	bubble.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	bubble.add_child(lbl)

	target_node.add_child(bubble)

	var tw := bubble.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(bubble, "modulate:a", 0.0, 0.6)
	tw.tween_callback(bubble.queue_free)

func _trigger_nearby_npc_reply(player_pos: Vector2, msg: String) -> void:
	for npc in get_tree().get_nodes_in_group("npc"):
		if is_instance_valid(npc):
			var npc_pos_2d := Vector2.ZERO
			if npc is Node3D:
				var n3: Vector3 = (npc as Node3D).global_position
				npc_pos_2d = Vector2(n3.x, n3.z)
			elif npc is Node2D:
				npc_pos_2d = (npc as Node2D).global_position
			if npc_pos_2d.distance_to(player_pos) <= 12.0:
				var reply := "Đa tạ đạo hữu ghé thăm, chúc đạo hữu tiên lộ thuận buồm xuôi gió!"
				if "mua" in msg.to_lower() or "bán" in msg.to_lower():
					reply = "Đạo hữu cần trao đổi vật phẩm gì cứ mở quầy xem thử!"
				spawn_overhead_bubble(npc, reply)
				var npc_name: String = str(npc.get("npc_name")) if npc.get("npc_name") != null else "Tu Sĩ Bản Địa"
				_append_formatted_line("[color=#73ff8c][Khu Vực][/color] [b]%s:[/b] %s" % [npc_name, reply])
				break

func _get_local_player() -> Node:
	var players := get_tree().get_nodes_in_group("player")
	return players[0] if players.size() > 0 else null