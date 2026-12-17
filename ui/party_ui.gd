extends CanvasLayer

var panel: PanelContainer
var member_list_vbox: VBoxContainer
var status_label: Label
var toggle_btn: Button
var title_label: Label
var create_btn: Button
var recruit_btn: Button
var leave_btn: Button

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
	if is_instance_valid(toggle_btn):
		toggle_btn.text = _lt("PUI_TOGGLE_BTN", "✦ Tổ Đội")
	if is_instance_valid(title_label):
		title_label.text = _lt("PUI_TITLE", "✦ TỔ ĐỘI TU LUYỆN (Tối đa 4)")
	if is_instance_valid(create_btn):
		create_btn.text = _lt("PUI_BTN_CREATE", "Tạo Đội")
	if is_instance_valid(recruit_btn):
		recruit_btn.text = _lt("PUI_BTN_RECRUIT", "+ Đạo Hữu")
	if is_instance_valid(leave_btn):
		leave_btn.text = _lt("PUI_BTN_LEAVE", "Rời Đội")

func _on_language_changed(_lang: String) -> void:
	_apply_static_localized_labels()
	var pm := get_node_or_null("/root/PartyManager")
	if pm:
		_refresh_party_list(pm.members)

func _ready() -> void:
	layer = 41
	_build_ui()
	Global.register_focusable_ui(self, panel)
	
	var pm := get_node_or_null("/root/PartyManager")
	if pm:
		pm.party_updated.connect(_refresh_party_list)
		pm.party_message.connect(_on_party_message)
		_refresh_party_list(pm.members)
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func _unhandled_input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5:
			toggle_party_ui()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and panel and panel.visible:
			panel.visible = false
			get_viewport().set_input_as_handled()

func toggle_party_ui() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		Global.bring_ui_to_front(self)
		if get_node_or_null("/root/GameSFX"):
			GameSFX.play("equip", -7.0)
		var pm := get_node_or_null("/root/PartyManager")
		if pm:
			_refresh_party_list(pm.members)

func _build_ui() -> void:
	toggle_btn = get_node_or_null("ToggleBtn") as Button
	if not toggle_btn:
		toggle_btn = Button.new()
		toggle_btn.name = "ToggleBtn"
		add_child(toggle_btn)
	toggle_btn.text = _lt("PUI_TOGGLE_BTN", "✦ Tổ Đội")
	toggle_btn.position = Vector2(12, 104)
	toggle_btn.custom_minimum_size = Vector2(106, 32)
	toggle_btn.focus_mode = Control.FOCUS_NONE
	toggle_btn.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	toggle_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	_apply_gold_button_style(toggle_btn, false)
	toggle_btn.pressed.connect(toggle_party_ui)

	panel = get_node_or_null("PartyPanel") as PanelContainer
	if not panel:
		panel = PanelContainer.new()
		panel.name = "PartyPanel"
		add_child(panel)
	panel.visible = false
	UITheme.apply_ancient_window(panel, Vector2(440, 320))
	UITheme.ensure_modal_backdrop(self, panel, func(): panel.visible = false)

	var main_vbox := panel.get_node_or_null("MainVBox") as VBoxContainer
	if not main_vbox:
		main_vbox = VBoxContainer.new()
		main_vbox.name = "MainVBox"
		panel.add_child(main_vbox)
	main_vbox.add_theme_constant_override("separation", 8)

	var header_hbox := main_vbox.get_node_or_null("HeaderHBox") as HBoxContainer
	if not header_hbox:
		header_hbox = HBoxContainer.new()
		header_hbox.name = "HeaderHBox"
		main_vbox.add_child(header_hbox)

	var title := header_hbox.get_node_or_null("Title") as Label
	if not title:
		title = Label.new()
		title.name = "Title"
		header_hbox.add_child(title)
	title_label = title
	title.text = _lt("PUI_TITLE", "✦ TỔ ĐỘI TU LUYỆN (Tối đa 4)")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)

	var close_btn := header_hbox.get_node_or_null("CloseBtn") as Button
	if not close_btn:
		close_btn = Button.new()
		close_btn.name = "CloseBtn"
		header_hbox.add_child(close_btn)
	UITheme.apply_close_button(close_btn)
	close_btn.pressed.connect(func(): panel.visible = false)
	if not main_vbox.get_node_or_null("XianxiaHeaderDivider"):
		main_vbox.add_child(UITheme.make_header_divider())

	var member_scroll := main_vbox.get_node_or_null("MemberScroll") as ScrollContainer
	if not member_scroll:
		member_scroll = ScrollContainer.new()
		member_scroll.name = "MemberScroll"
		member_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		member_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		UITheme.style_scroll_container(member_scroll)
		main_vbox.add_child(member_scroll)

	member_list_vbox = member_scroll.get_node_or_null("MemberListVBox") as VBoxContainer
	if not member_list_vbox:
		member_list_vbox = VBoxContainer.new()
		member_list_vbox.name = "MemberListVBox"
		member_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		member_scroll.add_child(member_list_vbox)
	member_list_vbox.add_theme_constant_override("separation", 6)

	status_label = main_vbox.get_node_or_null("StatusLabel") as Label
	if not status_label:
		status_label = Label.new()
		status_label.name = "StatusLabel"
		main_vbox.add_child(status_label)
	status_label.text = _lt("PUI_NO_PARTY", "Chưa gia nhập tổ đội nào.")
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(360, 0)
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))

	var btn_hbox := main_vbox.get_node_or_null("BtnHBox") as HBoxContainer
	if not btn_hbox:
		btn_hbox = HBoxContainer.new()
		btn_hbox.name = "BtnHBox"
		main_vbox.add_child(btn_hbox)
	btn_hbox.add_theme_constant_override("separation", 6)

	create_btn = btn_hbox.get_node_or_null("CreateBtn") as Button
	if not create_btn:
		create_btn = Button.new()
		create_btn.name = "CreateBtn"
		btn_hbox.add_child(create_btn)
	create_btn.text = _lt("PUI_BTN_CREATE", "Tạo Đội")
	create_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_btn.focus_mode = Control.FOCUS_NONE
	create_btn.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(create_btn, true)
	create_btn.pressed.connect(func():
		var pm := get_node_or_null("/root/PartyManager")
		if pm: pm.create_party()
	)

	recruit_btn = btn_hbox.get_node_or_null("RecruitBtn") as Button
	if not recruit_btn:
		recruit_btn = Button.new()
		recruit_btn.name = "RecruitBtn"
		btn_hbox.add_child(recruit_btn)
	recruit_btn.text = _lt("PUI_BTN_RECRUIT", "+ Đạo Hữu")
	recruit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recruit_btn.focus_mode = Control.FOCUS_NONE
	recruit_btn.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(recruit_btn, false)
	recruit_btn.pressed.connect(func():
		var pm := get_node_or_null("/root/PartyManager")
		if pm: pm.invite_or_recruit_companion()
	)

	leave_btn = btn_hbox.get_node_or_null("LeaveBtn") as Button
	if not leave_btn:
		leave_btn = Button.new()
		leave_btn.name = "LeaveBtn"
		btn_hbox.add_child(leave_btn)
	leave_btn.text = _lt("PUI_BTN_LEAVE", "Rời Đội")
	leave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_btn.focus_mode = Control.FOCUS_NONE
	leave_btn.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(leave_btn, false)
	leave_btn.pressed.connect(func():
		var pm := get_node_or_null("/root/PartyManager")
		if pm: pm.leave_party()
	)

func _refresh_party_list(members: Array) -> void:
	for child in member_list_vbox.get_children():
		child.queue_free()

	var pm := get_node_or_null("/root/PartyManager")
	if members.is_empty():
		status_label.text = _lt("PUI_EMPTY_HINT", "Chưa có tổ đội. Bấm 'Tạo Đội' hoặc '+ Đạo Hữu'.")
		status_label.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
		return

	var exp_bonus := int(round((pm.get_party_exp_multiplier() - 1.0) * 100)) if pm else 0
	var atk_bonus := int(round((pm.get_party_atk_multiplier() - 1.0) * 100)) if pm else 0
	status_label.text = _lt("PUI_BUFF_LINE", "Hiệu ứng đội: +{0}% Tu Vi | +{1}% Công Kích", [exp_bonus, atk_bonus])
	status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))

	var is_lead: bool = pm.is_leader() if pm else false
	var lead_id: int = int(pm.get("leader_id")) if pm else 0

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.11, 0.18, 0.95)
	bar_bg.set_corner_radius_all(3)

	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.28, 0.82, 0.45, 0.95)
	bar_fill.set_corner_radius_all(3)

	for m in members:
		var card := PanelContainer.new()
		var card_st := StyleBoxFlat.new()
		card_st.bg_color = Color(0.14, 0.20, 0.31, 0.90)
		card_st.border_color = Color(0.85, 0.68, 0.28, 0.70)
		card_st.set_border_width_all(1)
		card_st.set_corner_radius_all(5)
		card_st.set_content_margin_all(6)
		card.add_theme_stylebox_override("panel", card_st)
		member_list_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		row.add_child(info_vbox)

		var m_id := int(m.get("id", 0))
		var crown := "★ " if m_id == lead_id else "• "
		var name_lbl := Label.new()
		name_lbl.text = "%s%s [%s]" % [crown, _ltx(str(m.get("name", "Đạo Hữu"))), _ltx(str(m.get("class", "")))]
		name_lbl.add_theme_font_size_override("font_size", 12)
		if m_id == lead_id:
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
		info_vbox.add_child(name_lbl)

		var hp_bar := ProgressBar.new()
		hp_bar.custom_minimum_size = Vector2(0, 8)
		hp_bar.show_percentage = false
		hp_bar.add_theme_stylebox_override("background", bar_bg)
		hp_bar.add_theme_stylebox_override("fill", bar_fill)
		hp_bar.max_value = max(1, int(m.get("max_hp", 100)))
		hp_bar.value = int(m.get("hp", 100))
		info_vbox.add_child(hp_bar)

		if is_lead and m_id != lead_id:
			var kick_btn := Button.new()
			kick_btn.text = _lt("PUI_BTN_KICK", "Đuổi")
			kick_btn.focus_mode = Control.FOCUS_NONE
			kick_btn.add_theme_font_size_override("font_size", 10)
			_apply_gold_button_style(kick_btn, false)
			kick_btn.pressed.connect(func():
				if pm: pm.kick_member(m_id)
			)
			row.add_child(kick_btn)

func _on_party_message(msg: String, color: Color) -> void:
	status_label.text = _ltx(msg)
	status_label.add_theme_color_override("font_color", color)