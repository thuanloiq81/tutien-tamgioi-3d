extends Node
# ==============================================================================
# SOCIAL MANAGER — Kết Bạn (Đạo Hữu), Thế Lực (Bang Phái), Hòm Thư, Giao Dịch 1-1, Xem Thông Tin
# ==============================================================================

signal social_updated
signal guild_updated
signal mail_updated
signal trade_updated
signal inspect_requested(profile: Dictionary)

const SAVE_FILE := "user://social_online_data.json"
const GUILD_CREATE_COST := 500

# --- 1. ĐẠO HỮU (FRIENDS & BLACKLIST) ---
var friends: Array[Dictionary] = []
var friend_requests: Array[Dictionary] = []
var blacklist: Array[String] = []
var whisper_history: Dictionary = {} # peer_name -> Array[{sender, text, time}]

# --- 2. THẾ LỰC / BANG PHÁI (GUILD / FACTION) ---
var guild_data: Dictionary = {} # empty = chưa có thế lực
var last_guild_perk_date: String = ""        # Khóa theo tài khoản (chống thoát/vào bang nhận lại phúc lợi ngày)
var last_territory_war_date: String = ""     # Khóa Bang Chiến tối đa 1 lần/ngày theo tài khoản
var vault_deposit_contrib_date: String = ""  # Giới hạn tối đa 5 lần nhận điểm cống hiến gửi kho/ngày
var vault_deposit_contrib_count: int = 0
const MAX_DAILY_VAULT_CONTRIB_AWARDS: int = 5
const TERRITORY_WAR_REWARD_LT: int = 120
const TERRITORY_WAR_REWARD_FUND: int = 200
var rival_guilds: Array[Dictionary] = [
	{"name": "Cửu Tiêu Kiếm Minh", "tag": "Cửu Tiêu", "leader": "Lăng Tiêu Kiếm Tôn", "level": 4, "members": 28, "power": 185000, "territory": "Đảo Rừng Rậm"},
	{"name": "Vạn Dược Tiên Các", "tag": "Vạn Dược", "leader": "Dược Trần Đạo Nhân", "level": 3, "members": 22, "power": 142000, "territory": "Đảo Đồng Bằng"},
	{"name": "Huyết Ma Ma Giáo", "tag": "Huyết Ma", "leader": "Vô Cực Ma Đế", "level": 5, "members": 35, "power": 245000, "territory": "Đảo Boss"},
	{"name": "Hoàng Sa Thương Hội", "tag": "Hoàng Sa", "leader": "Kim Tiền Lão Tổ", "level": 3, "members": 19, "power": 118000, "territory": "Đảo Sa Mạc"},
]

# --- 3. HÒM THƯ (MAIL SYSTEM) ---
var mails: Array[Dictionary] = []
var _next_mail_id: int = 100

# --- 4. GIAO DỊCH TRỰC TIẾP (DIRECT TRADE 1-1) ---
var active_trade: Dictionary = {}

# --- CƠ SỞ DỮ LIỆU ĐẠO HỮU ONLINE MẪU (cho solo test & tương tác tức thì) ---
const SAMPLE_CULTIVATORS: Array[Dictionary] = [
	{
		"name": "Lâm Thanh Nhi", "realm": "Kim Đan Tầng 3", "realm_index": 2, "class": "Pháp Tu",
		"power": 14800, "guild": "Vạn Dược Tiên Các", "title": "🔥 Đệ Nhất Luyện Đan Sư 🔥",
		"online": true, "linh_thach": 8200,
		"equip": {
			"phap_bao": "Thượng phẩm Linh Trượng",
			"non_mao": "Thượng phẩm Linh Mão",
			"y_phuc": "Thượng phẩm Vương Y",
			"phu_kien": "Thượng phẩm Ngọc Bội",
			"giay": "Thượng phẩm Linh Ngoa",
			"tran_ban": "Trung phẩm Tụ Linh Trận Bàn"
		}
	},
	{
		"name": "Tiêu Phong Kiếm", "realm": "Nguyên Anh Tầng 1", "realm_index": 3, "class": "Kiếm Tu",
		"power": 29500, "guild": "Cửu Tiêu Kiếm Minh", "title": "⚔ Sát Thần Lôi Đài ⚔",
		"online": true, "linh_thach": 16500,
		"equip": {
			"phap_bao": "Cực phẩm Bảo Kiếm",
			"non_mao": "Thượng phẩm Cuồng Mão",
			"y_phuc": "Thượng phẩm Lôi Giáp",
			"phu_kien": "Thượng phẩm Nhẫn Lực",
			"giay": "Thượng phẩm Phá Cực Ngoa",
			"tran_ban": "Thượng phẩm Cửu Cung Trận Bàn"
		}
	},
	{
		"name": "Hàn Lập Đạo Hữu", "realm": "Trúc Cơ Tầng 7", "realm_index": 1, "class": "Luyện Đan",
		"power": 9200, "guild": "Vạn Dược Tiên Các", "title": "⚡ Vượt Thiên Kiếp ⚡",
		"online": true, "linh_thach": 24000,
		"equip": {
			"phap_bao": "Trung phẩm Bảo Kiếm",
			"non_mao": "Trung phẩm Tật Phong Mão",
			"y_phuc": "Trung phẩm Phong Y",
			"phu_kien": "Trung phẩm Ngọc Bội",
			"giay": "Trung phẩm Thần Hành Ngoa",
			"tran_ban": "Hạ phẩm Phong Sương Trận Bàn"
		}
	},
	{
		"name": "Bạch Tiểu Thuần", "realm": "Trúc Cơ Tầng 4", "realm_index": 1, "class": "Thể Tu",
		"power": 7600, "guild": "Hoàng Sa Thương Hội", "title": "💎 Phú Khả Địch Quốc 💎",
		"online": false, "linh_thach": 31000,
		"equip": {
			"phap_bao": "Trung phẩm Linh Khiên",
			"non_mao": "Thượng phẩm Cổ Mão",
			"y_phuc": "Thượng phẩm Chiến Giáp",
			"phu_kien": "Trung phẩm Vòng Hộ Thể",
			"giay": "Trung phẩm Trọng Ngoa",
			"tran_ban": "Trung phẩm Bát Quái Trận Bàn"
		}
	},
	{
		"name": "Mộ Dung Tuyết", "realm": "Hóa Thần Tầng 2", "realm_index": 4, "class": "Trận Pháp",
		"power": 64200, "guild": "Cửu Tiêu Kiếm Minh", "title": "👑 Thiên Hạ Đệ Nhất Bang 👑",
		"online": true, "linh_thach": 48000,
		"equip": {
			"phap_bao": "Tiên phẩm Phá Quân Kiếm",
			"non_mao": "Cực phẩm Pháp Mão",
			"y_phuc": "Cực phẩm Thủy Thần Y",
			"phu_kien": "Cực phẩm Vòng Thần Hành",
			"giay": "Cực phẩm Lôi Ngoa",
			"tran_ban": "Tiên phẩm Tru Tiên Trận Bàn"
		}
	}
]

func _ready() -> void:
	load_data()
	if friends.is_empty() and friend_requests.is_empty():
		# Khởi tạo 2 đạo hữu quen biết & 1 lời mời kết bạn để test ngay
		friends.append(SAMPLE_CULTIVATORS[0].duplicate(true))
		friends.append(SAMPLE_CULTIVATORS[2].duplicate(true))
		friend_requests.append(SAMPLE_CULTIVATORS[1].duplicate(true))
	if mails.is_empty():
		add_mail("Tiên Minh Tổng Quản", "Quà Tân Thủ Nhập Môn",
			"Chào mừng đạo hữu đặt chân tới Tiên Thành! Xin gửi tặng 300 Linh Thạch và 2 Hồi Linh Thảo làm lộ phí tu hành.",
			300, [{"name": "Hạ phẩm Hồi Linh Thảo", "type": "Thảo Dược", "quality": "Hạ phẩm", "count": 2}])
		add_mail("Sứ Giả Đấu Giá", "Thông Báo Hệ Thống Hòm Thư",
			"Mọi tiền bán Đấu Giá, phần thưởng Boss Thế Giới và quà Bang Chiến sẽ được gửi tự động về Hòm Thư này.",
			100, [])
	save_data()

# ==============================================================================
# 1. KẾT BẠN & CHAT RIÊNG (FRIENDS / BLACKLIST / WHISPER)
# ==============================================================================
func is_friend(target_name: String) -> bool:
	for f in friends:
		if str(f.get("name", "")) == target_name:
			return true
	return false

func is_blocked(target_name: String) -> bool:
	return blacklist.has(target_name)

func send_friend_request(target_name: String, target_peer_id: int = -1) -> String:
	target_name = target_name.strip_edges()
	if target_name.is_empty() or target_name == Global.player_name:
		return "Tên đạo hữu không hợp lệ."
	if is_blocked(target_name):
		return "Đạo hữu này đang trong danh sách chặn."
	if is_friend(target_name):
		return "Đã là đạo hữu với %s rồi!" % target_name

	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("is_online_connected") and nm.call("is_online_connected") == true and not bool(nm.get("is_server")):
		var pid: int = target_peer_id
		if pid <= 0 and nm.has_method("find_online_peer_by_name"):
			pid = int(nm.call("find_online_peer_by_name", target_name))
		if pid > 0 and nm.has_method("request_send_friend"):
			nm.call("request_send_friend", pid, target_name)
			_notify_chat("Đã gửi lời mời kết bạn tới [b]%s[/b]!" % target_name)
			return "Đã gửi lời mời kết bạn tới %s!" % target_name

	var profile := get_cultivator_profile(target_name)
	friends.append(profile)
	# Xóa nếu đang nằm trong danh sách chờ
	for i in range(friend_requests.size() - 1, -1, -1):
		if str(friend_requests[i].get("name", "")) == target_name:
			friend_requests.remove_at(i)
	save_data()
	social_updated.emit()
	_notify_chat("Đã kết giao Đạo Hữu thành công với [b]%s[/b]!" % target_name)
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("check_all_achievements"):
		osm.check_all_achievements()
	return "Đã kết bạn với %s!" % target_name

func receive_network_friend_request(from_peer_id: int, from_name: String) -> void:
	from_name = from_name.strip_edges()
	if from_name.is_empty() or is_blocked(from_name) or is_friend(from_name):
		return
	for req in friend_requests:
		if str(req.get("name", "")) == from_name:
			req["peer_id"] = from_peer_id
			social_updated.emit()
			return
	var prof := get_cultivator_profile(from_name)
	prof["peer_id"] = from_peer_id
	friend_requests.append(prof)
	save_data()
	social_updated.emit()
	_notify_chat("Đạo hữu [b]%s[/b] gửi lời mời kết bạn!" % from_name)

func on_network_friend_accepted(peer_id: int, peer_name: String) -> void:
	peer_name = peer_name.strip_edges()
	if peer_name.is_empty():
		return
	for i in range(friend_requests.size() - 1, -1, -1):
		if str(friend_requests[i].get("name", "")) == peer_name:
			friend_requests.remove_at(i)
	if not is_friend(peer_name):
		var prof := get_cultivator_profile(peer_name)
		prof["peer_id"] = peer_id
		friends.append(prof)
	save_data()
	social_updated.emit()
	_notify_chat("Bạn và [b]%s[/b] đã trở thành Đạo Hữu!" % peer_name)
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("check_all_achievements"):
		osm.check_all_achievements()

func accept_friend_request(target_name: String) -> void:
	var req_peer_id: int = -1
	for i in range(friend_requests.size() - 1, -1, -1):
		if str(friend_requests[i].get("name", "")) == target_name:
			var req: Dictionary = friend_requests[i]
			req_peer_id = int(req.get("peer_id", -1))
			friend_requests.remove_at(i)
			if not is_friend(target_name):
				friends.append(req)
			break
	var nm := get_node_or_null("/root/NetworkManager")
	if req_peer_id > 0 and nm and nm.has_method("request_respond_friend"):
		nm.call("request_respond_friend", req_peer_id, true)
	save_data()
	social_updated.emit()
	_notify_chat("Bạn và [b]%s[/b] đã trở thành Đạo Hữu!" % target_name)
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("check_all_achievements"):
		osm.check_all_achievements()

func decline_friend_request(target_name: String) -> void:
	for i in range(friend_requests.size() - 1, -1, -1):
		if str(friend_requests[i].get("name", "")) == target_name:
			friend_requests.remove_at(i)
	save_data()
	social_updated.emit()

func remove_friend(target_name: String) -> void:
	for i in range(friends.size() - 1, -1, -1):
		if str(friends[i].get("name", "")) == target_name:
			friends.remove_at(i)
	save_data()
	social_updated.emit()

func block_player(target_name: String) -> void:
	remove_friend(target_name)
	decline_friend_request(target_name)
	if not blacklist.has(target_name):
		blacklist.append(target_name)
	save_data()
	social_updated.emit()

func unblock_player(target_name: String) -> void:
	blacklist.erase(target_name)
	save_data()
	social_updated.emit()

func record_whisper(peer_name: String, sender: String, text: String) -> void:
	if not whisper_history.has(peer_name):
		whisper_history[peer_name] = []
	var arr: Array = whisper_history[peer_name]
	arr.append({"sender": sender, "text": text, "time": Time.get_time_string_from_system().substr(0, 5)})
	if arr.size() > 30:
		arr.pop_front()
	whisper_history[peer_name] = arr
	social_updated.emit()

# ==============================================================================
# 2. THẾ LỰC / BANG PHÁI (GUILD / FACTION)
# ==============================================================================
func has_guild() -> bool:
	return not guild_data.is_empty()

func get_guild_name() -> String:
	return str(guild_data.get("name", ""))

func create_guild(g_name: String, g_tag: String) -> String:
	g_name = g_name.strip_edges()
	g_tag = g_tag.strip_edges()
	if has_guild():
		return "Bạn đã thuộc về Thế Lực [%s] rồi!" % get_guild_name()
	if g_name.length() < 3 or g_name.length() > 22:
		return "Tên Thế Lực phải từ 3 đến 22 ký tự."
	if g_tag.is_empty():
		g_tag = g_name.substr(0, mini(6, g_name.length()))
	if Global.count_all_linh_thach() < GUILD_CREATE_COST:
		return "Cần %d Linh Thạch để khai sơn lập phái!" % GUILD_CREATE_COST
	if not Global.spend_linh_thach(GUILD_CREATE_COST):
		return "Không đủ Linh Thạch để lập Thế Lực!"

	guild_data = {
		"name": g_name,
		"tag": g_tag,
		"notice": "Khai sơn lập phái! Chào mừng chư vị đạo hữu đồng tâm hiệp lực tranh bá Tiên Giới!",
		"level": 1,
		"exp": 0,
		"max_exp": 1000,
		"fund": 500,
		"my_contribution": 100,
		"daily_checkin_date": "",
		"buff_active": false,
		"territory": "Chưa chiếm lĩnh",
		"members": [
			{"name": Global.player_name, "role": "Bang Chủ", "realm": Global.get_realm_display_name(), "contrib": 100, "online": true},
			{"name": "Lâm Thanh Nhi", "role": "Phó Bang", "realm": "Kim Đan Tầng 3", "contrib": 80, "online": true},
			{"name": "Hàn Lập Đạo Hữu", "role": "Trưởng Lão", "realm": "Trúc Cơ Tầng 7", "contrib": 60, "online": true},
			{"name": "Lục Tuyết Kỳ", "role": "Đệ Tử", "realm": "Luyện Khí Tầng 8", "contrib": 20, "online": false},
		],
		"vault": []
	}
	save_data()
	guild_updated.emit()
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("announce_world_event"):
		cs.announce_world_event("🏯 Đạo hữu %s đã khai sơn lập phái, thành lập Thế Lực [%s]!" % [Global.player_name, g_name])
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("check_all_achievements"):
		osm.check_all_achievements()
	return "Thành lập Thế Lực [%s] thành công!" % g_name

func join_rival_guild(guild_idx: int) -> String:
	if has_guild():
		return "Hãy rời Thế Lực hiện tại trước!"
	if guild_idx < 0 or guild_idx >= rival_guilds.size():
		return "Thế Lực không tồn tại."
	var rg: Dictionary = rival_guilds[guild_idx]
	guild_data = {
		"name": rg["name"],
		"tag": rg["tag"],
		"notice": "Chào mừng tân đệ tử gia nhập %s! Hãy cống hiến để nhận phúc lợi hàng ngày." % rg["name"],
		"level": rg["level"],
		"exp": 350,
		"max_exp": int(rg["level"]) * 1000,
		"fund": 2500,
		"my_contribution": 0,
		"daily_checkin_date": "",
		"buff_active": false,
		"territory": rg["territory"],
		"members": [
			{"name": rg["leader"], "role": "Bang Chủ", "realm": "Hóa Thần Tầng 5", "contrib": 5000, "online": true},
			{"name": Global.player_name, "role": "Đệ Tử", "realm": Global.get_realm_display_name(), "contrib": 0, "online": true},
			{"name": "Tiêu Phong Kiếm", "role": "Trưởng Lão", "realm": "Nguyên Anh Tầng 1", "contrib": 1200, "online": true},
		],
		"vault": []
	}
	save_data()
	guild_updated.emit()
	_notify_chat("Bạn đã gia nhập Thế Lực [b]%s[/b]!" % rg["name"])
	return "Gia nhập %s thành công!" % rg["name"]

func leave_guild() -> void:
	if not has_guild():
		return
	var old_name := get_guild_name()
	guild_data.clear()
	save_data()
	guild_updated.emit()
	_notify_chat("Bạn đã rời khỏi Thế Lực [%s]." % old_name)

func update_guild_notice(new_notice: String) -> void:
	if not has_guild(): return
	guild_data["notice"] = new_notice.strip_edges()
	save_data()
	guild_updated.emit()

func set_member_role(member_name: String, new_role: String) -> String:
	if not has_guild(): return "Chưa có Thế Lực."
	if member_name == Global.player_name:
		return "Không thể tự đổi chức vụ của chính mình."
	var members: Array = guild_data.get("members", [])
	for m in members:
		if str(m.get("name", "")) == member_name:
			m["role"] = new_role
			save_data()
			guild_updated.emit()
			return "Đã bổ nhiệm %s làm %s!" % [member_name, new_role]
	return "Không tìm thấy thành viên."

func kick_guild_member(member_name: String) -> String:
	if not has_guild(): return "Chưa có Thế Lực."
	if member_name == Global.player_name:
		return "Không thể tự trục xuất mình."
	var members: Array = guild_data.get("members", [])
	for i in range(members.size() - 1, -1, -1):
		if str(members[i].get("name", "")) == member_name:
			members.remove_at(i)
			save_data()
			guild_updated.emit()
			return "Đã trục xuất %s khỏi Thế Lực." % member_name
	return "Không tìm thấy thành viên."

func donate_guild(amount: int) -> String:
	if not has_guild(): return "Chưa có Thế Lực."
	if amount <= 0 or Global.count_all_linh_thach() < amount:
		return "Không đủ Linh Thạch để cống hiến!"
	if not Global.spend_linh_thach(amount):
		return "Không đủ Linh Thạch!"
	guild_data["fund"] = int(guild_data.get("fund", 0)) + amount
	guild_data["exp"] = int(guild_data.get("exp", 0)) + amount
	guild_data["my_contribution"] = int(guild_data.get("my_contribution", 0)) + amount
	while int(guild_data["exp"]) >= int(guild_data.get("max_exp", 1000)):
		guild_data["exp"] = int(guild_data["exp"]) - int(guild_data.get("max_exp", 1000))
		guild_data["level"] = int(guild_data.get("level", 1)) + 1
		guild_data["max_exp"] = int(guild_data["level"]) * 1000
		_notify_chat("🎉 Thế Lực [%s] đã thăng lên Cấp %d!" % [get_guild_name(), int(guild_data["level"])])
	save_data()
	guild_updated.emit()
	return "Cống hiến %d Linh Thạch (+%d Điểm Cống Hiến Bang)!" % [amount, amount]

static func _is_new_day(prev_date: String, today: String) -> bool:
	return prev_date.is_empty() or today > prev_date

func is_guild_daily_buff_active() -> bool:
	if not has_guild():
		return false
	var today := Time.get_date_string_from_system()
	var g_date := str(guild_data.get("daily_checkin_date", ""))
	var is_today := (last_guild_perk_date == today) or (g_date == today)
	if not is_today:
		if bool(guild_data.get("buff_active", false)):
			guild_data["buff_active"] = false
		return false
	return bool(guild_data.get("buff_active", false))

func _sync_daily_guild_buff() -> void:
	if has_guild():
		var today := Time.get_date_string_from_system()
		var g_date := str(guild_data.get("daily_checkin_date", ""))
		if last_guild_perk_date != today and g_date != today:
			guild_data["buff_active"] = false

func claim_guild_daily_perk() -> String:
	if not has_guild(): return "Chưa có Thế Lực."
	var today := Time.get_date_string_from_system()
	var g_date := str(guild_data.get("daily_checkin_date", ""))
	if (not last_guild_perk_date.is_empty() and today <= last_guild_perk_date) or (not g_date.is_empty() and today <= g_date):
		return "Hôm nay bạn đã nhận Phúc Lợi Bang rồi!"
	var bonus_lt: int = mini(260, 60 + int(guild_data.get("level", 1)) * 20)
	if not Global.can_fit_linh_thach_value(bonus_lt, true):
		return "Túi đồ đã đầy, hãy dọn bớt trước khi nhận Phúc Lợi Bang!"
	last_guild_perk_date = today
	guild_data["daily_checkin_date"] = today
	guild_data["buff_active"] = true
	Global.add_linh_thach_value(bonus_lt, true)
	save_data()
	guild_updated.emit()
	return "Nhận Phúc Lợi Bang thành công: +%d Linh Thạch (Khóa) & Buff Thế Lực (+10%% ATK)!" % bonus_lt

func deposit_to_vault(inv_slot_idx: int) -> String:
	if not has_guild(): return "Chưa có Thế Lực."
	if inv_slot_idx < 0 or inv_slot_idx >= Global.inventory_slots.size():
		return "Ô túi đồ không hợp lệ."
	var it = Global.inventory_slots[inv_slot_idx]
	if it == null or not (it is Dictionary):
		return "Ô túi đồ trống."
	if bool(it.get("is_bound", false)):
		return "Vật phẩm khóa không thể gửi vào Kho Bang."
	var vault: Array = guild_data.get("vault", [])
	vault.append((it as Dictionary).duplicate(true))
	guild_data["vault"] = vault
	Global.inventory_slots[inv_slot_idx] = null
	Global._notify_character_ui_refresh()
	var today := Time.get_date_string_from_system()
	if _is_new_day(vault_deposit_contrib_date, today):
		vault_deposit_contrib_date = today
		vault_deposit_contrib_count = 0
	var contrib_msg: String = ""
	if vault_deposit_contrib_count < MAX_DAILY_VAULT_CONTRIB_AWARDS:
		vault_deposit_contrib_count += 1
		guild_data["my_contribution"] = int(guild_data.get("my_contribution", 0)) + 25
		contrib_msg = " (+25 Cống Hiến, %d/%d hôm nay)" % [vault_deposit_contrib_count, MAX_DAILY_VAULT_CONTRIB_AWARDS]
	save_data()
	guild_updated.emit()
	return "Đã cất %s vào Kho Bang%s!" % [str(it.get("name", "Vật phẩm")), contrib_msg]

func withdraw_from_vault(vault_idx: int) -> String:
	if not has_guild(): return "Chưa có Thế Lực."
	var vault: Array = guild_data.get("vault", [])
	if vault_idx < 0 or vault_idx >= vault.size():
		return "Vật phẩm không còn trong Kho Bang."
	var it: Dictionary = vault[vault_idx]
	var it_withdraw: Dictionary = it.duplicate(true)
	it_withdraw["_skip_gather_quest"] = true
	if not Global.add_item_to_inventory(it_withdraw):
		return "Túi đồ đã đầy!"
	vault.remove_at(vault_idx)
	guild_data["vault"] = vault
	guild_data["my_contribution"] = maxi(0, int(guild_data.get("my_contribution", 0)) - 25)
	save_data()
	guild_updated.emit()
	return "Đã rút %s từ Kho Bang (-25 Cống Hiến)!" % str(it.get("name", "Vật phẩm"))

func challenge_territory(rival_idx: int) -> String:
	if not has_guild(): return "Bạn phải có Thế Lực trước khi Tranh Đoạt!"
	var today := Time.get_date_string_from_system()
	var tw_date := str(guild_data.get("territory_war_date", ""))
	if (not last_territory_war_date.is_empty() and today <= last_territory_war_date) or (not tw_date.is_empty() and today <= tw_date):
		return "Hôm nay Thế Lực đã tham gia Bang Chiến rồi! Hãy quay lại vào ngày mai."
	if rival_idx < 0 or rival_idx >= rival_guilds.size():
		return "Mục tiêu không hợp lệ."
	last_territory_war_date = today
	guild_data["territory_war_date"] = today
	var rg: Dictionary = rival_guilds[rival_idx]
	var my_power: int = 12000 + Global.realm_index * 18000 + int(guild_data.get("level", 1)) * 25000
	var win: bool = my_power >= int(rg["power"]) * 0.45 or randf() < 0.65
	if win:
		guild_data["territory"] = rg["territory"]
		guild_data["fund"] = int(guild_data.get("fund", 0)) + TERRITORY_WAR_REWARD_FUND
		add_mail("Tiên Minh Chiến Báo", "Chiến Thắng Tranh Đoạt " + str(rg["territory"]),
			"Thế Lực [%s] đã đánh bại [%s] và chiếm lĩnh tài nguyên %s! Thưởng %d Linh Thạch (Khóa)." % [get_guild_name(), rg["name"], rg["territory"], TERRITORY_WAR_REWARD_LT],
			TERRITORY_WAR_REWARD_LT, [], true)
		save_data()
		guild_updated.emit()
		var cs := get_node_or_null("/root/ChatSystem")
		if cs and cs.has_method("announce_world_event"):
			cs.announce_world_event("⚔ Thế Lực [%s] đại thắng Bang Chiến, chiếm lĩnh %s!" % [get_guild_name(), rg["territory"]])
		return "Đại thắng! Thế Lực đã chiếm lĩnh %s (Thưởng %d LT Khóa đã gửi về Hòm Thư)!" % [str(rg["territory"]), TERRITORY_WAR_REWARD_LT]
	else:
		save_data()
		guild_updated.emit()
		return "Bang Chiến thất bại trước [%s]! Hãy nâng cấp Thế Lực và chiêu mộ thêm cường giả." % str(rg["name"])

# ==============================================================================
# 3. HÒM THƯ (MAIL SYSTEM)
# ==============================================================================
func add_mail(sender: String, subject: String, body: String, linh_thach: int = 0, items: Array = [], lt_is_bound: bool = true) -> void:
	_next_mail_id += 1
	mails.push_front({
		"id": _next_mail_id,
		"sender": sender,
		"subject": subject,
		"body": body,
		"linh_thach": linh_thach,
		"lt_is_bound": lt_is_bound,
		"items": items.duplicate(true),
		"read": false,
		"claimed": (linh_thach <= 0 and items.is_empty()),
		"date": Time.get_date_string_from_system()
	})
	if mails.size() > 40:
		mails.pop_back()
	save_data()
	mail_updated.emit()

func get_unread_mail_count() -> int:
	var c := 0
	for m in mails:
		if not bool(m.get("read", false)) or not bool(m.get("claimed", true)):
			c += 1
	return c

func mark_mail_read(mail_id: int) -> void:
	for m in mails:
		if int(m.get("id", -1)) == mail_id:
			m["read"] = true
			break
	save_data()
	mail_updated.emit()

func claim_mail(mail_id: int) -> String:
	for m in mails:
		if int(m.get("id", -1)) == mail_id:
			m["read"] = true
			if bool(m.get("claimed", false)):
				return "Thư này đã nhận đính kèm rồi."
			var lt: int = int(m.get("linh_thach", 0))
			var is_b: bool = bool(m.get("lt_is_bound", true))
			var attached_items: Array = m.get("items", [])
			var empty_slots: int = 0
			for sl in Global.inventory_slots:
				if sl == null:
					empty_slots += 1
			var needed_item_slots: int = 0
			for it in attached_items:
				if it is Dictionary:
					var it_d: Dictionary = it as Dictionary
					if not Global.can_add_item_to_inventory(it_d):
						return "Túi đồ đã đầy! Hãy dọn bớt ô trống rồi mới nhận thư (vật phẩm vẫn được giữ nguyên)."
					needed_item_slots += 1
			var lt_extra_slots: int = 1 if (lt > 0 and not Global.can_fit_linh_thach_value(lt, is_b)) else 0
			if lt > 0 and not Global.can_fit_linh_thach_value(lt, is_b):
				return "Túi đồ đã đầy! Không đủ ô chứa Linh Thạch từ thư."
			if needed_item_slots > 0 and empty_slots < needed_item_slots + lt_extra_slots:
				# Kiểm tra xem có thể ghép chồng vào ô sẵn có hay không bằng bản sao giả lập
				var sim_slots := Global.inventory_slots.duplicate(true)
				var all_fit := true
				for it in attached_items:
					if it is Dictionary:
						var it_c: Dictionary = (it as Dictionary).duplicate(true)
						it_c["_skip_gather_quest"] = true
						if not Global.add_item_to_inventory(it_c):
							all_fit = false
							break
				# Khôi phục trực tiếp từng ô thay vì gán lại mảng mới -> giữ nguyên tham chiếu CharacterUI.inventory_slots!
				for r_i in range(mini(Global.inventory_slots.size(), sim_slots.size())):
					Global.inventory_slots[r_i] = sim_slots[r_i]
				Global._notify_character_ui_refresh()
				if not all_fit:
					return "Túi đồ không đủ ô trống để nhận toàn bộ đính kèm thư!"
			if lt > 0:
				Global.add_linh_thach_value(lt, is_b)
			for it in attached_items:
				if it is Dictionary:
					var it_copy: Dictionary = (it as Dictionary).duplicate(true)
					it_copy["_skip_gather_quest"] = true
					Global.add_item_to_inventory(it_copy)
			m["claimed"] = true
			save_data()
			mail_updated.emit()
			return "Đã nhận toàn bộ vật phẩm & %d Linh Thạch từ thư!" % lt
	return "Không tìm thấy thư."

func claim_all_mails() -> int:
	var count := 0
	for m in mails:
		if not bool(m.get("claimed", true)):
			claim_mail(int(m.get("id", -1)))
			if bool(m.get("claimed", false)):
				count += 1
	return count

func delete_read_mails() -> void:
	for i in range(mails.size() - 1, -1, -1):
		var m: Dictionary = mails[i]
		if bool(m.get("read", false)) and bool(m.get("claimed", true)):
			mails.remove_at(i)
	save_data()
	mail_updated.emit()

func send_player_mail(recipient: String, subject: String, body: String, attach_lt: int = 0) -> String:
	recipient = recipient.strip_edges()
	if recipient.is_empty():
		return "Vui lòng nhập tên người nhận!"
	if attach_lt > 0:
		return "Thư tay chỉ gửi văn bản — mọi giao dịch Linh Thạch thực hiện tại Sàn Đấu Giá!"
	if subject.strip_edges().is_empty():
		subject = "Thư từ " + Global.player_name
	if recipient == Global.player_name:
		add_mail(Global.player_name, subject, body, 0, [])
	else:
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("send_online_mail") and nm.call("send_online_mail", recipient, subject, body, 0) == true:
			_notify_chat("✉ [Online] Đã truyền thư tới [b]%s[/b] qua Server." % recipient)
		else:
			_notify_chat("✉ Đã gửi thư tới [b]%s[/b]." % recipient)
	return "Đã gửi thư tới %s thành công!" % recipient

# ==============================================================================
# 4. GIAO DỊCH TRỰC TIẾP 1-1 (ĐÃ KHÓA — CHỈ GIAO DỊCH QUA SÀN ĐẤU GIÁ)
# ==============================================================================
const DIRECT_TRADE_ENABLED: bool = false

func start_trade(_partner_name: String) -> void:
	active_trade.clear()
	_notify_chat("🔒 Giao dịch trực tiếp 1-1 đã bị khóa! Mọi giao dịch giữa người chơi chỉ thực hiện tại [b]Sàn Đấu Giá[/b].")
	trade_updated.emit()

func trade_add_item(_inv_idx: int) -> String:
	return "🔒 Giao dịch trực tiếp 1-1 đã khóa! Vui lòng dùng Sàn Đấu Giá."

func trade_set_lt(_amount: int) -> void:
	pass

func trade_lock() -> void:
	pass

func trade_confirm() -> String:
	active_trade.clear()
	trade_updated.emit()
	return "🔒 Giao dịch trực tiếp 1-1 đã khóa! Vui lòng dùng Sàn Đấu Giá."

func trade_cancel() -> void:
	active_trade.clear()
	trade_updated.emit()

# ==============================================================================
# 5. XEM THÔNG TIN NGƯỜI CHƠI (INSPECT)
# ==============================================================================
func get_cultivator_profile(target_name: String) -> Dictionary:
	if target_name == Global.player_name:
		var r_idx: int = clampi(Global.realm_index, 0, Global.REALM_NAMES.size() - 1)
		return {
			"name": Global.player_name,
			"realm": "%s Tầng %d" % [Global.REALM_NAMES[r_idx], Global.sub_layer],
			"realm_index": Global.realm_index,
			"class": Global.selected_class,
			"power": int(Global.player_hp + Global.player_mp),
			"guild": str(guild_data.get("name", "Tán Tu")) if not guild_data.is_empty() else "Tán Tu",
			"title": "✦ Tiên Đạo Tu Sĩ ✦",
			"online": true,
			"linh_thach": Global.count_all_linh_thach(),
			"equip": {
				"phap_bao": VatPham.get_display_name(Global.equipped_phap_bao) if not Global.equipped_phap_bao.is_empty() else "Chưa trang bị",
				"non_mao": VatPham.get_display_name(Global.equipped_non_mao) if not Global.equipped_non_mao.is_empty() else "Chưa trang bị",
				"y_phuc": VatPham.get_display_name(Global.equipped_y_phuc) if not Global.equipped_y_phuc.is_empty() else "Chưa trang bị",
				"phu_kien": VatPham.get_display_name(Global.equipped_phu_kien) if not Global.equipped_phu_kien.is_empty() else "Chưa trang bị",
				"giay": VatPham.get_display_name(Global.equipped_giay) if not Global.equipped_giay.is_empty() else "Chưa trang bị",
				"tran_ban": VatPham.get_display_name(Global.equipped_tran_ban) if not Global.equipped_tran_ban.is_empty() else "Chưa trang bị",
			}
		}
	for c in SAMPLE_CULTIVATORS:
		if str(c["name"]) == target_name:
			return c.duplicate(true)
	for f in friends:
		if str(f.get("name", "")) == target_name:
			return f.duplicate(true)
	return {
		"name": target_name, "realm": "Luyện Khí Tầng 5", "realm_index": 0, "class": "Kiếm Tu",
		"power": 3200, "guild": "Tán Tu", "title": "✦ Tiên Đạo Sơ Thành ✦",
		"online": true, "linh_thach": 1200,
		"equip": {
			"phap_bao": "Hạ phẩm Bảo Kiếm",
			"non_mao": "Chưa trang bị",
			"y_phuc": "Hạ phẩm Đạo Y",
			"phu_kien": "Chưa trang bị",
			"giay": "Chưa trang bị",
			"tran_ban": "Chưa trang bị"
		}
	}

func request_inspect(target_name: String) -> void:
	inspect_requested.emit(get_cultivator_profile(target_name))

# ==============================================================================
# LƯU / TẢI DỮ LIỆU
# ==============================================================================
func _notify_chat(msg: String) -> void:
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.has_method("add_system_message"):
		cs.add_system_message(msg)

func reset_session_state() -> void:
	friends.clear()
	friend_requests.clear()
	blacklist.clear()
	whisper_history.clear()
	guild_data.clear()
	mails.clear()
	active_trade.clear()
	_next_mail_id = 100
	last_guild_perk_date = ""
	last_territory_war_date = ""
	vault_deposit_contrib_date = ""
	vault_deposit_contrib_count = 0
	social_updated.emit()
	guild_updated.emit()
	mail_updated.emit()

func export_sync_data() -> Dictionary:
	return {
		"friends": friends.duplicate(true),
		"friend_requests": friend_requests.duplicate(true),
		"blacklist": blacklist.duplicate(),
		"guild_data": guild_data.duplicate(true),
		"mails": mails.duplicate(true),
		"next_mail_id": _next_mail_id,
		"last_guild_perk_date": last_guild_perk_date,
		"last_territory_war_date": last_territory_war_date,
		"vault_deposit_contrib_date": vault_deposit_contrib_date,
		"vault_deposit_contrib_count": vault_deposit_contrib_count
	}

func import_sync_data(parsed: Dictionary) -> void:
	if parsed.is_empty():
		return
	friends.clear()
	for x in parsed.get("friends", []):
		if x is Dictionary: friends.append((x as Dictionary).duplicate(true))
	friend_requests.clear()
	for x in parsed.get("friend_requests", []):
		if x is Dictionary: friend_requests.append((x as Dictionary).duplicate(true))
	blacklist.clear()
	for x in parsed.get("blacklist", []):
		blacklist.append(str(x))
	var gd = parsed.get("guild_data", {})
	guild_data = (gd as Dictionary).duplicate(true) if gd is Dictionary else {}
	mails.clear()
	for x in parsed.get("mails", []):
		if x is Dictionary: mails.append((x as Dictionary).duplicate(true))
	_next_mail_id = int(parsed.get("next_mail_id", 100))
	last_guild_perk_date = str(parsed.get("last_guild_perk_date", guild_data.get("daily_checkin_date", "")))
	last_territory_war_date = str(parsed.get("last_territory_war_date", guild_data.get("territory_war_date", "")))
	vault_deposit_contrib_date = str(parsed.get("vault_deposit_contrib_date", ""))
	vault_deposit_contrib_count = int(parsed.get("vault_deposit_contrib_count", 0))
	_sync_daily_guild_buff()
	save_data(false)
	social_updated.emit()
	guild_updated.emit()
	mail_updated.emit()

func save_data(trigger_cloud_sync: bool = true) -> void:
	var payload := {
		"friends": friends,
		"friend_requests": friend_requests,
		"blacklist": blacklist,
		"guild_data": guild_data,
		"mails": mails,
		"next_mail_id": _next_mail_id,
		"last_guild_perk_date": last_guild_perk_date,
		"last_territory_war_date": last_territory_war_date,
		"vault_deposit_contrib_date": vault_deposit_contrib_date,
		"vault_deposit_contrib_count": vault_deposit_contrib_count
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
	friends.clear()
	for x in parsed.get("friends", []):
		if x is Dictionary: friends.append(x)
	friend_requests.clear()
	for x in parsed.get("friend_requests", []):
		if x is Dictionary: friend_requests.append(x)
	blacklist.clear()
	for x in parsed.get("blacklist", []):
		blacklist.append(str(x))
	guild_data = parsed.get("guild_data", {})
	mails.clear()
	for x in parsed.get("mails", []):
		if x is Dictionary: mails.append(x)
	_next_mail_id = int(parsed.get("next_mail_id", 100))
	last_guild_perk_date = str(parsed.get("last_guild_perk_date", guild_data.get("daily_checkin_date", "")))
	last_territory_war_date = str(parsed.get("last_territory_war_date", guild_data.get("territory_war_date", "")))
	vault_deposit_contrib_date = str(parsed.get("vault_deposit_contrib_date", ""))
	vault_deposit_contrib_count = int(parsed.get("vault_deposit_contrib_count", 0))
	_sync_daily_guild_buff()
