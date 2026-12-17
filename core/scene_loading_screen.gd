extends CanvasLayer
## ==============================================================================
## MÀN HÌNH TẢI BẢN ĐỒ BẤT ĐỒNG BỘ (SceneLoader — UITheme v4 Cổ Phong)
## - Nạp map mượt bằng ResourceLoader.load_threaded_request (0 đơ màn hình Mobile!)
## - Hiển thị tranh nền Tiên Cảnh tương ứng điểm đến (Tiên Thành / Đại Đảo Tam Giới)
## - Thanh tiến độ Lưu Kim 0% -> 100% + Mẹo tu tiên ngẫu nhiên 3 ngôn ngữ (vi/en/zh_TW)
## - Tự động tương thích 100% với chế độ headless QA / dedicated_server.
## ==============================================================================

const TIPS_KEYS: Array[String] = [
	"LOAD_TIP_1", "LOAD_TIP_2", "LOAD_TIP_3",
	"LOAD_TIP_4", "LOAD_TIP_5", "LOAD_TIP_6"
]

const TIPS_FALLBACK: Dictionary = {
	"LOAD_TIP_1": "Mẹo: Tọa thiền tại Tụ Linh Đài giữa Quảng Trường Tiên Thành nhận x2 tốc độ Tu Vi!",
	"LOAD_TIP_2": "Mẹo: Đạt Trúc Cơ Kỳ mở Ngự Khí Phi Hành — nhớ giữ MP để tránh rơi từ trên cao!",
	"LOAD_TIP_3": "Mẹo: Mặc đủ 3 món cùng bộ (Nón + Y Phục + Giày) sẽ hóa thân toàn bộ Giáp Thần 3D!",
	"LOAD_TIP_4": "Mẹo: Dùng 1 Chủ Dược + 2 Phụ Dược cùng phẩm khi Luyện Đan đạt tỷ lệ thành đan 100%!",
	"LOAD_TIP_5": "Mẹo: Săn đủ 12 Yêu Vương Trấn Góc trên 3 Đại Đảo để quy tụ 12 Mảnh Thiên Đạo vĩnh viễn!",
	"LOAD_TIP_6": "Mẹo: Thần Thú Bay Tiên Giới (Kỳ Lân, Ứng Long, Cùng Kỳ, Chu Tước) bay hoàn toàn 0 tốn MP!"
}

var _root: Control = null
var _bg_rect: TextureRect = null
var _title_lbl: Label = null
var _pct_lbl: Label = null
var _tip_lbl: Label = null
var _prog_bar: ProgressBar = null

var _is_loading: bool = false
var _target_path: String = ""
var _display_progress: float = 0.0
var _real_progress: float = 0.0
var _min_show_elapsed: float = 0.0
var _loaded_packed: PackedScene = null
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_build_ui()
	visible = false
	set_process(false)

func _lt(key: String, fallback: String = "", args: Array = []) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		var r: String = str(loc.call("t", key, args))
		if r != key:
			return r
	var out: String = fallback if not fallback.is_empty() else key
	for i in range(args.size()):
		out = out.replace("{%d}" % i, str(args[i]))
	return out

func _ltx(text: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "LoadingRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dark_fill := ColorRect.new()
	dark_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark_fill.color = Color(0.03, 0.05, 0.08, 1.0)
	_root.add_child(dark_fill)

	_bg_rect = TextureRect.new()
	_bg_rect.name = "LoadingArtBackdrop"
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.modulate = Color(0.86, 0.88, 0.92, 1.0)
	_root.add_child(_bg_rect)

	# Lớp mờ chân trang giúp thanh tiến độ & chữ mẹo tu tiên luôn cực kỳ dễ đọc
	var bottom_panel := PanelContainer.new()
	bottom_panel.name = "LoadingFooterCard"
	bottom_panel.anchor_left = 0.08
	bottom_panel.anchor_right = 0.92
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_top = -152.0
	bottom_panel.offset_bottom = -20.0
	bottom_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(22, 14, Color(1.0, 1.0, 1.0, 0.94)))
	_root.add_child(bottom_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	bottom_panel.add_child(vb)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 8)
	vb.add_child(hdr_hb)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.text = "✦ Đang mở Truyền Tống Trận..."
	_title_lbl.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
	_title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	hdr_hb.add_child(_title_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_lbl.custom_minimum_size = Vector2(64, 0)
	_pct_lbl.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
	_pct_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.64))
	hdr_hb.add_child(_pct_lbl)

	_prog_bar = ProgressBar.new()
	_prog_bar.custom_minimum_size = Vector2(0, 16)
	_prog_bar.min_value = 0.0
	_prog_bar.max_value = 100.0
	_prog_bar.value = 0.0
	_prog_bar.show_percentage = false
	_prog_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(Color(0.04, 0.06, 0.09, 0.95), UITheme.GOLD_ANTIQUE, 7, 2, 1, 1))
	_prog_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.EXP_GOLD, UITheme.GOLD_BRIGHT, 6, 0, 0, 0))
	vb.add_child(_prog_bar)

	_tip_lbl = Label.new()
	_tip_lbl.text = TIPS_FALLBACK["LOAD_TIP_1"]
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	_tip_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	vb.add_child(_tip_lbl)

func _pick_backdrop_for_scene(scene_path: String) -> Texture2D:
	var p_low: String = scene_path.to_lower()
	var tex_path: String = UITheme.TEX_BG_LOGIN_SPLASH
	if "dai_dao" in p_low:
		tex_path = UITheme.TEX_BG_WORLD_MAP if ("ha_gioi" in p_low or "thuong_gioi" in p_low) else UITheme.TEX_BG_CHAR_SANCTUARY
	var t := UITheme.load_ui_tex(tex_path)
	if t == null:
		t = UITheme.load_ui_tex(UITheme.TEX_BG_WORLD_MAP)
	return t

func _resolve_scene_label(scene_path: String) -> String:
	var p_low: String = scene_path.to_lower()
	if "tien_thanh" in p_low:
		return _ltx("Tiên Thành")
	if "ha_gioi" in p_low:
		return _ltx("Đại Đảo Hạ Giới")
	if "thuong_gioi" in p_low:
		return _ltx("Đại Đảo Thượng Giới")
	if "tien_gioi" in p_low:
		return _ltx("Đại Đảo Tiên Giới")
	return _ltx("Tam Giới")

func change_scene_async(scene_path: String, dest_label: String = "") -> void:
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return
	# Headless QA / Dedicated Server: chuyển thẳng không giữ khung Loading
	if OS.has_feature("dedicated_server") or DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(scene_path)
		return
	if _is_loading:
		return

	_is_loading = true
	_target_path = scene_path
	_display_progress = 6.0
	_real_progress = 0.0
	_min_show_elapsed = 0.0
	_loaded_packed = null

	if is_instance_valid(_bg_rect):
		_bg_rect.texture = _pick_backdrop_for_scene(scene_path)
	var d_name: String = _ltx(dest_label) if not dest_label.is_empty() else _resolve_scene_label(scene_path)
	if is_instance_valid(_title_lbl):
		_title_lbl.text = _lt("LOAD_TRAVELING_TO", "✦ Đang truyền tống tới: {0}", [d_name])
	var tip_k: String = TIPS_KEYS[_rng.randi() % TIPS_KEYS.size()]
	if is_instance_valid(_tip_lbl):
		_tip_lbl.text = _lt(tip_k, str(TIPS_FALLBACK.get(tip_k, "")))
	if is_instance_valid(_prog_bar):
		_prog_bar.value = _display_progress
	if is_instance_valid(_pct_lbl):
		_pct_lbl.text = "%d%%" % int(round(_display_progress))

	visible = true
	var err := ResourceLoader.load_threaded_request(scene_path, "PackedScene", true)
	if err != OK:
		_is_loading = false
		visible = false
		get_tree().change_scene_to_file(scene_path)
		return
	set_process(true)

func _process(delta: float) -> void:
	if not _is_loading:
		set_process(false)
		return
	_min_show_elapsed += delta
	var prog_arr: Array = []
	var st := ResourceLoader.load_threaded_get_status(_target_path, prog_arr)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if prog_arr.size() > 0:
			_real_progress = clampf(float(prog_arr[0]) * 100.0, 0.0, 96.0)
	elif st == ResourceLoader.THREAD_LOAD_LOADED:
		_real_progress = 100.0
		if _loaded_packed == null:
			_loaded_packed = ResourceLoader.load_threaded_get(_target_path) as PackedScene
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_is_loading = false
		visible = false
		set_process(false)
		get_tree().change_scene_to_file(_target_path)
		return

	# Trượt thanh tiến độ mượt mà để người chơi luôn nhìn rõ tiến độ nạp map
	var target_vis: float = maxf(_real_progress, minf(88.0, _display_progress + delta * 55.0))
	_display_progress = move_toward(_display_progress, target_vis, delta * 140.0)
	if is_instance_valid(_prog_bar):
		_prog_bar.value = _display_progress
	if is_instance_valid(_pct_lbl):
		_pct_lbl.text = "%d%%" % int(round(_display_progress))

	if _loaded_packed != null and _display_progress >= 99.5 and _min_show_elapsed >= 0.35:
		var packed_to_go: PackedScene = _loaded_packed
		_loaded_packed = null
		_is_loading = false
		set_process(false)
		get_tree().change_scene_to_packed(packed_to_go)
		get_tree().create_timer(0.18).timeout.connect(func():
			if not _is_loading:
				visible = false
		, CONNECT_ONE_SHOT)
