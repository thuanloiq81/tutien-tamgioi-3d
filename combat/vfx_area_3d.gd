extends Node3D
class_name VFXArea3D

var duration: float = 4.5
var tick_interval: float = 0.5
var rot_node: Node3D = null
var rot_speed: float = 1.0
var on_tick: Callable
var on_frame: Callable
var elapsed: float = 0.0
var tick_timer: float = 0.0
var is_active: bool = true

func _process(delta: float) -> void:
	if not is_active: return
	elapsed += delta
	tick_timer += delta
	
	if is_instance_valid(rot_node):
		rot_node.rotate_y(rot_speed * delta)
	if on_frame.is_valid():
		on_frame.call(elapsed, delta)
		
	if tick_timer >= tick_interval:
		tick_timer = 0.0
		if on_tick.is_valid():
			on_tick.call()
			
	if elapsed >= duration:
		is_active = false
		queue_free()
