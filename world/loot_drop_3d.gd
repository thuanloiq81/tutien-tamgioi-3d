extends Node3D
class_name LootDrop3D

## Vật phẩm 3D rơi ra mặt đất khi tiêu diệt quái/Boss.
## Tự nạp mô hình .glb tương ứng trong res://assets_3d/items/,
## có cột sáng theo phẩm chất, hiệu ứng nhảy bung ra đất, xoay nổi và tự hút vào người chơi khi lại gần.

const MODEL_PATHS: Dictionary = {
	"Linh Thạch": "res://assets_3d/items/linh_thach.glb",
	"Đan Dược": "res://assets_3d/items/binh_dan_duoc.glb",
	"Linh Đan": "res://assets_3d/items/dan_duoc.glb",
	"Khoáng Thạch": "res://assets_3d/items/khoang_thach.glb",
	"Thảo Dược": "res://assets_3d/items/thao_duoc.glb",
	"Pháp Bảo": "res://assets_3d/thanh_van_kiem.glb",
	"Phụ Kiện": "res://assets_3d/items/ngoc_boi.glb",
	"Trận Bàn": "res://assets_3d/items/tran_ban.glb",
	"Công Pháp": "res://assets_3d/items/ngoc_gian.glb",
	"Tâm Pháp": "res://assets_3d/items/ngoc_gian.glb",
	"Nguyên Liệu Boss": "res://assets_3d/items/noi_dan_boss.glb",
	"Tinh Huyết Boss": "res://assets_3d/items/tinh_huyet_boss.glb",
	"Y Phục": "res://assets_3d/equipment/y_phuc_giap_nang_nam.glb",
	"Nón Mão": "res://assets_3d/equipment/non_mao_giap_nang_nam.glb",
	"Giày": "res://assets_3d/equipment/giay_giap_nang_nam.glb",
}

const DEFAULT_MODEL_PATH: String = "res://assets_3d/items/ruong_bau.glb"
const PICKUP_RADIUS: float = 2.6
const AUTO_BATTLE_PICKUP_RADIUS: float = 4.2
const DESPAWN_TIME: float = 60.0

static var _scene_cache: Dictionary = {}
static var _shared_beam_meshes: Dictionary = {}
static var _shared_beam_mats: Dictionary = {}
static var _shared_ring_mesh: TorusMesh = null
static var _shared_ring_mats: Dictionary = {}
static var _shared_aura_meshes: Dictionary = {}
static var _shared_aura_mats: Dictionary = {}
static var _prewarmed: bool = false

static func _get_cached_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		_scene_cache[path] = null
		return null
	var res = load(path)
	var ps := res as PackedScene
	_scene_cache[path] = ps
	return ps

static func _get_shared_beam_mesh(tier_idx: int) -> CylinderMesh:
	if _shared_beam_meshes.has(tier_idx):
		return _shared_beam_meshes[tier_idx]
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035 + float(tier_idx) * 0.008
	cyl.bottom_radius = 0.12 + float(tier_idx) * 0.014
	cyl.height = 1.25 + float(tier_idx) * 0.16
	_shared_beam_meshes[tier_idx] = cyl
	return cyl

static func _get_shared_beam_mat(tier_idx: int, q_col: Color) -> StandardMaterial3D:
	if _shared_beam_mats.has(tier_idx):
		return _shared_beam_mats[tier_idx]
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(q_col.r, q_col.g, q_col.b, 0.16 + float(tier_idx) * 0.028)
	bmat.emission_enabled = true
	bmat.emission = q_col
	bmat.emission_energy_multiplier = 1.1 + float(tier_idx) * 0.28
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shared_beam_mats[tier_idx] = bmat
	return bmat

static func _get_shared_ring_mesh() -> TorusMesh:
	if _shared_ring_mesh == null:
		_shared_ring_mesh = TorusMesh.new()
		_shared_ring_mesh.inner_radius = 0.16
		_shared_ring_mesh.outer_radius = 0.21
	return _shared_ring_mesh

static func _get_shared_ring_mat(tier_idx: int, q_col: Color) -> StandardMaterial3D:
	if _shared_ring_mats.has(tier_idx):
		return _shared_ring_mats[tier_idx]
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(q_col.r, q_col.g, q_col.b, 0.75)
	rmat.emission_enabled = true
	rmat.emission = q_col
	rmat.emission_energy_multiplier = 2.0
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_ring_mats[tier_idx] = rmat
	return rmat

static func _get_shared_aura_mesh(ai: int) -> TorusMesh:
	if _shared_aura_meshes.has(ai):
		return _shared_aura_meshes[ai]
	var a_tor := TorusMesh.new()
	a_tor.inner_radius = 0.22 + float(ai) * 0.045
	a_tor.outer_radius = 0.245 + float(ai) * 0.045
	_shared_aura_meshes[ai] = a_tor
	return a_tor

static func _get_shared_aura_mat(tier_idx: int, q_col: Color) -> StandardMaterial3D:
	if _shared_aura_mats.has(tier_idx):
		return _shared_aura_mats[tier_idx]
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(q_col.r, q_col.g, q_col.b, 0.85)
	amat.emission_enabled = true
	amat.emission = q_col
	amat.emission_energy_multiplier = 2.6 + float(tier_idx) * 0.25
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_aura_mats[tier_idx] = amat
	return amat

## Làm ấm trước (rải đều theo từng nhịp nhỏ sau khi vào map) để lần giết quái đầu tiên KHÔNG bị đứng hình nạp GLB/shader!
static func prewarm_common(tree_root: Node) -> void:
	if _prewarmed or tree_root == null or not tree_root.is_inside_tree():
		return
	_prewarmed = true
	var tree := tree_root.get_tree()
	if tree == null:
		return
	var common_paths: Array[String] = [
		"res://assets_3d/items/linh_thach.glb",
		"res://assets_3d/items/thao_duoc.glb",
		"res://assets_3d/items/khoang_thanh_dong.glb",
		"res://assets_3d/items/thao_linh_chi.glb",
		"res://assets_3d/items/khoang_thach.glb",
		"res://assets_3d/items/ruong_bau.glb",
	]
	# Bước 1: làm ấm pipeline GPU cho cột sáng, vòng sáng, Label3D & GLB rơi đầu tiên
	var root_ref: WeakRef = weakref(tree_root)
	tree.create_timer(0.18).timeout.connect(func():
		var r_node: Node = root_ref.get_ref() as Node
		if not is_instance_valid(r_node) or not r_node.is_inside_tree():
			return
		var holder := Node3D.new()
		holder.name = "LootPrewarmDummy"
		holder.position = Vector3(0.0, 0.8, 0.0)
		holder.scale = Vector3(0.001, 0.001, 0.001)
		var b_mi := MeshInstance3D.new()
		b_mi.mesh = _get_shared_beam_mesh(0)
		b_mi.material_override = _get_shared_beam_mat(0, Color(0.92, 0.92, 0.92))
		b_mi.extra_cull_margin = 100.0
		holder.add_child(b_mi)
		var r_mi := MeshInstance3D.new()
		r_mi.mesh = _get_shared_ring_mesh()
		r_mi.material_override = _get_shared_ring_mat(0, Color(0.92, 0.92, 0.92))
		r_mi.extra_cull_margin = 100.0
		holder.add_child(r_mi)
		var lbl := Label3D.new()
		lbl.text = "Hạ phẩm Linh Thạch x1"
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 20
		lbl.pixel_size = 0.0075
		lbl.outline_size = 5
		lbl.extra_cull_margin = 100.0
		holder.add_child(lbl)
		var ps0 := _get_cached_scene(common_paths[0])
		if ps0:
			var inst0 := ps0.instantiate()
			if inst0 is Node3D:
				holder.add_child(inst0)
		r_node.add_child(holder)
		var holder_ref: WeakRef = weakref(holder)
		r_node.get_tree().create_timer(0.12).timeout.connect(func():
			var h_node: Node = holder_ref.get_ref() as Node
			if is_instance_valid(h_node):
				h_node.queue_free()
		, CONNECT_ONE_SHOT)
	, CONNECT_ONE_SHOT)
	# Bước 2..N: rải cache các GLB nguyên liệu thường gặp (mỗi 0.18s một mẫu, không khựng frame)
	for i in range(1, common_paths.size()):
		var p_idx: int = i
		tree.create_timer(0.32 + float(p_idx - 1) * 0.16).timeout.connect(func():
			_get_cached_scene(common_paths[p_idx])
		, CONNECT_ONE_SHOT)

var item_data: Dictionary = {}
var owner_player: Node3D = null

var _model_pivot: Node3D = null
var _label: Label3D = null
var _beam_mesh: MeshInstance3D = null
var _aura_rings: Array[MeshInstance3D] = []

var _age: float = 0.0
var _pop_elapsed: float = 0.0
var _pop_duration: float = 0.42
var _pop_start: Vector3 = Vector3.ZERO
var _pop_target: Vector3 = Vector3.ZERO
var _pop_peak_y: float = 1.4

var _is_picking_up: bool = false
var _pickup_elapsed: float = 0.0
var _pickup_start: Vector3 = Vector3.ZERO
var _pickup_retry_cd: float = 0.0

static func spawn_drop(parent_node: Node, origin_pos: Vector3, data: Dictionary, player_ref: Node3D = null, drop_index: int = 0) -> LootDrop3D:
	if not is_instance_valid(parent_node):
		return null
	var drop := LootDrop3D.new()
	drop.item_data = VatPham.normalize_equipment_item(data)
	drop.owner_player = player_ref
	var angle: float = randf() * TAU + float(drop_index) * 1.15
	var dist: float = randf_range(0.85, 2.15)
	drop._pop_start = origin_pos + Vector3(0.0, 0.75, 0.0)
	drop._pop_target = Vector3(origin_pos.x + cos(angle) * dist, origin_pos.y + 0.05, origin_pos.z + sin(angle) * dist)
	drop._pop_peak_y = origin_pos.y + randf_range(1.25, 1.95)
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

func _get_model_path() -> String:
	var item_type: String = str(item_data.get("type", ""))
	if item_type in VatPham.WORN_EQUIP_SLOTS:
		var vis := VatPham.resolve_equipment_visual(item_data)
		var p := str(vis.get("glb_path", ""))
		if not p.is_empty():
			return p
	return "res://assets_3d/items/%s.glb" % VatPham.resolve_item_asset_id(item_data)

func _compute_local_aabb(node: Node, root_xform_inv: Transform3D) -> AABB:
	var combined := AABB()
	var has_any := false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				var m_aabb := mi.mesh.get_aabb()
				var rel_xf := root_xform_inv * mi.transform
				var p_node := mi.get_parent()
				while is_instance_valid(p_node) and p_node != node and p_node is Node3D:
					rel_xf = (p_node as Node3D).transform * rel_xf
					p_node = p_node.get_parent()
				var corners: Array[Vector3] = [
					m_aabb.position,
					m_aabb.position + Vector3(m_aabb.size.x, 0, 0),
					m_aabb.position + Vector3(0, m_aabb.size.y, 0),
					m_aabb.position + Vector3(0, 0, m_aabb.size.z),
					m_aabb.position + Vector3(m_aabb.size.x, m_aabb.size.y, 0),
					m_aabb.position + Vector3(m_aabb.size.x, 0, m_aabb.size.z),
					m_aabb.position + Vector3(0, m_aabb.size.y, m_aabb.size.z),
					m_aabb.position + m_aabb.size,
				]
				for c_pt in corners:
					var tp := rel_xf * c_pt
					if not has_any:
						combined = AABB(tp, Vector3.ZERO)
						has_any = true
					else:
						combined = combined.expand(tp)
		for ch in cur.get_children():
			stack.append(ch)
	return combined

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

	_model_pivot = Node3D.new()
	_model_pivot.name = "ModelPivot"
	add_child(_model_pivot)

	var item_type: String = str(item_data.get("type", ""))
	var is_worn_slot: bool = (item_type in VatPham.WORN_EQUIP_SLOTS)
	var vis_info: Dictionary = VatPham.resolve_equipment_visual(item_data) if is_worn_slot else {}

	var path: String = _get_model_path()
	var loaded: Node3D = null
	var ps := _get_cached_scene(path)
	if ps != null:
		var inst = ps.instantiate()
		if inst is Node3D:
			loaded = inst
	if loaded == null:
		var fb_ps := _get_cached_scene(DEFAULT_MODEL_PATH)
		if fb_ps != null:
			loaded = fb_ps.instantiate() as Node3D

	var tier_idx: int = _get_quality_tier_index()
	if loaded:
		if is_worn_slot and not vis_info.is_empty():
			# Áp dụng đúng hệ phối màu 3 tầng chuẩn (RGB Mask / Named Material + Phẩm chất + Cường hóa)
			var drop_prof := EquipmentColorSystem.resolve_color_profile(item_data)
			EquipmentVisual3D.apply_variant_material(loaded, drop_prof)
			var aabb := _compute_local_aabb(loaded, Transform3D.IDENTITY)
			var max_dim: float = maxf(0.10, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
			var target_span: float = (0.58 if item_type == "Pháp Bảo" else (0.54 if item_type == "Y Phục" else 0.42)) + float(tier_idx) * 0.015
			var sc: float = target_span / max_dim
			var drop_wrap := Node3D.new()
			drop_wrap.name = "CenteredDropWrap"
			loaded.scale = Vector3.ONE * sc
			loaded.position = -aabb.get_center() * sc + Vector3(0.0, target_span * 0.45, 0.0)
			if item_type == "Pháp Bảo":
				drop_wrap.rotation_degrees = Vector3(0.0, 0.0, 32.0)
			drop_wrap.add_child(loaded)
			_model_pivot.add_child(drop_wrap)
		else:
			var sc2: float = 0.35 + float(tier_idx) * 0.019
			loaded.scale = Vector3.ONE * sc2
			_model_pivot.add_child(loaded)
		# Vật phẩm rơi đất có cột sáng/vòng phát sáng riêng -> tắt đổ bóng để tránh tốn shadow draw call khi rớt nhiều đồ
		for l_mi in loaded.find_children("*", "MeshInstance3D", true, false):
			var lm := l_mi as MeshInstance3D
			if lm:
				lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lm.visibility_range_end = 42.0

	# Cột sáng phẩm chất (dùng chung mesh & material theo tier để tránh compile shader/cấp phát lại)
	var beam_h: float = 1.25 + float(tier_idx) * 0.16
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.mesh = _get_shared_beam_mesh(tier_idx)
	_beam_mesh.position = Vector3(0.0, beam_h * 0.5, 0.0)
	_beam_mesh.material_override = _get_shared_beam_mat(tier_idx, q_col)
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_mesh)

	# Vòng tiên quang 3D xoay quanh vật phẩm (Tiên phẩm+: 1 vòng | Tiên Thiên / Thánh Khí: 2 vòng đan chéo)
	var aura_count: int = 2 if tier_idx >= 6 else (1 if tier_idx >= 4 else 0)
	for ai in range(aura_count):
		var a_mi := MeshInstance3D.new()
		a_mi.mesh = _get_shared_aura_mesh(ai)
		a_mi.position = Vector3(0.0, 0.30, 0.0)
		a_mi.rotation_degrees = Vector3(58.0 if ai == 0 else -58.0, 0.0, 22.0 if ai == 0 else -22.0)
		a_mi.material_override = _get_shared_aura_mat(tier_idx, q_col)
		a_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(a_mi)
		_aura_rings.append(a_mi)

	# Vòng sáng dưới đất
	var ring_mi := MeshInstance3D.new()
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_mi.mesh = _get_shared_ring_mesh()
	ring_mi.position = Vector3(0.0, 0.03, 0.0)
	ring_mi.material_override = _get_shared_ring_mat(tier_idx, q_col)
	add_child(ring_mi)

	# Tên vật phẩm nổi
	_label = Label3D.new()
	var qty: int = maxi(1, int(item_data.get("count", item_data.get("quantity", 1))))
	var nm: String = str(item_data.get("name", "Vật Phẩm"))
	_label.text = ("%s x%d" % [nm, qty]) if qty > 1 else nm
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 20
	_label.pixel_size = 0.0075
	_label.modulate = q_col
	_label.outline_size = 5
	_label.outline_modulate = Color(0.04, 0.04, 0.08, 0.92)
	_label.position = Vector3(0.0, 0.78, 0.0)
	add_child(_label)

func _process(delta: float) -> void:
	_age += delta
	if _age >= DESPAWN_TIME and not _is_picking_up:
		queue_free()
		return

	# Giai đoạn 1: Nhảy vòng cung từ quái ra đất
	if _pop_elapsed < _pop_duration:
		_pop_elapsed = minf(_pop_elapsed + delta, _pop_duration)
		var t: float = _pop_elapsed / _pop_duration
		var xz: Vector3 = _pop_start.lerp(_pop_target, t)
		var arc_y: float = lerpf(_pop_start.y, _pop_target.y, t) + sin(t * PI) * (_pop_peak_y - _pop_target.y)
		global_position = Vector3(xz.x, arc_y, xz.z)
		if _model_pivot:
			_model_pivot.rotate_y(delta * 5.0)
		return

	# Giai đoạn 2: Đang bay hút vào người chơi
	if _is_picking_up:
		var target_p: Node3D = _resolve_player()
		if not is_instance_valid(target_p):
			_finish_pickup(null)
			return
		_pickup_elapsed += delta
		var pt: float = clampf(_pickup_elapsed / 0.22, 0.0, 1.0)
		global_position = _pickup_start.lerp(target_p.global_position + Vector3(0.0, 1.0, 0.0), pt * pt)
		scale = Vector3.ONE * lerpf(1.0, 0.25, pt)
		if pt >= 1.0:
			_finish_pickup(target_p)
		return

	# Giai đoạn 3: Nằm trên đất, xoay nhẹ & chờ người chơi lại gần lụm
	if _model_pivot:
		_model_pivot.rotate_y(delta * 1.8)
		_model_pivot.position.y = 0.16 + sin(_age * 3.2) * 0.08
	for ai in range(_aura_rings.size()):
		var ring_node: MeshInstance3D = _aura_rings[ai]
		if is_instance_valid(ring_node):
			ring_node.rotate_y(delta * (2.6 if ai == 0 else -2.2))

	if _pickup_retry_cd > 0.0:
		_pickup_retry_cd = maxf(0.0, _pickup_retry_cd - delta)
		return

	var p: Node3D = _resolve_player()
	if is_instance_valid(p):
		var radius: float = AUTO_BATTLE_PICKUP_RADIUS if (p.get("auto_battle_enabled") == true) else PICKUP_RADIUS
		var d_sq: float = global_position.distance_squared_to(p.global_position)
		if d_sq <= radius * radius:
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
		# Bảo vệ chống mất đồ khi túi đầy 49/49: gửi sang Kho Chờ Đấu Giá nếu có, ngược lại giữ nguyên vật phẩm trên đất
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
