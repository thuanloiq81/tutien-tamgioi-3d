class_name GameSFX
extends RefCounted

const BGM_THANH_CHINH: String = "bgm_thanh_chinh"
const BGM_DAO_BOSS: String = "bgm_dao_boss"
const BGM_DAO_QUAI: String = "bgm_dao_quai"
const BGM_DANH_BOSS: String = "bgm_danh_boss"
const BGM_DO_KIEP: String = "bgm_do_kiep"
const BGM_TU_LUYEN: String = "bgm_tu_luyen"

const BGM_DEFAULT_DB: Dictionary = {
	"bgm_thanh_chinh": -12.0,
	"bgm_dao_boss": -12.0,
	"bgm_dao_quai": -12.5,
	"bgm_danh_boss": -11.0,
	"bgm_do_kiep": -10.5,
	"bgm_tu_luyen": -11.0
}

static var _cache: Dictionary = {}
static var _players: Array[AudioStreamPlayer] = []
static var _bgm_player: AudioStreamPlayer = null
static var _bgm_fade_player: AudioStreamPlayer = null
static var _current_bgm_name: String = ""
static var _zone_bgm: String = BGM_THANH_CHINH
static var _is_tribulation_bgm: bool = false
static var _is_meditating_bgm: bool = false
static var _active_boss_combats: Dictionary = {}
static var _next_idx: int = 0
static var _last_3d_play_ms: Dictionary = {}
static var _last_2d_play_ms: Dictionary = {}
static var _active_3d_count: int = 0
static var bgm_volume_pct: float = 0.70
static var sfx_volume_pct: float = 0.85
static var _bgm_base_db: float = -12.0

static func _is_mobile_audio() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

## Giải phóng toàn bộ cache âm thanh tĩnh (gọi khi thoát game / kết thúc script kiểm thử headless)
## -> tránh cảnh báo "resources still in use at exit" do Dictionary static giữ AudioStream.
static func release_all() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_players.clear()
	for bp in [_bgm_player, _bgm_fade_player]:
		if is_instance_valid(bp):
			bp.stop()
			bp.stream = null
	_cache.clear()
	_active_boss_combats.clear()
	_last_3d_play_ms.clear()
	_last_2d_play_ms.clear()
	_active_3d_count = 0
	_current_bgm_name = ""

static func get_max_2d_channels() -> int:
	return 6 if _is_mobile_audio() else 8

static func get_max_3d_channels() -> int:
	return 6 if _is_mobile_audio() else 14

static func _pct_to_db_offset(pct: float) -> float:
	if pct <= 0.01:
		return -80.0
	return linear_to_db(clampf(pct, 0.01, 1.0))

static func set_bgm_volume(pct: float) -> void:
	bgm_volume_pct = clampf(pct, 0.0, 1.0)
	if is_instance_valid(_bgm_player):
		_bgm_player.volume_db = _bgm_base_db + _pct_to_db_offset(bgm_volume_pct)

static func set_sfx_volume(pct: float) -> void:
	sfx_volume_pct = clampf(pct, 0.0, 1.0)

static func get_current_bgm_name() -> String:
	return _current_bgm_name

static func resolve_desired_bgm() -> String:
	if _is_tribulation_bgm:
		return BGM_DO_KIEP
	if not _active_boss_combats.is_empty():
		return BGM_DANH_BOSS
	if _is_meditating_bgm:
		return BGM_TU_LUYEN
	return _zone_bgm

static func refresh_active_bgm(crossfade_sec: float = 0.70) -> void:
	var target_bgm: String = resolve_desired_bgm()
	var base_db: float = float(BGM_DEFAULT_DB.get(target_bgm, -12.0))
	play_bgm(target_bgm, base_db, crossfade_sec)

static func set_zone_bgm(bgm_name: String, reset_states: bool = true) -> void:
	_zone_bgm = bgm_name
	if reset_states:
		_is_tribulation_bgm = false
		_is_meditating_bgm = false
		_active_boss_combats.clear()
	refresh_active_bgm(0.65)

static func set_zone_bgm_for_island(island_id: String, reset_states: bool = true) -> void:
	var target_zone: String = BGM_THANH_CHINH
	if island_id == "boss":
		target_zone = BGM_DAO_BOSS
	elif island_id in ["plains", "forest", "swamp", "desert"]:
		target_zone = BGM_DAO_QUAI
	set_zone_bgm(target_zone, reset_states)

static func set_tribulation_bgm(active: bool) -> void:
	if _is_tribulation_bgm == active:
		return
	_is_tribulation_bgm = active
	refresh_active_bgm(0.55)

static func set_meditation_bgm(active: bool) -> void:
	if _is_meditating_bgm == active:
		return
	_is_meditating_bgm = active
	refresh_active_bgm(0.85)

static func notify_boss_combat(boss_node: Object, hold_sec: float = 5.5) -> void:
	if boss_node == null:
		return
	var iid: int = boss_node.get_instance_id()
	var was_empty: bool = _active_boss_combats.is_empty()
	_active_boss_combats[iid] = maxf(float(_active_boss_combats.get(iid, 0.0)), hold_sec)
	if was_empty or _current_bgm_name != resolve_desired_bgm():
		refresh_active_bgm(0.50)

static func end_boss_combat(boss_node: Object) -> void:
	if boss_node == null:
		return
	var iid: int = boss_node.get_instance_id()
	if _active_boss_combats.erase(iid) and _active_boss_combats.is_empty():
		refresh_active_bgm(0.85)

static func clear_boss_combat() -> void:
	if _active_boss_combats.is_empty():
		return
	_active_boss_combats.clear()
	refresh_active_bgm(0.85)

static func tick_bgm_state(delta: float) -> void:
	if _active_boss_combats.is_empty():
		return
	var expired_ids: Array[int] = []
	for key in _active_boss_combats.keys():
		var iid: int = int(key)
		if not is_instance_id_valid(iid):
			expired_ids.append(iid)
			continue
		var rem: float = float(_active_boss_combats[iid]) - delta
		if rem <= 0.0:
			expired_ids.append(iid)
		else:
			_active_boss_combats[iid] = rem
	if not expired_ids.is_empty():
		for iid in expired_ids:
			_active_boss_combats.erase(iid)
		if _active_boss_combats.is_empty():
			refresh_active_bgm(0.90)

static func _ensure_bgm_players(tree: SceneTree) -> void:
	if not is_instance_valid(_bgm_player):
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.name = "GameSFX_BGM_Main"
		_bgm_player.bus = "Master"
		tree.root.call_deferred("add_child", _bgm_player)
	if not is_instance_valid(_bgm_fade_player):
		_bgm_fade_player = AudioStreamPlayer.new()
		_bgm_fade_player.name = "GameSFX_BGM_Fade"
		_bgm_fade_player.bus = "Master"
		tree.root.call_deferred("add_child", _bgm_fade_player)

static func _kill_bgm_fade_tween() -> void:
	if is_instance_valid(_bgm_player) and _bgm_player.has_meta("fade_tween"):
		var tw = _bgm_player.get_meta("fade_tween")
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		_bgm_player.remove_meta("fade_tween")
	if is_instance_valid(_bgm_fade_player) and _bgm_fade_player.has_meta("fade_tween"):
		var tw2 = _bgm_fade_player.get_meta("fade_tween")
		if tw2 is Tween and (tw2 as Tween).is_valid():
			(tw2 as Tween).kill()
		_bgm_fade_player.remove_meta("fade_tween")

static func _load_bgm_stream(bgm_name: String) -> AudioStream:
	var stream: AudioStream = null
	for ext in [".ogg", ".mp3", ".wav"]:
		var path: String = "res://Assets/sfx/" + bgm_name + ext
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		elif FileAccess.file_exists(path):
			var abs_path: String = ProjectSettings.globalize_path(path)
			if ext == ".mp3":
				stream = AudioStreamMP3.load_from_file(abs_path)
			elif ext == ".ogg":
				stream = AudioStreamOggVorbis.load_from_file(abs_path)
			elif ext == ".wav":
				stream = AudioStreamWAV.load_from_file(abs_path)
		if stream:
			break
	if stream:
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		elif stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamWAV:
			var wav_s := stream as AudioStreamWAV
			if wav_s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				wav_s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream

static func play_bgm(bgm_name: String, volume_db: float = -12.0, crossfade_sec: float = 0.65) -> void:
	_bgm_base_db = volume_db
	var target_db: float = _bgm_base_db + _pct_to_db_offset(bgm_volume_pct)
	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.root:
		return
	_ensure_bgm_players(tree)

	if _current_bgm_name == bgm_name and is_instance_valid(_bgm_player) and _bgm_player.stream != null:
		if not _bgm_player.is_inside_tree() or _bgm_player.playing:
			_bgm_player.volume_db = target_db
			return

	var stream := _load_bgm_stream(bgm_name)
	if not stream:
		return

	_current_bgm_name = bgm_name
	_kill_bgm_fade_tween()

	var can_crossfade: bool = (
		crossfade_sec > 0.05
		and bgm_volume_pct > 0.01
		and is_instance_valid(_bgm_player)
		and is_instance_valid(_bgm_fade_player)
		and _bgm_player.is_inside_tree()
		and _bgm_fade_player.is_inside_tree()
		and _bgm_player.playing
	)

	if can_crossfade:
		var old_player := _bgm_player
		_bgm_player = _bgm_fade_player
		_bgm_fade_player = old_player

		_bgm_player.stop()
		_bgm_player.stream = stream
		_bgm_player.volume_db = maxf(-42.0, target_db - 24.0)
		_bgm_player.play()

		var fade_tw := _bgm_player.create_tween().set_parallel(true)
		_bgm_player.set_meta("fade_tween", fade_tw)
		fade_tw.tween_property(_bgm_player, "volume_db", target_db, crossfade_sec)
		fade_tw.tween_property(_bgm_fade_player, "volume_db", -60.0, crossfade_sec)
		fade_tw.chain().tween_callback(func():
			if is_instance_valid(_bgm_fade_player):
				_bgm_fade_player.stop()
		)
	else:
		if is_instance_valid(_bgm_fade_player) and _bgm_fade_player.is_inside_tree():
			_bgm_fade_player.stop()
		_bgm_player.stream = stream
		_bgm_player.volume_db = target_db
		if _bgm_player.is_inside_tree():
			_bgm_player.play()
		else:
			_bgm_player.call_deferred("play")

static func stop_bgm() -> void:
	_current_bgm_name = ""
	_kill_bgm_fade_tween()
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
	if is_instance_valid(_bgm_fade_player):
		_bgm_fade_player.stop()

static func play_3d(sfx_name: String, world_pos: Vector3, volume_db: float = -3.0, pitch_var: float = 0.08) -> void:
	if sfx_volume_pct <= 0.01:
		return
	var is_mob: bool = _is_mobile_audio()
	if _active_3d_count >= get_max_3d_channels():
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_3d_play_ms.get(sfx_name, -999))
	var min_gap_3d: int = 115 if is_mob else 70
	if now_ms - prev_ms < min_gap_3d:
		return
	_last_3d_play_ms[sfx_name] = now_ms

	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.current_scene:
		return
	var stream := _get_or_build_stream(sfx_name)
	if not stream:
		return
	var p3d := AudioStreamPlayer3D.new()
	p3d.stream = stream
	p3d.volume_db = volume_db + _pct_to_db_offset(sfx_volume_pct)
	p3d.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	p3d.unit_size = 9.5
	p3d.max_distance = 36.0 if is_mob else 45.0
	_active_3d_count += 1
	p3d.tree_exited.connect(func():
		_active_3d_count = maxi(0, _active_3d_count - 1)
	, CONNECT_ONE_SHOT)
	tree.current_scene.add_child(p3d)
	p3d.global_position = world_pos
	p3d.play()
	p3d.finished.connect(p3d.queue_free, CONNECT_ONE_SHOT)

static func play(sfx_name: String, volume_db: float = -5.0, pitch_var: float = 0.08) -> void:
	if sfx_volume_pct <= 0.01:
		return
	var is_mob: bool = _is_mobile_audio()
	var now_ms: int = Time.get_ticks_msec()
	var prev_2d: int = int(_last_2d_play_ms.get(sfx_name, -999))
	var min_gap_2d: int = 75 if is_mob else 35
	if now_ms - prev_2d < min_gap_2d:
		return
	_last_2d_play_ms[sfx_name] = now_ms

	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.root:
		return

	# Khởi tạo pool kênh phát âm thanh (Mobile giới hạn 6 kênh để tránh méo tiếng & khựng khung hình)
	if _players.is_empty():
		var pool_sz: int = get_max_2d_channels()
		for i in range(pool_sz):
			var p := AudioStreamPlayer.new()
			p.bus = "Master"
			tree.root.call_deferred("add_child", p)
			_players.append(p)

	var stream := _get_or_build_stream(sfx_name)
	if not stream:
		return

	var player := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	if is_instance_valid(player) and player.is_inside_tree():
		player.stream = stream
		player.volume_db = volume_db + _pct_to_db_offset(sfx_volume_pct)
		player.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
		player.play()

static func _get_or_build_stream(sfx_name: String) -> AudioStream:
	if _cache.has(sfx_name):
		return _cache[sfx_name]

	# Ưu tiên file âm thanh thật nếu có trong res://Assets/sfx/
	for ext in [".ogg", ".wav", ".mp3"]:
		var path: String = "res://Assets/sfx/" + sfx_name + ext
		if ResourceLoader.exists(path):
			var loaded := load(path)
			if loaded:
				_cache[sfx_name] = loaded
				return loaded
		elif FileAccess.file_exists(path):
			var runtime_stream: AudioStream = null
			if ext == ".ogg":
				runtime_stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
			elif ext == ".wav":
				runtime_stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
			if runtime_stream:
				_cache[sfx_name] = runtime_stream
				return runtime_stream

	# Tự tổng hợp sóng âm AudioStreamWAV
	var wav := _synthesize_wav(sfx_name)
	_cache[sfx_name] = wav
	return wav

static func _synthesize_wav(sfx_name: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var duration := 0.22
	match sfx_name:
		"thunder": duration = 0.58
		"fire": duration = 0.48
		"sword": duration = 0.28
		"heal": duration = 0.52
		"slam": duration = 0.45
		"rune": duration = 0.42
		"craft": duration = 0.55
		"equip": duration = 0.18
		"coin": duration = 0.16

	var total_samples := int(mix_rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(total_samples * 2)

	var phase := 0.0
	var phase2 := 0.0
	var noise_hold := 0.0

	for i in range(total_samples):
		var _t := float(i) / float(mix_rate)
		var progress := float(i) / float(total_samples)
		var sample := 0.0

		match sfx_name:
			"sword":
				# Tiếng rít gió cao vút của phi kiếm
				var freq := lerpf(1550.0, 420.0, pow(progress, 0.6))
				phase += freq / float(mix_rate)
				var env := sin(progress * PI) * (1.0 - progress * 0.4)
				var white := randf_range(-1.0, 1.0)
				sample = (sin(phase * TAU) * 0.45 + white * 0.35) * env

			"thunder":
				# Tiếng nổ lôi điện rền vang & tia sét xé gió
				if i % 4 == 0:
					noise_hold = randf_range(-1.0, 1.0)
				var rumble_freq := lerpf(140.0, 42.0, progress)
				phase += rumble_freq / float(mix_rate)
				var crackle := 1.0 if randf() > 0.86 else 0.25
				var env := pow(1.0 - progress, 1.4)
				sample = (noise_hold * crackle * 0.65 + sin(phase * TAU) * 0.55) * env

			"fire":
				# Tiếng bùng nổ đan hỏa trầm ấm kèm tiếng lửa cháy
				if i % 6 == 0:
					noise_hold = randf_range(-1.0, 1.0)
				var boom_freq := lerpf(210.0, 55.0, pow(progress, 0.5))
				phase += boom_freq / float(mix_rate)
				var env := sin(minf(1.0, progress * 6.0) * PI * 0.5) * pow(1.0 - progress, 1.2)
				sample = (sin(phase * TAU) * 0.6 + noise_hold * 0.45) * env

			"heal":
				# Tiếng chuông linh dược thanh thoát tăng dần cao độ
				var note := 523.25 if progress < 0.33 else (659.25 if progress < 0.66 else 783.99)
				phase += note / float(mix_rate)
				phase2 += (note * 1.5) / float(mix_rate)
				var local_p := fmod(progress * 3.0, 1.0)
				var env := pow(1.0 - local_p, 1.3) * (1.0 - progress * 0.3)
				sample = (sin(phase * TAU) * 0.55 + sin(phase2 * TAU) * 0.25) * env

			"slam":
				# Tiếng búa / trường côn giáng chấn động mặt đất
				var freq := lerpf(160.0, 35.0, pow(progress, 0.45))
				phase += freq / float(mix_rate)
				var env := pow(1.0 - progress, 1.8)
				sample = (sin(phase * TAU) * 0.8 + randf_range(-0.3, 0.3) * (1.0 - progress)) * env

			"rune":
				# Tiếng ngân của trận pháp cổ tự
				phase += 392.0 / float(mix_rate)
				phase2 += 587.33 / float(mix_rate)
				var env := sin(progress * PI)
				sample = (sin(phase * TAU) * 0.45 + sin(phase2 * TAU) * 0.35) * env

			"craft":
				# Tiếng đan lô / rèn đúc thành công
				var freq := 587.33 if progress < 0.4 else 880.0
				phase += freq / float(mix_rate)
				var env := pow(1.0 - progress, 1.1)
				sample = sin(phase * TAU) * 0.6 * env

			_:
				# Tiếng click / trang bị đồ
				phase += 620.0 / float(mix_rate)
				var env := pow(1.0 - progress, 2.0)
				sample = sin(phase * TAU) * 0.45 * env

		var s_int := clampi(int(sample * 32767.0), -32768, 32767)
		bytes[i * 2] = s_int & 0xFF
		bytes[i * 2 + 1] = (s_int >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = bytes
	return wav

static var _sfx_prewarmed: bool = false

## Làm ấm rải đều các âm thanh quái chết / nhặt đồ phổ biến để không bị khựng ở lần hạ quái đầu tiên
static func prewarm_combat_sfx(tree_root: Node) -> void:
	if _sfx_prewarmed or tree_root == null or not tree_root.is_inside_tree():
		return
	_sfx_prewarmed = true
	var tree := tree_root.get_tree()
	if tree == null:
		return
	var sfx_list: Array[String] = [
		"sfx_hit_sword", "sfx_hit_blunt", "sfx_hit_lightning",
		"sfx_hit_fire", "sfx_hit_rune", "sfx_hit_crit",
		"sfx_sword_slash", "sfx_phi_kiem", "sfx_da_trong_kiem", "sfx_kiem_tran", "sfx_khai_thien_mon",
		"sfx_palm_cast", "sfx_dan_loi", "sfx_bang_suong", "sfx_bat_quai_hoa", "sfx_thai_co_loi",
		"sfx_staff_swing", "sfx_phach_son_con", "sfx_kim_cang_the", "sfx_man_hoang_xung", "sfx_dinh_hai_cham",
		"sfx_chan_hoa", "sfx_bao_dinh", "sfx_cuong_bao_an", "sfx_van_linh_sen",
		"sfx_phi_chuy", "sfx_loi_bua", "sfx_giap_ho_than", "sfx_van_binh",
		"sfx_tran_an", "sfx_dinh_than_tran", "sfx_tu_linh_tran", "sfx_cuu_cung_sat",
		"sfx_wolf_die", "sfx_heavy_beast_die", "sfx_dragon_die",
		"sfx_bird_die", "sfx_wolf_hit", "coin", "equip"
	]
	for i in range(sfx_list.size()):
		var nm: String = sfx_list[i]
		tree.create_timer(0.18 + float(i) * 0.055).timeout.connect(func():
			_get_or_build_stream(nm)
		, CONNECT_ONE_SHOT)

static func cleanup_on_exit() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
			p.queue_free()
	_players.clear()
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
		_bgm_player.queue_free()
	_bgm_player = null
	if is_instance_valid(_bgm_fade_player):
		_bgm_fade_player.stop()
		_bgm_fade_player.stream = null
		_bgm_fade_player.queue_free()
	_bgm_fade_player = null
	_cache.clear()
	_current_bgm_name = ""
	_active_boss_combats.clear()
