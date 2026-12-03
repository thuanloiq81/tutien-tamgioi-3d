extends Node3D

var duration_sec: float = 16.0
var player_count: int = 24
var monster_count: int = 20
var auto_quit: bool = false

var _camera: Camera3D
var _hud_label: Label
var _players: Array[RemotePlayer3D] = []
var _monsters: Array[Node3D] = []

var _elapsed: float = 0.0
var _spawn_accum: float = 0.0
var _csv_accum: float = 0.0
var _skill_cursor: int = 0
var _phase: int = 0 # 0=Phase A (Full), 1=Phase B (Crowded/Lite), 2=Cooldown, 3=Done

var _phase_a_deltas: Array[float] = []
var _phase_b_deltas: Array[float] = []
var _phase_a_draws: Array[float] = []
var _phase_b_draws: Array[float] = []
var _phase_a_prims: Array[float] = []
var _phase_b_prims: Array[float] = []

var _peak_vfx: int = 0
var _peak_lights: int = 0
var _baseline_ram_mb: float = 0.0
var _baseline_objects: int = 0
var _baseline_orphans: int = 0
var _csv_rows: Array[String] = []
var _saved_vsync: int = 1
var _saved_max_fps: int = 60

const SKILL_TAGS: Array[String] = [
	"kiem_0", "kiem_1", "kiem_2", "kiem_4",
	"phap_1", "phap_2", "phap_4",
	"the_1", "the_4",
	"dan_2", "dan_4",
	"khi_1", "khi_4",
	"tran_2", "tran_4"
]

func _ready() -> void:
	var auth := get_node_or_null("/root/AuthCharacterCreation")
	if auth:
		auth.visible = false

	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--duration="):
			duration_sec = maxf(6.0, float(arg.split("=")[1]))
		elif arg.begins_with("--players="):
			player_count = clampi(int(arg.split("=")[1]), 4, 60)
		elif arg.begins_with("--monsters="):
			monster_count = clampi(int(arg.split("=")[1]), 4, 50)
		elif arg == "--auto-quit=1" or arg == "--auto-quit=true":
			auto_quit = true

	_saved_max_fps = Engine.max_fps
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	Engine.max_fps = 0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	_build_arena()
	_build_hud()
	SkillVFX3D.prewarm_shaders(self)
	_spawn_actors()

	SkillVFX3D.other_player_vfx_mode = 2
	_csv_rows.append("sec,phase,vfx_mode,fps,draw_calls,primitives,active_vfx,active_lights,ram_mb,objects,orphans")
	call_deferred("_capture_baseline")

func _capture_baseline() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_baseline_ram_mb = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	_baseline_objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	_baseline_orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

func _build_arena() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.09, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.50, 0.62)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_energy = 1.15
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70.0, 70.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.16, 0.21)
	mat.roughness = 0.9
	ground.material_override = mat
	add_child(ground)

	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 14.0, 22.0)
	add_child(_camera)
	_camera.look_at(Vector3.ZERO, Vector3.UP)

func _build_hud() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(460, 195)
	cl.add_child(panel)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 15)
	_hud_label.text = "Đang khởi tạo GPU Stress Benchmark..."
	panel.add_child(_hud_label)

func _spawn_actors() -> void:
	var classes: Array[String] = ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]
	var dummy_script := GDScript.new()
	dummy_script.source_code = """extends CharacterBody3D
var max_hp: int = 999999
var current_hp: int = 999999
var current_state: int = 0
func _ready() -> void:
	add_to_group("monster")
	add_to_group("monsters")
func take_damage(_amount: int, _attacker: Node = null) -> void:
	current_hp = max_hp
"""
	dummy_script.reload()

	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.42
	cap_mesh.height = 1.65
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.25, 0.72, 0.95)
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_color = Color(0.92, 0.30, 0.28)

	for i in range(player_count):
		var ang: float = (TAU * float(i)) / float(player_count)
		var rp := RemotePlayer3D.new()
		rp.name = "BenchPlayer_%d" % i
		add_child(rp)
		rp.global_position = Vector3(cos(ang) * 10.5, 0.0, sin(ang) * 10.5)
		rp.look_at(Vector3.ZERO, Vector3.UP)
		var body_mi := MeshInstance3D.new()
		body_mi.mesh = cap_mesh
		body_mi.material_override = p_mat
		body_mi.position = Vector3(0.0, 0.9, 0.0)
		rp.add_child(body_mi)
		rp.setup_remote_info(100 + i, "DaoHuu_%d" % i, classes[i % classes.size()], "Hóa Thần", 5000, 5000)
		_players.append(rp)

	for j in range(monster_count):
		var ang_m: float = (TAU * float(j)) / float(monster_count)
		var m := CharacterBody3D.new()
		m.name = "BenchMonster_%d" % j
		m.set_script(dummy_script)
		add_child(m)
		m.global_position = Vector3(cos(ang_m) * 4.5, 0.0, sin(ang_m) * 4.5)
		var m_mi := MeshInstance3D.new()
		m_mi.mesh = cap_mesh
		m_mi.material_override = m_mat
		m_mi.position = Vector3(0.0, 0.9, 0.0)
		m.add_child(m_mi)
		_monsters.append(m)

func _process(delta: float) -> void:
	if _phase == 3:
		return

	_elapsed += delta
	var half_dur: float = duration_sec * 0.5
	var cooldown_end: float = duration_sec + 3.5

	if is_instance_valid(_camera):
		var cam_ang: float = _elapsed * 0.25
		_camera.position = Vector3(cos(cam_ang) * 21.0, 13.5, sin(cam_ang) * 21.0)
		_camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	if _elapsed < half_dur:
		_phase = 0
		SkillVFX3D.other_player_vfx_mode = 2
		_phase_a_deltas.append(delta)
		_phase_a_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_phase_a_prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	elif _elapsed < duration_sec:
		_phase = 1
		SkillVFX3D.other_player_vfx_mode = 1
		_phase_b_deltas.append(delta)
		_phase_b_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_phase_b_prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	elif _elapsed < cooldown_end:
		_phase = 2
	else:
		_phase = 3
		_finalize_benchmark()
		return

	_peak_vfx = maxi(_peak_vfx, SkillVFX3D._active_vfx_count)
	_peak_lights = maxi(_peak_lights, SkillVFX3D._active_light_count)

	if _phase in [0, 1]:
		_spawn_accum += delta
		while _spawn_accum >= 0.06:
			_spawn_accum -= 0.06
			_trigger_stress_cast()

	_csv_accum += delta
	if _csv_accum >= 1.0:
		_csv_accum -= 1.0
		_record_csv_sample()
	_update_hud()

func _trigger_stress_cast() -> void:
	if _players.is_empty() or _monsters.is_empty():
		return
	var caster: RemotePlayer3D = _players[_skill_cursor % _players.size()]
	var target: Node3D = _monsters[(_skill_cursor * 3) % _monsters.size()]
	var tag: String = SKILL_TAGS[_skill_cursor % SKILL_TAGS.size()]
	_skill_cursor += 1
	var origin: Vector3 = caster.global_position
	var t_pos: Vector3 = target.global_position
	var fwd: Vector3 = (t_pos - origin)
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	caster.play_remote_skill_vfx(tag, origin, fwd, t_pos)

func _record_csv_sample() -> void:
	var fps: float = Engine.get_frames_per_second()
	var draws: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims: float = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var ram_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var objs: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var p_name: String = "PhaseA_Full" if _phase == 0 else ("PhaseB_Lite" if _phase == 1 else "Cooldown")
	_csv_rows.append("%.1f,%s,%d,%.1f,%.0f,%.0f,%d,%d,%.2f,%d,%d" % [
		_elapsed, p_name, SkillVFX3D.other_player_vfx_mode, fps, draws, prims,
		SkillVFX3D._active_vfx_count, SkillVFX3D._active_light_count, ram_mb, objs, orphans
	])

func _update_hud() -> void:
	if not is_instance_valid(_hud_label):
		return
	var p_str: String = "Giai đoạn A: Full VFX" if _phase == 0 else ("Giai đoạn B: Rút gọn khi đông" if _phase == 1 else "Hạ nhiệt & Kiểm tra rò rỉ")
	var ram_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	_hud_label.text = (
		"✦ GPU STRESS & SOAK BENCHMARK (%dP vs %dM)\n" +
		"Trạng thái: %s (%.1fs / %.1fs)\n" +
		"FPS hiện tại: %.1f | Draw Calls: %.0f | Prims: %.0f\n" +
		"Active VFX: %d/%d (Peak %d) | Lights: %d/%d (Peak %d)\n" +
		"RAM: %.2f MB | Objects: %d | Orphan Nodes: %d"
	) % [
		player_count, monster_count, p_str, _elapsed, duration_sec + 3.5,
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		SkillVFX3D._active_vfx_count, SkillVFX3D.HARD_VFX_CAP, _peak_vfx,
		SkillVFX3D._active_light_count, SkillVFX3D.MAX_ACTIVE_LIGHTS, _peak_lights,
		ram_mb, int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	]

func _compute_fps_stats(deltas: Array[float]) -> Dictionary:
	if deltas.is_empty():
		return {"avg": 0.0, "min": 0.0, "low1": 0.0, "frames": 0}
	var sorted: Array[float] = deltas.duplicate()
	sorted.sort()
	var total_dt: float = 0.0
	for d in sorted:
		total_dt += d
	var avg_fps: float = float(sorted.size()) / maxf(0.0001, total_dt)
	var max_dt: float = sorted[sorted.size() - 1]
	var min_fps: float = 1.0 / maxf(0.0001, max_dt)
	var p99_idx: int = clampi(int(floor(float(sorted.size()) * 0.99)), 0, sorted.size() - 1)
	var low1_fps: float = 1.0 / maxf(0.0001, sorted[p99_idx])
	return {"avg": avg_fps, "min": min_fps, "low1": low1_fps, "frames": sorted.size()}

func _avg_array(arr: Array[float]) -> float:
	if arr.is_empty():
		return 0.0
	var s: float = 0.0
	for v in arr:
		s += v
	return s / float(arr.size())

func _finalize_benchmark() -> void:
	_record_csv_sample()
	var a_fps := _compute_fps_stats(_phase_a_deltas)
	var b_fps := _compute_fps_stats(_phase_b_deltas)
	var a_draws: float = _avg_array(_phase_a_draws)
	var b_draws: float = _avg_array(_phase_b_draws)
	var a_prims: float = _avg_array(_phase_a_prims)
	var b_prims: float = _avg_array(_phase_b_prims)

	var end_ram_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var end_objs: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var end_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var csv_path := ProjectSettings.globalize_path("res://tools/gpu_stress_report.csv")
	var f := FileAccess.open(csv_path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_csv_rows) + "\n")

	print("=== [GPU-BENCH] SUMMARY (%s | %d Players + %d Targets) ===" % [RenderingServer.get_video_adapter_name(), player_count, monster_count])
	print("[GPU-BENCH] Phase A (Full VFX mode=2): Avg=%.1f FPS | 1%%Low=%.1f FPS | Min=%.1f FPS | AvgDraws=%.0f | AvgPrims=%.0f | Frames=%d" % [
		a_fps["avg"], a_fps["low1"], a_fps["min"], a_draws, a_prims, a_fps["frames"]
	])
	print("[GPU-BENCH] Phase B (Crowded/Lite mode=1): Avg=%.1f FPS | 1%%Low=%.1f FPS | Min=%.1f FPS | AvgDraws=%.0f | AvgPrims=%.0f | Frames=%d" % [
		b_fps["avg"], b_fps["low1"], b_fps["min"], b_draws, b_prims, b_fps["frames"]
	])
	print("[GPU-BENCH] Caps: PeakVFX=%d/%d | PeakLights=%d/%d" % [
		_peak_vfx, SkillVFX3D.HARD_VFX_CAP, _peak_lights, SkillVFX3D.MAX_ACTIVE_LIGHTS
	])
	print("[GPU-BENCH] Memory/Leaks: RAM %.2f -> %.2f MB (Delta %+.2f MB) | Objects %d -> %d | Orphans %d -> %d" % [
		_baseline_ram_mb, end_ram_mb, end_ram_mb - _baseline_ram_mb, _baseline_objects, end_objs, _baseline_orphans, end_orphans
	])
	print("[GPU-BENCH] CSV saved: %s" % csv_path)

	Engine.max_fps = _saved_max_fps
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(_saved_vsync)

	if is_instance_valid(_hud_label):
		_hud_label.text += "\n[HOÀN TẤT] CSV: tools/gpu_stress_report.csv"

	if auto_quit:
		get_tree().quit(0)
