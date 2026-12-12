extends SceneTree
## Headless Runtime Verification Script cho kiến trúc 2 cụm đảo mới (Đảo Thành Chính + Đại Đảo 5 Vùng x 3 Tam Giới)
## Chạy qua: Godot_v4.7.2-stable_win64_console.exe --headless --path "d:\Games\game-3d" --script "res://tools/verify_two_clusters_godot.gd"

func _init() -> void:
	call_deferred("_run_all_checks")


func _run_all_checks() -> void:
	print("=================================================================")
	print("=== VERIFY 2-ISLAND-CLUSTER WORLD OVERHAUL (GODOT 4.7.2) ===")
	print("=================================================================")
	var failures: Array[String] = []

	# 1. Verify Character Assets 100% Preserved
	for req_path in [
		"res://assets_3d/nam.glb",
		"res://assets_3d/nu.glb",
		"res://assets_3d/masks/nam_mask.png",
		"res://assets_3d/masks/nu_mask.png",
		"res://player/anim_pose_modifier_3d.gd",
	]:
		if not ResourceLoader.exists(req_path) and not FileAccess.file_exists(req_path):
			failures.append("Missing preserved character asset: %s" % req_path)
	print("[1/4] Preserved character models/masks/AnimPoseModifier3D: OK")

	# 2. Verify New Đảo Thành Chính (map_tien_thanh.tscn)
	await _verify_tien_thanh(failures)

	# 3. Verify All 3 Tam Giới Great Island Maps (Hạ / Thượng / Tiên Giới)
	await _verify_great_island("res://world/maps/map_dai_dao_ha_gioi.tscn", "Hạ Giới", "Hạ Giới", failures)
	await _verify_great_island("res://world/maps/map_dai_dao_thuong_gioi.tscn", "Thượng Giới", "Thượng Giới", failures)
	await _verify_great_island("res://world/maps/map_dai_dao_tien_gioi.tscn", "Tiên Giới", "", failures)

	# 4. Verify Mini-Map, Big Map & Marker Projection Sync (1,000m Great Island & Tiên Thành)
	_verify_map_ui_sync(failures)

	print("=================================================================")
	if failures.is_empty():
		print("[PASS] ALL 2-CLUSTER CHECKS PASSED WITH 0 FAILURES!")
		quit(0)
	else:
		print("[FAIL] %d failures detected:" % failures.size())
		for f in failures:
			print("  - %s" % f)
		quit(1)


func _verify_tien_thanh(failures: Array[String]) -> void:
	print("\n[2/4] Testing map_tien_thanh.tscn ...")
	var ps: PackedScene = load("res://world/maps/map_tien_thanh.tscn")
	if ps == null:
		failures.append("Cannot load map_tien_thanh.tscn")
		return
	var sc := ps.instantiate() as Node3D
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await physics_frame
	await physics_frame

	var space := sc.get_world_3d().direct_space_state
	var ray_y := func(x: float, z: float) -> float:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, z), Vector3(x, -15.0, z))
		var hit := space.intersect_ray(q)
		return float(hit["position"].y) if not hit.is_empty() else -999.0

	var y_plaza: float = ray_y.call(0.0, 0.0)
	var y_summit: float = ray_y.call(0.0, -49.0)
	var y_wall_e: float = ray_y.call(74.0, 0.0)
	var y_stair_mid: float = ray_y.call(cos(deg_to_rad(45.0)) * 64.2, sin(deg_to_rad(45.0)) * 64.2)
	var y_med: float = ray_y.call(-42.0, 30.0)
	var y_trib: float = ray_y.call(42.0, 30.0)
	var y_loidai: float = ray_y.call(22.0, 40.0)
	var y_peach_l: float = ray_y.call(-16.2, -50.5)
	var y_peach_r: float = ray_y.call(16.2, -50.5)
	var y_corner: float = ray_y.call(-110.0, -110.0)
	var y_outer_garden: float = ray_y.call(0.0, 88.0)

	print("  Raycasts -> Plaza=%.2fm | SummitDaiDien=%.2fm | WallPatrol=%.2fm | WallStairMid=%.2fm | Meditate=%.2fm | Tribulation=%.2fm | LoiDaiFloor=%.2fm | PeachTrees=(%.2f, %.2f) | OuterGarden=%.2fm | CornerSea=%.2fm" % [
		y_plaza, y_summit, y_wall_e, y_stair_mid, y_med, y_trib, y_loidai, y_peach_l, y_peach_r, y_outer_garden, y_corner
	])

	if absf(y_plaza) > 0.35:
		failures.append("Tien Thanh Main Square height off: %.2f" % y_plaza)
	if y_summit < 6.0:
		failures.append("Tien Thanh Đại Điện Summit not highest (+6.50m expected, got %.2f)" % y_summit)
	if absf(y_wall_e - 5.20) > 0.35:
		failures.append("Tien Thanh Wall Patrol Road height off: %.2f (expected ~5.20)" % y_wall_e)
	if y_stair_mid < 1.2 or y_stair_mid > 4.2:
		failures.append("Tien Thanh Wall Staircase ramp mid height off: %.2f" % y_stair_mid)
	if y_loidai < 1.2:
		failures.append("LoiDai Arena has no raised floor collision (got %.2f, expected > 1.2m)" % y_loidai)
	if absf(y_peach_l - 6.50) > 0.25 or absf(y_peach_r - 6.50) > 0.25:
		failures.append("Dai Dien peach trees not on +6.50m flat summit (got %.2f, %.2f)" % [y_peach_l, y_peach_r])
	if y_corner > -1.5:
		failures.append("Tien Thanh outer corner is not rounded/submerged (got %.2fm, expected < -1.5m)" % y_corner)

	# Verify 7-color Rainbow Barrier Dome exists, uses layer 2 (hidden from minimap/fullmap), & blocks flying outside!
	var ttb := sc.get_node_or_null("TienThanhBuilder")
	var dome := ttb.get_node_or_null("SectRainbowBarrierDome") if ttb else null
	var dome_vis := dome.get_node_or_null("BarrierVisualDome") as MeshInstance3D if dome else null
	var has_dome := dome != null and dome_vis != null and dome.get_node_or_null("BarrierDomeCollision") != null
	if dome_vis != null and dome_vis.layers != 2:
		failures.append("Tien Thanh BarrierVisualDome layers=%d (expected 2 for top-down map exclusion)" % dome_vis.layers)
	var p3d := sc.get_node_or_null("Player3D") as Node3D
	if p3d != null:
		p3d.global_position = Vector3(135.0, 95.0, 0.0)
		await physics_frame
		var clamped_r: float = Vector2(p3d.global_position.x, p3d.global_position.z).length()
		var clamped_y: float = p3d.global_position.y
		print("  RainbowBarrier -> exists=%s | fly_clamp_test R=%.1fm Y=%.1fm" % [str(has_dome), clamped_r, clamped_y])
		if not has_dome or clamped_r > 99.0 or clamped_y > 83.0:
			failures.append("Rainbow barrier dome missing or failed flight clamp (R=%.1f, Y=%.1f)" % [clamped_r, clamped_y])
		p3d.global_position = Vector3(0.0, 0.1, 8.0)
		var dummy := Node3D.new()
		sc.add_child(dummy)
		p3d.set("current_target", dummy)
		dummy.free()
		var ok_valid: bool = bool(p3d.call("is_valid_combat_target", p3d.get("current_target"), false))
		p3d.call("_update_target_ring_3d", 0.016)
		print("  FreedTargetGuard -> is_valid=%s | cleared_target=%s" % [str(ok_valid), str(p3d.get("current_target") == null)])
		if ok_valid or p3d.get("current_target") != null:
			failures.append("Freed target guard did not clear current_target cleanly")

	var npc_group := sc.get_node_or_null("=== BAY_VI_DAI_SU_NPC ===")
	var npc_cnt: int = npc_group.get_child_count() if npc_group else 0
	var has_ld := sc.get_node_or_null("LoiDaiManager") != null
	var has_lk := sc.get_node_or_null("LoiKiepDai3D") != null
	var has_portal := sc.get_node_or_null("CongDichChuyen3D") != null
	print("  NPCs=%d | LoiDai=%s | LoiKiep=%s | Portal=%s" % [npc_cnt, str(has_ld), str(has_lk), str(has_portal)])
	if npc_cnt < 9 or not has_ld or not has_lk or not has_portal:
		failures.append("Missing core Tien Thanh NPCs/systems")

	sc.queue_free()
	await process_frame


func _verify_great_island(scene_path: String, expected_tier: String, expected_suppression: String, failures: Array[String]) -> void:
	print("\n[3-4] Testing %s (%s) ..." % [scene_path.get_file(), expected_tier])
	var ps: PackedScene = load(scene_path)
	if ps == null:
		failures.append("Cannot load %s" % scene_path)
		return
	var sc := ps.instantiate() as Node3D
	sc.scene_file_path = scene_path
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await physics_frame
	await physics_frame

	var builder := sc.get_node_or_null("DaiDao5VungBuilder")
	if builder == null:
		failures.append("Missing DaiDao5VungBuilder in %s" % scene_path)
		sc.queue_free()
		return

	var summary: Dictionary = builder.call("get_build_summary")
	var stream: Dictionary = summary.get("stream_stats", {})
	var m_cnt: int = int(summary.get("monsters", 0))
	var g_cnt: int = int(summary.get("gather_nodes", 0))
	var global_node := root.get_node_or_null("Global")
	var sup_val: String = str(global_node.get("active_realm_suppression")) if global_node else ""
	print("  Tier=%s | Suppression='%s' | Monsters=%d | GatherNodes=%d" % [
		str(summary.get("realm_tier", "")), sup_val, m_cnt, g_cnt
	])
	print("  ChunkStream -> total_chunks=%s active=%s | total_inst=%s active=%s (culled=%s%%)" % [
		str(stream.get("total_chunks", 0)), str(stream.get("active_chunks", 0)),
		str(stream.get("total_instances", 0)), str(stream.get("active_instances", 0)),
		str(stream.get("culled_percent", 0.0)),
	])

	# Verify 5-biome terrain raycasts across the 1,000m x 1,000m Great Island + unchanged R=32m Boss Arena!
	var space := sc.get_world_3d().direct_space_state
	for spot in [
		["Plains", -195.0, 190.0],
		["Forest", -200.0, -195.0],
		["Swamp", 200.0, -195.0],
		["Desert", 200.0, 195.0],
		["BossArenaFloor", 10.0, 0.0],
		["BossArenaEdge", 30.0, 0.0],
	]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(spot[1], 30.0, spot[2]), Vector3(spot[1], -15.0, spot[2]))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			failures.append("%s raycast missed ground at %s" % [scene_path, spot[0]])
		elif (spot[0] == "BossArenaFloor" or spot[0] == "BossArenaEdge") and absf(float(hit["position"].y) - 3.60) > 0.25:
			failures.append("%s Y mismatch: %.2f (expected 3.60)" % [spot[0], float(hit["position"].y)])
	var has_wb := sc.get_node_or_null("WorldBoss_Periodic3D") != null
	print("  WorldBossSpawned=%s" % str(has_wb))
	if not has_wb:
		failures.append("%s WorldBoss did not spawn at center!" % scene_path)

	if m_cnt != 448:
		failures.append("%s expected 448 monsters, got %d" % [scene_path, m_cnt])
	if g_cnt != 240:
		failures.append("%s expected 240 gather nodes, got %d" % [scene_path, g_cnt])
	if sup_val != expected_suppression:
		failures.append("%s suppression mismatch: got '%s', expected '%s'" % [scene_path, sup_val, expected_suppression])
	if BiCanhConfig.scene_path_to_island_id(scene_path) != "great_island":
		failures.append("scene_path_to_island_id failed for %s" % scene_path)

	# Verify 7-color barrier dome on Great Island (layer 2) + flight clamp
	var gi_dome := builder.get_node_or_null("GreatIslandRainbowBarrierDome")
	var gi_dome_vis := gi_dome.get_node_or_null("BarrierVisualDome") as MeshInstance3D if gi_dome else null
	var gi_has_dome := gi_dome != null and gi_dome_vis != null and gi_dome.get_node_or_null("BarrierDomeCollision") != null
	if gi_dome_vis != null and gi_dome_vis.layers != 2:
		failures.append("%s BarrierVisualDome layers=%d (expected 2)" % [scene_path, gi_dome_vis.layers])
	var p3d := sc.get_node_or_null("Player3D") as Node3D
	if p3d != null:
		p3d.global_position = Vector3(520.0, 145.0, 0.0)
		await physics_frame
		var clamped_r: float = Vector2(p3d.global_position.x, p3d.global_position.z).length()
		var clamped_y: float = p3d.global_position.y
		print("  GreatIslandBarrier -> exists=%s | fly_clamp_test R=%.1fm Y=%.1fm" % [str(gi_has_dome), clamped_r, clamped_y])
		if not gi_has_dome or clamped_r > 451.0 or clamped_y > 121.0:
			failures.append("%s barrier dome missing or failed flight clamp (R=%.1f, Y=%.1f)" % [scene_path, clamped_r, clamped_y])

	# Verify fog settings calibrated to top-down view
	var we := sc.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null or we.environment.fog_mode != Environment.FOG_MODE_DEPTH or absf(we.environment.fog_sky_affect - 0.25) > 0.05:
		failures.append("%s fog config mismatch" % scene_path)

	sc.queue_free()
	await process_frame


func _verify_map_ui_sync(failures: Array[String]) -> void:
	print("\n[4/4] Verifying Mini-Map, Big Map & Marker Projection Sync ...")
	var gi_info: Dictionary = BiCanhConfig.get_map_bounds_info("great_island")
	var tt_info: Dictionary = BiCanhConfig.get_map_bounds_info("tien_thanh")
	print("  BiCanhConfig.get_map_bounds_info -> GreatIsland(half=%.0f, barrierR=%.0f, radarR=%.0f, fullH=%.0f) | TienThanh(half=%.0f, barrierR=%.0f, radarR=%.0f, fullH=%.0f)" % [
		float(gi_info.get("world_half", 0.0)), float(gi_info.get("island_radius", 0.0)),
		float(gi_info.get("radar_range", 0.0)), float(gi_info.get("fullmap_ortho_h", 0.0)),
		float(tt_info.get("world_half", 0.0)), float(tt_info.get("island_radius", 0.0)),
		float(tt_info.get("radar_range", 0.0)), float(tt_info.get("fullmap_ortho_h", 0.0)),
	])
	if absf(float(gi_info.get("world_half", 0.0)) - 500.0) > 0.1 or absf(float(gi_info.get("fullmap_ortho_h", 0.0)) - 960.0) > 0.1:
		failures.append("Great Island map bounds info mismatch")
	if absf(float(tt_info.get("island_radius", 0.0)) - 101.0) > 0.1 or absf(float(tt_info.get("fullmap_ortho_h", 0.0)) - 220.0) > 0.1:
		failures.append("Tien Thanh map bounds info mismatch")

	# Verify 5-biome region lookup
	var region_checks := [
		[Vector3(0.0, 3.65, 0.0), "Thiên Ma Huyết Đài"],
		[Vector3(-200.0, 0.0, 200.0), "Đồng Bằng"],
		[Vector3(-200.0, 0.0, -200.0), "Rừng Rậm"],
		[Vector3(200.0, 0.0, -200.0), "Đầm Lầy"],
		[Vector3(200.0, 0.0, 200.0), "Sa Mạc"],
	]
	for rc in region_checks:
		var got: String = BiCanhConfig.get_great_island_region_name(rc[0])
		if got != rc[1]:
			failures.append("Region lookup mismatch at %s: got '%s', expected '%s'" % [str(rc[0]), got, rc[1]])

	# Verify OnlineHubUI.MinimapCanvas 1:1 orthographic projection at 1,000m scale
	var hub_script := load("res://ui/online_hub_ui.gd")
	var mc: Control = hub_script.MinimapCanvas.new()
	mc.set("is_full_map", true)
	mc.size = Vector2(960.0, 600.0)
	mc.call("configure_for_island", "great_island")
	var p_pos := Vector3(-195.0, 1.2, 190.0)
	var center: Vector2 = mc.size * 0.5
	var rad: float = minf(mc.size.x, mc.size.y) * 0.5 - 4.0
	var boss_proj: Dictionary = mc.call("_world_to_canvas_ex", Vector3(0.0, 3.65, 0.0), p_pos, center, rad, false)
	var portal_proj: Dictionary = mc.call("_world_to_canvas_ex", Vector3(-184.0, 0.8, 184.0), p_pos, center, rad, false)
	var edge_w_proj: Dictionary = mc.call("_world_to_canvas_ex", Vector3(-458.0, 0.0, 0.0), p_pos, center, rad, false)
	var edge_n_proj: Dictionary = mc.call("_world_to_canvas_ex", Vector3(0.0, 0.0, 458.0), p_pos, center, rad, false)
	var boss_pt: Vector2 = boss_proj["pt"]
	var portal_pt: Vector2 = portal_proj["pt"]
	var edge_w_pt: Vector2 = edge_w_proj["pt"]
	var edge_n_pt: Vector2 = edge_n_proj["pt"]
	print("  FullMapCanvas (960x600, orthoH=%.0fm) -> Boss=%s (in=%s) | Portal=%s (in=%s) | WestBarrier=%s (in=%s) | NorthBarrier=%s (in=%s)" % [
		float(mc.get("full_map_ortho_h")), str(boss_pt.round()), str(boss_proj["inside"]),
		str(portal_pt.round()), str(portal_proj["inside"]),
		str(edge_w_pt.round()), str(edge_w_proj["inside"]),
		str(edge_n_pt.round()), str(edge_n_proj["inside"]),
	])
	if boss_pt.distance_to(center) > 0.5:
		failures.append("BigMap Boss Arena (0,0) not centered on canvas: %s vs %s" % [str(boss_pt), str(center)])
	if not bool(portal_proj["inside"]) or not bool(edge_w_proj["inside"]) or not bool(edge_n_proj["inside"]):
		failures.append("BigMap 1,000m landmarks/barrier clipped outside default 960m view")
	# Check exact 1:1 px/m equality along X and Y (no stretch!)
	var px_x: float = absf(edge_w_pt.x - center.x) / 458.0
	var px_y: float = absf(edge_n_pt.y - center.y) / 458.0
	print("  AspectScaleCheck -> px_per_m X=%.4f | Y=%.4f (expected 0.6250)" % [px_x, px_y])
	if absf(px_x - 0.625) > 0.002 or absf(px_y - 0.625) > 0.002:
		failures.append("BigMap X/Y scale mismatch: px_x=%.4f px_y=%.4f" % [px_x, px_y])
	mc.free()

	# Verify MinimapRadar3D dynamic scaling & rim behavior
	var radar := MinimapRadar3D.new()
	radar.radar_range = float(gi_info.get("radar_range", 115.0))
	var dummy_p := Node3D.new()
	root.add_child(dummy_p)
	dummy_p.global_position = Vector3(-195.0, 1.2, 190.0)
	radar.player_ref = dummy_p
	var rel_near: Vector2 = radar.world_to_radar_norm(Vector3(-184.0, 0.8, 184.0))
	var rel_boss: Vector2 = radar.world_to_radar_norm(Vector3(0.0, 3.65, 0.0))
	var rim_boss: Vector2 = radar.world_to_radar_offset(Vector3(0.0, 3.65, 0.0), 68.0, true)
	print("  MinimapRadar3D (range=%.0fm) -> PortalNormLen=%.3f | BossNormLen=%.3f | BossRimLen=%.1fpx" % [
		radar.radar_range, rel_near.length(), rel_boss.length(), rim_boss.length()
	])
	if rel_near.length() > 0.25 or rel_boss.length() < 2.0 or absf(rim_boss.length() - 68.0 * 0.90) > 0.5:
		failures.append("MinimapRadar3D projection/rim check failed")
	root.remove_child(dummy_p)
	dummy_p.free()
	radar.free()
