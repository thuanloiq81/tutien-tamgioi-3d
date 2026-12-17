@tool
extends StaticBody3D
class_name GatherNode3D

@export_enum("Linh Thạch", "Khoáng Thạch", "Thảo Dược") var resource_type: String = "Linh Thạch":
	set(val):
		resource_type = val
		if is_node_ready():
			_setup_node()

@export_enum("Hạ Giới", "Thượng Giới", "Tiên Giới") var realm_tier: String = "Hạ Giới":
	set(val):
		realm_tier = val
		if is_node_ready():
			roll_random_quality()

@export var max_hits: int = 3
@export var respawn_time: float = 12.0
@export var model_scale: float = 2.4
var _prox_timer: float = 0.0
var _cached_player: Node3D = null
var _is_mobile_cached: bool = false
var _title_visible_state: bool = false

const MODEL_PATHS: Dictionary = {
	"Linh Thạch": "res://assets_3d/mo_linh_thach_node.glb",
	"Khoáng Thạch": "res://assets_3d/mo_khoang_thach_node.glb",
	"Thảo Dược": "res://assets_3d/bui_thao_duoc_node.glb"
}

const REALM_QUALITIES: Dictionary = {
	"Hạ Giới": [
		{"name": "Hạ phẩm", "weight": 50, "color": Color(1.0, 1.0, 1.0)},
		{"name": "Trung phẩm", "weight": 30, "color": Color(0.18, 0.8, 0.44)},
		{"name": "Thượng phẩm", "weight": 12, "color": Color(0.2, 0.6, 1.0)},
		{"name": "Cực phẩm", "weight": 8, "color": Color(0.61, 0.35, 0.71)}
	],
	"Thượng Giới": [
		{"name": "Thượng phẩm", "weight": 40, "color": Color(0.2, 0.6, 1.0)},
		{"name": "Cực phẩm", "weight": 35, "color": Color(0.61, 0.35, 0.71)},
		{"name": "Tiên phẩm", "weight": 15, "color": Color(1.0, 0.84, 0.0)},
		{"name": "Hậu Thiên Linh Bảo", "weight": 10, "color": Color(1.0, 0.50, 0.12)}
	],
	"Tiên Giới": [
		{"name": "Tiên phẩm", "weight": 45, "color": Color(1.0, 0.84, 0.0)},
		{"name": "Hậu Thiên Linh Bảo", "weight": 30, "color": Color(1.0, 0.50, 0.12)},
		{"name": "Tiên Thiên Linh Bảo", "weight": 18, "color": Color(1.0, 0.22, 0.28)},
		{"name": "Thánh Khí", "weight": 7, "color": Color(0.20, 0.98, 0.92)}
	]
}

const NAMES_POOL: Dictionary = {
	"Linh Thạch": {
		"Hạ Giới": ["Linh Thạch", "Linh Tinh", "Thanh Linh Thạch"],
		"Thượng Giới": ["Linh Tinh", "Ngũ Hành Thạch", "Tử Tiêu Linh Thạch"],
		"Tiên Giới": ["Thái Cổ Linh Thạch", "Tiên Tinh Thạch", "Hỗn Độn Linh Nguyên Thạch"]
	},
	"Khoáng Thạch": {
		"Hạ Giới": ["Huyền Thiết", "Thanh Đồng Khoáng", "Xích Thiết Khoáng"],
		"Thượng Giới": ["Tinh Thiết", "Bạch Ngân Khoáng", "Tử Kim Khoáng"],
		"Tiên Giới": ["Thái Ất Tinh Kim", "Hỗn Độn Thần Thiết", "Cửu Thiên Huyền Thiết"]
	},
	"Thảo Dược": {
		"Hạ Giới": ["Ngưng Khí Thảo", "Huyết Linh Chi", "Thanh Tâm Liên"],
		"Thượng Giới": ["Tử Tinh Thảo", "Thiên Sơn Tuyết Liên", "Cửu Diệp Linh Thảo"],
		"Tiên Giới": ["Thái Cổ Tiên Liên", "Bất Tử Thần Dược", "Hỗn Độn Thanh Liên"]
	}
}

var resource_data: Dictionary = {}
var current_color: Color = Color.WHITE
var hit_count: int = 0
var is_depleted: bool = false
var player_near: bool = false
var closest_player: Node3D = null

var model_node: Node3D = null
var label_title: Label3D = null
var label_prompt: Label3D = null
var base_model_pos: Vector3 = Vector3.ZERO
var base_model_scale: Vector3 = Vector3.ONE
var hit_cooldown: float = 0.0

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

func _on_language_changed(_lang: String = "") -> void:
	_update_title_text()
	_update_prompt_text()

func _ready() -> void:
	_is_mobile_cached = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	add_to_group("gather_nodes")
	# Chỉ bật _input khi người chơi thực sự đứng gần mỏ (<= 3.2m), tránh 240 node quét sự kiện phím mỗi frame!
	set_process_input(false)
	# Trải đều pha kiểm tra ban đầu để không bị dồn 240 node cùng 1 frame khi vừa vào Đại Đảo
	_prox_timer = float(get_instance_id() % 19) * 0.025
	_setup_node()
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)

static func _get_cached_node_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene

func _setup_node() -> void:
	var path: String = MODEL_PATHS.get(resource_type, "res://assets_3d/mo_linh_thach_node.glb")
	if not ResourceLoader.exists(path):
		return

	var old_model = get_node_or_null("Model")
	if old_model:
		remove_child(old_model)
		old_model.queue_free()

	var scene := _get_cached_node_scene(path)
	if scene:
		model_node = scene.instantiate()
		model_node.name = "Model"
		# Cả 3 file GLB đã chìm sạch bệ dưới Y = 0.0 (còn phần chân cắm âm dưới đất tránh hở dốc);
		# hạ thêm 2cm (-0.02) để quặng/tinh thể/hoa mọc thẳng tự nhiên từ nền đất của từng vùng!
		var eff_scale: float = model_scale * (1.12 if resource_type == "Thảo Dược" else 1.06)
		base_model_pos = Vector3(0.0, -0.02, 0.0)
		base_model_scale = Vector3(eff_scale, eff_scale, eff_scale)
		model_node.position = base_model_pos
		model_node.scale = base_model_scale
		# Tối ưu GPU FPS cho 240 mỏ: tắt đổ bóng thừa (mỏ đã có đế AO PBR) & bật visibility_range culling ngoài sương mù
		var vis_end: float = 56.0 if _is_mobile_cached else 88.0
		for mi in model_node.find_children("*", "MeshInstance3D", true, false):
			var mesh_inst := mi as MeshInstance3D
			if mesh_inst:
				mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mesh_inst.visibility_range_end = vis_end
				mesh_inst.visibility_range_end_margin = 6.0
				mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(model_node)

	_setup_labels()
	roll_random_quality()

func _setup_labels() -> void:
	if not label_title:
		label_title = Label3D.new()
		label_title.name = "LabelTitle"
		label_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_title.position = Vector3(0, 0.56 * model_scale + 0.32, 0)
		label_title.font_size = 24
		label_title.outline_size = 7
		label_title.outline_modulate = Color(0.05, 0.05, 0.05)
		# Ẩn mặc định ngoài tầm gần (cắt >235 draw call Label3D alpha-blend ở xa ngoài bản đồ!)
		label_title.visible = Engine.is_editor_hint()
		_title_visible_state = label_title.visible
		add_child(label_title)

	if not label_prompt:
		label_prompt = Label3D.new()
		label_prompt.name = "LabelPrompt"
		label_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_prompt.position = Vector3(0, 0.56 * model_scale, 0)
		label_prompt.font_size = 20
		label_prompt.outline_size = 6
		label_prompt.modulate = Color(0.45, 1.0, 0.65)
		label_prompt.outline_modulate = Color.BLACK
		label_prompt.visible = false
		add_child(label_prompt)

	_update_prompt_text()

func _update_title_text() -> void:
	if not label_title:
		return
	var disp_name: String = _ltx(str(resource_data.get("name", resource_type)))
	label_title.text = "❖ %s ❖\n[%s]" % [disp_name, _ltx(resource_type)]
	label_title.modulate = current_color

func _update_prompt_text() -> void:
	if not label_prompt:
		return
	if resource_type == "Thảo Dược":
		label_prompt.text = _lt("GN_PROMPT_HERB", [hit_count, max_hits])
	else:
		label_prompt.text = _lt("GN_PROMPT_MINE", [hit_count, max_hits])

func roll_random_quality() -> void:
	var pool: Array = REALM_QUALITIES.get(realm_tier, REALM_QUALITIES["Hạ Giới"])
	var total_weight: int = 0
	for q in pool:
		total_weight += int(q["weight"])

	var roll: int = randi() % maxi(1, total_weight)
	var selected_q: Dictionary = pool[0]
	var current_w: int = 0
	for q in pool:
		current_w += int(q["weight"])
		if roll < current_w:
			selected_q = q
			break

	var type_db: Dictionary = NAMES_POOL.get(resource_type, NAMES_POOL["Linh Thạch"])
	var name_pool: Array = type_db.get(realm_tier, type_db["Hạ Giới"])
	var base_name: String = name_pool[randi() % name_pool.size()]
	var qual_name: String = selected_q["name"]
	current_color = selected_q["color"]

	var yield_count: int = randi_range(1, 2)
	if resource_type == "Linh Thạch":
		# Siết chống lạm phát: Mỏ Linh Thạch chỉ rớt mệnh giá nhỏ (Hạ/Trung Khóa) thay vì Tiên phẩm 10.000 LT/viên!
		var stone_q: String = "Hạ phẩm"
		var stone_cnt: int = randi_range(2, 4)
		match realm_tier:
			"Thượng Giới":
				stone_q = "Trung phẩm"
				stone_cnt = randi_range(1, 2) # 10..20 LT Khóa
			"Tiên Giới":
				stone_q = "Trung phẩm"
				stone_cnt = randi_range(4, 6) # 40..60 LT Khóa
			_:
				stone_q = "Hạ phẩm"
				stone_cnt = randi_range(2, 4) # 2..4 LT Khóa
		resource_data = VatPham.create_spirit_stone(stone_q, stone_cnt, _lt("GN_STONE_BOUND_DESC", [_ltx(realm_tier)]), true)
		resource_data["name"] = stone_q + " " + base_name + " (Khóa)"
	elif resource_type == "Khoáng Thạch":
		resource_data = VatPham.create_ore(qual_name, base_name, yield_count, realm_tier)
	else:
		resource_data = VatPham.create_herb(qual_name, base_name, yield_count, realm_tier)

	_update_title_text()
	_update_prompt_text()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if hit_cooldown > 0.0:
		hit_cooldown = maxf(0.0, hit_cooldown - delta)

	if is_depleted:
		return

	_prox_timer -= delta
	if _prox_timer > 0.0:
		return

	if not is_instance_valid(_cached_player):
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is Node3D:
			_cached_player = players[0] as Node3D
	closest_player = _cached_player

	var dist_sq: float = 999999.0
	if is_instance_valid(closest_player):
		dist_sq = global_position.distance_squared_to(closest_player.global_position)

	# LOD Polling thích ứng theo khoảng cách (mỏ xa >40m chỉ quét ~1 lần/giây!)
	var jitter: float = float(get_instance_id() % 7) * 0.012
	if dist_sq > 1600.0: # > 40m
		_prox_timer = (0.95 if _is_mobile_cached else 0.72) + jitter
	elif dist_sq > 361.0: # 19m .. 40m
		_prox_timer = (0.38 if _is_mobile_cached else 0.26) + jitter
	else: # < 19m (gần người chơi -> phản hồi mượt tức thì)
		_prox_timer = (0.16 if _is_mobile_cached else 0.10) + jitter

	# Distance culling cho LabelTitle (18m Mobile / 24m PC) -> cắt hàng trăm draw call chữ ngoài tầm!
	var title_range_sq: float = 324.0 if _is_mobile_cached else 576.0
	var show_title: bool = dist_sq <= title_range_sq
	if show_title != _title_visible_state:
		_title_visible_state = show_title
		if label_title:
			label_title.visible = show_title

	var is_close: bool = dist_sq <= 10.24 # 3.2^2
	if is_close != player_near:
		player_near = is_close
		set_process_input(player_near)
		if label_prompt:
			label_prompt.visible = player_near

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or Global.is_hotkey_blocked():
		return
	if not player_near or is_depleted or hit_cooldown > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if resource_type == "Thảo Dược" and (event.keycode == KEY_F or event.keycode == KEY_E):
			register_hit()
			get_viewport().set_input_as_handled()
		elif resource_type != "Thảo Dược" and event.keycode == KEY_E:
			register_hit()
			get_viewport().set_input_as_handled()

func register_hit() -> void:
	hit_cooldown = 0.45
	if is_instance_valid(closest_player):
		var dir = (global_position - closest_player.global_position).normalized()
		dir.y = 0.0
		if dir != Vector3.ZERO:
			closest_player.rotation.y = atan2(dir.x, dir.z)
		if resource_type == "Thảo Dược" and closest_player.has_method("perform_gather"):
			closest_player.perform_gather()
		elif closest_player.has_method("perform_mine"):
			closest_player.perform_mine()

	hit_count += 1
	_update_prompt_text()

	if is_instance_valid(model_node):
		var tw := create_tween()
		tw.tween_property(model_node, "scale", base_model_scale * 1.14, 0.07)
		tw.tween_property(model_node, "scale", base_model_scale, 0.08)

	if hit_count >= max_hits:
		gather_resource()
	else:
		var verb := _lt("GN_VERB_HERB") if resource_type == "Thảo Dược" else _lt("GN_VERB_MINE")
		spawn_floating_text_3d("%s (%d/%d)" % [verb, hit_count, max_hits], Color(0.92, 0.95, 1.0))

func _give_to_player(item_data: Dictionary) -> bool:
	var scene := get_tree().current_scene
	if scene:
		var ui = scene.get_node_or_null("CharacterUI")
		if not ui:
			ui = scene.find_child("CharacterUI", true, false)
		if ui and ui.has_method("add_item"):
			return ui.add_item(item_data)
	if Global.has_method("add_item_to_inventory"):
		return Global.add_item_to_inventory(item_data)
	return true

func gather_resource() -> void:
	var item_copy: Dictionary = resource_data.duplicate(true)
	item_copy["_from_gather_node"] = true
	if _give_to_player(item_copy):
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_gather"):
			qm.record_gather(resource_type)
		var count: int = int(resource_data.get("count", 1))
		var qty_str: String = "+%d " % count
		spawn_floating_text_3d(qty_str + _ltx(str(resource_data.get("name", _lt("GN_RES_FALLBACK")))), current_color)
		start_respawn()
	else:
		hit_count = max_hits - 1
		_update_prompt_text()
		spawn_floating_text_3d(_lt("GN_BAG_FULL"), Color(1.0, 0.35, 0.35))

func start_respawn() -> void:
	is_depleted = true
	hit_count = 0
	player_near = false
	_title_visible_state = false
	set_process(false)
	set_process_input(false)
	visible = false
	if label_prompt:
		label_prompt.visible = false
	if label_title:
		label_title.visible = false
	var col = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", true)
	var eff_respawn: float = 45.0 if resource_type == "Linh Thạch" else respawn_time
	get_tree().create_timer(eff_respawn).timeout.connect(_on_respawn_complete, CONNECT_ONE_SHOT)

func _on_respawn_complete() -> void:
	roll_random_quality()
	is_depleted = false
	visible = true
	_prox_timer = 0.0
	set_process(true)
	var col = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", false)

func spawn_floating_text_3d(msg: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label3D.new()
	lbl.text = msg
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.outline_size = 8
	lbl.modulate = color
	lbl.outline_modulate = Color.BLACK
	get_tree().current_scene.add_child(lbl)
	lbl.global_position = global_position + Vector3(0, 1.5, 0)

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.4, 0.85)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85)
	tw.chain().tween_callback(lbl.queue_free)
