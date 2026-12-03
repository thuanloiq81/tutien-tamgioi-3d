extends Area3D
class_name Projectile3D

var velocity: Vector3 = Vector3.ZERO
var max_dist: float = 30.0
var dist_traveled: float = 0.0
var damage: int = 50
var caster: Node3D = null
var spin_node: Node3D = null
var spin_speed: float = 0.0
var spin_axis: Vector3 = Vector3(0, 0, 1)
var on_hit_callback: Callable
var has_hit: bool = false
var hit_radius: float = 1.45
var homing_target: Node3D = null
var homing_turn_rate: float = 9.0

func _ready() -> void:
	top_level = true
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if has_hit:
		return

	# Tự động dẫn đường (Homing) bám theo mục tiêu đã khóa
	if is_instance_valid(homing_target) and homing_target.visible and homing_target.get("current_state") != 6:
		var spd: float = velocity.length()
		if spd > 0.1:
			var target_center: Vector3 = homing_target.global_position + Vector3(0, 1.0, 0)
			var desired_dir: Vector3 = (target_center - global_position).normalized()
			var cur_dir: Vector3 = velocity.normalized()
			var new_dir: Vector3 = cur_dir.slerp(desired_dir, clampf(homing_turn_rate * delta, 0.0, 1.0)).normalized()
			velocity = new_dir * spd

	if velocity.length_squared() > 0.01:
		var v_norm: Vector3 = velocity.normalized()
		rotation.y = atan2(v_norm.x, v_norm.z)
		rotation.x = -asin(clampf(v_norm.y, -0.98, 0.98))

	var prev_pos: Vector3 = global_position
	var step: Vector3 = velocity * delta
	global_position += step
	dist_traveled += step.length()

	if is_instance_valid(spin_node) and spin_speed != 0.0:
		spin_node.rotate(spin_axis, spin_speed * delta)

	# Quét va chạm khoảng cách trực tiếp với toàn bộ quái/đối thủ để không bao giờ xuyên qua quái
	var hit_monster: Node3D = _find_hit_monster_along_step(prev_pos, global_position)
	if is_instance_valid(hit_monster):
		_impact(hit_monster.global_position + Vector3(0, 1.0, 0), hit_monster)
		return

	if dist_traveled >= max_dist:
		_impact(global_position, null)

func _find_hit_monster_along_step(from_pos: Vector3, to_pos: Vector3) -> Node3D:
	var tree := get_tree()
	if not tree:
		return null
	var best_m: Node3D = null
	var best_d: float = hit_radius
	var seg: Vector3 = to_pos - from_pos
	var seg_len_sq: float = seg.length_squared()

	var caster_is_mob: bool = is_instance_valid(caster) and caster.is_in_group("monster")
	var candidates: Array = []
	if caster_is_mob:
		candidates = tree.get_nodes_in_group("player")
	else:
		candidates = tree.get_nodes_in_group("monster").duplicate()
		var g := tree.root.get_node_or_null("/root/Global")
		if not (g and g.get("is_in_safe_zone") == true):
			for rp in tree.get_nodes_in_group("remote_player"):
				candidates.append(rp)

	for m in candidates:
		if not is_instance_valid(m) or not (m is Node3D) or m == caster:
			continue
		if not m.visible or m.get("current_state") == 6:
			continue
		var m_pos: Vector3 = (m as Node3D).global_position + Vector3(0, 1.0, 0)
		var t: float = 1.0
		if seg_len_sq > 0.00001:
			t = clampf((m_pos - from_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
		var closest: Vector3 = from_pos + seg * t
		var d_xz: float = Vector2(closest.x - m_pos.x, closest.z - m_pos.z).length()
		var d_y: float = absf(closest.y - m_pos.y)
		if d_xz <= best_d and d_y <= 2.4:
			best_d = d_xz
			best_m = m as Node3D
	return best_m

func _on_body_entered(body: Node) -> void:
	if has_hit or body == caster:
		return
	var caster_is_mob: bool = is_instance_valid(caster) and caster.is_in_group("monster")
	if caster_is_mob:
		if body.is_in_group("player") and body.get("current_state") != 6:
			_impact(global_position, body as Node3D)
		return
	if body.is_in_group("monster") or body.is_in_group("remote_player") or body.is_in_group("enemy"):
		if body.get("current_state") == 6:
			return
		_impact(global_position, body as Node3D)

func _impact(hit_pos: Vector3, target: Node3D) -> void:
	if has_hit:
		return
	has_hit = true
	set_physics_process(false)
	if on_hit_callback.is_valid():
		on_hit_callback.call(hit_pos, target)
	queue_free()
