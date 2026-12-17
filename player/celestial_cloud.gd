@tool
extends Node3D
class_name CelestialCloudMount

# ==============================================================================
# NGỰ KHÍ PHI HÀNH — KHÍ LINH BẢN MỆNH DƯỚI CHÂN KHI BAY
# - Thay thế hoàn toàn đám mây dưới chân bằng Vũ Khí Bản Mệnh (Kiếm / Phất Trần /
#   Thần Côn / Thần Búa) phóng đại, đặt nằm ngang dưới chân, phát sáng linh khí!
# - Dùng chung cho cả Player3D & RemotePlayer3D -> Đồng bộ 100% Online!
# ==============================================================================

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

@onready var cloud_mesh_root: Node3D = get_node_or_null("MeshRoot")
@onready var particles: GPUParticles3D = get_node_or_null("CloudTrail")
@onready var sparkles: GPUParticles3D = get_node_or_null("SpiritSparkles")

var _weapon_spirit_root: Node3D = null
var _weapon_aura_ring: MeshInstance3D = null
var _weapon_aura_mat: StandardMaterial3D = null
var active_weapon_base: String = ""
var _current_realm_col: Color = Color(0.45, 0.92, 1.0)

var time: float = 0.0
var target_tilt: float = 0.0

static var _weapon_scene_cache: Dictionary = {}

func _ready() -> void:
	visible = is_flying
	# Ẩn hoàn toàn đám mây cũ dưới chân -> thay bằng Khí Linh Vũ Khí Bản Mệnh!
	if is_instance_valid(cloud_mesh_root):
		cloud_mesh_root.visible = false
	var is_mob: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if particles:
		if is_mob:
			particles.amount = 10
		particles.emitting = is_flying
	if sparkles:
		if is_mob:
			sparkles.amount = 7
		sparkles.emitting = is_flying
	if not Engine.is_editor_hint():
		var init_cls: String = "Kiếm Tu"
		var g := get_node_or_null("/root/Global")
		if g and ("selected_class" in g):
			init_cls = str(g.get("selected_class"))
		set_weapon_spirit_for_class(init_cls, _current_realm_col)

func _ensure_weapon_spirit_root() -> void:
	if is_instance_valid(_weapon_spirit_root):
		return
	_weapon_spirit_root = Node3D.new()
	_weapon_spirit_root.name = "WeaponSpiritFlightRoot"
	_weapon_spirit_root.position = Vector3(0.0, -0.14, 0.0)
	add_child(_weapon_spirit_root)

	# Vòng linh khí mỏng phát sáng quanh vũ khí bản mệnh dưới chân (0 đèn động — 60 FPS Mobile)
	_weapon_aura_ring = MeshInstance3D.new()
	_weapon_aura_ring.name = "WeaponSpiritAuraRing"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.74
	ring.outer_radius = 0.84
	ring.rings = 16
	ring.ring_segments = 8
	_weapon_aura_ring.mesh = ring
	_weapon_aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon_aura_ring.scale = Vector3(0.72, 0.25, 1.38)
	_weapon_aura_ring.position = Vector3(0.0, -0.04, 0.0)
	_weapon_aura_mat = StandardMaterial3D.new()
	_weapon_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_weapon_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_weapon_aura_mat.albedo_color = Color(_current_realm_col.r, _current_realm_col.g, _current_realm_col.b, 0.42)
	_weapon_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_weapon_aura_ring.material_override = _weapon_aura_mat
	_weapon_spirit_root.add_child(_weapon_aura_ring)

func _strip_weapon_shadows_and_colliders(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for c in node.get_children():
		_strip_weapon_shadows_and_colliders(c)

func set_weapon_spirit_for_class(player_class: String, realm_color: Color = Color(-1, -1, -1)) -> void:
	if realm_color.r >= 0.0:
		_current_realm_col = realm_color
	var wb: String = VatPham.get_default_weapon_base_for_class(player_class)
	if is_instance_valid(cloud_mesh_root):
		cloud_mesh_root.visible = false
	_ensure_weapon_spirit_root()

	if wb != active_weapon_base or _weapon_spirit_root.get_node_or_null("FlightWeaponVisual") == null:
		active_weapon_base = wb
		var old_vis := _weapon_spirit_root.get_node_or_null("FlightWeaponVisual")
		if is_instance_valid(old_vis):
			old_vis.queue_free()

		var holder := Node3D.new()
		holder.name = "FlightWeaponVisual"
		_weapon_spirit_root.add_child(holder)

		var sc_path: String = str(VatPham.PHAP_BAO_WEAPON_SCENES.get(wb, "res://player/thanh_van_kiem_weapon.tscn"))
		var packed: PackedScene = _weapon_scene_cache.get(sc_path, null) as PackedScene
		if packed == null and ResourceLoader.exists(sc_path):
			packed = load(sc_path) as PackedScene
			if packed != null:
				_weapon_scene_cache[sc_path] = packed

		if packed != null:
			var w_inst := packed.instantiate() as Node3D
			if w_inst:
				_strip_weapon_shadows_and_colliders(w_inst)
				# Xoay vũ khí nằm ngang hướng mũi (+Y của GLB) thẳng về phía trước mặt nhân vật (+Z) và căn thân giữa dưới bàn chân!
				match wb:
					"Thanh Vân Kiếm":
						w_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
						w_inst.scale = Vector3(1.55, 1.85, 1.55)
						w_inst.position = Vector3(0.0, 0.02, -0.55)
					"Phất Trần":
						w_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
						w_inst.scale = Vector3(1.50, 1.75, 1.50)
						w_inst.position = Vector3(0.0, 0.02, -0.50)
					"Thần Côn":
						w_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
						w_inst.scale = Vector3(1.45, 1.70, 1.45)
						w_inst.position = Vector3(0.0, 0.02, -0.45)
					"Thần Búa":
						w_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
						w_inst.scale = Vector3(1.38, 1.58, 1.38)
						w_inst.position = Vector3(0.0, 0.02, -0.52)
					_:
						w_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
						w_inst.scale = Vector3(1.50, 1.75, 1.50)
						w_inst.position = Vector3(0.0, 0.02, -0.50)
				holder.add_child(w_inst)
		else:
			# Fallback thanh phi kiếm linh quang (nếu chạy headless không tải scene)
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.28, 0.06, 2.25)
			blade.mesh = bm
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := StandardMaterial3D.new()
			mat.albedo_color = _current_realm_col
			mat.emission_enabled = true
			mat.emission = _current_realm_col
			mat.emission_energy_multiplier = 1.2
			blade.material_override = mat
			holder.add_child(blade)

	_apply_weapon_aura_color(_current_realm_col)

func _apply_weapon_aura_color(col: Color) -> void:
	if is_instance_valid(_weapon_aura_mat):
		_weapon_aura_mat.albedo_color = Color(
			clampf(col.r * 1.05, 0.35, 1.0),
			clampf(col.g * 1.08, 0.45, 1.0),
			clampf(col.b * 1.12, 0.55, 1.0),
			0.44
		)

func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	if is_instance_valid(_weapon_spirit_root):
		_weapon_spirit_root.position.y = -0.14 + sin(time * 3.1) * 0.045
		_weapon_spirit_root.rotation.z = lerp_angle(_weapon_spirit_root.rotation.z, target_tilt, delta * 6.5)
		_weapon_spirit_root.rotation.y = sin(time * 1.3) * 0.035
	if is_instance_valid(_weapon_aura_ring):
		_weapon_aura_ring.rotation.y += delta * 0.9

func set_motion_tilt(horizontal_turn: float) -> void:
	target_tilt = clampf(horizontal_turn * -0.25, -0.35, 0.35)

func set_realm_color(col: Color) -> void:
	_current_realm_col = col
	_apply_weapon_aura_color(col)
