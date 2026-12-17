extends Node

# ==============================================================================
# DUEL RPC RELAY — Tách riêng node con /root/NetworkManager/DuelRpcRelay
# Giữ nguyên 100% RPC checksum của /root/NetworkManager để tương thích ngược
# với Server đang chạy và không bao giờ gây lỗi process_confirm_path.
# ==============================================================================

var _invite_rl_ms: Dictionary = {} # sender_id -> last_invite_msec
const RL_DUEL_INVITE_MS: int = 1000

func _allow_duel_invite(sender_id: int) -> bool:
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_invite_rl_ms.get(sender_id, -999999))
	if now_ms - prev_ms < RL_DUEL_INVITE_MS:
		return false
	_invite_rl_ms[sender_id] = now_ms
	return true

func clear_peer_cache(peer_id: int) -> void:
	_invite_rl_ms.erase(peer_id)

func _nm() -> Node:
	return get_parent()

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

func _localize_duel_server_msg(msg: String, peer_name: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if not loc or not loc.has_method("get_language") or str(loc.call("get_language")) == "vi":
		return msg
	if "trực tuyến" in msg:
		return _lt("DUEL_ERR_OFFLINE", [peer_name])
	if "người khác" in msg:
		return _lt("DUEL_ERR_OPP_BUSY", [peer_name])
	if "khu vực" in msg:
		return _lt("DUEL_ERR_DIFF_MAP", [peer_name])
	if "từ chối" in msg:
		return _lt("DUEL_DECLINED", [peer_name])
	return _ltx(msg)

func request_duel_invite(target_peer_id: int, target_name: String = "") -> void:
	var nm := _nm()
	if nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and not bool(nm.get("is_server")):
		rpc_id(1, "rpc_send_duel_invite", target_peer_id, target_name)

func request_respond_duel(from_peer_id: int, accepted: bool) -> void:
	var nm := _nm()
	if nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and not bool(nm.get("is_server")):
		rpc_id(1, "rpc_respond_duel_invite", from_peer_id, accepted)

func send_duel_finish(opponent_peer_id: int, loser_is_self: bool = true) -> void:
	if opponent_peer_id <= 0:
		return
	var nm := _nm()
	if nm and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and not bool(nm.get("is_server")):
		rpc_id(1, "rpc_finish_duel", opponent_peer_id, loser_is_self)

func notify_duel_ended_on_disconnect(opp_id: int, winner_name: String, loser_name: String, reason: String) -> void:
	var nm := _nm()
	if nm and bool(nm.get("is_server")):
		rpc_id(opp_id, "rpc_duel_ended", winner_name, loser_name, reason)

@rpc("any_peer", "call_remote", "reliable")
func rpc_send_duel_invite(target_peer_id: int, target_name: String = "") -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var connected_players: Dictionary = nm.get("connected_players")
	var active_duels: Dictionary = nm.get("active_duels")
	var pending_duel_invites: Dictionary = nm.get("pending_duel_invites")
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	if not _allow_duel_invite(sender_id):
		return
	if active_duels.has(sender_id):
		rpc_id(sender_id, "rpc_duel_invite_result", false, target_name, _lt("DUEL_ERR_ALREADY_IN"))
		return
	var resolved_pid: int = target_peer_id
	if (resolved_pid <= 0 or not connected_players.has(resolved_pid)) and not target_name.is_empty():
		resolved_pid = int(nm.call("_find_peer_by_player_name", target_name))
	if resolved_pid <= 0 or resolved_pid == sender_id or not connected_players.has(resolved_pid):
		rpc_id(sender_id, "rpc_duel_invite_result", false, target_name, _lt("DUEL_ERR_OFFLINE", [target_name]))
		return
	var opp_name: String = str(connected_players[resolved_pid].get("name", "Đạo Hữu %d" % resolved_pid))
	if active_duels.has(resolved_pid):
		rpc_id(sender_id, "rpc_duel_invite_result", false, opp_name, _lt("DUEL_ERR_OPP_BUSY", [opp_name]))
		return
	var s_ch: String = str(connected_players[sender_id].get("channel", ""))
	var t_ch: String = str(connected_players[resolved_pid].get("channel", ""))
	if s_ch != t_ch:
		rpc_id(sender_id, "rpc_duel_invite_result", false, opp_name, _lt("DUEL_ERR_DIFF_MAP", [opp_name]))
		return
	pending_duel_invites[resolved_pid] = {"from": sender_id, "time_ms": Time.get_ticks_msec()}
	var from_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu %d" % sender_id))
	rpc_id(resolved_pid, "rpc_receive_duel_invite", sender_id, from_name)

@rpc("authority", "call_remote", "reliable")
func rpc_receive_duel_invite(from_peer_id: int, from_name: String) -> void:
	var nm := _nm()
	if nm and nm.has_method("_emit_duel_invite_received"):
		nm.call("_emit_duel_invite_received", from_peer_id, from_name)

@rpc("any_peer", "call_remote", "reliable")
func rpc_respond_duel_invite(from_peer_id: int, accepted: bool) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var connected_players: Dictionary = nm.get("connected_players")
	var active_duels: Dictionary = nm.get("active_duels")
	var pending_duel_invites: Dictionary = nm.get("pending_duel_invites")
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var pending: Dictionary = pending_duel_invites.get(sender_id, {})
	if pending.is_empty() or int(pending.get("from", -1)) != from_peer_id:
		return
	pending_duel_invites.erase(sender_id)
	if not connected_players.has(from_peer_id):
		return
	var my_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu %d" % sender_id))
	var inviter_name: String = str(connected_players[from_peer_id].get("name", "Đạo Hữu %d" % from_peer_id))
	if not accepted:
		rpc_id(from_peer_id, "rpc_duel_invite_result", false, my_name, _lt("DUEL_DECLINED", [my_name]))
		return
	if active_duels.has(sender_id) or active_duels.has(from_peer_id):
		return
	active_duels[sender_id] = from_peer_id
	active_duels[from_peer_id] = sender_id
	rpc_id(from_peer_id, "rpc_duel_started", sender_id, my_name)
	rpc_id(sender_id, "rpc_duel_started", from_peer_id, inviter_name)

@rpc("authority", "call_remote", "reliable")
func rpc_duel_invite_result(accepted: bool, peer_name: String, message: String) -> void:
	var nm := _nm()
	if nm and nm.has_method("_emit_duel_invite_result"):
		nm.call("_emit_duel_invite_result", accepted, peer_name, _localize_duel_server_msg(message, peer_name))

@rpc("authority", "call_remote", "reliable")
func rpc_duel_started(opp_peer_id: int, opp_name: String) -> void:
	var nm := _nm()
	if nm and nm.has_method("_emit_duel_started"):
		nm.call("_emit_duel_started", opp_peer_id, opp_name)

@rpc("any_peer", "call_remote", "reliable")
func rpc_finish_duel(opponent_peer_id: int, loser_is_self: bool = true) -> void:
	var nm := _nm()
	if not nm or not bool(nm.get("is_server")):
		return
	var connected_players: Dictionary = nm.get("connected_players")
	var active_duels: Dictionary = nm.get("active_duels")
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not bool(nm.call("_are_peers_dueling", sender_id, opponent_peer_id)):
		return
	active_duels.erase(sender_id)
	active_duels.erase(opponent_peer_id)
	var loser_id: int = sender_id if loser_is_self else opponent_peer_id
	var winner_id: int = opponent_peer_id if loser_is_self else sender_id
	var winner_name: String = str(connected_players.get(winner_id, {}).get("name", "Đạo Hữu %d" % winner_id))
	var loser_name: String = str(connected_players.get(loser_id, {}).get("name", "Đạo Hữu %d" % loser_id))
	var reason := _lt("DUEL_END_REASON_10PCT")
	if connected_players.has(sender_id):
		rpc_id(sender_id, "rpc_duel_ended", winner_name, loser_name, reason)
	if connected_players.has(opponent_peer_id):
		rpc_id(opponent_peer_id, "rpc_duel_ended", winner_name, loser_name, reason)

@rpc("authority", "call_remote", "reliable")
func rpc_duel_ended(winner_name: String, loser_name: String, reason: String) -> void:
	var nm := _nm()
	if nm and nm.has_method("_emit_duel_ended"):
		nm.call("_emit_duel_ended", winner_name, loser_name, _ltx(reason))
