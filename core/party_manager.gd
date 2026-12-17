extends Node

signal party_updated(members: Array[Dictionary])
signal party_message(msg: String, color: Color)

const MAX_PARTY_SIZE: int = 4
const SHARE_RADIUS: float = 1000.0

var party_id: String = ""
var leader_id: int = 0
var _receiving_network_exp: bool = false
var _applying_network_party: bool = false
# Cấu trúc mỗi thành viên:
# { "id": int, "name": String, "class": String, "realm_index": int, "sub_layer": int, "hp": int, "max_hp": int, "is_bot": bool }
var members: Array[Dictionary] = []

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

func _ready() -> void:
	pass

func is_in_party() -> bool:
	return not members.is_empty()

func is_leader() -> bool:
	if members.is_empty():
		return false
	var my_id: int = _get_my_peer_id()
	return leader_id == my_id

func _get_my_peer_id() -> int:
	if multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		return multiplayer.get_unique_id()
	return 1

func _notify_local_player_party_changed() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			if "party_id" in p:
				p.set("party_id", party_id)
			if p.has_method("recalculate_stats"):
				p.recalculate_stats()
	# Đồng bộ party_id và màu tên Tổ Đội lên toàn bộ RemotePlayer3D đang có mặt trên bản đồ!
	for rp in get_tree().get_nodes_in_group("remote_player"):
		if not is_instance_valid(rp):
			continue
		var matched: bool = false
		if not party_id.is_empty():
			var r_pid: int = int(rp.get("peer_id")) if rp.get("peer_id") != null else -1
			var r_name: String = str(rp.get("player_name")) if rp.get("player_name") != null else ""
			for m in members:
				if (r_pid > 0 and int(m.get("id", -1)) == r_pid) or (not r_name.is_empty() and str(m.get("name", "")) == r_name):
					matched = true
					break
		if "party_id" in rp:
			rp.set("party_id", party_id if matched else "")
		if rp.has_method("_update_overhead"):
			rp.call("_update_overhead")

# ==============================================================================
# KIỂM TRA ĐỒNG ĐỘI (DÙNG ĐỂ TẮT SÁT THƯƠNG ĐỒNG MINH KHI PVP / ĐÁNH AOE)
# ==============================================================================
func is_party_member(node: Node) -> bool:
	if not is_instance_valid(node):
		return false

	# Quái vật không bao giờ là thành viên tổ đội
	if node.is_in_group("monster") or node.is_in_group("monsters") or node.is_in_group("enemy"):
		return false

	# 1. Đồng hành AI / Đệ tử / Phân thân thuộc nhóm party_members
	if node.is_in_group("party_members"):
		return true

	if not is_in_party():
		return false

	# 2. Kiểm tra trùng party_id gắn trên Node
	var node_party_id = node.get("party_id")
	if node_party_id != null and str(node_party_id) != "" and str(node_party_id) == party_id:
		return true

	# 3. Kiểm tra ID thành viên đối với người chơi local (player) & người chơi online (remote_player)
	if node.is_in_group("player") or node.is_in_group("remote_player"):
		var candidate_ids: Array[int] = []
		if node.get("member_id") != null:
			candidate_ids.append(int(node.get("member_id")))
		if node.get("peer_id") != null:
			candidate_ids.append(int(node.get("peer_id")))
		if node.is_in_group("player") and multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			candidate_ids.append(node.get_multiplayer_authority())

		for m in members:
			var m_id: int = int(m.get("id", -1))
			if m_id > 0 and (m_id in candidate_ids):
				return true

	# 4. Kiểm tra theo tên nhân vật/đồng hành (dùng cho cả bot tổ đội & RemotePlayer3D)
	var node_char_name: String = ""
	if node.get("character_name") != null and not str(node.get("character_name")).is_empty():
		node_char_name = str(node.get("character_name"))
	elif node.get("player_name") != null and not str(node.get("player_name")).is_empty():
		node_char_name = str(node.get("player_name"))
	if node_char_name != "":
		for m in members:
			if str(m.get("name", "")) == node_char_name:
				return true

	return false

func are_allies(entity_a: Node, entity_b: Node) -> bool:
	if not is_instance_valid(entity_a) or not is_instance_valid(entity_b):
		return false
	if entity_a.is_in_group("monster") or entity_b.is_in_group("monster") or entity_a.is_in_group("monsters") or entity_b.is_in_group("monsters"):
		return false
	if entity_a == entity_b:
		return true
	if (entity_a.is_in_group("player") or is_party_member(entity_a)) and (entity_b.is_in_group("player") or is_party_member(entity_b)):
		return true
	var p_a: String = str(entity_a.get("party_id")) if entity_a.get("party_id") != null else ""
	var p_b: String = str(entity_b.get("party_id")) if entity_b.get("party_id") != null else ""
	if p_a != "" and p_a == p_b:
		return true
	return false

func _build_self_member_data() -> Dictionary:
	var my_id: int = _get_my_peer_id()
	var players := get_tree().get_nodes_in_group("player")
	var p = players[0] if not players.is_empty() else null
	var cur_hp: int = int(p.get("current_hp")) if p else Global.player_hp
	var max_hp: int = int(p.get("MAX_HP")) if p else max(100, Global.player_hp)

	return {
		"id": my_id,
		"name": _lt("PM_SELF_NAME", "Đạo Hữu (Bạn)"),
		"class": Global.selected_class,
		"realm_index": Global.realm_index,
		"sub_layer": Global.sub_layer,
		"hp": cur_hp,
		"max_hp": max_hp,
		"is_bot": false
	}

func create_party() -> void:
	if is_in_party():
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and not bool(nm.get("is_server")) and nm.has_method("request_create_party"):
		nm.call("request_create_party")
		return
	var me := _build_self_member_data()
	leader_id = int(me["id"])
	party_id = "party_%d" % leader_id
	members = [me]
	_notify_local_player_party_changed()
	party_updated.emit(members)
	party_message.emit(_lt("PM_CREATED", "Đã thành lập Tổ Đội Tu Luyện!"), Color(0.45, 1.0, 0.55))

func leave_party() -> void:
	if not is_in_party():
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if not _applying_network_party and nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and not bool(nm.get("is_server")) and nm.has_method("request_leave_party"):
		nm.call("request_leave_party")
	party_id = ""
	leader_id = 0
	members.clear()
	_notify_local_player_party_changed()
	party_updated.emit(members)
	party_message.emit(_lt("PM_LEFT", "Đã rời khỏi Tổ Đội."), Color(1.0, 0.75, 0.35))

func kick_member(target_id: int) -> void:
	if not is_leader() or target_id == leader_id:
		return
	for i in range(members.size()):
		if int(members[i]["id"]) == target_id:
			var kicked_name: String = str(members[i]["name"])
			members.remove_at(i)
			_notify_local_player_party_changed()
			party_updated.emit(members)
			party_message.emit(_lt("PM_KICKED", "Đã mời {0} rời khỏi đội.", [kicked_name]), Color(1.0, 0.65, 0.35))
			return

# Mời người chơi khác (qua peer_id) hoặc chiêu mộ Đạo Hữu đồng hành để test tổ đội
func invite_or_recruit_companion(custom_name: String = "", peer_id: int = -1) -> void:
	if not is_in_party():
		create_party()
	if members.size() >= MAX_PARTY_SIZE:
		party_message.emit(_lt("PM_FULL", "Tổ đội đã đủ {0}/{1} thành viên!", [MAX_PARTY_SIZE, MAX_PARTY_SIZE]), Color(1.0, 0.35, 0.35))
		return

	var bot_names: Array[String] = ["Lý Trường Sinh", "Tô Mộng Dao", "Mặc Vô Song", "Lâm Thanh Tuyền", "Diệp Phàm", "Hàn Lập"]
	var classes: Array[String] = ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]

	var new_id: int = peer_id if peer_id > 0 else (1000 + randi() % 8999)
	for m in members:
		if int(m["id"]) == new_id:
			return

	var chosen_name: String = custom_name if not custom_name.is_empty() else bot_names[randi() % bot_names.size()]
	var chosen_cls: String = classes[randi() % classes.size()]
	var scaled_hp: int = int((150 + Global.realm_index * 120) * (1.0 + Global.sub_layer * 0.1))

	var member_dict := {
		"id": new_id,
		"name": chosen_name,
		"class": chosen_cls,
		"realm_index": Global.realm_index,
		"sub_layer": Global.sub_layer,
		"hp": scaled_hp,
		"max_hp": scaled_hp,
		"is_bot": (peer_id <= 0)
	}
	members.append(member_dict)
	_notify_local_player_party_changed()
	party_updated.emit(members)
	party_message.emit(_lt("PM_JOINED", "{0} ({1}) đã gia nhập Tổ Đội!", [chosen_name, _ltx(chosen_cls)]), Color(0.4, 0.9, 1.0))

# Tính hệ số thưởng khi đánh quái chung bản đồ (+10% EXP và +5% ATK mỗi đồng đội)
func get_party_exp_multiplier() -> float:
	if members.size() <= 1:
		return 1.0
	return 1.0 + float(members.size() - 1) * 0.10

func get_party_atk_multiplier() -> float:
	if members.size() <= 1:
		return 1.0
	return 1.0 + float(members.size() - 1) * 0.05

func get_party_stat_bonus() -> Dictionary:
	return {
		"atk_mult": get_party_atk_multiplier(),
		"hp_mult": 1.0,
		"mp_mult": 1.0,
		"def_mult": 1.0
	}

func sync_self_vitals(cur_hp: int, max_hp: int) -> void:
	if not is_in_party():
		return
	var my_id: int = _get_my_peer_id()
	for m in members:
		if int(m["id"]) == my_id:
			if int(m["hp"]) != cur_hp or int(m["max_hp"]) != max_hp:
				m["hp"] = cur_hp
				m["max_hp"] = max_hp
				m["realm_index"] = Global.realm_index
				m["sub_layer"] = Global.sub_layer
				party_updated.emit(members)
			break

func apply_network_party_update(p_id: String, new_leader_id: int, net_members: Array) -> void:
	var prev_pid: String = party_id
	var prev_cnt: int = members.size()
	_applying_network_party = true
	party_id = p_id
	leader_id = new_leader_id
	members.clear()
	for entry in net_members:
		if entry is Dictionary:
			members.append(entry.duplicate(true))
	_notify_local_player_party_changed()
	party_updated.emit(members)
	_applying_network_party = false
	if p_id != prev_pid or members.size() != prev_cnt:
		if p_id.is_empty():
			party_message.emit(_lt("PM_LEFT", "Đã rời khỏi Tổ Đội."), Color(1.0, 0.75, 0.35))
		else:
			party_message.emit(_lt("PM_SYNCED", "Đồng bộ Tổ Đội Online ({0} thành viên).", [members.size()]), Color(0.45, 1.0, 0.55))

func apply_network_party_exp(amount: int, from_name: String) -> void:
	if amount <= 0:
		return
	_receiving_network_exp = true
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]) and players[0].has_method("add_exp"):
		players[0].call("add_exp", amount)
	else:
		Global.player_exp += amount
	_receiving_network_exp = false
	party_message.emit(_lt("PM_SHARED_EXP", "+{0} EXP chia sẻ Tổ Đội từ {1}", [amount, from_name]), Color(0.55, 0.95, 1.0))