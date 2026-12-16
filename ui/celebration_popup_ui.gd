class_name CelebrationPopupUI
extends CanvasLayer

# ==============================================================================
# GIAO DIỆN THÔNG BÁO VINH DANH & PHẦN THƯỞNG (LÔI ĐÀI 2 CHẾ ĐỘ & THU PHỤC THÚ CƯỠI)
# - Hiển thị nổi bật, rõ ràng từng phần quà / vật phẩm / tiền tệ khi vượt ải
#   Tháp 42 Tầng (PvE) hoặc Đấu Pháp Đài Top 100 (PvP).
# - Hiển thị chi tiết Linh Thú vừa thu phục / nâng cấp từ Vương Thú kèm chỉ số
#   và nút Cưỡi Ngay.
# ==============================================================================

var panel: PanelContainer = null

static func _attach_popup_to_tree(popup: CelebrationPopupUI) -> void:
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return
	var tree := ml as SceneTree
	var parent: Node = tree.current_scene if is_instance_valid(tree.current_scene) else tree.root
	if not is_instance_valid(parent):
		return
	# Xóa popup cùng loại cũ nếu đang mở để tránh chồng chéo
	for c in parent.get_children():
		if c is CelebrationPopupUI:
			c.queue_free()
	parent.add_child(popup)
	var glob := tree.root.get_node_or_null("/root/Global")
	if glob and glob.has_method("bring_ui_to_front"):
		glob.call("bring_ui_to_front", popup)

static func show_loi_dai_victory(payload: Dictionary) -> CelebrationPopupUI:
	var popup := CelebrationPopupUI.new()
	popup.name = "LoiDaiVictoryPopup"
	_attach_popup_to_tree(popup)
	popup._build_loi_dai_victory(payload)
	return popup

static func show_mount_captured(mount_res: Dictionary, king_name: String, realm_tier: String) -> CelebrationPopupUI:
	var popup := CelebrationPopupUI.new()
	popup.name = "MountCapturedPopup"
	_attach_popup_to_tree(popup)
	popup._build_mount_captured(mount_res, king_name, realm_tier)
	return popup

static func show_world_boss_victory(payload: Dictionary) -> CelebrationPopupUI:
	var popup := CelebrationPopupUI.new()
	popup.name = "WorldBossVictoryPopup"
	_attach_popup_to_tree(popup)
	popup._build_world_boss_victory(payload)
	return popup

func _ready() -> void:
	layer = 92

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_popup()
		get_viewport().set_input_as_handled()

func _close_popup() -> void:
	queue_free()

func _make_base_window(win_size: Vector2, border_col: Color) -> VBoxContainer:
	panel = PanelContainer.new()
	panel.name = "CelebrationPanel"
	add_child(panel)
	UITheme.apply_ancient_window(panel, win_size)
	UITheme.ensure_modal_backdrop(self, panel)
	Global.register_focusable_ui(self, panel)

	var outer_style := UITheme.make_xianxia_panel_style(border_col, UITheme.BG_INK_DARK, 3, 10, 16)
	panel.add_theme_stylebox_override("panel", outer_style)
	UITheme.decorate_xianxia_panel(panel, border_col, 16.0, true)

	var vb := VBoxContainer.new()
	vb.name = "ContentVBox"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	return vb

func _add_reward_row(parent_vb: VBoxContainer, icon_tex: Texture2D, title_txt: String, sub_txt: String, accent_col: Color) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(accent_col, 1))
	parent_vb.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	if icon_tex != null:
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(36, 36)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture = icon_tex
		hb.add_child(icon_rect)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hb.add_child(info)

	var lbl_t := Label.new()
	lbl_t.text = title_txt
	lbl_t.add_theme_font_size_override("font_size", 13)
	lbl_t.add_theme_color_override("font_color", accent_col)
	lbl_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_t.custom_minimum_size = Vector2(220, 0)
	info.add_child(lbl_t)

	if not sub_txt.is_empty():
		var lbl_s := Label.new()
		lbl_s.text = sub_txt
		lbl_s.add_theme_font_size_override("font_size", 11)
		lbl_s.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
		lbl_s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_s.custom_minimum_size = Vector2(220, 0)
		info.add_child(lbl_s)

func _build_loi_dai_victory(payload: Dictionary) -> void:
	var mode: String = str(payload.get("mode", "pve"))
	var is_pvp: bool = (mode == "pvp")
	var accent := Color(0.40, 0.96, 0.85) if is_pvp else UITheme.GOLD_BRIGHT
	var vb := _make_base_window(Vector2(540, 410), accent)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", accent)
	if is_pvp:
		title.text = "👑 CHIẾN THẮNG ĐẤU PHÁP ĐÀI TOP 100 👑"
	else:
		var sid: int = int(payload.get("stage_id", 1))
		var tag: String = "VƯỢT LẦN ĐẦU" if bool(payload.get("is_first_clear", false)) else "ĐÁNH LẠI THÀNH CÔNG"
		title.text = "✦ CHIẾN THẮNG LÔI ĐÀI — TẦNG %d (%s) ✦" % [sid, tag]
	hdr.add_child(title)

	var btn_x := Button.new()
	UITheme.apply_close_button(btn_x)
	btn_x.pressed.connect(_close_popup)
	hdr.add_child(btn_x)
	vb.add_child(UITheme.make_header_divider(accent))

	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(440, 0)
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	if is_pvp:
		var old_r: int = int(payload.get("old_rank", 100))
		var new_r: int = int(payload.get("new_rank", 100))
		var opp_name: String = str(payload.get("opponent_name", "Cao Thủ Lôi Đài"))
		var snap: Dictionary = payload.get("snapshot", {})
		sub.text = "Đã đánh bại %s · Thứ hạng: #%d → #%d\nPhân thân trấn đài đã lưu: HP %d · ATK %d · DEF %d" % [
			opp_name, old_r, new_r,
			int(snap.get("snapshot_max_hp", 0)), int(snap.get("snapshot_atk", 0)), int(snap.get("snapshot_def", 0))
		]
	else:
		sub.text = "%s — Thủ đài: %s (%s)" % [
			str(payload.get("floor_name", "Tháp Lôi Đài")),
			str(payload.get("opponent_name", "Thủ Đài")),
			str(payload.get("realm_text", ""))
		]
	vb.add_child(sub)

	var reward_hdr := Label.new()
	reward_hdr.text = "🎁 PHẦN QUÀ & VẬT PHẨM ĐÃ NHẬN:"
	reward_hdr.add_theme_font_size_override("font_size", 12)
	reward_hdr.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	vb.add_child(reward_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var r_vb := VBoxContainer.new()
	r_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_vb.add_theme_constant_override("separation", 6)
	scroll.add_child(r_vb)

	# 1. Tiền tệ Linh Thạch
	var stones: int = int(payload.get("stones", 0))
	var stone_q: String = str(payload.get("stone_quality", "Hạ phẩm"))
	if stones > 0:
		var st_item := VatPham.create_spirit_stone(stone_q, stones, "", true)
		_add_reward_row(
			r_vb,
			VatPham.get_item_texture(st_item),
			"+%d %s Linh Thạch (Khóa)" % [stones, stone_q],
			"Đã chuyển trực tiếp vào túi trữ vật.",
			Global.get_quality_color(stone_q)
		)

	# 2. Tu Vi (EXP) & Danh Vọng PvP
	var exp_gain: int = int(payload.get("exp_gain", 0))
	if exp_gain > 0:
		_add_reward_row(
			r_vb,
			null,
			"✨ +%d Tu Vi (EXP)" % exp_gain,
			"Đã cộng trực tiếp vào tiến độ đột phá cảnh giới.",
			Color(0.55, 0.96, 0.72)
		)

	if is_pvp:
		var pts_gain: int = int(payload.get("pvp_points_gain", 0))
		var daily_st: int = int(payload.get("daily_stones", 0))
		_add_reward_row(
			r_vb,
			null,
			"🏆 +%d Danh Vọng PvP (Tổng: %d)" % [pts_gain, Global.pvp_points],
			"Bổng lộc hàng ngày Hạng #%d: +%d %s Linh Thạch/ngày." % [int(payload.get("new_rank", 100)), daily_st, stone_q],
			Color(1.0, 0.86, 0.36)
		)

	# 3. Các vật phẩm thưởng thêm (Đan Dược vĩnh viễn / Công Pháp / Trang Bị)
	var extra_items: Array = payload.get("items", [])
	for it in extra_items:
		if it is Dictionary and not (it as Dictionary).is_empty():
			var d: Dictionary = it as Dictionary
			var q: String = str(d.get("quality", "Hạ phẩm"))
			_add_reward_row(
				r_vb,
				VatPham.get_item_texture(d),
				"【%s】 %s" % [q, VatPham.get_display_name(d)],
				str(d.get("stat_label", d.get("description", "Vật phẩm thưởng Lôi Đài"))),
				Global.get_quality_color(q)
			)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	vb.add_child(foot)

	var btn_open_arena := Button.new()
	btn_open_arena.text = "🏆 Mở Đấu Pháp Đài" if is_pvp else "⚔ Tiếp Tục Lôi Đài"
	btn_open_arena.custom_minimum_size = Vector2(180, 38)
	btn_open_arena.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_open_arena, false, Color(0.45, 0.92, 1.0))
	btn_open_arena.pressed.connect(func():
		var sc := get_tree().current_scene if get_tree() else null
		var ld_ui := sc.find_child("LoiDaiUI", true, false) if sc else null
		if ld_ui == null and get_tree():
			for n in get_tree().root.get_children():
				if n is LoiDaiUI:
					ld_ui = n
					break
		_close_popup()
		if is_instance_valid(ld_ui):
			ld_ui.set("current_tab", "pvp" if is_pvp else "pve")
			if ld_ui.has_method("open_ui"):
				ld_ui.call("open_ui")
	)
	foot.add_child(btn_open_arena)

	var btn_ok := Button.new()
	btn_ok.text = "✓ Nhận & Đóng"
	btn_ok.custom_minimum_size = Vector2(160, 38)
	btn_ok.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_ok, true, accent)
	btn_ok.pressed.connect(_close_popup)
	foot.add_child(btn_ok)
	UITheme.fit_centered_window(panel, Vector2(540, 410), 0.90, 0.86)

func _build_mount_captured(mount_res: Dictionary, king_name: String, realm_tier: String) -> void:
	var mount_id: String = str(mount_res.get("mount_id", ""))
	var m_name: String = str(mount_res.get("name", mount_id))
	var m_lv: int = maxi(1, int(mount_res.get("level", 1)))
	var is_new: bool = bool(mount_res.get("is_new", false))
	var can_fly: bool = bool(mount_res.get("can_fly", false))
	var accent := Color(1.0, 0.86, 0.28) if is_new else Color(0.42, 0.95, 1.0)
	var vb := _make_base_window(Vector2(520, 390), accent)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", accent)
	title.text = "🐉 THU PHỤC THÚ CƯỠI THÀNH CÔNG! 🐉" if is_new else "✦ ĐỘT PHÁ TINH HỒN THÚ CƯỠI! ✦"
	hdr.add_child(title)

	var btn_x := Button.new()
	UITheme.apply_close_button(btn_x)
	btn_x.pressed.connect(_close_popup)
	hdr.add_child(btn_x)
	vb.add_child(UITheme.make_header_divider(accent))

	var src_lbl := Label.new()
	src_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	src_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	src_lbl.custom_minimum_size = Vector2(440, 0)
	src_lbl.add_theme_font_size_override("font_size", 12)
	src_lbl.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0))
	var source_title := king_name if not king_name.is_empty() else "Yêu Vương Bí Cảnh"
	src_lbl.text = "Nguồn thu phục: %s [%s]" % [source_title, realm_tier]
	vb.add_child(src_lbl)

	var m_scroll := ScrollContainer.new()
	m_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(m_scroll)
	vb.add_child(m_scroll)

	var m_vb := VBoxContainer.new()
	m_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_vb.add_theme_constant_override("separation", 8)
	m_scroll.add_child(m_vb)

	var stats: Dictionary = BiCanhConfig.get_mount_stat_bonuses(mount_id, m_lv, Global.active_realm_suppression)
	var spd_mult: float = Global.get_mount_speed_bonus(mount_id)
	var fly_txt: String = "✦ Có thể Phi Hành & Không Chiến" if can_fly else "🐾 Linh Thú Chạy Bộ Mặt Đất"
	var state_txt: String = "Trạng thái: Đã mở khóa vĩnh viễn trong Kho Thú Cưỡi — Sẵn sàng triệu hồi cưỡi ngay!" if is_new else ("Trạng thái: Đã tăng lên Cấp %d / %d — Toàn bộ chỉ số khi cưỡi đã được nâng cấp!" % [m_lv, Global.MAX_MOUNT_LEVEL])

	_add_reward_row(
		m_vb,
		null,
		"🐎 %s  (Cấp %d / %d · %s)" % [m_name, m_lv, Global.MAX_MOUNT_LEVEL, realm_tier],
		"%s\n%s" % [fly_txt, state_txt],
		accent
	)

	_add_reward_row(
		m_vb,
		null,
		"⚡ Chỉ Số Cộng Thêm Khi Cưỡi:",
		"+%d HP  |  +%d MP  |  +%d ATK  |  +%d DEF  |  +%d Tốc Chạy  (Hệ số tốc độ x%.2f)" % [
			int(stats.get("hp", 0)), int(stats.get("mp", 0)), int(stats.get("atk", 0)),
			int(stats.get("def", 0)), int(stats.get("speed", 0)), spd_mult
		],
		Color(0.45, 0.96, 0.72)
	)

	var tip := Label.new()
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
	tip.text = "💡 Bạn có thể bấm [Cưỡi Ngay] bên dưới hoặc mở bảng Thú Cưỡi trên HUD để đổi/nâng cấp bất kỳ lúc nào."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(440, 0)
	vb.add_child(tip)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	vb.add_child(foot)

	var btn_ride := Button.new()
	btn_ride.text = "🐎 Cưỡi Ngay"
	btn_ride.custom_minimum_size = Vector2(170, 38)
	btn_ride.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_ride, true, Color(0.38, 0.96, 0.68))
	btn_ride.pressed.connect(func():
		Global.active_mount_id = mount_id
		var players := get_tree().get_nodes_in_group("player") if get_tree() else []
		if not players.is_empty():
			var pl := players[0]
			if pl.has_method("mount_beast"):
				pl.call("mount_beast", mount_id, false)
			if pl.has_method("save_data_to_global"):
				pl.call("save_data_to_global", true)
		GameSFX.play("rune", -2.0)
		_close_popup()
	)
	foot.add_child(btn_ride)

	var btn_ok := Button.new()
	btn_ok.text = "✓ Đóng"
	btn_ok.custom_minimum_size = Vector2(140, 38)
	btn_ok.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_ok, false, accent)
	btn_ok.pressed.connect(_close_popup)
	foot.add_child(btn_ok)
	UITheme.fit_centered_window(panel, Vector2(520, 390), 0.90, 0.86)

func _build_world_boss_victory(payload: Dictionary) -> void:
	var accent := Color(1.0, 0.62, 0.24)
	var vb := _make_base_window(Vector2(540, 390), accent)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", accent)
	title.text = "🔥 TRẢM SÁT BOSS THẾ GIỚI THÀNH CÔNG! 🔥"
	hdr.add_child(title)

	var btn_x := Button.new()
	UITheme.apply_close_button(btn_x)
	btn_x.pressed.connect(_close_popup)
	hdr.add_child(btn_x)
	vb.add_child(UITheme.make_header_divider(accent))

	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(440, 0)
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	sub.text = "%s [%s] — Thứ hạng sát thương của bạn: Hạng #%d" % [
		str(payload.get("boss_title", "Boss Thế Giới")),
		str(payload.get("realm_tier", "Hạ Giới")),
		maxi(1, int(payload.get("rank", 1)))
	]
	vb.add_child(sub)

	var b_scroll := ScrollContainer.new()
	b_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(b_scroll)
	vb.add_child(b_scroll)

	var b_vb := VBoxContainer.new()
	b_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_vb.add_theme_constant_override("separation", 8)
	b_scroll.add_child(b_vb)

	var exp_gain: int = int(payload.get("exp_reward", 0))
	var stones: int = int(payload.get("stone_reward", 0))
	_add_reward_row(
		b_vb,
		null,
		"✨ Tu Vi & Linh Thạch Thưởng Hạng",
		"+%d Tu Vi  |  +%d Thượng phẩm Linh Thạch" % [exp_gain, stones],
		Color(1.0, 0.88, 0.36)
	)

	var eq: Dictionary = payload.get("equip_reward", {})
	if not eq.is_empty():
		var eq_q: String = str(eq.get("quality", "Thượng phẩm"))
		var eq_chk: Dictionary = VatPham.can_class_equip(eq, Global.selected_class)
		var note: String = str(eq.get("stat_label", ""))
		if not bool(eq_chk.get("ok", true)):
			note += "\n(Lệch hệ phái — có thể giữ trong túi để bán Phường Thị hoặc đăng Đấu Giá!)"
		_add_reward_row(
			b_vb,
			null,
			"⚔ Trang Bị Thưởng: %s [%s]" % [str(eq.get("name", "Pháp Bảo")), eq_q],
			note,
			Global.get_quality_color(eq_q)
		)

	var tip := Label.new()
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(440, 0)
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color(0.80, 0.88, 0.96))
	tip.text = "💡 Nhớ nhặt vật phẩm/Nguyên Liệu Boss rơi trên đất để dùng tại Luyện Đan [R], Luyện Khí [T], Luyện Trận [Y]!"
	vb.add_child(tip)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(foot)

	var btn_ok := Button.new()
	btn_ok.text = "✓ Đã Nhận Thưởng"
	btn_ok.custom_minimum_size = Vector2(180, 38)
	btn_ok.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_ok, true, accent)
	btn_ok.pressed.connect(_close_popup)
	foot.add_child(btn_ok)
	UITheme.fit_centered_window(panel, Vector2(540, 390), 0.90, 0.86)
