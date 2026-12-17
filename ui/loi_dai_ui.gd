extends CanvasLayer
class_name LoiDaiUI

var panel: PanelContainer = null
var header_info_label: Label = null
var stage_list_vbox: VBoxContainer = null
var current_tab: String = "pve" # "pve" hoặc "pvp"
var filter_boss_only: bool = false
var show_full_top100: bool = false

var btn_tab_pve: Button = null
var btn_tab_pvp: Button = null
var btn_action_aux: Button = null
var title_label: Label = null
var is_open: bool = false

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
	if is_instance_valid(title_label):
		title_label.text = _lt("LDUI_TITLE", "✦ LÔI ĐÀI LUẬN KIẾM ✦")
	if is_instance_valid(btn_tab_pve):
		btn_tab_pve.text = _lt("LDUI_TAB_PVE", "Tháp 42 Tầng (PvE)")
	if is_instance_valid(btn_tab_pvp):
		btn_tab_pvp.text = _lt("LDUI_TAB_PVP", "Đấu Pháp Đài (PvP)")

func _on_language_changed(_lang: String) -> void:
	_apply_static_localized_labels()
	if is_open:
		refresh_list()

func _ready() -> void:
	layer = 56
	_build_ui()
	panel.visible = false
	Global.register_focusable_ui(self, panel)
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func _build_ui() -> void:
	panel = get_node_or_null("LoiDaiPanel") as PanelContainer
	if not panel:
		panel = PanelContainer.new()
		panel.name = "LoiDaiPanel"
		add_child(panel)

	UITheme.apply_ancient_window(panel, Vector2(740, 500))
	UITheme.ensure_modal_backdrop(self, panel)

	var root_vbox := panel.get_node_or_null("RootVBox") as VBoxContainer
	if not root_vbox:
		root_vbox = VBoxContainer.new()
		root_vbox.name = "RootVBox"
		panel.add_child(root_vbox)
	root_vbox.add_theme_constant_override("separation", 8)

	var top_bar := root_vbox.get_node_or_null("TopBar") as HBoxContainer
	if not top_bar:
		top_bar = HBoxContainer.new()
		top_bar.name = "TopBar"
		root_vbox.add_child(top_bar)
	top_bar.add_theme_constant_override("separation", 8)

	var title := top_bar.get_node_or_null("Title") as Label
	if not title:
		title = Label.new()
		title.name = "Title"
		top_bar.add_child(title)
	title_label = title
	title.text = _lt("LDUI_TITLE", "✦ LÔI ĐÀI LUẬN KIẾM ✦")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))

	btn_tab_pve = top_bar.get_node_or_null("BtnTabPvE") as Button
	if not btn_tab_pve:
		btn_tab_pve = Button.new()
		btn_tab_pve.name = "BtnTabPvE"
		top_bar.add_child(btn_tab_pve)
	var th: float = 40.0 if UITheme.is_mobile() else 34.0
	btn_tab_pve.text = _lt("LDUI_TAB_PVE", "Tháp 42 Tầng (PvE)")
	btn_tab_pve.custom_minimum_size = Vector2(130, th)
	btn_tab_pve.focus_mode = Control.FOCUS_NONE
	btn_tab_pve.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	_apply_gold_button_style(btn_tab_pve, false)
	btn_tab_pve.pressed.connect(func(): _switch_tab("pve"))

	btn_tab_pvp = top_bar.get_node_or_null("BtnTabPvP") as Button
	if not btn_tab_pvp:
		btn_tab_pvp = Button.new()
		btn_tab_pvp.name = "BtnTabPvP"
		top_bar.add_child(btn_tab_pvp)
	btn_tab_pvp.text = _lt("LDUI_TAB_PVP", "Đấu Pháp Đài (PvP)")
	btn_tab_pvp.custom_minimum_size = Vector2(130, th)
	btn_tab_pvp.focus_mode = Control.FOCUS_NONE
	btn_tab_pvp.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	_apply_gold_button_style(btn_tab_pvp, false)
	btn_tab_pvp.pressed.connect(func(): _switch_tab("pvp"))

	btn_action_aux = top_bar.get_node_or_null("BtnActionAux") as Button
	if not btn_action_aux:
		btn_action_aux = Button.new()
		btn_action_aux.name = "BtnActionAux"
		top_bar.add_child(btn_action_aux)
	btn_action_aux.text = _lt("LDUI_FILTER_ALL", "Lọc: Tất Cả (42)")
	btn_action_aux.custom_minimum_size = Vector2(124, th)
	btn_action_aux.focus_mode = Control.FOCUS_NONE
	btn_action_aux.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	_apply_gold_button_style(btn_action_aux, false)
	btn_action_aux.pressed.connect(_on_aux_button_pressed)

	var btn_close := top_bar.get_node_or_null("BtnClose") as Button
	if not btn_close:
		btn_close = Button.new()
		btn_close.name = "BtnClose"
		top_bar.add_child(btn_close)
	UITheme.apply_close_button(btn_close)
	btn_close.pressed.connect(close_ui)
	if not root_vbox.get_node_or_null("XianxiaHeaderDivider"):
		root_vbox.add_child(UITheme.make_header_divider())

	header_info_label = root_vbox.get_node_or_null("HeaderInfoLabel") as Label
	if not header_info_label:
		header_info_label = Label.new()
		header_info_label.name = "HeaderInfoLabel"
		root_vbox.add_child(header_info_label)
	header_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header_info_label.add_theme_font_size_override("font_size", 12)
	header_info_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))

	var scroll := root_vbox.get_node_or_null("Scroll") as ScrollContainer
	if not scroll:
		scroll = ScrollContainer.new()
		scroll.name = "Scroll"
		root_vbox.add_child(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	stage_list_vbox = scroll.get_node_or_null("StageListVBox") as VBoxContainer
	if not stage_list_vbox:
		stage_list_vbox = VBoxContainer.new()
		stage_list_vbox.name = "StageListVBox"
		scroll.add_child(stage_list_vbox)
	stage_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_list_vbox.add_theme_constant_override("separation", 6)

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if is_open and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_ui()
			get_viewport().set_input_as_handled()

func open_ui() -> void:
	var gate: Dictionary = LoiDaiManager.can_enter_arena()
	if not bool(gate.get("ok", false)):
		GameSFX.play("cancel", -5.0)
		var pls := get_tree().get_nodes_in_group("player")
		if not pls.is_empty() and pls[0].has_method("show_floating_text"):
			pls[0].call("show_floating_text", (pls[0] as Node3D).global_position + Vector3(0, 2.2, 0), _ltx(str(gate.get("reason", _lt("LDUI_LOCK_KIMDAN", "Cần đạt Kim Đan Kỳ để mở Lôi Đài!")))), Color(1.0, 0.58, 0.32))
		return
	is_open = true
	panel.visible = true
	Global.bring_ui_to_front(self)
	GameSFX.play("equip", -6.0)
	_apply_static_localized_labels()
	refresh_list()

func close_ui() -> void:
	is_open = false
	panel.visible = false

func _switch_tab(tab_name: String) -> void:
	current_tab = tab_name
	GameSFX.play("equip", -7.0)
	refresh_list()

func _on_aux_button_pressed() -> void:
	var mgr := _get_manager()
	if current_tab == "pve":
		filter_boss_only = not filter_boss_only
	else:
		if mgr:
			mgr.refresh_pvp_opponents()
	GameSFX.play("equip", -7.0)
	refresh_list()

func _get_manager() -> LoiDaiManager:
	var nodes := get_tree().get_nodes_in_group("loi_dai_manager")
	return nodes[0] as LoiDaiManager if not nodes.is_empty() else null

func refresh_list() -> void:
	for c in stage_list_vbox.get_children():
		c.queue_free()

	btn_tab_pve.modulate = Color(1.0, 0.85, 0.25) if current_tab == "pve" else Color.WHITE
	btn_tab_pvp.modulate = Color(0.45, 0.95, 1.0) if current_tab == "pvp" else Color.WHITE

	var mgr := _get_manager()
	if not mgr:
		header_info_label.text = _lt("LDUI_NO_ARENA", "Chưa tìm thấy Lôi Đài trong khu vực này.")
		return

	if current_tab == "pve":
		btn_action_aux.text = _lt("LDUI_FILTER_PEAK", "Lọc: Đỉnh Phong (14)") if filter_boss_only else _lt("LDUI_FILTER_ALL", "Lọc: Tất Cả (42)")
		_render_pve_list(mgr)
	else:
		btn_action_aux.text = _lt("LDUI_BTN_NEW_OPP", "Tìm Đối Thủ Mới")
		_render_pvp_list(mgr)

func _render_pve_list(mgr: LoiDaiManager) -> void:
	var cleared: int = mgr.get_highest_cleared()
	var attempts: int = mgr.get_daily_attempts()
	header_info_label.text = _lt("LDUI_TOWER_BAR", "Tháp Thí Luyện: Đã vượt {0} / 42 Tầng  |  Lượt đánh lại hôm nay: {1}/3  |  Vượt lần đầu không tốn lượt", [cleared, attempts])

	for st in mgr.stages:
		var sid: int = int(st["id"])
		var perm: Dictionary = st.get("perm_item", {})
		if filter_boss_only and perm.is_empty():
			continue

		var preview: Dictionary = mgr.get_stage_reward_preview(st)
		var q_color: Color = Global.get_quality_color(preview["quality"])
		var is_cleared: bool = sid <= cleared
		var is_unlocked: bool = sid <= cleared + 1

		var card := PanelContainer.new()
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.16, 0.23, 0.36, 0.94) if not perm.is_empty() else Color(0.14, 0.20, 0.31, 0.92)
		card_style.border_color = q_color if not perm.is_empty() else Color(0.85, 0.68, 0.28, 0.78)
		card_style.set_border_width_all(1 if perm.is_empty() else 2)
		card_style.set_corner_radius_all(6)
		card_style.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", card_style)
		stage_list_vbox.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		hbox.add_child(info_vbox)

		var lbl_title := Label.new()
		var status_tag: String = _lt("LDUI_TAG_DONE", " [ĐÃ VƯỢT]") if is_cleared else (_lt("LDUI_TAG_TARGET", " [MỤC TIÊU]") if is_unlocked else _lt("LDUI_TAG_LOCKED", " [KHÓA]"))
		lbl_title.text = _lt("LDUI_FLOOR_ROW", "{0} — Thủ đài: {1} ({2}){3}", [_ltx(str(st["floor_name"])), _ltx(str(st["name"])), _ltx(str(st["realm_text"])), status_tag])
		lbl_title.add_theme_font_size_override("font_size", 13)
		lbl_title.modulate = Color(1.0, 0.88, 0.38) if not perm.is_empty() else Color.WHITE
		info_vbox.add_child(lbl_title)

		var lbl_first := Label.new()
		lbl_first.text = _ltx(str(preview["first_clear_text"]))
		lbl_first.add_theme_font_size_override("font_size", 11)
		lbl_first.modulate = q_color
		info_vbox.add_child(lbl_first)

		var lbl_repeat := Label.new()
		lbl_repeat.text = _ltx(str(preview["repeat_clear_text"]))
		lbl_repeat.add_theme_font_size_override("font_size", 11)
		lbl_repeat.modulate = Color(0.80, 0.86, 0.94)
		info_vbox.add_child(lbl_repeat)

		var btn_fight := Button.new()
		btn_fight.custom_minimum_size = Vector2(110, 42)
		btn_fight.add_theme_font_size_override("font_size", 11)
		_apply_gold_button_style(btn_fight, is_unlocked and not is_cleared)
		if mgr.is_match_running:
			btn_fight.text = _lt("LDUI_BTN_FIGHTING", "Đang Đấu...")
			btn_fight.disabled = true
		elif not is_unlocked:
			btn_fight.text = _lt("LDUI_BTN_LOCKED", "Chưa Mở")
			btn_fight.disabled = true
		elif is_cleared:
			btn_fight.text = _lt("LDUI_BTN_REFIGHT", "Đánh Lại\n({0} lượt)", [attempts])
			btn_fight.disabled = (attempts <= 0)
		else:
			btn_fight.text = _lt("LDUI_BTN_CHALLENGE", "Khiêu Chiến")
			btn_fight.modulate = Color(0.45, 1.0, 0.55)

		btn_fight.pressed.connect(func():
			close_ui()
			mgr.start_challenge(sid)
		)
		hbox.add_child(btn_fight)

func _render_pvp_list(mgr: LoiDaiManager) -> void:
	var my_rank: int = clampi(Global.pvp_top_rank, 1, 100)
	var my_reward: Dictionary = Global.get_top100_rank_reward(my_rank)
	header_info_label.text = _lt("LDUI_PVP_BAR", "Đấu Pháp Đài Top 100 — {0} ({1} Danh Vọng) | Thưởng thắng: +{2} {3} LT | Lộc ngày: +{4} LT | {5} Thắng - {6} Bại", [
		_ltx(str(my_reward["title"])), Global.pvp_points, int(my_reward["match_stones"]), _ltx(str(my_reward["quality"])),
		int(my_reward["daily_stones"]), Global.pvp_wins, Global.pvp_losses
	])

	# Thanh công cụ Top 100: Nhận Bổng Lộc Hạng Hiện Tại & Chuyển đổi Xem Toàn Bộ BXH Top 100 (Thưởng tăng dần 100 -> 1)
	var top100_bar := PanelContainer.new()
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.18, 0.14, 0.28, 0.95)
	bar_style.border_color = Color(1.0, 0.82, 0.28, 0.9)
	bar_style.set_border_width_all(1)
	bar_style.set_corner_radius_all(6)
	bar_style.set_content_margin_all(8)
	top100_bar.add_theme_stylebox_override("panel", bar_style)
	stage_list_vbox.add_child(top100_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.add_theme_constant_override("separation", 10)
	top100_bar.add_child(bar_hbox)

	var r100: Dictionary = Global.get_top100_rank_reward(100)
	var r50: Dictionary = Global.get_top100_rank_reward(50)
	var r10: Dictionary = Global.get_top100_rank_reward(10)
	var r1: Dictionary = Global.get_top100_rank_reward(1)
	var tier_summary := Label.new()
	tier_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_summary.text = _lt("LDUI_TOP100_TIER_SUM", "📈 Thưởng Linh Thạch Tăng Dần Top 100 (Lộc ngày x1.5):\n#100: +{0} {1} -> #50: +{2} {3} -> #10: +{4} {5} -> #1: +{6} {7}", [
		int(r100["match_stones"]), _ltx(str(r100["quality"])),
		int(r50["match_stones"]), _ltx(str(r50["quality"])),
		int(r10["match_stones"]), _ltx(str(r10["quality"])),
		int(r1["match_stones"]), _ltx(str(r1["quality"]))
	])
	tier_summary.add_theme_font_size_override("font_size", 11)
	tier_summary.modulate = Color(1.0, 0.90, 0.45)
	bar_hbox.add_child(tier_summary)

	var btn_claim_daily := Button.new()
	btn_claim_daily.custom_minimum_size = Vector2(165, 36)
	btn_claim_daily.add_theme_font_size_override("font_size", 11)
	var can_claim: bool = mgr.can_claim_daily_top100_reward()
	btn_claim_daily.text = _lt("LDUI_CLAIM_DAILY_BTN", "🎁 Nhận Lộc Hạng #{0}\n(+{1} {2} LT)", [my_rank, int(my_reward["daily_stones"]), _ltx(str(my_reward["quality"]))]) if can_claim else _lt("LDUI_CLAIMED_DAILY_BTN", "✓ Đã Nhận Lộc Hôm Nay")
	btn_claim_daily.disabled = not can_claim
	_apply_gold_button_style(btn_claim_daily, can_claim)
	btn_claim_daily.pressed.connect(func():
		var res: Dictionary = mgr.claim_daily_top100_reward()
		header_info_label.text = _ltx(str(res.get("msg", "")))
		refresh_list()
	)
	bar_hbox.add_child(btn_claim_daily)

	var btn_toggle_100 := Button.new()
	btn_toggle_100.custom_minimum_size = Vector2(145, 36)
	btn_toggle_100.add_theme_font_size_override("font_size", 11)
	btn_toggle_100.text = _lt("LDUI_BTN_6_OPP", "⚔ Xem 6 Đối Thủ Leo Hạng") if show_full_top100 else _lt("LDUI_BTN_FULL_100", "🏆 BXH Top 100 (1->100)")
	_apply_gold_button_style(btn_toggle_100, false)
	btn_toggle_100.pressed.connect(func():
		show_full_top100 = not show_full_top100
		refresh_list()
	)
	bar_hbox.add_child(btn_toggle_100)

	var display_list: Array = mgr.top100_leaderboard if show_full_top100 else mgr.pvp_opponents
	for i in range(display_list.size()):
		var opp: Dictionary = display_list[i]
		var opp_rank: int = int(opp.get("top_rank", 100 - i))
		var q_color: Color = Global.get_quality_color(str(opp["reward_quality"]))
		var is_my_rank: bool = (opp_rank == my_rank)

		var card := PanelContainer.new()
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.22, 0.18, 0.10, 0.95) if opp_rank <= 3 else (Color(0.16, 0.25, 0.22, 0.95) if is_my_rank else Color(0.14, 0.20, 0.31, 0.92))
		card_style.border_color = Color(1.0, 0.85, 0.25, 0.95) if opp_rank <= 10 else Color(0.85, 0.68, 0.28, 0.85)
		card_style.set_border_width_all(2 if opp_rank <= 3 or is_my_rank else 1)
		card_style.set_corner_radius_all(6)
		card_style.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", card_style)
		stage_list_vbox.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		hbox.add_child(info_vbox)

		var lbl_title := Label.new()
		var is_snap: bool = bool(opp.get("is_player_snapshot", false))
		var my_tag: String = _lt("LDUI_TAG_HOLDER", "  👑 [ĐÀI CHỦ TRẤN ĐÀI]") if is_snap else (_lt("LDUI_TAG_CUR_RANK", "  ★ [HẠNG HIỆN TẠI]") if is_my_rank else "")
		var display_cls: String = str(opp.get("character_class", opp.get("class", "Kiếm Tu")))
		lbl_title.text = _lt("LDUI_PVP_CARD_TITLE", "[Hạng #{0} / 100] {1} — Hệ: {2} | Cảnh giới: {3}{4}", [opp_rank, _ltx(str(opp["name"])), _ltx(display_cls), _ltx(str(opp["realm_text"])), my_tag])
		lbl_title.add_theme_font_size_override("font_size", 13)
		lbl_title.modulate = Color(0.35, 1.0, 0.75) if is_snap else (Color(1.0, 0.88, 0.35) if opp_rank <= 3 else Color(0.55, 0.95, 1.0))
		info_vbox.add_child(lbl_title)

		if is_snap and int(opp.get("snapshot_max_hp", 0)) > 0:
			var lbl_snap := Label.new()
			lbl_snap.text = _lt("LDUI_SNAP_STATS", "⚡ Chỉ số lưu giữ lúc thắng đài: HP {0}  |  ATK {1}  |  DEF {2}  |  Tốc Đánh {3}", [
				int(opp.get("snapshot_max_hp", 0)), int(opp.get("snapshot_atk", 0)),
				int(opp.get("snapshot_def", 0)), "%.2f" % float(opp.get("snapshot_atk_speed", 1.0))
			])
			lbl_snap.add_theme_font_size_override("font_size", 11)
			lbl_snap.modulate = Color(1.0, 0.86, 0.38)
			info_vbox.add_child(lbl_snap)

		var lbl_rank := Label.new()
		var daily_st: int = int(opp.get("daily_stone_reward", int(opp["stone_reward"]) * 2))
		lbl_rank.text = _lt("LDUI_PVP_CARD_REWARD", "{0}  |  Thắng chiếm Hạng #{1}: +{2} Linh Thạch [{3}]  |  Lộc Hạng #{4}: +{5} LT/ngày", [
			_ltx(str(opp["floor_name"])), opp_rank, int(opp["stone_reward"]), _ltx(str(opp["reward_quality"])), opp_rank, daily_st
		])
		lbl_rank.add_theme_font_size_override("font_size", 11)
		lbl_rank.modulate = q_color
		info_vbox.add_child(lbl_rank)

		var btn_duel := Button.new()
		btn_duel.custom_minimum_size = Vector2(115, 40)
		var btn_label: String = _lt("LDUI_BTN_SPAR", "Luận Kiếm")
		if mgr.is_match_running:
			btn_label = _lt("LDUI_BTN_FIGHTING", "Đang Đấu...")
		elif is_snap and is_my_rank:
			btn_label = _lt("LDUI_BTN_FIGHT_CLONE", "Đấu Phân Thân\nHạng #{0}", [opp_rank])
		elif opp_rank < my_rank:
			btn_label = _lt("LDUI_BTN_CLAIM_RANK", "Luận Kiếm\nChiếm #{0}", [opp_rank])
		btn_duel.text = btn_label
		btn_duel.add_theme_font_size_override("font_size", 11)
		_apply_gold_button_style(btn_duel, opp_rank < my_rank)
		btn_duel.modulate = Color(1.0, 0.88, 0.38)
		btn_duel.disabled = mgr.is_match_running
		var idx := i
		var target_r := opp_rank
		btn_duel.pressed.connect(func():
			close_ui()
			if show_full_top100:
				mgr.start_top100_rank_challenge(target_r)
			else:
				mgr.start_pvp_challenge(idx)
		)
		hbox.add_child(btn_duel)