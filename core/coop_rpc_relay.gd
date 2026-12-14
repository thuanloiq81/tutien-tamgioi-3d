extends Node

# ==============================================================================
# CO-OP RPC RELAY — Tách riêng node con /root/NetworkManager/CoopRpcRelay
# Giữ nguyên 100% RPC checksum của /root/NetworkManager để tương thích ngược.
# Chịu trách nhiệm đồng bộ:
# 1. Đánh quái cùng nhau (Co-op Monster HP / Damage / Death trên cùng kênh bản đồ)
# 2. Buff kỹ năng & Hồi phục Tổ Đội online (HP / MP / Giáp / ATK / DEF)
# 3. Ngoại hình nhân vật từ xa (Giới tính nam/nữ, màu nhuộm, vũ khí cầm tay)
# ==============================================================================
var _cached_appearance: Dictionary = {} # peer_id -> {"gender", "dye_index", "weapon_class"}
var _cached_showcase: Dictionary = {}   # peer_id -> {"realm_index", "mount_id", "is_flying", "companion_pet_id"}
var _server_rl_ms: Dictionary = {}      # "peer_id:action" -> last_msec (server-side rate limit)

const RL_MONSTER_DMG_MS: int = 80
const RL_PARTY_BUFF_MS: int = 400
const RL_APPEARANCE_MS: int = 250
const RL_SHOWCASE_MS: int = 250

func _allow_server_rpc(peer_id: int, action: String, min_interval_ms: int) -> bool:
	var key: String = "%d:%s" % [peer_id, action]
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_server_rl_ms.get(key, -999999))
	if now_ms - prev_ms < min_interval_ms:
		return false
	_server_rl_ms[key] = now_ms
	return true

func clear_peer_cache(peer_id: int) -> void:
	_cached_appearance.erase(peer_id)
	_cached_showcase.erase(peer_id)
	var prefix: String = "%d:" % peer_id
	for k in _server_rl_ms.keys():
		if str(k).begins_with(prefix):
			_server_rl_ms.erase(k)

func apply_cached_to_remote(peer_id: int, remote_node: Node) -> void:
	if not is_instance_valid(remote_node):
		return
	if _cached_appearance.has(peer_id) and remote_node.has_method("apply_avatar_appearance"):
		var a: Dictionary = _cached_appearance[peer_id]
		remote_node.call("apply_avatar_appearance", str(a.get("gender", "Nam")), int(a.get("dye_index", -1)), str(a.get("weapon_class", "Kiếm Tu")))
	if _cached_showcase.has(peer_id) and remote_node.has_method("apply_avatar_showcase"):
		var s: Dictionary = _cached_showcase[peer_id]
		remote_node.call("apply_avatar_showcase", int(s.get("realm_index", 0)), str(s.get("mount_id", "")), bool(s.get("is_flying", false)), str(s.get("companion_pet_id", "")))

func _nm() -> Node:
	return get_parent()

func _is_online_client() -> bool:
	var nm := _nm()
	return nm != null and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and not bool(nm.get("is_server"))

# ==============================================================================
# 1. ĐỒNG BỘ ĐÁNH QUÁI CÙNG NHAU (CO-OP MONSTER COMBAT)
# ==============================================================================
func send_monster_damage(monster_name: String, dmg: int, is_crit: bool, new_hp: int, max_hp_val: int, world_pos: Vector3) -> void:
	if monster_name.strip_edges().is_empty() or dmg <= 0:
		return
	if _is_online_client():
		rpc_id(1, "rpc_server_monster_damage", monster_name, dmg, is_crit, new_hp, max_hp_val, world_pos)

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_monster_damage(monster_name: String, dmg: int, is_crit: bool, new_hp: int, max_hp_val: int, world_pos: Vector3) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var connected_players: Dictionary = nm.get("connected_players")
	if not connected_players.has(sender_id):
		return
	if not _allow_server_rpc(sender_id, "monster_dmg", RL_MONSTER_DMG_MS):
		return
	var s_info: Dictionary = connected_players[sender_id]
	var s_ch: String = str(s_info.get("channel", ""))
	if s_ch.is_empty():
		return
	var sender_name: String = str(s_info.get("name", "Đạo Hữu"))
	var safe_dmg: int = clampi(dmg, 1, 500000)
	var safe_max: int = maxi(1, max_hp_val)
	var safe_hp: int = clampi(new_hp, 0, safe_max)
	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("channel", "")) == s_ch:
			rpc_id(int(pid), "rpc_client_monster_damage", sender_id, sender_name, monster_name, safe_dmg, is_crit, safe_hp, safe_max, world_pos)

@rpc("authority", "call_remote", "reliable")
func rpc_client_monster_damage(attacker_peer_id: int, attacker_name: String, monster_name: String, dmg: int, is_crit: bool, remote_hp: int, remote_max_hp: int, world_pos: Vector3) -> void:
	var tree := get_tree()
	if not tree:
		return
	var target_mob: Node = null
	var best_dist_sq: float = 36.0 # fallback bán kính 6m nếu tên khác nhau
	for m in tree.get_nodes_in_group("monster"):
		if not is_instance_valid(m):
			continue
		if m.name == monster_name:
			target_mob = m
			break
		if m is Node3D and not bool(m.get("is_arena_opponent")) and not bool(m.get("is_summoned_minion")):
			var d_sq: float = (m as Node3D).global_position.distance_squared_to(world_pos)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				target_mob = m
	if is_instance_valid(target_mob) and target_mob.has_method("apply_remote_damage"):
		target_mob.call("apply_remote_damage", attacker_peer_id, attacker_name, dmg, is_crit, remote_hp, remote_max_hp)

# ==============================================================================
# 2. ĐỒNG BỘ BUFF KỸ NĂNG & HỒI PHỤC TỔ ĐỘI ONLINE
# ==============================================================================
func send_party_buff(buff_type: String, value: float, duration: float, skill_name: String, origin: Vector3) -> void:
	if buff_type.is_empty():
		return
	if _is_online_client():
		rpc_id(1, "rpc_server_party_buff", buff_type, value, duration, skill_name, origin)

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_party_buff(buff_type: String, value: float, duration: float, skill_name: String, origin: Vector3) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var connected_players: Dictionary = nm.get("connected_players")
	if not connected_players.has(sender_id):
		return
	if not _allow_server_rpc(sender_id, "party_buff", RL_PARTY_BUFF_MS):
		return
	if not (buff_type in ["atk", "def", "shield", "mp", "hp"]):
		return
	var party_id: String = str(nm.call("_get_peer_party_id", sender_id)) if nm.has_method("_get_peer_party_id") else ""
	var active_parties: Dictionary = nm.get("active_parties")
	if party_id.is_empty() or not active_parties.has(party_id):
		return
	var s_info: Dictionary = connected_players[sender_id]
	var s_ch: String = str(s_info.get("channel", ""))
	var sender_name: String = str(s_info.get("name", "Đồng Đội"))
	var safe_val: float = clampf(value, 0.05, 3.0)
	var safe_dur: float = clampf(duration, 0.0, 20.0)
	var safe_skill: String = skill_name.strip_edges().substr(0, 40)
	for m_id in active_parties[party_id]["members"]:
		var tid: int = int(m_id)
		if tid == sender_id or not connected_players.has(tid):
			continue
		if str(connected_players[tid].get("channel", "")) == s_ch:
			rpc_id(tid, "rpc_client_party_buff", sender_id, sender_name, buff_type, safe_val, safe_dur, safe_skill, origin)

@rpc("authority", "call_remote", "reliable")
func rpc_client_party_buff(from_peer_id: int, from_name: String, buff_type: String, value: float, duration: float, skill_name: String, origin: Vector3) -> void:
	var tree := get_tree()
	if not tree:
		return
	var players := tree.get_nodes_in_group("player")
	if players.is_empty() or not is_instance_valid(players[0]):
		return
	var lp := players[0]
	if lp is Node3D and (lp as Node3D).global_position.distance_to(origin) > 22.0:
		return
	if lp.has_method("receive_network_party_buff"):
		lp.call("receive_network_party_buff", from_peer_id, from_name, buff_type, value, duration, skill_name)

# ==============================================================================
# 3. ĐỒNG BỘ NGOẠI HÌNH AVATAR (GIỚI TÍNH NAM/NỮ, MÀU NHUỘM, VŨ KHÍ)
# ==============================================================================
func send_avatar_appearance(gender: String, dye_index: int, weapon_class: String) -> void:
	if _is_online_client():
		rpc_id(1, "rpc_server_avatar_appearance", gender, dye_index, weapon_class)

func send_cached_appearance_pair(peer_a: int, peer_b: int) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var connected_players: Dictionary = nm.get("connected_players")
	if connected_players.has(peer_a) and connected_players.has(peer_b):
		var a_info: Dictionary = connected_players[peer_a]
		var b_info: Dictionary = connected_players[peer_b]
		rpc_id(peer_b, "rpc_client_avatar_appearance", peer_a, str(a_info.get("gender", "")), int(a_info.get("dye_index", -1)), str(a_info.get("weapon_class", a_info.get("class", "Kiếm Tu"))))
		rpc_id(peer_a, "rpc_client_avatar_appearance", peer_b, str(b_info.get("gender", "")), int(b_info.get("dye_index", -1)), str(b_info.get("weapon_class", b_info.get("class", "Kiếm Tu"))))
		rpc_id(peer_b, "rpc_client_avatar_showcase", peer_a, int(a_info.get("realm_index", 0)), str(a_info.get("mount_id", "")), bool(a_info.get("is_flying", false)), str(a_info.get("companion_pet_id", "")))
		rpc_id(peer_a, "rpc_client_avatar_showcase", peer_b, int(b_info.get("realm_index", 0)), str(b_info.get("mount_id", "")), bool(b_info.get("is_flying", false)), str(b_info.get("companion_pet_id", "")))

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_avatar_appearance(gender: String, dye_index: int, weapon_class: String) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var connected_players: Dictionary = nm.get("connected_players")
	if not connected_players.has(sender_id):
		return
	if not _allow_server_rpc(sender_id, "appearance", RL_APPEARANCE_MS):
		return
	var clean_gender: String = "Nữ" if gender == "Nữ" else "Nam"
	var clean_dye: int = clampi(dye_index, -1, 30)
	var clean_cls: String = weapon_class.strip_edges().substr(0, 96)
	connected_players[sender_id]["gender"] = clean_gender
	connected_players[sender_id]["dye_index"] = clean_dye
	connected_players[sender_id]["weapon_class"] = clean_cls
	var s_ch: String = str(connected_players[sender_id].get("channel", ""))
	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("channel", "")) == s_ch:
			rpc_id(int(pid), "rpc_client_avatar_appearance", sender_id, clean_gender, clean_dye, clean_cls)

@rpc("authority", "call_remote", "reliable")
func rpc_client_avatar_appearance(peer_id: int, gender: String, dye_index: int, weapon_class: String) -> void:
	_cached_appearance[peer_id] = {"gender": gender, "dye_index": dye_index, "weapon_class": weapon_class}
	var nm := _nm()
	var remote_node: Node = nm.call("_get_remote_player_node", peer_id) if (nm and nm.has_method("_get_remote_player_node")) else null
	if is_instance_valid(remote_node) and remote_node.has_method("apply_avatar_appearance"):
		remote_node.call("apply_avatar_appearance", gender, dye_index, weapon_class)

# ==============================================================================
# 4. ĐỒNG BỘ PHÁP TƯỚNG CẢNH GIỚI, THÚ CƯỠI 3D, ĐẰNG VÂN & LINH THÚ ĐỒNG HÀNH
# Chỉ gửi 1 gói siêu nhỏ duy nhất khi đổi trạng thái (0 gói/frame -> mượt trên Mobile!)
# ==============================================================================
func send_avatar_showcase(realm_index: int, mount_id: String, is_flying: bool, companion_pet_id: String) -> void:
	if _is_online_client():
		rpc_id(1, "rpc_server_avatar_showcase", realm_index, mount_id, is_flying, companion_pet_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_avatar_showcase(realm_index: int, mount_id: String, is_flying: bool, companion_pet_id: String) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var connected_players: Dictionary = nm.get("connected_players")
	if not connected_players.has(sender_id):
		return
	if not _allow_server_rpc(sender_id, "showcase", RL_SHOWCASE_MS):
		return
	var clean_realm: int = clampi(realm_index, 0, 13)
	var clean_mount: String = mount_id.strip_edges().substr(0, 24)
	var clean_pet: String = companion_pet_id.strip_edges().substr(0, 24)
	connected_players[sender_id]["realm_index"] = clean_realm
	connected_players[sender_id]["mount_id"] = clean_mount
	connected_players[sender_id]["is_flying"] = is_flying
	connected_players[sender_id]["companion_pet_id"] = clean_pet
	var s_ch: String = str(connected_players[sender_id].get("channel", ""))
	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("channel", "")) == s_ch:
			rpc_id(int(pid), "rpc_client_avatar_showcase", sender_id, clean_realm, clean_mount, is_flying, clean_pet)

@rpc("authority", "call_remote", "reliable")
func rpc_client_avatar_showcase(peer_id: int, realm_index: int, mount_id: String, is_flying: bool, companion_pet_id: String) -> void:
	_cached_showcase[peer_id] = {
		"realm_index": realm_index, "mount_id": mount_id,
		"is_flying": is_flying, "companion_pet_id": companion_pet_id
	}
	var nm := _nm()
	var remote_node: Node = nm.call("_get_remote_player_node", peer_id) if (nm and nm.has_method("_get_remote_player_node")) else null
	if is_instance_valid(remote_node) and remote_node.has_method("apply_avatar_showcase"):
		remote_node.call("apply_avatar_showcase", realm_index, mount_id, is_flying, companion_pet_id)
