@tool
extends Node3D
class_name CelestialCloudMount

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
	if particles:
		particles.emitting = is_flying
	if sparkles:
		sparkles.emitting = is_flying

func _process(delta: float) -> void:
	if not visible:
		return
	
	time += delta
	# Hiệu ứng bồng bềnh nhấp nhô kiểu Tiên giới
	if cloud_mesh_root:
		cloud_mesh_root.position.y = sin(time * 2.8) * 0.06
		cloud_mesh_root.rotation.z = lerp_angle(cloud_mesh_root.rotation.z, target_tilt, delta * 6.0)
		cloud_mesh_root.rotation.y = sin(time * 1.2) * 0.04

func set_motion_tilt(horizontal_turn: float) -> void:
	# Nghiêng mây khi cua rẽ lượn
	target_tilt = clampf(horizontal_turn * -0.25, -0.35, 0.35)

func set_realm_color(col: Color) -> void:
	if not cloud_mesh_root:
		return
	for c in cloud_mesh_root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var mat := mi.get_active_material(0)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = col
				dup.emission_enabled = true
				dup.emission = col
				dup.emission_energy_multiplier = 0.45
				mi.material_override = dup
