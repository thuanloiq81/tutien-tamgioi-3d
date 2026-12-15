extends Node3D
class_name ZoneStreamManager
## Quản lý tải & hiển thị theo ô không gian (64m x 64m Spatial Chunk Streaming cho Đại Đảo 1.000m x 1.000m)
## Căn chuẩn theo góc nhìn Top-Down (1600x720, offset=(0,8,-8.5), góc xa nhất mặt đất ~31m từ nhân vật):
## - Nhóm chi tiết nhỏ (cỏ, hoa dại, sậy, đá vụn, bụi khô, dương xỉ, vũng bùn, lá sen): chỉ bật trong bán kính ~46m
## - Nhóm vật thể lớn (cây cổ thụ, cây đầm lầy, đá tảng lớn, xương rồng, bộ xương thú, trụ obsidian): chỉ bật trong bán kính ~66m
## Giúp cắt giảm >88% số instance/draw-call GPU ngoài tầm nhìn mà không bị pop-in trong vùng nhìn rõ 0..34m!

@export var chunk_size: float = 64.0
@export var fine_active_radius: float = 46.0
@export var macro_active_radius: float = 66.0
@export var update_interval: float = 0.25

var _chunks: Array[Dictionary] = []
var _timer: float = 0.0
var _player_ref: Node3D = null
var _last_active_chunks: int = 0
var _last_active_instances: int = 0
var _total_instances: int = 0


func register_chunk(node: Node3D, center_xz: Vector2, is_fine: bool, inst_count: int) -> void:
	_chunks.append({
		"node": node,
		"center": center_xz,
		"fine": is_fine,
		"count": inst_count,
		"visible": true,
	})
	_total_instances += inst_count


func _ready() -> void:
	add_to_group("zone_stream_manager")
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		fine_active_radius = minf(fine_active_radius, 18.0)
		macro_active_radius = minf(macro_active_radius, 34.0)
		update_interval = maxf(update_interval, 0.35)
	call_deferred("_refresh_chunks_now")


func _process(delta: float) -> void:
	_timer += delta
	if _timer < update_interval:
		return
	_timer = 0.0
	_refresh_chunks_now()


func _get_player() -> Node3D:
	if is_instance_valid(_player_ref):
		return _player_ref
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		_player_ref = players[0] as Node3D
		return _player_ref
	var sc := get_tree().current_scene
	if sc:
		var p := sc.find_child("Player3D", true, false)
		if p is Node3D:
			_player_ref = p as Node3D
			return _player_ref
	return null


func _refresh_chunks_now() -> void:
	var p := _get_player()
	var px: float = p.global_position.x if p else -195.0
	var pz: float = p.global_position.z if p else 190.0
	var p_xz := Vector2(px, pz)
	# Half-diagonal of a 64m x 64m chunk is ~45.3m — add margin so chunk edges NEVER pop inside 34m camera frustum!
	var half_diag: float = chunk_size * 0.71
	var r_fine: float = fine_active_radius + half_diag
	var r_macro: float = macro_active_radius + half_diag

	var active_c: int = 0
	var active_i: int = 0
	for c in _chunks:
		var n: Node3D = c["node"]
		if not is_instance_valid(n):
			continue
		var d: float = p_xz.distance_to(c["center"])
		var max_r: float = r_fine if bool(c["fine"]) else r_macro
		var should_vis: bool = d <= max_r
		if bool(c["visible"]) != should_vis:
			c["visible"] = should_vis
			n.visible = should_vis
		if should_vis:
			active_c += 1
			active_i += int(c["count"])

	_last_active_chunks = active_c
	_last_active_instances = active_i


func get_stream_stats() -> Dictionary:
	return {
		"total_chunks": _chunks.size(),
		"active_chunks": _last_active_chunks,
		"total_instances": _total_instances,
		"active_instances": _last_active_instances,
		"culled_percent": roundf((1.0 - float(_last_active_instances) / float(maxi(1, _total_instances))) * 1000.0) / 10.0,
	}
