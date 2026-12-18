extends Node
# ==============================================================================
# ONLINE SYSTEMS MANAGER — Bảng Xếp Hạng, Phúc Lợi/Điểm Danh, Danh Hiệu & Thành Tựu,
# Chế Độ PK & Tỷ Thí 1-1, Cài Đặt (Settings)
# ==============================================================================

signal title_changed(title_id: String)
signal pk_mode_changed(mode: int)
signal welfare_updated
signal settings_changed
signal duel_state_changed(active: bool, text: String)

const SAVE_FILE := "user://online_systems_data.json"

# --- 1. CHẾ ĐỘ PK & TỶ THÍ 1-1 ---
enum PKMode { PEACE, GUILD, SLAUGHTER }
var pk_mode: int = PKMode.PEACE
var duel_active: bool = false
var duel_opponent_name: String = ""
var duel_opponent_peer_id: int = -1
var duel_wins: int = 0
var duel_npc: Node = null

# --- 2. CÀI ĐẶT (SETTINGS) ---
var bgm_volume: float = 0.70
var sfx_volume: float = 0.85
var shadows_enabled: bool = true
var show_overhead_names: bool = true
var max_visible_players: int = 0 # 0 = Toàn bộ, 5 = 5 người, 10 = 10 người
var resolution_scale_pct: int = 100 # 75 | 85 | 100 (mặc định 85% trên Mobile, 100% trên PC)

# --- 3. PHÚC LỢI & ĐIỂM DANH HÀNG NGÀY ---
var checkin_days_claimed: int = 0 # 0..7
var last_checkin_date: String = ""
var online_seconds_today: float = 0.0
var online_date: String = ""
var online_milestones_claimed: Array[int] = []
var newbie_goals_claimed: Array[String] = []

const AD_REWARD_TIEN_NGOC: int = 5
const AD_MAX_CLAIMS_PER_WINDOW: int = 10
const AD_WINDOW_SECONDS: int = 43200
const AD_COOLDOWN_SECONDS: int = 30
var ad_claims_used: int = 0
var ad_window_start_unix: int = 0
var ad_last_claim_unix: int = 0

const CHECKIN_7_REWARDS: Array[Dictionary] = [
	{"day": 1, "label": "Ngày 1: 30 Linh Thạch (Khóa)", "lt": 30, "item": {}},
	{"day": 2, "label": "Ngày 2: 25 LT + 3 Hồi Linh Thảo", "lt": 25, "item": {"name": "Hạ phẩm Hồi Linh Thảo", "type": "Thảo Dược", "quality": "Hạ phẩm", "count": 3, "is_bound": true}},
	{"day": 3, "label": "Ngày 3: 60 Linh Thạch (Khóa)", "lt": 60, "item": {}},
	{"day": 4, "label": "Ngày 4: 45 LT + 2 Tụ Nguyên Đan (Trung)", "lt": 45, "item": {"name": "Trung phẩm Tụ Nguyên Đan", "type": "Đan Dược", "quality": "Trung phẩm", "count": 2, "hp_restore": 88, "exp_gain": 150, "is_bound": true}},
	{"day": 5, "label": "Ngày 5: 110 Linh Thạch (Khóa)", "lt": 110, "item": {}},
	{"day": 6, "label": "Ngày 6: 75 LT + 5 Huyền Thiết (Thượng)", "lt": 75, "item": {"name": "Thượng phẩm Huyền Thiết", "type": "Khoáng Thạch", "quality": "Thượng phẩm", "count": 5, "is_bound": true}},
	{"day": 7, "label": "Ngày 7: 280 LT + Cuồng Lực Đan", "lt": 280, "item": {"name": "Cực phẩm Cuồng Lực Đan", "type": "Đan Dược", "quality": "Cực phẩm", "count": 1, "perm_atk": 14, "exp_gain": 1200, "is_bound": true}},
]

const ONLINE_MILESTONES: Array[Dictionary] = [
	{"mins": 1, "label": "Online 1 phút: 15 LT", "lt": 15},
	{"mins": 5, "label": "Online 5 phút: 35 LT", "lt": 35},
	{"mins": 15, "label": "Online 15 phút: 65 LT", "lt": 65},
	{"mins": 30, "label": "Online 30 phút: 130 LT", "lt": 130},
]

# --- 4. DANH HIỆU & THÀNH TỰU (TITLES & ACHIEVEMENTS) ---
var unlocked_titles: Array[String] = ["tien_dao_so_thanh"]
var equipped_title_id: String = "tien_dao_so_thanh"
var pills_crafted_count: int = 0

const TITLES_DB: Array[Dictionary] = [
	{
		"id": "tien_dao_so_thanh",
		"name": "✦ Tiên Đạo Sơ Thành ✦",
		"desc": "Bước chân vào con đường tu tiên trường sinh.",
		"condition": "Mở khóa mặc định",
		"color": Color(0.55, 0.95, 1.0),
		"glow": Color(0.15, 0.65, 0.95),
		"bonus_atk": 5, "bonus_hp": 20, "bonus_def": 2,
		"stat_text": "+5 ATK · +20 HP · +2 DEF"
	},
	{
		"id": "vuot_thien_kiep",
		"name": "⚡ Vượt Thiên Kiếp ⚡",
		"desc": "Nghịch thiên cải mệnh, vượt qua Lôi Kiếp tiến vào Trúc Cơ trở lên.",
		"condition": "Đạt cảnh giới Trúc Cơ trở lên",
		"color": Color(1.0, 0.90, 0.30),
		"glow": Color(1.0, 0.65, 0.08),
		"bonus_atk": 25, "bonus_hp": 120, "bonus_def": 10,
		"stat_text": "+25 ATK · +120 HP · +10 DEF"
	},
	{
		"id": "sat_than_loi_dai",
		"name": "⚔ Sát Thần Lôi Đài ⚔",
		"desc": "Bất bại trên Lôi Đài & Tỷ Thí, uy danh chấn động tứ phương.",
		"condition": "Thắng ít nhất 1 trận Lôi Đài hoặc Tỷ Thí",
		"color": Color(1.0, 0.32, 0.28),
		"glow": Color(0.95, 0.12, 0.12),
		"bonus_atk": 45, "bonus_hp": 150, "bonus_def": 12,
		"stat_text": "+45 ATK · +150 HP · +12 DEF"
	},
	{
		"id": "de_nhat_luyen_dan",
		"name": "🔥 Đệ Nhất Luyện Đan Sư 🔥",
		"desc": "Hỏa hầu lô hỏa thuần thanh, luyện đan chấn động đan giới.",
		"condition": "Chọn phái Luyện Đan hoặc luyện thành công 1 viên Đan",
		"color": Color(0.32, 1.0, 0.58),
		"glow": Color(0.10, 0.80, 0.35),
		"bonus_atk": 20, "bonus_hp": 100, "bonus_def": 15,
		"stat_text": "+20 ATK · +100 HP · +15 DEF"
	},
	{
		"id": "thien_ha_de_nhat_bang",
		"name": "👑 Thiên Hạ Đệ Nhất Bang 👑",
		"desc": "Khai sơn lập phái, thống lĩnh quần hùng Tiên Giới.",
		"condition": "Thành lập hoặc gia nhập một Thế Lực (Bang Phái)",
		"color": Color(0.88, 0.45, 1.0),
		"glow": Color(0.62, 0.18, 0.95),
		"bonus_atk": 35, "bonus_hp": 180, "bonus_def": 15,
		"stat_text": "+35 ATK · +180 HP · +15 DEF"
	},
	{
		"id": "phu_kha_dich_quoc",
		"name": "💎 Phú Khả Địch Quốc 💎",
		"desc": "Tài phú ngập trời, Linh Thạch chất cao như núi.",
		"condition": "Sở hữu từ 3,000 Linh Thạch trở lên",
		"color": Color(1.0, 0.84, 0.25),
		"glow": Color(0.90, 0.62, 0.05),
		"bonus_atk": 18, "bonus_hp": 80, "bonus_def": 20,
		"stat_text": "+18 ATK · +80 HP · +20 DEF"
	},
	{
		"id": "van_nhan_me",
		"name": "🌸 Đạo Hữu Khắp Thiên Hạ 🌸",
		"desc": "Kết giao rộng rãi, đi tới đâu cũng có bằng hữu tương trợ.",
		"condition": "Có ít nhất 3 Đạo Hữu trong danh sách Kết Bạn",
		"color": Color(1.0, 0.60, 0.82),
		"glow": Color(0.95, 0.28, 0.58),
		"bonus_atk": 15, "bonus_hp": 90, "bonus_def": 12,
		"stat_text": "+15 ATK · +90 HP · +12 DEF"
	},
	{
		"id": "kim_dan_dai_dao",
		"name": "🐉 Kim Đan Đại Đạo 🐉",
		"desc": "Ngưng tụ Kim Đan, thoát thai hoán cốt bước lên hàng cường giả.",
		"condition": "Đạt cảnh giới Kim Đan trở lên",
		"color": Color(1.0, 0.58, 0.18),
		"glow": Color(1.0, 0.35, 0.05),
		"bonus_atk": 70, "bonus_hp": 300, "bonus_def": 28,
		"stat_text": "+70 ATK · +300 HP · +28 DEF"
	}
]

var _ach_check_timer: float = 2.0
var _online_autosave_timer: float = 20.0
var _last_applied_scene_id: int = 0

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

func is_mobile_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _ready() -> void:
	if is_mobile_device():
		shadows_enabled = false
		max_visible_players = 5
		resolution_scale_pct = 85
	load_data()
	if is_mobile_device() and not FileAccess.file_exists(SAVE_FILE):
		shadows_enabled = false
		max_visible_players = 5
		resolution_scale_pct = 85
	_ensure_online_date_fresh()
	apply_settings()
	if get_tree() and not get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.connect(_on_tree_node_added)
	var nm := get_node_or_null("/root/NetworkManager")
	if nm:
		if nm.has_signal("duel_started") and not nm.is_connected("duel_started", begin_pvp_duel):
			nm.connect("duel_started", begin_pvp_duel)
		if nm.has_signal("duel_ended") and not nm.is_connected("duel_ended", end_pvp_duel):
			nm.connect("duel_ended", end_pvp_duel)
		if nm.has_signal("duel_invite_result") and not nm.is_connected("duel_invite_result", _on_duel_invite_result):
			nm.connect("duel_invite_result", _on_duel_invite_result)
	call_deferred("check_all_achievements")

func _on_tree_node_added(node: Node) -> void:
	if node is ScrollContainer:
		var sc := node as ScrollContainer
		sc.scroll_deadzone = 12
		sc.follow_focus = false
		_patch_scroll_children_deferred.call_deferred(sc)
	elif node is Control and not (node is LineEdit) and not (node is TextEdit) and not (node is Slider):
		var p := node.get_parent()
		while p != null:
			if p is ScrollContainer:
				var c := node as Control
				if c.mouse_filter == Control.MOUSE_FILTER_STOP:
					c.mouse_filter = Control.MOUSE_FILTER_PASS
				break
			if p is CanvasLayer or p is Window:
				break
			p = p.get_parent()

func _patch_scroll_children_deferred(sc: Variant) -> void:
	if not is_instance_valid(sc) or not (sc is ScrollContainer):
		return
	var stack: Array[Node] = [sc as Node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			if ch is Control and not (ch is LineEdit) and not (ch is TextEdit) and not (ch is Slider):
				var c := ch as Control
				if c.mouse_filter == Control.MOUSE_FILTER_STOP:
					c.mouse_filter = Control.MOUSE_FILTER_PASS
			stack.append(ch)

func _process(delta: float) -> void:
	online_seconds_today += delta
	_online_autosave_timer -= delta
	if _online_autosave_timer <= 0.0:
		_online_autosave_timer = 20.0
		_ensure_online_date_fresh()
		save_data(false)
	_ach_check_timer -= delta
	if _ach_check_timer <= 0.0:
		_ach_check_timer = 3.0
		check_all_achievements()
		var scene := get_tree().current_scene if get_tree() else null
		if scene and scene.get_instance_id() != _last_applied_scene_id:
			apply_settings()

# ==============================================================================
# 1. DANH HIỆU & THÀNH TỰU
# ==============================================================================
func get_title_info(title_id: String) -> Dictionary:
	for t in TITLES_DB:
		if str(t["id"]) == title_id:
			return t
	return {}

func get_equipped_title_info() -> Dictionary:
	if equipped_title_id.is_empty():
		return {}
	return get_title_info(equipped_title_id)

func equip_title(title_id: String) -> void:
	if not title_id.is_empty() and not unlocked_titles.has(title_id):
		return
	equipped_title_id = title_id
	save_data()
	title_changed.emit(equipped_title_id)
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0].has_method("recalculate_stats"):
		players[0].call("recalculate_stats")

func unlock_title(title_id: String) -> void:
	if unlocked_titles.has(title_id):
		return
	var info := get_title_info(title_id)
	if info.is_empty():
		return
	unlocked_titles.append(title_id)
	save_data()
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("announce_world_event"):
		cs.announce_world_event(_lt("OSM_UNLOCK_TTL_MSG", "👑 Chúc mừng {0} mở khóa Danh Hiệu [{1}]!", [Global.player_name, _ltx(str(info["name"]))]))
	title_changed.emit(equipped_title_id)

func check_all_achievements() -> void:
	if Global.realm_index >= 1:
		unlock_title("vuot_thien_kiep")
	if Global.realm_index >= 2:
		unlock_title("kim_dan_dai_dao")
	if Global.pvp_wins >= 1 or duel_wins >= 1 or Global.arena_highest_cleared >= 1:
		unlock_title("sat_than_loi_dai")
	if Global.selected_class == "Luyện Đan" or pills_crafted_count >= 1:
		unlock_title("de_nhat_luyen_dan")
	if Global.count_all_linh_thach() >= 3000:
		unlock_title("phu_kha_dich_quoc")
	var sm := get_node_or_null("/root/SocialManager")
	if sm:
		if sm.has_method("has_guild") and sm.has_guild():
			unlock_title("thien_ha_de_nhat_bang")
		var fr = sm.get("friends")
		if fr is Array and fr.size() >= 3:
			unlock_title("van_nhan_me")

# ==============================================================================
# 2. CHẾ ĐỘ PK & TỶ THÍ 1-1
# ==============================================================================
func cycle_pk_mode() -> void:
	pk_mode = (pk_mode + 1) % 3
	save_data()
	pk_mode_changed.emit(pk_mode)
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("add_system_message"):
		cs.add_system_message(_lt("OSM_PK_SWITCH", "Đã chuyển chế độ PK sang: [b]{0}[/b]", [_ltx(get_pk_mode_name())]))

func get_pk_mode_name() -> String:
	match pk_mode:
		PKMode.PEACE: return "Hòa Bình"
		PKMode.GUILD: return "Bang Phái"
		PKMode.SLAUGHTER: return "Đồ Sát"
	return "Hòa Bình"

func get_pk_mode_color() -> Color:
	match pk_mode:
		PKMode.PEACE: return Color(0.32, 0.95, 0.50)
		PKMode.GUILD: return Color(0.35, 0.78, 1.0)
		PKMode.SLAUGHTER: return Color(1.0, 0.28, 0.28)
	return Color.WHITE

func is_dueling_peer(peer_id: int) -> bool:
	return duel_active and duel_opponent_peer_id > 0 and duel_opponent_peer_id == peer_id

func is_dueling_node(node: Node) -> bool:
	if not duel_active or not is_instance_valid(node):
		return false
	if is_instance_valid(duel_npc) and node == duel_npc:
		return true
	if duel_opponent_peer_id > 0:
		var pid: Variant = node.get("peer_id")
		if pid != null and int(pid) == duel_opponent_peer_id:
			return true
	return false

func request_duel(opponent_name: String, target_peer_id: int = -1) -> String:
	if duel_active:
		return _lt("OSM_DUEL_BUSY", "Bạn đang trong trận Tỷ Thí với {0}!", [duel_opponent_name])
	var clean_name := opponent_name.strip_edges()
	if clean_name.is_empty() and target_peer_id <= 0:
		return _lt("OSM_DUEL_NOTARGET", "Không tìm thấy đối thủ để gửi lời mời Tỷ Thí.")
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")):
		var resolved_pid: int = target_peer_id
		if resolved_pid <= 0 and nm.has_method("find_online_peer_by_name"):
			resolved_pid = int(nm.call("find_online_peer_by_name", clean_name))
		nm.call("request_duel_invite", resolved_pid, clean_name)
		var msg := _lt("OSM_DUEL_SENT", "⚔ Đã gửi lời mời Tỷ Thí tới {0}! Đang chờ đối phương đồng ý...", [clean_name if not clean_name.is_empty() else _ltx("Đạo Hữu")])
		var cs := get_node_or_null("/root/ChatSystem")
		if cs and cs.has_method("add_system_message"):
			cs.add_system_message(msg)
		return msg
	return _lt("OSM_DUEL_ONLINE_REQ", "⚠ Cần kết nối Online và chờ đối phương đồng ý lời mời mới được Tỷ Thí!")

func _on_duel_invite_result(_accepted: bool, _peer_name: String, message: String) -> void:
	if message.is_empty():
		return
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("add_system_message"):
		cs.add_system_message(message)
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]) and players[0].has_method("show_floating_text"):
		players[0].call("show_floating_text", players[0].global_position, message, Color(1.0, 0.72, 0.32))

func begin_pvp_duel(opp_peer_id: int, opp_name: String) -> void:
	duel_active = true
	duel_opponent_peer_id = opp_peer_id
	duel_opponent_name = opp_name
	duel_npc = null
	duel_state_changed.emit(true, _lt("OSM_DUEL_BANNER", "⚔ Đang Tỷ Thí với {0} — Dừng tại 10% HP (Không tử vong)!", [opp_name]))
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("announce_world_event"):
		cs.announce_world_event(_lt("OSM_DUEL_START_W", "⚔ Trận Tỷ Thí 1-1 giữa {0} và {1} đã bắt đầu! (Dừng khi còn 10% HP)", [Global.player_name, opp_name]))
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		var p := players[0]
		if p.has_method("show_floating_text"):
			p.call("show_floating_text", p.global_position, _lt("OSM_DUEL_START_F", "⚔ Tỷ Thí với {0} BẮT ĐẦU! (Dừng tại 10% HP)", [opp_name]), Color(1.0, 0.84, 0.30))
		var sc := get_tree().current_scene
		var opp_node: Node = sc.find_child("remote_player_%d" % opp_peer_id, true, false) if sc else null
		if is_instance_valid(opp_node) and opp_node is Node3D and p.has_method("set_manual_target"):
			p.call("set_manual_target", opp_node, false)

func trigger_duel_10_percent_stop(loser_is_self: bool = true) -> void:
	if not duel_active:
		return
	var opp_id: int = duel_opponent_peer_id
	var opp_name: String = duel_opponent_name
	var nm := get_node_or_null("/root/NetworkManager")
	var stop_rsn: String = _lt("OSM_DUEL_STOP_REASON", "Dừng trận tại ngưỡng 10% HP (không tử vong)")
	if opp_id > 0 and nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")):
		nm.call("send_duel_finish", opp_id, loser_is_self)
		# Ngắt ngay trạng thái cục bộ để chặn đòn đánh nối tiếp trong cùng khung hình
		var w_name: String = opp_name if loser_is_self else str(Global.player_name)
		var l_name: String = str(Global.player_name) if loser_is_self else opp_name
		end_pvp_duel(w_name, l_name, stop_rsn)
	else:
		var w_name: String = opp_name if loser_is_self else str(Global.player_name)
		var l_name: String = str(Global.player_name) if loser_is_self else opp_name
		if is_instance_valid(duel_npc):
			duel_npc.queue_free()
			duel_npc = null
		end_pvp_duel(w_name, l_name, stop_rsn)

func end_pvp_duel(winner_name: String, loser_name: String, reason: String = "") -> void:
	if not duel_active and duel_opponent_peer_id <= 0:
		return
	var old_opp_id: int = duel_opponent_peer_id
	duel_active = false
	duel_opponent_peer_id = -1
	duel_opponent_name = ""
	duel_npc = null
	duel_state_changed.emit(false, "")
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		var p := players[0]
		var cur_t: Variant = p.get("current_target")
		if is_instance_valid(cur_t) and old_opp_id > 0 and cur_t.get("peer_id") != null and int(cur_t.get("peer_id")) == old_opp_id:
			if p.has_method("clear_target"):
				p.call("clear_target")
		if p.has_method("show_floating_text"):
			var won: bool = (winner_name == Global.player_name)
			var txt := _lt("OSM_DUEL_WIN_F", "🏆 Tỷ Thí kết thúc! Bạn thắng {0}!", [loser_name]) if won else _lt("OSM_DUEL_LOSE_F", "⚔ Tỷ Thí kết thúc tại 10% HP! {0} chiến thắng!", [winner_name])
			p.call("show_floating_text", p.global_position, txt, Color(1.0, 0.88, 0.35) if won else Color(0.55, 0.90, 1.0))
	if winner_name == Global.player_name:
		duel_wins += 1
		save_data()
		check_all_achievements()
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("announce_world_event"):
		var suffix := (" — " + _ltx(reason)) if not reason.is_empty() else ""
		cs.announce_world_event(_lt("OSM_DUEL_END_W", "🏆 Tỷ Thí 1-1 kết thúc: {0} chiến thắng {1}{2}!", [winner_name, loser_name, suffix]))

func start_duel(opponent_name: String) -> String:
	return request_duel(opponent_name, -1)

func _on_duel_opponent_defeated() -> void:
	if not duel_active:
		return
	var opp_name := duel_opponent_name
	var hp_val: Variant = duel_npc.get("current_hp") if is_instance_valid(duel_npc) else null
	var valid_win: bool = is_instance_valid(duel_npc) and (duel_npc.get("is_dead") == true or (hp_val != null and int(hp_val) <= 0))
	duel_active = false
	duel_opponent_name = ""
	duel_npc = null
	duel_state_changed.emit(false, "")
	if not valid_win:
		return
	duel_wins += 1
	save_data()
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("announce_world_event"):
		cs.announce_world_event(_lt("OSM_DUEL_CRUSH_W", "🏆 {0} đã chiến thắng áp đảo {1} trong trận Tỷ Thí 1-1!", [Global.player_name, opp_name]))
	check_all_achievements()

# ==============================================================================
# 3. PHÚC LỢI & ĐIỂM DANH
# ==============================================================================
static func _is_new_day(prev_date: String, today: String) -> bool:
	return prev_date.is_empty() or today > prev_date

func _ensure_online_date_fresh() -> void:
	var today := Time.get_date_string_from_system()
	if _is_new_day(online_date, today):
		online_date = today
		online_seconds_today = 0.0
		online_milestones_claimed.clear()

func _can_fit_welfare_reward(lt_val: int, item_dict: Dictionary = {}) -> bool:
	if lt_val > 0 and not Global.can_fit_linh_thach_value(lt_val, true):
		return false
	if item_dict.is_empty():
		return true
	var need_extra_slot: bool = false
	var free_slots: int = 0
	var it_name: String = str(item_dict.get("name", ""))
	var it_type: String = str(item_dict.get("type", ""))
	var it_qual: String = Global.normalize_quality(str(item_dict.get("quality", "Hạ phẩm")))
	var it_bound: bool = bool(item_dict.get("is_bound", false))
	var it_cnt: int = maxi(1, int(item_dict.get("count", 1)))
	var stackable: bool = item_dict.get("stackable", true) != false and (it_type in Global.STACKABLE_TYPES)
	var stack_cap: int = 0
	for s_it in Global.inventory_slots:
		if s_it == null:
			free_slots += 1
		elif stackable and s_it is Dictionary and str(s_it.get("name", "")) == it_name and str(s_it.get("type", "")) == it_type and bool(s_it.get("is_bound", false)) == it_bound and Global.normalize_quality(str(s_it.get("quality", "Hạ phẩm"))) == it_qual:
			stack_cap += maxi(0, Global.MAX_STACK - int(s_it.get("count", 1)))
	var lt_needs_slot: int = 0
	if lt_val > 0:
		# Nếu túi đang đúng 1 ô trống duy nhất và cả Linh Thạch lẫn vật phẩm đều cần ô mới thì cần ít nhất 2 ô
		var has_bound_stone_stack: bool = false
		for s_it in Global.inventory_slots:
			if s_it is Dictionary and str(s_it.get("type", "")) == "Linh Thạch" and bool(s_it.get("is_bound", false)) and int(s_it.get("count", 1)) < Global.MAX_STACK:
				has_bound_stone_stack = true
				break
		if not has_bound_stone_stack:
			lt_needs_slot = 1
	if stackable:
		if stack_cap >= it_cnt:
			return true
		need_extra_slot = true
	else:
		need_extra_slot = true
	return free_slots >= (lt_needs_slot + (1 if need_extra_slot else 0))

func can_claim_daily_checkin() -> bool:
	var today := Time.get_date_string_from_system()
	return _is_new_day(last_checkin_date, today)

func get_display_checkin_days() -> int:
	if checkin_days_claimed >= 7 and can_claim_daily_checkin():
		return 0
	return clampi(checkin_days_claimed, 0, 7)

func claim_daily_checkin() -> String:
	var today := Time.get_date_string_from_system()
	if not last_checkin_date.is_empty() and today <= last_checkin_date:
		return _lt("OSM_CI_DUP", "Hôm nay bạn đã điểm danh rồi!")
	var next_idx: int = 0 if checkin_days_claimed >= 7 else clampi(checkin_days_claimed, 0, 6)
	var r: Dictionary = CHECKIN_7_REWARDS[next_idx]
	var lt: int = int(r.get("lt", 0))
	var it: Dictionary = r.get("item", {})
	if not _can_fit_welfare_reward(lt, it):
		return _lt("OSM_CI_BAG_FULL", "Túi đồ đã đầy (49/49 ô)! Hãy dọn túi trước khi điểm danh nhận quà.")
	checkin_days_claimed = next_idx + 1
	last_checkin_date = today
	if lt > 0:
		Global.add_linh_thach_value(lt, true)
	if not it.is_empty():
		var it_gift: Dictionary = it.duplicate(true)
		it_gift["_skip_gather_quest"] = true
		Global.add_item_to_inventory(it_gift)
	save_data()
	welfare_updated.emit()
	return _lt("OSM_CI_OK", "Điểm danh thành công! Nhận {0}", [_ltx(str(r["label"]))])

func can_claim_online_milestone(mins: int) -> bool:
	_ensure_online_date_fresh()
	return (online_seconds_today >= float(mins * 60)) and not online_milestones_claimed.has(mins)

func claim_online_milestone(mins: int) -> String:
	_ensure_online_date_fresh()
	if online_milestones_claimed.has(mins):
		return _lt("OSM_ONL_DUP", "Đã nhận mốc này rồi!")
	if online_seconds_today < float(mins * 60):
		return _lt("OSM_ONL_SHORT", "Chưa đủ thời gian online ({0} phút)!", [mins])
	for m in ONLINE_MILESTONES:
		if int(m["mins"]) == mins:
			var lt: int = int(m["lt"])
			if not _can_fit_welfare_reward(lt):
				return _lt("OSM_ONL_BAG_FULL", "Túi đồ đã đầy (49/49 ô)! Hãy dọn túi trước khi nhận quà Online.")
			online_milestones_claimed.append(mins)
			Global.add_linh_thach_value(lt, true)
			save_data()
			welfare_updated.emit()
			return _lt("OSM_ONL_OK", "Nhận quà Online {0} phút: +{1} Linh Thạch!", [mins, lt])
	return _lt("OSM_ONL_INVALID", "Mốc không hợp lệ.")

func get_newbie_goals() -> Array[Dictionary]:
	var sm := get_node_or_null("/root/SocialManager")
	var has_f: bool = sm != null and (sm.get("friends") as Array).size() >= 1
	var has_g: bool = sm != null and sm.has_method("has_guild") and sm.has_guild()
	return [
		{"id": "goal_friend", "title": _lt("OSM_GOAL_1", "Kết giao 1 Đạo Hữu"), "done": has_f, "claimed": newbie_goals_claimed.has("goal_friend"), "lt": 200},
		{"id": "goal_guild", "title": _lt("OSM_GOAL_2", "Gia nhập / Lập Thế Lực"), "done": has_g, "claimed": newbie_goals_claimed.has("goal_guild"), "lt": 500},
		{"id": "goal_truc_co", "title": _lt("OSM_GOAL_3", "Đột phá Trúc Cơ"), "done": Global.realm_index >= 1, "claimed": newbie_goals_claimed.has("goal_truc_co"), "lt": 800},
		{"id": "goal_duel", "title": _lt("OSM_GOAL_4", "Thắng 1 trận Lôi Đài / Tỷ Thí"), "done": (Global.pvp_wins >= 1 or duel_wins >= 1), "claimed": newbie_goals_claimed.has("goal_duel"), "lt": 600},
	]

func claim_newbie_goal(goal_id: String) -> String:
	for g in get_newbie_goals():
		if str(g["id"]) == goal_id:
			if bool(g["claimed"]): return _lt("OSM_GOAL_DUP", "Đã nhận thưởng mục tiêu này!")
			if not bool(g["done"]): return _lt("OSM_GOAL_NOTDONE", "Chưa hoàn thành mục tiêu!")
			var lt: int = int(g["lt"])
			if not _can_fit_welfare_reward(lt):
				return _lt("OSM_GOAL_BAG_FULL", "Túi đồ đã đầy (49/49 ô)! Hãy dọn túi trước khi nhận thưởng.")
			newbie_goals_claimed.append(goal_id)
			Global.add_linh_thach_value(lt, true)
			save_data()
			welfare_updated.emit()
			return _lt("OSM_GOAL_OK", "Hoàn thành [{0}]! Nhận +{1} Linh Thạch!", [str(g["title"]), lt])
	return _lt("OSM_GOAL_404", "Không tìm thấy mục tiêu.")

func get_claimable_welfare_count() -> int:
	_ensure_online_date_fresh()
	var c := 0
	if can_claim_daily_checkin(): c += 1
	for m in ONLINE_MILESTONES:
		if can_claim_online_milestone(int(m["mins"])): c += 1
	for g in get_newbie_goals():
		if bool(g["done"]) and not bool(g["claimed"]): c += 1
	return c

# ==============================================================================
# 4. BẢNG XẾP HẠNG (LEADERBOARD — 5 TAB)
# ==============================================================================
func get_player_combat_power() -> int:
	var p_hp: int = Global.player_hp
	var p_atk: int = 25 + Global.realm_index * 45 + Global.sub_layer * 8
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		p_hp = int(players[0].get("MAX_HP"))
		if players[0].has_method("get_total_atk"):
			p_atk = int(players[0].call("get_total_atk"))
	return p_hp * 2 + p_atk * 18 + Global.realm_index * 4500 + Global.sub_layer * 350

func get_leaderboard(tab_id: String) -> Array[Dictionary]:
	var sm := get_node_or_null("/root/SocialManager")
	var rows: Array[Dictionary] = []
	if tab_id == "guild":
		if sm:
			for rg in sm.get("rival_guilds"):
				rows.append({"name": _ltx(str(rg["name"])), "sub": _lt("OSM_LB_LEADER", "Bang Chủ: {0}", [_ltx(str(rg["leader"]))]), "val": int(rg["power"]), "val_str": "⚔ %d" % int(rg["power"]), "is_me": false})
			if sm.has_method("has_guild") and sm.has_guild():
				var gd: Dictionary = sm.get("guild_data")
				var gpow: int = 15000 + int(gd.get("level", 1)) * 22000 + get_player_combat_power()
				rows.append({"name": _ltx(str(gd["name"])), "sub": _lt("OSM_LB_LV_TERR", "Cấp {0} · {1}", [int(gd.get("level", 1)), _ltx(str(gd.get("territory", "")))]), "val": gpow, "val_str": "⚔ %d" % gpow, "is_me": true})
	else:
		var my_row := {
			"name": Global.player_name,
			"sub": Global.get_realm_display_name() + " · " + Global.selected_class,
			"realm_score": Global.realm_index * 100 + Global.sub_layer,
			"power": get_player_combat_power(),
			"pvp": Global.pvp_points,
			"lt": Global.count_all_linh_thach(),
			"is_me": true
		}
		var pool: Array[Dictionary] = [my_row]
		if sm:
			for c in sm.SAMPLE_CULTIVATORS:
				pool.append({
					"name": c["name"],
					"sub": str(c["realm"]) + " · " + str(c["class"]),
					"realm_score": int(c["realm_index"]) * 100 + 3,
					"power": int(c["power"]),
					"pvp": 1050 + int(c["realm_index"]) * 180,
					"lt": int(c["linh_thach"]),
					"is_me": false
				})
		for item in pool:
			var v: int = 0
			var vs: String = ""
			match tab_id:
				"realm":
					v = int(item["realm_score"])
					vs = str(item["sub"]).split(" · ")[0]
				"power":
					v = int(item["power"])
					vs = "⚔ %d" % v
				"pvp":
					v = int(item["pvp"])
					vs = _lt("OSM_LB_PTS", "🏆 {0} điểm", [v])
				"wealth":
					v = int(item["lt"])
					vs = "💎 %d %s" % [v, _lt("UNIT_SS", "LT")]
			rows.append({"name": item["name"], "sub": item["sub"], "val": v, "val_str": vs, "is_me": item["is_me"]})

	rows.sort_custom(func(a, b): return int(a["val"]) > int(b["val"]))
	return rows

# ==============================================================================
# 5. CÀI ĐẶT (SETTINGS)
# ==============================================================================
func set_max_visible_players(limit_val: int) -> void:
	if limit_val in [0, 5, 10]:
		max_visible_players = limit_val
	else:
		max_visible_players = 0
	apply_settings()
	save_data()

func set_resolution_scale_pct(pct: int) -> void:
	if pct in [75, 85, 100]:
		resolution_scale_pct = pct
	else:
		resolution_scale_pct = 85 if is_mobile_device() else 100
	apply_settings()
	save_data()

func apply_settings() -> void:
	GameSFX.set_bgm_volume(bgm_volume)
	GameSFX.set_sfx_volume(sfx_volume)
	var mobile := is_mobile_device()
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = clampf(float(resolution_scale_pct) / 100.0, 0.70, 1.0)
	if mobile:
		Engine.physics_ticks_per_second = 30
		if get_tree() and get_tree().root:
			# Giữ content_scale_factor = 1.0 để khớp đúng thiết kế Mobile-First 1600x720 (nút 1.5x & UITheme.fs đã chuẩn mobile, không bị bóp khung tràn mép!)
			get_tree().root.content_scale_factor = 1.0
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		SkillVFX3D.vfx_quality_level = 0
		SkillVFX3D.other_player_vfx_mode = 1
	var scene := get_tree().current_scene if get_tree() else null
	if scene:
		_last_applied_scene_id = scene.get_instance_id()
		var sun := scene.get_node_or_null("SunLight")
		if sun and sun is DirectionalLight3D:
			(sun as DirectionalLight3D).shadow_enabled = shadows_enabled
		if mobile:
			var we := scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
			if we and we.environment:
				we.environment.glow_enabled = false
				we.environment.ssao_enabled = false
				we.environment.ssil_enabled = false
				we.environment.ssr_enabled = false
				we.environment.sdfgi_enabled = false
				we.environment.volumetric_fog_enabled = false
			var cam := vp.get_camera_3d() if vp else null
			if cam:
				cam.far = minf(cam.far, 110.0)
	if get_tree():
		for rp in get_tree().get_nodes_in_group("remote_player"):
			if is_instance_valid(rp) and rp.has_method("_update_crowd_lod"):
				rp.call("_update_crowd_lod")
	settings_changed.emit()

func _refresh_ad_window() -> void:
	var now: int = int(Time.get_unix_time_from_system())
	if ad_window_start_unix > 0 and (now - ad_window_start_unix) >= AD_WINDOW_SECONDS:
		ad_claims_used = 0
		ad_window_start_unix = 0

func get_ad_cooldown_remaining() -> int:
	if ad_last_claim_unix <= 0:
		return 0
	var now: int = int(Time.get_unix_time_from_system())
	return maxi(0, AD_COOLDOWN_SECONDS - (now - ad_last_claim_unix))

func get_ad_window_remaining() -> int:
	_refresh_ad_window()
	if ad_window_start_unix <= 0:
		return 0
	var now: int = int(Time.get_unix_time_from_system())
	return maxi(0, AD_WINDOW_SECONDS - (now - ad_window_start_unix))

func can_claim_ad_reward() -> bool:
	_refresh_ad_window()
	return ad_claims_used < AD_MAX_CLAIMS_PER_WINDOW and get_ad_cooldown_remaining() <= 0

func claim_ad_reward_tien_ngoc() -> String:
	_refresh_ad_window()
	var cd: int = get_ad_cooldown_remaining()
	if cd > 0:
		return _lt("OSM_AD_CD", "⏳ Vui lòng đợi {0} giây nữa để xem tiếp!", [cd])
	if ad_claims_used >= AD_MAX_CLAIMS_PER_WINDOW:
		var rem: int = get_ad_window_remaining()
		var hrs: int = int(float(rem) / 3600.0)
		var mins: int = int(float(rem % 3600) / 60.0)
		return _lt("OSM_AD_LIMIT", "⏳ Đã hết 10/10 lượt! Làm mới sau {0} giờ {1} phút.", [hrs, mins])
	var nm := get_node_or_null("/root/NetworkManager")
	if not (nm and nm.has_method("is_online_connected") and nm.call("is_online_connected") == true and Global.get_meta("has_authenticated", false)):
		return _lt("OSM_AD_ONLINE_REQ", "❌ Cần kết nối Server Online để xác thực nhận Tiên Ngọc!")
	# Siết an toàn online: KHÔNG tự cộng Global.tien_ngoc ở client, chờ Server xác thực qua RPC
	if nm.has_method("request_claim_ad_reward") and nm.call("request_claim_ad_reward", "") == true:
		return _lt("OSM_AD_SENDING", "⏳ Đang gửi yêu cầu xác thực nhận +{0} Tiên Ngọc lên Server...", [AD_REWARD_TIEN_NGOC])
	return _lt("OSM_AD_SEND_FAIL", "❌ Không thể gửi yêu cầu nhận thưởng lên Server!")

func apply_server_ad_reward(success: bool, msg: String, _server_ngoc: int, server_claims_used: int) -> void:
	if success:
		var now: int = int(Time.get_unix_time_from_system())
		if ad_window_start_unix <= 0:
			ad_window_start_unix = now
		ad_claims_used = clampi(server_claims_used, 0, AD_MAX_CLAIMS_PER_WINDOW)
		ad_last_claim_unix = now
		save_data()
		GameSFX.play("rune", -3.0)
	Global.show_announcement(msg, Color.GREEN if success else Color.RED)
	welfare_updated.emit()

func reset_session_state() -> void:
	# Xóa sạch tiến độ tài khoản cũ trong bộ nhớ (giữ nguyên cài đặt đồ họa/âm thanh thiết bị)
	pk_mode = PKMode.PEACE
	duel_wins = 0
	checkin_days_claimed = 0
	last_checkin_date = ""
	online_seconds_today = 0.0
	online_date = Time.get_date_string_from_system()
	online_milestones_claimed.clear()
	newbie_goals_claimed.clear()
	unlocked_titles.clear()
	equipped_title_id = ""
	pills_crafted_count = 0
	ad_claims_used = 0
	ad_window_start_unix = 0
	ad_last_claim_unix = 0
	welfare_updated.emit()

func export_sync_data() -> Dictionary:
	return {
		"pk_mode": pk_mode,
		"duel_wins": duel_wins,
		"checkin_days_claimed": checkin_days_claimed,
		"last_checkin_date": last_checkin_date,
		"online_seconds_today": int(floor(online_seconds_today)),
		"online_date": online_date,
		"online_milestones_claimed": online_milestones_claimed.duplicate(),
		"newbie_goals_claimed": newbie_goals_claimed.duplicate(),
		"unlocked_titles": unlocked_titles.duplicate(),
		"equipped_title_id": equipped_title_id,
		"pills_crafted_count": pills_crafted_count,
		"ad_claims_used": ad_claims_used,
		"ad_window_start_unix": ad_window_start_unix,
		"ad_last_claim_unix": ad_last_claim_unix
	}

func import_sync_data(d: Dictionary, merge_monotonic: bool = false) -> void:
	if d.is_empty():
		return
	var today := Time.get_date_string_from_system()
	var incoming_date := str(d.get("online_date", ""))
	if merge_monotonic:
		duel_wins = maxi(duel_wins, int(d.get("duel_wins", 0)))
		pills_crafted_count = maxi(pills_crafted_count, int(d.get("pills_crafted_count", 0)))
		var inc_checkin_date := str(d.get("last_checkin_date", ""))
		var inc_checkin_days := int(d.get("checkin_days_claimed", 0))
		if inc_checkin_date > last_checkin_date or (inc_checkin_date == last_checkin_date and inc_checkin_days > checkin_days_claimed):
			last_checkin_date = inc_checkin_date
			checkin_days_claimed = inc_checkin_days
		if incoming_date == today:
			if online_date != today:
				online_date = today
				online_seconds_today = 0.0
				online_milestones_claimed.clear()
			online_seconds_today = maxf(online_seconds_today, float(d.get("online_seconds_today", 0.0)))
			for x in d.get("online_milestones_claimed", []):
				var m_int: int = int(x)
				if not online_milestones_claimed.has(m_int):
					online_milestones_claimed.append(m_int)
		for g in d.get("newbie_goals_claimed", []):
			var gs := str(g)
			if not gs.is_empty() and not newbie_goals_claimed.has(gs):
				newbie_goals_claimed.append(gs)
		for t in d.get("unlocked_titles", []):
			var ts := str(t)
			if not ts.is_empty() and not unlocked_titles.has(ts):
				unlocked_titles.append(ts)
		var inc_eq_title := str(d.get("equipped_title_id", ""))
		if not inc_eq_title.is_empty() and unlocked_titles.has(inc_eq_title):
			equipped_title_id = inc_eq_title
	else:
		pk_mode = int(d.get("pk_mode", pk_mode))
		duel_wins = int(d.get("duel_wins", 0))
		pills_crafted_count = int(d.get("pills_crafted_count", 0))
		checkin_days_claimed = int(d.get("checkin_days_claimed", 0))
		last_checkin_date = str(d.get("last_checkin_date", ""))
		if incoming_date == today:
			online_date = today
			online_seconds_today = float(d.get("online_seconds_today", 0.0))
			online_milestones_claimed.clear()
			for x in d.get("online_milestones_claimed", []):
				var m_int: int = int(x)
				if not online_milestones_claimed.has(m_int):
					online_milestones_claimed.append(m_int)
		else:
			online_date = today
			online_seconds_today = 0.0
			online_milestones_claimed.clear()
		newbie_goals_claimed.clear()
		for g in d.get("newbie_goals_claimed", []):
			var gs := str(g)
			if not gs.is_empty() and not newbie_goals_claimed.has(gs):
				newbie_goals_claimed.append(gs)
		unlocked_titles.clear()
		for t in d.get("unlocked_titles", ["tien_dao_so_thanh"]):
			var ts := str(t)
			if not ts.is_empty() and not unlocked_titles.has(ts):
				unlocked_titles.append(ts)
		if not unlocked_titles.has("tien_dao_so_thanh"):
			unlocked_titles.insert(0, "tien_dao_so_thanh")
		equipped_title_id = str(d.get("equipped_title_id", "tien_dao_so_thanh"))
	if d.has("ad_claims_used"):
		ad_claims_used = int(d.get("ad_claims_used", ad_claims_used))
	if d.has("ad_window_start_unix"):
		ad_window_start_unix = int(d.get("ad_window_start_unix", ad_window_start_unix))
	if d.has("ad_last_claim_unix"):
		ad_last_claim_unix = int(d.get("ad_last_claim_unix", ad_last_claim_unix))
	_refresh_ad_window()
	save_data(false)
	welfare_updated.emit()

func save_data(trigger_cloud_sync: bool = true) -> void:
	var payload := {
		"pk_mode": pk_mode,
		"duel_wins": duel_wins,
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"shadows_enabled": shadows_enabled,
		"show_overhead_names": show_overhead_names,
		"max_visible_players": max_visible_players,
		"resolution_scale_pct": resolution_scale_pct,
		"checkin_days_claimed": checkin_days_claimed,
		"last_checkin_date": last_checkin_date,
		"online_seconds_today": online_seconds_today,
		"online_date": online_date,
		"online_milestones_claimed": online_milestones_claimed,
		"newbie_goals_claimed": newbie_goals_claimed,
		"unlocked_titles": unlocked_titles,
		"equipped_title_id": equipped_title_id,
		"pills_crafted_count": pills_crafted_count,
		"ad_claims_used": ad_claims_used,
		"ad_window_start_unix": ad_window_start_unix,
		"ad_last_claim_unix": ad_last_claim_unix
	}
	var f := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload))
		f.close()
	if trigger_cloud_sync and Global.get_meta("has_authenticated", false):
		Global.bump_save_revision()
		Global.save_online_cache()
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("schedule_sync_player_snapshot"):
			nm.call("schedule_sync_player_snapshot", false)

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_FILE):
		return
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	pk_mode = int(parsed.get("pk_mode", PKMode.PEACE))
	duel_wins = int(parsed.get("duel_wins", 0))
	bgm_volume = float(parsed.get("bgm_volume", 0.70))
	sfx_volume = float(parsed.get("sfx_volume", 0.85))
	shadows_enabled = bool(parsed.get("shadows_enabled", true))
	show_overhead_names = bool(parsed.get("show_overhead_names", true))
	var default_vis_limit: int = 5 if is_mobile_device() else 0
	var loaded_vis_limit: int = int(parsed.get("max_visible_players", default_vis_limit))
	max_visible_players = loaded_vis_limit if loaded_vis_limit in [0, 5, 10] else default_vis_limit
	var default_res_scale: int = 85 if is_mobile_device() else 100
	var loaded_res_scale: int = int(parsed.get("resolution_scale_pct", default_res_scale))
	resolution_scale_pct = loaded_res_scale if loaded_res_scale in [75, 85, 100] else default_res_scale
	checkin_days_claimed = int(parsed.get("checkin_days_claimed", 0))
	last_checkin_date = str(parsed.get("last_checkin_date", ""))
	online_seconds_today = float(parsed.get("online_seconds_today", 0.0))
	online_date = str(parsed.get("online_date", ""))
	online_milestones_claimed.clear()
	for x in parsed.get("online_milestones_claimed", []):
		online_milestones_claimed.append(int(x))
	newbie_goals_claimed.clear()
	for x in parsed.get("newbie_goals_claimed", []):
		newbie_goals_claimed.append(str(x))
	unlocked_titles.clear()
	for x in parsed.get("unlocked_titles", ["tien_dao_so_thanh"]):
		unlocked_titles.append(str(x))
	if not unlocked_titles.has("tien_dao_so_thanh"):
		unlocked_titles.insert(0, "tien_dao_so_thanh")
	equipped_title_id = str(parsed.get("equipped_title_id", "tien_dao_so_thanh"))
	pills_crafted_count = int(parsed.get("pills_crafted_count", 0))
	ad_claims_used = int(parsed.get("ad_claims_used", 0))
	ad_window_start_unix = int(parsed.get("ad_window_start_unix", 0))
	ad_last_claim_unix = int(parsed.get("ad_last_claim_unix", 0))
	_refresh_ad_window()
