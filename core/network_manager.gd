extends Node

signal connection_succeeded
signal connection_failed
signal connection_retrying(attempt: int, max_attempts: int, wait_seconds: float)
signal player_data_loaded
signal login_rejected(reason: String)
signal mail_rejected(reason: String)
signal outfit_action_result(success: bool, message: String, tien_ngoc: int, unlocked_outfits: Array)
signal ad_reward_result(success: bool, message: String, tien_ngoc: int, claims_used: int)
signal remote_skill_vfx_received(peer_id: int, skill_tag: String)
signal friend_request_received(from_peer_id: int, from_name: String)
signal friend_accepted_received(peer_id: int, peer_name: String)
signal party_invite_received(party_id: String, from_peer_id: int, from_name: String)
signal duel_invite_received(from_peer_id: int, from_name: String)
signal duel_invite_result(accepted: bool, peer_name: String, message: String)
signal duel_started(opp_peer_id: int, opp_name: String)
signal duel_ended(winner_name: String, loser_name: String, reason: String)

const DEFAULT_PORT: int = 8910
const MAX_CLIENTS: int = 200
const WS_HANDSHAKE_TIMEOUT_SEC: float = 25.0
const WS_BUFFER_SIZE_BYTES: int = 262144
const AUTO_RETRY_MAX_ATTEMPTS: int = 12
const AUTO_RETRY_DELAY_SECONDS: float = 4.0
const PING_HEARTBEAT_INTERVAL: float = 45.0
const SERVER_OUTFIT_COSTS: Dictionary = {
	"long_phung_hoang_y": 500,
	"thien_ma_chien_bao": 1000,
	"huyen_thien_de_bao": 680,
	"cuu_u_ma_ton": 880,
	"thai_bach_kiem_tien": 580,
	"phuong_hoang_niet_ban": 980,
	"tinh_ha_dao_ton": 1200,
	"thanh_long_ngoc_y": 780,
	"bach_cot_minh_vuong": 920,
	"thien_loi_chien_than": 1100,
	"nguyet_anh_tien_co": 850,
	"hon_don_chi_ton": 1680
}
const SERVER_AD_REWARD_JADE: int = 5
const SERVER_AD_MAX_CLAIMS: int = 10
const SERVER_AD_WINDOW_SECONDS: int = 43200
const SERVER_AD_COOLDOWN_SECONDS: int = 30
const MAX_UNBOUND_LT_GAMEPLAY_GAIN_PER_MIN: int = 6000 # Trần Linh Thạch Không Khóa tối đa/phút qua snapshot (Boss Thế Giới + Khai thác; Đấu Giá do Server tự cộng riêng!)

var is_server: bool = false
# Kênh phòng chơi hiện tại (Tiên Thành chung 1 kênh; 12 Bí Cảnh tách riêng 3 giới Hạ/Thượng/Tiên)
var current_map_channel: String = "tien_thanh_tam_gioi"
# Lưu dữ liệu tài khoản đang online trên Server: { peer_id: { "account_id": String, "auth_hash": String, "channel": String, "name": String, "class": String, "realm": String, "pos": Vector3, "data": Dictionary, ... } }
var connected_players: Dictionary = {}
# Quản lý tổ đội trên Server: { party_id: { "leader": peer_id, "members": Array[int] } }
var active_parties: Dictionary = {}
# Quản lý Tỷ Thí 1-1 trên Server (được phép đánh nhau ở mọi khu vực sau khi đối phương đồng ý):
var active_duels: Dictionary = {}
var pending_duel_invites: Dictionary = {}
var _duel_relay: Node = null
var _coop_relay: Node = null
var _world_state_relay: Node = null

# Lưu trữ vĩnh viễn trên Cloud qua Firebase Firestore REST API (đọc từ biến môi trường Server)
var firebase_project_id: String = ""
var firebase_api_key: String = ""
var firebase_collection: String = "accounts"
var _server_autosave_accum: float = 0.0
var _snapshot_dirty: bool = false
var _snapshot_cooldown: float = 0.0
var _snapshot_periodic_timer: float = 15.0
var _manual_exit_synced: bool = false
var _is_quitting_gracefully: bool = false
var _pending_logout_callback: Callable = Callable()
var _firestore_in_flight: Dictionary = {}
var _firestore_pending: Dictionary = {}
var _firestore_ack_peers: Dictionary = {} # clean_acc -> Array[{"peer_id": int, "rev": int}]
var _target_server_url: String = ""
var _auto_retry_enabled: bool = false
var _retry_attempt: int = 0
var _retry_countdown: float = 0.0
var _ping_timer: float = PING_HEARTBEAT_INTERVAL
var _last_pong_ms: int = 0
var _last_auth_acc: String = ""
var _last_auth_pass_hash: String = ""
var _in_game_reconnecting: bool = false
var _disconnect_overlay: CanvasLayer = null
var _disconnect_status_lbl: Label = null
var _disconnect_retry_btn: Button = null

func remember_login_credentials(acc: String, pass_hash: String) -> void:
	_last_auth_acc = acc.strip_edges()
	_last_auth_pass_hash = pass_hash.strip_edges()

func clear_login_credentials() -> void:
	_last_auth_acc = ""
	_last_auth_pass_hash = ""
	_in_game_reconnecting = false

func clear_all_remote_players() -> void:
	var tree := get_tree()
	if not tree:
		return
	for rp in tree.get_nodes_in_group("remote_player"):
		if is_instance_valid(rp):
			var pid: int = int(rp.get("peer_id"))
			if is_instance_valid(_coop_relay) and _coop_relay.has_method("clear_peer_cache"):
				_coop_relay.call("clear_peer_cache", pid)
			rp.queue_free()

func _ready() -> void:
	var duel_script := load("res://core/duel_rpc_relay.gd")
	if duel_script:
		_duel_relay = Node.new()
		_duel_relay.name = "DuelRpcRelay"
		_duel_relay.set_script(duel_script)
		add_child(_duel_relay)
	var coop_script := load("res://core/coop_rpc_relay.gd")
	if coop_script:
		_coop_relay = Node.new()
		_coop_relay.name = "CoopRpcRelay"
		_coop_relay.set_script(coop_script)
		add_child(_coop_relay)
	var ws_script := load("res://core/world_state_relay.gd")
	if ws_script:
		_world_state_relay = Node.new()
		_world_state_relay.name = "WorldStateRelay"
		_world_state_relay.set_script(ws_script)
		add_child(_world_state_relay)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	# Tự động khởi chạy chế độ Server nếu mở bằng lệnh --server hoặc bản build dedicated server
	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--server" in all_args or OS.has_feature("dedicated_server"):
		var custom_port: int = DEFAULT_PORT
		var env_port: String = OS.get_environment("PORT").strip_edges()
		if not env_port.is_empty() and int(env_port) > 0:
			custom_port = clampi(int(env_port), 1024, 65535)
		for arg in all_args:
			if arg.begins_with("--port="):
				custom_port = clampi(int(arg.split("=")[1]), 1024, 65535)
		start_server(custom_port)
	elif DisplayServer.get_name() != "headless":
		# Chặn thoát đột ngột khi bấm nút X / Alt+F4 để kịp lưu cache & đồng bộ gói RPC lên Server trước khi đóng game
		get_tree().set_auto_accept_quit(false)

static func _looks_like_ipv4(host: String) -> bool:
	var parts := host.split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if part.is_empty() or not part.is_valid_int():
			return false
		var n: int = int(part)
		if n < 0 or n > 255:
			return false
	return true

static func normalize_server_url(raw_addr: String, fallback_port: int = DEFAULT_PORT) -> String:
	var s: String = raw_addr.strip_edges()
	if s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	if s.is_empty():
		return "ws://127.0.0.1:%d" % fallback_port
	if s.begins_with("wss://") or s.begins_with("ws://"):
		return s
	if s.begins_with("https://"):
		return "wss://" + s.substr(8)
	if s.begins_with("http://"):
		return "ws://" + s.substr(7)
	if ":" in s:
		return "ws://" + s
	if s == "localhost" or _looks_like_ipv4(s):
		return "ws://%s:%d" % [s, fallback_port]
	return "wss://" + s

# ================= KHỞI TẠO SERVER & CLIENT (WEBSOCKET CLOUD-READY) =================
func start_server(port: int = DEFAULT_PORT) -> void:
	firebase_project_id = OS.get_environment("FIREBASE_PROJECT_ID").strip_edges()
	firebase_api_key = OS.get_environment("FIREBASE_API_KEY").strip_edges()
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = WS_HANDSHAKE_TIMEOUT_SEC
	peer.inbound_buffer_size = WS_BUFFER_SIZE_BYTES
	peer.outbound_buffer_size = WS_BUFFER_SIZE_BYTES
	var err := peer.create_server(port, "0.0.0.0")
	if err != OK:
		push_error("Không thể khởi tạo WebSocket Server tại cổng %d (Mã lỗi: %d)" % [port, err])
		return
	multiplayer.multiplayer_peer = peer
	is_server = true
	print("[SERVER] WebSocket Server đang lắng nghe tại cổng %d - Sẵn sàng đón đạo hữu!" % port)
	if _is_firestore_enabled():
		print("[SERVER] Đã bật lưu dữ liệu vĩnh viễn Firebase Firestore (project=%s)" % firebase_project_id)
	if is_instance_valid(_world_state_relay) and _world_state_relay.has_method("on_server_started"):
		_world_state_relay.call("on_server_started")

func _process(delta: float) -> void:
	if is_server:
		if connected_players.is_empty():
			return
		_server_autosave_accum += delta
		if _server_autosave_accum >= 60.0:
			_server_autosave_accum = 0.0
			for pid in connected_players.keys():
				_save_player_to_disk(int(pid))
		return

	if _auto_retry_enabled and _retry_countdown > 0.0:
		_retry_countdown -= delta
		if _retry_countdown <= 0.0:
			_retry_countdown = 0.0
			_open_client_peer(_target_server_url)
		return

	if _snapshot_cooldown > 0.0:
		_snapshot_cooldown = maxf(0.0, _snapshot_cooldown - delta)
	if is_online_connected():
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_timer = PING_HEARTBEAT_INTERVAL
			rpc_id(1, "rpc_ping", Time.get_ticks_msec())
	if not (is_online_connected() and Global.get_meta("has_authenticated", false)):
		return
	_snapshot_periodic_timer -= delta
	if _snapshot_dirty and _snapshot_cooldown <= 0.0:
		schedule_sync_player_snapshot(true)
	elif _snapshot_periodic_timer <= 0.0:
		_sync_active_player_to_global()
		schedule_sync_player_snapshot(true)

func _sync_active_player_to_global() -> bool:
	var tree := get_tree()
	if not tree:
		return false
	var players := tree.get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]) and players[0].has_method("save_data_to_global"):
		# TUYỆT ĐỐI KHÔNG đồng bộ ngược từ Player3D khi nó chưa nạp dữ liệu tài khoản đã đăng nhập (tránh xóa sạch Global/Server khi đang ở phòng Xem Trước 3D!)
		if players[0].get("_has_loaded_authenticated_data") != true:
			return false
		players[0].set_meta("_skip_net_sync", true)
		players[0].call("save_data_to_global")
		players[0].remove_meta("_skip_net_sync")
		return true
	return false

func flush_all_local_progress_to_global() -> void:
	if is_server or not Global.get_meta("has_authenticated", false):
		return
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("save_data"):
		osm.call("save_data", false)
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("save_data"):
		sm.call("save_data", false)
	var am := get_node_or_null("/root/AuctionManager")
	if am and am.has_method("save_auction_data"):
		am.call("save_auction_data")
	_sync_active_player_to_global()
	Global.bump_save_revision()
	Global.save_online_cache()

func save_and_quit_gracefully() -> void:
	if _is_quitting_gracefully:
		return
	_is_quitting_gracefully = true
	if is_server:
		for pid in connected_players.keys():
			_save_player_to_disk(int(pid), true)
		get_tree().create_timer(0.6).timeout.connect(func():
			get_tree().quit()
		, CONNECT_ONE_SHOT)
		return
	if Global.get_meta("has_authenticated", false):
		flush_all_local_progress_to_global()
		if is_online_connected() and not _manual_exit_synced:
			_manual_exit_synced = true
			rpc_id(1, "rpc_sync_player_snapshot", Global.export_save_data(), true)
			# Chờ Server xác nhận đã ghi xong Cloud Firestore (rpc_sync_player_snapshot_ack) hoặc tối đa 4.5s nếu mạng 4G chậm rồi mới đóng game
			get_tree().create_timer(4.5).timeout.connect(func():
				if _is_quitting_gracefully:
					get_tree().quit()
			, CONNECT_ONE_SHOT)
			return
	get_tree().quit()

## Đồng bộ & chờ Server xác nhận đã lưu xong Cloud Firestore trước khi đóng WebSocket lúc Đăng Xuất!
func flush_and_logout_gracefully(on_done: Callable) -> void:
	if is_server or not Global.get_meta("has_authenticated", false):
		if on_done.is_valid():
			on_done.call()
		return
	flush_all_local_progress_to_global()
	if is_online_connected():
		_pending_logout_callback = on_done
		rpc_id(1, "rpc_sync_player_snapshot", Global.export_save_data(), true)
		get_tree().create_timer(3.5).timeout.connect(func():
			if _pending_logout_callback.is_valid():
				var cb := _pending_logout_callback
				_pending_logout_callback = Callable()
				cb.call()
		, CONNECT_ONE_SHOT)
		return
	if on_done.is_valid():
		on_done.call()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_and_quit_gracefully()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not is_server and Global.get_meta("has_authenticated", false):
			flush_all_local_progress_to_global()
			if is_online_connected() and not _manual_exit_synced:
				request_sync_player_snapshot()

func connect_to_server(ip_or_url: String, port: int = DEFAULT_PORT, enable_retry: bool = true) -> void:
	var url: String = normalize_server_url(ip_or_url, port)
	_target_server_url = url
	_retry_attempt = 0
	_retry_countdown = 0.0
	_auto_retry_enabled = enable_retry
	_ping_timer = PING_HEARTBEAT_INTERVAL
	is_server = false
	_open_client_peer(url)

func _open_client_peer(url: String) -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = WS_HANDSHAKE_TIMEOUT_SEC
	peer.inbound_buffer_size = WS_BUFFER_SIZE_BYTES
	peer.outbound_buffer_size = WS_BUFFER_SIZE_BYTES
	var err := peer.create_client(url)
	if err != OK:
		if not _schedule_auto_retry():
			_auto_retry_enabled = false
			connection_failed.emit()
		return
	multiplayer.multiplayer_peer = peer
	is_server = false

func cancel_auto_retry(close_peer: bool = false) -> void:
	_auto_retry_enabled = false
	_retry_attempt = 0
	_retry_countdown = 0.0
	if close_peer and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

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

func _localize_server_msg(msg: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if not loc or not loc.has_method("get_language") or str(loc.call("get_language")) == "vi":
		return msg
	var rx := RegEx.new()
	if "Tiên Ngọc trên Server" in msg:
		rx.compile("(\\d+).*?(\\d+)")
		var m := rx.search(msg)
		if m:
			return _lt("NET_OUTFIT_NO_JADE", [m.get_string(1), m.get_string(2)])
	elif "giây nữa để xem tiếp" in msg:
		rx.compile("(\\d+)")
		var m := rx.search(msg)
		if m:
			return _lt("NET_AD_WAIT_SEC", [m.get_string(1)])
	elif "Làm mới sau" in msg and "/" in msg:
		rx.compile("(\\d+)/(\\d+).*?(\\d+)\\D+(\\d+)")
		var m := rx.search(msg)
		if m:
			return _lt("NET_AD_LIMIT_REACHED", [m.get_string(1), m.get_string(2), m.get_string(3), m.get_string(4)])
	elif "Xác thực Server thành công" in msg:
		rx.compile("\\+(\\d+).*?(\\d+)/(\\d+)")
		var m := rx.search(msg)
		if m:
			return _lt("NET_AD_SUCCESS", [m.get_string(1), m.get_string(2), m.get_string(3)])
	return _ltx(msg)

func _schedule_auto_retry() -> bool:
	if is_server or not _auto_retry_enabled or _target_server_url.is_empty():
		return false
	if _retry_attempt >= AUTO_RETRY_MAX_ATTEMPTS:
		return false
	_retry_attempt += 1
	_retry_countdown = AUTO_RETRY_DELAY_SECONDS
	if _in_game_reconnecting:
		_show_disconnect_overlay(_lt("NET_RECONNECT_TRY", [_retry_attempt, AUTO_RETRY_MAX_ATTEMPTS, "%.1f" % AUTO_RETRY_DELAY_SECONDS]), false)
	connection_retrying.emit(_retry_attempt, AUTO_RETRY_MAX_ATTEMPTS, AUTO_RETRY_DELAY_SECONDS)
	return true

func _on_connected_to_server() -> void:
	_auto_retry_enabled = false
	_retry_attempt = 0
	_retry_countdown = 0.0
	_ping_timer = PING_HEARTBEAT_INTERVAL
	if _in_game_reconnecting and not _last_auth_acc.is_empty() and not _last_auth_pass_hash.is_empty():
		rpc_id(1, "rpc_login", _last_auth_acc, _last_auth_pass_hash)
		return
	connection_succeeded.emit()

func _on_connection_failed() -> void:
	if _schedule_auto_retry():
		return
	_auto_retry_enabled = false
	if _in_game_reconnecting:
		_in_game_reconnecting = false
		_show_disconnect_overlay(_lt("NET_RECONNECT_FAIL"), true)
		return
	connection_failed.emit()

func _on_server_disconnected() -> void:
	if is_server:
		return
	if Global.get_meta("has_authenticated", false):
		# Mất mạng giữa trận (vd: điện thoại chuyển Wi-Fi <-> 4G): KHÓA CHƠI NGOẠI TUYẾN ngay, xóa bóng người chơi cũ và tự kết nối lại
		clear_all_remote_players()
		if _is_quitting_gracefully:
			return
		Global.set_meta("network_disconnected_lock", true)
		if not _target_server_url.is_empty() and not _last_auth_acc.is_empty():
			_in_game_reconnecting = true
			_auto_retry_enabled = true
			_retry_attempt = 0
			_show_disconnect_overlay(_lt("NET_DISCONN_AUTO"), false)
			if _schedule_auto_retry():
				return
		_in_game_reconnecting = false
		_auto_retry_enabled = false
		_show_disconnect_overlay(_lt("NET_DISCONN_MANUAL"), true)
		return
	if _schedule_auto_retry():
		return
	_auto_retry_enabled = false
	connection_failed.emit()

func _ensure_disconnect_overlay() -> void:
	if is_instance_valid(_disconnect_overlay) or DisplayServer.get_name() == "headless":
		return
	var cl := CanvasLayer.new()
	cl.name = "OnlineDisconnectGuardOverlay"
	cl.layer = 140
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.06, 0.86)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 210)
	UITheme.apply_ancient_window(card, Vector2(360, 210))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.name = "DisconnectTitleLbl"
	title.text = _lt("NET_OVERLAY_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.30))
	vb.add_child(title)

	_disconnect_status_lbl = Label.new()
	_disconnect_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_disconnect_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_disconnect_status_lbl.add_theme_font_size_override("font_size", 13)
	_disconnect_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	vb.add_child(_disconnect_status_lbl)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)

	_disconnect_retry_btn = Button.new()
	_disconnect_retry_btn.text = _lt("NET_BTN_RETRY")
	_disconnect_retry_btn.custom_minimum_size = Vector2(150, 40)
	UITheme.apply_gold_button(_disconnect_retry_btn, true)
	_disconnect_retry_btn.pressed.connect(func():
		if not _target_server_url.is_empty() and not _last_auth_acc.is_empty():
			_in_game_reconnecting = true
			_auto_retry_enabled = true
			_retry_attempt = 0
			_show_disconnect_overlay(_lt("NET_RECONNECTING"), false)
			_open_client_peer(_target_server_url)
	)
	hb.add_child(_disconnect_retry_btn)

	var btn_login_back := Button.new()
	btn_login_back.name = "DisconnectLoginBtn"
	btn_login_back.text = _lt("NET_BTN_LOGIN")
	btn_login_back.custom_minimum_size = Vector2(140, 40)
	UITheme.apply_gold_button(btn_login_back, false)
	btn_login_back.pressed.connect(func():
		_hide_disconnect_overlay()
		var auth := get_node_or_null("/root/AuthCharacterCreation")
		if auth and auth.has_method("_complete_logout_and_show_login"):
			auth.call("_complete_logout_and_show_login")
	)
	hb.add_child(btn_login_back)

	add_child(cl)
	_disconnect_overlay = cl

func _show_disconnect_overlay(msg: String, allow_manual_retry: bool) -> void:
	Global.set_meta("network_disconnected_lock", true)
	_ensure_disconnect_overlay()
	if is_instance_valid(_disconnect_overlay):
		_disconnect_overlay.visible = true
		var t_lbl := _disconnect_overlay.find_child("DisconnectTitleLbl", true, false) as Label
		if is_instance_valid(t_lbl):
			t_lbl.text = _lt("NET_OVERLAY_TITLE")
		var b_lgn := _disconnect_overlay.find_child("DisconnectLoginBtn", true, false) as Button
		if is_instance_valid(b_lgn):
			b_lgn.text = _lt("NET_BTN_LOGIN")
	if is_instance_valid(_disconnect_status_lbl):
		_disconnect_status_lbl.text = msg
	if is_instance_valid(_disconnect_retry_btn):
		_disconnect_retry_btn.text = _lt("NET_BTN_RETRY")
		_disconnect_retry_btn.disabled = not allow_manual_retry

func _hide_disconnect_overlay() -> void:
	Global.set_meta("network_disconnected_lock", false)
	if is_instance_valid(_disconnect_overlay):
		_disconnect_overlay.visible = false

@rpc("any_peer", "call_remote", "unreliable")
func rpc_ping(client_ms: int) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id > 0:
		rpc_id(sender_id, "rpc_pong", client_ms)

@rpc("authority", "call_remote", "unreliable")
func rpc_pong(_client_ms: int) -> void:
	_last_pong_ms = Time.get_ticks_msec()

func _on_peer_connected(id: int) -> void:
	if is_server:
		print("[SERVER] Đạo hữu kết nối: peer_id = %d" % id)

func _on_peer_disconnected(id: int) -> void:
	if is_server:
		_save_player_to_disk(id)
		_leave_party_server(id)
		_clear_duel_for_peer_server(id, _lt("NET_DUEL_OPP_LEFT"))
		if is_instance_valid(_coop_relay) and _coop_relay.has_method("clear_peer_cache"):
			_coop_relay.call("clear_peer_cache", id)
		if is_instance_valid(_duel_relay) and _duel_relay.has_method("clear_peer_cache"):
			_duel_relay.call("clear_peer_cache", id)
		connected_players.erase(id)
		for pid in connected_players.keys():
			rpc_id(int(pid), "rpc_remove_remote_player", id)
		print("[SERVER] Đạo hữu thoát: peer_id = %d" % id)
	else:
		remove_remote_player(id)

# ================= ĐĂNG NHẬP & ĐỒNG BỘ DỮ LIỆU =================
@rpc("any_peer", "call_remote", "reliable")
func rpc_login(account_id: String, password_hash: String) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var clean_acc: String = account_id.strip_edges().validate_filename()
	if clean_acc.is_empty():
		rpc_id(sender_id, "rpc_login_result", false, {}, _lt("NET_AUTH_INVALID_ACC"))
		return

	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("account_id", "")) == clean_acc:
			rpc_id(sender_id, "rpc_login_result", false, {}, _lt("NET_AUTH_ALREADY_ON"))
			return

	var save_data: Dictionary = {}
	var loaded_from_cloud: bool = false
	if _is_firestore_enabled():
		save_data = await _firestore_load_account(clean_acc, password_hash)
		if not is_online_connected() or not (sender_id in multiplayer.get_peers()):
			return
		if bool(save_data.get("_firestore_error", false)):
			rpc_id(sender_id, "rpc_login_result", false, {}, _lt("NET_AUTH_CLOUD_BUSY"))
			return
		loaded_from_cloud = true
	else:
		save_data = _load_player_from_disk(clean_acc, password_hash)
	if save_data.is_empty():
		rpc_id(sender_id, "rpc_login_result", false, {}, _lt("NET_AUTH_WRONG_PASS"))
		return

	save_data.erase("_firestore_error")
	save_data["account_id"] = clean_acc
	var st: Dictionary = save_data.get("stats", {})
	var p_name: String = str(st.get("name", clean_acc))
	var p_class: String = str(st.get("selected_class", "Kiếm Tu"))
	var p_realm_idx: int = int(st.get("realm_index", 0))
	var p_realm: String = Global.REALM_NAMES[clampi(p_realm_idx, 0, Global.REALM_NAMES.size() - 1)]
	var stored_hash: String = str(save_data.get("_auth_hash", password_hash))
	var saved_gender: String = str(st.get("gender", "Nữ" if p_class == "Pháp Tu" else "Nam"))
	var saved_oid: String = str(save_data.get("active_outfit_id", ""))
	var saved_dye: int = OutfitDye3D.get_preset_index_by_shop_id(saved_oid)
	if saved_dye < 0:
		saved_dye = int(save_data.get("outfit_dye_index", -1))

	connected_players[sender_id] = {
		"account_id": clean_acc,
		"auth_hash": stored_hash,
		"channel": current_map_channel,
		"name": p_name,
		"class": p_class,
		"realm": p_realm,
		"gender": saved_gender,
		"dye_index": saved_dye,
		"weapon_class": EquipmentVisual3D.encode_network_appearance_from_save_dict(save_data, p_class, saved_gender),
		"realm_index": clampi(p_realm_idx, 0, 13),
		"mount_id": "",
		"is_flying": false,
		"companion_pet_id": str(save_data.get("active_companion_pet_id", "")),
		"pos": Vector3.ZERO,
		"data": save_data.duplicate(true),
		"last_pvp_ms": 0,
		"last_boss_ms": 0,
		"last_auction_ms": 0,
		"last_chat_ms": 0,
		"last_vfx_ms": 0
	}
	# Chỉ ghi mirror ra ổ đĩa cục bộ khi vừa tải từ Firestore, KHÔNG bắn PATCH ngược lên Cloud lúc vừa đăng nhập
	_save_player_to_disk(sender_id, not loaded_from_cloud)

	var client_payload: Dictionary = save_data.duplicate(true)
	client_payload.erase("_auth_hash")
	rpc_id(sender_id, "rpc_login_result", true, client_payload, _lt("NET_AUTH_OK"))
	if is_instance_valid(_world_state_relay) and _world_state_relay.has_method("push_world_state_to_peer"):
		_world_state_relay.call("push_world_state_to_peer", sender_id, p_name)

@rpc("authority", "call_remote", "reliable")
func rpc_login_result(success: bool, save_data: Dictionary, msg: String) -> void:
	if success:
		_manual_exit_synced = false
		_is_quitting_gracefully = false
		_pending_logout_callback = Callable()
		_hide_disconnect_overlay()
		Global.reset_session_state_for_login()
		var acc_id: String = str(save_data.get("account_id", Global.current_account_id)).strip_edges().validate_filename()
		if not acc_id.is_empty():
			Global.current_account_id = acc_id
		# GAME 100% ONLINE-ONLY: Dữ liệu từ Server / Cloud Firestore là NGUỒN CHÂN LÝ DUY NHẤT!
		# Tuyệt đối KHÔNG cho file JSON cục bộ trên máy ghi đè cảnh giới, túi đồ hay Linh Thạch lên Server!
		var final_data: Dictionary = save_data.duplicate(true)
		var needs_resync_to_cloud: bool = false
		var has_cloud_online_sys: bool = (final_data.get("online_systems") is Dictionary) and not (final_data["online_systems"] as Dictionary).is_empty()
		Global.import_save_data(final_data)
		if not has_cloud_online_sys:
			needs_resync_to_cloud = true
		Global.save_online_cache(true)
		if needs_resync_to_cloud:
			call_deferred("request_sync_player_snapshot")
		if _in_game_reconnecting:
			_in_game_reconnecting = false
			var cs := get_node_or_null("/root/ChatSystem")
			if cs and cs.has_method("add_message"):
				cs.call("add_message", "Hệ Thống", _lt("NET_RECONN_RESTORED"), "Hệ Thống", Color(0.45, 1.0, 0.65))
			var tree_rc := get_tree()
			if tree_rc:
				for p in tree_rc.get_nodes_in_group("player"):
					if is_instance_valid(p):
						if p.has_method("load_data_from_global"):
							p.call("load_data_from_global")
						if p.has_method("recalculate_stats"):
							p.call("recalculate_stats")
						if p.has_method("_notify_network_join_map"):
							p.call_deferred("_notify_network_join_map")
			return
		player_data_loaded.emit()
	else:
		cancel_auto_retry(false)
		var loc_msg: String = _localize_server_msg(msg)
		push_warning("Login failed: " + loc_msg)
		login_rejected.emit(loc_msg)

func request_sync_player_snapshot(expect_ack: bool = false) -> void:
	if is_online_connected() and not is_server:
		Global.bump_save_revision()
		rpc_id(1, "rpc_sync_player_snapshot", Global.export_save_data(), expect_ack)

func _count_non_empty_inv_slots(data: Dictionary) -> int:
	var slots = data.get("inventory_slots", [])
	if not (slots is Array):
		return 0
	var cnt: int = 0
	for it in (slots as Array):
		if it is Dictionary and not (it as Dictionary).is_empty():
			cnt += 1
	return cnt

@rpc("authority", "call_remote", "reliable")
func rpc_sync_player_snapshot_ack(_saved_rev: int) -> void:
	if _pending_logout_callback.is_valid():
		var cb := _pending_logout_callback
		_pending_logout_callback = Callable()
		get_tree().create_timer(0.05).timeout.connect(func():
			if cb.is_valid():
				cb.call()
		, CONNECT_ONE_SHOT)
		return
	if _is_quitting_gracefully:
		get_tree().create_timer(0.08).timeout.connect(func():
			get_tree().quit()
		, CONNECT_ONE_SHOT)

func schedule_sync_player_snapshot(immediate: bool = false) -> void:
	if not is_online_connected() or is_server or not Global.get_meta("has_authenticated", false):
		return
	if immediate or _snapshot_cooldown <= 0.0:
		request_sync_player_snapshot()
		_snapshot_dirty = false
		_snapshot_cooldown = 2.5
		_snapshot_periodic_timer = 15.0
	else:
		_snapshot_dirty = true

@rpc("any_peer", "call_remote", "reliable")
func rpc_sync_player_snapshot(snapshot: Dictionary, expect_ack: bool = false) -> void:
	if not is_server or snapshot.is_empty():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var entry: Dictionary = connected_players[sender_id]
	var cur_data: Dictionary = entry.get("data", {})
	var cur_rev: int = int(cur_data.get("save_revision", 0))
	var req_rev: int = int(snapshot.get("save_revision", 0))
	var cur_stats: Dictionary = cur_data.get("stats", {}) if cur_data.get("stats") is Dictionary else {}
	var new_stats: Dictionary = snapshot.get("stats", {}) if snapshot.get("stats") is Dictionary else {}
	var old_realm: int = int(cur_stats.get("realm_index", 0))
	var old_sub_layer: int = clampi(int(cur_stats.get("sub_layer", 1)), 1, 9)
	var req_realm: int = int(new_stats.get("realm_index", old_realm))
	var req_sub_layer: int = clampi(int(new_stats.get("sub_layer", old_sub_layer)), 1, 9)
	var req_higher_progress: bool = (req_realm > old_realm) or (req_realm == old_realm and req_sub_layer > old_sub_layer)
	# Chặn gói snapshot cũ đến muộn ghi đè ngược tiến độ mới hơn — NHƯNG KHÔNG BAO GIỜ từ chối gói vừa đột phá cảnh giới/tầng cao hơn!
	if req_rev > 0 and cur_rev > 0 and req_rev < cur_rev and not req_higher_progress:
		if expect_ack:
			rpc_id(sender_id, "rpc_sync_player_snapshot_ack", cur_rev)
		return

	var old_eq_cnt: int = Global._count_equipped_slots_in_dict(cur_data)
	var req_eq_cnt: int = Global._count_equipped_slots_in_dict(snapshot)
	var old_inv_cnt: int = _count_non_empty_inv_slots(cur_data)
	var req_inv_cnt: int = _count_non_empty_inv_slots(snapshot)

	# LÁ CHẮN CHỐNG XÓA NHẦM TRÊN SERVER: Chặn tuyệt đối gói snapshot rỗng chưa khởi tạo ghi đè tài khoản đã có tiến độ/trang bị!
	if (old_realm > 0 or old_sub_layer > 1 or old_eq_cnt > 1 or old_inv_cnt > 0) and (req_realm == 0 and req_sub_layer <= 1 and int(new_stats.get("exp", 0)) == 0 and req_eq_cnt == 0 and req_inv_cnt == 0):
		push_warning("[SERVER] Chặn gói snapshot rỗng chưa khởi tạo ghi đè tài khoản %s!" % str(entry.get("account_id", "")))
		if expect_ack:
			rpc_id(sender_id, "rpc_sync_player_snapshot_ack", cur_rev)
		return

	# Không cho phép tuột cảnh giới hay tuột tầng khi đồng bộ (nhưng cho phép khôi phục tiến độ cao hơn từ cache)
	var safe_realm: int = clampi(req_realm, old_realm, Global.REALM_NAMES.size() - 1)
	var safe_sub_layer: int = maxi(old_sub_layer, req_sub_layer) if safe_realm == old_realm else req_sub_layer

	var old_exp: int = int(cur_stats.get("exp", 0))
	var req_exp: int = int(new_stats.get("exp", old_exp))
	var req_max_exp: int = maxi(500000, int(new_stats.get("max_exp", 500000)))
	var max_exp_gain: int = maxi(500000, req_max_exp * 4)
	var safe_exp: int = maxi(0, req_exp) if (safe_realm > old_realm or safe_sub_layer > old_sub_layer) else maxi(0, mini(req_exp, old_exp + max_exp_gain))

	var old_ngoc: int = int(cur_data.get("tien_ngoc", 0))
	var req_ngoc: int = int(snapshot.get("tien_ngoc", old_ngoc))
	# Siết an toàn: snapshot từ client KHÔNG BAO GIỜ được tự tăng Tiên Ngọc; chỉ server RPC mới được cộng
	var safe_ngoc: int = clampi(req_ngoc, 0, old_ngoc)

	# Giữ danh sách ngoại trang đã mở khóa theo bản chuẩn trên Server (chống client tự ghi đè)
	var server_outfits: Array = []
	var cur_outfits = cur_data.get("unlocked_outfits", [])
	if cur_outfits is Array:
		for oid in cur_outfits:
			var s_oid: String = str(oid)
			if not s_oid.is_empty() and not (s_oid in server_outfits):
				server_outfits.append(s_oid)

	var req_active_outfit: String = str(snapshot.get("active_outfit_id", cur_data.get("active_outfit_id", "")))
	var safe_active_outfit: String = req_active_outfit if (req_active_outfit.is_empty() or req_active_outfit == "default" or (req_active_outfit in server_outfits)) else str(cur_data.get("active_outfit_id", ""))
	var safe_dye_idx: int = clampi(int(snapshot.get("outfit_dye_index", cur_data.get("outfit_dye_index", -1))), -1, OutfitDye3D.OUTFIT_PRESETS.size() - 1)

	var merged: Dictionary = snapshot.duplicate(true)
	merged.erase("_auth_hash")
	merged["account_id"] = str(entry.get("account_id", ""))
	merged["save_revision"] = maxi(cur_rev + 1, req_rev)
	merged["saved_at_unix"] = int(Time.get_unix_time_from_system())
	if not new_stats.is_empty():
		var ms: Dictionary = merged.get("stats", {})
		ms["realm_index"] = safe_realm
		ms["sub_layer"] = safe_sub_layer
		ms["exp"] = safe_exp
		merged["stats"] = ms
		var new_name: String = str(ms.get("name", entry.get("name", "Đạo Hữu"))).strip_edges()
		if not new_name.is_empty():
			entry["name"] = new_name
		entry["class"] = str(ms.get("selected_class", entry.get("class", "Kiếm Tu")))
		entry["realm"] = Global.REALM_NAMES[clampi(safe_realm, 0, Global.REALM_NAMES.size() - 1)]
	merged["tien_ngoc"] = safe_ngoc
	merged["unlocked_outfits"] = server_outfits
	merged["active_outfit_id"] = safe_active_outfit
	merged["outfit_dye_index"] = safe_dye_idx

	# LÁ CHẮN CHỐNG BƠM LINH THẠCH KHÔNG KHÓA QUA SNAPSHOT CLIENT:
	# Chỉ cho phép tăng hợp lệ từ đổi Tiên Ngọc (1:10) + ngân sách rơi Boss/khai thác 6,000 LT/phút;
	# mọi giao dịch Sàn Đấu Giá do Server tự trừ/cộng trực tiếp trên kho Server!
	var inv_tampered: bool = not validate_snapshot_unbound_lt(entry, cur_data, merged, old_ngoc, safe_ngoc)

	# Hợp nhất đơn điệu dữ liệu phúc lợi / quà online / danh hiệu (chống reset hoặc nhận lại mốc quà online)
	var old_os: Dictionary = cur_data.get("online_systems", {}) if cur_data.get("online_systems") is Dictionary else {}
	var new_os: Dictionary = merged.get("online_systems", {}) if merged.get("online_systems") is Dictionary else {}
	if not old_os.is_empty() or not new_os.is_empty():
		merged["online_systems"] = _merge_online_systems_server(old_os, new_os)

	if cur_data.has("_ad_state") and cur_data["_ad_state"] is Dictionary:
		merged["_ad_state"] = (cur_data["_ad_state"] as Dictionary).duplicate(true)
	merged["_auth_hash"] = str(entry.get("auth_hash", ""))
	entry["data"] = merged
	entry["dye_index"] = safe_dye_idx
	entry["weapon_class"] = EquipmentVisual3D.encode_network_appearance_from_save_dict(merged, str(entry.get("class", "Kiếm Tu")), str(entry.get("gender", "Nam")))
	if expect_ack and _is_firestore_enabled():
		var acc_ack_key: String = str(entry.get("account_id", "")).validate_filename()
		if not acc_ack_key.is_empty():
			if not _firestore_ack_peers.has(acc_ack_key):
				_firestore_ack_peers[acc_ack_key] = []
			(_firestore_ack_peers[acc_ack_key] as Array).append({"peer_id": sender_id, "rev": int(merged["save_revision"])})
		_save_player_to_disk(sender_id, true)
	else:
		_save_player_to_disk(sender_id, true)
		if expect_ack:
			rpc_id(sender_id, "rpc_sync_player_snapshot_ack", int(merged["save_revision"]))
	if inv_tampered and is_instance_valid(_world_state_relay):
		var auth_inv: Array = (merged.get("inventory_slots", []) as Array).duplicate(true)
		_world_state_relay.rpc_id(sender_id, "rpc_client_force_inventory_sync", auth_inv, int(merged["save_revision"]), _lt("NET_ANTICHEAT_LT_SYNC"))

func validate_snapshot_unbound_lt(entry: Dictionary, cur_data: Dictionary, merged: Dictionary, old_ngoc: int, safe_ngoc: int) -> bool:
	var ws_cls = load("res://core/world_state_relay.gd")
	if not ws_cls:
		return true
	var old_inv: Array = cur_data.get("inventory_slots", []) if cur_data.get("inventory_slots") is Array else []
	var req_inv: Array = merged.get("inventory_slots", []) if merged.get("inventory_slots") is Array else []
	var old_unbound: int = int(ws_cls.count_inv_linh_thach(old_inv, false))
	var req_unbound: int = int(ws_cls.count_inv_linh_thach(req_inv, false))
	var delta: int = req_unbound - old_unbound
	if delta <= 0:
		return true
	var jade_spent: int = maxi(0, old_ngoc - safe_ngoc)
	var allowed_from_jade: int = jade_spent * Global.TIEN_NGOC_TO_LT_RATE
	var now_sec: int = int(Time.get_unix_time_from_system())
	var win_start: int = int(entry.get("lt_window_start", 0))
	var win_used: int = int(entry.get("lt_window_used", 0))
	if win_start <= 0 or (now_sec - win_start) >= 60:
		win_start = now_sec
		win_used = 0
	var rem_budget: int = maxi(0, MAX_UNBOUND_LT_GAMEPLAY_GAIN_PER_MIN - win_used)
	var extra_need: int = maxi(0, delta - allowed_from_jade)
	if extra_need > rem_budget:
		push_warning("[ANTI-CHEAT] Chặn bơm Linh Thạch Không Khóa (+%d LT, giới hạn %d LT) từ tài khoản %s!" % [
			delta, allowed_from_jade + rem_budget, str(entry.get("account_id", ""))
		])
		merged["inventory_slots"] = old_inv.duplicate(true)
		return false
	entry["lt_window_start"] = win_start
	entry["lt_window_used"] = win_used + extra_need
	return true

func _merge_online_systems_server(old_os: Dictionary, new_os: Dictionary) -> Dictionary:
	var out: Dictionary = new_os.duplicate(true) if not new_os.is_empty() else old_os.duplicate(true)
	if old_os.is_empty():
		return out
	out["duel_wins"] = maxi(int(old_os.get("duel_wins", 0)), int(out.get("duel_wins", 0)))
	out["pills_crafted_count"] = maxi(int(old_os.get("pills_crafted_count", 0)), int(out.get("pills_crafted_count", 0)))
	var old_cd := str(old_os.get("last_checkin_date", ""))
	var new_cd := str(out.get("last_checkin_date", ""))
	if old_cd > new_cd:
		out["last_checkin_date"] = old_cd
		out["checkin_days_claimed"] = int(old_os.get("checkin_days_claimed", 0))
	elif old_cd == new_cd:
		out["checkin_days_claimed"] = maxi(int(old_os.get("checkin_days_claimed", 0)), int(out.get("checkin_days_claimed", 0)))
	var old_od := str(old_os.get("online_date", ""))
	var new_od := str(out.get("online_date", ""))
	if old_od > new_od:
		out["online_date"] = old_od
		out["online_seconds_today"] = int(old_os.get("online_seconds_today", 0))
		out["online_milestones_claimed"] = (old_os.get("online_milestones_claimed", []) as Array).duplicate()
	elif old_od == new_od and not old_od.is_empty():
		out["online_seconds_today"] = maxi(int(old_os.get("online_seconds_today", 0)), int(out.get("online_seconds_today", 0)))
		var merged_ms: Array = []
		for x in old_os.get("online_milestones_claimed", []):
			var xi := int(x)
			if not merged_ms.has(xi): merged_ms.append(xi)
		for x in out.get("online_milestones_claimed", []):
			var xi := int(x)
			if not merged_ms.has(xi): merged_ms.append(xi)
		out["online_milestones_claimed"] = merged_ms
	var merged_goals: Array = []
	for g in old_os.get("newbie_goals_claimed", []):
		var gs := str(g)
		if not gs.is_empty() and not merged_goals.has(gs): merged_goals.append(gs)
	for g in out.get("newbie_goals_claimed", []):
		var gs := str(g)
		if not gs.is_empty() and not merged_goals.has(gs): merged_goals.append(gs)
	out["newbie_goals_claimed"] = merged_goals
	var merged_titles: Array = []
	for t in old_os.get("unlocked_titles", []):
		var ts := str(t)
		if not ts.is_empty() and not merged_titles.has(ts): merged_titles.append(ts)
	for t in out.get("unlocked_titles", []):
		var ts := str(t)
		if not ts.is_empty() and not merged_titles.has(ts): merged_titles.append(ts)
	out["unlocked_titles"] = merged_titles
	return out

# ================= XÁC THỰC NGOẠI TRANG & THƯỞNG QUẢNG CÁO (SERVER AUTHORITATIVE) =================
func request_unlock_outfit(outfit_id: String) -> bool:
	if not is_online_connected() or is_server or outfit_id.is_empty():
		return false
	rpc_id(1, "rpc_request_unlock_outfit", outfit_id)
	return true

@rpc("any_peer", "call_remote", "reliable")
func rpc_request_unlock_outfit(outfit_id: String) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var entry: Dictionary = connected_players[sender_id]
	var cur_data: Dictionary = entry.get("data", {})
	var cur_ngoc: int = int(cur_data.get("tien_ngoc", 0))
	var unlocked: Array = []
	if cur_data.get("unlocked_outfits") is Array:
		for x in cur_data["unlocked_outfits"]:
			var sx := str(x)
			if not sx.is_empty() and not (sx in unlocked):
				unlocked.append(sx)

	if not SERVER_OUTFIT_COSTS.has(outfit_id):
		rpc_id(sender_id, "rpc_outfit_action_result", false, _lt("NET_OUTFIT_INVALID"), cur_ngoc, unlocked)
		return
	if outfit_id in unlocked:
		rpc_id(sender_id, "rpc_outfit_action_result", true, _lt("NET_OUTFIT_OWNED"), cur_ngoc, unlocked)
		return
	var cost: int = int(SERVER_OUTFIT_COSTS[outfit_id])
	if cur_ngoc < cost:
		rpc_id(sender_id, "rpc_outfit_action_result", false, _lt("NET_OUTFIT_NO_JADE", [cost, cur_ngoc]), cur_ngoc, unlocked)
		return

	cur_ngoc -= cost
	unlocked.append(outfit_id)
	cur_data["tien_ngoc"] = cur_ngoc
	cur_data["unlocked_outfits"] = unlocked
	entry["data"] = cur_data
	_save_player_to_disk(sender_id)
	rpc_id(sender_id, "rpc_outfit_action_result", true, _lt("NET_OUTFIT_UNLOCKED"), cur_ngoc, unlocked)

@rpc("authority", "call_remote", "reliable")
func rpc_outfit_action_result(success: bool, msg: String, server_ngoc: int, server_unlocked: Array) -> void:
	Global.tien_ngoc = maxi(0, server_ngoc)
	Global.unlocked_outfits.clear()
	for oid in server_unlocked:
		var s_oid := str(oid)
		if not s_oid.is_empty() and not (s_oid in Global.unlocked_outfits):
			Global.unlocked_outfits.append(s_oid)
	Global.save_online_cache()
	Global._notify_character_ui_refresh()
	var loc_msg: String = _localize_server_msg(msg)
	Global.show_announcement(loc_msg, Color.GREEN if success else Color.RED)
	outfit_action_result.emit(success, loc_msg, Global.tien_ngoc, Global.unlocked_outfits.duplicate())

func request_claim_ad_reward(ad_token: String = "") -> bool:
	if not is_online_connected() or is_server:
		return false
	rpc_id(1, "rpc_request_claim_ad_reward", ad_token)
	return true

@rpc("any_peer", "call_remote", "reliable")
func rpc_request_claim_ad_reward(_ad_token: String = "") -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var entry: Dictionary = connected_players[sender_id]
	var cur_data: Dictionary = entry.get("data", {})
	var cur_ngoc: int = int(cur_data.get("tien_ngoc", 0))
	var ad_st: Dictionary = cur_data.get("_ad_state", {}) if cur_data.get("_ad_state") is Dictionary else {}
	var now: int = int(Time.get_unix_time_from_system())
	var win_start: int = int(ad_st.get("window_start", 0))
	var claims_used: int = int(ad_st.get("claims_used", 0))
	var last_claim: int = int(ad_st.get("last_claim", 0))

	if win_start > 0 and (now - win_start) >= SERVER_AD_WINDOW_SECONDS:
		claims_used = 0
		win_start = 0

	var cd_rem: int = maxi(0, SERVER_AD_COOLDOWN_SECONDS - (now - last_claim)) if last_claim > 0 else 0
	if cd_rem > 0:
		rpc_id(sender_id, "rpc_ad_reward_result", false, _lt("NET_AD_WAIT_SEC", [cd_rem]), cur_ngoc, claims_used)
		return
	if claims_used >= SERVER_AD_MAX_CLAIMS:
		var rem_sec: int = maxi(0, SERVER_AD_WINDOW_SECONDS - (now - win_start))
		var rem_hrs: int = int(float(rem_sec) / 3600.0)
		var rem_mins: int = int(float(rem_sec % 3600) / 60.0)
		rpc_id(sender_id, "rpc_ad_reward_result", false, _lt("NET_AD_LIMIT_REACHED", [claims_used, SERVER_AD_MAX_CLAIMS, rem_hrs, rem_mins]), cur_ngoc, claims_used)
		return

	if win_start <= 0:
		win_start = now
	claims_used += 1
	last_claim = now
	cur_ngoc += SERVER_AD_REWARD_JADE
	cur_data["tien_ngoc"] = cur_ngoc
	cur_data["_ad_state"] = {
		"window_start": win_start,
		"claims_used": claims_used,
		"last_claim": last_claim
	}
	entry["data"] = cur_data
	_save_player_to_disk(sender_id)
	var ok_msg: String = _lt("NET_AD_SUCCESS", [SERVER_AD_REWARD_JADE, claims_used, SERVER_AD_MAX_CLAIMS])
	rpc_id(sender_id, "rpc_ad_reward_result", true, ok_msg, cur_ngoc, claims_used)

@rpc("authority", "call_remote", "reliable")
func rpc_ad_reward_result(success: bool, msg: String, server_ngoc: int, server_claims_used: int) -> void:
	Global.tien_ngoc = maxi(0, server_ngoc)
	Global.save_online_cache()
	var loc_msg: String = _localize_server_msg(msg)
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("apply_server_ad_reward"):
		osm.call("apply_server_ad_reward", success, loc_msg, Global.tien_ngoc, server_claims_used)
	else:
		Global.show_announcement(loc_msg, Color.GREEN if success else Color.RED)
	Global._notify_character_ui_refresh()
	ad_reward_result.emit(success, loc_msg, Global.tien_ngoc, server_claims_used)

# ================= TỔ ĐỘI (PARTY SYSTEM) =================
func request_create_party() -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_create_party")

func request_join_party(party_id: String) -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_join_party", party_id)

func request_leave_party() -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_leave_party")

func request_invite_party(target_peer_id: int) -> void:
	if target_peer_id <= 0 or target_peer_id == multiplayer.get_unique_id():
		return
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_invite_party", target_peer_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_invite_party(target_peer_id: int) -> void:
	if not is_server or not connected_players.has(target_peer_id):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == target_peer_id or not connected_players.has(sender_id):
		return
	var p_id: String = _get_peer_party_id(sender_id)
	if p_id.is_empty():
		p_id = "party_%d" % sender_id
		active_parties[p_id] = {"leader": sender_id, "members": [sender_id]}
		_sync_party_to_members(p_id)
	var p_members: Array = active_parties[p_id]["members"]
	if p_members.size() >= 4 or (target_peer_id in p_members):
		return
	var from_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu %d" % sender_id))
	rpc_id(target_peer_id, "rpc_receive_party_invite", p_id, sender_id, from_name)

@rpc("authority", "call_remote", "reliable")
func rpc_receive_party_invite(p_id: String, from_peer_id: int, from_name: String) -> void:
	party_invite_received.emit(p_id, from_peer_id, from_name)

func find_online_peer_by_name(target_name: String) -> int:
	var tree := get_tree()
	if not tree:
		return -1
	for n in tree.get_nodes_in_group("remote_player"):
		if is_instance_valid(n) and str(n.get("player_name")) == target_name:
			return int(n.get("peer_id"))
	return -1

func request_send_friend(target_peer_id: int, target_name: String = "") -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_send_friend_request", target_peer_id, target_name)

func request_respond_friend(from_peer_id: int, accepted: bool) -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_respond_friend_request", from_peer_id, accepted)

@rpc("any_peer", "call_remote", "reliable")
func rpc_send_friend_request(target_peer_id: int, target_name: String = "") -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var resolved_pid: int = target_peer_id
	if (resolved_pid <= 0 or not connected_players.has(resolved_pid)) and not target_name.is_empty():
		for pid in connected_players.keys():
			if int(pid) != sender_id and str(connected_players[pid].get("name", "")) == target_name:
				resolved_pid = int(pid)
				break
	if resolved_pid <= 0 or resolved_pid == sender_id or not connected_players.has(resolved_pid):
		return
	var from_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu %d" % sender_id))
	rpc_id(resolved_pid, "rpc_receive_friend_request", sender_id, from_name)

@rpc("authority", "call_remote", "reliable")
func rpc_receive_friend_request(from_peer_id: int, from_name: String) -> void:
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("receive_network_friend_request"):
		sm.call("receive_network_friend_request", from_peer_id, from_name)
	friend_request_received.emit(from_peer_id, from_name)

@rpc("any_peer", "call_remote", "reliable")
func rpc_respond_friend_request(from_peer_id: int, accepted: bool) -> void:
	if not is_server or not accepted:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id) or not connected_players.has(from_peer_id):
		return
	var my_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu %d" % sender_id))
	var other_name: String = str(connected_players[from_peer_id].get("name", "Đạo Hữu %d" % from_peer_id))
	rpc_id(from_peer_id, "rpc_friend_accepted", sender_id, my_name)
	rpc_id(sender_id, "rpc_friend_accepted", from_peer_id, other_name)

@rpc("authority", "call_remote", "reliable")
func rpc_friend_accepted(peer_id: int, peer_name: String) -> void:
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("on_network_friend_accepted"):
		sm.call("on_network_friend_accepted", peer_id, peer_name)
	friend_accepted_received.emit(peer_id, peer_name)

# ================= TỶ THÍ 1-1 MỌI KHU VỰC (PHẢI ĐỒNG Ý + DỪNG TẠI 10% HP) =================
# RPC Tỷ Thí được đặt trên node con /root/NetworkManager/DuelRpcRelay để giữ nguyên 100% RPC checksum của /root/NetworkManager
func _are_peers_dueling(p1: int, p2: int) -> bool:
	return int(active_duels.get(p1, -1)) == p2 and int(active_duels.get(p2, -1)) == p1

func _clear_duel_for_peer_server(peer_id: int, reason: String = "") -> void:
	if reason.is_empty():
		reason = _lt("NET_DUEL_ENDED")
	pending_duel_invites.erase(peer_id)
	for k in pending_duel_invites.keys():
		if int(pending_duel_invites[k].get("from", -1)) == peer_id:
			pending_duel_invites.erase(k)
	if active_duels.has(peer_id):
		var opp_id: int = int(active_duels.get(peer_id, -1))
		active_duels.erase(peer_id)
		active_duels.erase(opp_id)
		var loser_name: String = str(connected_players.get(peer_id, {}).get("name", "Đạo Hữu %d" % peer_id))
		var winner_name: String = str(connected_players.get(opp_id, {}).get("name", "Đạo Hữu %d" % opp_id))
		if connected_players.has(opp_id) and is_instance_valid(_duel_relay) and _duel_relay.has_method("notify_duel_ended_on_disconnect"):
			_duel_relay.call("notify_duel_ended_on_disconnect", opp_id, winner_name, loser_name, reason)

func request_duel_invite(target_peer_id: int, target_name: String = "") -> void:
	if is_instance_valid(_duel_relay) and _duel_relay.has_method("request_duel_invite"):
		_duel_relay.call("request_duel_invite", target_peer_id, target_name)

func request_respond_duel(from_peer_id: int, accepted: bool) -> void:
	if is_instance_valid(_duel_relay) and _duel_relay.has_method("request_respond_duel"):
		_duel_relay.call("request_respond_duel", from_peer_id, accepted)

func send_duel_finish(opponent_peer_id: int, loser_is_self: bool = true) -> void:
	if is_instance_valid(_duel_relay) and _duel_relay.has_method("send_duel_finish"):
		_duel_relay.call("send_duel_finish", opponent_peer_id, loser_is_self)

func _emit_duel_invite_received(from_peer_id: int, from_name: String) -> void:
	duel_invite_received.emit(from_peer_id, from_name)

func _emit_duel_invite_result(accepted: bool, peer_name: String, message: String) -> void:
	duel_invite_result.emit(accepted, peer_name, message)

func _emit_duel_started(opp_peer_id: int, opp_name: String) -> void:
	duel_started.emit(opp_peer_id, opp_name)

func _emit_duel_ended(winner_name: String, loser_name: String, reason: String) -> void:
	duel_ended.emit(winner_name, loser_name, reason)

@rpc("any_peer", "call_remote", "reliable")
func rpc_create_party() -> void:
	if not is_server:
		return
	var leader_id: int = multiplayer.get_remote_sender_id()
	_leave_party_server(leader_id)
	var party_id: String = "party_%d" % leader_id
	active_parties[party_id] = {
		"leader": leader_id,
		"members": [leader_id]
	}
	_sync_party_to_members(party_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_join_party(party_id: String) -> void:
	if not is_server or not active_parties.has(party_id):
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	var members: Array = active_parties[party_id]["members"]
	if members.size() >= 4 or peer_id in members:
		return
	_leave_party_server(peer_id)
	members.append(peer_id)
	_sync_party_to_members(party_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_leave_party() -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_leave_party_server(sender_id)
	if connected_players.has(sender_id):
		rpc_id(sender_id, "rpc_party_updated", "", 0, [])

func _are_peers_in_same_party(peer_a: int, peer_b: int) -> bool:
	for pid in active_parties.keys():
		var members: Array = active_parties[pid]["members"]
		if (peer_a in members) and (peer_b in members):
			return true
	return false

func _get_peer_party_id(peer_id: int) -> String:
	for pid in active_parties.keys():
		if peer_id in active_parties[pid]["members"]:
			return str(pid)
	return ""

func _leave_party_server(peer_id: int) -> void:
	for pid in active_parties.keys():
		var members: Array = active_parties[pid]["members"]
		if peer_id in members:
			members.erase(peer_id)
			if members.is_empty():
				active_parties.erase(pid)
			else:
				if active_parties[pid]["leader"] == peer_id:
					active_parties[pid]["leader"] = members[0]
				_sync_party_to_members(pid)
			break

func _sync_party_to_members(party_id: String) -> void:
	if not active_parties.has(party_id):
		return
	var p_data: Dictionary = active_parties[party_id]
	var leader_id: int = int(p_data.get("leader", 0))
	var member_list: Array = []
	for m_id in p_data["members"]:
		var info: Dictionary = connected_players.get(int(m_id), {})
		var st: Dictionary = info.get("data", {}).get("stats", {})
		var live_max_hp: int = maxi(100, int(info.get("max_hp", st.get("hp", 200))))
		var live_hp: int = clampi(int(info.get("hp", live_max_hp)), 0, live_max_hp)
		member_list.append({
			"id": int(m_id),
			"name": str(info.get("name", st.get("name", "Đạo Hữu %d" % int(m_id)))),
			"class": str(info.get("class", st.get("selected_class", "Kiếm Tu"))),
			"realm": str(info.get("realm", "Luyện Khí")),
			"realm_index": int(st.get("realm_index", 0)),
			"sub_layer": int(st.get("sub_layer", 1)),
			"hp": live_hp,
			"max_hp": live_max_hp,
			"is_bot": false
		})
	for m_id in p_data["members"]:
		rpc_id(int(m_id), "rpc_party_updated", party_id, leader_id, member_list)

@rpc("authority", "call_remote", "reliable")
func rpc_party_updated(party_id: String, leader_id: int, member_list: Array) -> void:
	var pm := get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("apply_network_party_update"):
		pm.call("apply_network_party_update", party_id, leader_id, member_list)

func send_party_exp_share(exp_amount: int) -> void:
	if exp_amount <= 0:
		return
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_share_party_exp", exp_amount)

@rpc("any_peer", "call_remote", "reliable")
func rpc_share_party_exp(exp_amount: int) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var party_id: String = _get_peer_party_id(sender_id)
	if party_id.is_empty() or not active_parties.has(party_id):
		return
	var safe_exp: int = clampi(exp_amount, 1, 2000000)
	var sender_info: Dictionary = connected_players.get(sender_id, {})
	var sender_name: String = str(sender_info.get("name", _lt("NET_PARTY_MATE")))
	var sender_ch: String = str(sender_info.get("channel", ""))
	for m_id in active_parties[party_id]["members"]:
		var target_pid: int = int(m_id)
		if target_pid == sender_id or not connected_players.has(target_pid):
			continue
		if str(connected_players[target_pid].get("channel", "")) == sender_ch:
			rpc_id(target_pid, "rpc_receive_party_exp", sender_name, safe_exp)

@rpc("authority", "call_remote", "reliable")
func rpc_receive_party_exp(sender_name: String, exp_amount: int) -> void:
	var pm := get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("apply_network_party_exp"):
		pm.call("apply_network_party_exp", exp_amount, sender_name)

# ================= LƯU TRỮ TRÊN SERVER (JSON) =================
func _load_player_from_disk(account_id: String, password_hash: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute("user://accounts")
	var clean_acc: String = account_id.validate_filename()
	if clean_acc.is_empty():
		return {}
	var path := "user://accounts/%s.json" % clean_acc
	if not FileAccess.file_exists(path):
		var fresh: Dictionary = Global.export_save_data()
		fresh["_auth_hash"] = password_hash
		var w_file := FileAccess.open(path, FileAccess.WRITE)
		if w_file:
			w_file.store_string(JSON.stringify(fresh, "\t"))
		return fresh
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return {}
	if parsed.has("_auth_hash"):
		if str(parsed["_auth_hash"]) != password_hash:
			return {}
	else:
		parsed["_auth_hash"] = password_hash
	return parsed

func _save_player_to_disk(peer_id: int, sync_cloud: bool = true) -> void:
	if not connected_players.has(peer_id):
		return
	DirAccess.make_dir_recursive_absolute("user://accounts")
	var acc_id: String = str(connected_players[peer_id].get("account_id", "")).validate_filename()
	if acc_id.is_empty():
		return
	var save_dict: Dictionary = connected_players[peer_id].get("data", {}).duplicate(true)
	if not str(connected_players[peer_id].get("auth_hash", "")).is_empty():
		save_dict["_auth_hash"] = str(connected_players[peer_id]["auth_hash"])
	var path := "user://accounts/%s.json" % acc_id
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_dict, "\t"))
	if sync_cloud and _is_firestore_enabled():
		_firestore_save_account(acc_id, save_dict)

# ================= LƯU TRỮ CLOUD VĨNH VIỄN (FIREBASE FIRESTORE REST) =================
func _is_firestore_enabled() -> bool:
	return is_server and not firebase_project_id.is_empty()

func _firestore_doc_url(account_id: String) -> String:
	var doc_id: String = account_id.validate_filename()
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/%s/%s" % [
		firebase_project_id, firebase_collection, doc_id
	]
	if not firebase_api_key.is_empty():
		url += "?key=" + firebase_api_key
	return url

func _firestore_load_account(account_id: String, password_hash: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var err := http.request(_firestore_doc_url(account_id), ["Content-Type: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return _load_player_from_disk(account_id, password_hash)

	var res: Array = await http.request_completed
	http.queue_free()
	var result_code: int = int(res[0])
	var http_code: int = int(res[1])
	var body_bytes: PackedByteArray = res[3]
	var body_txt: String = body_bytes.get_string_from_utf8()

	if result_code != HTTPRequest.RESULT_SUCCESS:
		push_warning("[FIRESTORE] Lỗi mạng khi tải %s (res=%d) — chặn fallback tránh ghi đè ngược Cloud." % [account_id, result_code])
		return {"_firestore_error": true}

	if http_code == 404:
		var fresh: Dictionary = Global.export_save_data()
		fresh["account_id"] = account_id
		fresh["_auth_hash"] = password_hash
		_firestore_save_account(account_id, fresh)
		return fresh

	if http_code != 200:
		push_warning("[FIRESTORE] HTTP %d khi tải %s: %s" % [http_code, account_id, body_txt.substr(0, 180)])
		return {"_firestore_error": true}

	var parsed = JSON.parse_string(body_txt)
	if not (parsed is Dictionary):
		return {}
	var fields: Dictionary = parsed.get("fields", {})
	var save_json_str: String = str((fields.get("save_json", {}) as Dictionary).get("stringValue", ""))
	if save_json_str.is_empty():
		return {}
	var save_dict = JSON.parse_string(save_json_str)
	if not (save_dict is Dictionary):
		return {}
	if save_dict.has("_auth_hash"):
		if str(save_dict["_auth_hash"]) != password_hash:
			return {}
	else:
		save_dict["_auth_hash"] = password_hash
	return save_dict

func _firestore_save_account(account_id: String, save_dict: Dictionary, retry_left: int = 2) -> void:
	if not _is_firestore_enabled():
		return
	var clean_acc: String = account_id.validate_filename()
	if clean_acc.is_empty():
		return
	# Tuần tự hóa PATCH theo từng tài khoản: nếu đang có PATCH bay đi, gom bản mới nhất vào hàng đợi
	# để ngăn tuyệt đối tình trạng PATCH cũ đến sau ghi đè ngược lên bản mới!
	if bool(_firestore_in_flight.get(clean_acc, false)):
		_firestore_pending[clean_acc] = save_dict.duplicate(true)
		return
	_firestore_in_flight[clean_acc] = true

	var st: Dictionary = save_dict.get("stats", {}) if save_dict.get("stats") is Dictionary else {}
	var payload: Dictionary = {
		"fields": {
			"account_id": {"stringValue": clean_acc},
			"player_name": {"stringValue": str(st.get("name", "Đạo Hữu"))},
			"realm_index": {"integerValue": str(int(st.get("realm_index", 0)))},
			"save_revision": {"integerValue": str(int(save_dict.get("save_revision", 0)))},
			"save_json": {"stringValue": JSON.stringify(save_dict)},
			"updated_at": {"integerValue": str(int(Time.get_unix_time_from_system()))}
		}
	}
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var sent_copy: Dictionary = save_dict.duplicate(true)
	http.request_completed.connect(func(res_code: int, code: int, _h: PackedStringArray, b: PackedByteArray):
		http.queue_free()
		_firestore_in_flight.erase(clean_acc)
		var failed: bool = (res_code != HTTPRequest.RESULT_SUCCESS or code >= 400)
		if failed:
			push_warning("[FIRESTORE] Lưu %s thất bại (res=%d HTTP %d): %s" % [clean_acc, res_code, code, b.get_string_from_utf8().substr(0, 160)])
			if retry_left > 0 and not _firestore_pending.has(clean_acc):
				get_tree().create_timer(1.5).timeout.connect(func():
					_firestore_save_account(clean_acc, sent_copy, retry_left - 1)
				, CONNECT_ONE_SHOT)
				return
		if _firestore_pending.has(clean_acc):
			var next_dict: Dictionary = _firestore_pending[clean_acc]
			_firestore_pending.erase(clean_acc)
			_firestore_save_account(clean_acc, next_dict, 2)
		else:
			_flush_firestore_ack_peers(clean_acc)
	, CONNECT_ONE_SHOT)
	var err := http.request(_firestore_doc_url(clean_acc), ["Content-Type: application/json"], HTTPClient.METHOD_PATCH, JSON.stringify(payload))
	if err != OK:
		http.queue_free()
		_firestore_in_flight.erase(clean_acc)
		if _firestore_pending.has(clean_acc):
			var next_dict: Dictionary = _firestore_pending[clean_acc]
			_firestore_pending.erase(clean_acc)
			_firestore_save_account(clean_acc, next_dict, 1)
		else:
			_flush_firestore_ack_peers(clean_acc)

func _flush_firestore_ack_peers(clean_acc: String) -> void:
	if not _firestore_ack_peers.has(clean_acc):
		return
	var waiters: Array = _firestore_ack_peers[clean_acc]
	_firestore_ack_peers.erase(clean_acc)
	for w in waiters:
		if w is Dictionary:
			var pid: int = int(w.get("peer_id", -1))
			var rev: int = int(w.get("rev", 0))
			if pid > 1 and connected_players.has(pid):
				rpc_id(pid, "rpc_sync_player_snapshot_ack", rev)

# ================= QUẢN LÝ KÊNH PHÒNG CHƠI 3 GIỚI & AVATAR TỪ XA =================
func set_map_channel(channel_id: String) -> void:
	if arena_phase_hide_remote_players:
		set_arena_phasing(false)
	current_map_channel = channel_id
	if multiplayer.multiplayer_peer != null and not is_server and multiplayer.get_unique_id() > 1:
		rpc_id(1, "rpc_switch_channel", channel_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_switch_channel(channel_id: String) -> void:
	if not is_server:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		connected_players[sender_id] = {"account_id": "guest_%d" % sender_id, "data": {}}
	var old_ch: String = str(connected_players[sender_id].get("channel", ""))
	connected_players[sender_id]["channel"] = channel_id
	# Xóa avatar khỏi kênh cũ và đồng bộ sang kênh mới (tách riêng 3 giới cho 12 Bí Cảnh!)
	for pid in connected_players.keys():
		if pid == sender_id:
			continue
		var peer_ch: String = str(connected_players[pid].get("channel", ""))
		if peer_ch == old_ch and old_ch != channel_id:
			rpc_id(pid, "rpc_remove_remote_player", sender_id)
			rpc_id(sender_id, "rpc_remove_remote_player", pid)
		elif peer_ch == channel_id:
			var s_info: Dictionary = connected_players[sender_id]
			var p_info: Dictionary = connected_players[pid]
			var s_v3: Vector3 = s_info.get("pos", Vector3.ZERO) if s_info.get("pos") is Vector3 else Vector3.ZERO
			var p_v3: Vector3 = p_info.get("pos", Vector3.ZERO) if p_info.get("pos") is Vector3 else Vector3.ZERO
			rpc_id(pid, "rpc_spawn_remote_player", sender_id, s_info.get("name", "Đạo Hữu"), s_info.get("class", "Kiếm Tu"), s_info.get("realm", "Luyện Khí"), _to_vec2_pos(s_v3))
			rpc_id(pid, "rpc_remote_transform", sender_id, s_v3, float(s_info.get("rot_y", 0.0)), str(s_info.get("anim", "idle")))
			rpc_id(pid, "rpc_remote_vitals", sender_id, int(s_info.get("hp", 300)), int(s_info.get("max_hp", 300)), int(s_info.get("mp", 200)), int(s_info.get("max_mp", 200)))
			rpc_id(sender_id, "rpc_spawn_remote_player", pid, p_info.get("name", "Đạo Hữu"), p_info.get("class", "Kiếm Tu"), p_info.get("realm", "Luyện Khí"), _to_vec2_pos(p_v3))
			rpc_id(sender_id, "rpc_remote_transform", pid, p_v3, float(p_info.get("rot_y", 0.0)), str(p_info.get("anim", "idle")))
			rpc_id(sender_id, "rpc_remote_vitals", pid, int(p_info.get("hp", 300)), int(p_info.get("max_hp", 300)), int(p_info.get("mp", 200)), int(p_info.get("max_mp", 200)))
			if is_instance_valid(_coop_relay) and _coop_relay.has_method("send_cached_appearance_pair"):
				_coop_relay.call("send_cached_appearance_pair", sender_id, int(pid))

func _to_vec2_pos(p: Variant) -> Vector2:
	if p is Vector3:
		return Vector2((p as Vector3).x, (p as Vector3).z)
	if p is Vector2:
		return p as Vector2
	return Vector2.ZERO

@rpc("any_peer", "call_remote", "reliable")
func rpc_request_join_map(p_name: String, p_class: String, p_realm: String, pos: Vector2, channel_id: String = "tien_thanh_tam_gioi") -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if not is_server:
		return
	if not connected_players.has(sender_id):
		connected_players[sender_id] = {
			"account_id": "guest_%d" % sender_id,
			"auth_hash": "",
			"data": {},
			"last_pvp_ms": 0,
			"last_boss_ms": 0,
			"last_auction_ms": 0,
			"last_chat_ms": 0,
			"last_vfx_ms": 0
		}
	var old_ch: String = str(connected_players[sender_id].get("channel", ""))
	connected_players[sender_id]["name"] = p_name
	connected_players[sender_id]["class"] = p_class
	connected_players[sender_id]["realm"] = p_realm
	var cur_y: float = 0.0
	if connected_players[sender_id].get("pos") is Vector3:
		cur_y = (connected_players[sender_id]["pos"] as Vector3).y
	connected_players[sender_id]["pos"] = Vector3(pos.x, cur_y, pos.y)
	connected_players[sender_id]["channel"] = channel_id

	# Chỉ đồng bộ avatar với những người chơi cùng Kênh Giới Vực / Bí Cảnh
	for pid in connected_players.keys():
		if pid == sender_id:
			continue
		var p_ch: String = str(connected_players[pid].get("channel", "tien_thanh_tam_gioi"))
		if not old_ch.is_empty() and old_ch != channel_id and p_ch == old_ch:
			rpc_id(pid, "rpc_remove_remote_player", sender_id)
			rpc_id(sender_id, "rpc_remove_remote_player", pid)
		elif p_ch == channel_id:
			rpc_id(pid, "rpc_spawn_remote_player", sender_id, p_name, p_class, p_realm, pos)
			var s_v3: Vector3 = connected_players[sender_id].get("pos", Vector3.ZERO) if connected_players[sender_id].get("pos") is Vector3 else Vector3(pos.x, 0.0, pos.y)
			rpc_id(pid, "rpc_remote_transform", sender_id, s_v3, float(connected_players[sender_id].get("rot_y", 0.0)), str(connected_players[sender_id].get("anim", "idle")))
			rpc_id(pid, "rpc_remote_vitals", sender_id, int(connected_players[sender_id].get("hp", 300)), int(connected_players[sender_id].get("max_hp", 300)), int(connected_players[sender_id].get("mp", 200)), int(connected_players[sender_id].get("max_mp", 200)))
			var old_info = connected_players[pid]
			var old_v3: Vector3 = old_info.get("pos", Vector3.ZERO) if old_info.get("pos") is Vector3 else Vector3.ZERO
			rpc_id(sender_id, "rpc_spawn_remote_player", pid, old_info.get("name", "Đạo Hữu"), old_info.get("class", "Kiếm Tu"), old_info.get("realm", "Luyện Khí"), _to_vec2_pos(old_v3))
			rpc_id(sender_id, "rpc_remote_transform", pid, old_v3, float(old_info.get("rot_y", 0.0)), str(old_info.get("anim", "idle")))
			rpc_id(sender_id, "rpc_remote_vitals", pid, int(old_info.get("hp", 300)), int(old_info.get("max_hp", 300)), int(old_info.get("mp", 200)), int(old_info.get("max_mp", 200)))
			if is_instance_valid(_coop_relay) and _coop_relay.has_method("send_cached_appearance_pair"):
				_coop_relay.call("send_cached_appearance_pair", sender_id, int(pid))

func send_transform_update(pos: Vector3, rot_y: float, anim_name: String) -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_update_transform", pos, rot_y, anim_name)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_update_transform(pos: Vector3, rot_y: float, anim_name: String) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	connected_players[sender_id]["pos"] = pos
	connected_players[sender_id]["rot_y"] = rot_y
	if not anim_name.is_empty():
		connected_players[sender_id]["anim"] = anim_name
	var s_ch: String = str(connected_players[sender_id].get("channel", ""))
	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("channel", "")) == s_ch:
			rpc_id(int(pid), "rpc_remote_transform", sender_id, pos, rot_y, anim_name)

func _get_remote_player_node(peer_id: int) -> Node:
	var scene_root := get_tree().current_scene if get_tree() else null
	if not scene_root:
		return null
	# Tra cứu trực tiếp O(1) thay vì find_child() đệ quy toàn bản đồ 1000m gây tụt FPS Mobile khi đông người!
	return scene_root.get_node_or_null("remote_player_%d" % peer_id)

func send_monster_damage(monster_name: String, dmg: int, is_crit: bool, new_hp: int, max_hp_val: int, world_pos: Vector3) -> void:
	if is_instance_valid(_coop_relay) and _coop_relay.has_method("send_monster_damage"):
		_coop_relay.call("send_monster_damage", monster_name, dmg, is_crit, new_hp, max_hp_val, world_pos)

func send_party_buff(buff_type: String, value: float, duration: float, skill_name: String, origin: Vector3) -> void:
	if is_instance_valid(_coop_relay) and _coop_relay.has_method("send_party_buff"):
		_coop_relay.call("send_party_buff", buff_type, value, duration, skill_name, origin)

func send_avatar_appearance(gender: String, dye_index: int, weapon_class: String) -> void:
	if is_instance_valid(_coop_relay) and _coop_relay.has_method("send_avatar_appearance"):
		_coop_relay.call("send_avatar_appearance", gender, dye_index, weapon_class)

func send_avatar_showcase(realm_index: int, mount_id: String, is_flying: bool, companion_pet_id: String) -> void:
	if is_instance_valid(_coop_relay) and _coop_relay.has_method("send_avatar_showcase"):
		_coop_relay.call("send_avatar_showcase", realm_index, mount_id, is_flying, companion_pet_id)

@rpc("authority", "call_remote", "unreliable_ordered")
func rpc_remote_transform(peer_id: int, pos: Vector3, rot_y: float, anim_name: String) -> void:
	var remote_node := _get_remote_player_node(peer_id)
	if is_instance_valid(remote_node) and remote_node.has_method("apply_network_transform"):
		remote_node.call("apply_network_transform", pos, rot_y, anim_name)

func send_vitals_update(hp_val: int, max_hp_val: int, mp_val: int, max_mp_val: int) -> void:
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_update_vitals", hp_val, max_hp_val, mp_val, max_mp_val)

@rpc("any_peer", "call_remote", "reliable")
func rpc_update_vitals(hp_val: int, max_hp_val: int, mp_val: int, max_mp_val: int) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var safe_max_hp: int = maxi(1, max_hp_val)
	var safe_hp: int = clampi(hp_val, 0, safe_max_hp)
	var safe_max_mp: int = maxi(1, max_mp_val)
	var safe_mp: int = clampi(mp_val, 0, safe_max_mp)
	connected_players[sender_id]["hp"] = safe_hp
	connected_players[sender_id]["max_hp"] = safe_max_hp
	connected_players[sender_id]["mp"] = safe_mp
	connected_players[sender_id]["max_mp"] = safe_max_mp
	var s_ch: String = str(connected_players[sender_id].get("channel", ""))
	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("channel", "")) == s_ch:
			rpc_id(int(pid), "rpc_remote_vitals", sender_id, safe_hp, safe_max_hp, safe_mp, safe_max_mp)
	# Đồng bộ thanh máu Tổ Đội trực tiếp (giới hạn 1 giây/lần tránh spam mạng)
	var party_id: String = _get_peer_party_id(sender_id)
	if not party_id.is_empty():
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - int(connected_players[sender_id].get("last_party_hp_ms", 0)) >= 900:
			connected_players[sender_id]["last_party_hp_ms"] = now_ms
			_sync_party_to_members(party_id)

@rpc("authority", "call_remote", "reliable")
func rpc_remote_vitals(peer_id: int, hp_val: int, max_hp_val: int, mp_val: int, max_mp_val: int) -> void:
	var remote_node := _get_remote_player_node(peer_id)
	if is_instance_valid(remote_node) and remote_node.has_method("apply_network_vitals"):
		remote_node.call("apply_network_vitals", hp_val, max_hp_val, mp_val, max_mp_val)

func send_skill_vfx(skill_tag: String, origin: Vector3, forward: Vector3, target_pos: Vector3) -> void:
	if skill_tag.strip_edges().is_empty():
		return
	if is_online_connected() and not is_server:
		rpc_id(1, "rpc_broadcast_skill_vfx", skill_tag, origin, forward, target_pos)

@rpc("any_peer", "call_remote", "reliable")
func rpc_broadcast_skill_vfx(skill_tag: String, origin: Vector3, forward: Vector3, target_pos: Vector3) -> void:
	if not is_server or skill_tag.strip_edges().is_empty():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var now_ms: int = Time.get_ticks_msec()
	var last_ms: int = int(connected_players[sender_id].get("last_vfx_ms", 0))
	if now_ms - last_ms < 120:
		return
	connected_players[sender_id]["last_vfx_ms"] = now_ms
	var s_ch: String = str(connected_players[sender_id].get("channel", ""))
	for pid in connected_players.keys():
		if int(pid) != sender_id and str(connected_players[pid].get("channel", "")) == s_ch:
			rpc_id(int(pid), "rpc_remote_skill_vfx", sender_id, skill_tag, origin, forward, target_pos)

var arena_phase_hide_remote_players: bool = false

func set_arena_phasing(active: bool) -> void:
	arena_phase_hide_remote_players = active
	var scene_root := get_tree().current_scene if get_tree() else null
	if not scene_root:
		return
	for child in scene_root.get_children():
		if is_instance_valid(child) and child is Node3D and (child.name.begins_with("remote_player_") or child.name.begins_with("RemoteCompanionPet_")):
			(child as Node3D).visible = not active

@rpc("authority", "call_remote", "reliable")
func rpc_remote_skill_vfx(peer_id: int, skill_tag: String, origin: Vector3, forward: Vector3, target_pos: Vector3) -> void:
	remote_skill_vfx_received.emit(peer_id, skill_tag)
	if arena_phase_hide_remote_players:
		return
	var remote_node := _get_remote_player_node(peer_id)
	if is_instance_valid(remote_node) and remote_node.has_method("play_remote_skill_vfx"):
		remote_node.call("play_remote_skill_vfx", skill_tag, origin, forward, target_pos)

@rpc("authority", "call_remote", "reliable")
func rpc_spawn_remote_player(peer_id: int, p_name: String, p_class: String, p_realm: String, pos: Vector2) -> void:
	if peer_id == multiplayer.get_unique_id():
		return
	if get_tree() == null or get_tree().current_scene == null:
		spawn_remote_player_avatar.call_deferred(peer_id, p_name, p_class, p_realm, pos)
		return
	spawn_remote_player_avatar(peer_id, p_name, p_class, p_realm, pos)

@rpc("authority", "call_remote", "reliable")
func rpc_remove_remote_player(peer_id: int) -> void:
	remove_remote_player(peer_id)

func spawn_remote_player_avatar(peer_id: int, p_name: String, p_class: String, p_realm: String, pos: Variant) -> Node3D:
	var scene_root := get_tree().current_scene
	if not scene_root:
		return null
	var node_name := "remote_player_%d" % peer_id
	var existing := scene_root.get_node_or_null(node_name)
	if is_instance_valid(existing) and existing is Node3D:
		return existing as Node3D

	var avatar_root := RemotePlayer3D.new()
	avatar_root.name = node_name
	avatar_root.visible = not arena_phase_hide_remote_players
	scene_root.add_child(avatar_root)

	if pos is Vector3:
		avatar_root.global_position = pos
	elif pos is Vector2:
		var fallback_y: float = 0.0
		var local_ps := get_tree().get_nodes_in_group("player")
		if not local_ps.is_empty() and local_ps[0] is Node3D:
			fallback_y = (local_ps[0] as Node3D).global_position.y
		avatar_root.global_position = Vector3(pos.x, fallback_y, pos.y)

	var default_gender: String = "Nữ" if p_class == "Pháp Tu" else "Nam"
	avatar_root.apply_avatar_appearance(default_gender, OutfitDye3D.get_class_default_dye(p_class), p_class)

	var lbl := Label3D.new()
	lbl.name = "RemoteOverheadLabel3D"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 2.54, 0)
	lbl.font_size = 28
	lbl.outline_size = 11
	lbl.shaded = false
	lbl.modulate = Color(0.65, 0.96, 1.0)
	lbl.outline_modulate = Color(0.01, 0.01, 0.02, 1.0)
	avatar_root.add_child(lbl)
	SkillVFX3D.attach_overhead_bars_3d(avatar_root, 2.08, 1.56, 0.28)
	SkillVFX3D.attach_blob_shadow(avatar_root, 0.72)
	avatar_root.setup_remote_info(peer_id, p_name, p_class, p_realm, 300, 300, 200, 200)
	var pm_sp := get_node_or_null("/root/PartyManager")
	if pm_sp and pm_sp.has_method("is_party_member") and bool(pm_sp.call("is_party_member", avatar_root)):
		avatar_root.party_id = str(pm_sp.get("party_id"))
		avatar_root._update_overhead()
	if is_instance_valid(_coop_relay) and _coop_relay.has_method("apply_cached_to_remote"):
		_coop_relay.call("apply_cached_to_remote", peer_id, avatar_root)
	return avatar_root

func send_pvp_damage(target_peer_id: int, damage: int) -> void:
	if target_peer_id <= 0 or damage <= 0:
		return
	if is_online_connected() and not is_server and multiplayer.get_unique_id() != 1:
		rpc_id(1, "rpc_pvp_damage", target_peer_id, damage)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_damage(target_peer_id: int, damage: int) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == target_peer_id or not connected_players.has(target_peer_id) or not connected_players.has(sender_id):
		return
	var s_ch: String = str(connected_players.get(sender_id, {}).get("channel", ""))
	var t_ch: String = str(connected_players.get(target_peer_id, {}).get("channel", ""))
	var is_duel_match: bool = _are_peers_dueling(sender_id, target_peer_id)
	if is_duel_match:
		# Trong trận Tỷ Thí đã được hai bên đồng ý: cho phép giao đấu tại MỌI bản đồ / khu vực (kể cả Tiên Thành & cùng Tổ Đội)
		if s_ch != t_ch:
			return
	else:
		# Ngoài Tỷ Thí: cấm PvP tại Tiên Thành, khác kênh Bí Cảnh hoặc cùng Tổ Đội
		if s_ch == "tien_thanh_tam_gioi" or s_ch != t_ch or _are_peers_in_same_party(sender_id, target_peer_id):
			return
	var now_ms: int = Time.get_ticks_msec()
	var last_ms: int = int(connected_players[sender_id].get("last_pvp_ms", 0))
	if now_ms - last_ms < 150:
		return
	connected_players[sender_id]["last_pvp_ms"] = now_ms
	rpc_id(target_peer_id, "rpc_apply_pvp_damage", sender_id, clampi(damage, 1, 50000))

@rpc("authority", "call_remote", "reliable")
func rpc_apply_pvp_damage(attacker_peer_id: int, damage: int) -> void:
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var is_duel_attacker: bool = (osm != null and osm.has_method("is_dueling_peer") and bool(osm.call("is_dueling_peer", attacker_peer_id)))
	if Global.is_in_safe_zone and not is_duel_attacker:
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]) and players[0].has_method("take_damage"):
		var attacker_node: Node = _get_remote_player_node(attacker_peer_id)
		players[0].call("take_damage", damage, attacker_node, is_duel_attacker)

func send_pvp_status(target_peer_id: int, status_type: String, duration: float, value: float = 0.0, label_text: String = "") -> void:
	if target_peer_id <= 0 or status_type.is_empty():
		return
	if is_online_connected() and not is_server and multiplayer.get_unique_id() != 1:
		rpc_id(1, "rpc_pvp_status", target_peer_id, status_type, duration, value, label_text)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_status(target_peer_id: int, status_type: String, duration: float, value: float, label_text: String) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == target_peer_id or not connected_players.has(target_peer_id) or not connected_players.has(sender_id):
		return
	if not (status_type in ["stun", "slow", "burn", "knockback"]):
		return
	var s_ch: String = str(connected_players.get(sender_id, {}).get("channel", ""))
	var t_ch: String = str(connected_players.get(target_peer_id, {}).get("channel", ""))
	var is_duel_match: bool = _are_peers_dueling(sender_id, target_peer_id)
	if is_duel_match:
		if s_ch != t_ch:
			return
	else:
		if s_ch == "tien_thanh_tam_gioi" or s_ch != t_ch or _are_peers_in_same_party(sender_id, target_peer_id):
			return
	var now_ms: int = Time.get_ticks_msec()
	var last_ms: int = int(connected_players[sender_id].get("last_pvp_status_ms", 0))
	if now_ms - last_ms < 250:
		return
	connected_players[sender_id]["last_pvp_status_ms"] = now_ms
	var safe_dur: float = clampf(duration, 0.25, 5.0)
	var safe_val: float = clampf(value, -10.0, 10000.0)
	var safe_lbl: String = label_text.left(32)
	rpc_id(target_peer_id, "rpc_apply_pvp_status", sender_id, status_type, safe_dur, safe_val, safe_lbl)

@rpc("authority", "call_remote", "reliable")
func rpc_apply_pvp_status(attacker_peer_id: int, status_type: String, duration: float, value: float, label_text: String) -> void:
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var is_duel_attacker: bool = (osm != null and osm.has_method("is_dueling_peer") and bool(osm.call("is_dueling_peer", attacker_peer_id)))
	if Global.is_in_safe_zone and not is_duel_attacker:
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty() or not is_instance_valid(players[0]):
		return
	var p := players[0]
	var attacker_node: Node = _get_remote_player_node(attacker_peer_id)
	match status_type:
		"stun":
			if p.has_method("apply_stun"):
				p.call("apply_stun", duration, _ltx(label_text) if not label_text.is_empty() else _lt("CC_STUN"), attacker_node, is_duel_attacker)
		"slow":
			if p.has_method("apply_slow"):
				p.call("apply_slow", duration, value if value > 0.0 else 0.50, attacker_node, is_duel_attacker)
		"burn":
			if p.has_method("apply_burn"):
				p.call("apply_burn", duration, maxi(1, int(round(value))), attacker_node, is_duel_attacker)
		"knockback":
			if p.has_method("apply_knockback"):
				var dir_v := Vector3(sin(value), 0.0, cos(value))
				p.call("apply_knockback", dir_v, duration, attacker_node, is_duel_attacker)

func remove_remote_player(peer_id: int) -> void:
	if is_instance_valid(_coop_relay) and _coop_relay.has_method("clear_peer_cache"):
		_coop_relay.call("clear_peer_cache", peer_id)
	var existing := _get_remote_player_node(peer_id)
	if is_instance_valid(existing):
		existing.queue_free()

# ==============================================================================
# ĐỒNG BỘ ONLINE SERVER THỰC TẾ: THƯ, ĐẤU GIÁ, KẾT BẠN & BOSS THẾ GIỚI
# ==============================================================================
func is_online_connected() -> bool:
	return multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _find_peer_by_player_name(target_name: String) -> int:
	var low_target: String = target_name.strip_edges().to_lower()
	if low_target.is_empty():
		return -1
	for pid in connected_players.keys():
		var direct_name: String = str(connected_players[pid].get("name", "")).strip_edges().to_lower()
		if direct_name == low_target:
			return int(pid)
		var pdata: Dictionary = connected_players[pid].get("data", {})
		var st_name: String = str(pdata.get("stats", {}).get("name", pdata.get("player_name", ""))).strip_edges().to_lower()
		if st_name == low_target:
			return int(pid)
	return -1

func _count_server_linh_thach(pdata: Dictionary) -> int:
	var total: int = 0
	var slots = pdata.get("inventory_slots", [])
	if slots is Array:
		for item in slots:
			if item is Dictionary and str(item.get("type", "")) == "Linh Thạch":
				var qual: String = str(item.get("quality", "Hạ phẩm"))
				var unit_val: int = int(Global.LINH_THACH_VALUES.get(qual, 1))
				var qty: int = int(item.get("count", item.get("quantity", 1)))
				total += unit_val * qty
	return total

# 1. ĐỒNG BỘ THƯ & GỬI LINH THẠCH ONLINE (SERVER AUTHORITATIVE)
func send_online_mail(recipient: String, subject: String, body: String, _attach_lt: int = 0) -> bool:
	if not is_online_connected() or is_server:
		return false
	rpc_id(1, "rpc_route_mail", Global.player_name, recipient, subject, body, 0)
	return true

@rpc("any_peer", "call_remote", "reliable")
func rpc_route_mail(_sender_name: String, recipient: String, subject: String, body: String, attach_lt: int) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	if attach_lt > 0:
		rpc_id(sender_id, "rpc_mail_rejected", _lt("NET_MAIL_NO_LT"))
		return
	var real_sender: String = str(connected_players[sender_id].get("name", "Đạo Hữu"))
	var target_pid: int = _find_peer_by_player_name(recipient)
	if target_pid > 0:
		rpc_id(target_pid, "rpc_receive_mail", real_sender, subject, body, 0)

@rpc("authority", "call_remote", "reliable")
func rpc_mail_rejected(reason: String) -> void:
	var loc_r: String = _localize_server_msg(reason)
	push_warning("[SERVER] Mail rejected: " + loc_r)
	mail_rejected.emit(loc_r)

@rpc("authority", "call_remote", "reliable")
func rpc_receive_mail(sender_name: String, subject: String, body: String, attach_lt: int) -> void:
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("add_mail"):
		sm.call("add_mail", sender_name, subject, body, attach_lt, [])

# 2. ĐỒNG BỘ SÀN ĐẤU GIÁ LIÊN SERVER (ĐĂNG BÁN / ĐẤU GIÁ / MUA NGAY / NHẬN THƯỞNG)
func send_pvp_top100_occupation(rank_num: int, snapshot: Dictionary) -> bool:
	if is_instance_valid(_world_state_relay) and _world_state_relay.has_method("send_pvp_top100_occupation"):
		return bool(_world_state_relay.call("send_pvp_top100_occupation", rank_num, snapshot))
	return false

func send_authoritative_auction_action(action: String, payload: Dictionary) -> bool:
	if is_instance_valid(_world_state_relay) and _world_state_relay.has_method("send_authoritative_auction_action"):
		return bool(_world_state_relay.call("send_authoritative_auction_action", action, payload))
	return false

func send_auction_event(action: String, payload: Dictionary) -> bool:
	if not is_online_connected() or is_server:
		return false
	rpc_id(1, "rpc_server_auction_event", action, payload)
	return true

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_auction_event(action: String, payload: Dictionary) -> void:
	if not is_server:
		return
	if not (action in ["create", "list", "bid", "buyout", "cancel", "claim"]):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var now_ms: int = Time.get_ticks_msec()
	var last_ms: int = int(connected_players[sender_id].get("last_auction_ms", 0))
	if action != "claim" and now_ms - last_ms < 300:
		return
	connected_players[sender_id]["last_auction_ms"] = now_ms

	var real_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu"))
	var clean_payload: Dictionary = payload.duplicate(true)
	if action in ["create", "list"] and clean_payload.get("listing") is Dictionary:
		clean_payload["listing"]["seller"] = real_name
	elif action == "bid":
		clean_payload["bidder"] = real_name
	elif action == "buyout":
		clean_payload["buyer"] = real_name
	clean_payload["actor_name"] = real_name

	if is_instance_valid(_world_state_relay) and _world_state_relay.has_method("handle_server_auction_event"):
		var should_broadcast: bool = bool(_world_state_relay.call("handle_server_auction_event", real_name, action, clean_payload))
		if not should_broadcast:
			return

	for pid in connected_players.keys():
		if int(pid) != sender_id:
			rpc_id(int(pid), "rpc_client_auction_event", action, clean_payload)

@rpc("authority", "call_remote", "reliable")
func rpc_client_auction_event(action: String, payload: Dictionary) -> void:
	var am := get_node_or_null("/root/AuctionManager")
	if am and am.has_method("apply_remote_auction_event"):
		am.call("apply_remote_auction_event", action, payload)

# 3. ĐỒNG BỘ SÁT THƯƠNG BOSS THẾ GIỚI LIÊN SERVER
func send_world_boss_damage(player_name: String, damage: int) -> bool:
	if not is_online_connected() or is_server or damage <= 0:
		return false
	rpc_id(1, "rpc_server_world_boss_damage", player_name, damage)
	return true

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_world_boss_damage(_player_name: String, damage: int) -> void:
	if not is_server:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not connected_players.has(sender_id):
		return
	var now_ms: int = Time.get_ticks_msec()
	var last_ms: int = int(connected_players[sender_id].get("last_boss_ms", 0))
	if now_ms - last_ms < 150:
		return
	connected_players[sender_id]["last_boss_ms"] = now_ms
	var real_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu"))
	var safe_dmg: int = clampi(damage, 1, 500000)
	for pid in connected_players.keys():
		if int(pid) != sender_id:
			rpc_id(int(pid), "rpc_client_world_boss_damage", real_name, safe_dmg)

@rpc("authority", "call_remote", "reliable")
func rpc_client_world_boss_damage(player_name: String, damage: int) -> void:
	var wbm := get_node_or_null("/root/WorldBossManager")
	if wbm and wbm.has_method("apply_remote_boss_damage"):
		wbm.call("apply_remote_boss_damage", player_name, damage)
