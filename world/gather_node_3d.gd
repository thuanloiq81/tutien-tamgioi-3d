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

const MODEL_PATHS: Dictionary = {
	"Linh Thạch": "res://assets_3d/mo_linh_thach_node.glb",
	"Khoáng Thạch": "res://assets_3d/mo_khoang_thach_node.glb",
	"Thảo Dược": "res://assets_3d/bui_thao_duoc_node.glb"
}

const REALM_QUALITIES: Dictionary = {
	"Hạ Giới": [
		{"name": "Hạ phẩm", "weight": 55, "color": Color(1.0, 1.0, 1.0)},
		{"name": "Trung phẩm", "weight": 32, "color": Color(0.18, 0.8, 0.44)},
		{"name": "Thượng phẩm", "weight": 13, "color": Color(0.2, 0.6, 1.0)}
	],
	"Thượng Giới": [
		{"name": "Thượng phẩm", "weight": 45, "color": Color(0.2, 0.6, 1.0)},
		{"name": "Cực phẩm", "weight": 40, "color": Color(0.61, 0.35, 0.71)},
		{"name": "Tiên phẩm", "weight": 15, "color": Color(1.0, 0.84, 0.0)}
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

func _ready() -> void:
	add_to_group("gather_nodes")
	_setup_node()

func _setup_node() -> void:
	var path: String = MODEL_PATHS.get(resource_type, "res://assets_3d/mo_linh_thach_node.glb")
	if not ResourceLoader.exists(path):
		return

	var old_model = get_node_or_null("Model")
	if old_model:
		remove_child(old_model)
		old_model.queue_free()

	var scene = load(path) as PackedScene
	if scene:
		model_node = scene.instantiate()
		model_node.name = "Model"
		# Đáy đế đá tròn của GLB ở khoảng y = -0.30, đặt y = 0.28 * model_scale để chìm nhẹ 5cm xuống đất
		base_model_pos = Vector3(0.0, 0.28 * model_scale, 0.0)
		base_model_scale = Vector3(model_scale, model_scale, model_scale)
		model_node.position = base_model_pos
		model_node.scale = base_model_scale
		add_child(model_node)

	_setup_labels()
	roll_random_quality()

func _setup_labels() -> void:
	if not label_title:
		label_title = Label3D.new()
		label_title.name = "LabelTitle"
		label_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_title.position = Vector3(0, 0.65 * model_scale + 0.35, 0)
		label_title.font_size = 24
		label_title.outline_size = 7
		label_title.outline_modulate = Color(0.05, 0.05, 0.05)
		add_child(label_title)

	if not label_prompt:
		label_prompt = Label3D.new()
		label_prompt.name = "LabelPrompt"
		label_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_prompt.position = Vector3(0, 0.65 * model_scale, 0)
		label_prompt.font_size = 20
		label_prompt.outline_size = 6
		label_prompt.modulate = Color(0.45, 1.0, 0.65)
		label_prompt.outline_modulate = Color.BLACK
		label_prompt.visible = false
		add_child(label_prompt)

	_update_prompt_text()

func _update_prompt_text() -> void:
	if not label_prompt:
		return
	if resource_type == "Thảo Dược":
		label_prompt.text = "[ Nhấn F / E để Hái Dược (%d/%d) ]" % [hit_count, max_hits]
	else:
		label_prompt.text = "[ Nhấn E để Đào Khoáng (%d/%d) ]" % [hit_count, max_hits]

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
		var stone_q: String = "Hạ phẩm"
		match realm_tier:
			"Thượng Giới": stone_q = "Cực phẩm" if randf() < 0.25 else "Thượng phẩm"
			"Tiên Giới":   stone_q = "Tiên phẩm" if randf() < 0.25 else "Cực phẩm"
			_:             stone_q = "Trung phẩm" if randf() < 0.25 else "Hạ phẩm"
		resource_data = VatPham.create_spirit_stone(stone_q, yield_count, "Linh thạch Khóa [%s] dùng luyện trận & nâng cấp" % realm_tier, true)
		resource_data["name"] = stone_q + " " + base_name + " (Khóa)"
	elif resource_type == "Khoáng Thạch":
		resource_data = VatPham.create_ore(qual_name, base_name, yield_count, realm_tier)
	else:
		resource_data = VatPham.create_herb(qual_name, base_name, yield_count, realm_tier)

	if label_title:
		label_title.text = "❖ %s ❖\n[%s]" % [resource_data.get("name", base_name), resource_type]
		label_title.modulate = current_color
	_update_prompt_text()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if hit_cooldown > 0.0:
		hit_cooldown -= delta

	if is_depleted:
		return

	closest_player = null
	var min_dist: float = 999.0
	var players = get_tree().get_nodes_in_group("player")
	for p_node in players:
		var p = p_node as Node3D
		if is_instance_valid(p):
			var d = global_position.distance_to(p.global_position)
			if d < min_dist:
				min_dist = d
				closest_player = p

	var is_close: bool = (closest_player != null and min_dist <= 3.2)
	if is_close != player_near:
		player_near = is_close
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
		var verb := "Hái dược" if resource_type == "Thảo Dược" else "Khai thác"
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
		spawn_floating_text_3d(qty_str + str(resource_data.get("name", "Tài Nguyên")), current_color)
		start_respawn()
	else:
		hit_count = max_hits - 1
		_update_prompt_text()
		spawn_floating_text_3d("Túi trữ vật đã đầy!", Color(1.0, 0.35, 0.35))

func start_respawn() -> void:
	is_depleted = true
	hit_count = 0
	player_near = false
	visible = false
	var col = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", true)
	get_tree().create_timer(respawn_time).timeout.connect(_on_respawn_complete, CONNECT_ONE_SHOT)

func _on_respawn_complete() -> void:
	roll_random_quality()
	is_depleted = false
	visible = true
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
