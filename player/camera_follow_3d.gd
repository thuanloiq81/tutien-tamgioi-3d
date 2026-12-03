extends Camera3D

@export var target_path: NodePath = NodePath("../Player3D")
# Đặt Camera ở phía sau lưng nhân vật (hướng Z âm) và nhìn về phía trước mặt (hướng Z dương)
@export var offset: Vector3 = Vector3(0, 8.0, -8.5)
var target: Node3D = null
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0

static func trigger_shake(intensity: float = 0.25, duration: float = 0.22) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.root:
		return
	var cam := tree.root.get_viewport().get_camera_3d()
	if cam and cam.has_method("shake"):
		cam.call("shake", intensity, duration)

func shake(intensity: float = 0.25, duration: float = 0.22) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)

func _ready():
	if has_node(target_path):
		target = get_node(target_path)
		global_position = target.global_position + offset
		look_at(target.global_position + Vector3(0, 1.2, 0), Vector3.UP)

func _physics_process(delta: float):
	if target:
		var target_pos = target.global_position + offset
		if _shake_timer > 0.0:
			_shake_timer = maxf(0.0, _shake_timer - delta)
			target_pos += Vector3(
				randf_range(-_shake_intensity, _shake_intensity),
				randf_range(-_shake_intensity, _shake_intensity),
				randf_range(-_shake_intensity, _shake_intensity)
			)
			if _shake_timer <= 0.0:
				_shake_intensity = 0.0
		global_position = global_position.lerp(target_pos, 15.0 * delta)
		look_at(target.global_position + Vector3(0, 1.2, 0), Vector3.UP)
