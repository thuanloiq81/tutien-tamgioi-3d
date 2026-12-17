class_name NpcDialogueUI
extends CanvasLayer

# ==============================================================================
# CỬA SỔ ĐÀM ĐẠO TIÊN HIỆP (HỖ TRỢ CẢ 9 NPC CHỨC NĂNG + 9 NPC SINH HOẠT + ĐẠO HỮU AI)
# - Giao diện Cổ Phong UITheme v3 (Huyền Mặc Đêm – Viền Lưu Kim – Nhấn Bích Ngọc)
# - 4 nút chủ đề xoay vòng thông minh + Ô nhập văn bản tự do tiếng Việt
# - Nút "✦ Mở Chức Năng" đi thẳng vào Lò Đan / Rèn / Phường Thị / Đấu Giá / Lôi Đài...
# ==============================================================================

var _panel: PanelContainer = null
var _title_lbl: Label = null
var _role_lbl: Label = null
var _log_rtl: RichTextLabel = null
var _topic_grid: GridContainer = null
var _input_line: LineEdit = null
var _btn_send: Button = null
var _btn_func: Button = null

var _current_persona_id: String = "tan_tu"
var _current_npc_name: String = "Đạo Hữu"
var _current_npc_ref: Node = null
var _func_callback: Callable = Callable()
var _turn_idx: int = 0
var is_open: bool = false

func _lt(key: String, args: Array = []) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		return str(loc.call("t", key, args))
	return key

func _ltx(text: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _on_language_changed(_lang: String = "") -> void:
	if is_instance_valid(_input_line):
		_input_line.placeholder_text = _lt("NPCD_INPUT_PH")
	if is_instance_valid(_btn_send):
		_btn_send.text = _ltx("💬 Gửi")
	if is_open:
		_rebuild_topic_buttons()

func _ready() -> void:
	layer = 64
	_build_ui()
	_panel.visible = false
	Global.register_focusable_ui(self, _panel)
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "NpcDialoguePanel"
	add_child(_panel)
	var is_mob: bool = UITheme.is_mobile()
	UITheme.apply_ancient_window(_panel, Vector2(680, 470) if not is_mob else Vector2(640, 440))
	UITheme.ensure_modal_backdrop(self, _panel, close_dialogue)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)

	# Header
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	top.add_child(title_box)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	title_box.add_child(_title_lbl)

	_role_lbl = Label.new()
	_role_lbl.add_theme_font_size_override("font_size", 11)
	_role_lbl.add_theme_color_override("font_color", UITheme.JADE_ACCENT)
	title_box.add_child(_role_lbl)

	_btn_func = Button.new()
	_btn_func.text = _ltx("✦ Mở Chức Năng")
	_btn_func.custom_minimum_size = Vector2(138, 36)
	_btn_func.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(_btn_func, true, UITheme.JADE_ACCENT)
	_btn_func.pressed.connect(_on_func_pressed)
	top.add_child(_btn_func)

	var btn_close := Button.new()
	UITheme.apply_close_button(btn_close)
	btn_close.pressed.connect(close_dialogue)
	top.add_child(btn_close)

	vb.add_child(UITheme.make_header_divider())

	# Khung hội thoại cuộn được
	var log_frame := PanelContainer.new()
	log_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lfs := StyleBoxFlat.new()
	lfs.bg_color = Color(0.04, 0.07, 0.12, 0.86)
	lfs.border_color = Color(0.82, 0.68, 0.30, 0.45)
	lfs.set_border_width_all(1)
	lfs.set_corner_radius_all(8)
	lfs.set_content_margin_all(10)
	log_frame.add_theme_stylebox_override("panel", lfs)
	vb.add_child(log_frame)

	_log_rtl = RichTextLabel.new()
	_log_rtl.bbcode_enabled = true
	_log_rtl.scroll_following = true
	_log_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_rtl.add_theme_font_size_override("normal_font_size", 13)
	_log_rtl.add_theme_color_override("default_color", Color(0.92, 0.96, 1.0))
	log_frame.add_child(_log_rtl)

	# 4 Nút chủ đề thông minh xoay vòng mỗi lượt
	_topic_grid = GridContainer.new()
	_topic_grid.columns = 2
	_topic_grid.add_theme_constant_override("h_separation", 8)
	_topic_grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(_topic_grid)

	# Ô nhập tự do trò chuyện cùng NPC
	var in_hb := HBoxContainer.new()
	in_hb.add_theme_constant_override("separation", 8)
	vb.add_child(in_hb)

	_input_line = LineEdit.new()
	_input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_line.custom_minimum_size = Vector2(0, 38)
	_input_line.placeholder_text = _lt("NPCD_INPUT_PH")
	UITheme.apply_input_style(_input_line, UITheme.GOLD_BRIGHT)
	_input_line.text_submitted.connect(_on_free_text_submitted)
	in_hb.add_child(_input_line)

	_btn_send = Button.new()
	_btn_send.text = _ltx("💬 Gửi")
	_btn_send.custom_minimum_size = Vector2(90, 38)
	_btn_send.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(_btn_send, true)
	_btn_send.pressed.connect(func(): _on_free_text_submitted(_input_line.text))
	in_hb.add_child(_btn_send)

func open_for_npc(persona_id: String, npc_display_name: String = "", npc_title_str: String = "", npc_node: Node = null, func_btn_label: String = "", func_cb: Callable = Callable()) -> void:
	_current_persona_id = persona_id
	_current_npc_ref = npc_node
	_func_callback = func_cb
	_turn_idx = 0

	var p_data: Dictionary = NpcDialogueEngine.get_persona(persona_id)
	_current_npc_name = _ltx(npc_display_name) if not npc_display_name.is_empty() else _ltx(str(p_data.get("name", "Đạo Hữu")))
	var role_txt: String = _ltx(npc_title_str) if not npc_title_str.is_empty() else _ltx(str(p_data.get("role", "Tu Sĩ Tiên Thành")))
	var style_txt: String = _ltx(str(p_data.get("style", _lt("NPCD_STYLE_DEF"))))

	_title_lbl.text = "✦ %s ✦" % _current_npc_name
	_role_lbl.text = _lt("NPCD_ROLE_STYLE", [role_txt, style_txt])

	var has_func: bool = _func_callback.is_valid()
	_btn_func.visible = has_func
	if has_func:
		_btn_func.text = _ltx(func_btn_label) if not func_btn_label.is_empty() else _ltx("✦ Mở Chức Năng")

	_log_rtl.clear()
	var greeting: String = NpcDialogueEngine.generate_reply(persona_id, "greet", true)
	_append_npc_line(greeting)
	_rebuild_topic_buttons()

	is_open = true
	_panel.visible = true
	Global.bring_ui_to_front(self)
	GameSFX.play("equip", -6.0)

func close_dialogue() -> void:
	is_open = false
	if is_instance_valid(_panel):
		_panel.visible = false
	GameSFX.play("click", -8.0)

func _on_func_pressed() -> void:
	var cb := _func_callback
	close_dialogue()
	if cb.is_valid():
		cb.call()

func _append_player_line(text: String) -> void:
	var pname: String = Global.player_name if not Global.player_name.is_empty() else "Đạo Hữu"
	_log_rtl.append_text("[color=#66ffcc][b]%s:[/b][/color] %s\n" % [pname, text])

func _append_npc_line(text: String) -> void:
	_log_rtl.append_text("[color=#ffd54f][b]%s:[/b][/color] %s\n\n" % [_current_npc_name, text])
	if is_instance_valid(_current_npc_ref):
		var cs := get_node_or_null("/root/ChatSystem")
		if cs and cs.has_method("spawn_overhead_bubble"):
			var short_b: String = text.substr(0, 68) + ("..." if text.length() > 68 else "")
			cs.call("spawn_overhead_bubble", _current_npc_ref, short_b)

func _rebuild_topic_buttons() -> void:
	for c in _topic_grid.get_children():
		c.queue_free()
	var choices := NpcDialogueEngine.get_rotating_topic_choices(_current_persona_id, _turn_idx)
	for ch in choices:
		var tid: String = str(ch["id"])
		var lbl: String = str(ch["label"])
		var b := Button.new()
		b.text = lbl
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_gold_button(b, false)
		b.pressed.connect(func(): _on_topic_clicked(tid, lbl))
		_topic_grid.add_child(b)

func _on_topic_clicked(topic_id: String, label_txt: String) -> void:
	_turn_idx += 1
	_append_player_line(label_txt)
	var reply: String = NpcDialogueEngine.generate_reply(_current_persona_id, topic_id, false)
	_append_npc_line(reply)
	_rebuild_topic_buttons()
	GameSFX.play("click", -6.0)

func _on_free_text_submitted(raw_txt: String) -> void:
	var msg: String = raw_txt.strip_edges()
	if msg.is_empty():
		return
	_input_line.text = ""
	_turn_idx += 1
	_append_player_line(msg)
	var reply: String = NpcDialogueEngine.generate_reply(_current_persona_id, msg, true)
	_append_npc_line(reply)
	_rebuild_topic_buttons()
	GameSFX.play("click", -6.0)

func _input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_dialogue()
		get_viewport().set_input_as_handled()

static func open_global_dialogue(scene: Node, persona_id: String, npc_display_name: String = "", npc_title_str: String = "", npc_node: Node = null, func_btn_label: String = "", func_cb: Callable = Callable()) -> NpcDialogueUI:
	if not is_instance_valid(scene):
		return null
	var ui := scene.get_node_or_null("NpcDialogueUI") as NpcDialogueUI
	if not is_instance_valid(ui):
		ui = NpcDialogueUI.new()
		ui.name = "NpcDialogueUI"
		scene.add_child(ui)
	ui.open_for_npc(persona_id, npc_display_name, npc_title_str, npc_node, func_btn_label, func_cb)
	return ui
