extends Camera3D

@export var target_path: NodePath = NodePath("../Player3D")
# Đặt Camera ở phía sau lưng nhân vật và nhìn về phía trước mặt
@export var offset: Vector3 = Vector3(0, 8.0, -8.5)
@export var mobile_height_scale: float = 0.58   # Giảm ~42% độ cao camera trên Mobile (trong khoảng 30%-50%) để nhìn rõ nhân vật & chữ
@export var mobile_dist_scale: float = 0.82     # Kéo gần nhẹ ~18% để chữ trên đầu & mô hình sắc nét hơn trên màn hình điện thoại
@export var pc_height_scale: float = 0.66       # Giảm ~34% độ cao trên PC để đồng nhất góc nhìn đẹp với Mobile
@export var pc_dist_scale: float = 0.88
var target: Node3D = null
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0

func _is_mobile_view() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func get_effective_offset() -> Vector3:
	var hs: float = mobile_height_scale if _is_mobile_view() else pc_height_scale
	var ds: float = mobile_dist_scale if _is_mobile_view() else pc_dist_scale
	return Vector3(offset.x * ds, offset.y * hs, offset.z * ds)

func _get_look_target_offset() -> Vector3:
	return Vector3(0.0, 1.48 if _is_mobile_view() else 1.42, 0.0)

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
		global_position = target.global_position + get_effective_offset()
		look_at(target.global_position + _get_look_target_offset(), Vector3.UP)

func _physics_process(delta: float):
	if target:
		var target_pos = target.global_position + get_effective_offset()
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
		look_at(target.global_position + _get_look_target_offset(), Vector3.UP)
