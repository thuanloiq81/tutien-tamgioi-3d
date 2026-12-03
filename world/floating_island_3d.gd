@tool
extends Node3D
class_name FloatingIsland3D

@export_enum("Trung Tâm", "Đồng Bằng", "Rừng Rậm", "Sa Mạc", "Đầm Lầy", "Boss") var biome_type: String = "Trung Tâm":
	set(val):
		biome_type = val
		_apply_biome()

const BIOME_SETTINGS: Dictionary = {
	"Trung Tâm": {
		"ground": Color(0.35, 0.64, 0.35, 1.0),
		"rock": Color(1.0, 1.0, 1.0, 1.0),
		"crystal": Color(0.2, 0.85, 0.95, 1.0),
		"roughness": 0.85
	},
	"Đồng Bằng": {
		"ground": Color(0.48, 0.72, 0.30, 1.0),   # Cỏ non vàng xanh tươi sáng đồng bộ cum_dong_bang
		"rock": Color(1.02, 1.0, 0.95, 1.0),
		"crystal": Color(0.25, 0.85, 0.85, 1.0),
		"roughness": 0.85
	},
	"Rừng Rậm": {
		"ground": Color(0.19, 0.44, 0.22, 1.0),   # Đất rêu xanh sẫm đồng bộ cây tùng cum_rung_ram
		"rock": Color(0.85, 0.90, 0.85, 1.0),
		"crystal": Color(0.15, 0.95, 0.65, 1.0),
		"roughness": 0.88
	},
	"Sa Mạc": {
		"ground": Color(0.88, 0.68, 0.38, 1.0),   # Cát sa mạc vàng kim đồng bộ sa thạch cum_sa_mac
		"rock": Color(1.08, 0.82, 0.58, 1.0),     # Vách đá sa thạch phong hóa ngả cam
		"crystal": Color(1.0, 0.68, 0.15, 1.0),   # Tinh thể hoàng ngọc / hổ phách
		"roughness": 0.92
	},
	"Đầm Lầy": {
		"ground": Color(0.32, 0.24, 0.36, 1.0),   # Bùn tử khí tím u tối đồng bộ cụm đầm lầy cum_dam_lay
		"rock": Color(0.68, 0.60, 0.74, 1.0),     # Vách đá nhiễm tử khí xám tím
		"crystal": Color(0.40, 0.95, 0.60, 1.0),   # Tinh thể lân tinh xanh ma quái
		"roughness": 0.80
	},
	"Boss": {
		"ground": Color(0.25, 0.17, 0.22, 1.0),   # Tro tàn hắc thạch / huyết sát đài
		"rock": Color(0.55, 0.48, 0.52, 1.0),     # Hắc nham ma giới
		"crystal": Color(0.95, 0.18, 0.18, 1.0),   # Tinh thể huyết tinh đỏ rực
		"roughness": 0.88
	}
}

func _ready() -> void:
	_apply_biome()

func _apply_biome() -> void:
	var cfg = BIOME_SETTINGS.get(biome_type, BIOME_SETTINGS["Trung Tâm"])
	var shader = load("res://world/shaders/island_biome_terrain.gdshader") as Shader
	if not shader:
		return
		
	var albedo_tex = load("res://assets_3d/dao_noi_base_0.jpg") as Texture2D
	var mr_tex = load("res://assets_3d/dao_noi_base_1.png") as Texture2D
	var norm_tex = load("res://assets_3d/dao_noi_base_2.png") as Texture2D
	
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if albedo_tex:
		mat.set_shader_parameter("albedo_texture", albedo_tex)
	if mr_tex:
		mat.set_shader_parameter("metallic_roughness_texture", mr_tex)
	if norm_tex:
		mat.set_shader_parameter("normal_texture", norm_tex)
		
	mat.set_shader_parameter("ground_tint_color", cfg["ground"])
	mat.set_shader_parameter("rock_tint_color", cfg["rock"])
	mat.set_shader_parameter("crystal_tint_color", cfg["crystal"])
	mat.set_shader_parameter("roughness_override", cfg["roughness"])
	mat.set_shader_parameter("tint_intensity", 0.98)
	
	_recursive_apply_material(self, mat)

func _recursive_apply_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
	for child in node.get_children():
		_recursive_apply_material(child, mat)
