extends Node3D
class_name LootDrop3D

## Đóm Sáng Phẩm Cấp rơi ra khi tiêu diệt quái/Boss — tự bung vòng cung rồi bay thẳng vào kho đồ người chơi!
## Không dùng mô hình 3D rơi đất (tối ưu tối đa dung lượng APK & FPS Mobile 60 FPS).

const DESPAWN_TIME: float = 30.0

static var _shared_beam_meshes: Dictionary = {}
static var _shared_beam_mats: Dictionary = {}
static var _shared_core_meshes: Dictionary = {}
static var _shared_core_mat: StandardMaterial3D = null
static var _shared_aura_meshes: Dictionary = {}
static var _shared_aura_mats: Dictionary = {}
static var _prewarmed: bool = false

static func _get_shared_core_mesh(tier_idx: int) -> SphereMesh:
	if _shared_core_meshes.has(tier_idx):
		return _shared_core_meshes[tier_idx]
	var sp := SphereMesh.new()
	var r: float = 0.095 + float(clampi(tier_idx, 0, 7)) * 0.011
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = 10
	sp.rings = 6
	_shared_core_meshes[tier_idx] = sp
	return sp

static func _get_shared_core_mat() -> StandardMaterial3D:
	if _shared_core_mat != null:
		return _shared_core_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.99, 0.94, 1.0)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.98, 0.90)
	m.emission_energy_multiplier = 3.2
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_core_mat = m
	return m

# Giữ tên hàm dùng chung mesh/material theo tầng phẩm chất cho Pipeline Prewarm & QA Suite 18
static func _get_shared_beam_mesh(tier_idx: int) -> SphereMesh:
	if _shared_beam_meshes.has(tier_idx):
		return _shared_beam_meshes[tier_idx]
	var sp := SphereMesh.new()
	var r: float = 0.22 + float(clampi(tier_idx, 0, 7)) * 0.025
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = 12
	sp.rings = 8
	_shared_beam_meshes[tier_idx] = sp
	return sp

static func _get_shared_beam_mat(tier_idx: int, q_col: Color) -> StandardMaterial3D:
	if _shared_beam_mats.has(tier_idx):
		return _shared_beam_mats[tier_idx]
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(q_col.r, q_col.g, q_col.b, 0.42 + float(tier_idx) * 0.03)
	bmat.emission_enabled = true
	bmat.emission = q_col
	bmat.emission_energy_multiplier = 2.2 + float(tier_idx) * 0.30
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shared_beam_mats[tier_idx] = bmat
	return bmat

static func _get_shared_aura_mesh(ai: int) -> TorusMesh:
	if _shared_aura_meshes.has(ai):
		return _shared_aura_meshes[ai]
	var a_tor := TorusMesh.new()
	a_tor.inner_radius = 0.24 + float(ai) * 0.055
	a_tor.outer_radius = 0.275 + float(ai) * 0.055
	a_tor.rings = 14
	a_tor.ring_segments = 6
	_shared_aura_meshes[ai] = a_tor
	return a_tor

static func _get_shared_aura_mat(tier_idx: int, q_col: Color) -> StandardMaterial3D:
	if _shared_aura_mats.has(tier_idx):
		return _shared_aura_mats[tier_idx]
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(q_col.r, q_col.g, q_col.b, 0.85)
	amat.emission_enabled = true
	amat.emission = q_col
	amat.emission_energy_multiplier = 2.8 + float(tier_idx) * 0.25
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_aura_mats[tier_idx] = amat
	return amat

## Làm ấm pipeline GPU cho Đóm Sáng Phẩm Cấp & Label3D (0 GLB -> khởi động tức thì 0ms khựng!)
static func prewarm_common(tree_root: Node) -> void:
	if _prewarmed or tree_root == null or not tree_root.is_inside_tree():
		return
	_prewarmed = true
	var tree := tree_root.get_tree()
	if tree == null:
		return
	var root_ref: WeakRef = weakref(tree_root)
	tree.create_timer(0.14).timeout.connect(func():
		var r_node: Node = root_ref.get_ref() as Node
		if not is_instance_valid(r_node) or not r_node.is_inside_tree():
			return
		var holder := Node3D.new()
		holder.name = "LootOrbPrewarmDummy"
		holder.position = Vector3(0.0, 0.8, 0.0)
		holder.scale = Vector3(0.001, 0.001, 0.001)
		var c_mi := MeshInstance3D.new()
		c_mi.mesh = _get_shared_core_mesh(0)
		c_mi.material_override = _get_shared_core_mat()
		c_mi.extra_cull_margin = 100.0
		holder.add_child(c_mi)
		var h_mi := MeshInstance3D.new()
		h_mi.mesh = _get_shared_beam_mesh(0)
		h_mi.material_override = _get_shared_beam_mat(0, Color(0.92, 0.92, 0.92))
		h_mi.extra_cull_margin = 100.0
		holder.add_child(h_mi)
		var lbl := Label3D.new()
		lbl.text = "Linh Quang"
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 18
		lbl.pixel_size = 0.007
		lbl.outline_size = 4
		lbl.extra_cull_margin = 100.0
		holder.add_child(lbl)
		r_node.add_child(holder)
		var holder_ref: WeakRef = weakref(holder)
		r_node.get_tree().create_timer(0.10).timeout.connect(func():
			var h_node: Node = holder_ref.get_ref() as Node
			if is_instance_valid(h_node):
				h_node.queue_free()
		, CONNECT_ONE_SHOT)
	, CONNECT_ONE_SHOT)

var item_data: Dictionary = {}
var owner_player: Node3D = null

var _orb_pivot: Node3D = null
var _label: Label3D = null
var _beam_mesh: MeshInstance3D = null
var _aura_rings: Array[MeshInstance3D] = []

var _age: float = 0.0
var _pop_elapsed: float = 0.0
var _pop_duration: float = 0.34
var _pop_start: Vector3 = Vector3.ZERO
var _pop_target: Vector3 = Vector3.ZERO
var _pop_peak_y: float = 1.65

var _is_picking_up: bool = false
var _pickup_elapsed: float = 0.0
var _pickup_duration: float = 0.38
var _pickup_start: Vector3 = Vector3.ZERO
var _pickup_ctrl_offset: Vector3 = Vector3.ZERO
var _pickup_retry_cd: float = 0.0

static func spawn_drop(parent_node: Node, origin_pos: Vector3, data: Dictionary, player_ref: Node3D = null, drop_index: int = 0) -> LootDrop3D:
	if not is_instance_valid(parent_node):
		return null
	var drop := LootDrop3D.new()
	drop.item_data = VatPham.normalize_equipment_item(data)
	drop.owner_player = player_ref
	var angle: float = randf() * TAU + float(drop_index) * 1.25
	var dist: float = randf_range(0.75, 1.85)
	drop._pop_start = origin_pos + Vector3(0.0, 0.85, 0.0)
	drop._pop_target = Vector3(origin_pos.x + cos(angle) * dist, origin_pos.y + randf_range(0.75, 1.35), origin_pos.z + sin(angle) * dist)
	drop._pop_peak_y = origin_pos.y + randf_range(1.60, 2.30)
	drop._pop_duration = 0.30 + float(drop_index % 4) * 0.05
	drop._pickup_ctrl_offset = Vector3(cos(angle) * 0.85, randf_range(0.9, 1.6), sin(angle) * 0.85)
	parent_node.add_child(drop)
	drop.global_position = drop._pop_start
	return drop

func _ready() -> void:
	add_to_group("loot_drops")
	_build_visuals()

func _get_quality_tier_index() -> int:
	var q: String = str(item_data.get("quality", "Hạ phẩm"))
	match q:
		"Thánh Khí": return 7
		"Tiên Thiên Linh Bảo": return 6
		"Hậu Thiên Linh Bảo": return 5
		"Tiên phẩm": return 4
		"Cực phẩm": return 3
		"Thượng phẩm": return 2
		"Trung phẩm": return 1
		_: return 0

func _get_quality_color() -> Color:
	var q: String = str(item_data.get("quality", "Hạ phẩm"))
	match q:
		"Thánh Khí": return Color(1.0, 0.25, 0.25)
		"Tiên Thiên Linh Bảo": return Color(1.0, 0.55, 0.15)
		"Hậu Thiên Linh Bảo": return Color(1.0, 0.85, 0.20)
		"Tiên phẩm": return Color(0.85, 0.35, 1.0)
		"Cực phẩm": return Color(0.28, 0.78, 1.0)
		"Thượng phẩm": return Color(0.32, 0.96, 0.52)
		"Trung phẩm": return Color(0.75, 0.92, 1.0)
		_: return Color(0.92, 0.92, 0.92)

func _build_visuals() -> void:
	var q_col: Color = _get_quality_color()
	var tier_idx: int = _get_quality_tier_index()

	_orb_pivot = Node3D.new()
	_orb_pivot.name = "SpiritOrbPivot"
	add_child(_orb_pivot)

	# Lõi sáng trắng tinh khiết
	var core_mi := MeshInstance3D.new()
	core_mi.mesh = _get_shared_core_mesh(tier_idx)
	core_mi.material_override = _get_shared_core_mat()
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb_pivot.add_child(core_mi)

	# Quầng đóm sáng màu phẩm chất phát quang cộng hưởng
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.mesh = _get_shared_beam_mesh(tier_idx)
	_beam_mesh.material_override = _get_shared_beam_mat(tier_idx, q_col)
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb_pivot.add_child(_beam_mesh)

	# Vòng tiên quang xoay cho vật phẩm cao phẩm (Tiên phẩm+: 1 vòng | Tiên Thiên / Thánh Khí: 2 vòng)
	var aura_count: int = 2 if tier_idx >= 6 else (1 if tier_idx >= 4 else 0)
	for ai in range(aura_count):
		var a_mi := MeshInstance3D.new()
		a_mi.mesh = _get_shared_aura_mesh(ai)
		a_mi.rotation_degrees = Vector3(58.0 if ai == 0 else -58.0, 0.0, 22.0 if ai == 0 else -22.0)
		a_mi.material_override = _get_shared_aura_mat(tier_idx, q_col)
		a_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orb_pivot.add_child(a_mi)
		_aura_rings.append(a_mi)

	# Nhãn tên vật phẩm gọn sắc nét phía trên đóm sáng
	_label = Label3D.new()
	var qty: int = maxi(1, int(item_data.get("count", item_data.get("quantity", 1))))
	var nm: String = _ltx(str(item_data.get("name", "Vật Phẩm")))
	_label.text = ("%s x%d" % [nm, qty]) if qty > 1 else nm
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 18
	_label.pixel_size = 0.0068
	_label.modulate = q_col
	_label.outline_size = 4
	_label.outline_modulate = Color(0.03, 0.04, 0.07, 0.92)
	_label.position = Vector3(0.0, 0.42, 0.0)
	add_child(_label)

func _process(delta: float) -> void:
	_age += delta
	if _age >= DESPAWN_TIME and not _is_picking_up:
		queue_free()
		return

	# Nhịp thở nhẹ của đóm sáng + xoay vòng tiên quang
	if _orb_pivot:
		var pulse: float = 1.0 + sin(_age * 9.0) * 0.14
		_orb_pivot.scale = Vector3.ONE * pulse
	for ai in range(_aura_rings.size()):
		var ring_node: MeshInstance3D = _aura_rings[ai]
		if is_instance_valid(ring_node):
			ring_node.rotate_y(delta * (4.2 if ai == 0 else -3.6))

	# Giai đoạn 1: Bung nhẹ từ thân quái thành vòng cung đóm sáng
	if _pop_elapsed < _pop_duration:
		_pop_elapsed = minf(_pop_elapsed + delta, _pop_duration)
		var t: float = _pop_elapsed / _pop_duration
		var xz: Vector3 = _pop_start.lerp(_pop_target, t)
		var arc_y: float = lerpf(_pop_start.y, _pop_target.y, t) + sin(t * PI) * (_pop_peak_y - _pop_target.y)
		global_position = Vector3(xz.x, arc_y, xz.z)
		if _pop_elapsed >= _pop_duration:
			# Sau khi bung lên không trung -> tự động bay thẳng về người chơi vào kho đồ!
			_is_picking_up = true
			_pickup_elapsed = 0.0
			_pickup_start = global_position
		return

	# Giai đoạn 2: Bay cong mượt (Quadratic Bezier) thẳng vào người chơi & nạp vào kho đồ
	if _is_picking_up:
		var target_p: Node3D = _resolve_player()
		if not is_instance_valid(target_p):
			_finish_pickup(null)
			return
		_pickup_elapsed += delta
		var pt: float = clampf(_pickup_elapsed / _pickup_duration, 0.0, 1.0)
		var ease_t: float = pt * pt
		var dest: Vector3 = target_p.global_position + Vector3(0.0, 1.05, 0.0)
		var mid: Vector3 = (_pickup_start + dest) * 0.5 + _pickup_ctrl_offset * (1.0 - pt)
		var p1: Vector3 = _pickup_start.lerp(mid, ease_t)
		var p2: Vector3 = mid.lerp(dest, ease_t)
		global_position = p1.lerp(p2, ease_t)
		scale = Vector3.ONE * lerpf(1.0, 0.30, ease_t)
		if pt >= 1.0:
			_finish_pickup(target_p)
		return

	# Trường hợp hiếm khi túi đầy & không chuyển sang kho đấu giá được -> lơ lửng chờ thử bay lại sau 2s
	if _pickup_retry_cd > 0.0:
		_pickup_retry_cd = maxf(0.0, _pickup_retry_cd - delta)
		if _pickup_retry_cd <= 0.0:
			_is_picking_up = true
			_pickup_elapsed = 0.0
			_pickup_start = global_position

func _resolve_player() -> Node3D:
	if is_instance_valid(owner_player):
		return owner_player
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		owner_player = players[0]
		return owner_player
	return null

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

func _finish_pickup(p: Node3D) -> void:
	var added: bool = false
	if is_instance_valid(p) and p.has_method("collect_item"):
		added = bool(p.call("collect_item", item_data))
	else:
		var scene := get_tree().current_scene
		if scene:
			var ui = scene.get_node_or_null("CharacterUI")
			if ui and ui.has_method("add_item"):
				added = bool(ui.call("add_item", item_data))
		if not added:
			added = bool(Global.add_item_to_inventory(item_data))

	var nm: String = _ltx(str(item_data.get("name", "Vật Phẩm")))
	if not added:
		# Bảo vệ chống mất đồ khi túi đầy 49/49: gửi sang Kho Chờ Đấu Giá nếu có, ngược lại giữ đóm sáng chờ
		var am := get_node_or_null("/root/AuctionManager")
		if am and am.has_method("_queue_pending_item") and not Global.player_name.is_empty():
			am.call("_queue_pending_item", Global.player_name, item_data)
			am.call("save_auction_data")
			if is_instance_valid(p) and p.has_method("show_floating_text"):
				p.call("show_floating_text", p.global_position + Vector3(0.0, 2.2, 0.0), _lt("LOOT_FULL_TO_AUCTION", [nm]), Color(1.0, 0.85, 0.35))
			GameSFX.play("coin", -4.0)
			queue_free()
			return
		_is_picking_up = false
		_pickup_retry_cd = 2.0
		global_position = _pickup_start
		scale = Vector3.ONE
		if is_instance_valid(p) and p.has_method("show_floating_text"):
			p.call("show_floating_text", p.global_position + Vector3(0.0, 2.2, 0.0), _lt("LOOT_FULL_CANT_PICK", [nm]), Color(1.0, 0.42, 0.32))
		return

	if is_instance_valid(p) and p.has_method("show_floating_text"):
		var qty: int = maxi(1, int(item_data.get("count", item_data.get("quantity", 1))))
		var txt: String = ("+%d %s" % [qty, nm]) if qty > 1 else ("+1 " + nm)
		p.call("show_floating_text", p.global_position + Vector3(0.0, 2.2, 0.0), txt, _get_quality_color())

	var itype: String = str(item_data.get("type", ""))
	if is_instance_valid(p) and p.has_method("save_data_to_global"):
		var is_rare_drop: bool = (itype in VatPham.WORN_EQUIP_SLOTS) or (itype in ["Công Pháp", "Trận Bàn", "Nguyên Liệu Boss", "Tinh Huyết Boss"])
		if is_rare_drop:
			p.call("save_data_to_global", true)

	GameSFX.play("coin", -3.0)
	queue_free()
