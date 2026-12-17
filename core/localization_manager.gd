extends Node

# ==============================================================================
# HỆ THỐNG ĐA NGÔN NGỮ QUỐC TẾ CHUẨN XIANXIA (vi / en / zh_TW) — v2
# - Đọc trực tiếp file chuẩn res://localization/translations.csv (keys,vi,en,zh_TW)
# - Kiểm tra RANH GIỚI TỪ Unicode (Word-Boundary Safe) -> TUYỆT ĐỐI không dịch
#   cắt ngang chữ Tiếng Việt (không bao giờ lỗi "Đang" -> "Pillsg", "Thượng" -> "Mailợng"!)
# - Hỗ trợ đầy đủ: Label, Button, CheckBox, OptionButton, TabContainer,
#   RichTextLabel, LineEdit, Label3D, ChatSystem & FloatingText 3D
# - Quét nhẹ các Control đang hiện mỗi 0.35s (chỉ khi lang != "vi") để chữ cập nhật
#   động trên HUD/Popup KHÔNG BAO GIỜ nhảy ngược về Tiếng Việt (0 tụt FPS Mobile)
# - Font Fallback đa bộ ký tự (Tiếng Việt Latin Extended + CJK Phồn thể zh_TW)
# ==============================================================================

signal language_changed(lang_code: String)

const CSV_PATH: String = "res://localization/translations.csv"
const JSON_FALLBACK_PATH: String = "res://localization/translations_data.json"
const LANG_CFG_PATH: String = "user://language_settings.cfg"
const SUPPORTED_LANGS: Array[String] = ["vi", "en", "zh_TW"]
const LANG_LABELS: Dictionary = {
	"vi": "Tiếng Việt",
	"en": "English",
	"zh_TW": "繁體中文"
}

# Các nút ngắn 1 từ CHỈ dịch khi khớp toàn bộ text (hoặc sau ký tự xuống dòng "\n"), KHÔNG BAO GIỜ thay bên trong câu dài!
const EXACT_ONLY_UI_TERMS: Dictionary = {
	"Túi": {"en": "Bag", "zh_TW": "背包"},
	"Đan": {"en": "Pills", "zh_TW": "煉丹"},
	"Khí": {"en": "Forge", "zh_TW": "煉器"},
	"Trận": {"en": "Array", "zh_TW": "煉陣"},
	"Thú": {"en": "Mounts", "zh_TW": "坐騎"},
	"Bạn": {"en": "Friends", "zh_TW": "道友"},
	"Bang": {"en": "Guild", "zh_TW": "勢力"},
	"Thư": {"en": "Mail", "zh_TW": "郵件"},
	"BXH": {"en": "Ranks", "zh_TW": "排行"},
	"Quà": {"en": "Gifts", "zh_TW": "福利"},
	"Danh": {"en": "Titles", "zh_TW": "稱號"},
	"Cài": {"en": "Config", "zh_TW": "設定"},
	"Tông": {"en": "Sect", "zh_TW": "宗門"},
	"Bán": {"en": "Sell", "zh_TW": "出售"},
	"Mua": {"en": "Buy", "zh_TW": "購買"},
	"Bay": {"en": "Fly", "zh_TW": "御空"},
	"Thiền": {"en": "Meditate", "zh_TW": "打坐"},
	"Dùng": {"en": "Use", "zh_TW": "互動"},
	"Nhảy": {"en": "Jump", "zh_TW": "跳躍"},
	"Lướt": {"en": "Dash", "zh_TW": "閃避"},
	"Cưỡi": {"en": "Mount", "zh_TW": "騎乘"},
	"Lên": {"en": "Up", "zh_TW": "上升"},
	"Xuống": {"en": "Down", "zh_TW": "下降"},
	"Đóng": {"en": "Close", "zh_TW": "關閉"},
	"Hủy": {"en": "Cancel", "zh_TW": "取消"},
	"Đi": {"en": "Go", "zh_TW": "前往"},
	"Ẩn": {"en": "Hide", "zh_TW": "隱藏"},
	"Hiện": {"en": "Show", "zh_TW": "顯示"},
	"Gửi": {"en": "Send", "zh_TW": "發送"},
	"Nam": {"en": "Male", "zh_TW": "男"},
	"Nữ": {"en": "Female", "zh_TW": "女"},
	"Khóa": {"en": "Bound", "zh_TW": "綁定"},
	"Ngọc": {"en": "Jade", "zh_TW": "仙玉"},
	"M.Tiêu": {"en": "Target", "zh_TW": "鎖定"},
	"H.Bình": {"en": "Peace", "zh_TW": "和平"},
	"Đ.Sát": {"en": "PK", "zh_TW": "紅名"},
	"N.Anh": {"en": "N.Soul", "zh_TW": "元嬰"},
	"Tất cả": {"en": "All", "zh_TW": "全部"},
	"Tất Cả": {"en": "All", "zh_TW": "全部"},
	"Có": {"en": "Yes", "zh_TW": "是"},
	"Không": {"en": "No", "zh_TW": "否"},
	"Thanh Đồng": {"en": "Bronze Ore", "zh_TW": "青銅礦"}
}

var current_lang: String = "vi"
var _entries: Dictionary = {}        # key -> {"vi": ..., "en": ..., "zh_TW": ...}
var _vi_to_key: Dictionary = {}      # exact vi text -> key
var _en_to_key: Dictionary = {}      # exact en text -> key
var _tw_to_key: Dictionary = {}      # exact zh_TW text -> key
var _phrase_pairs: Array[Dictionary] = [] # sorted longest-first [{"vi": ..., "en": ..., "zh_TW": ...}]
var _tx_cache: Dictionary = {}       # (lang + "|" + vi) -> translated string (cache siêu nhanh!)
var _fallback_font: Font = null
var _tree_connected: bool = false
var _dyn_sync_accum: float = 0.0
var _vn_regex: RegEx = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vn_regex = RegEx.new()
	_vn_regex.compile("[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ]")
	_load_csv()
	_build_multilingual_fallback_font()
	_load_saved_language()
	_apply_font_to_theme()
	if get_tree() and not _tree_connected:
		get_tree().node_added.connect(_on_tree_node_added)
		_tree_connected = true
	if current_lang != "vi":
		call_deferred("apply_to_scene_tree")

func _process(delta: float) -> void:
	if current_lang == "vi" or DisplayServer.get_name() == "headless":
		return
	_dyn_sync_accum += delta
	if _dyn_sync_accum >= 0.35:
		_dyn_sync_accum = 0.0
		_sync_visible_dynamic_controls()

func _is_word_char(ch: String) -> bool:
	if ch.is_empty():
		return false
	var code: int = ch.unicode_at(0)
	if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 95:
		return true
	# Ký tự Latin mở rộng (chữ có dấu Tiếng Việt: 0x00C0..0x024F, 0x1E00..0x1EFF)
	if (code >= 0x00C0 and code <= 0x024F) or (code >= 0x1E00 and code <= 0x1EFF):
		return true
	return false

func _replace_word_safe(text: String, needle: String, replacement: String) -> String:
	var n_len: int = needle.length()
	if n_len == 0 or not (needle in text):
		return text
	var need_left_bound: bool = _is_word_char(needle.substr(0, 1))
	var need_right_bound: bool = _is_word_char(needle.substr(n_len - 1, 1))
	var out: String = ""
	var cursor: int = 0
	var t_len: int = text.length()
	while cursor < t_len:
		var pos: int = text.find(needle, cursor)
		if pos == -1:
			out += text.substr(cursor)
			break
		var left_ok: bool = (not need_left_bound) or (pos == 0) or (not _is_word_char(text.substr(pos - 1, 1)))
		var end_pos: int = pos + n_len
		var right_ok: bool = (not need_right_bound) or (end_pos >= t_len) or (not _is_word_char(text.substr(end_pos, 1)))
		if left_ok and right_ok:
			out += text.substr(cursor, pos - cursor) + replacement
			cursor = end_pos
		else:
			out += text.substr(cursor, pos - cursor + 1)
			cursor = pos + 1
	return out

func _register_entry(k: String, vi_s: String, en_s: String, tw_s: String, seen_phrase: Dictionary) -> void:
	_entries[k] = {"vi": vi_s, "en": en_s, "zh_TW": tw_s}
	if not vi_s.is_empty() and not _vi_to_key.has(vi_s):
		_vi_to_key[vi_s] = k
	if not en_s.is_empty() and not ("{" in en_s) and not _en_to_key.has(en_s):
		_en_to_key[en_s] = k
	if not tw_s.is_empty() and not ("{" in tw_s) and not _tw_to_key.has(tw_s):
		_tw_to_key[tw_s] = k
	# Bỏ qua từ đơn ngắn nằm trong EXACT_ONLY_UI_TERMS để không bao giờ dịch cắt ngang câu!
	if not vi_s.is_empty() and not ("{" in vi_s) and vi_s.length() >= 4 and not EXACT_ONLY_UI_TERMS.has(vi_s) and not k.begins_with("STORE_") and not k.begins_with("UI_LANG_") and not k.begins_with("HUD_REALM_SHORT_") and not seen_phrase.has(vi_s):
		seen_phrase[vi_s] = true
		_phrase_pairs.append({"vi": vi_s, "en": en_s, "zh_TW": tw_s})

func _load_csv() -> void:
	_entries.clear()
	_vi_to_key.clear()
	_en_to_key.clear()
	_tw_to_key.clear()
	_phrase_pairs.clear()
	_tx_cache.clear()
	var seen_phrase: Dictionary = {}
	var loaded_any: bool = false
	if FileAccess.file_exists(CSV_PATH):
		var f := FileAccess.open(CSV_PATH, FileAccess.READ)
		if f:
			var header: PackedStringArray = f.get_csv_line()
			if header.size() >= 4:
				while not f.eof_reached():
					var cols: PackedStringArray = f.get_csv_line()
					if cols.size() < 4:
						continue
					var k: String = cols[0].strip_edges()
					if k.is_empty() or k.begins_with("#"):
						continue
					_register_entry(k, cols[1], cols[2], cols[3], seen_phrase)
					loaded_any = true
			f.close()
	# Bản xuất APK/EXE: Godot tự chuyển translations.csv -> *.translation và bỏ file .csv thô,
	# nên fallback sang translations_data.json (được đóng gói nguyên vẹn vào PCK/APK)!
	if not loaded_any and FileAccess.file_exists(JSON_FALLBACK_PATH):
		var jf := FileAccess.open(JSON_FALLBACK_PATH, FileAccess.READ)
		if jf:
			var parsed = JSON.parse_string(jf.get_as_text())
			jf.close()
			if parsed is Array:
				for row in parsed:
					if row is Dictionary:
						var rk: String = str(row.get("k", "")).strip_edges()
						if not rk.is_empty():
							_register_entry(rk, str(row.get("vi", "")), str(row.get("en", "")), str(row.get("zh_TW", "")), seen_phrase)
							loaded_any = true

	# Cụm từ phân biệt ngữ cảnh & từ ghép giao diện phổ biến (chỉ gồm cụm đa từ hoặc ngữ cảnh rõ ràng!)
	var extra_phrases: Array[Array] = [
		# Phân biệt rõ nghề Luyện Khí (Artifact Crafting) vs cảnh giới Luyện Khí (Qi Condensation)
		["Lò Luyện Khí", "Artifact Forge", "煉器爐"],
		["LÒ LUYỆN KHÍ TRANG BỊ", "ARTIFACT FORGE", "裝備煉器爐"],
		["Luyện Khí & Cường Hóa", "Artifact Crafting & Enhance", "煉器與強化"],
		["dùng để Luyện Khí", "for Artifact Crafting", "用於煉器"],
		["dùng để Luyện Đan", "for Alchemy", "用於煉丹"],
		["Thảo dược quý", "Rare Spirit Herb", "珍稀靈草"],
		["Khoáng thạch quý", "Rare Spirit Ore", "珍稀靈礦"],
		["hết giờ suy yếu", "then weakened", "結束後虛弱"],
		["vĩnh viễn", "permanent", "永久"],
		["Đặc Hữu:", "Unique:", "專屬："],
		["Phụ:", "Sub:", "副詞條："],
		["| Hồi ", "| Regen ", "｜回復 "],
		["Hồi ", "Restores ", "回復 "],
		["STCM", "Crit DMG", "暴傷"],
		["Tầng 9 viên mãn", "Tier 9 Perfected", "第九層圓滿"],
		["Luyện Khí Đường", "Artifact Forge Hall", "煉器堂"],
		["Luyện Khí Sư", "Artifact Forger", "煉器師"],
		["Luyện Khí Kỳ", "Qi Condensation", "煉氣期"],
		["Luyện Khí Tầng", "Qi Condensation Layer", "煉氣第"],
		["Cảnh Giới: Luyện Khí", "Realm: Qi Condensation", "境界：煉氣"],
		["Khí Linh Bản Mệnh", "Bonded Weapon Spirit", "本命器靈"],
		["Khí Linh", "Weapon Spirit", "器靈"],
		["Yêu Thú", "Spirit Beast", "妖獸"],
		["Hung Thú", "Fierce Beast", "兇獸"],
		["Thần Thú Bay", "Flying Divine Beast", "飛行神獸"],
		["Thần Thú", "Divine Beast", "神獸"],
		["Linh Thú", "Spirit Beast", "靈獸"],
		["Linh Sủng", "Spirit Companion", "靈寵"],
		["Yêu Vương", "Beast King", "妖王"],
		["Vương Thú", "Beast King", "王獸"],
		["Boss Thế Giới", "World Boss", "世界首領"],
		["Tà Tu", "Rogue Cultivator", "邪修"],
		["Đạo Hữu", "Fellow Daoist", "道友"],
		["Đạo Tổ", "Dao Patriarch", "道祖"],
		["Trưởng Lão", "Elder", "長老"],
		["Chưởng Môn", "Sect Master", "掌門"],
		["Chào mừng đạo hữu bước vào tiên đồ!", "Welcome, Fellow Daoist, to the Immortal Path!", "歡迎道友踏入仙途！"],
		["Truyền Âm Ngọc Giản", "Voice Transmission Jade", "傳音玉簡"],
		["TRUYỀN ÂM NGỌC GIẢN", "VOICE TRANSMISSION JADE", "傳音玉簡"],
		["Nhập lời truyền âm...", "Enter message...", "輸入傳音內容…"],
		["Đang tải...", "Loading...", "載入中…"],
		["Độ bền:", "Durability:", "耐久度："],
		["ĐỘ BỀN:", "DURABILITY:", "耐久度："],
		["ĐÃ HỎNG", "BROKEN", "已損毀"],
		["Sắp hỏng", "Low Durability", "即將損毀"],
		["Mất chỉ số!", "Stats disabled!", "屬性失效！"],
		["Tầng ", "Layer ", "第 "],
		["Bậc ", "Tier ", "第 "],
		["Cấp ", "Lv.", "等級 "],
		["Thế Giới", "World", "世界"],
		["Khu Vực", "Nearby", "附近"],
		["Hệ Thống", "System", "系統"],
		["Thiên Cơ", "Heavenly Secret", "天機"],
		["Thương Hội", "Merchant Guild", "商會"],
		["Mục Tiêu", "Target", "目標"],
		["Đồng Bằng", "Plains", "平原"],
		["ĐỒNG BẰNG", "PLAINS", "平原"],
		["Rừng Rậm", "Ancient Forest", "古林"],
		["RỪNG RẬM", "ANCIENT FOREST", "古林"],
		["Sa Mạc", "Crimson Desert", "赤沙"],
		["SA MẠC", "CRIMSON DESERT", "赤沙"],
		["Đầm Lầy", "Mystic Swamp", "幽澤"],
		["ĐẦM LẦY", "MYSTIC SWAMP", "幽澤"],
		["Đảo Boss", "Boss Island", "妖王島"],
		["ĐẢO BOSS", "BOSS ISLAND", "妖王島"],
		["Quảng Trường", "Grand Plaza", "仙城廣場"],
		["An Toàn", "Safe Zone", "安全區"],
		["Hòa Bình", "Peaceful", "和平"],
		["Đồ Sát", "PK Mode", "紅名"],
		["Chạm để Trò Chuyện", "Tap to Converse", "點擊交談"],
		["Hái Dược", "Gather Herb", "採集靈草"],
		["Đào Khoáng", "Mine Ore", "開採靈礦"],
		["Đại Truyền Tống Trận", "Grand Teleport Array", "大傳送陣"],
		["12 Bí Cảnh Tam Giới", "12 Secret Realms", "三界十二秘境"],
		["Lôi Kiếp Đài", "Tribulation Altar", "雷劫台"],
		["Dẫn Lôi Độ Kiếp", "Summon Tribulation", "引雷渡劫"],
		["Cốt Truyện", "Main Story", "主線劇情"],
		["Cốt truyện:", "Story:", "主線："],
		["Nhiệm Vụ Tông Môn", "Sect Missions", "宗門任務"],
		["Ủy Thác:", "Bounty:", "懸賞："],
		["Bảng Treo Thưởng", "Bounty Board", "懸賞榜"],
		["BẢNG TREO THƯỞNG", "BOUNTY BOARD", "懸賞榜"],
		["Thượng Cổ Ma Long", "Primordial Demon Dragon", "太古魔龍"],
		["Chưa thu phục", "Not Tamed", "尚未收服"],
		["Đang mặc", "Equipped", "裝備中"],
		["Đang Mặc", "Equipped", "裝備中"],
		["Đã sở hữu", "Owned", "已擁有"],
		["Mở Khóa", "Unlock", "解鎖"],
		["Trang Bị", "Equip", "裝備"],
		["Tháo Ra", "Unequip", "卸下"],
		["Sử Dụng", "Use", "使用"],
		["Luyện Chế", "Craft", "煉製"],
		["Ngoại Trang", "Outfits", "時裝"],
		["Tàng Kinh Các", "Scripture Pavilion", "藏經閣"],
		["Tuyệt Kỹ", "Secret Art", "絕技"],
		["Luyện Công Pháp", "Cultivate Technique", "修煉功法"],
		["Thông Tin Đạo Tử", "Cultivator Profile", "道子資訊"],
		["THÔNG TIN ĐẠO TỬ", "CULTIVATOR PROFILE", "道子資訊"],
		["Tiên Thiên Thể Chất", "Innate Physique", "先天體質"],
		["Cảnh Giới:", "Realm:", "境界："],
		["Sinh Lực", "HP", "生命"],
		["Linh Lực", "MP", "靈力"],
		["Sát Thương", "Damage", "傷害"],
		["Phòng Thủ", "Defense", "防禦"],
		["Chí Mạng", "Crit", "暴擊"],
		["Xuyên Giáp", "Armor Pierce", "穿甲"],
		["Tốc Đánh", "Atk Speed", "攻速"],
		["Tốc Chạy", "Move Speed", "移速"],
		["Tu Vi", "Cultivation EXP", "修為"],
		["Cống Hiến", "Contribution", "貢獻"],
		["Vật Phẩm", "Item", "物品"],
		["Nguyên Liệu Boss", "Boss Material", "妖王材料"],
		["Chân Long Tinh Huyết", "True Dragon Essence Blood", "真龍精血"],
		["Yêu Hoàng Nội Đan", "Demon Sovereign Core", "妖皇內丹"],
		["Yêu Vương Nội Đan", "Beast King Core", "妖王內丹"],
		["Linh Thảo", "Spirit Grass", "靈草"],
		["Linh Chi", "Spirit Lingzhi", "靈芝"],
		["Nhân Sâm", "Spirit Ginseng", "靈參"],
		["Tuyết Liên", "Snow Lotus", "雪蓮"],
		["U Lan Hoa", "Nether Orchid", "幽蘭花"],
		["Thanh Đồng", "Bronze Ore", "青銅礦"],
		["Huyền Thiết", "Black Iron", "玄鐵礦"],
		["Bạch Ngân", "Silver Ore", "白銀礦"],
		["Xích Thiết", "Crimson Iron", "赤鐵礦"],
		["Thiên Thạch", "Meteorite Ore", "天外隕鐵"],
		["Tiên Thạch", "Immortal Ore", "仙石礦"],
		["Tháp 42 Tầng (PvE)", "42-Floor Tower (PvE)", "42層登天塔 (PvE)"],
		["Đấu Pháp Đài (PvP)", "Duel Arena (PvP)", "鬥法擂台 (PvP)"],
		["THẦN BINH CÁC", "DIVINE FORGE PAVILION", "神兵閣"],
		["LÔ ĐỈNH LUYỆN ĐAN", "ALCHEMY FURNACE", "煉丹爐鼎"],
		["ĐÀI LUYỆN TRẬN PHÁP", "FORMATION ARRAY ALTAR", "煉陣法台"],
		["LUYỆN TRẬN", "ARRAY FORMATION", "煉陣"],
		["THIÊN CƠ PHƯỜNG THỊ", "CELESTIAL PAVILION MARKET", "天機坊市"],
		["LÔI ĐÀI LUẬN KIẾM", "SWORD ARENA", "論劍擂台"],
		["BẢNG XẾP HẠNG BOSS THẾ GIỚI", "WORLD BOSS RANKING", "世界首領傷害榜"],
		["Kéo xoay 360°", "Drag to rotate 360°", "拖曳 360° 旋轉"],
		["Khóa Màn Hình", "Screen Lock", "螢幕鎖定"],
		["La Bàn Linh Cảnh", "Spirit Realm Compass", "靈境羅盤"],
		["Bản Đồ Lớn", "World Map", "大地圖"],
		["Vật phẩm", "Item", "物品"],
		["Chưa có dữ liệu sát thương.", "No damage data yet.", "暫無傷害紀錄。"],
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
	for row in extra_phrases:
		if not seen_phrase.has(row[0]):
			seen_phrase[row[0]] = true
			_phrase_pairs.append({"vi": row[0], "en": row[1], "zh_TW": row[2]})
	# Sắp xếp dài nhất trước để luôn ưu tiên cụm cụ thể nhất ("Lò Luyện Khí" trước "Luyện Khí", "Giáp Kim Long" trước "Kim Long")!
	_phrase_pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["vi"]).length() > str(b["vi"]).length()
	)

func _build_multilingual_fallback_font() -> void:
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
			var t_res := Theme.new()
			t_res.default_font = _fallback_font
			get_tree().root.theme = t_res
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
		var a = args[i]
		var a_str: String = tx(str(a)) if (a is String and current_lang != "vi") else str(a)
		raw = raw.replace("{%d}" % i, a_str)
	return raw

func set_text(node: Node, key: String, args: Array = []) -> void:
	if not is_instance_valid(node):
		return
	node.set_meta("_loc_key", key)
	node.set_meta("_loc_args", args.duplicate())
	var rendered: String = t(key, args)
	if node is Label:
		(node as Label).text = rendered
		node.set_meta("_loc_last_out", rendered)
		if current_lang == "en":
			_apply_overflow_guard(node as Label)
	elif node is Button:
		(node as Button).text = rendered
		node.set_meta("_loc_last_out", rendered)
		if current_lang == "en":
			_apply_overflow_guard(node as Button)
	elif node is RichTextLabel:
		(node as RichTextLabel).text = rendered
		node.set_meta("_loc_last_out", rendered)
	elif node is Label3D:
		var l3 := node as Label3D
		if _fallback_font != null and (l3.font == null or current_lang == "zh_TW"):
			l3.font = _fallback_font
		l3.text = rendered
		node.set_meta("_loc_last_out", rendered)

func set_tooltip(ctrl: Control, key: String, args: Array = []) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.set_meta("_loc_tip_key", key)
	ctrl.set_meta("_loc_tip_args", args.duplicate())
	ctrl.tooltip_text = t(key, args)

func set_placeholder(le: LineEdit, key: String, args: Array = []) -> void:
	if not is_instance_valid(le):
		return
	le.set_meta("_loc_ph_key", key)
	le.set_meta("_loc_ph_args", args.duplicate())
	le.placeholder_text = t(key, args)

func _resolve_vi_source(txt: String) -> String:
	if _en_to_key.has(txt):
		var k: String = str(_en_to_key[txt])
		return str((_entries[k] as Dictionary).get("vi", txt))
	if _tw_to_key.has(txt):
		var k2: String = str(_tw_to_key[txt])
		return str((_entries[k2] as Dictionary).get("vi", txt))
	return txt

func tx(vi_text: String) -> String:
	if current_lang == "vi" or vi_text.strip_edges().is_empty():
		return vi_text
	var cache_k: String = current_lang + "|" + vi_text
	if _tx_cache.has(cache_k):
		return str(_tx_cache[cache_k])

	var res: String = _compute_tx(vi_text)
	if _tx_cache.size() > 2400:
		_tx_cache.clear()
	_tx_cache[cache_k] = res
	return res

func _compute_tx(vi_text: String) -> String:
	# 1. Khớp chính xác từ điển CSV
	if _vi_to_key.has(vi_text):
		var k: String = str(_vi_to_key[vi_text])
		return str((_entries[k] as Dictionary).get(current_lang, vi_text))
	var trimmed: String = vi_text.strip_edges()
	if _vi_to_key.has(trimmed):
		var k2: String = str(_vi_to_key[trimmed])
		return vi_text.replace(trimmed, str((_entries[k2] as Dictionary).get(current_lang, trimmed)))

	# 2. Khớp chính xác từ đơn ngắn (hoặc dạng 2 dòng "icon\ntừ" như "⚙\nCài", "🔒\nN.Anh")
	if EXACT_ONLY_UI_TERMS.has(trimmed):
		return vi_text.replace(trimmed, str((EXACT_ONLY_UI_TERMS[trimmed] as Dictionary).get(current_lang, trimmed)))
	if "\n" in vi_text:
		var lines: PackedStringArray = vi_text.split("\n")
		var all_handled: bool = false
		for i in range(lines.size()):
			var lt: String = lines[i].strip_edges()
			if EXACT_ONLY_UI_TERMS.has(lt):
				lines[i] = lines[i].replace(lt, str((EXACT_ONLY_UI_TERMS[lt] as Dictionary).get(current_lang, lt)))
				all_handled = true
		if all_handled:
			vi_text = "\n".join(lines)

	# 3. Thay cụm từ theo RANH GIỚI TỪ Unicode (tuyệt đối không cắt ngang từ!)
	var out: String = vi_text
	for pair in _phrase_pairs:
		var src: String = str(pair["vi"])
		if src in out:
			var dst: String = str(pair.get(current_lang, src))
			out = _replace_word_safe(out, src, dst)

	# 4. Các từ hậu tố tiền tệ ngắn đặc thù trên thanh HUD ("Khóa", "Ngọc") khi đứng tách biệt theo ranh giới từ
	for tok in ["Khóa", "Ngọc", "Nam", "Nữ", "N.Anh", "Tất cả", "Tất Cả"]:
		if tok in out:
			var d_tok: String = str((EXACT_ONLY_UI_TERMS[tok] as Dictionary).get(current_lang, tok))
			out = _replace_word_safe(out, tok, d_tok)
	return out

func _has_vn_diacritics(s: String) -> bool:
	return _vn_regex != null and _vn_regex.search(s) != null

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

func _translate_single_node(node: Node, check_dynamic_change: bool = false) -> void:
	if not is_instance_valid(node) or node.has_meta("loc_skip"):
		return
	if node is Control and _fallback_font != null:
		if node is RichTextLabel:
			var rtl_f := node as RichTextLabel
			if not rtl_f.has_theme_font_override("normal_font"):
				rtl_f.add_theme_font_override("normal_font", _fallback_font)
			if not rtl_f.has_theme_font_override("bold_font"):
				rtl_f.add_theme_font_override("bold_font", _fallback_font)
		elif not (node as Control).has_theme_font_override("font"):
			(node as Control).add_theme_font_override("font", _fallback_font)

	# Hỗ trợ Tooltip cho mọi Control (kể cả MinimapRadar3D, Panel, Label, Button...)
	if node is Control:
		var ctrl_t := node as Control
		if ctrl_t.has_meta("_loc_tip_key"):
			var tk: String = str(ctrl_t.get_meta("_loc_tip_key"))
			var ta: Array = ctrl_t.get_meta("_loc_tip_args", [])
			var next_tip: String = t(tk, ta)
			if ctrl_t.tooltip_text != next_tip:
				ctrl_t.tooltip_text = next_tip
		elif not ctrl_t.tooltip_text.is_empty():
			if check_dynamic_change:
				var last_tip: String = str(ctrl_t.get_meta("_loc_last_tip", ""))
				if ctrl_t.tooltip_text != last_tip and _has_vn_diacritics(ctrl_t.tooltip_text):
					ctrl_t.set_meta("_loc_orig_tip", ctrl_t.tooltip_text)
			elif not ctrl_t.has_meta("_loc_orig_tip"):
				ctrl_t.set_meta("_loc_orig_tip", _resolve_vi_source(ctrl_t.tooltip_text))
			if ctrl_t.has_meta("_loc_orig_tip"):
				var orig_tip: String = str(ctrl_t.get_meta("_loc_orig_tip"))
				var out_tip: String = orig_tip if current_lang == "vi" else tx(orig_tip)
				if ctrl_t.tooltip_text != out_tip:
					ctrl_t.tooltip_text = out_tip
				ctrl_t.set_meta("_loc_last_tip", out_tip)

	# Nếu node đã gắn khóa chuẩn Loc.set_text() -> render trực tiếp theo khóa & đối số!
	if node.has_meta("_loc_key"):
		var lk: String = str(node.get_meta("_loc_key"))
		var la: Array = node.get_meta("_loc_args", [])
		set_text(node, lk, la)
		return

	if node is OptionButton:
		var ob := node as OptionButton
		var cnt: int = ob.item_count
		var orig_arr: Array = ob.get_meta("_loc_orig_items", [])
		if orig_arr.size() != cnt:
			orig_arr = []
			for i in range(cnt):
				orig_arr.append(_resolve_vi_source(ob.get_item_text(i)))
			ob.set_meta("_loc_orig_items", orig_arr)
		for i in range(cnt):
			var orig_it: String = str(orig_arr[i])
			var next_it: String = orig_it if current_lang == "vi" else tx(orig_it)
			if ob.get_item_text(i) != next_it:
				ob.set_item_text(i, next_it)
	elif node is TabContainer:
		var tc := node as TabContainer
		var t_cnt: int = tc.get_tab_count()
		var orig_tabs: Array = tc.get_meta("_loc_orig_tabs", [])
		if orig_tabs.size() != t_cnt:
			orig_tabs = []
			for i in range(t_cnt):
				orig_tabs.append(_resolve_vi_source(tc.get_tab_title(i)))
			tc.set_meta("_loc_orig_tabs", orig_tabs)
		for i in range(t_cnt):
			var orig_tt: String = str(orig_tabs[i])
			var next_tt: String = orig_tt if current_lang == "vi" else tx(orig_tt)
			if tc.get_tab_title(i) != next_tt:
				tc.set_tab_title(i, next_tt)
	elif node is RichTextLabel:
		var rtl := node as RichTextLabel
		if check_dynamic_change:
			var last_r: String = str(rtl.get_meta("_loc_last_out", ""))
			if rtl.text != last_r and _has_vn_diacritics(rtl.text):
				rtl.set_meta("_loc_orig_vi", rtl.text)
		elif not rtl.has_meta("_loc_orig_vi") and not rtl.text.is_empty():
			rtl.set_meta("_loc_orig_vi", _resolve_vi_source(rtl.text))
		if rtl.has_meta("_loc_orig_vi"):
			var orig_r: String = str(rtl.get_meta("_loc_orig_vi"))
			var next_r: String = orig_r if current_lang == "vi" else tx(orig_r)
			if rtl.text != next_r:
				rtl.text = next_r
			rtl.set_meta("_loc_last_out", next_r)
	elif node is Label:
		var lbl := node as Label
		if check_dynamic_change:
			var last_l: String = str(lbl.get_meta("_loc_last_out", ""))
			if lbl.text != last_l and _has_vn_diacritics(lbl.text):
				lbl.set_meta("_loc_orig_vi", lbl.text)
		elif not lbl.has_meta("_loc_orig_vi") and not lbl.text.is_empty():
			lbl.set_meta("_loc_orig_vi", _resolve_vi_source(lbl.text))
		if lbl.has_meta("_loc_orig_vi"):
			var orig: String = str(lbl.get_meta("_loc_orig_vi"))
			var next_t: String = orig if current_lang == "vi" else tx(orig)
			if lbl.text != next_t:
				lbl.text = next_t
			lbl.set_meta("_loc_last_out", next_t)
			if current_lang == "en":
				_apply_overflow_guard(lbl)
	elif node is Button:
		var btn := node as Button
		if check_dynamic_change:
			var last_b: String = str(btn.get_meta("_loc_last_out", ""))
			if btn.text != last_b and _has_vn_diacritics(btn.text):
				btn.set_meta("_loc_orig_vi", btn.text)
		elif not btn.has_meta("_loc_orig_vi") and not btn.text.is_empty():
			btn.set_meta("_loc_orig_vi", _resolve_vi_source(btn.text))
		if btn.has_meta("_loc_orig_vi"):
			var orig_b: String = str(btn.get_meta("_loc_orig_vi"))
			var next_b: String = orig_b if current_lang == "vi" else tx(orig_b)
			if btn.text != next_b:
				btn.text = next_b
			btn.set_meta("_loc_last_out", next_b)
			if current_lang == "en":
				_apply_overflow_guard(btn)
	elif node is LineEdit:
		var le := node as LineEdit
		if le.has_meta("_loc_ph_key"):
			var pk: String = str(le.get_meta("_loc_ph_key"))
			var pa: Array = le.get_meta("_loc_ph_args", [])
			var next_ph: String = t(pk, pa)
			if le.placeholder_text != next_ph:
				le.placeholder_text = next_ph
		elif not le.placeholder_text.is_empty():
			if not le.has_meta("_loc_orig_ph"):
				le.set_meta("_loc_orig_ph", _resolve_vi_source(le.placeholder_text))
			var orig_ph: String = str(le.get_meta("_loc_orig_ph"))
			le.placeholder_text = orig_ph if current_lang == "vi" else tx(orig_ph)
	elif node is Label3D:
		var l3 := node as Label3D
		if _fallback_font != null and (l3.font == null or current_lang == "zh_TW"):
			l3.font = _fallback_font
		if check_dynamic_change:
			var last_3: String = str(l3.get_meta("_loc_last_out", ""))
			if l3.text != last_3 and _has_vn_diacritics(l3.text):
				l3.set_meta("_loc_orig_vi", l3.text)
		elif not l3.has_meta("_loc_orig_vi") and not l3.text.is_empty():
			l3.set_meta("_loc_orig_vi", _resolve_vi_source(l3.text))
		if l3.has_meta("_loc_orig_vi"):
			var orig3: String = str(l3.get_meta("_loc_orig_vi"))
			var next3: String = orig3 if current_lang == "vi" else tx(orig3)
			if l3.text != next3:
				l3.text = next3
			l3.set_meta("_loc_last_out", next3)

func _sync_visible_dynamic_controls() -> void:
	var root_n := get_tree().root if get_tree() else null
	if not is_instance_valid(root_n):
		return
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CanvasItem and not (cur as CanvasItem).visible:
			continue
		if cur is CanvasLayer and not (cur as CanvasLayer).visible:
			continue
		if cur is Node3D and not (cur as Node3D).visible:
			continue
		if cur is Label or cur is Button or cur is OptionButton or cur is TabContainer or cur is RichTextLabel or cur is Label3D:
			_translate_single_node(cur, true)
		for ch in cur.get_children():
			stack.append(ch)

func apply_to_scene_tree(root_node: Node = null) -> int:
	var start: Node = root_node if is_instance_valid(root_node) else (get_tree().root if get_tree() else null)
	if not is_instance_valid(start):
		return 0
	var count: int = 0
	var stack: Array[Node] = [start]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Label or cur is Button or cur is OptionButton or cur is TabContainer or cur is LineEdit or cur is Label3D or cur is RichTextLabel or (cur is Control and not (cur as Control).tooltip_text.is_empty()):
			_translate_single_node(cur, false)
			count += 1
		for ch in cur.get_children():
			stack.append(ch)
	return count

func _on_tree_node_added(node: Node) -> void:
	if current_lang == "vi":
		return
	if node is Label or node is Button or node is OptionButton or node is TabContainer or node is LineEdit or node is Label3D or node is RichTextLabel:
		call_deferred("_translate_single_node", node, false)

func get_entry_count() -> int:
	return _entries.size()
