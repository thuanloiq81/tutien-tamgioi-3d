extends Node3D

var role: String = "client1"
var port: int = 18910
var run_tag: String = "default"
var _passed: int = 0
var _failed: int = 0

var _login_ok: bool = false
var _login_err: String = ""
var _mail_rejected_msg: String = ""
var _received_chats: Array[Dictionary] = []
var _pvp_hits_received: int = 0
var _party_buffs_received: Array[Dictionary] = []
var _coop_mob_hits_received: int = 0
var _local_dummy: Node3D = null
var _dummy_monster: Node3D = null

func _ready() -> void:
	var auth := get_node_or_null("/root/AuthCharacterCreation")
	if auth:
		auth.visible = false

	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--net-qa-role="):
			role = arg.split("=")[1]
		elif arg.begins_with("--net-qa-port="):
			port = clampi(int(arg.split("=")[1]), 1024, 65535)
		elif arg.begins_with("--net-qa-tag="):
			run_tag = arg.split("=")[1]

	_spawn_local_dummy_player()
	NetworkManager.player_data_loaded.connect(func(): _login_ok = true)
	NetworkManager.login_rejected.connect(func(msg: String): _login_err = msg)
	NetworkManager.mail_rejected.connect(func(msg: String): _mail_rejected_msg = msg)
	ChatSystem.chat_message_received.connect(func(ch: int, sender: String, msg: String):
		_received_chats.append({"ch": ch, "sender": sender, "msg": msg})
	)

	call_deferred("_run_role")

func _spawn_local_dummy_player() -> void:
	var p := Node3D.new()
	p.name = "LocalQADummy"
	p.add_to_group("player")
	var script := GDScript.new()
	script.source_code = """extends Node3D
signal hit_taken(dmg: int)
signal buff_received(buff_type: String, from_name: String, skill_name: String)
var hits: int = 0
func take_damage(amount: int, _attacker: Node = null, _bypass: bool = false) -> void:
	hits += 1
	hit_taken.emit(amount)
func receive_network_party_buff(_from_peer_id: int, from_name: String, buff_type: String, _val: float, _dur: float, skill_name: String = "") -> void:
	buff_received.emit(buff_type, from_name, skill_name)
"""
	script.reload()
	p.set_script(script)
	p.connect("hit_taken", func(_d: int): _pvp_hits_received += 1)
	p.connect("buff_received", func(bt: String, fn: String, sn: String):
		_party_buffs_received.append({"type": bt, "from": fn, "skill": sn})
	)
	add_child(p)
	_local_dummy = p

	# Quái mẫu để kiểm thử đồng bộ Co-op Đánh Quái (CoopRpcRelay)
	var mob := Node3D.new()
	mob.name = "Mob_plains_001"
	mob.add_to_group("monster")
	var mscr := GDScript.new()
	mscr.source_code = """extends Node3D
signal remote_hit(attacker_name: String, dmg: int, remote_hp: int)
var is_arena_opponent: bool = false
var is_summoned_minion: bool = false
func apply_remote_damage(_pid: int, attacker_name: String, dmg: int, _is_crit: bool, remote_hp: int, _remote_max: int) -> void:
	remote_hit.emit(attacker_name, dmg, remote_hp)
"""
	mscr.reload()
	mob.set_script(mscr)
	mob.connect("remote_hit", func(_an: String, _d: int, _rh: int): _coop_mob_hits_received += 1)
	add_child(mob)
	_dummy_monster = mob

func _assert_cond(ok: bool, test_name: String, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("[NET-QA][%s][PASS] %s %s" % [role, test_name, ("(" + detail + ")") if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[NET-QA][%s][FAIL] %s %s" % [role, test_name, ("(" + detail + ")") if not detail.is_empty() else ""])

func _wait_until(pred: Callable, timeout_sec: float = 8.0) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if pred.call():
			return true
		await get_tree().process_frame
	return bool(pred.call())

func _has_chat(prefix: String, ch: int = -1) -> bool:
	for entry in _received_chats:
		if (ch < 0 or int(entry["ch"]) == ch) and prefix in str(entry["msg"]):
			return true
	return false

func _get_chat_msg(prefix: String) -> String:
	for entry in _received_chats:
		if str(entry["msg"]).begins_with(prefix):
			return str(entry["msg"])
	return ""

func _find_remote_by_name(target_name: String) -> Node:
	for n in get_tree().get_nodes_in_group("remote_player"):
		if is_instance_valid(n) and str(n.get("player_name")) == target_name:
			return n
	return null

func _run_role() -> void:
	# Hard failsafe timeout so a client never hangs indefinitely
	get_tree().create_timer(35.0).timeout.connect(func():
		if _failed == 0:
			printerr("[NET-QA][%s][FAIL] global_timeout (35s exceeded)" % role)
			_failed += 1
		_finish_and_quit()
	)

	NetworkManager.connect_to_server("127.0.0.1", port)
	var connected: bool = await _wait_until(func(): return NetworkManager.is_online_connected(), 10.0)
	var st_dbg: int = multiplayer.multiplayer_peer.get_connection_status() if multiplayer.multiplayer_peer else -1
	_assert_cond(connected, "enet_connect", "port=%d status=%d" % [port, st_dbg])
	if not connected:
		_finish_and_quit()
		return

	if role == "client1":
		await _run_client1()
	else:
		await _run_client2()
	_finish_and_quit()

func _run_client1() -> void:
	# 1. Login as client1
	_login_ok = false
	_login_err = ""
	NetworkManager.rpc_id(1, "rpc_login", "qa_net_c1_" + run_tag, "hash_c1")
	await _wait_until(func(): return _login_ok or not _login_err.is_empty(), 5.0)
	_assert_cond(_login_ok, "auth_register_login_c1", _login_err)
	SocialManager.remove_friend("PhapTu_QA2")
	SocialManager.decline_friend_request("PhapTu_QA2")

	Global.player_name = "KiemTu_QA1"
	Global.selected_class = "Kiếm Tu"
	Global.player_exp = 100
	Global.is_in_safe_zone = true
	NetworkManager.request_sync_player_snapshot()

	NetworkManager.set_map_channel("tien_thanh_tam_gioi")
	NetworkManager.rpc_id(1, "rpc_request_join_map", "KiemTu_QA1", "Kiếm Tu", "Luyện Khí Tầng 1", Vector2(2.0, 2.0), "tien_thanh_tam_gioi")

	# 2. Wait for client2 to spawn as RemotePlayer3D
	var seen_c2: bool = await _wait_until(func(): return _find_remote_by_name("PhapTu_QA2") != null, 10.0)
	_assert_cond(seen_c2, "remote_spawn_c2_on_c1")
	var c2_node := _find_remote_by_name("PhapTu_QA2")
	var c2_peer_id: int = int(c2_node.get("peer_id")) if c2_node else 0
	await get_tree().create_timer(0.2).timeout

	# 3. Sync Transform + Animation + Skill VFX + Avatar Appearance (gồm Ngoại Trang + Phi Phong #18) + Đồ Khoe (Pháp Tướng + Ứng Long + Linh Sủng Bạch Hổ)
	NetworkManager.send_avatar_appearance("Nam", 18, "Kiếm Tu")
	NetworkManager.send_avatar_showcase(4, "ung_long", true, "bach_ho")
	NetworkManager.send_transform_update(Vector3(12.5, 0.0, -7.25), 1.45, "run")
	NetworkManager.send_skill_vfx("kiem_4", Vector3(12.5, 0.0, -7.25), Vector3.FORWARD, Vector3(15.0, 0.0, -7.25))
	# Test Kết Bạn Online (Client 1 gửi -> Client 2 đồng ý)
	if c2_peer_id > 0:
		NetworkManager.request_send_friend(c2_peer_id, "PhapTu_QA2")
	# Test Co-op Đánh Quái Online (Client 1 đánh Mob_plains_001 -> Client 2 thấy máu giảm)
	NetworkManager.send_monster_damage("Mob_plains_001", 125, true, 375, 500, Vector3.ZERO)

	# Wait for client2 to confirm transform + vfx + friend + coop monster sync
	var c2_vfx_ack: bool = await _wait_until(func(): return _has_chat("QA_ACK_SYNC"), 8.0)
	_assert_cond(c2_vfx_ack, "c2_acked_transform_anim_vfx")
	var became_friend: bool = await _wait_until(func(): return SocialManager.is_friend("PhapTu_QA2"), 6.0)
	_assert_cond(became_friend, "friend_request_accepted_c1")

	# 4. World & Whisper Chat relay (wait cooldown reset first)
	ChatSystem._dispatch_world_chat("KiemTu_QA1", "Luyện Khí Tầng 1", "QA_WORLD_HELLO")
	await get_tree().create_timer(0.15).timeout
	ChatSystem._dispatch_whisper_chat("KiemTu_QA1", "PhapTu_QA2", "QA_WHISPER_SECRET")

	# 5. Create Party & share party_id via chat
	NetworkManager.request_create_party()
	var party_created: bool = await _wait_until(func(): return PartyManager.is_in_party(), 5.0)
	_assert_cond(party_created, "party_created_on_server", PartyManager.party_id)
	await get_tree().create_timer(1.65).timeout # world chat server cooldown 1.5s
	ChatSystem._dispatch_world_chat("KiemTu_QA1", "Luyện Khí Tầng 1", "QA_PARTY_ID=" + PartyManager.party_id)

	# Wait until Party has 2 members
	var two_members: bool = await _wait_until(func(): return PartyManager.members.size() == 2, 8.0)
	_assert_cond(two_members, "party_sync_2_members_c1", "size=%d" % PartyManager.members.size())
	_assert_cond(c2_node != null and PartyManager.is_party_member(c2_node), "party_recognizes_remote_player_c1")

	# 6. Send Party Chat, Party EXP share & Online Party Buff!
	ChatSystem._dispatch_party_chat(PartyManager.party_id, "KiemTu_QA1", "Luyện Khí Tầng 1", "QA_PARTY_HELLO")
	NetworkManager.send_party_exp_share(250)
	NetworkManager.send_party_buff("atk", 1.45, 7.0, "Cuồng Bạo Ấn", Vector3.ZERO)

	# 7. Server-authority checks: forged mail attach_lt must fail
	_mail_rejected_msg = ""
	NetworkManager.rpc_id(1, "rpc_route_mail", "SpoofedGM", "PhapTu_QA2", "Cheat", "FreeLT", 999999)
	var mail_blocked: bool = await _wait_until(func(): return not _mail_rejected_msg.is_empty(), 5.0)
	_assert_cond(mail_blocked, "anticheat_forged_mail_lt_blocked", _mail_rejected_msg)

	# 8. PvP blocked in Safe Zone + Friendly Fire blocked in Bi Canh
	if c2_peer_id > 0:
		NetworkManager.send_pvp_damage(c2_peer_id, 55) # Safe zone block
	await get_tree().create_timer(0.25).timeout
	NetworkManager.set_map_channel("bi_canh_ha_gioi")
	var c2_bicanh: bool = await _wait_until(func(): return _has_chat("QA_C2_IN_BICANH"), 8.0)
	_assert_cond(c2_bicanh, "c2_entered_bicanh")
	await get_tree().create_timer(0.25).timeout
	if c2_peer_id > 0:
		NetworkManager.send_pvp_damage(c2_peer_id, 66) # Same party block
	await get_tree().create_timer(0.25).timeout

	# Leave party -> wait for c2 to confirm 0 friendly-fire hits before real PvP strike
	NetworkManager.request_leave_party()
	var left_party: bool = await _wait_until(func(): return not PartyManager.is_in_party(), 5.0)
	_assert_cond(left_party, "party_left_c1")
	var c2_ready_pvp: bool = await _wait_until(func(): return _has_chat("QA_READY_FOR_PVP"), 8.0)
	if c2_ready_pvp and c2_peer_id > 0:
		NetworkManager.send_pvp_damage(c2_peer_id, 42)
	var pvp_acked: bool = await _wait_until(func(): return _has_chat("QA_ACK_PVP"), 6.0)
	_assert_cond(pvp_acked, "c2_acked_pvp_hit")

	# 9. Channel isolation: wait for c2 to switch to bi_canh_thuong_gioi -> RemotePlayer3D removed
	var despawned: bool = await _wait_until(func(): return _find_remote_by_name("PhapTu_QA2") == null, 8.0)
	_assert_cond(despawned, "channel_isolation_despawn_c2")

	# 10. Sync updated EXP to server before disconnecting so disk save can be verified
	Global.player_exp += 777
	NetworkManager.request_sync_player_snapshot()
	await get_tree().create_timer(0.35).timeout

func _run_client2() -> void:
	# 1. Wait briefly so client1 creates qa_net_c1_<run_tag> first
	await get_tree().create_timer(0.6).timeout

	# Test wrong password against pre-seeded qa_net_pwcheck account
	_login_ok = false
	_login_err = ""
	NetworkManager.rpc_id(1, "rpc_login", "qa_net_pwcheck", "wrong_password_123")
	await _wait_until(func(): return not _login_err.is_empty(), 4.0)
	_assert_cond(not _login_ok and not _login_err.is_empty(), "auth_wrong_password_rejected", _login_err)

	# Test duplicate session guard against online qa_net_c1_<run_tag>
	_login_ok = false
	_login_err = ""
	NetworkManager.rpc_id(1, "rpc_login", "qa_net_c1_" + run_tag, "hash_c1")
	await _wait_until(func(): return not _login_err.is_empty(), 4.0)
	_assert_cond(not _login_ok and "đang đăng nhập" in _login_err, "auth_duplicate_login_rejected", _login_err)

	# Now login legitimately as client2
	_login_ok = false
	_login_err = ""
	NetworkManager.rpc_id(1, "rpc_login", "qa_net_c2_" + run_tag, "hash_c2")
	await _wait_until(func(): return _login_ok or not _login_err.is_empty(), 5.0)
	_assert_cond(_login_ok, "auth_register_login_c2", _login_err)
	SocialManager.remove_friend("KiemTu_QA1")
	SocialManager.decline_friend_request("KiemTu_QA1")

	Global.player_name = "PhapTu_QA2"
	Global.selected_class = "Pháp Tu"
	Global.player_exp = 50
	Global.is_in_safe_zone = true
	NetworkManager.request_sync_player_snapshot()

	NetworkManager.set_map_channel("tien_thanh_tam_gioi")
	NetworkManager.rpc_id(1, "rpc_request_join_map", "PhapTu_QA2", "Pháp Tu", "Trúc Cơ Tầng 1", Vector2(5.0, 5.0), "tien_thanh_tam_gioi")

	# 2. Verify client1 spawned as RemotePlayer3D
	var seen_c1: bool = await _wait_until(func(): return _find_remote_by_name("KiemTu_QA1") != null, 8.0)
	_assert_cond(seen_c1, "remote_spawn_c1_on_c2")

	# 3. Verify Transform, Anim, Skill VFX, Appearance, Friend Request & Co-op Monster Sync from client1
	var synced_c1: bool = await _wait_until(func():
		var n := _find_remote_by_name("KiemTu_QA1")
		if n == null:
			return false
		var dist: float = (n as Node3D).global_position.distance_to(Vector3(12.5, 0.0, -7.25))
		return dist < 0.75 and str(n.get("_current_anim")) == "run" and str(n.get("_last_skill_tag")) == "kiem_4"
	, 8.0)
	_assert_cond(synced_c1, "transform_anim_vfx_sync_c1_to_c2")
	var outfit_synced: bool = await _wait_until(func():
		var n := _find_remote_by_name("KiemTu_QA1")
		return n != null and int(n.get("dye_index")) == 18 and n.find_child("OutfitCapeSpineAttach", true, false) != null
	, 5.0)
	_assert_cond(outfit_synced, "outfit_and_cape_sync_c1_to_c2")
	var showcase_synced: bool = await _wait_until(func():
		var n := _find_remote_by_name("KiemTu_QA1")
		if n == null:
			return false
		var pid_c1: int = int(n.get("peer_id"))
		return int(n.get("realm_index")) == 4 and n.get_node_or_null("RemoteRealmAura3D") != null and n.get_node_or_null("RemoteBeastMount3D") != null and get_node_or_null("RemoteCompanionPet_%d" % pid_c1) != null
	, 5.0)
	_assert_cond(showcase_synced, "showcase_phap_tuong_mount_pet_sync_c1_to_c2")
	var got_coop_mob: bool = await _wait_until(func(): return _coop_mob_hits_received >= 1, 5.0)
	_assert_cond(got_coop_mob, "coop_monster_damage_sync_c1_to_c2", "hits=%d" % _coop_mob_hits_received)
	var got_friend_req: bool = await _wait_until(func():
		for req in SocialManager.friend_requests:
			if str(req.get("name", "")) == "KiemTu_QA1":
				return true
		return false
	, 5.0)
	_assert_cond(got_friend_req, "friend_request_received_c2")
	if got_friend_req:
		SocialManager.accept_friend_request("KiemTu_QA1")
	_assert_cond(SocialManager.is_friend("KiemTu_QA1"), "friend_accepted_on_c2")
	ChatSystem._dispatch_world_chat("PhapTu_QA2", "Trúc Cơ Tầng 1", "QA_ACK_SYNC")

	# 4. Verify World & Whisper Chat
	var got_world: bool = await _wait_until(func(): return _has_chat("QA_WORLD_HELLO", int(ChatSystem.Channel.WORLD)), 8.0)
	var got_whisper: bool = await _wait_until(func(): return _has_chat("QA_WHISPER_SECRET", int(ChatSystem.Channel.WHISPER)), 8.0)
	_assert_cond(got_world and got_whisper, "chat_world_whisper_relay", "world=%s whisper=%s" % [str(got_world), str(got_whisper)])

	# 5. Join Party when client1 shares party_id
	var got_pid: bool = await _wait_until(func(): return not _get_chat_msg("QA_PARTY_ID=").is_empty(), 8.0)
	_assert_cond(got_pid, "received_party_id_from_c1")
	var target_pid: String = _get_chat_msg("QA_PARTY_ID=").replace("QA_PARTY_ID=", "")
	var exp_before: int = Global.player_exp
	NetworkManager.request_join_party(target_pid)
	var joined_party: bool = await _wait_until(func(): return PartyManager.is_in_party() and PartyManager.members.size() == 2, 6.0)
	_assert_cond(joined_party, "party_sync_2_members_c2", "pid=%s size=%d" % [PartyManager.party_id, PartyManager.members.size()])

	# 6. Verify Party Chat, Party EXP Share & Online Party Buff!
	var got_party_chat: bool = await _wait_until(func(): return _has_chat("QA_PARTY_HELLO", int(ChatSystem.Channel.PARTY)), 6.0)
	var got_party_exp: bool = await _wait_until(func(): return Global.player_exp >= exp_before + 250, 6.0)
	var got_party_buff: bool = await _wait_until(func(): return not _party_buffs_received.is_empty(), 6.0)
	_assert_cond(got_party_chat, "chat_party_relay")
	_assert_cond(got_party_exp, "party_exp_share_net", "exp %d -> %d" % [exp_before, Global.player_exp])
	_assert_cond(got_party_buff, "party_skill_buff_sync_c1_to_c2", "count=%d" % _party_buffs_received.size())

	# 7. Switch to bi_canh_ha_gioi with SafeZone=false, confirm zero hits while still in party
	NetworkManager.set_map_channel("bi_canh_ha_gioi")
	Global.is_in_safe_zone = false
	await get_tree().create_timer(1.65).timeout
	ChatSystem._dispatch_world_chat("PhapTu_QA2", "Trúc Cơ Tầng 1", "QA_C2_IN_BICANH")

	# Wait until c1 leaves party (members drops to 1), ensure 0 friendly-fire hits occurred
	var c1_left: bool = await _wait_until(func(): return PartyManager.members.size() < 2, 8.0)
	_assert_cond(c1_left and _pvp_hits_received == 0, "anticheat_safezone_and_friendly_fire_blocked", "hits=%d" % _pvp_hits_received)
	ChatSystem._dispatch_whisper_chat("PhapTu_QA2", "KiemTu_QA1", "QA_READY_FOR_PVP")

	# 8. Wait for real PvP hit after c1 left party
	var pvp_hit: bool = await _wait_until(func(): return _pvp_hits_received >= 1, 6.0)
	_assert_cond(pvp_hit, "pvp_bicanh_nonparty_works", "hits=%d" % _pvp_hits_received)
	ChatSystem._dispatch_whisper_chat("PhapTu_QA2", "KiemTu_QA1", "QA_ACK_PVP")

	# 9. Switch to bi_canh_thuong_gioi to test channel isolation despawn on c1
	await get_tree().create_timer(0.25).timeout
	NetworkManager.set_map_channel("bi_canh_thuong_gioi")
	await get_tree().create_timer(0.6).timeout

func _finish_and_quit() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	print("[NET-QA][%s][SUMMARY] PASS=%d FAIL=%d" % [role, _passed, _failed])
	if is_instance_valid(_local_dummy):
		_local_dummy.queue_free()
	if is_instance_valid(_dummy_monster):
		_dummy_monster.queue_free()
	get_tree().quit(0 if _failed == 0 and _passed > 0 else 1)
