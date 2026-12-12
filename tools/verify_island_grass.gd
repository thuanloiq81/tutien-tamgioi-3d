extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var fails: Array[String] = []

	# 1. Verify all 3 seamless grass PBR textures & low-poly grass cluster GLB load cleanly
	for p in [
		"res://assets_3d/textures/grass_seamless_albedo.png",
		"res://assets_3d/textures/grass_seamless_normal.png",
		"res://assets_3d/textures/grass_seamless_roughness.png",
		"res://assets_3d/dao_dong_bang/grass_cluster_low.glb",
	]:
		if not ResourceLoader.exists(p) or load(p) == null:
			fails.append("Missing/unloadable grass asset: " + p)

	# 2. Instantiate Đảo Thành Chính (map_tien_thanh.tscn)
	var tt_ps := load("res://world/maps/map_tien_thanh.tscn") as PackedScene
	var tt := tt_ps.instantiate()
	root.add_child(tt)
	await process_frame
	var tt_mesh := tt.find_child("TienThanhTerrainMesh", true, false) as MeshInstance3D
	var tt_col := tt.find_child("TerrainCollision", true, false)
	if tt_mesh == null or not (tt_mesh.material_override is ShaderMaterial):
		fails.append("TienThanhTerrainMesh missing ShaderMaterial")
	else:
		var sm := tt_mesh.material_override as ShaderMaterial
		if not bool(sm.get_shader_parameter("use_seamless_grass")):
			fails.append("TienThanhTerrainMesh use_seamless_grass is false")
	if tt_col == null:
		fails.append("TienThanh missing TerrainCollision")
	for mm_name in ["MM_CourtyardGrassLow", "MM_CourtyardGrass", "MM_GardenWildflowers"]:
		var mmi := tt.find_child(mm_name, true, false) as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or mmi.multimesh.instance_count <= 0:
			fails.append("TienThanh missing or empty " + mm_name)
		else:
			if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				fails.append(mm_name + " should have shadows OFF")
			print("[TIEN_THANH] %s: %d instances | shadow=OFF" % [mm_name, mmi.multimesh.instance_count])
	tt.queue_free()
	await process_frame

	# 3. Instantiate Đại Đảo 5 Vùng (Hạ Giới + kiểm tra Thượng/Tiên Giới)
	var dd_ps := load("res://world/maps/map_dai_dao_ha_gioi.tscn") as PackedScene
	var dd := dd_ps.instantiate()
	root.add_child(dd)
	await process_frame
	var dd_mesh := dd.find_child("DaiDaoTerrainMesh", true, false) as MeshInstance3D
	var dd_col := dd.find_child("DaiDaoTerrainCollision", true, false)
	if dd_mesh == null or not (dd_mesh.material_override is ShaderMaterial):
		fails.append("DaiDaoTerrainMesh missing ShaderMaterial")
	else:
		var sm2 := dd_mesh.material_override as ShaderMaterial
		if not bool(sm2.get_shader_parameter("use_seamless_grass")):
			fails.append("DaiDaoTerrainMesh use_seamless_grass is false")
	if dd_col == null:
		fails.append("DaiDao missing DaiDaoTerrainCollision")
	for tag in ["Layer2_Plains_GrassLow", "Layer2_Plains_Grass", "Layer2_Plains_Wildflowers", "Layer2_Forest_GrassLow", "Layer2_Forest_Ferns"]:
		var grp := dd.find_child(tag, true, false)
		if grp == null:
			fails.append("DaiDao missing " + tag)
		else:
			var tot := 0
			var chunks := 0
			for c in grp.get_children():
				if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh != null:
					var cm := c as MultiMeshInstance3D
					if cm.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						fails.append(tag + " chunk has shadow ON")
					chunks += 1
					tot += cm.multimesh.instance_count
			print("[DAI_DAO] %s: %d instances across %d chunks (64m streaming, shadow=OFF)" % [tag, tot, chunks])
			if tot <= 0:
				fails.append("DaiDao empty " + tag)
	dd.queue_free()
	await process_frame

	# Kiểm tra nhanh Thượng Giới & Tiên Giới tải sạch và bật use_seamless_grass
	for realm_map in ["res://world/maps/map_dai_dao_thuong_gioi.tscn", "res://world/maps/map_dai_dao_tien_gioi.tscn"]:
		var rps := load(realm_map) as PackedScene
		var rm := rps.instantiate()
		root.add_child(rm)
		await process_frame
		var rmesh := rm.find_child("DaiDaoTerrainMesh", true, false) as MeshInstance3D
		if rmesh == null or not (rmesh.material_override is ShaderMaterial) or not bool((rmesh.material_override as ShaderMaterial).get_shader_parameter("use_seamless_grass")):
			fails.append("Missing seamless grass on " + realm_map)
		else:
			print("[DAI_DAO_REALM] %s: seamless grass PBR OK | realm_tint=%s" % [realm_map.get_file(), str((rmesh.material_override as ShaderMaterial).get_shader_parameter("realm_tint"))])
		rm.queue_free()
		await process_frame

	if fails.is_empty():
		print("[PASS] SEAMLESS PBR GRASS & 3D MULTIMESH CHECKS PASSED (0 FAILURES)!")
		quit(0)
	else:
		print("[FAIL] %d failures:" % fails.size())
		for f in fails:
			print("  - " + f)
		quit(1)
