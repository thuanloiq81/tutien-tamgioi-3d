@tool
extends Node3D
class_name CelestialCloudMount

const CLOUD_BASE_ALPHA: float = 0.60

@export var is_flying: bool = false:
	set(val):
		is_flying = val
		visible = val
		set_process(val)
		if particles:
			particles.emitting = val
		if sparkles:
			sparkles.emitting = val

@onready var cloud_mesh_root: Node3D = $MeshRoot
@onready var particles: GPUParticles3D = get_node_or_null("CloudTrail")
@onready var sparkles: GPUParticles3D = get_node_or_null("SpiritSparkles")

var time: float = 0.0
var target_tilt: float = 0.0

func _ready() -> void:
	visible = is_flying
	var is_mob: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if particles:
		if is_mob:
			particles.amount = 10
		particles.emitting = is_flying
	if sparkles:
		if is_mob:
			sparkles.amount = 7
		sparkles.emitting = is_flying

func _process(delta: float) -> void:
	if not visible:
		return

	time += delta
	# Hiệu ứng bồng bềnh nhấp nhô thanh thoát kiểu Tiên giới
	if cloud_mesh_root:
		cloud_mesh_root.position.y = sin(time * 2.8) * 0.05
		cloud_mesh_root.rotation.z = lerp_angle(cloud_mesh_root.rotation.z, target_tilt, delta * 6.0)
		cloud_mesh_root.rotation.y = sin(time * 1.2) * 0.04

func set_motion_tilt(horizontal_turn: float) -> void:
	# Nghiêng mây khi cua rẽ lượn
	target_tilt = clampf(horizontal_turn * -0.25, -0.35, 0.35)

func set_realm_color(col: Color) -> void:
	if not cloud_mesh_root:
		return
	var cloud_col := Color(
		lerpf(col.r, 0.96, 0.45),
		lerpf(col.g, 0.98, 0.45),
		lerpf(col.b, 1.0, 0.45),
		CLOUD_BASE_ALPHA
	)
	var rim_col := Color(
		clampf(col.r * 1.05, 0.35, 1.0),
		clampf(col.g * 1.08, 0.45, 1.0),
		clampf(col.b * 1.12, 0.55, 1.0),
		1.0
	)
	var shared_mat: Material = null
	for c in cloud_mesh_root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if shared_mat == null:
				var mat := mi.get_active_material(0)
				if mat is ShaderMaterial:
					var dup_sh := (mat as ShaderMaterial).duplicate() as ShaderMaterial
					dup_sh.set_shader_parameter("cloud_color", cloud_col)
					dup_sh.set_shader_parameter("rim_color", rim_col)
					shared_mat = dup_sh
				elif mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					dup.albedo_color = cloud_col
					dup.emission_enabled = true
					dup.emission = rim_col
					dup.emission_energy_multiplier = 0.40
					shared_mat = dup
			if shared_mat != null:
				mi.material_override = shared_mat
