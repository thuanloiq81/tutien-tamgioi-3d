extends Node

# ==============================================================================
# HỆ THỐNG ĐA NGÔN NGỮ QUỐC TẾ CHUẨN XIANXIA (vi / en / zh_TW)
# - Đọc trực tiếp file chuẩn res://localization/translations.csv (keys,vi,en,zh_TW)
# - Hỗ trợ cả khóa định danh Loc.t("UI_START_GAME", args) lẫn tự động dịch
#   toàn bộ UI / tên vật phẩm / cảnh giới / NPC / Vương Thú qua Loc.tx(vi_text)
# - Tự động cấu hình Font Fallback (Latin Extended Việt + CJK Phồn thể zh_TW)
#   chống lỗi ô vuông □ trên Windows & Android
# - Tự động bảo vệ tràn khung (Text Overflow) khi Tiếng Anh dài hơn 15–30%
# ==============================================================================

signal language_changed(lang_code: String)

const CSV_PATH: String = "res://localization/translations.csv"
const LANG_CFG_PATH: String = "user://language_settings.cfg"
const SUPPORTED_LANGS: Array[String] = ["vi", "en", "zh_TW"]
const LANG_LABELS: Dictionary = {
	"vi": "Tiếng Việt",
	"en": "English",
	"zh_TW": "繁體中文"
}

var current_lang: String = "vi"
var _entries: Dictionary = {}        # key -> {"vi": ..., "en": ..., "zh_TW": ...}
var _vi_to_key: Dictionary = {}      # exact vi text -> key
var _phrase_pairs: Array[Dictionary] = [] # sorted longest-first [{"vi": ..., "en": ..., "zh_TW": ...}]
var _fallback_font: Font = null
var _tree_connected: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_csv()
	_build_multilingual_fallback_font()
	_load_saved_language()
	_apply_font_to_theme()
	if get_tree() and not _tree_connected:
		get_tree().node_added.connect(_on_tree_node_added)
		_tree_connected = true
	if current_lang != "vi":
		call_deferred("apply_to_scene_tree")

func _load_csv() -> void:
	_entries.clear()
	_vi_to_key.clear()
	_phrase_pairs.clear()
	if not FileAccess.file_exists(CSV_PATH):
		return
	var f := FileAccess.open(CSV_PATH, FileAccess.READ)
	if not f:
		return
	var header: PackedStringArray = f.get_csv_line()
	if header.size() < 4:
		f.close()
		return
	while not f.eof_reached():
		var cols: PackedStringArray = f.get_csv_line()
		if cols.size() < 4:
			continue
		var k: String = cols[0].strip_edges()
		if k.is_empty() or k.begins_with("#"):
			continue
		var vi_s: String = cols[1]
		var en_s: String = cols[2]
		var tw_s: String = cols[3]
		_entries[k] = {"vi": vi_s, "en": en_s, "zh_TW": tw_s}
		if not vi_s.is_empty() and not _vi_to_key.has(vi_s):
			_vi_to_key[vi_s] = k
		# Đưa các thuật ngữ/cụm từ sạch không chứa {0} vào bảng dịch ghép cụm
		if not vi_s.is_empty() and not ("{" in vi_s) and vi_s.length() >= 3 and not k.begins_with("STORE_") and not k.begins_with("UI_LANG_"):
			_phrase_pairs.append({"vi": vi_s, "en": en_s, "zh_TW": tw_s})
	f.close()
	# Bổ sung từ điển câu UI phụ hay gặp để đổi ngôn ngữ mượt toàn màn hình
	var extra_terms: Array[Array] = [
		["Chào mừng đạo hữu bước vào tiên đồ!", "Welcome, Fellow Daoist, to the Immortal Path!", "歡迎道友踏入仙途！"],
		["Truyền Âm Ngọc Giản", "Voice Transmission Jade", "傳音玉簡"],
		["TRUYỀN ÂM NGỌC GIẢN", "VOICE TRANSMISSION JADE", "傳音玉簡"],
		["Nhập lời truyền âm...", "Enter message...", "輸入傳音內容…"],
		["Thế Giới", "World", "世界"],
		["Khu Vực", "Nearby", "附近"],
		["Hệ Thống", "System", "系統"],
		["Thiên Cơ", "Heavenly Secret", "天機"],
		["Thương Hội", "Merchant Guild", "商會"],
		["Mục Tiêu", "Target", "目標"],
		["Tầng ", "Layer ", "第 "],
		["Đồng Bằng", "Plains", "平原"],
		["Rừng Rậm", "Ancient Forest", "古林"],
		["Sa Mạc", "Crimson Desert", "赤沙"],
		["Đầm Lầy", "Mystic Swamp", "幽澤"],
		["Đảo Boss", "Boss Island", "妖王島"],
		["Quảng Trường", "Grand Plaza", "仙城廣場"],
		["An Toàn", "Safe Zone", "安全區"],
		["Chạm để Trò Chuyện", "Tap to Converse", "點擊交談"],
		["Hái Dược", "Gather Herb", "採集靈草"],
		["Đào Khoáng", "Mine Ore", "開採靈礦"],
		["Đại Truyền Tống Trận", "Grand Teleport Array", "大傳送陣"],
		["12 Bí Cảnh Tam Giới", "12 Secret Realms", "三界十二秘境"],
		["Lôi Kiếp Đài", "Tribulation Altar", "雷劫台"],
		["Dẫn Lôi Độ Kiếp", "Summon Tribulation", "引雷渡劫"],
		["Cốt Truyện", "Main Story", "主線劇情"],
		["Nhiệm Vụ Tông Môn", "Sect Missions", "宗門任務"],
		["Chưa thu phục", "Not Tamed", "尚未收服"],
		["Đang mặc", "Equipped", "裝備中"],
		["Trang Bị", "Equip", "裝備"],
		["Tháo Ra", "Unequip", "卸下"],
		["Sử Dụng", "Use", "使用"],
		["Bán", "Sell", "出售"],
		["Mua", "Buy", "購買"],
		["Luyện Chế", "Craft", "煉製"],
		["Ngoại Trang", "Outfits", "時裝"],
		["Túi", "Bag", "背包"],
		["Đan", "Pills", "煉丹"],
		["Khí", "Forge", "煉器"],
		["Trận", "Array", "煉陣"],
		["Thú", "Mounts", "坐騎"],
		["Bạn", "Friends", "道友"],
		["Bang", "Guild", "勢力"],
		["Thư", "Mail", "郵件"],
		["BXH", "Ranks", "排行"],
		["Quà", "Gifts", "福利"],
		["Danh", "Titles", "稱號"],
		["Cài", "Config", "設定"],
		["Thanh Phong Yêu Lang", "Azure Wind Wolf", "青風妖狼"],
		["Huyền Phong Lang Vương", "Gale Wolf King", "玄風狼王"],
		["Hoàng Thổ Cự Hùng", "Earth Giant Bear", "黃土巨熊"],
		["Bàn Thạch Hùng Vương", "Monolith Bear King", "磐石熊王"],
		["Độc Giác Thiết Trư", "Ironhorn Boar", "獨角鐵豬"],
		["Hắc Thiết Yêu Vương", "Black Iron Boar King", "黑鐵妖王"],
		["Thanh Mộc Man Ngưu", "Verdant Bull", "青木蠻牛"],
		["Đại Lực Ngưu Ma Vương", "Bull Demon King", "大力牛魔王"],
		["Xích Diễm Liệt Sư", "Crimson Flame Lion", "赤焰烈獅"],
		["Xích Diễm Sư Hoàng", "Flame Lion Emperor", "赤焰獅皇"],
		["Canh Kim Bạch Hổ", "Gengjin White Tiger", "庚金白虎"],
		["Sát Thần Bạch Hổ Vương", "Godslayer Tiger King", "殺神白虎王"],
		["U Minh Hắc Báo", "Nether Shadow Panther", "幽冥黑豹"],
		["U Minh Ảnh Báo Vương", "Shadow Panther King", "幽冥影豹王"],
		["Hoàng Sa Nham Tích", "Dune Rock Lizard", "黃沙岩蜥"],
		["Phần Sa Long Tích Vương", "Scorching Drake King", "焚沙龍蜥王"],
		["Mặc Ngọc Kỳ Lân", "Ink-Jade Qilin", "墨玉麒麟"],
		["Thái Ất Kỳ Lân Thần Thú", "Taiyi Divine Qilin", "太乙麒麟神獸"],
		["Thái Cổ Ứng Long", "Primordial Yinglong", "太古應龍"],
		["Cửu Tiêu Ứng Long Vương", "Nine-Heavens Yinglong King", "九霄應龍王"],
		["Huyết Dực Cùng Kỳ", "Bloodwing Qiongqi", "血翼窮奇"],
		["Thái Cổ Cùng Kỳ Ma Vương", "Primordial Qiongqi Demon King", "太古窮奇魔王"],
		["Nam Minh Chu Tước", "Nanming Vermilion Bird", "南明朱雀"],
		["Phần Thiên Chu Tước Thần Hoàng", "Sky-Burning Vermilion Sovereign", "焚天朱雀神皇"]
	]
	for row in extra_terms:
		_phrase_pairs.append({"vi": row[0], "en": row[1], "zh_TW": row[2]})
	_phrase_pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["vi"]).length() > str(b["vi"]).length()
	)

func _build_multilingual_fallback_font() -> void:
	# Chuỗi font hệ thống đa bộ ký tự: hỗ trợ 100% dấu tiếng Việt (Latin Extended) + chữ Hán Phồn/Giản thể (zh_TW) trên Windows & Android!
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Noto Sans",
		"Noto Sans TC",
		"Noto Sans CJK TC",
		"Microsoft JhengHei",
		"Segoe UI",
		"Roboto",
		"PingFang TC",
		"Droid Sans Fallback",
		"Arial"
	])
	sf.multichannel_signed_distance_field = false
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_fallback_font = sf

func get_multilingual_font() -> Font:
	return _fallback_font

func _apply_font_to_theme() -> void:
	if _fallback_font == null:
		return
	var def_theme := ThemeDB.get_project_theme()
	if def_theme:
		def_theme.default_font = _fallback_font
	if get_tree() and get_tree().root:
		if get_tree().root.theme == null:
			var t := Theme.new()
			t.default_font = _fallback_font
			get_tree().root.theme = t
		else:
			get_tree().root.theme.default_font = _fallback_font

func _load_saved_language() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LANG_CFG_PATH) == OK:
		var saved: String = str(cfg.get_value("locale", "lang", "vi"))
		if saved in SUPPORTED_LANGS:
			current_lang = saved
	TranslationServer.set_locale(current_lang)

func _save_language() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("locale", "lang", current_lang)
	cfg.save(LANG_CFG_PATH)

func get_language() -> String:
	return current_lang

func get_language_display_name(lang_code: String = "") -> String:
	var lc: String = lang_code if not lang_code.is_empty() else current_lang
	return str(LANG_LABELS.get(lc, "Tiếng Việt"))

func set_language(lang_code: String) -> void:
	if not (lang_code in SUPPORTED_LANGS):
		return
	var changed: bool = (current_lang != lang_code)
	current_lang = lang_code
	TranslationServer.set_locale(current_lang)
	_save_language()
	_apply_font_to_theme()
	apply_to_scene_tree()
	if changed:
		language_changed.emit(current_lang)

func t(key: String, args: Array = []) -> String:
	var entry: Dictionary = _entries.get(key, {})
	var raw: String = str(entry.get(current_lang, entry.get("vi", key))) if not entry.is_empty() else key
	for i in range(args.size()):
		raw = raw.replace("{%d}" % i, str(args[i]))
	return raw

func tx(vi_text: String) -> String:
	if current_lang == "vi" or vi_text.strip_edges().is_empty():
		return vi_text
	if _vi_to_key.has(vi_text):
		var k: String = str(_vi_to_key[vi_text])
		return str((_entries[k] as Dictionary).get(current_lang, vi_text))
	var trimmed: String = vi_text.strip_edges()
	if _vi_to_key.has(trimmed):
		var k2: String = str(_vi_to_key[trimmed])
		return vi_text.replace(trimmed, str((_entries[k2] as Dictionary).get(current_lang, trimmed)))
	# Dịch ghép cụm theo bảng thuật ngữ Xianxia (ưu tiên cụm dài nhất trước để không bị dịch vụn)
	var out: String = vi_text
	for pair in _phrase_pairs:
		var src: String = str(pair["vi"])
		if src in out:
			var dst: String = str(pair.get(current_lang, src))
			out = out.replace(src, dst)
	return out

func _apply_overflow_guard(ctrl: Control) -> void:
	if ctrl is Button:
		var b := ctrl as Button
		if not b.clip_text and b.size.x > 48.0:
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	elif ctrl is Label:
		var l := ctrl as Label
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.size.x > 64.0 and l.text.length() > 16:
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _translate_single_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.has_meta("loc_skip"):
		return
	# Giữ nguyên nút hiển thị tên ngôn ngữ (Tiếng Việt / English / 繁體中文)
	if node is Control and _fallback_font != null:
		if node is RichTextLabel:
			var rtl_f := node as RichTextLabel
			if not rtl_f.has_theme_font_override("normal_font"):
				rtl_f.add_theme_font_override("normal_font", _fallback_font)
			if not rtl_f.has_theme_font_override("bold_font"):
				rtl_f.add_theme_font_override("bold_font", _fallback_font)
		elif not (node as Control).has_theme_font_override("font"):
			(node as Control).add_theme_font_override("font", _fallback_font)
	if node is RichTextLabel:
		var rtl := node as RichTextLabel
		if not rtl.has_meta("_loc_orig_vi"):
			if not rtl.text.is_empty():
				rtl.set_meta("_loc_orig_vi", rtl.text)
		if rtl.has_meta("_loc_orig_vi"):
			var orig_r: String = str(rtl.get_meta("_loc_orig_vi"))
			var next_r: String = orig_r if current_lang == "vi" else tx(orig_r)
			if rtl.text != next_r:
				rtl.text = next_r
	elif node is Label:
		var lbl := node as Label
		if not lbl.has_meta("_loc_orig_vi"):
			if not lbl.text.is_empty():
				lbl.set_meta("_loc_orig_vi", lbl.text)
		if lbl.has_meta("_loc_orig_vi"):
			var orig: String = str(lbl.get_meta("_loc_orig_vi"))
			var next_t: String = orig if current_lang == "vi" else tx(orig)
			if lbl.text != next_t:
				lbl.text = next_t
			if current_lang == "en":
				_apply_overflow_guard(lbl)
	elif node is Button:
		var btn := node as Button
		if not btn.has_meta("_loc_orig_vi"):
			if not btn.text.is_empty():
				btn.set_meta("_loc_orig_vi", btn.text)
		if btn.has_meta("_loc_orig_vi"):
			var orig_b: String = str(btn.get_meta("_loc_orig_vi"))
			var next_b: String = orig_b if current_lang == "vi" else tx(orig_b)
			if btn.text != next_b:
				btn.text = next_b
			if current_lang == "en":
				_apply_overflow_guard(btn)
		if not btn.tooltip_text.is_empty():
			if not btn.has_meta("_loc_orig_tip"):
				btn.set_meta("_loc_orig_tip", btn.tooltip_text)
			var orig_tip: String = str(btn.get_meta("_loc_orig_tip"))
			btn.tooltip_text = orig_tip if current_lang == "vi" else tx(orig_tip)
	elif node is LineEdit:
		var le := node as LineEdit
		if not le.placeholder_text.is_empty():
			if not le.has_meta("_loc_orig_ph"):
				le.set_meta("_loc_orig_ph", le.placeholder_text)
			var orig_ph: String = str(le.get_meta("_loc_orig_ph"))
			le.placeholder_text = orig_ph if current_lang == "vi" else tx(orig_ph)
	elif node is Label3D:
		var l3 := node as Label3D
		if _fallback_font != null and l3.font == null:
			l3.font = _fallback_font
		if not l3.text.is_empty():
			if not l3.has_meta("_loc_orig_vi"):
				l3.set_meta("_loc_orig_vi", l3.text)
			var orig3: String = str(l3.get_meta("_loc_orig_vi"))
			var next3: String = orig3 if current_lang == "vi" else tx(orig3)
			if l3.text != next3:
				l3.text = next3

func apply_to_scene_tree(root_node: Node = null) -> int:
	var start: Node = root_node if is_instance_valid(root_node) else (get_tree().root if get_tree() else null)
	if not is_instance_valid(start):
		return 0
	var count: int = 0
	var stack: Array[Node] = [start]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Label or cur is Button or cur is LineEdit or cur is Label3D or cur is RichTextLabel:
			_translate_single_node(cur)
			count += 1
		for ch in cur.get_children():
			stack.append(ch)
	return count

func _on_tree_node_added(node: Node) -> void:
	if current_lang == "vi":
		return
	if node is Label or node is Button or node is LineEdit or node is Label3D or node is RichTextLabel:
		call_deferred("_translate_single_node", node)

func get_entry_count() -> int:
	return _entries.size()
