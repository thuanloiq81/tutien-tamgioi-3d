class_name KhiLinhGuideUI
extends CanvasLayer

# ==============================================================================
# KHÍ LINH VŨ KHÍ BẢN MỆNH HƯỚNG DẪN TÂN THỦ & MỞ TÍNH NĂNG THEO CẢNH GIỚI
# - Hiển thị Khí Linh khớp đúng hệ phái (Kiếm / Phất Trần / Thần Côn / Thần Búa)
# - Mũi tên vàng nhấp nháy + khung sáng chỉ thẳng vị trí nút bấm trên màn hình HUD
# - Lưu tiến độ đã xem theo tài khoản (Global.seen_khi_linh_guides -> đồng bộ Server)
# - Cho phép xem lại mọi hướng dẫn qua "📖 Hỏi Khí Linh"
# ==============================================================================

const SPIRIT_PROFILES: Dictionary = {
	"Kiếm Tu":   {"spirit_name": "Thanh Vân Kiếm Linh", "weapon": "Thanh Vân Kiếm", "icon": "res://Assets/icons_2d/ico_sword.png",  "color": Color(0.45, 0.92, 1.0), "greeting": "Chủ nhân, kiếm ý sơ khai đã thức tỉnh!"},
	"Pháp Tu":   {"spirit_name": "Cửu Tiêu Trần Linh",  "weapon": "Phất Trần",      "icon": "res://Assets/icons_2d/ico_whisk.png",  "color": Color(0.62, 0.78, 1.0), "greeting": "Chủ nhân, linh trần cửu tiêu sẵn sàng nghe lệnh!"},
	"Thể Tu":    {"spirit_name": "Định Hải Côn Linh",   "weapon": "Thần Côn",       "icon": "res://Assets/icons_2d/ico_staff.png",  "color": Color(1.0, 0.68, 0.30), "greeting": "Chủ nhân, khí huyết sục sôi — côn phá vạn quân!"},
	"Luyện Đan": {"spirit_name": "Đan Hỏa Kiếm Linh",   "weapon": "Thanh Vân Kiếm", "icon": "res://Assets/icons_2d/ico_sword.png",  "color": Color(0.42, 0.98, 0.68), "greeting": "Chủ nhân, đan hỏa bùng cháy — luyện tiên cứu thế!"},
	"Luyện Khí": {"spirit_name": "Khai Thiên Chùy Linh","weapon": "Thần Búa",       "icon": "res://Assets/icons_2d/ico_hammer.png", "color": Color(1.0, 0.56, 0.28), "greeting": "Chủ nhân, thần chùy khai thiên đã rèn xong!"},
	"Trận Pháp": {"spirit_name": "Thiên Cơ Kiếm Linh",  "weapon": "Thanh Vân Kiếm", "icon": "res://Assets/icons_2d/ico_sword.png",  "color": Color(0.32, 0.96, 0.88), "greeting": "Chủ nhân, bát quái trận đồ đã hiện hình!"}
}

const MILESTONES: Array[Dictionary] = [
	{
		"id": "kl_intro_luyen_khi",
		"min_realm": 0,
		"title": "Khí Linh Thức Tỉnh — Nhập Đạo Tiên Thành",
		"target_btn": "btn_auto_battle",
		"text": "Ta là %s, Khí Linh bản mệnh gắn liền với hồn phách chủ nhân khi xuyên không tới Tiên Thành!\n• Hãy tới [🌀 Đại Truyền Tống Trận] phía Nam Quảng Trường (hoặc chạm [🧭 Đi] trên bảng Nhiệm Vụ) dịch chuyển ra Đại Đảo Hạ Giới — Đồng Bằng, bật [⚡ Auto] hoặc tung Chiêu 1 trảm yêu tích lũy Tu Vi & nhặt bảo vật!",
		"text_en": "I am %s, your Bonded Weapon Spirit awakened upon transmigrating into Immortal City!\n• Head to the [🌀 Grand Teleport Array] south of the Grand Plaza (or tap [🧭 Go] on your Quest Tracker) to teleport to Lower Realm Great Island — Plains, then toggle [⚡ Auto] or unleash Skill 1 to slay Spirit Beasts and gather EXP & loot!",
		"text_zh_tw": "吾乃 %s，隨主人穿越仙城而覺醒的本命器靈！\n• 請前往廣場南側的 [🌀 大傳送陣]（或點擊任務欄 [🧭 前往]）傳送至下界大島・平原區，開啟 [⚡ 掛機] 或施展第一招斬妖累積修為並拾取寶物！"
	},
	{
		"id": "kl_bag_and_meditate",
		"min_realm": 0,
		"require_story_min": 1,
		"title": "Túi Trữ Vật & Tọa Thiền Tu Luyện",
		"target_btn": "btn_quest_quick",
		"text": "Chủ nhân đã có chiến lợi phẩm đầu tiên! Mở [☰ Tính Năng] → [🎒 Túi] trang bị Pháp Bảo & Giáp Bộ (đủ 3 món cùng bộ hóa thân Giáp Thần), rồi chạm [🧘 Thiền] tại Tụ Linh Đài giữa Quảng Trường Tiên Thành để nhận x2 tốc độ Tu Vi!",
		"text_en": "You've claimed your first spoils, Master! Open [☰ Features] → [🎒 Bag] to equip Dharma Artifacts & Armor Sets (3 matching pieces unlock full Armor Transformation!), then tap [🧘 Meditate] at the Immortal City Grand Plaza for 2x Cultivation EXP!",
		"text_zh_tw": "主人已獲得首批戰利品！請開啟 [☰ 功能選單] → [🎒 背包] 穿戴法寶與套裝（穿齊三件觸發戰甲化身），再於仙城中央聚靈廣場點擊 [🧘 打坐] 享雙倍修為！"
	},
	{
		"id": "kl_tribulation_ready",
		"min_realm": 0,
		"require_tribulation": true,
		"title": "Lôi Kiếp Giáng Lâm — Đột Phá Đại Cảnh Giới!",
		"target_btn": "",
		"text": "Linh khí đan điền đã viên mãn Tầng 9! Hãy tới [⚡ Lôi Kiếp Đài] ở góc Đông-Nam Tiên Thành (hoặc chạm [🧭 Đi]) để đón Thiên Lôi đột phá Đại Cảnh Giới. Nhớ thủ sẵn Đan Hồi Máu phòng khi đạo lôi giáng xuống!",
		"text_en": "Your Dantian has reached Layer 9 perfection! Head to the [⚡ Tribulation Altar] in the southeast of Immortal City (or tap [🧭 Go]) to face Lightning Tribulation and break into the next Major Realm. Bring Origin-Gathering Elixirs to survive the bolts!",
		"text_zh_tw": "丹田靈氣已達第九層圓滿！請前往仙城東南方的 [⚡ 雷劫台]（或點擊 [🧭 前往]）迎接天雷突破大境界，切記備妥回血丹藥！"
	},
	{
		"id": "kl_unlock_truc_co",
		"min_realm": 1,
		"title": "Trúc Cơ Nhập Đạo — Ngự Khí Phi Hành & Tông Môn!",
		"target_btn": "btn_fly",
		"text": "Chúc mừng chủ nhân đột phá TRÚC CƠ KỲ!\n• Mở khóa [Chiêu 2] và bí thuật [Ngự %s Phi Hành] — chạm nút Bay để đứng trên thân ta bay xuyên mây trời (tốn MP, cẩn thận kẻo cạn MP rơi từ trên cao)!\n• 6 Đại Tông Môn & Tổ Đội cũng đã khai mở tại Tiên Thành!",
		"text_en": "Congratulations on reaching FOUNDATION ESTABLISHMENT!\n• Skill 2 and [%s Artifact Flight] are now unlocked — tap Fly to ride atop me through the clouds (consumes MP; watch out for falling from great heights)!\n• The Six Great Sects & Parties are now open in Immortal City!",
		"text_zh_tw": "恭賀主人突破【築基期】！\n• 第二招與【御 %s 飛行】正式解鎖——點擊御空即可腳踏吾身穿梭雲海（御器飛行會消耗靈力，留意高空耗盡墜落）！\n• 仙城六大宗門與組隊系統亦已同步開啟！"
	},
	{
		"id": "kl_unlock_kim_dan",
		"min_realm": 2,
		"title": "Kim Đan Đại Đạo — Lôi Đài & Săn Vương Thú Thu Thú Cưỡi!",
		"target_btn": "btn_mount_quick",
		"text": "Chúc mừng chủ nhân ngưng tụ KIM ĐAN!\n• Khai mở [Chiêu 3], [Lôi Đài 42 Tầng & Top 100 PvP], và [Luyện Công Pháp]!\n• Thực lực đã đủ đơn đấu Yêu Vương Trấn Góc tại 4 vùng trên Đại Đảo Hạ Giới (Đồng Bằng, Rừng Rậm, Đầm Lầy, Sa Mạc) để đoạt [Mảnh Thiên Đạo] & thu phục [Thú Cưỡi]!",
		"text_en": "Congratulations on forming your GOLDEN CORE!\n• Skill 3, the [42-Floor Sword Arena & Top 100 PvP], and [Technique Cultivation] are unlocked!\n• You are now strong enough to solo Beast Kings across the 4 zones of the Lower Realm Great Island (Plains, Forest, Swamp, Desert) for [Heavenly Dao Shards] & [Spirit Mounts]!",
		"text_zh_tw": "恭賀主人凝結【金丹】！\n• 第三招、【四十二層論劍擂台與百強榜】及【功法修煉】正式開啟！\n• 此刻實力已足單挑下界大島四大生態區（平原、古林、幽澤、赤沙）的鎮角妖王，奪取【天道碎片】並收服【坐騎】！"
	},
	{
		"id": "kl_unlock_nguyen_anh",
		"min_realm": 3,
		"title": "Nguyên Anh Xuất Khiếu — Đại Chiêu 4 & Linh Sủng!",
		"target_btn": "btn_skill4",
		"text": "Nguyên Anh đã thành! Chủ nhân chính thức khai mở [Tuyệt Kỹ Chiêu 4] uy lực hủy thiên diệt địa cùng hệ thống [Linh Sủng Đồng Hành] trợ chiến. [☠ Thiên Ma Huyết Đài] ngay trung tâm Đại Đảo Hạ Giới đang chờ chủ nhân chinh phạt!",
		"text_en": "Your Nascent Soul is born! [Ultimate Skill 4] and [Spirit Companion Pets] are now unlocked. The [☠ Heavenly Demon Blood Altar] at the center of the Lower Great Island awaits your conquest!",
		"text_zh_tw": "元嬰已成！主人正式解鎖毀天滅地的【第四絕技】與【靈寵助戰】系統，下界大島中央的【☠ 天魔血台】正待您前去征伐！"
	},
	{
		"id": "kl_unlock_hoa_than",
		"min_realm": 4,
		"title": "Hóa Thần Cảnh — Khai Mở Pháp Tướng Uy Chấn Thiên Địa!",
		"target_btn": "btn_phap_tuong_toggle",
		"text": "Thần thức hóa hư! [PHÁP TƯỚNG HÓA THẦN] đã hiện hình phía sau lưng chủ nhân! Chủ nhân có thể chạm nút [✦ PT:Bật/Tắt] ngay dưới khung chân dung để ẩn/hiện Pháp Tướng bất cứ lúc nào!",
		"text_en": "Divine Sense manifests! Your [SOUL FORMATION DAO AVATAR] now towers behind you! Tap [✦ Avatar:On/Off] below your portrait anytime to toggle its display!",
		"text_zh_tw": "神識化虛！【化神法相】已威嚴現身於主人身後！可隨時點擊頭像下方的 [✦ 法相:開／關] 自由切換顯示！"
	},
	{
		"id": "kl_unlock_thuong_gioi",
		"min_realm": 5,
		"title": "Luyện Hư Phi Thăng — Thượng Giới & 12 Mảnh Thiên Đạo!",
		"target_btn": "",
		"text": "Chủ nhân đã đạt LUYỆN HƯ KỲ! Hãy tới [🌀 Đại Truyền Tống Trận] mở cổng sang [Đại Đảo Thượng Giới], hợp luyện trang bị Tiên Phẩm cùng Yêu Đan và săn đủ 12 Yêu Vương Tam Giới để quy tụ 12 Mảnh Thiên Đạo!",
		"text_en": "You have ascended to VOID REFINEMENT! Step into the [🌀 Grand Teleport Array] to enter the [Upper Realm Great Island], forge Immortal-Grade gear with Beast Cores, and hunt the 12 Beast Kings to unite all 12 Heavenly Dao Shards!",
		"text_zh_tw": "主人已踏入【煉虛期】！請前往【🌀 大傳送陣】傳送至【上界大島】，以妖丹合煉仙品裝備並討伐三界十二妖王，集齊十二塊天道碎片！"
	}
]

var _hud_ref: Node = null
var _root: Control = null
var _card: PanelContainer = null
var _icon_rect: TextureRect = null
var _spirit_name_lbl: Label = null
var _title_lbl: Label = null
var _body_lbl: Label = null
var _btn_ok: Button = null
var _btn_replay_list: Button = null
var _arrow_lbl: Label = null
var _highlight_panel: Panel = null
var _target_control: Control = null
var _active_guide_id: String = ""
var _pulse_time: float = 0.0
var _check_accum: float = 0.0
var _is_showing: bool = false
var _replay_popup: PanelContainer = null

func setup_with_hud(hud_node: Node) -> void:
	_hud_ref = hud_node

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
	if is_instance_valid(_btn_replay_list):
		_btn_replay_list.text = _lt("KL_BTN_GUIDE")
	if is_instance_valid(_btn_ok):
		_btn_ok.text = _lt("KL_BTN_OK")
	if is_instance_valid(_replay_popup):
		_replay_popup.queue_free()
		_replay_popup = null
	if _is_showing and not _active_guide_id.is_empty():
		show_milestone(_active_guide_id, false)

func _ready() -> void:
	layer = 72
	_build_ui()
	visible = false
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "KhiLinhRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Khung sáng nhấp nháy bao quanh nút HUD mục tiêu
	_highlight_panel = Panel.new()
	_highlight_panel.name = "TargetHighlightRing"
	_highlight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hl_st := StyleBoxFlat.new()
	hl_st.bg_color = Color(1.0, 0.86, 0.25, 0.10)
	hl_st.border_color = Color(1.0, 0.88, 0.28, 0.96)
	hl_st.set_border_width_all(3)
	hl_st.set_corner_radius_all(14)
	_highlight_panel.add_theme_stylebox_override("panel", hl_st)
	_highlight_panel.visible = false
	_root.add_child(_highlight_panel)

	# Mũi tên chỉ thẳng vị trí nút mục tiêu
	_arrow_lbl = Label.new()
	_arrow_lbl.name = "TargetPointerArrow"
	_arrow_lbl.text = "▼"
	_arrow_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrow_lbl.add_theme_font_size_override("font_size", 32)
	_arrow_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28))
	_arrow_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 0.95))
	_arrow_lbl.add_theme_constant_override("outline_size", 5)
	_arrow_lbl.visible = false
	_root.add_child(_arrow_lbl)

	# Hộp thoại Khí Linh Cổ Phong Tu Tiên
	_card = PanelContainer.new()
	_card.name = "KhiLinhDialogueCard"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var is_mob: bool = UITheme.is_mobile()
	var card_w: float = 470.0 if is_mob else 520.0
	var card_h: float = 176.0 if is_mob else 188.0
	_card.custom_minimum_size = Vector2(card_w, card_h)
	_card.size = Vector2(card_w, card_h)
	UITheme.apply_ancient_window(_card, Vector2(card_w, card_h))
	_root.add_child(_card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_card.add_child(hbox)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(88, 0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 4)
	hbox.add_child(left_col)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(78, 78)
	var ifr := StyleBoxFlat.new()
	ifr.bg_color = Color(0.06, 0.11, 0.20, 0.92)
	ifr.border_color = UITheme.GOLD_BRIGHT
	ifr.set_border_width_all(2)
	ifr.set_corner_radius_all(39)
	icon_frame.add_theme_stylebox_override("panel", ifr)
	left_col.add_child(icon_frame)

	_icon_rect = TextureRect.new()
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.custom_minimum_size = Vector2(64, 64)
	icon_frame.add_child(_icon_rect)

	_spirit_name_lbl = Label.new()
	_spirit_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spirit_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spirit_name_lbl.custom_minimum_size = Vector2(84, 0)
	_spirit_name_lbl.add_theme_font_size_override("font_size", 11)
	_spirit_name_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	left_col.add_child(_spirit_name_lbl)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	hbox.add_child(right_col)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.custom_minimum_size = Vector2(320, 0)
	right_col.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(320, 0)
	_body_lbl.add_theme_font_size_override("font_size", 12)
	_body_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	right_col.add_child(_body_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 8)
	right_col.add_child(btn_row)

	_btn_replay_list = Button.new()
	_btn_replay_list.text = _lt("KL_BTN_GUIDE")
	_btn_replay_list.custom_minimum_size = Vector2(142, 32)
	_btn_replay_list.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(_btn_replay_list, false)
	_btn_replay_list.pressed.connect(open_guide_menu)
	btn_row.add_child(_btn_replay_list)

	_btn_ok = Button.new()
	_btn_ok.text = _lt("KL_BTN_OK")
	_btn_ok.custom_minimum_size = Vector2(114, 32)
	_btn_ok.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(_btn_ok, true)
	_btn_ok.pressed.connect(dismiss_current_guide)
	btn_row.add_child(_btn_ok)

func get_spirit_profile(player_class: String = "") -> Dictionary:
	var cls_key: String = VatPham.normalize_class_key(player_class if not player_class.is_empty() else Global.selected_class)
	return SPIRIT_PROFILES.get(cls_key, SPIRIT_PROFILES["Kiếm Tu"])

func check_and_trigger_milestones() -> String:
	if _is_showing:
		return ""
	if Global.is_auth_screen_active() or bool(Global.get_meta("network_disconnected_lock", false)):
		return ""
	var r_idx: int = Global.realm_index
	var qm := get_node_or_null("/root/QuestManager")
	var story1_done: bool = false
	if qm and ("quest_progress" in qm):
		var qp: Dictionary = qm.get("quest_progress")
		var s1: Dictionary = qp.get("story_1", {})
		story1_done = bool(s1.get("claimed", false)) or int(s1.get("current", 0)) >= 5

	for m in MILESTONES:
		var gid: String = str(m["id"])
		if Global.has_seen_khi_linh_guide(gid):
			continue
		if r_idx < int(m.get("min_realm", 0)):
			continue
		if int(m.get("require_story_min", 0)) >= 1 and not story1_done:
			continue
		if bool(m.get("require_tribulation", false)) and not (Global.is_ready_for_tribulation or Global.sub_layer >= 9):
			continue
		show_milestone(gid)
		return gid
	return ""

func show_milestone(guide_id: String, mark_seen_now: bool = true) -> bool:
	var found: Dictionary = {}
	for m in MILESTONES:
		if str(m["id"]) == guide_id:
			found = m
			break
	if found.is_empty():
		return false

	var prof := get_spirit_profile()
	var sp_name: String = str(prof["spirit_name"])
	var wp_name: String = str(prof["weapon"])
	var icon_path: String = str(prof["icon"])
	if is_instance_valid(_icon_rect) and ResourceLoader.exists(icon_path):
		_icon_rect.texture = load(icon_path) as Texture2D
	var loc_kl := get_node_or_null("/root/Loc")
	var lang_kl: String = str(loc_kl.call("get_language")) if (loc_kl and loc_kl.has_method("get_language")) else "vi"
	var sp_disp: String = str(loc_kl.call("tx", sp_name)) if (loc_kl and loc_kl.has_method("tx")) else sp_name
	var wp_disp: String = str(loc_kl.call("tx", wp_name)) if (loc_kl and loc_kl.has_method("tx")) else wp_name

	if is_instance_valid(_spirit_name_lbl):
		_spirit_name_lbl.text = "✦ %s" % sp_disp
		_spirit_name_lbl.add_theme_color_override("font_color", prof.get("color", Color(0.55, 0.95, 1.0)))
	if is_instance_valid(_title_lbl):
		var raw_t_kl: String = str(found["title"])
		_title_lbl.text = "✨ " + (str(loc_kl.call("tx", raw_t_kl)) if (loc_kl and loc_kl.has_method("tx")) else raw_t_kl)

	var text_key: String = "text_en" if lang_kl == "en" else ("text_zh_tw" if lang_kl == "zh_TW" else "text")
	var raw_txt: String = str(found.get(text_key, found["text"]))
	if "%s" in raw_txt:
		var use_wp: bool = ("Ngự %s" in raw_txt) or ("Artifact Flight" in raw_txt) or ("御 %s" in raw_txt)
		raw_txt = raw_txt % (wp_disp if use_wp else sp_disp)
	if is_instance_valid(_body_lbl):
		_body_lbl.text = raw_txt

	_target_control = null
	var target_prop: String = str(found.get("target_btn", ""))
	if not target_prop.is_empty() and is_instance_valid(_hud_ref):
		var cand = _hud_ref.get(target_prop)
		if cand is Control and is_instance_valid(cand):
			_target_control = cand as Control

	_active_guide_id = guide_id
	_is_showing = true
	visible = true
	if mark_seen_now:
		Global.mark_khi_linh_guide_seen(guide_id)
	_position_card_and_arrow()
	GameSFX.play("rune", -5.0)
	return true

func dismiss_current_guide() -> void:
	_is_showing = false
	_target_control = null
	_active_guide_id = ""
	if is_instance_valid(_highlight_panel):
		_highlight_panel.visible = false
	if is_instance_valid(_arrow_lbl):
		_arrow_lbl.visible = false
	if is_instance_valid(_replay_popup):
		_replay_popup.visible = false
	visible = false
	GameSFX.play("click", -6.0)

func open_guide_menu() -> void:
	if not is_instance_valid(_replay_popup):
		_replay_popup = PanelContainer.new()
		_replay_popup.name = "KhiLinhReplayPopup"
		UITheme.apply_ancient_window(_replay_popup, Vector2(460, 390))
		_root.add_child(_replay_popup)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		_replay_popup.add_child(vb)

		var top := HBoxContainer.new()
		vb.add_child(top)
		var tl := Label.new()
		tl.text = _lt("KL_REPLAY_TITLE")
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.add_theme_font_size_override("font_size", 14)
		tl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		top.add_child(tl)
		var cl := Button.new()
		UITheme.apply_close_button(cl)
		cl.pressed.connect(func():
			_replay_popup.visible = false
			if not _is_showing:
				visible = false
		)
		top.add_child(cl)
		vb.add_child(UITheme.make_header_divider())

		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(sc)
		var list_vb := VBoxContainer.new()
		list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_vb.add_theme_constant_override("separation", 6)
		sc.add_child(list_vb)

		for m in MILESTONES:
			var gid: String = str(m["id"])
			var b := Button.new()
			b.text = "✦ " + _ltx(str(m["title"]))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 36)
			b.focus_mode = Control.FOCUS_NONE
			UITheme.apply_gold_button(b, false)
			b.pressed.connect(func():
				_replay_popup.visible = false
				show_milestone(gid, false)
			)
			list_vb.add_child(b)

	visible = true
	_replay_popup.visible = true
	var vp := get_viewport().get_visible_rect().size
	_replay_popup.position = Vector2(
		clampf((vp.x - _replay_popup.size.x) * 0.5, 16.0, maxf(16.0, vp.x - _replay_popup.size.x - 16.0)),
		clampf((vp.y - _replay_popup.size.y) * 0.5, 16.0, maxf(16.0, vp.y - _replay_popup.size.y - 16.0))
	)
	_replay_popup.move_to_front()

func _position_card_and_arrow() -> void:
	if not is_instance_valid(_card) or get_viewport() == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var cw: float = minf(_card.custom_minimum_size.x, vp.x - 28.0)
	var ch: float = _card.custom_minimum_size.y
	_card.size = Vector2(cw, ch)
	# Đặt hộp thoại Khí Linh phía trên-giữa màn hình (không che cụm nút đánh bên phải hoặc joystick bên trái)
	_card.position = Vector2(
		clampf((vp.x - cw) * 0.5, 14.0, maxf(14.0, vp.x - cw - 14.0)),
		clampf(vp.y * 0.16, 56.0, maxf(56.0, vp.y - ch - 110.0))
	)
	_update_pointer_arrow()

func _update_pointer_arrow() -> void:
	if not _is_showing or not is_instance_valid(_target_control) or not _target_control.is_visible_in_tree():
		if is_instance_valid(_highlight_panel):
			_highlight_panel.visible = false
		if is_instance_valid(_arrow_lbl):
			_arrow_lbl.visible = false
		return
	var rect: Rect2 = _target_control.get_global_rect()
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var pad: float = 6.0 + sin(_pulse_time * 6.0) * 3.0
	_highlight_panel.visible = true
	_highlight_panel.position = rect.position - Vector2(pad, pad)
	_highlight_panel.size = rect.size + Vector2(pad * 2.0, pad * 2.0)

	var bob: float = sin(_pulse_time * 7.0) * 6.0
	_arrow_lbl.visible = true
	if rect.position.y > 70.0:
		_arrow_lbl.text = "▼"
		_arrow_lbl.position = Vector2(rect.position.x + rect.size.x * 0.5 - 18.0, rect.position.y - 44.0 + bob)
	else:
		_arrow_lbl.text = "▲"
		_arrow_lbl.position = Vector2(rect.position.x + rect.size.x * 0.5 - 18.0, rect.position.y + rect.size.y + 6.0 - bob)

func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _is_showing:
		_pulse_time += delta
		_update_pointer_arrow()
		return
	_check_accum += delta
	if _check_accum >= 1.6:
		_check_accum = 0.0
		check_and_trigger_milestones()
