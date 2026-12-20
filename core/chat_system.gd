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

const WORLD_RUMORS: Array[Dictionary] = [
	# [Thiên Cơ] — Cốt truyện, Thiên Đạo, Bí Cảnh, Độ Kiếp
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Thiên Đạo Đỉnh vỡ thành 12 Mảnh Thiên Đạo rơi vào tay 12 Yêu Vương Tam Giới — ai quy tụ đủ sẽ chấn hưng tiên lộ!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Mỗi Yêu Vương Trấn Góc khi bị hạ gục lần đầu chắc chắn rơi Mảnh Thiên Đạo riêng biệt của vùng đất đó."},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Trước khi bước lên Lôi Kiếp Đài độ kiếp, chư vị nhớ trang bị Trận Bàn và chuẩn bị sẵn Đan Hồi Máu!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Đạt Trúc Cơ Kỳ có thể Ngự Khí Phi Hành [V] đứng trên Khí Linh bản mệnh bay xuyên mây trời!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Pháp Tướng Cảnh Giới chính thức thức tỉnh từ Hóa Thần Kỳ — có thể bật/tắt ngay dưới khung chân dung."},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Lôi Đài 42 Tầng và Đấu Pháp Đài Top 100 chỉ khai mở cho tu sĩ từ Kim Đan Kỳ trở lên!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Đạt Kim Đan Kỳ đủ sức đơn đấu Yêu Vương Hạ Giới để đoạt Yêu Đan và thu phục Thú Cưỡi [M]!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Nghe nói trên Thượng Giới có Tà Tu biết ngự không tuần tra — nhớ cảnh giác khi bay qua Đầm Lầy và Sa Mạc!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Bốn loài Thần Thú Bay (Kỳ Lân, Ứng Long, Cùng Kỳ, Chu Tước) có thể phi hành trực tiếp không tốn linh lực mây!"},
	{"tag": "Thiên Cơ", "col": "#ffaa44", "msg": "Hồ sen tại Rừng Rậm và các sườn đồi Đại Đảo thường xuất hiện mạch Linh Chi và Tuyết Liên cực quý."},
	# [Tiên Thành] — Đời sống Tiên Thành, Tông Môn, Luyện Chế
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Tọa thiền [Z] ngay giữa Quảng Trường Tiên Thành được nhân đôi tốc độ hấp thụ Tu Vi!"},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Dược Lão nhắc nhở: phối 1 Chủ Dược + 2 Phụ Dược cùng phẩm giúp tỷ lệ Luyện Đan đạt trọn 100%!"},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Thiết Tâm Chân Nhân vừa khai lò mới: rèn trọn bộ Giáp Kim Long, Huyết Long hoặc Chu Tước cần thêm Yêu Đan cùng bậc."},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Huyền Cơ Trưởng Lão đang luận đạo tại Trận Pháp Đài — đạo hữu có thể tới trò chuyện giải tỏa nghi hoặc!"},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Cả 9 vị trưởng lão và dân cư Tiên Thành đều sẵn sàng đàm đạo — chạm chọn Trò Chuyện để khám phá bí ẩn Tam Giới."},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Tàng Kinh Các lưu giữ 6 hệ Công Pháp chuyên tu: Huyết Long, Tru Tiên, Kim Cang, Thái Thanh, Ngự Phong và Hỗn Độn."},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Quảng Trường Tiên Thành thuộc Khu An Toàn tuyệt đối — cấm PK đồ sát, đạo hữu cứ an tâm giao lưu kết bạn!"},
	{"tag": "Tiên Thành", "col": "#66ffcc", "msg": "Thanh Vân Đạo Tổ mở cửa thu nhận đệ tử 6 Đại Tông Môn cho mọi tu sĩ từ Trúc Cơ Kỳ trở lên."},
	# [Thương Hội] — Kinh tế, Đấu Giá, Phường Thị
	{"tag": "Thương Hội", "col": "#ffd54f", "msg": "Sàn Đấu Giá Vạn Bảo xác thực 100% giao dịch qua Server — trao đổi trang bị hiếm bằng Linh Thạch Không Khóa an toàn tuyệt đối!"},
	{"tag": "Thương Hội", "col": "#ffd54f", "msg": "Nhặt được Pháp Bảo cực phẩm lệch hệ phái? Đem lên Sàn Đấu Giá bán cho đạo hữu khác để thu về Linh Thạch Không Khóa!"},
	{"tag": "Thương Hội", "col": "#ffd54f", "msg": "Thiên Cơ Phường Thị cập nhật hàng hóa chuẩn theo từng giới vực Hạ – Thượng – Tiên, hỗ trợ bán gọn đồ dư thừa."},
	{"tag": "Thương Hội", "col": "#ffd54f", "msg": "Phân giải trang bị dư thừa hoàn lại khoáng thạch tinh khiết, tránh lãng phí tài nguyên trên đường tu luyện."},
	{"tag": "Thương Hội", "col": "#ffd54f", "msg": "Săn Boss Thế Giới mỗi chu kỳ là cách nhanh nhất kiếm Linh Thạch Không Khóa và Chân Long Tinh Huyết!"},
	{"tag": "Thương Hội", "col": "#ffd54f", "msg": "Đá Bảo Hộ giúp bảo toàn cấp cường hóa khi đập trang bị từ +6 lên +15 — đừng quên thủ sẵn trong túi!"}
]

const AI_WORLD_CHATTER: Array[Dictionary] = [
	{"sender": "Lâm Phong",        "msg": "Có đạo hữu nào đang ở Đồng Bằng Hạ Giới không? Lập tổ đội đi săn Yêu Vương chung cho nhanh!"},
	{"sender": "Bạch Tuyết Nhi",   "msg": "Vừa đột phá Trúc Cơ xong, đứng lên Phất Trần bay xuyên đám mây trên Tiên Thành đẹp quá trời!"},
	{"sender": "Trần Mạc",         "msg": "Mới rèn đủ 3 món bộ Giáp Kim Long, trâu hẳn ra luôn anh em ạ!"},
	{"sender": "Diệp Thanh Huyền", "msg": "Ai dư Linh Chi Thượng Phẩm không? Treo lên Đấu Giá mình mua về luyện đan 100% với!"},
	{"sender": "Mộ Dung Yên",      "msg": "Vừa leo xong tầng 15 Lôi Đài nhận được quyển Công Pháp Ngự Phong ngon quá chừng!"},
	{"sender": "Lâm Phong",        "msg": "Đã gom được 3/12 Mảnh Thiên Đạo rồi, còn thiếu mảnh Đầm Lầy Hạ Giới nữa thôi!"},
	{"sender": "Bạch Tuyết Nhi",   "msg": "Lúc nãy nói chuyện với Thanh Hư Ẩn Sĩ bên gốc đào, ông ấy kể chuyện Thiên Đạo Đỉnh cuốn thật sự."},
	{"sender": "Trần Mạc",         "msg": "May quá trước khi độ kiếp Kim Đan kịp thủ 5 viên Tụ Nguyên Đan, đạo lôi thứ 3 giật muốn bay màu!"},
	{"sender": "Diệp Thanh Huyền", "msg": "Ngồi thiền giữa Quảng Trường x2 Tu Vi đúng là chân ái, vừa chill ngắm trăng vừa lên tầng!"},
	{"sender": "Mộ Dung Yên",      "msg": "Boss Yêu Vương Sa Mạc vừa rơi cho mình cây Thanh Vân Kiếm cực phẩm mà mình đang rèn bộ khác, lát mang ra Đấu Giá nhé!"}
]

const WORLD_RUMORS_EN: Array[Dictionary] = [
	{"tag": "Heavenly Secret", "col": "#ffaa44", "msg": "12 Heavenly Dao Shards fell to the 12 Beast Kings across the Three Realms — unite them all to reforge the Dao!"},
	{"tag": "Heavenly Secret", "col": "#ffaa44", "msg": "Reach Foundation Establishment to ride your Bonded Weapon Spirit straight through the translucent sky clouds!"},
	{"tag": "Heavenly Secret", "col": "#ffaa44", "msg": "Your Dao Avatar awakens at Soul Formation — toggle it anytime beneath your portrait."},
	{"tag": "Heavenly Secret", "col": "#ffaa44", "msg": "The 42-Floor Sword Arena and Top 100 PvP Leaderboard open at Core Formation!"},
	{"tag": "Immortal City",   "col": "#66ffcc", "msg": "Meditating at the Grand Plaza grants 2x Cultivation EXP!"},
	{"tag": "Immortal City",   "col": "#66ffcc", "msg": "Elder Yao's tip: pair 1 Primary Herb with 2 matching Auxiliary Herbs for a 100% Alchemy success rate!"},
	{"tag": "Immortal City",   "col": "#66ffcc", "msg": "All 9 Pavilion Elders and city residents can now converse freely — tap Converse to uncover Xianxia lore!"},
	{"tag": "Merchant Guild",  "col": "#ffd54f", "msg": "Myriad Treasures Auction is 100% Server-verified — trade rare gear safely using Unbound Spirit Stones!"},
	{"tag": "Merchant Guild",  "col": "#ffd54f", "msg": "Slay World Bosses for direct Unbound Spirit Stone drops and True Dragon Essence Blood!"}
]

const WORLD_RUMORS_ZHTW: Array[Dictionary] = [
	{"tag": "天機", "col": "#ffaa44", "msg": "十二塊天道碎片散落三界十二妖王手中，集齊即可重鑄天道鼎證道成聖！"},
	{"tag": "天機", "col": "#ffaa44", "msg": "突破築基期即可御器飛行，腳踏本命器靈穿梭雲海薄霧！"},
	{"tag": "天機", "col": "#ffaa44", "msg": "化神法相將於化神期正式覺醒，可於頭像下方隨時切換顯示！"},
	{"tag": "天機", "col": "#ffaa44", "msg": "四十二層論劍擂台與百強榜於金丹期正式開啟，靜候群雄挑戰！"},
	{"tag": "仙城", "col": "#66ffcc", "msg": "於仙城廣場打坐修煉可享雙倍修為加成！"},
	{"tag": "仙城", "col": "#66ffcc", "msg": "藥老提醒：煉丹投入 1 份主藥與 2 份同品輔藥，成丹率直達 100%！"},
	{"tag": "仙城", "col": "#66ffcc", "msg": "仙城九位長老與街坊居民皆可自由論道交談，歡迎前往探索三界秘辛！"},
	{"tag": "商會", "col": "#ffd54f", "msg": "萬寶拍賣行全程伺服器驗證，使用非綁定靈石安全競標極品法寶！"},
	{"tag": "商會", "col": "#ffd54f", "msg": "討伐世界首領可直接獲得非綁定靈石與真龍精血！"}
]

const AI_WORLD_CHATTER_EN: Array[Dictionary] = [
	{"sender": "Lin Feng",      "msg": "Anyone in the Lower Plains? Let's form a Party and hunt the Gale Wolf King together!"},
	{"sender": "Bai Xuening",   "msg": "Just reached Foundation Establishment — riding my Spirit Whisk through the clouds above Immortal City looks amazing!"},
	{"sender": "Chen Mo",       "msg": "Finally forged the full 3-piece Golden Dragon Armor set, my DEF skyrocketed!"},
	{"sender": "Ye Qingxuan",   "msg": "Looking for High-Grade Spirit Lingzhi on the Auction House to brew 100% Elixirs!"},
	{"sender": "Murong Yan",    "msg": "Already collected 3/12 Heavenly Dao Shards — heading to the Mystic Swamp next!"}
]

const AI_WORLD_CHATTER_ZHTW: Array[Dictionary] = [
	{"sender": "林風",   "msg": "有道友在下界平原嗎？一起組隊討伐玄風狼王吧！"},
	{"sender": "白雪凝", "msg": "剛突破築基，腳踏拂塵穿過仙城雲海的風景實在太美了！"},
	{"sender": "陳默",   "msg": "終於鍛造出三件金龍套裝，防禦力直接暴漲一大截！"},
	{"sender": "葉清玄", "msg": "拍賣行有人要賣上品靈芝嗎？收來湊滿 100% 成丹率！"},
	{"sender": "慕容煙", "msg": "已集齊 3/12 塊天道碎片，準備動身前往幽澤挑戰下尊妖王！"}
]

var ambient_world_chat_enabled: bool = true
var _last_rumor_idx: int = -1
var _last_ai_chat_idx: int = -1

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
		ambient_timer = randf_range(38.0, 68.0)
		if ambient_world_chat_enabled and not Global.is_auth_screen_active():
			_emit_standardized_world_chatter()

func _emit_standardized_world_chatter() -> void:
	var loc_w := get_node_or_null("/root/Loc")
	var lang_w: String = str(loc_w.call("get_language")) if (loc_w and loc_w.has_method("get_language")) else "vi"
	var real_peers: int = get_tree().get_nodes_in_group("remote_player").size() if get_tree() else 0
	var ai_pool: Array[Dictionary] = AI_WORLD_CHATTER if lang_w == "vi" else (AI_WORLD_CHATTER_EN if lang_w == "en" else AI_WORLD_CHATTER_ZHTW)
	var rumor_pool: Array[Dictionary] = WORLD_RUMORS if lang_w == "vi" else (WORLD_RUMORS_EN if lang_w == "en" else WORLD_RUMORS_ZHTW)
	var world_tag: String = "Thế Giới" if lang_w == "vi" else ("World" if lang_w == "en" else "世界")

	# Khi server mới còn ít người chơi (< 6), xen kẽ 45% tin nhắn Đạo Hữu AI trò chuyện tự nhiên cho đỡ vắng!
	if real_peers < 6 and randf() < 0.45 and not ai_pool.is_empty():
		var idx_ai: int = randi() % ai_pool.size()
		if idx_ai == _last_ai_chat_idx:
			idx_ai = (idx_ai + 1) % ai_pool.size()
		_last_ai_chat_idx = idx_ai
		var row_ai: Dictionary = ai_pool[idx_ai]
		_append_formatted_line("[color=#ffbe42][%s][/color] [color=#88eeff][b]%s:[/b][/color] %s" % [world_tag, str(row_ai["sender"]), str(row_ai["msg"])])
		return
	if rumor_pool.is_empty():
		return
	var idx_r: int = randi() % rumor_pool.size()
	if idx_r == _last_rumor_idx:
		idx_r = (idx_r + 1) % rumor_pool.size()
	_last_rumor_idx = idx_r
	var r: Dictionary = rumor_pool[idx_r]
	_append_formatted_line("[color=%s][%s][/color] [color=#d8e2f0]%s[/color]" % [str(r["col"]), str(r["tag"]), str(r["msg"])])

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
		chat_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(12, 10, Color(1.0, 1.0, 1.0, 0.92)))
		if UITheme.load_ui_tex(UITheme.TEX_FRAME_DARK_GOLD) == null:
			UITheme.decorate_xianxia_panel(chat_panel, UITheme.GOLD_BRIGHT, 10.0, false)
		var ov := chat_panel.get_node_or_null("XianxiaOrnamentOverlay") as Control
		if ov:
			ov.visible = (UITheme.load_ui_tex(UITheme.TEX_FRAME_DARK_GOLD) == null)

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
	if is_instance_valid(header_title):
		header_title.text = _ltx("✦ TRUYỀN ÂM NGỌC GIẢN")
	if is_instance_valid(btn_send):
		btn_send.text = _ltx("Gửi")
	if is_instance_valid(btn_toggle_chat):
		if is_chat_hidden:
			btn_toggle_chat.text = _lt("CHAT_BTN_SHOW") if unread_count <= 0 else ("▲ (%d)" % unread_count)
		else:
			btn_toggle_chat.text = _lt("CHAT_BTN_HIDE")
	_set_channel(current_channel)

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
	header_title.text = _ltx("✦ TRUYỀN ÂM NGỌC GIẢN")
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
	btn_toggle_chat.text = _lt("CHAT_BTN_SHOW")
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
	btn_channel.text = _ltx("[Thế Giới]")
	btn_channel.custom_minimum_size = Vector2(84, 28)
	btn_channel.focus_mode = Control.FOCUS_NONE
	btn_channel.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(btn_channel, false)
	btn_channel.modulate = Color(1.0, 0.88, 0.38)
	btn_channel.pressed.connect(_toggle_channel)
	input_hbox.add_child(btn_channel)

	input_line = LineEdit.new()
	input_line.placeholder_text = _lt("CHAT_PH_WORLD")
	input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_line.max_length = 120
	input_line.add_theme_font_size_override("font_size", 12)
	_apply_input_style(input_line)
	input_line.text_submitted.connect(_on_text_submitted)
	input_line.focus_entered.connect(func(): is_typing = true)
	input_line.focus_exited.connect(func(): is_typing = false)
	input_hbox.add_child(input_line)

	btn_send = Button.new()
	btn_send.text = _ltx("Gửi")
	btn_send.custom_minimum_size = Vector2(50, 28)
	btn_send.focus_mode = Control.FOCUS_NONE
	btn_send.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(btn_send, true)
	btn_send.pressed.connect(func(): _on_text_submitted(input_line.text))
	input_hbox.add_child(btn_send)
	_position_chat_panel(false)
	var loc_c := get_node_or_null("/root/Loc")
	if loc_c and loc_c.has_signal("language_changed") and not loc_c.is_connected("language_changed", _on_language_changed):
		loc_c.connect("language_changed", _on_language_changed)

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
		btn_toggle_chat.text = _lt("CHAT_BTN_SHOW") if unread_count <= 0 else ("▲ (%d)" % unread_count)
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
		btn_toggle_chat.text = _lt("CHAT_BTN_HIDE")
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
			btn_channel.text = _ltx("[Thế Giới]")
			btn_channel.modulate = Color(1.0, 0.88, 0.38)
			if input_line: input_line.placeholder_text = _lt("CHAT_PH_WORLD")
		Channel.PARTY:
			btn_channel.text = _ltx("[Tổ Đội]")
			btn_channel.modulate = Color(0.35, 0.92, 1.0)
			if input_line: input_line.placeholder_text = _lt("CHAT_PH_PARTY")
		Channel.NEARBY:
			btn_channel.text = _ltx("[Khu Vực]")
			btn_channel.modulate = Color(0.45, 1.0, 0.55)
			if input_line: input_line.placeholder_text = _lt("CHAT_PH_NEARBY")
		Channel.GUILD:
			btn_channel.text = _ltx("[Bang Phái]")
			btn_channel.modulate = Color(0.85, 0.45, 1.0)
			if input_line: input_line.placeholder_text = _lt("CHAT_PH_GUILD")
		Channel.WHISPER:
			var t_lbl := whisper_target if not whisper_target.is_empty() else _lt("CHAT_CH_WHISPER")
			btn_channel.text = "[%s]" % t_lbl.substr(0, mini(10, t_lbl.length()))
			btn_channel.modulate = Color(1.0, 0.55, 0.82)
			if input_line:
				input_line.placeholder_text = _lt("CHAT_PH_WHISPER_TO", [whisper_target]) if not whisper_target.is_empty() else _lt("CHAT_PH_WHISPER_HINT")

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
			add_system_message(_lt("CHAT_ERR_W_SYNTAX"))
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
			add_system_message(_lt("CHAT_ERR_WORLD_CD", ["%.1f" % world_cd_timer]))
			return
		world_cd_timer = WORLD_CHAT_COOLDOWN
		_dispatch_world_chat(sender_name, realm_str, msg)
	elif target_channel == Channel.PARTY:
		var pm := get_node_or_null("/root/PartyManager")
		var my_party_id: String = str(pm.get("party_id")) if pm and pm.get("party_id") != null else ""
		if my_party_id.is_empty():
			add_system_message(_lt("CHAT_ERR_NO_PARTY"))
			return
		_dispatch_party_chat(my_party_id, sender_name, realm_str, msg)
	elif target_channel == Channel.GUILD:
		var sm := get_node_or_null("/root/SocialManager")
		if not sm or not sm.has_method("has_guild") or not sm.has_guild():
			add_system_message(_lt("CHAT_ERR_NO_GUILD"))
			return
		_dispatch_guild_chat(sm.get_guild_name(), sender_name, realm_str, msg)
	elif target_channel == Channel.WHISPER:
		if custom_whisper_to.is_empty():
			add_system_message(_lt("CHAT_ERR_NO_WHISPER"))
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
			var reply := _lt("CHAT_SIM_REPLY_DEF")
			var low_m := msg.to_lower()
			if "giao dịch" in low_m or "mua" in low_m or "trade" in low_m or "buy" in low_m or "交易" in msg:
				reply = _lt("CHAT_SIM_REPLY_TRADE")
			elif "tỷ thí" in low_m or "solo" in low_m or "duel" in low_m or "spar" in low_m or "切磋" in msg:
				reply = _lt("CHAT_SIM_REPLY_DUEL")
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
	var final_line: String = bbcode_line
	var loc_c := get_node_or_null("/root/Loc")
	if loc_c and loc_c.has_method("tx"):
		final_line = str(loc_c.call("tx", bbcode_line))
	chat_log.append_text(final_line + "\n")
	if chat_log.get_paragraph_count() > MAX_MESSAGES:
		chat_log.remove_paragraph(0)

	var rx := RegEx.new()
	rx.compile("\\[/?[^\\]]+\\]")
	_last_preview_plain = rx.sub(final_line, "", true).strip_edges()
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
		lbl3d.no_depth_test = true
		lbl3d.shaded = false
		lbl3d.render_priority = 20
		lbl3d.outline_render_priority = 19
		lbl3d.position = Vector3(0, 2.95, 0)
		lbl3d.font_size = 38
		lbl3d.pixel_size = 0.0056
		lbl3d.outline_size = 10
		lbl3d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl3d.width = 460.0
		lbl3d.modulate = Color(1.0, 0.96, 0.85)
		lbl3d.outline_modulate = Color(0.04, 0.04, 0.08, 0.98)
		var loc_b := get_node_or_null("/root/Loc")
		if loc_b and loc_b.has_method("get_language") and str(loc_b.call("get_language")) == "zh_TW" and loc_b.has_method("get_multilingual_font"):
			lbl3d.font = loc_b.call("get_multilingual_font") as Font
		target_node.add_child(lbl3d)
		var hold_sec: float = clampf(4.2 + float(text.length()) * 0.045, 5.0, 8.0)
		var tw3 := lbl3d.create_tween()
		tw3.tween_interval(hold_sec)
		tw3.tween_property(lbl3d, "modulate:a", 0.0, 0.85)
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
	var closest_npc: Node = null
	var best_dist: float = 13.0
	for npc in get_tree().get_nodes_in_group("npc"):
		if is_instance_valid(npc):
			var npc_pos_2d := Vector2.ZERO
			if npc is Node3D:
				var n3: Vector3 = (npc as Node3D).global_position
				npc_pos_2d = Vector2(n3.x, n3.z)
			elif npc is Node2D:
				npc_pos_2d = (npc as Node2D).global_position
			var d: float = npc_pos_2d.distance_to(player_pos)
			if d < best_dist:
				best_dist = d
				closest_npc = npc
	if is_instance_valid(closest_npc):
		var pid: String = str(closest_npc.call("get_effective_persona_id")) if closest_npc.has_method("get_effective_persona_id") else "tan_tu"
		var reply: String = NpcDialogueEngine.generate_reply(pid, msg, true)
		var short_b: String = reply.substr(0, 72) + ("..." if reply.length() > 72 else "")
		spawn_overhead_bubble(closest_npc, short_b)
		var npc_name: String = _ltx(str(closest_npc.get("npc_name"))) if closest_npc.get("npc_name") != null else _lt("CHAT_LOCAL_CULT")
		_append_formatted_line("[color=#73ff8c][Khu Vực][/color] [b]%s:[/b] %s" % [npc_name, reply])

func _get_local_player() -> Node:
	var players := get_tree().get_nodes_in_group("player")
	return players[0] if players.size() > 0 else null