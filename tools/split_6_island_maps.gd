extends SceneTree
# Công cụ tách test_world_3d.tscn thành 6 bản đồ đảo riêng biệt trong res://world/maps/
# Mỗi đảo nằm tại gốc (0, 0, 0), có sẵn Truyền Tống Trận để đi lại và tự động phân cấp Hạ/Thượng/Tiên Giới!

const SRC_SCENE := "res://world/test_world_3d.tscn"

const MAP_DEFS: Array[Dictionary] = [
	{
		"id": "tien_thanh",
		"out": "res://world/maps/map_tien_thanh.tscn",
		"island_node": "DaoTrungTam_TienThanh",
		"col_node": "Col_Central",
		"offset": Vector3(0.0, 0.0, 0.0),
		"keep_prefixes": ["QuangTruong_TrungTam", "NgaTu_TrungTam_", "Road_TT_", "Road_DaiDien_", "TT_", "CoTung_TT", "CumTruc_TT"],
		"keep_buildings": true,
		"keep_npcs": true,
		"keep_tribulation": true,
		"portal_pos": Vector3(6.5, 0.25, 0.0),
		"player_pos": Vector3(0.0, 0.3, 3.5)
	},
	{
		"id": "plains",
		"out": "res://world/maps/map_dong_bang.tscn",
		"island_node": "DaoDongBang_Nam",
		"col_node": "Col_Plains_S",
		"offset": Vector3(0.0, 0.0, 128.0),
		"keep_prefixes": ["NgaTu_DaoDongBang", "Road_DB_", "DB_", "Node_DB_", "QuaiDongBang_"],
		"keep_buildings": false,
		"keep_npcs": false,
		"keep_tribulation": false,
		"portal_pos": Vector3(0.0, 0.25, 0.0),
		"player_pos": Vector3(0.0, 0.3, 6.0)
	},
	{
		"id": "forest",
		"out": "res://world/maps/map_rung_ram.tscn",
		"island_node": "DaoRungRam_Dong",
		"col_node": "Col_Forest_E",
		"offset": Vector3(128.0, 0.0, 0.0),
		"keep_prefixes": ["NgaTu_DaoRungRam", "Road_RR_", "RR_", "Node_RR_", "QuaiRungRam_"],
		"keep_buildings": false,
		"keep_npcs": false,
		"keep_tribulation": false,
		"portal_pos": Vector3(0.0, 0.25, 0.0),
		"player_pos": Vector3(0.0, 0.3, 6.0)
	},
	{
		"id": "desert",
		"out": "res://world/maps/map_sa_mac.tscn",
		"island_node": "DaoSaMac_Tay",
		"col_node": "Col_Desert_W",
		"offset": Vector3(-128.0, 0.0, 0.0),
		"keep_prefixes": ["NgaTu_DaoSaMac", "Road_SM_", "SM_", "Node_SM_", "QuaiSaMac_"],
		"keep_buildings": false,
		"keep_npcs": false,
		"keep_tribulation": false,
		"portal_pos": Vector3(0.0, 0.25, 0.0),
		"player_pos": Vector3(0.0, 0.3, 6.0)
	},
	{
		"id": "swamp",
		"out": "res://world/maps/map_dam_lay.tscn",
		"island_node": "DaoDamLay_Bac",
		"col_node": "Col_Swamp_N",
		"offset": Vector3(0.0, 0.0, -128.0),
		"keep_prefixes": ["NgaTu_DaoDamLay", "Road_DL_", "DL_", "Node_DL_", "QuaiDamLay_"],
		"keep_buildings": false,
		"keep_npcs": false,
		"keep_tribulation": false,
		"portal_pos": Vector3(0.0, 0.25, 0.0),
		"player_pos": Vector3(0.0, 0.3, 6.0)
	},
	{
		"id": "boss",
		"out": "res://world/maps/map_dao_boss.tscn",
		"island_node": "DaoBoss_ThienMa",
		"col_node": "Col_Boss_FN",
		"offset": Vector3(0.0, 0.0, -262.0),
		"keep_prefixes": ["QuangTruong_Boss", "Road_Boss_", "Boss_", "Node_Boss_", "BossTheGioi_"],
		"keep_buildings": false,
		"keep_npcs": false,
		"keep_tribulation": false,
		"portal_pos": Vector3(0.0, 0.25, -42.0),
		"player_pos": Vector3(0.0, 0.3, -36.0)
	}
]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/maps"))
	var g = load("res://core/global.gd").new()
	g.name = "Global"
	root.add_child(g)

	var src_packed := load(SRC_SCENE) as PackedScene
	for def in MAP_DEFS:
		var w := src_packed.instantiate() as Node3D
		w.name = "Map_" + str(def["id"])
		var off: Vector3 = def["offset"]
		var prefixes: Array = def["keep_prefixes"]

		# 1. Chỉ giữ đúng 1 nền đảo & 1 sàn vật lý (bỏ toàn bộ 5 cầu đá và 5 đảo khác)
		var qd := w.get_node_or_null("=== QUAN_DAO_VA_CAU_DA ===")
		if qd:
			for c in qd.get_children():
				if c.name == "WalkableFloors":
					for col in c.get_children():
						if col.name != def["col_node"]:
							c.remove_child(col)
							col.queue_free()
						else:
							(col as Node3D).position -= off
				elif c.name == def["island_node"]:
					(c as Node3D).position -= off
				else:
					qd.remove_child(c)
					c.queue_free()

		# 2. Lọc đường đá, cảnh quan, mỏ, quái theo đúng đảo và dịch về tâm (0,0,0)
		for grp_name in ["=== HE_THONG_DUONG_DA_6_DAO ===", "=== CANH_QUAN_5_VUNG_SINH_THAI ===", "=== MO_KHAI_THAC_TAI_NGUYEN_3D ===", "=== QUAI_VAT_5_DAO_VE_TINH ==="]:
			var grp := w.get_node_or_null(grp_name)
			if grp:
				for c in grp.get_children():
					var keep := false
					for pre in prefixes:
						if c.name.begins_with(pre):
							keep = true
							break
					if keep:
						if c is Node3D:
							(c as Node3D).position -= off
					else:
						grp.remove_child(c)
						c.queue_free()

		# 3. Công trình & NPC & Độ Kiếp chỉ giữ ở Đảo Trung Tâm (Tiên Thành)
		if not bool(def["keep_buildings"]):
			var b := w.get_node_or_null("=== CONG_TRINH_TIEN_THANH ===")
			if b: w.remove_child(b); b.queue_free()
		if not bool(def["keep_npcs"]):
			var n := w.get_node_or_null("=== BAY_VI_DAI_SU_NPC ===")
			if n: w.remove_child(n); n.queue_free()
		if not bool(def["keep_tribulation"]):
			var l := w.get_node_or_null("LoiKiepDai3D")
			if l: w.remove_child(l); l.queue_free()

		# 4. Cấu hình Truyền Tống Trận, Player3D & MegaIslandEcosystem3D cho đúng bản đồ đảo này
		var portal := w.get_node_or_null("CongDichChuyen3D") as Node3D
		if portal:
			portal.position = def["portal_pos"]
		var p3d := w.get_node_or_null("Player3D") as Node3D
		if p3d:
			p3d.position = def["player_pos"]
		var eco := w.get_node_or_null("MegaIslandEcosystem3D")
		if eco:
			eco.set("single_island_id", str(def["id"]))

		_fix_owners(w, w)
		var out_packed := PackedScene.new()
		out_packed.pack(w)
		var err := ResourceSaver.save(out_packed, str(def["out"]))
		print("Saved ", def["out"], " -> err=", err)
		w.queue_free()

	quit(0)

func _fix_owners(node: Node, new_owner: Node) -> void:
	for c in node.get_children():
		if c.scene_file_path.is_empty():
			c.owner = new_owner
			_fix_owners(c, new_owner)
		else:
			c.owner = new_owner
