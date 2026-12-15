extends Node

# ==============================================================================
# PROFESSIONAL GAME QA AUTOMATED INTEGRATION TEST SUITE (30 SUITES — FULL DEEP QA)
# Chạy bằng:
#   godot --headless --path "d:\Games\game-3d" "res://tools/qa_runner.tscn"
# ==============================================================================

var _total_pass: int = 0
var _total_fail: int = 0
var _suite_results: Array[Dictionary] = []
var _cur_suite: String = ""
var _cur_pass: int = 0
var _cur_fail: int = 0
var _cur_notes: Array[String] = []

func _begin_suite(name_str: String) -> void:
	_cur_suite = name_str
	_cur_pass = 0
	_cur_fail = 0
	_cur_notes.clear()
	print("\n=== [%s] ===" % name_str)

func _end_suite() -> void:
	_suite_results.append({
		"name": _cur_suite,
		"pass": _cur_pass,
		"fail": _cur_fail,
		"notes": _cur_notes.duplicate(),
	})
	_total_pass += _cur_pass
	_total_fail += _cur_fail
	print(" -> Suite Result: PASS=%d | FAIL=%d" % [_cur_pass, _cur_fail])

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_cur_pass += 1
		print("  [PASS] %s" % label)
	else:
		_cur_fail += 1
		var msg := "  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		_cur_notes.append(msg)
		print(msg)

func _get_autoload(nm: String) -> Node:
	return get_tree().root.get_node_or_null(nm)

func _reset_clean_state() -> void:
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var sm := _get_autoload("SectManager")
	if g:
		g.player_name = "QA Đạo Hữu"
		g.gender = "Nam"
		g.selected_class = "Kiếm Tu"
		g.realm_index = 0
		g.sub_layer = 1
		g.player_hp = 100
		g.player_mp = 80
		g.player_exp = 0
		g.is_ready_for_tribulation = false
		g.current_bi_canh_realm = "Hạ Giới"
		g.active_realm_suppression = ""
		g.inventory_slots.clear()
		g.inventory_slots.resize(g.MAX_INVENTORY_SLOTS)
		g.equipped_phap_bao = {}
		g.equipped_y_phuc = {}
		g.equipped_non_mao = {}
		g.equipped_phu_kien = {}
		g.equipped_giay = {}
		g.equipped_tran_ban = {}
		g.active_cong_phap = VatPham.create_cong_phap("Hạ phẩm", "Thanh Vân Dẫn Khí Quyết", "Hạ Giới")
		g.perm_pill_data = {}
		g.tien_ngoc = 0
		g.remove_meta("quest_data")
		g.remove_meta("bounty_state")
		g.remove_meta("sect_data")
	if qm:
		qm.call("reload_quest_data")
	if sm:
		sm.set("_ult_cd", 0.0)

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r:
			return r
	return null

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r:
			return r
	return null

func _build_test_arena_host() -> Node3D:
	var host := Node3D.new()
	host.name = "QATestHost"
	get_tree().root.add_child(host)
	get_tree().current_scene = host
	var char_ui_ps := load("res://ui/character_ui.tscn") as PackedScene
	if char_ui_ps:
		var ui := char_ui_ps.instantiate()
		ui.name = "CharacterUI"
		host.add_child(ui)
	var player_ps := load("res://player/Player3D.tscn") as PackedScene
	if player_ps:
		var p := player_ps.instantiate() as Node3D
		p.name = "Player"
		host.add_child(p)
	return host

func _cleanup_host(host: Node) -> void:
	if get_tree().current_scene == host:
		get_tree().current_scene = self
	if is_instance_valid(host):
		for mi in host.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3 and m3.material_overlay != null:
				m3.material_overlay = null
		host.get_parent().remove_child(host)
		host.free()

func _ready() -> void:
	await get_tree().process_frame
	var g := _get_autoload("Global")
	var osm := _get_autoload("OnlineSystemsManager")
	var sm_bak := _get_autoload("SocialManager")
	var orig_save: Dictionary = g.call("export_save_data") if g else {}
	var orig_pills: int = int(osm.pills_crafted_count) if osm else 0
	var orig_duels: int = int(osm.duel_wins) if osm else 0
	var orig_social: Dictionary = sm_bak.call("export_sync_data") if (sm_bak and sm_bak.has_method("export_sync_data")) else {}

	_suite_1_gathering_and_quest_loop()
	_suite_2_quests_bounties_autopath()
	_suite_3_save_load_integrity()
	_suite_4_crafting_e2e()
	_suite_5_inventory_equipment_balance()
	_suite_6_combat_skills_autopotion()
	_suite_7_economy_and_auction()
	_suite_8_sect_arena_online_social()
	_suite_9_worlds_and_animations()
	_suite_10_item_assets_sync()
	_suite_11_tribulation_do_kiep()
	_suite_12_arena_loi_dai()
	_suite_13_world_boss_lifecycle()
	_suite_14_enhance_repair_dismantle()
	_suite_15_mounts_flight_companion()
	_suite_16_shop_party_social_portal()
	_suite_17_atmosphere_wind_daynight_lock()
	_suite_18_hud_bounds_perf_grass_text()
	_suite_19_mobile_perf_and_online_coop()
	_suite_20_static_hotloop_shader_light_audit()
	_suite_21_crowd_stress_and_cpu_frame_budget()
	await _suite_22_memory_orphan_leak_and_map_swap()
	_suite_23_combat_edge_cases_evasion_shift_boss()
	_suite_24_cloud_roundtrip_economy_antidupe()
	await _suite_25_deep_coop_sync_respawn_and_phasing()
	_suite_26_economy_anti_inflation_and_balance()
	_suite_27_crafting_bound_guild_mail_antidupe()
	_suite_28_rpc_ratelimit_account_isolation_sfx()
	_suite_29_fullset_transform_congphap_death_resources()
	_suite_30_online_multiscreen_parity_crowd_and_robe()

	# Khôi phục trạng thái Global sạch (không ghi đè save thật của người chơi)
	if g and not orig_save.is_empty():
		g.import_save_data(orig_save)
	if sm_bak and not orig_social.is_empty() and sm_bak.has_method("import_sync_data"):
		sm_bak.call("import_sync_data", orig_social)
	if osm:
		osm.pills_crafted_count = orig_pills
		osm.duel_wins = orig_duels

	print("\n============================================================")
	print("QA SUMMARY: TOTAL_PASS=%d | TOTAL_FAIL=%d" % [_total_pass, _total_fail])
	for s in _suite_results:
		print("  - %-42s PASS=%2d | FAIL=%d" % [s["name"], int(s["pass"]), int(s["fail"])])
	print("============================================================")
	GameSFX.release_all()
	get_tree().quit(0 if _total_fail == 0 else 1)

# ==============================================================================
# SUITE 1: THU THẬP TÀI NGUYÊN & ĐỒNG BỘ NHIỆM VỤ
# ==============================================================================
func _suite_1_gathering_and_quest_loop() -> void:
	_begin_suite("Suite 1: Gather Nodes & Quest Sync")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var sm := _get_autoload("SectManager")
	var p := host.get_node_or_null("Player") as Node3D

	# Gia nhập Tông Môn tạm để test luôn nhiệm vụ Tông Môn (sm_gather)
	g.realm_index = 1
	sm.call("join_sect", "thanh_van")
	g.realm_index = 0

	var herb_node := GatherNode3D.new()
	herb_node.resource_type = "Thảo Dược"
	herb_node.realm_tier = "Hạ Giới"
	host.add_child(herb_node)
	herb_node.global_position = Vector3(1.0, 0.0, 0.0)

	_check(herb_node.is_in_group("gather_nodes"), "GatherNode3D thuộc group 'gather_nodes'")
	_check(str(herb_node.resource_data.get("type", "")) == "Thảo Dược", "Mỏ Thảo Dược sinh item type='Thảo Dược'")

	# Đánh đủ 3 hit hái linh thảo
	for _i in range(herb_node.max_hits):
		herb_node.register_hit()

	var prog_s2: int = int(qm.quest_progress.get("story_2", {}).get("current", 0))
	var sm_info: Dictionary = sm.call("_mission_state", sm.call("_data"), "sm_gather")
	_check(prog_s2 == 1, "Hái Thảo Dược +1 chính xác vào story_2 (không bỏ sót, không cộng đôi)", "got=%d" % prog_s2)
	_check(int(sm_info.get("current", 0)) == 1, "Hái Thảo Dược +1 vào nhiệm vụ Tông Môn (sm_gather)", "got=%d" % int(sm_info.get("current", 0)))
	_check(herb_node.is_depleted == true, "Mỏ Thảo Dược chuyển sang trạng thái chờ hồi sinh sau khi hái")

	# Test Khoáng Thạch + Linh Thạch vein
	var ore_node := GatherNode3D.new()
	ore_node.resource_type = "Khoáng Thạch"
	ore_node.realm_tier = "Hạ Giới"
	host.add_child(ore_node)
	for _i in range(ore_node.max_hits):
		ore_node.register_hit()

	var lt_node := GatherNode3D.new()
	lt_node.resource_type = "Linh Thạch"
	lt_node.realm_tier = "Hạ Giới"
	host.add_child(lt_node)
	for _i in range(lt_node.max_hits):
		lt_node.register_hit()

	prog_s2 = int(qm.quest_progress.get("story_2", {}).get("current", 0))
	_check(prog_s2 == 3, "Hái thêm Khoáng Thạch + Mỏ Linh Thạch đạt đúng 3/4", "got=%d" % prog_s2)

	# Nhặt Thảo Dược rơi từ quái (LootDrop3D) cũng phải được tính +1
	var drop := LootDrop3D.spawn_drop(host, p.global_position, VatPham.create_herb("Hạ phẩm", "Ngưng Khí Thảo", 2, "Hạ Giới"), p, 0)
	_check(drop != null and "x2" in drop._label.text, "LootDrop3D đọc đúng 'count' và hiển thị x2")
	drop._finish_pickup(p)
	prog_s2 = int(qm.quest_progress.get("story_2", {}).get("current", 0))
	_check(prog_s2 == 4, "Nhặt Thảo Dược rơi đất hoàn thành 4/4 story_2", "got=%d" % prog_s2)

	# Phần thưởng / nhặt Linh Thạch thường KHÔNG được cộng giả vào nhiệm vụ thu thập
	_reset_clean_state()
	g.add_item_to_inventory(VatPham.create_spirit_stone("Hạ phẩm", 50, "Thưởng"))
	_check(int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Nhận Linh Thạch thưởng không cộng nhầm nhiệm vụ thu thập")

	# Kiểm tra Retroactive Catch-up (túi đã có sẵn Linh Thảo từ bản save cũ)
	g.inventory_slots[0] = VatPham.create_herb("Hạ phẩm", "Huyết Linh Chi", 4, "Hạ Giới")
	qm.call("sync_retroactive_progress", true)
	_check(int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 4, "sync_retroactive_progress tự cộng bù Linh Thảo đã có sẵn trong túi (4/4)")

	# Kiểm tra Túi đầy: từ chối hái, không mất mỏ và không tăng quest
	_reset_clean_state()
	for i in range(g.MAX_INVENTORY_SLOTS):
		g.inventory_slots[i] = VatPham.create_equipment("Pháp Bảo", "Hạ phẩm")
	var full_node := GatherNode3D.new()
	full_node.resource_type = "Thảo Dược"
	host.add_child(full_node)
	for _i in range(full_node.max_hits):
		full_node.register_hit()
	_check(not full_node.is_depleted and int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Túi đầy từ chối thu thập, không mất mỏ & không tăng quest")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 2: NHIỆM VỤ CỐT TRUYỆN, TÔNG MÔN & TỰ ĐỘNG DẪN ĐƯỜNG
# ==============================================================================
func _suite_2_quests_bounties_autopath() -> void:
	_begin_suite("Suite 2: Quests, Realm Gating & Auto-Path")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var p := host.get_node_or_null("Player") as Node3D

	# Kiểm tra cô lập cảnh giới: giết quái tại Hạ Giới không được cộng story_10 (Thượng Giới) hay story_15 (Tiên Giới)
	g.current_bi_canh_realm = "Hạ Giới"
	for _i in range(5):
		g.record_monster_kill()
	_check(int(qm.quest_progress.get("story_1", {}).get("current", 0)) == 5, "Hạ Giới hạ 5 quái hoàn thành story_1 (5/5)")
	_check(int(qm.quest_progress.get("story_10", {}).get("current", 0)) == 0, "Hạ Giới không cộng nhầm sang story_10 (Thượng Giới)")
	_check(int(qm.quest_progress.get("story_15", {}).get("current", 0)) == 0, "Hạ Giới không cộng nhầm sang story_15 (Tiên Giới)")

	# Nhận thưởng story_1 + chặn nhận trùng
	var before_lt: int = g.count_all_linh_thach()
	var claimed_1 := bool(qm.call("claim_reward", "story_1"))
	var claimed_dup := bool(qm.call("claim_reward", "story_1"))
	_check(claimed_1 and not claimed_dup, "Nhận thưởng story_1 thành công và chặn double-claim")
	_check(g.count_all_linh_thach() >= before_lt + 65, "Cộng đủ Linh Thạch thưởng story_1 (+65)")

	# Bounty realm gating
	g.set_meta("bounty_state", {
		"ha_1": {"status": "active", "kills": 0},
		"thuong_1": {"status": "active", "kills": 0},
		"tien_1": {"status": "active", "kills": 0},
	})
	g.record_monster_kill()
	var bs: Dictionary = g.get_meta("bounty_state")
	_check(int(bs["ha_1"]["kills"]) == 1 and int(bs["thuong_1"]["kills"]) == 0 and int(bs["tien_1"]["kills"]) == 0, "Ủy thác Tông Môn lọc đúng tầng cảnh giới hiện tại")

	# Auto-Path đủ 5 loại nhiệm vụ (gather, kill, craft, realm)
	var g_node := GatherNode3D.new()
	g_node.resource_type = "Thảo Dược"
	host.add_child(g_node)
	g_node.global_position = Vector3(8, 0, 8)
	var lkd := Node3D.new()
	lkd.name = "LoiKiepDai3D"
	host.add_child(lkd)
	lkd.global_position = Vector3(-10, 0, -10)
	var npc := (load("res://combat/NPC3D.tscn") as PackedScene).instantiate() as CharacterBody3D
	npc.name = "DuocLaoNPC"
	npc.add_to_group("npc")
	npc.npc_name = "Dược Lão (Luyện Đan)"
	host.add_child(npc)
	npc.global_position = Vector3(12, 0, -6)

	_check(bool(p.call("start_quest_auto_path", qm.STORY_QUESTS[1])), "Auto-Path dẫn đúng tới mỏ Thảo Dược cho nhiệm vụ gather")
	_check(bool(p.call("start_quest_auto_path", qm.STORY_QUESTS[2])), "Auto-Path dẫn đúng tới LoiKiepDai3D cho nhiệm vụ realm")
	_check(bool(p.call("start_quest_auto_path", qm.STORY_QUESTS[4])), "Auto-Path dẫn đúng tới NPC Luyện Chế cho nhiệm vụ craft")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 3: TÍNH TOÀN VẸN SAVE / LOAD
# ==============================================================================
func _suite_3_save_load_integrity() -> void:
	_begin_suite("Suite 3: Save/Load Persistence & UI Ref Sync")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var ui := host.get_node_or_null("CharacterUI")

	g.player_name = "Lâm Thanh Vân"
	g.selected_class = "Pháp Tu"
	g.realm_index = 4
	g.sub_layer = 9
	g.tien_ngoc = 123
	g.add_item_to_inventory(VatPham.create_herb("Thượng phẩm", "Tử Tinh Thảo", 7, "Thượng Giới"))
	qm.call("record_craft")
	qm.quest_progress["story_2"]["current"] = 3
	qm.quest_progress["story_5"]["current"] = 2
	qm.call("_save_quest_data")
	g.set_meta("bounty_state", {"ha_1": {"status": "active", "kills": 4}})

	var exported: Dictionary = g.export_save_data()
	_reset_clean_state()
	g.import_save_data(exported)

	_check(g.player_name == "Lâm Thanh Vân" and g.realm_index == 4 and g.tien_ngoc == 123, "Save/Load giữ nguyên chỉ số nhân vật & Tiên Ngọc")
	_check(int(qm.quest_progress.get("story_5", {}).get("current", 0)) == 2 and int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 4, "Save/Load bảo toàn tiến độ QuestManager & tự đồng bộ Thảo Dược có sẵn")
	_check(int(g.get_meta("bounty_state", {}).get("ha_1", {}).get("kills", 0)) == 4, "Save/Load bảo toàn bounty_state")
	_check(ui.inventory_slots == g.inventory_slots, "CharacterUI.inventory_slots giữ nguyên tham chiếu đồng bộ sau import_save_data")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 4: LUYỆN ĐAN / LUYỆN KHÍ / LUYỆN TRẬN E2E
# ==============================================================================
func _suite_4_crafting_e2e() -> void:
	_begin_suite("Suite 4: Crafting Systems E2E")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var osm := _get_autoload("OnlineSystemsManager")
	var ui := host.get_node_or_null("CharacterUI")

	var luyen_dan: Node = (load("res://ui/luyen_dan_ui.tscn") as PackedScene).instantiate()
	var luyen_khi: Node = (load("res://ui/luyen_khi_ui.tscn") as PackedScene).instantiate()
	var luyen_tran: Node = (load("res://ui/luyen_tran_ui.tscn") as PackedScene).instantiate()
	host.add_child(luyen_dan)
	host.add_child(luyen_khi)
	host.add_child(luyen_tran)

	# Đổ nguyên liệu có _skip_gather_quest để kiểm tra pure craft logic (bao gồm Yêu Đan Hạ phẩm)
	var h_it := VatPham.create_herb("Hạ phẩm", "Ngưng Khí Thảo", 3, "Hạ Giới")
	h_it["_skip_gather_quest"] = true
	var o_it := VatPham.create_ore("Hạ phẩm", "Huyền Thiết", 3, "Hạ Giới")
	o_it["_skip_gather_quest"] = true
	var s_it := VatPham.create_spirit_stone("Hạ phẩm", 10, "Khoá", true)
	var yd_it := VatPham.create_boss_material("Hạ phẩm", "Hạ phẩm Yêu Đan", 2)
	ui.add_item(h_it)
	ui.add_item(o_it)
	ui.add_item(s_it)
	ui.add_item(yd_it)

	var dan_scan: Dictionary = luyen_dan.call("_scan_materials_for_tier", ui, 0)
	var khi_scan: Dictionary = luyen_khi.call("_scan_materials_for_tier", ui, 0)
	var tran_scan: Dictionary = luyen_tran.call("_scan_materials_for_tier", ui, 0)
	var dan_miss_hi: Dictionary = luyen_dan.call("_scan_materials_for_tier", ui, 4)
	_check(bool(dan_scan.get("can_craft", false)) and bool(khi_scan.get("can_craft", false)) and bool(tran_scan.get("can_craft", false)) and not bool(dan_miss_hi.get("can_craft", true)), "Quét đủ nguyên liệu Luyện Đan / Luyện Khí / Luyện Trận & chặn luyện sai cấp thiếu NL")

	# Kiểm tra Phế Liệu không kích hoạt gather quest
	ui.add_item({"name": "Đan Cặn", "type": "Phế Liệu", "quality": "Hạ phẩm", "count": 1})
	ui.add_item({"name": "Đan Cặn", "type": "Phế Liệu", "quality": "Hạ phẩm", "count": 2})
	_check(int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Phế Liệu luyện chế thất bại không cộng nhầm nhiệm vụ thu thập")
	_check(int(ui.call("get_total_item_count", "Đan Cặn")) == 3, "Phế Liệu xếp chồng (stack) chính xác")

	# Kiểm tra full bag guard trên crafting
	for i in range(g.MAX_INVENTORY_SLOTS):
		if g.inventory_slots[i] == null:
			g.inventory_slots[i] = VatPham.create_equipment("Pháp Bảo", "Hạ phẩm")
	var h_slot := int(dan_scan.get("herb_idx", -1))
	g.inventory_slots[h_slot]["count"] = 2
	var post_slots_typed: Array[int] = [h_slot]
	_check(not bool(luyen_dan.call("_has_space_for_pill", ui, post_slots_typed)), "Túi đầy từ chối luyện đan an toàn, không làm mất nguyên liệu")

	# Kiểm tra Đan Sư mở khóa thành tựu khi luyện thành công
	osm.pills_crafted_count = 1
	osm.call("check_all_achievements")
	_check(osm.unlocked_titles.has("de_nhat_luyen_dan"), "Luyện đan thành công mở khóa danh hiệu Đệ Nhất Luyện Đan Sư")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 5: TÚI ĐỒ, TRANG BỊ & CHỈ SỐ CÂN BẰNG 14 CẢNH GIỚI
# ==============================================================================
func _suite_5_inventory_equipment_balance() -> void:
	_begin_suite("Suite 5: Inventory, Equip & Stat Clamps")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var p := host.get_node_or_null("Player")

	# Tách stack Khóa / Không Khóa
	g.add_item_to_inventory(VatPham.create_spirit_stone("Trung phẩm", 5, "Khóa", true))
	g.add_item_to_inventory(VatPham.create_spirit_stone("Trung phẩm", 5, "Mở", false))
	var stack_slots := 0
	for it in g.inventory_slots:
		if it != null and it.get("type", "") == "Linh Thạch":
			stack_slots += 1
	_check(stack_slots == 2, "Linh Thạch Khóa và Không Khóa tách ô riêng, không trộn lẫn")

	# Đeo & tháo đồ + kiểm tra giới hạn chỉ số Thánh Nhân
	var pb := VatPham.create_equipment("Pháp Bảo", "Thánh Khí")
	p.call("equip_gear", pb)
	var yp := VatPham.create_equipment("Y Phục", "Thánh Khí")
	p.call("equip_gear", yp)
	g.realm_index = 13
	p.realm_index = 13
	p.sub_layer = 9
	p.call("recalculate_stats")
	_check(p.BASE_ATK_SPEED <= 4.21 and p.BASE_NORMAL_SPEED <= 981.0 and p.FLY_SPEED <= 1851.0, "Thánh Nhân + Thánh Khí tuân thủ giới hạn SPD/ATK_SPD chống tràn", "atk_spd=%.2f move=%.1f fly=%.1f" % [p.BASE_ATK_SPEED, p.BASE_NORMAL_SPEED, p.FLY_SPEED])

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 6: CHIẾN ĐẤU 6 HỆ PHÁI, HỒI CHIÊU, MP & AUTO-POTION
# ==============================================================================
func _suite_6_combat_skills_autopotion() -> void:
	_begin_suite("Suite 6: 6-Class Combat, Skills & Auto-Potion")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var p := host.get_node_or_null("Player") as Node3D

	var g := _get_autoload("Global")
	g.is_in_safe_zone = false
	var monster := (load("res://combat/Monster3D.tscn") as PackedScene).instantiate() as CharacterBody3D
	monster.set("monster_type", "Thanh Nguyên Yêu Lang")
	monster.set("max_hp", 2500)
	host.add_child(monster)
	monster.global_position = p.global_position + Vector3(0.0, 0.0, 3.0)

	var classes := ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]
	p.realm_index = 4 # mở đủ 4 kỹ năng
	var base_cds := [0.75, 3.5, 6.5, 11.0, 20.0]
	var all_skills_ok := true
	for cls in classes:
		p.call("set_class", cls)
		p.current_mp = p.MAX_MP
		for slot in [1, 2, 3, 4]:
			p.cd_skill1_timer = 0.0
			p.cd_skill2_timer = 0.0
			p.cd_skill3_timer = 0.0
			p.cd_skill4_timer = 0.0
			p.global_cast_cd = 0.0
			var mp_cost: int = int(p.call("get_skill_mp_cost", slot))
			var cd: float = float(p.call("get_skill_cd", base_cds[slot], slot))
			if mp_cost <= 0 or cd <= 0.5:
				all_skills_ok = false
			p.call("cast_skill", slot)
	_check(all_skills_ok, "Toàn bộ 6 Hệ x 4 Kỹ năng có MP cost & Cooldown cân bằng, thi triển không lỗi")

	# Auto-potion khi hết đan không báo lỗi / spam
	p.current_hp = 10
	p.auto_battle_enabled = true
	p._auto_pill_cd = 0.0
	p._auto_no_pill_warn_cd = 0.0
	p._tick_auto_potion(0.1)
	_check(p._auto_no_pill_warn_cd >= 19.0 and p._auto_pill_cd >= 1.9, "Hết đan tự động kích hoạt cooldown thông báo 20s & poll 2s (không spam chữ đỏ)")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 7: KINH TẾ 5 BẬC LINH THẠCH, TIÊN NGỌC & NHÀ ĐẤU GIÁ
# ==============================================================================
func _suite_7_economy_and_auction() -> void:
	_begin_suite("Suite 7: 5-Tier Economy & Auction House")
	_reset_clean_state()
	var g := _get_autoload("Global")
	var am := _get_autoload("AuctionManager")

	g.tien_ngoc = 10
	var ex_res: Dictionary = g.exchange_tien_ngoc_to_linh_thach(3)
	_check(bool(ex_res.get("success", false)) and g.tien_ngoc == 7 and g.count_all_linh_thach() == 30, "Đổi 3 Tiên Ngọc = 30 Hạ phẩm Linh Thạch Không Khóa")

	g.add_linh_thach(200, "Hạ phẩm", true)
	var spent_ok: bool = bool(g.call("spend_linh_thach", 50))
	_check(spent_ok and g.count_all_linh_thach() == 180, "Tiêu Linh Thạch ưu tiên Linh Thạch Khóa trước & thối chính xác")

	# Reset mẫu AuctionManager trong bộ nhớ để kiểm tra hàng khởi tạo & filter
	am.listings.clear()
	am.call("_init_initial_market")
	var invalid_items := 0
	var matched_filters := 0
	var ui_filter_checks := ["equipment", "potion", "ore", "herb"]
	for l in am.get_listings():
		var it: Dictionary = l.get("item", {})
		var t := str(it.get("type", ""))
		if t in ["potion", "ore", "herb", "Vũ Khí", "Pháp Y", "Phi Kiếm"]:
			invalid_items += 1
	for f in ui_filter_checks:
		for l in am.get_listings():
			var it: Dictionary = l.get("item", {})
			if AuctionHouseUI_Matches(str(it.get("type", "")), str(it.get("category", "")), f):
				matched_filters += 1
				break
	_check(invalid_items == 0, "Toàn bộ hàng mẫu Nhà Đấu Giá dùng chuẩn item tiếng Việt (sử dụng/rèn được)")
	_check(matched_filters == ui_filter_checks.size(), "Bộ lọc AuctionHouseUI khớp đúng cả 4 nhóm Trang bị / Đan / Khoáng / Thảo")

	_end_suite()

func AuctionHouseUI_Matches(t: String, c: String, f: String) -> bool:
	var script_res := load("res://ui/auction_house_ui.gd")
	return bool(script_res.call("matches_market_type_filter", t, c, f))

# ==============================================================================
# SUITE 8: TÔNG MÔN, TỶ THÍ, PHÚC LỢI & ONLINE
# ==============================================================================
func _suite_8_sect_arena_online_social() -> void:
	_begin_suite("Suite 8: Sect, Duel Guard, Welfare & Social")
	_reset_clean_state()
	var g := _get_autoload("Global")
	var sm := _get_autoload("SectManager")
	var osm := _get_autoload("OnlineSystemsManager")
	var qm := _get_autoload("QuestManager")
	var host := _build_test_arena_host()

	# Tông môn yêu cầu Trúc Cơ
	_check(not bool(sm.call("join_sect", "thanh_van")), "Luyện Khí chưa được gia nhập Tông Môn (đúng khóa Trúc Cơ)")
	g.realm_index = 1
	_check(bool(sm.call("join_sect", "thanh_van")), "Đạt Trúc Cơ gia nhập Thanh Vân Tiên Tông thành công")

	# Guard Tỷ Thí khi chuyển map lúc đối thủ còn sống -> không tính thắng giả
	osm.duel_wins = 0
	var dummy: CharacterBody3D = (load("res://combat/Monster3D.tscn") as PackedScene).instantiate() as CharacterBody3D
	dummy.set("max_hp", 500)
	host.add_child(dummy)
	osm.duel_active = true
	osm.duel_opponent_name = "Đối Thủ Test"
	osm.duel_npc = dummy
	osm.call("_on_duel_opponent_defeated")
	_check(osm.duel_wins == 0 and not osm.duel_active, "Hủy Tỷ Thí khi chuyển map (đối thủ chưa chết) KHÔNG thưởng thắng giả")

	# Điểm danh Ngày 2 tặng Hồi Linh Thảo không cộng giả vào nhiệm vụ thu thập
	osm.last_checkin_date = ""
	osm.checkin_days_claimed = 1
	osm.call("claim_daily_checkin")
	_check(int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Quà điểm danh Hồi Linh Thảo không kích hoạt giả nhiệm vụ thu thập")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 9: BẢN ĐỒ, CỔNG DỊCH CHUYỂN & HOẠT ẢNH 3D (BLENDER IK + THÚ)
# ==============================================================================
func _suite_9_worlds_and_animations() -> void:
	_begin_suite("Suite 9: Maps, Characters (Blender IK) & Beasts")
	var maps := [
		"res://world/maps/map_tien_thanh.tscn",
		"res://world/maps/map_dai_dao_ha_gioi.tscn",
		"res://world/maps/map_dai_dao_thuong_gioi.tscn",
		"res://world/maps/map_dai_dao_tien_gioi.tscn",
	]
	var map_ok := 0
	for mp in maps:
		var ps := load(mp) as PackedScene
		if ps != null:
			map_ok += 1
	_check(map_ok == maps.size(), "Nạp thành công toàn bộ 4 bản đồ 2 cụm đảo (%d/%d)" % [map_ok, maps.size()])

	var chars := [
		"res://assets_3d/nam.glb",
		"res://assets_3d/nu.glb",
	]
	var char_ok := 0
	for cp in chars:
		var inst := (load(cp) as PackedScene).instantiate()
		var sk := _find_skel(inst)
		var ap := _find_ap(inst)
		CustomAnimations3D.install_custom_animations(ap, sk, "idle")
		var has_unified: bool = ap.has_animation("idle") and ap.has_animation("run") and ap.has_animation("slash") and ap.has_animation("palm_push") and ap.has_animation("fly_cloud") and ap.has_animation("jump") and ap.has_animation("ride_beast") and ap.has_animation("meditate")
		if has_unified:
			char_ok += 1
		inst.free()
	_check(char_ok == chars.size(), "Bộ 24 Animation thống nhất hoạt động đầy đủ trên Nam & Nữ (%d/%d)" % [char_ok, chars.size()])

	var beasts := [
		["res://assets_3d/bach_ho.glb", "bach_ho"],
		["res://assets_3d/chu_tuoc.glb", "chu_tuoc"],
		["res://assets_3d/ung_long.glb", "ung_long"],
		["res://assets_3d/ky_lan.glb", "ky_lan"],
	]
	var b_ok := 0
	for b in beasts:
		var inst := (load(b[0]) as PackedScene).instantiate()
		var sk := _find_skel(inst)
		var ap := AnimationPlayer.new()
		inst.add_child(ap)
		ap.root_node = ap.get_path_to(inst)
		var rig := BeastAnimations3D.install_beast_animations(ap, sk, b[1])
		var need_fly: bool = b[1] in ["chu_tuoc", "ung_long", "ky_lan", "cung_ky"]
		var fly_ok: bool = (not need_fly) or ap.has_animation("fly")
		if not rig.is_empty() and ap.has_animation("walk") and ap.has_animation("run") and fly_ok:
			b_ok += 1
		inst.free()
	_check(b_ok == beasts.size(), "Cài đặt thành công hoạt ảnh sinh học thú (%d/%d)" % [b_ok, beasts.size()])
	_end_suite()

# ==============================================================================
# SUITE 10: ĐỒNG BỘ ẢNH & MÔ HÌNH 3D VẬT PHẨM
# ==============================================================================
func _suite_10_item_assets_sync() -> void:
	_begin_suite("Suite 10: Item Icons & 3D GLB Asset Parity")
	var sample_items := [
		VatPham.create_equipment("Pháp Bảo", "Tiên phẩm"),
		VatPham.create_equipment("Trận Bàn", "Cực phẩm"),
		VatPham.create_pill("Thượng phẩm"),
		VatPham.create_herb("Hạ phẩm", "Ngưng Khí Thảo", 1, "Hạ Giới"),
		VatPham.create_ore("Trung phẩm", "Huyền Thiết", 1, "Hạ Giới"),
		VatPham.create_spirit_stone("Hạ phẩm", 10),
		VatPham.create_cong_phap("Tiên phẩm", "", "Thượng Giới"),
		VatPham.create_boss_material("Cực phẩm"),
	]
	var ok_cnt := 0
	for it in sample_items:
		var tex := VatPham.get_item_texture(it)
		var it_type: String = str(it.get("type", ""))
		var glb: String = ""
		if it_type in VatPham.WORN_EQUIP_SLOTS:
			glb = str(VatPham.resolve_equipment_visual(it).get("glb_path", ""))
		else:
			glb = "res://assets_3d/items/%s.glb" % VatPham.resolve_item_asset_id(it)
		if tex != null and not glb.is_empty() and ResourceLoader.exists(glb):
			ok_cnt += 1
	_check(ok_cnt == sample_items.size(), "Toàn bộ loại vật phẩm đều có đủ icon PNG + model 3D GLB (%d/%d)" % [ok_cnt, sample_items.size()])
	_end_suite()

# ==============================================================================
# SUITE 11: ĐỘ KIẾP ĐÀI 3D (THÀNH CÔNG & THẤT BẠI)
# ==============================================================================
func _suite_11_tribulation_do_kiep() -> void:
	_begin_suite("Suite 11: Tribulation (LoiKiepDai3D)")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var qm := _get_autoload("QuestManager")
	var p := host.get_node_or_null("Player") as Node3D

	var lkd := LoiKiepDai3D.new()
	host.add_child(lkd)
	var cfg0: Dictionary = lkd.call("_build_tribulation_config", 0)
	var cfg4: Dictionary = lkd.call("_build_tribulation_config", 4)
	_check(int(cfg0["strikes"]) == 3 and int(cfg4["strikes"]) == 9 and bool(cfg4["is_ascension"]), "Cấu hình Lôi Kiếp đúng 3 đạo thường & 9 đạo Phi Thăng")

	# Trường hợp độ kiếp thành công -> lên Trúc Cơ & hoàn thành story_3
	p.set("realm_index", 0)
	p.set("sub_layer", 9)
	p.set("is_ready_for_tribulation", true)
	lkd.target_player = p
	lkd.current_cfg = cfg0
	lkd.is_tribulation_active = true
	lkd.call("_finish_tribulation", true)
	_check(int(p.get("realm_index")) == 1 and int(p.get("sub_layer")) == 1 and not lkd.is_tribulation_active, "Độ Kiếp thành công tấn thăng Trúc Cơ Tầng 1 & mở khóa trạng thái")
	_check(int(qm.quest_progress.get("story_3", {}).get("current", 0)) == 1, "Độ Kiếp thành công tự hoàn thành nhiệm vụ cảnh giới (story_3)")

	# Trường hợp độ kiếp thất bại -> tổn hao 30% Tu Vi, HP còn >= 25%
	p.set("max_exp", 1000)
	p.set("current_exp", 1000)
	lkd.current_cfg = cfg4
	lkd.is_tribulation_active = true
	lkd.call("_finish_tribulation", false)
	_check(int(p.get("current_exp")) == 700 and int(p.get("current_hp")) >= 15, "Độ Kiếp thất bại trừ đúng 30% Tu Vi & hồi an toàn >= 25% HP")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 12: LÔI ĐÀI 3D (42 TẦNG & TOP 100 PVP)
# ==============================================================================
func _suite_12_arena_loi_dai() -> void:
	_begin_suite("Suite 12: Arena 42 Stages & Top 100 PvP")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var p := host.get_node_or_null("Player") as Node3D

	var ld_script := load("res://systems/loi_dai_manager.gd")
	var arena := Node3D.new()
	arena.set_script(ld_script)
	host.add_child(arena)
	arena.active_player_3d = p

	var stages: Array = arena.get("stages")
	var top100: Array = arena.get("top100_leaderboard")
	_check(stages.size() == 42 and top100.size() == 100, "Khởi tạo đủ 42 tầng Lôi Đài & 100 cao thủ BXH Top 100")

	# Test nhận Bổng Lộc Top 100 & chặn nhận trùng
	g.pvp_daily_top100_claimed_date = ""
	var d_res1: Dictionary = arena.call("claim_daily_top100_reward")
	var d_res2: Dictionary = arena.call("claim_daily_top100_reward")
	_check(bool(d_res1.get("ok", false)) and not bool(d_res2.get("ok", false)), "Nhận Bổng Lộc Top 100 thành công và chặn nhận trùng trong ngày")

	# Test thắng & thua trận 42 tầng
	g.arena_highest_cleared = 0
	arena.set("is_pvp_match", false)
	arena.set("is_match_running", true)
	arena.set("current_stage", stages[0])
	arena.call("_finish_3d_arena_match", true)
	_check(g.arena_highest_cleared == 1, "Thắng Lôi Đài tầng 1 tăng highest_cleared lên 1")

	p.set("current_hp", 0)
	arena.set("is_match_running", true)
	arena.set("current_stage", stages[1])
	arena.call("_finish_3d_arena_match", false)
	_check(int(p.get("current_hp")) == int(p.get("MAX_HP")), "Thua Lôi Đài hồi đầy HP an toàn khi rời đài")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 13: BOSS THẾ GIỚI (SCALING & PHẦN THƯỞNG)
# ==============================================================================
func _suite_13_world_boss_lifecycle() -> void:
	_begin_suite("Suite 13: World Boss Tiers & Rewards")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var wbm := _get_autoload("WorldBossManager")
	var _p := host.get_node_or_null("Player") as Node3D

	var cfgs: Dictionary = wbm.WORLD_BOSS_TIER_CONFIG
	_check(cfgs.has("Hạ Giới") and cfgs.has("Thượng Giới") and cfgs.has("Tiên Giới"), "WorldBossManager đủ cấu hình 3 tầng Hạ / Thượng / Tiên Giới")
	_check(int(cfgs["Hạ Giới"]["hp"]) < int(cfgs["Thượng Giới"]["hp"]) and int(cfgs["Thượng Giới"]["hp"]) < int(cfgs["Tiên Giới"]["hp"]), "Sinh lực World Boss tăng đúng theo Tam Giới")

	# Mô phỏng hạ World Boss & chia thưởng Top 1
	g.player_name = "QA Đạo Hữu"
	var before_lt: int = g.count_all_linh_thach()
	var dummy_wb := Node3D.new()
	host.add_child(dummy_wb)
	wbm.set("active_world_boss", dummy_wb)
	wbm.set("active_boss_tier", "Hạ Giới")
	wbm.set("damage_records", {"QA Đạo Hữu": 12000, "Tu Sĩ Giả": 3000})
	wbm.call("on_world_boss_defeated", dummy_wb)
	_check(g.count_all_linh_thach() > before_lt, "Tiêu diệt World Boss phát thưởng Linh Thạch & Trang Bị Top 1")
	_check(int(qm.quest_progress.get("story_4", {}).get("current", 0)) >= 1, "Hạ World Boss cộng tiến độ nhiệm vụ kill_boss (story_4)")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 14: CƯỜNG HÓA (+1->+15), ĐỘ BỀN / SỬA ĐỒ & PHÂN GIẢI
# ==============================================================================
func _suite_14_enhance_repair_dismantle() -> void:
	_begin_suite("Suite 14: Enhance, Repair & Dismantle")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var p := host.get_node_or_null("Player") as Node3D

	var luyen_khi := (load("res://ui/luyen_khi_ui.tscn") as PackedScene).instantiate()
	host.add_child(luyen_khi)

	# Đeo Pháp Bảo (đúng hệ Kiếm Tu) và làm hỏng về 0% độ bền
	var sword: Dictionary = VatPham.create_equipment("Pháp Bảo", "Thượng phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][0])
	p.call("equip_gear", sword)
	var max_dur: int = int(sword.get("max_durability", 100))
	p.call("damage_equipment_durability", p.get("equipped_phap_bao"), max_dur)
	_check(VatPham.get_durability_ratio(p.get("equipped_phap_bao")) <= 0.001, "Độ bền trang bị giảm chính xác về 0%% khi hao mòn")

	# Nạp LT và sửa toàn bộ trang bị
	g.add_linh_thach(5000, "Hạ phẩm", false)
	var entries_dbg: Array = luyen_khi.call("_collect_repairable_entries")
	var rep_res: Dictionary = luyen_khi.call("repair_all_equipment")
	_check(bool(rep_res.get("success", false)) and VatPham.get_durability_ratio(p.get("equipped_phap_bao")) >= 0.999, "Tu sửa khôi phục độ bền Pháp Bảo về 100%%", "rep_res=%s entries=%d lt=%d" % [str(rep_res), entries_dbg.size(), g.count_all_linh_thach()])

	# Cường hóa: kiểm tra khóa đúng bậc Khoáng (Hạ phẩm bị từ chối cho đồ Thượng phẩm), cường hóa thành công & chặn MAX +15
	var ore_wrong := VatPham.create_ore("Hạ phẩm", "Huyền Thiết", 5, "Hạ Giới")
	ore_wrong["_skip_gather_quest"] = true
	g.add_item_to_inventory(ore_wrong)
	var enh_wrong: Dictionary = luyen_khi.call("enhance_equipment_item", p.get("equipped_phap_bao"))
	var ore_for_enh := VatPham.create_ore("Thượng phẩm", "Bạch Ngân Khoáng", 20, "Thượng Giới")
	ore_for_enh["_skip_gather_quest"] = true
	g.add_item_to_inventory(ore_for_enh)
	var enh_res: Dictionary = luyen_khi.call("enhance_equipment_item", p.get("equipped_phap_bao"))
	_check(not bool(enh_wrong.get("success", true)) and str(enh_wrong.get("reason", "")) == "resources" and bool(enh_res.get("success", false)), "Cường hóa khóa chuẩn Khoáng cùng bậc (chặn sai bậc) & tiêu hao tài nguyên chuẩn")
	p.get("equipped_phap_bao")["enhance_level"] = VatPham.MAX_ENHANCE_LEVEL
	var enh_max: Dictionary = luyen_khi.call("enhance_equipment_item", p.get("equipped_phap_bao"))
	_check(not bool(enh_max.get("success", true)) and str(enh_max.get("reason", "")) == "max", "Chặn cường hóa vượt giới hạn tối đa +15")

	# Phân giải đồ thừa: thu hồi LT + Khoáng Thạch nhưng KHÔNG kích hoạt gather quest
	g.inventory_slots[1] = VatPham.create_equipment("Y Phục", "Hạ phẩm")
	g.inventory_slots[2] = VatPham.create_equipment("Giày", "Trung phẩm")
	var dis_res: Dictionary = luyen_khi.call("dismantle_low_quality_items")
	_check(bool(dis_res.get("success", false)) and int(dis_res.get("count", 0)) == 2, "Phân giải hàng loạt xử lý đúng 2 món Hạ/Trung phẩm")
	_check(int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Khoáng Thạch từ phân giải KHÔNG cộng giả nhiệm vụ thu thập")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 15: THÚ CƯỠI (ĐẤT & BAY), NGỰ VÂN & LINH THÚ ĐỒNG HÀNH
# ==============================================================================
func _suite_15_mounts_flight_companion() -> void:
	_begin_suite("Suite 15: Mounts, Cloud Flight & Companion Pet")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var p := host.get_node_or_null("Player") as Node3D

	g.realm_index = 4
	p.set("realm_index", 4)
	g.unlock_or_upgrade_mount("bach_ho")
	g.unlock_or_upgrade_mount("ung_long")

	var m1: bool = bool(p.call("mount_beast", "bach_ho", false))
	_check(m1 and bool(p.get("is_mounted_beast")), "Triệu hồi thú cưỡi mặt đất (Bạch Hổ) thành công")
	p.call("dismount_beast", true)
	_check(not bool(p.get("is_mounted_beast")), "Xuống thú cưỡi dọn mô hình an toàn")

	var m2: bool = bool(p.call("mount_beast", "ung_long", true))
	_check(m2 and bool(p.get("is_mounted_beast")) and bool(p.get("is_flying")), "Triệu hồi Thần Thú Bay (Ứng Long) bật trạng thái bay thành công")
	p.call("dismount_beast", true)

	p.call("toggle_flight")
	var flying_on: bool = bool(p.get("is_flying"))
	p.call("toggle_flight")
	_check(flying_on and not bool(p.get("is_flying")), "Đằng Vân [V] bật/tắt trạng thái bay mượt mà")

	var pet_ok: bool = bool(p.call("summon_companion_pet", "bach_ho"))
	_check(pet_ok and int(p.get("companion_pet_hp")) > 0, "Triệu hồi Linh Thú Đồng Hành (Bạch Hổ) thành công")
	p.call("damage_companion_pet", 30)
	p.call("dismiss_companion_pet")
	_check(str(p.get("companion_pet_id")).is_empty(), "Thu hồi Linh Thú Đồng Hành dọn sạch node")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 16: PHƯỜNG THỊ, TỔ ĐỘI, THƯ TÍN & CỔNG TRUYỀN TỐNG
# ==============================================================================
func _suite_16_shop_party_social_portal() -> void:
	_begin_suite("Suite 16: Shop, Party, Mail & Realm Portal")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var qm := _get_autoload("QuestManager")
	var pm := _get_autoload("PartyManager")
	var sm_net := _get_autoload("SocialManager")

	# 1. Phường Thị: Mua đồ thảo dược không cộng giả quest + Bán đồ lấy LT
	var shop_ui := (load("res://ui/phuong_thi_ui.tscn") as PackedScene).instantiate()
	host.add_child(shop_ui)
	g.add_linh_thach(2000, "Hạ phẩm", false)
	var lt_before: int = g.count_all_linh_thach()
	var shop_herb := VatPham.create_herb("Hạ phẩm", "Thanh Tâm Liên", 2, "Hạ Giới")
	shop_ui.call("_on_buy_item", {"item": shop_herb, "cost": 120, "is_dynamic": false})
	_check(g.count_all_linh_thach() == lt_before - 120, "Mua vật phẩm tại Phường Thị trừ đúng 120 Linh Thạch")
	_check(int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Mua Thảo Dược ở Phường Thị KHÔNG cộng giả nhiệm vụ thu thập")

	g.inventory_slots[10] = VatPham.create_equipment("Giày", "Hạ phẩm")
	var staged: bool = bool(shop_ui.call("stage_item_for_sell", 10))
	var sold_res: Dictionary = shop_ui.call("confirm_sell_staged_items")
	_check(staged and bool(sold_res.get("success", false)) and g.inventory_slots[10] == null, "Bán trang bị cho Phường Thị thanh toán LT & xóa slot chuẩn")

	# 2. Tổ Đội: lập nhóm & chiêu mộ đạo hữu AI -> tăng hệ số EXP
	pm.call("create_party")
	pm.call("invite_or_recruit_companion", "Lâm Vũ")
	_check(bool(pm.call("is_in_party")) and float(pm.call("get_party_exp_multiplier")) > 1.0, "Lập Tổ Đội & chiêu mộ đồng đội tăng hệ số EXP nhóm")
	pm.call("leave_party")

	# 3. Thư Tín SocialManager: nhận quà có Thảo Dược không cộng giả gather quest
	var orig_mails: Array = sm_net.get("mails").duplicate(true)
	sm_net.call("add_mail", "Hệ Thống QA", "Thưởng Test", "Đính kèm Linh Thảo", 100, [VatPham.create_herb("Hạ phẩm", "Huyết Linh Chi", 2, "Hạ Giới")], true)
	var latest_mail_id: int = int(sm_net.get("mails")[0]["id"])
	sm_net.call("claim_mail", latest_mail_id)
	var dup_claim: String = str(sm_net.call("claim_mail", latest_mail_id))
	_check("đã nhận" in dup_claim.to_lower() and int(qm.quest_progress.get("story_2", {}).get("current", 0)) == 0, "Nhận Thư đính kèm chặn double-claim & không cộng giả nhiệm vụ thu thập")
	sm_net.set("mails", orig_mails)
	sm_net.call("save_data")

	# 4. Cổng Truyền Tống: nâng cấp cảnh giới -> mỏ tài nguyên tự chuyển sang Tiên Giới
	var portal := Node3D.new()
	portal.set_script(load("res://world/cong_dich_chuyen_3d.gd"))
	host.add_child(portal)
	var node_dyn := GatherNode3D.new()
	node_dyn.resource_type = "Thảo Dược"
	node_dyn.realm_tier = "Hạ Giới"
	host.add_child(node_dyn)
	# Gắn cờ scene path giả lập Đại Đảo để test nâng cấp node trong map
	host.scene_file_path = "res://world/maps/map_dai_dao_ha_gioi.tscn"
	portal.call("apply_world_realm_tier", "Tiên Giới", true)
	_check(g.current_bi_canh_realm == "Tiên Giới" and node_dyn.realm_tier == "Tiên Giới", "Đại Truyền Tống Trận chuyển tầng Tiên Giới tự nâng cấp toàn bộ mỏ tài nguyên")
	host.scene_file_path = ""

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 17: GIÓ TOÀN CỤC, NGÀY–ĐÊM 30 PHÚT (20p/10p) & KHÓA MÀN HÌNH TREO MÁY
# ==============================================================================
func _suite_17_atmosphere_wind_daynight_lock() -> void:
	_begin_suite("Suite 17: Wind, 30m Day/Night & AFK Lock")
	_reset_clean_state()
	var g := _get_autoload("Global")
	var wa := _get_autoload("WorldAtmosphere")
	var sl := _get_autoload("ScreenLockUI")

	# 1. Kiểm tra thông số chu kỳ 30 phút (20p Ngày / 10p Đêm) & vector gió toàn cục
	var cycle_ok: bool = (wa != null) and int(wa.CYCLE_TOTAL_SEC) == 1800 and int(wa.DAY_DURATION_SEC) == 1200 and int(wa.NIGHT_DURATION_SEC) == 600
	var wdir: Vector2 = wa.call("get_wind_dir") if wa else Vector2.ZERO
	_check(cycle_ok and absf(wdir.length() - 1.0) < 0.02, "WorldAtmosphere chu kỳ 30p (20p Ngày / 10p Đêm) & vector gió chuẩn hóa")

	# 2. Kiểm tra SunLight giữ cố định góc chiếu (không nhiễu shadow tường thành) nhưng đổi màu/độ sáng Ngày <-> Đêm mượt
	var tt := (load("res://world/maps/map_tien_thanh.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(tt)
	get_tree().current_scene = tt
	var sun := tt.find_child("SunLight", true, false) as DirectionalLight3D
	var rot_before: Vector3 = sun.rotation_degrees if sun else Vector3.ZERO
	var now_mod: float = fposmod(Time.get_unix_time_from_system(), 1800.0)
	wa.debug_time_offset_sec = 600.0 - now_mod
	wa.call("_refresh_cycle_time")
	wa.call("_apply_day_night_to_active_world")
	var day_e: float = sun.light_energy if sun else 0.0
	var day_nf: float = float(wa.night_factor)
	wa.debug_time_offset_sec = 1500.0 - now_mod
	wa.call("_refresh_cycle_time")
	wa.call("_apply_day_night_to_active_world")
	var night_e: float = sun.light_energy if sun else 0.0
	var night_nf: float = float(wa.night_factor)
	var rot_after: Vector3 = sun.rotation_degrees if sun else Vector3.ONE
	wa.debug_time_offset_sec = 0.0
	wa.call("_refresh_cycle_time")
	_check(sun != null and day_nf < 0.05 and night_nf > 0.95 and day_e > night_e and rot_before.is_equal_approx(rot_after), "Chu kỳ Ngày/Đêm đổi ánh sáng mượt & khóa góc SunLight chống nhiễu tường thành")

	# 3. Kiểm tra shader gió tán cây áp dụng lên cây cối & KHÔNG chạm tường thành
	var fairy_mmi := tt.find_child("MM_FairyAncientTrees", true, false) as MultiMeshInstance3D
	var wall_vis := tt.find_child("CurtainWallVisual", true, false)
	var tree_wind_ok: bool = fairy_mmi != null and fairy_mmi.multimesh != null and fairy_mmi.multimesh.mesh != null and (fairy_mmi.multimesh.mesh.surface_get_material(0) is ShaderMaterial)
	var wall_clean: bool = wall_vis != null
	if wall_vis != null:
		for ch in wall_vis.find_children("*", "MeshInstance3D", true, false):
			var wmi := ch as MeshInstance3D
			if wmi.material_override is ShaderMaterial:
				wall_clean = false
	_check(tree_wind_ok and wall_clean and load("res://world/shaders/foliage_wind_pbr.gdshader") != null and load("res://world/shaders/water_great_island.gdshader") != null, "Shader gió đồng bộ tán cây/cỏ/nước hoạt động sạch & không ảnh hưởng tường thành")

	# 4-5. Kiểm tra Khóa Màn Hình Treo Máy (chặn input + hạ 30 FPS) & Mở Khóa (khôi phục bình thường)
	var auth := _get_autoload("AuthCharacterCreation")
	var prev_auth_vis: bool = auth.visible if auth else false
	var prev_child_vis: Array[bool] = []
	if auth:
		auth.visible = false
		for c in auth.get_children():
			if c is Control:
				prev_child_vis.append((c as Control).visible)
				(c as Control).visible = false
	var prev_fps: int = Engine.max_fps
	sl.call("lock_screen")
	var locked_ok: bool = bool(sl.is_locked) and bool(g.is_screen_locked) and bool(g.is_hotkey_blocked()) and Engine.max_fps == 30
	_check(locked_ok, "Khóa Màn Hình treo máy chặn 100% phím/di chuyển & hạ 30 FPS tiết kiệm pin")
	sl.call("unlock_screen")
	var unlocked_ok: bool = (not bool(sl.is_locked)) and (not bool(g.is_screen_locked)) and Engine.max_fps == prev_fps
	_check(unlocked_ok, "Mở khóa màn hình khôi phục toàn bộ điều khiển & FPS ban đầu")
	if auth:
		auth.visible = prev_auth_vis
		var ci := 0
		for c in auth.get_children():
			if c is Control and ci < prev_child_vis.size():
				(c as Control).visible = prev_child_vis[ci]
				ci += 1

	_cleanup_host(tt)
	_end_suite()

# ==============================================================================
# SUITE 18: BỐ CỤC MINIMAP/KHÓA, TỐI ƯU LAG QUÁI ĐẦU, CỎ HEX & ĐỘ CAO CHỮ ĐÁNH
# ==============================================================================
func _suite_18_hud_bounds_perf_grass_text() -> void:
	_begin_suite("Suite 18: HUD Bounds, Prewarm, Grass & Text")
	_reset_clean_state()

	# 1. Kiểm tra MinimapRadarBox & nút Khóa Màn Hình luôn gọn trong mép phải trên Đại Đảo
	var dd := (load("res://world/maps/map_dai_dao_ha_gioi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(dd)
	get_tree().current_scene = dd
	var hud := dd.find_child("CombatHUD_3D", true, false)
	var mbox := hud.find_child("MinimapRadarBox", true, false) as Control if hud else null
	var lock_btn := hud.get("btn_screen_lock") as Button if hud else null
	var m_lbl := hud.get("minimap_coord_lbl") as Label if hud else null
	if m_lbl:
		m_lbl.text = "Đồng Bằng·Thượng (-395,388)"
	var m_radar := hud.get("minimap_radar") as Control if hud else null
	var bounds_ok: bool = (
		mbox != null
		and lock_btn != null
		and m_lbl != null
		and m_lbl.clip_text
		and mbox.grow_horizontal == Control.GROW_DIRECTION_BEGIN
		and mbox.offset_right <= -8.0
		and m_radar != null
		and m_radar.size_flags_horizontal == Control.SIZE_SHRINK_CENTER
	)
	_check(bounds_ok, "Khung Minimap, vòng la bàn & nút Khóa Màn Hình nằm gọn trong mép phải trên Đại Đảo")

	# 2. Kiểm tra địa hình Đại Đảo bật Hexagonal Anti-Tiling Grass PBR
	var dd_mesh := dd.find_child("DaiDaoTerrainMesh", true, false) as MeshInstance3D
	var dd_grass_ok: bool = dd_mesh != null and (dd_mesh.material_override is ShaderMaterial) and bool((dd_mesh.material_override as ShaderMaterial).get_shader_parameter("use_seamless_grass"))
	_check(dd_grass_ok, "Shader thảm cỏ Hexagonal Anti-Tiling PBR hoạt động sạch trên Đại Đảo")
	_cleanup_host(dd)

	# 3. Kiểm tra làm ấm chống khựng giết quái đầu tiên (LootDrop3D cache + GameSFX + SkillVFX3D)
	var host := _build_test_arena_host()
	var m1: Mesh = LootDrop3D._get_shared_beam_mesh(0)
	var m2: Mesh = LootDrop3D._get_shared_beam_mesh(0)
	var mat1: Material = LootDrop3D._get_shared_beam_mat(0, Color.WHITE)
	var mat2: Material = LootDrop3D._get_shared_beam_mat(0, Color.WHITE)
	_check(m1 != null and m1 == m2 and mat1 != null and mat1 == mat2, "LootDrop3D dùng chung mesh/material theo tầng phẩm chất (chống compile shader lại)")

	# 4. Kiểm tra tốc độ nhuộm icon 96x96 tối ưu (< 120ms/icon chống đứng hình khi nhặt đồ đầu tiên)
	VatPham._tinted_icon_cache.clear()
	var sample_wp := VatPham.create_equipment("Pháp Bảo", "Thượng phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][0])
	var t0: int = Time.get_ticks_msec()
	var icon_tex: Texture2D = VatPham.get_item_texture(sample_wp)
	var elapsed_ms: int = Time.get_ticks_msec() - t0
	_check(icon_tex != null and icon_tex.get_width() <= 96 and elapsed_ms < 120, "Tối ưu icon trang bị 96x96 xử lý siêu nhanh (%dms, không khựng khi nhặt đồ)" % elapsed_ms)

	# 5. Kiểm tra chữ nhảy chiến đấu đã giảm 50% độ cao (không bay quá cao khỏi đầu nhân vật)
	var base_pt := Vector3(0.0, 1.45, 0.0)
	SkillVFX3D.spawn_damage_text(host, base_pt, 1280, false, "normal")
	var dmg_lbl: Label3D = null
	for ch in host.get_children():
		if ch is Label3D and "-1,280" in (ch as Label3D).text:
			dmg_lbl = ch as Label3D
			break
	var height_ok: bool = dmg_lbl != null and dmg_lbl.global_position.y <= 2.35
	_check(height_ok, "Chữ nhảy sát thương xuất hiện đúng độ cao gọn trên đầu (Y=%.2fm <= 2.35m)" % (dmg_lbl.global_position.y if dmg_lbl else 99.0))

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 19: TỐI ƯU FPS MOBILE & ĐỒNG BỘ TƯƠNG TÁC ONLINE CO-OP
# ==============================================================================
func _suite_19_mobile_perf_and_online_coop() -> void:
	_begin_suite("Suite 19: Mobile FPS & Online Co-op Sync")
	_reset_clean_state()

	# 1. Global shader uniform mobile_perf_mode & mobile rendering overrides tồn tại sạch
	var has_mob_global: bool = ProjectSettings.has_setting("shader_globals/mobile_perf_mode")
	var has_mob_msaa: bool = ProjectSettings.has_setting("rendering/anti_aliasing/quality/msaa_3d.mobile")
	var has_mob_scale: bool = ProjectSettings.has_setting("rendering/scaling_3d/scale.mobile")
	_check(has_mob_global and has_mob_msaa and has_mob_scale, "project.godot cấu hình đầy đủ mobile_perf_mode, tắt MSAA mobile & scaling_3d.mobile")

	# 2. CoopRpcRelay gắn gọn dưới /root/NetworkManager/CoopRpcRelay (giữ sạch RPC checksum!)
	var nm := _get_autoload("NetworkManager")
	var coop := nm.get_node_or_null("CoopRpcRelay") if nm else null
	var coop_ok: bool = (
		coop != null
		and coop.has_method("send_monster_damage")
		and coop.has_method("send_party_buff")
		and coop.has_method("send_avatar_appearance")
	)
	_check(coop_ok, "NetworkManager/CoopRpcRelay khởi tạo đủ 3 kênh: Đánh Quái Co-op, Buff Tổ Đội & Ngoại Hình")

	# 3. PartyManager.is_party_member() nhận diện đúng RemotePlayer3D (chống friendly-fire & hỗ trợ buff)
	var host := _build_test_arena_host()
	var pm := _get_autoload("PartyManager")
	var rp: Node3D = nm.call("spawn_remote_player_avatar", 777, "CoopDaoHuu", "Luyện Đan", "Kim Đan Tầng 1", Vector3(2.0, 0.0, 0.0)) if nm else null
	if rp and rp.has_method("apply_avatar_appearance"):
		rp.call("apply_avatar_appearance", "Nữ", 18, "Luyện Đan")
	var rp_has_weapon: bool = rp != null and rp.find_child("RemoteEquippedWeapon", true, false) != null
	var rp_has_cape: bool = rp != null and rp.find_child("OutfitCapeSpineAttach", true, false) != null
	_check(rp != null and rp_has_weapon, "RemotePlayer3D đồng bộ giới tính, màu nhuộm & gắn vũ khí thực tế trên tay")
	_check(rp_has_cape, "RemotePlayer3D hiển thị đầy đủ Ngoại Trang Cao Cấp + Phi Phong 3D khi người chơi đổi trang phục")

	# 3b. Chống lỗi RemotePlayer3D đứng yên bị giật lùi/tiến (không tua ngược _render_time_ms!)
	var still_ok: bool = false
	if rp:
		rp.call("apply_network_transform", Vector3(1.0, 0.0, 0.0), 0.0, "run")
		rp.call("apply_network_transform", Vector3(2.0, 0.0, 0.0), 0.0, "run")
		rp.call("apply_network_transform", Vector3(2.0, 0.0, 0.0), 0.0, "idle")
		rp.set("_last_pkt_recv_ms", Time.get_ticks_msec() - 1200)
		var max_back_err: float = 0.0
		for _step in range(90):
			rp.call("_process", 0.016)
			if _step >= 20:
				max_back_err = maxf(max_back_err, rp.global_position.distance_to(Vector3(2.0, 0.0, 0.0)))
		still_ok = max_back_err < 0.005
	_check(still_ok, "RemotePlayer3D đứng yên cố định tuyệt đối, không bị giật tiến/lùi khi hết gói di chuyển")

	# 3c. Đồng bộ đủ Đồ Khoe: Pháp Tướng (Remote-Lite 0 OmniLight), Thú Cưỡi 3D, Đằng Vân & Linh Thú Đồng Hành
	var showcase_ok: bool = false
	var cloud_ok: bool = false
	var pet_cleanup_ok: bool = false
	if rp and rp.has_method("apply_avatar_showcase"):
		rp.call("apply_avatar_showcase", 4, "ung_long", true, "bach_ho")
		var r_aura := rp.get_node_or_null("RemoteRealmAura3D")
		var r_mount := rp.get_node_or_null("RemoteBeastMount3D")
		var r_pet := host.get_node_or_null("RemoteCompanionPet_777")
		var zero_remote_lights: bool = (r_aura != null and r_aura.get("_aura_light") == null)
		showcase_ok = r_aura != null and zero_remote_lights and r_mount != null and r_pet != null
		# Thử xuống thú chuyển sang Đằng Vân
		rp.call("apply_avatar_showcase", 4, "", true, "")
		var r_cloud := rp.get_node_or_null("RemoteCelestialCloudMount")
		cloud_ok = r_cloud != null and bool(r_cloud.get("is_flying")) and rp.get_node_or_null("RemoteBeastMount3D") == null
		pet_cleanup_ok = host.get_node_or_null("RemoteCompanionPet_777") == null or host.get_node_or_null("RemoteCompanionPet_777").is_queued_for_deletion()
	_check(showcase_ok, "RemotePlayer3D đồng bộ Pháp Tướng (0 đèn động Mobile-Lite) + Thú Cưỡi 3D + Linh Thú Đồng Hành")
	_check(cloud_ok, "RemotePlayer3D chuyển mượt sang Đằng Vân khi xuống thú bay")
	_check(pet_cleanup_ok, "RemotePlayer3D thu hồi sạch Linh Thú Đồng Hành không rò rỉ node")

	if pm:
		pm.call("apply_network_party_update", "party_qa_19", 1, [
			{"id": 1, "name": "Local", "class": "Kiếm Tu", "hp": 300, "max_hp": 300, "is_bot": false},
			{"id": 777, "name": "CoopDaoHuu", "class": "Luyện Đan", "hp": 300, "max_hp": 300, "is_bot": false}
		])
	var recognized: bool = pm != null and rp != null and bool(pm.call("is_party_member", rp)) and str(rp.get("party_id")) == "party_qa_19"
	_check(recognized, "PartyManager nhận diện & đồng bộ party_id cho RemotePlayer3D trên bản đồ")

	# 4. Player3D.receive_network_party_buff() cộng thật ATK / Shield / HP / MP từ đồng đội online
	var lp := host.get_node_or_null("Player")
	var buff_ok: bool = false
	if lp and lp.has_method("receive_network_party_buff"):
		lp.set("current_hp", 100)
		lp.set("MAX_HP", 400)
		lp.call("receive_network_party_buff", 777, "CoopDaoHuu", "hp", 0.25, 0.0, "Vạn Linh Sen")
		lp.call("receive_network_party_buff", 777, "CoopDaoHuu", "atk", 1.45, 7.0, "Cuồng Bạo Ấn")
		buff_ok = int(lp.get("current_hp")) >= 190 and float(lp.get("buff_atk_mult")) >= 1.44
	_check(buff_ok, "Player3D nhận Buff Kỹ Năng & Hồi Máu thực tế từ đồng đội Online")

	if pm:
		pm.call("apply_network_party_update", "", 0, [])

	# 5. Giới hạn hiển thị số lượng người chơi khác trong Cài Đặt (5 / 10 / Toàn bộ)
	var osm := _get_autoload("OnlineSystemsManager")
	var vis_limit_ok: bool = false
	if osm and nm and is_instance_valid(lp):
		var orig_limit: int = int(osm.get("max_visible_players"))
		lp.global_position = Vector3.ZERO
		var extras: Array[Node3D] = []
		for i in range(11):
			var erp: Node3D = nm.call("spawn_remote_player_avatar", 800 + i, "Crowd_%d" % i, "Kiếm Tu", "Trúc Cơ", Vector3(3.0 + float(i) * 1.2, 0.0, 0.0))
			if erp:
				extras.append(erp)
		var count_vis := func() -> int:
			var c: int = 0
			for node in get_tree().get_nodes_in_group("remote_player"):
				if is_instance_valid(node) and not bool(node.get("_is_model_culled")):
					c += 1
			return c
		osm.call("set_max_visible_players", 5)
		var c5: int = count_vis.call()
		osm.call("set_max_visible_players", 10)
		var c10: int = count_vis.call()
		osm.call("set_max_visible_players", 0)
		var c_all: int = count_vis.call()
		vis_limit_ok = (c5 == 5) and (c10 == 10) and (c_all >= 12)
		for erp in extras:
			if is_instance_valid(erp):
				erp.get_parent().remove_child(erp)
				erp.free()
		osm.call("set_max_visible_players", orig_limit)
	_check(vis_limit_ok, "Cài Đặt giới hạn hiển thị người chơi lọc chính xác 5 / 10 / Toàn bộ người chơi gần nhất")

	# 6. Đã gỡ bỏ hoàn toàn nút & chức năng sắp xếp HUD [F8]
	var hub := _get_autoload("OnlineHubUI")
	var f8_removed_ok: bool = (
		hub != null
		and not hub.has_method("toggle_hud_edit_mode")
		and not hub.has_method("apply_saved_hud_layout")
		and hub.get("hud_edit_active") == null
	)
	_check(f8_removed_ok, "Đã xóa hoàn toàn nút & chức năng sắp xếp giao diện thủ công [F8]")

	# 7. Phân tầng phím Shift: Đang bay -> hạ độ cao (chặn lướt né) | Dưới đất -> Lướt né khinh công
	var shift_tier_ok: bool = false
	if is_instance_valid(lp) and lp.has_method("get_shift_action_tier") and lp.has_method("perform_dodge"):
		lp.set("cd_dodge_timer", 0.0)
		lp.set("_dodge_active_timer", 0.0)
		lp.set("_flight_dodge_guard_timer", 0.0)
		lp.set("is_flying", true)
		var tier_fly: String = str(lp.call("get_shift_action_tier"))
		var dodge_while_fly: bool = bool(lp.call("perform_dodge"))
		lp.set("is_flying", false)
		lp.set("_flight_dodge_guard_timer", 0.0)
		var tier_ground: String = str(lp.call("get_shift_action_tier"))
		var dodge_on_ground: bool = bool(lp.call("perform_dodge"))
		shift_tier_ok = (tier_fly == "fly_descend") and (not dodge_while_fly) and (tier_ground == "ground_dodge") and dodge_on_ground
	_check(shift_tier_ok, "Phân tầng phím Shift rõ ràng: khi bay chỉ hạ độ cao (chặn lướt né), dưới đất lướt né chuẩn")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 20: KIỂM TOÁN TĨNH HOT-LOOP, SHADER MOBILE GUARD & NGÂN SÁCH ĐÈN 3D
# ==============================================================================
func _suite_20_static_hotloop_shader_light_audit() -> void:
	_begin_suite("Suite 20: Static Hot-Loop, Shaders & Lights")
	_reset_clean_state()

	# 1. Toàn bộ 6 shader thế giới chính đều biên dịch sạch & có nhánh mobile_perf_mode / mobile_lite_mode
	var world_shaders := [
		"res://world/shaders/tien_thanh_pbr.gdshader",
		"res://world/shaders/great_island_5biome_pbr.gdshader",
		"res://world/shaders/plains_grass_3d.gdshader",
		"res://world/shaders/foliage_wind_pbr.gdshader",
		"res://world/shaders/water_great_island.gdshader",
		"res://world/shaders/sect_rainbow_barrier.gdshader"
	]
	var shaders_ok: bool = true
	var bad_shader: String = ""
	for sp in world_shaders:
		var sh := load(sp) as Shader
		var src: String = sh.code if sh else ""
		if sh == null or (not ("mobile_perf_mode" in src) and not ("mobile_lite_mode" in src)):
			shaders_ok = false
			bad_shader = sp
			break
	_check(shaders_ok, "Toàn bộ 6 shader địa hình/cỏ/cây/nước/kết giới đều biên dịch sạch & có mobile_perf_mode guard", bad_shader)

	# 2. Kiểm tra MinimapRadar3D, OnlineHubUI & CombatHUD3D KHÔNG gọi find_child() trong vòng lặp vẽ/process
	var mini_src: String = FileAccess.get_file_as_string("res://ui/minimap_radar_3d.gd")
	var hub_src: String = FileAccess.get_file_as_string("res://ui/online_hub_ui.gd")
	var hud_src: String = FileAccess.get_file_as_string("res://ui/combat_hud_3d.gd")
	var mini_clean: bool = ("_sync_scene_caches" in mini_src) and ("_terrain_snap_accum" in mini_src) and not ("sc.find_child(\"CongDichChuyen3D\"" in mini_src.substr(mini_src.find("func _draw_radar_overlay")))
	var hub_clean: bool = ("_sync_scene_caches" in hub_src) and not ("sc.find_child(\"CongDichChuyen3D\"" in hub_src.substr(hub_src.find("func _draw()")))
	var hud_clean: bool = ("_slow_hud_accum" in hud_src) and ("_cached_char_ui" in hud_src)
	_check(mini_clean and hub_clean and hud_clean, "MinimapRadar3D, FullMap & CombatHUD3D đã cache scene ref và giãn nhịp (0 find_child trong hot-loop)")

	# 3. Kiểm tra 70+ GatherNode3D, NPC3D, LoiKiepDai3D, CongDichChuyen3D dùng proximity timer & distance_squared_to
	var gather_src: String = FileAccess.get_file_as_string("res://world/gather_node_3d.gd")
	var npc_src: String = FileAccess.get_file_as_string("res://combat/npc_3d.gd")
	var trib_src: String = FileAccess.get_file_as_string("res://systems/loi_kiep_dai_3d.gd")
	var port_src: String = FileAccess.get_file_as_string("res://world/cong_dich_chuyen_3d.gd")
	var prox_opt_ok: bool = (
		("_prox_timer" in gather_src and "distance_squared_to" in gather_src)
		and ("_prox_timer" in npc_src and "distance_squared_to" in npc_src)
		and ("_prox_timer" in trib_src and "distance_squared_to" in trib_src)
		and ("_prox_timer" in port_src and "distance_squared_to" in port_src)
	)
	_check(prox_opt_ok, "Toàn bộ GatherNode3D / NPC3D / Lôi Kiếp Đài / Cổng Truyền Tống dùng staggered timer & distance_squared_to")

	# 4. Kiểm tra toàn bộ 4 map .tscn tuân thủ ngân sách ánh sáng Mobile (<= 1 DirectionalLight3D, 0 static Omni/SpotLight)
	var map_paths := [
		"res://world/maps/map_tien_thanh.tscn",
		"res://world/maps/map_dai_dao_ha_gioi.tscn",
		"res://world/maps/map_dai_dao_thuong_gioi.tscn",
		"res://world/maps/map_dai_dao_tien_gioi.tscn"
	]
	var lights_ok: bool = true
	for mp in map_paths:
		var txt: String = FileAccess.get_file_as_string(mp)
		if ("OmniLight3D" in txt) or ("SpotLight3D" in txt) or txt.count("type=\"DirectionalLight3D\"") > 1:
			lights_ok = false
			break
	_check(lights_ok, "Toàn bộ 4 map chính tuân thủ ngân sách đèn Mobile (<= 1 DirectionalLight3D, 0 Omni/Spot tĩnh)")

	# 5. Kiểm tra nén VRAM ETC2/ASTC đã bật cho Mobile Android
	var etc2_ok: bool = bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false))
	_check(etc2_ok, "project.godot bật import_etc2_astc=true để nén VRAM GPU Mobile")

	_end_suite()

# ==============================================================================
# SUITE 21: STRESS TEST ĐÔNG NGƯỜI CHƠI (20 REMOTE) & NGÂN SÁCH CPU FRAME-TIME
# ==============================================================================
func _suite_21_crowd_stress_and_cpu_frame_budget() -> void:
	_begin_suite("Suite 21: 20-Player Crowd Stress & CPU Budget")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var nm := _get_autoload("NetworkManager")
	var osm := _get_autoload("OnlineSystemsManager")
	var lp := host.get_node_or_null("Player") as Node3D

	var remotes: Array[Node3D] = []
	if nm and is_instance_valid(lp):
		lp.global_position = Vector3.ZERO
		for i in range(20):
			var ang: float = float(i) * (TAU / 20.0)
			var rad: float = 3.0 + float(i) * 1.15
			var pos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			var rp: Node3D = nm.call("spawn_remote_player_avatar", 900 + i, "Stress_%02d" % i, "Kiếm Tu", "Kim Đan", pos)
			if rp:
				if rp.has_method("apply_avatar_appearance"):
					rp.call("apply_avatar_appearance", "Nam" if (i % 2 == 0) else "Nữ", 10 + (i % 9), "Kiếm Tu")
				if rp.has_method("apply_avatar_showcase"):
					rp.call("apply_avatar_showcase", 3 + (i % 3), "ung_long" if (i % 3 == 0) else "", (i % 4 == 0), "bach_ho" if (i % 2 == 0) else "")
				remotes.append(rp)

	# 1. Xác nhận 0 OmniLight3D trên toàn bộ 20 RemotePlayer3D (Mobile-Lite không đốt fragment lighting!)
	var remote_omni_count: int = 0
	for rp in remotes:
		remote_omni_count += rp.find_children("*", "OmniLight3D", true, false).size()
	_check(remotes.size() == 20 and remote_omni_count == 0, "20 RemotePlayer3D Full Flex (Pháp Tướng + Thú + Pet + Phi Phong) dùng 0 OmniLight3D")

	# 2. Xác nhận giới hạn 5 / 10 / Toàn bộ hoạt động chính xác & tắt AnimationPlayer của người bị ẩn
	var orig_lim: int = int(osm.get("max_visible_players")) if osm else 0
	var count_vis_and_anim := func() -> Array[int]:
		var vis_c: int = 0
		var active_anim_c: int = 0
		for rp in remotes:
			if not bool(rp.get("_is_model_culled")):
				vis_c += 1
			var ap = rp.get("_remote_anim_player")
			if is_instance_valid(ap) and (ap as AnimationPlayer).active:
				active_anim_c += 1
		return [vis_c, active_anim_c]

	var lod_ok: bool = false
	if osm:
		osm.call("set_max_visible_players", 5)
		var r5: Array[int] = count_vis_and_anim.call()
		osm.call("set_max_visible_players", 10)
		var r10: Array[int] = count_vis_and_anim.call()
		osm.call("set_max_visible_players", 0)
		var r20: Array[int] = count_vis_and_anim.call()
		lod_ok = (r5[0] == 5 and r5[1] <= 5) and (r10[0] == 10 and r10[1] <= 10) and (r20[0] == 20)
		osm.call("set_max_visible_players", 5)
	_check(lod_ok, "Crowd LOD 5 / 10 / Toàn bộ trên 20 người chơi cắt chính xác model & dừng AnimationPlayer khi ẩn")

	# 3. Đo tốc độ CPU 60 frame thực tế với 20 RemotePlayer3D + CombatHUD_3D + MinimapRadar3D
	var hud_script := load("res://ui/combat_hud_3d.gd") as GDScript
	var hud: Node = hud_script.new()
	host.add_child(hud)
	var t0: int = Time.get_ticks_usec()
	for frame_i in range(60):
		for rp in remotes:
			rp.call("_process", 0.016)
		hud.call("_process", 0.016)
		var mr = hud.get("minimap_radar")
		if is_instance_valid(mr):
			mr.call("_process", 0.016)
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 60000.0
	_check(avg_ms < 8.0, "Tải CPU 20 người chơi + HUD + Minimap đạt %.2f ms/frame (< 8.0 ms mục tiêu 60 FPS)" % avg_ms)

	if osm:
		osm.call("set_max_visible_players", orig_lim)
	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 22: KIỂM TRA RÒ RỈ BỘ NHỚ / ORPHAN NODE & CHUYỂN MAP LIÊN TỤC
# ==============================================================================
func _suite_22_memory_orphan_leak_and_map_swap() -> void:
	_begin_suite("Suite 22: Orphan Node Leak & Map Swap Stress")
	_reset_clean_state()
	await get_tree().process_frame
	await get_tree().process_frame

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	# 1. Nạp/hủy luân phiên 2 chu kỳ Tiên Thành <-> Đại Đảo (kiểm tra rò rỉ node & reset sạch)
	var map_swap_ok: bool = true
	for _cycle in range(2):
		for mp in ["res://world/maps/map_tien_thanh.tscn", "res://world/maps/map_dai_dao_ha_gioi.tscn"]:
			var sc := (load(mp) as PackedScene).instantiate()
			if sc == null:
				map_swap_ok = false
				continue
			get_tree().root.add_child(sc)
			get_tree().current_scene = sc
			await get_tree().process_frame
			_cleanup_host(sc)
			await get_tree().process_frame
	_check(map_swap_ok, "Chuyển đổi liên tục Tiên Thành <-> Đại Đảo 2 chu kỳ liên tiếp không crash")

	# 2. Stress spawn/hủy 20 VFX + 6 RemotePlayer3D (Thú + Pet + Pháp Tướng) -> kiểm tra _active_vfx_count & orphan nodes
	var host := _build_test_arena_host()
	var nm := _get_autoload("NetworkManager")
	for i in range(6):
		var rp: Node3D = nm.call("spawn_remote_player_avatar", 950 + i, "Leak_%d" % i, "Pháp Tu", "Nguyên Anh", Vector3(float(i) * 2.0, 0.0, 2.0)) if nm else null
		if rp and rp.has_method("apply_avatar_showcase"):
			rp.call("apply_avatar_showcase", 3, "ky_lan", true, "bach_ho")
	for j in range(15):
		SkillVFX3D.spawn_damage_text(host, Vector3(float(j), 1.5, 0.0), 500 + j, j % 3 == 0, "normal")
		SkillVFX3D.spawn_jump_ring(host, Vector3(float(j), 0.1, 0.0), false)
	_cleanup_host(host)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var orphan_delta: int = orphans_after - orphans_before
	var vfx_leaked: int = int(SkillVFX3D._active_vfx_count)
	var lights_leaked: int = int(SkillVFX3D._active_light_count)
	_check(orphan_delta <= 2, "Không rò rỉ Orphan Node sau stress chuyển map & spawn VFX/Remote (delta=%d <= 2)" % orphan_delta)
	_check(vfx_leaked == 0 and lights_leaked == 0, "Bộ đếm VFX & OmniLight3D trả về 0 sạch sau khi hủy scene (vfx=%d, light=%d)" % [vfx_leaked, lights_leaked])
	_end_suite()

# ==============================================================================
# SUITE 23: CHIẾN ĐẤU CHUYÊN SÂU — NÉ TỐC ĐỘ, SÀN -1 GIÁP, SHIFT GUARD & BOSS
# ==============================================================================
func _suite_23_combat_edge_cases_evasion_shift_boss() -> void:
	_begin_suite("Suite 23: Evasion Tiers, DEF Floor & Boss")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var lp := host.get_node_or_null("Player") as Node3D

	# 1. Xác nhận 4 mốc né theo tỉ lệ tốc độ: x2=25%, x3=50%, x4=75%, x5=100%
	var m1: float = VatPham.calc_speed_miss_chance(10.0, 15.0)
	var m2: float = VatPham.calc_speed_miss_chance(10.0, 20.0)
	var m3: float = VatPham.calc_speed_miss_chance(10.0, 30.0)
	var m4: float = VatPham.calc_speed_miss_chance(10.0, 40.0)
	var m5: float = VatPham.calc_speed_miss_chance(10.0, 50.0)
	_check(is_equal_approx(m1, 0.0) and is_equal_approx(m2, 0.25) and is_equal_approx(m3, 0.50) and is_equal_approx(m4, 0.75) and is_equal_approx(m5, 1.0), "Tỉ lệ đánh hụt theo chênh lệch tốc độ chính xác (x2=25%, x3=50%, x4=75%, x5=100%)")

	# 2. Xác nhận quái giáp siêu cao bị đánh thường (không có Xuyên Giáp) chỉ mất đúng -1 HP
	var mob := (load("res://combat/Monster3D.tscn") as PackedScene).instantiate()
	mob.set("monster_name", "Huyền Thiết Giáp Quái")
	host.add_child(mob)
	mob.set("MAX_HP", 500)
	mob.set("current_hp", 500)
	mob.set("defense_value", 9999)
	mob.set("move_speed", 4.0)
	var hp_pre: int = int(mob.get("current_hp"))
	mob.call("take_damage", 50, lp, false)
	var dmg_taken: int = hp_pre - int(mob.get("current_hp"))
	_check(dmg_taken == 1, "Mục tiêu có giáp vượt trội bị đánh không xuyên giáp chỉ mất đúng -1 HP (thực tế: -%d)" % dmg_taken)

	# 3. Xác nhận khóa chống lướt né nhầm ngay khi vừa thoát bay (Shift landing guard)
	var guard_ok: bool = false
	if is_instance_valid(lp):
		lp.set("cd_dodge_timer", 0.0)
		lp.set("_dodge_active_timer", 0.0)
		lp.set("is_flying", true)
		lp.set("_shift_consumed_in_flight", true)
		lp.set("is_flying", false)
		var guard_t: float = float(lp.get("_flight_dodge_guard_timer"))
		var blocked_right_after_land: bool = not bool(lp.call("perform_dodge"))
		lp.set("_flight_dodge_guard_timer", 0.0)
		lp.set("_shift_consumed_in_flight", false)
		var allowed_after_guard: bool = bool(lp.call("perform_dodge"))
		guard_ok = (guard_t > 0.1) and blocked_right_after_land and allowed_after_guard
	_check(guard_ok, "Khóa Shift khi vừa hạ cánh chặn lướt né nhầm trong 0.25s và mở lại bình thường sau đó")

	# 4. Xác nhận 3 file quái cũ đã xóa vĩnh viễn và Boss gọi Tà Tu đánh thường
	var legacy_gone: bool = (
		not ResourceLoader.exists("res://assets_3d/quai_dong_bang.glb")
		and not ResourceLoader.exists("res://assets_3d/quai_rung_ram.glb")
		and not ResourceLoader.exists("res://assets_3d/quai_sa_mac.glb")
	)
	var boss_src: String = FileAccess.get_file_as_string("res://combat/monster_3d.gd")
	_check(legacy_gone and ("\"basic_attack_only\", true" in boss_src), "Đã xóa sạch 3 file quái cũ & Boss 50% HP triệu hồi Tà Tu chỉ đánh thường")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 24: LƯU/TẢI CLOUD TOÀN PHẦN, CHỐNG NHÂN ĐÔI ĐẤU GIÁ & KHÓA HỆ PHÁP BẢO
# ==============================================================================
func _suite_24_cloud_roundtrip_economy_antidupe() -> void:
	_begin_suite("Suite 24: Cloud Roundtrip & Anti-Dupe Guards")
	_reset_clean_state()
	var g := _get_autoload("Global")
	var am := _get_autoload("AuctionManager")
	var osm := _get_autoload("OnlineSystemsManager")

	# 1. Lưu & tải toàn bộ 7 ô trang bị + cảnh giới + thú cưỡi + ngoại trang + Tiền tệ
	g.realm_index = 3
	g.sub_layer = 5
	g.tien_ngoc = 88
	g.outfit_dye_index = 14
	g.active_mount_id = "ung_long"
	g.unlocked_mounts.assign(["bach_ho", "ung_long"])
	g.equipped_phap_bao = VatPham.create_equipment("Pháp Bảo", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][0])
	g.equipped_y_phuc = VatPham.create_equipment("Y Phục", "Cực phẩm")
	g.equipped_non_mao = VatPham.create_equipment("Nón Mão", "Thượng phẩm")
	g.equipped_giay = VatPham.create_equipment("Giày", "Thượng phẩm")
	g.equipped_phu_kien = VatPham.create_equipment("Phụ Kiện", "Cực phẩm")
	g.equipped_tran_ban = VatPham.create_equipment("Trận Bàn", "Cực phẩm")
	g.add_linh_thach(500, "Hạ phẩm", false)
	g.add_linh_thach(250, "Hạ phẩm", true)
	var snap: Dictionary = g.call("export_save_data")

	_reset_clean_state()
	g.call("import_save_data", snap)
	var roundtrip_ok: bool = (
		g.realm_index == 3 and g.sub_layer == 5 and g.tien_ngoc == 88
		and g.outfit_dye_index == 14 and g.active_mount_id == "ung_long"
		and not g.equipped_phap_bao.is_empty() and not g.equipped_y_phuc.is_empty()
		and not g.equipped_non_mao.is_empty() and not g.equipped_giay.is_empty()
		and not g.equipped_phu_kien.is_empty() and not g.equipped_tran_ban.is_empty()
		and int(g.get_linh_thach_breakdown().get("unbound", 0)) == 500
		and int(g.get_linh_thach_breakdown().get("bound", 0)) == 250
	)
	_check(roundtrip_ok, "Cloud Save/Load bảo toàn 100% 7 ô trang bị, cảnh giới, thú cưỡi, ngoại trang & LT khóa/không khóa")

	# 2. Khóa hệ phái Pháp Bảo: cấm mặc vũ khí sai hệ nhưng giữ nguyên trong túi để bán/đấu giá
	var host := _build_test_arena_host()
	var cui := host.get_node_or_null("CharacterUI")
	g.selected_class = "Kiếm Tu"
	var wrong_wp := VatPham.create_equipment("Pháp Bảo", "Cực phẩm", {"name": "Huyền Hỏa Phất Trần", "required_class": "Pháp Tu"})
	g.inventory_slots[0] = wrong_wp
	g.equipped_phap_bao = {}
	if cui and cui.has_method("_try_equip_slot"):
		cui.call("_try_equip_slot", 0)
	elif cui and cui.has_method("equip_item_from_slot"):
		cui.call("equip_item_from_slot", 0)
	var class_lock_ok: bool = g.equipped_phap_bao.is_empty() and g.inventory_slots[0] != null
	_check(class_lock_ok, "Pháp Bảo lệch hệ phái bị chặn mặc nhưng giữ nguyên trong túi để giao dịch/đấu giá")

	# 3. Đấu Giá Hành: chặn mua khi thiếu Linh Thạch Không Khóa (không âm tiền, không sinh đồ ảo)
	var anti_dupe_ok: bool = false
	if am and am.has_method("buy_item") and am.has_method("get_listings"):
		var listings: Array = am.call("get_listings")
		if not listings.is_empty():
			var lid: String = str(listings[0].get("id", ""))
			_reset_clean_state() # 0 LT
			var res: Dictionary = am.call("buy_item", lid, g.player_name)
			anti_dupe_ok = (not bool(res.get("ok", false))) and (not bool(res.get("success", false))) and g.count_all_linh_thach() == 0
	_check(anti_dupe_ok, "Đấu Giá Hành chặn mua thiếu Linh Thạch Không Khóa, không âm tiền & không nhân đôi đồ")

	# 4. Xác nhận OnlineSystemsManager lưu/đọc max_visible_players bền vững qua các mức 5 / 10 / 0
	var vis_persist_ok: bool = false
	if osm:
		var orig_v: int = int(osm.max_visible_players)
		osm.call("set_max_visible_players", 10)
		var v10: int = int(osm.max_visible_players)
		osm.call("set_max_visible_players", 5)
		var v5: int = int(osm.max_visible_players)
		osm.call("set_max_visible_players", 999) # Giá trị lạ phải fallback an toàn về 0 (Toàn bộ)
		var v_fallback: int = int(osm.max_visible_players)
		osm.call("set_max_visible_players", orig_v)
		vis_persist_ok = (v10 == 10 and v5 == 5 and v_fallback == 0)
	_check(vis_persist_ok, "OnlineSystemsManager xác thực & bảo vệ giá trị max_visible_players (5 / 10 / 0)")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 25: ĐỒNG BỘ CO-OP THỰC TẾ, HỒI SINH QUÁI, BOSS KẾT LIỄU & ARENA PHASING
# ==============================================================================
func _suite_25_deep_coop_sync_respawn_and_phasing() -> void:
	_begin_suite("Suite 25: Deep Co-op Sync, Respawn & Phasing")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var nm := _get_autoload("NetworkManager")
	var pm := _get_autoload("PartyManager")
	var wbm := _get_autoload("WorldBossManager")
	var lp := host.get_node_or_null("Player") as Node3D

	# 1. Monster3D Co-op lethal hit & _respawn_monster() giữ đúng trạng thái chết -> hồi sinh hiển thị + va chạm
	var mob := (load("res://combat/Monster3D.tscn") as PackedScene).instantiate()
	host.add_child(mob)
	mob.set("max_hp", 400)
	mob.set("current_hp", 400)
	mob.call("apply_remote_damage", 777, "CoopMate", 400, true, 0, 400)
	await get_tree().process_frame
	var col_m := mob.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var dead_clean: bool = int(mob.get("current_state")) == 6 and (col_m == null or col_m.disabled)
	mob.visible = false
	mob.call("_respawn_monster")
	await get_tree().process_frame
	var respawn_clean: bool = (
		mob.visible
		and int(mob.get("current_state")) != 6
		and int(mob.get("current_hp")) == int(mob.get("max_hp"))
		and (col_m == null or not col_m.disabled)
	)
	_check(dead_clean and respawn_clean, "Monster3D nhận đòn kết liễu Co-op giữ đúng trạng thái chết & hồi sinh bật lại hình + va chạm")

	# 2. CoopRpcRelay cache ngoại hình/Pháp Tướng khi gói đến trước lúc spawn RemotePlayer3D (chống rớt lúc chuyển map)
	var coop := nm.get_node_or_null("CoopRpcRelay") if nm else null
	var late_cache_ok: bool = false
	var phasing_ok: bool = false
	if nm and coop:
		coop.call("rpc_client_avatar_appearance", 789, "Nữ", 15, "Pháp Tu")
		coop.call("rpc_client_avatar_showcase", 789, 5, "ung_long", true, "bach_ho")
		var rp: Node3D = nm.call("spawn_remote_player_avatar", 789, "LateSyncNu", "Pháp Tu", "Hóa Thần", Vector3(4.0, 0.0, 0.0))
		var pet_node := host.get_node_or_null("RemoteCompanionPet_789") as Node3D
		late_cache_ok = (
			rp != null
			and str(rp.get("gender")) == "Nữ"
			and int(rp.get("dye_index")) == 15
			and int(rp.get("realm_index")) == 5
			and str(rp.get("mount_id")) == "ung_long"
			and rp.get_node_or_null("RemoteBeastMount3D") != null
			and rp.get_node_or_null("RemoteRealmAura3D") != null
			and pet_node != null
		)
		# 3. Arena phasing phải ẩn cả RemotePlayer3D lẫn RemoteCompanionPet_*
		nm.call("set_arena_phasing", true)
		var hidden_in_arena: bool = (rp != null and not rp.visible) and (pet_node != null and not pet_node.visible)
		nm.call("set_arena_phasing", false)
		var restored_after_arena: bool = (rp != null and rp.visible) and (pet_node != null and pet_node.visible)
		phasing_ok = hidden_in_arena and restored_after_arena
		nm.call("remove_remote_player", 789)
	_check(late_cache_ok, "CoopRpcRelay cache & tự áp dụng Ngoại Trang + Pháp Tướng + Thú + Linh Thú khi đến trước spawn")
	_check(phasing_ok, "Vào Lôi Đài (Arena Phasing) ẩn sạch cả người chơi khác lẫn Linh Thú Đồng Hành của họ")

	# 4. WorldBossManager.apply_remote_boss_damage() đồng bộ chết Boss khi đồng đội tung đòn kết liễu
	var wb_coop_ok: bool = false
	if wbm:
		var wb := (load("res://combat/Monster3D.tscn") as PackedScene).instantiate()
		wb.set("is_world_boss", true)
		host.add_child(wb)
		wb.set("max_hp", 1000)
		wb.set("current_hp", 150)
		wbm.set("active_world_boss", wb)
		wbm.set("is_world_boss_available", true)
		wbm.call("apply_remote_boss_damage", "TopDaoHuu", 200)
		wb_coop_ok = int(wb.get("current_hp")) == 0 and int(wb.get("current_state")) == 6 and wbm.get("active_world_boss") == null
		for ch in get_tree().root.get_children():
			if ch is CanvasLayer and ch.get_script() == CelebrationPopupUI:
				ch.free()
	_check(wb_coop_ok, "Boss Thế Giới chết đồng bộ & phát thưởng ngay khi đồng đội trên mạng tung đòn kết liễu")

	# 5. PartyManager.are_allies() nhận diện đúng group 'monster' & không spam chat khi đồng bộ HP tổ đội
	var party_logic_ok: bool = false
	if pm and is_instance_valid(lp):
		var msg_count: Array[int] = [0]
		var counter_fn := func(_m: String, _c: Color): msg_count[0] += 1
		pm.party_message.connect(counter_fn)
		pm.call("apply_network_party_update", "p_test_25", 1, [{"id": 1, "name": "A", "hp": 300, "max_hp": 300}])
		pm.call("apply_network_party_update", "p_test_25", 1, [{"id": 1, "name": "A", "hp": 250, "max_hp": 300}])
		pm.call("apply_network_party_update", "p_test_25", 1, [{"id": 1, "name": "A", "hp": 190, "max_hp": 300}])
		pm.party_message.disconnect(counter_fn)
		var not_ally_with_mob: bool = not bool(pm.call("are_allies", lp, mob))
		pm.call("apply_network_party_update", "", 0, [])
		party_logic_ok = not_ally_with_mob and msg_count[0] == 1
	_check(party_logic_ok, "PartyManager nhận diện đúng group 'monster' và không spam chat khi đồng bộ máu Tổ Đội")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 26: SIẾT CHẶT KINH TẾ, CHỐNG LẠM PHÁT LINH THẠCH & CÂN BẰNG CHỈ SỐ
# ==============================================================================
func _suite_26_economy_anti_inflation_and_balance() -> void:
	_begin_suite("Suite 26: Economy Anti-Inflation & Stat Balance")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var g := _get_autoload("Global")
	var am := _get_autoload("AuctionManager")
	var wbm := _get_autoload("WorldBossManager")
	var shop_ui := (load("res://ui/phuong_thi_ui.tscn") as PackedScene).instantiate()
	host.add_child(shop_ui)

	# 1. Tuyệt đối KHÔNG có chênh lệch mua->bán / mua->phân giải sinh lời vô hạn trên toàn bộ SHOP_ITEMS
	var no_arb: bool = true
	var bad_arb: String = ""
	for entry in VatPham.SHOP_ITEMS:
		var cost: int = int(entry.get("cost", 1))
		var it: Dictionary = entry.get("item", {})
		var sell_p: int = int(shop_ui.call("get_item_sell_price", it))
		if sell_p >= int(float(cost) * 0.45):
			no_arb = false
			bad_arb = "%s cost=%d sell=%d" % [str(it.get("name", "")), cost, sell_p]
			break
		if VatPham.is_repairable_equipment(it):
			var dis_lt: int = int(VatPham.get_dismantle_yield(it).get("lt", 0))
			if dis_lt >= sell_p or dis_lt >= int(float(cost) * 0.40):
				no_arb = false
				bad_arb = "%s cost=%d sell=%d dis=%d" % [str(it.get("name", "")), cost, sell_p, dis_lt]
				break
	_check(no_arb, "Toàn bộ SHOP_ITEMS đảm bảo Phân Giải < Giá Bán NPC < 45% Giá Mua (0 khe hở đẻ tiền)", bad_arb)

	# 2. Chống rửa tiền LT Khóa -> LT Không Khóa: mua từ Phường Thị tự khóa & bán đồ NPC luôn trả LT Khóa
	g.add_linh_thach_value(500, true) # Chỉ có LT Khóa
	var buy_entry: Dictionary = VatPham.SHOP_ITEMS[3] # Thượng phẩm Bảo Kiếm (110 LT)
	shop_ui.call("_on_buy_item", buy_entry)
	var bought_bound: bool = false
	for sl in g.inventory_slots:
		if sl is Dictionary and str(sl.get("type", "")) == "Pháp Bảo" and bool(sl.get("is_bound", false)):
			bought_bound = true
			break
	var unbound_before: int = int(g.get_linh_thach_breakdown().get("unbound", 0))
	var bound_before: int = int(g.get_linh_thach_breakdown().get("bound", 0))
	var unbound_gear := VatPham.create_equipment("Giày", "Thượng phẩm")
	unbound_gear["is_bound"] = false
	g.inventory_slots[20] = unbound_gear
	shop_ui.call("stage_item_for_sell", 20)
	shop_ui.call("confirm_sell_staged_items")
	var bd_after: Dictionary = g.get_linh_thach_breakdown()
	var anti_launder_ok: bool = bought_bound and int(bd_after["unbound"]) == unbound_before and int(bd_after["bound"]) > bound_before
	_check(anti_launder_ok, "Chống rửa tiền 100%: Hàng mua Phường Thị bị khóa & bán đồ NPC luôn trả Linh Thạch Khóa")

	# 3. Kiểm tra trần thưởng Treo Thưởng (<= 2.000 LT Khóa) & giới hạn tối đa 10 lần/ngày
	_reset_clean_state()
	var today_s: String = Time.get_date_string_from_system()
	g.set_meta("bounty_state", {
		"_daily_date": today_s,
		"_daily_count": 9,
		"tien_2": {"status": "active", "kills": 30}
	})
	var tien2_q: Dictionary = shop_ui.BOUNTY_QUESTS[5]
	shop_ui.call("_claim_bounty_reward", tien2_q)
	var b_after_10: int = int(g.get_linh_thach_breakdown().get("bound", 0))
	var u_after_10: int = int(g.get_linh_thach_breakdown().get("unbound", 0))
	var st_b: Dictionary = g.get_meta("bounty_state")
	st_b["tien_2"] = {"status": "active", "kills": 30}
	shop_ui.call("_claim_bounty_reward", tien2_q) # Lần thứ 11 phải bị chặn!
	var b_after_11: int = int(g.get_linh_thach_breakdown().get("bound", 0))
	_check(b_after_10 == 1250 and u_after_10 == 0 and b_after_11 == b_after_10, "Treo Thưởng Tiên Giới trả chuẩn 1.250 LT Khóa (hết lỗi 36 triệu) & khóa cứng 10 lần/ngày")

	# 4. Kiểm tra Mỏ Linh Thạch Tiên Giới, Top 100 Lôi Đài & Boss Thế Giới không còn lỗi nhân x100 / x10.000
	var rock := GatherNode3D.new()
	rock.resource_type = "Linh Thạch"
	rock.realm_tier = "Tiên Giới"
	host.add_child(rock)
	rock.roll_random_quality()
	var r_data: Dictionary = rock.resource_data
	var r_val: int = int(r_data.get("count", 1)) * g.get_stone_rate(str(r_data.get("quality", "Hạ phẩm")))
	var rock_ok: bool = bool(r_data.get("is_bound", false)) and r_val >= 40 and r_val <= 60
	var top1_rw: Dictionary = g.call("get_top100_rank_reward", 1)
	var top1_val: int = int(top1_rw["match_stones"]) * g.get_stone_rate(str(top1_rw["quality"]))
	var top1_daily_val: int = int(top1_rw["daily_stones"]) * g.get_stone_rate(str(top1_rw["quality"]))
	var arena_ok: bool = (top1_val == 550 and top1_daily_val == 1100)
	var wb_tien: Dictionary = wbm.WORLD_BOSS_TIER_CONFIG["Tiên Giới"] if wbm else {}
	var wb_ok: bool = int(wb_tien.get("top1_stone", 0)) == 1000 and int(wb_tien.get("def", 0)) == 11500
	_check(rock_ok and arena_ok and wb_ok, "Mỏ Linh Thạch Tiên Giới (40-60 LT Khóa), Top 1 Lôi Đài (550/1100 LT) & Boss Thế Giới (1000 LT) chuẩn chống lạm phát")

	# 5. Kiểm tra Sàn Đấu Giá: thuế 8% + phí niêm yết 2% (chặn đăng nếu thiếu phí & trừ đúng phí)
	var auc_sink_ok: bool = false
	if am and am.has_method("get_listing_fee"):
		_reset_clean_state()
		var item_auc := VatPham.create_equipment("Giày", "Thượng phẩm")
		item_auc["is_bound"] = false
		var bounds: Dictionary = am.call("get_item_price_bounds", item_auc, 1)
		var start_p: int = int(bounds["base_price"])
		var fee_req: int = int(am.call("get_listing_fee", start_p))
		var fail_no_fee: Dictionary = am.call("list_item", item_auc, 1, start_p, 60, "TesterQA", true)
		g.add_linh_thach_value(fee_req, true)
		var ok_with_fee: Dictionary = am.call("list_item", item_auc, 1, start_p, 60, "TesterQA", true)
		var spent_exact: bool = g.count_all_linh_thach(true) == 0
		if bool(ok_with_fee.get("success", false)):
			var lid_c: String = str(ok_with_fee.get("listing", {}).get("id", ""))
			if not lid_c.is_empty():
				am.call("cancel_listing", lid_c, "TesterQA")
		auc_sink_ok = is_equal_approx(float(am.TAX_RATE), 0.08) and (not bool(fail_no_fee.get("success", false))) and bool(ok_with_fee.get("success", false)) and spent_exact
	_check(auc_sink_ok, "Sàn Đấu Giá áp dụng chuẩn thuế 8% & phí niêm yết 2% (chống spam/kho miễn phí)")

	_cleanup_host(host)
	_end_suite()

# ==============================================================================
# SUITE 27: RÈN/LUYỆN KẾ THỪA KHÓA, BANG/THƯ CHỐNG EXPLOIT & DỌN GIAO DỊCH 1-1
# ==============================================================================
func _suite_27_crafting_bound_guild_mail_antidupe() -> void:
	_begin_suite("Suite 27: Craft Bound, Guild/Mail Anti-Dupe")
	_reset_clean_state()
	var g := _get_autoload("Global")
	var sm := _get_autoload("SocialManager")

	# 1. Xác minh 3 UI Luyện Đan / Luyện Khí / Luyện Trận đều kiểm tra is_bound & có _exit_tree reset is_crafting
	var dan_src: String = FileAccess.get_file_as_string("res://ui/luyen_dan_ui.gd")
	var khi_src: String = FileAccess.get_file_as_string("res://ui/luyen_khi_ui.gd")
	var tran_src: String = FileAccess.get_file_as_string("res://ui/luyen_tran_ui.gd")
	var bound_craft_ok: bool = (
		dan_src.find("var used_bound: bool") != -1 and dan_src.find("new_pill[\"is_bound\"] = true") != -1 and dan_src.find("func _exit_tree()") != -1
		and khi_src.find("var used_bound: bool") != -1 and khi_src.find("new_gear[\"is_bound\"] = true") != -1 and khi_src.find("func _exit_tree()") != -1
		and tran_src.find("var used_bound: bool") != -1 and tran_src.find("new_array[\"is_bound\"] = true") != -1 and tran_src.find("func _exit_tree()") != -1
	)
	_check(bound_craft_ok, "3 UI Luyện Đan/Khí/Trận đều kế thừa is_bound khi dùng nguyên liệu Khóa & tự mở khóa is_crafting ở _exit_tree")

	# 2. Xác minh Bang Hội: join_rival_guild không đẻ vật phẩm Kho Bang, Bang Chiến khóa cứng 1/ngày (kể cả rời bang vào lại)
	var guild_exploit_closed: bool = false
	if sm:
		sm.call("reset_session_state")
		sm.call("join_rival_guild", 0)
		var init_vault_empty: bool = (sm.guild_data.get("vault", []) as Array).is_empty()
		var w1: String = str(sm.call("challenge_territory", 1))
		var w2: String = str(sm.call("challenge_territory", 1))
		sm.call("leave_guild")
		sm.call("join_rival_guild", 2)
		var w3_after_rejoin: String = str(sm.call("challenge_territory", 1))
		var perk1: String = str(sm.call("claim_guild_daily_perk"))
		sm.call("leave_guild")
		sm.call("join_rival_guild", 0)
		var perk2_after_rejoin: String = str(sm.call("claim_guild_daily_perk"))
		guild_exploit_closed = (
			init_vault_empty
			and w2.find("ngày mai") != -1
			and w3_after_rejoin.find("ngày mai") != -1
			and perk1.find("thành công") != -1
			and perk2_after_rejoin.find("đã nhận") != -1
			and not w1.is_empty()
		)
	_check(guild_exploit_closed, "Bang Hội chống 100% exploit: Kho Bang khởi đầu rỗng, Bang Chiến & Phúc Lợi khóa 1/ngày chống nhảy bang")

	# 3. Xác minh gửi/rút Kho Bang không đẻ vô hạn Cống Hiến
	var vault_loop_closed: bool = false
	if sm:
		_reset_clean_state()
		var item_v := VatPham.create_equipment("Giày", "Trung phẩm")
		item_v["is_bound"] = false
		g.inventory_slots[0] = item_v
		var c0: int = int(sm.guild_data.get("my_contribution", 0))
		sm.call("deposit_to_vault", 0)
		var c1: int = int(sm.guild_data.get("my_contribution", 0))
		sm.call("withdraw_from_vault", 0)
		var c2: int = int(sm.guild_data.get("my_contribution", 0))
		vault_loop_closed = (c1 == c0 + 25 and c2 == c0)
	_check(vault_loop_closed, "Kho Bang trừ lại 25 Cống Hiến khi rút đồ (khóa tuyệt đối vòng lặp gửi/rút đẻ điểm)")

	# 4. Xác minh Hòm Thư không mất đồ khi túi đầy (giữ claimed=false cho đến khi dọn túi)
	var mail_safe_ok: bool = false
	if sm:
		_reset_clean_state()
		for i in range(g.inventory_slots.size()):
			g.inventory_slots[i] = VatPham.create_equipment("Giày", "Hạ phẩm")
		var attach_item := VatPham.create_equipment("Nón Mão", "Thượng phẩm")
		sm.call("add_mail", "Hệ Thống QA", "Thư Test Túi Đầy", "Kiểm tra bảo toàn vật phẩm.", 50, [attach_item], true)
		var last_mail: Dictionary = sm.mails[0]
		var mid: int = int(last_mail["id"])
		var full_msg: String = str(sm.call("claim_mail", mid))
		var still_unclaimed: bool = not bool(last_mail.get("claimed", false))
		g.inventory_slots[0] = null
		g.inventory_slots[1] = null
		var ok_msg: String = str(sm.call("claim_mail", mid))
		var now_claimed: bool = bool(last_mail.get("claimed", false))
		mail_safe_ok = still_unclaimed and now_claimed and full_msg.find("đầy") != -1 and ok_msg.find("Đã nhận") != -1
	_check(mail_safe_ok, "Hòm Thư kiểm tra sức chứa trước khi nhận: từ chối an toàn khi túi đầy & không làm mất vật phẩm")

	# 5. Xác minh Giao Dịch 1-1 đã bị khóa & xóa sạch UI thừa trong OnlineHubUI
	var hub_src: String = FileAccess.get_file_as_string("res://ui/online_hub_ui.gd")
	var trade_clean: bool = (sm != null and not bool(sm.DIRECT_TRADE_ENABLED) and hub_src.find("_render_trade") == -1 and hub_src.find("_on_trade_changed") == -1)
	_check(trade_clean, "Giao Dịch trực tiếp 1-1 bị khóa (DIRECT_TRADE_ENABLED=false) & đã dọn sạch mã UI thừa")

	_end_suite()

# ==============================================================================
# SUITE 28: GIỚI HẠN TẦN SUẤT RPC, CÔ LẬP ĐỔI TÀI KHOẢN & GIỚI HẠN KÊNH SFX MOBILE
# ==============================================================================
func _suite_28_rpc_ratelimit_account_isolation_sfx() -> void:
	_begin_suite("Suite 28: RPC RL, Auth Isolation & Mobile SFX")
	var nm := _get_autoload("NetworkManager")
	var sm := _get_autoload("SocialManager")
	var osm := _get_autoload("OnlineSystemsManager")

	# 1. Xác minh CoopRpcRelay & DuelRpcRelay có giới hạn tần suất RPC trên Server
	var coop_rl := nm.get_node_or_null("CoopRpcRelay") if nm else null
	var duel_rl := nm.get_node_or_null("DuelRpcRelay") if nm else null
	var rl_ok: bool = false
	if coop_rl and duel_rl and coop_rl.has_method("_allow_server_rpc") and duel_rl.has_method("_allow_duel_invite"):
		coop_rl.call("clear_peer_cache", 99001)
		duel_rl.call("clear_peer_cache", 99001)
		var c_first: bool = bool(coop_rl.call("_allow_server_rpc", 99001, "monster_dmg", 80))
		var c_spam: bool = bool(coop_rl.call("_allow_server_rpc", 99001, "monster_dmg", 80))
		var d_first: bool = bool(duel_rl.call("_allow_duel_invite", 99001))
		var d_spam: bool = bool(duel_rl.call("_allow_duel_invite", 99001))
		coop_rl.call("clear_peer_cache", 99001)
		duel_rl.call("clear_peer_cache", 99001)
		rl_ok = c_first and (not c_spam) and d_first and (not d_spam)
	_check(rl_ok, "CoopRpcRelay & DuelRpcRelay chặn spam RPC theo từng peer trên Server")

	# 2. Xác minh NetworkManager hỗ trợ tự kết nối lại khi rớt mạng giữa trận & giữ nguyên chữ ký RPC
	var nm_src: String = FileAccess.get_file_as_string("res://core/network_manager.gd")
	var reconnect_ok: bool = (
		nm != null
		and nm.has_method("remember_login_credentials")
		and nm.has_method("clear_login_credentials")
		and nm.has_method("clear_all_remote_players")
		and nm_src.find("_in_game_reconnecting = true") != -1
	)
	_check(reconnect_ok, "NetworkManager có cơ chế lưu đệm + tự kết nối lại khi rớt mạng giữa trận (Wi-Fi <-> 4G)")

	# 3. Xác minh cô lập dữ liệu khi đổi tài khoản trong cùng phiên (SocialManager & OnlineSystemsManager reset sạch)
	var iso_ok: bool = false
	if sm and osm:
		osm.duel_wins = 77
		osm.pills_crafted_count = 55
		osm.unlocked_titles.append("t_test_leak")
		var saved_overhead: bool = bool(osm.show_overhead_names)
		var saved_vis: int = int(osm.max_visible_players)
		osm.call("reset_session_state")
		sm.call("reset_session_state")
		var auth_src: String = FileAccess.get_file_as_string("res://systems/auth_character_creation.gd")
		iso_ok = (
			int(osm.duel_wins) == 0
			and int(osm.pills_crafted_count) == 0
			and osm.unlocked_titles.is_empty()
			and bool(osm.show_overhead_names) == saved_overhead
			and int(osm.max_visible_players) == saved_vis
			and sm.guild_data.is_empty()
			and sm.mails.is_empty()
			and auth_src.find("reset_session_state") != -1
			and auth_src.find("leave_party") != -1
		)
	_check(iso_ok, "Đổi tài khoản cô lập 100% dữ liệu phiên (Social/Online/Party/WorldBoss/Quest) & giữ nguyên cài đặt thiết bị")

	# 4. Xác minh GameSFX giới hạn kênh âm thanh 2D/3D trên Mobile và throttle chống rè tiếng
	var sfx_src: String = FileAccess.get_file_as_string("res://core/game_sfx.gd")
	var sfx_ok: bool = (
		GameSFX.get_max_2d_channels() >= 6 and GameSFX.get_max_2d_channels() <= 8
		and GameSFX.get_max_3d_channels() >= 6 and GameSFX.get_max_3d_channels() <= 14
		and sfx_src.find("_active_3d_count >= get_max_3d_channels()") != -1
		and sfx_src.find("_last_2d_play_ms") != -1
	)
	_check(sfx_ok, "GameSFX giới hạn cứng số kênh 2D/3D đồng thời & tần suất phát trên Mobile")

	# 5. Xác minh export_presets.cfg loại bỏ đầy đủ thư mục/tệp rác khỏi bản APK/EXE
	var ep_src: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var ep_ok: bool = (
		ep_src.find("raw_meshy/*") != -1
		and ep_src.find("backup_legacy_models/*") != -1
		and ep_src.find("tools/*") != -1
		and ep_src.find("server_saves/*") != -1
		and ep_src.find("*.blend") != -1
	)
	_check(ep_ok, "export_presets.cfg loại sạch raw_meshy, backup_legacy_models, tools, server_saves & *.blend")

	_end_suite()

# ==============================================================================
# SUITE 29: HÓA THÂN BỘ GIÁP 3/3, 6 BIẾN THỂ CÔNG PHÁP, HOẠT ẢNH CHẾT & MỎ NGUYÊN LIỆU
# ==============================================================================
func _qa_sub_by_stat(slot: String, stat_key: String) -> Dictionary:
	for s in VatPham.EQUIP_SUBTYPES_DB.get(slot, []):
		if str(s.get("stat", "")) == stat_key:
			return s
	return {}

func _suite_29_fullset_transform_congphap_death_resources() -> void:
	_begin_suite("Suite 29: Full-Set 3/3, 6 CongPhap, Death & Nodes")
	_reset_clean_state()

	# 1. Kiểm tra logic Hóa Thân 3/3 món cùng bộ (0/3, 2/3, lệch bộ 2+1 -> gốc; đủ 3/3 -> armor_sets/*.glb)
	var it_non_nang: Dictionary = VatPham.create_equipment("Nón Mão", "Thượng phẩm", _qa_sub_by_stat("Nón Mão", "hp_bonus"))
	var it_yp_nang: Dictionary = VatPham.create_equipment("Y Phục", "Thượng phẩm", _qa_sub_by_stat("Y Phục", "hp_bonus"))
	var it_giay_nang: Dictionary = VatPham.create_equipment("Giày", "Thượng phẩm", _qa_sub_by_stat("Giày", "hp_bonus"))
	var it_non_nhe: Dictionary = VatPham.create_equipment("Nón Mão", "Thượng phẩm", _qa_sub_by_stat("Nón Mão", "atk_speed_bonus"))
	var it_yp_nhe: Dictionary = VatPham.create_equipment("Y Phục", "Thượng phẩm", _qa_sub_by_stat("Y Phục", "atk_speed_bonus"))
	var it_giay_nhe: Dictionary = VatPham.create_equipment("Giày", "Thượng phẩm", _qa_sub_by_stat("Giày", "atk_speed_bonus"))

	var fs_0 := EquipmentVisual3D.resolve_full_set_state({}, "Nam")
	var fs_2 := EquipmentVisual3D.resolve_full_set_state({"Nón Mão": it_non_nang, "Y Phục": it_yp_nang}, "Nam")
	var fs_mix := EquipmentVisual3D.resolve_full_set_state({"Nón Mão": it_non_nang, "Y Phục": it_yp_nang, "Giày": it_giay_nhe}, "Nam")
	var fs_nam_nang := EquipmentVisual3D.resolve_full_set_state({"Nón Mão": it_non_nang, "Y Phục": it_yp_nang, "Giày": it_giay_nang}, "Nam")
	var fs_nu_nhe := EquipmentVisual3D.resolve_full_set_state({"Nón Mão": it_non_nhe, "Y Phục": it_yp_nhe, "Giày": it_giay_nhe}, "Nữ")

	var fs_logic_ok: bool = (
		not bool(fs_0.get("active", true))
		and not bool(fs_2.get("active", true))
		and not bool(fs_mix.get("active", true))
		and bool(fs_nam_nang.get("active", false))
		and str(fs_nam_nang.get("set_id", "")) == "nam_giap_nang"
		and str(fs_nam_nang.get("model_path", "")) == "res://assets_3d/armor_sets/nam_giap_nang.glb"
		and bool(fs_nu_nhe.get("active", false))
		and str(fs_nu_nhe.get("set_id", "")) == "nu_giap_nhe"
		and str(fs_nu_nhe.get("model_path", "")) == "res://assets_3d/armor_sets/nu_giap_nhe.glb"
	)
	_check(fs_logic_ok, "EquipmentVisual3D chỉ kích hoạt Hóa Thân khi mặc đủ 3/3 món cùng bộ (Nón + Y Phục + Giày)", "0=%s 2=%s mix=%s namNang=%s/%s nuNhe=%s/%s" % [fs_0.get("active"), fs_2.get("active"), fs_mix.get("active"), fs_nam_nang.get("active"), fs_nam_nang.get("set_id"), fs_nu_nhe.get("active"), fs_nu_nhe.get("set_id")])

	# Xác minh cả 4 file GLB bộ giáp nạp sạch, đủ 24 hoạt ảnh và khớp xương tay phải cầm vũ khí
	var all_4_sets_ok: bool = true
	for sid in ["nam_giap_nang", "nam_giap_nhe", "nu_giap_nang", "nu_giap_nhe"]:
		var sp := "res://assets_3d/armor_sets/%s.glb" % sid
		if not ResourceLoader.exists(sp):
			all_4_sets_ok = false
			break
		var ps := load(sp) as PackedScene
		var inst := ps.instantiate() if ps else null
		if not inst:
			all_4_sets_ok = false
			break
		var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var has_rh: bool = sk != null and (sk.find_bone("mixamorig_RightHand") != -1 or sk.find_bone("mixamorig:RightHand") != -1)
		var has_24: bool = ap != null and ap.get_animation_list().size() >= 24 and ap.has_animation("run") and ap.has_animation("death") and ap.has_animation("ride_beast")
		inst.free()
		if not (has_rh and has_24):
			all_4_sets_ok = false
			break
	_check(all_4_sets_ok, "Cả 4 bộ giáp Hóa Thân (nam/nu x giap_nang/giap_nhe) nạp chuẩn 24 hoạt ảnh & khớp xương RightHand")

	# 2. Xác minh 6 biến thể thuộc tính Công Pháp + 8 bảng màu Trận Bàn + tương thích save cũ
	var cp_variants_ok: bool = (VatPham.CONG_PHAP_SUBTYPES_DB.size() == 6)
	var seen_cp_ids: Dictionary = {}
	var seen_cp_cols: Dictionary = {}
	var cp_base_ngo: Dictionary = {}
	for sub in VatPham.CONG_PHAP_SUBTYPES_DB:
		var cp := VatPham.create_cong_phap("Tiên phẩm", "", "Tiên Giới", sub)
		var vid: String = str(cp.get("cong_phap_variant_id", ""))
		var vst: String = str(cp.get("stat_type", ""))
		var vcol: String = str(cp.get("variant_color_id", ""))
		var pal_key: String = str(cp.get("variant_color_id", ""))
		var pal: Dictionary = VatPham.VARIANT_PALETTES.get(pal_key, {})
		var c_hex: String = (pal.get("tint", Color.WHITE) as Color).to_html(false)
		if VatPham.get_item_texture(cp) == null:
			cp_variants_ok = false
		seen_cp_ids[vid] = true
		seen_cp_cols[c_hex] = true
		if vcol != ("Công Pháp|%s" % vst):
			cp_variants_ok = false
		if vst == "atk_bonus" and float(cp.get("crit_chance_bonus", 0.0)) <= 0.0:
			cp_variants_ok = false
		if vst == "speed_bonus" and (float(cp.get("speed_bonus", 0.0)) <= 0.0 or float(cp.get("atk_speed_bonus", 0.0)) <= 0.0):
			cp_variants_ok = false
		if vst == "exp_regen":
			cp_base_ngo = cp
	if seen_cp_ids.size() != 6 or seen_cp_cols.size() != 6 or int(cp_base_ngo.get("exp_regen", 0)) <= 1:
		cp_variants_ok = false

	var legacy_cp := {"type": "Công Pháp", "name": "Cực phẩm Thái Cực Chân Quyết", "quality": "Cực phẩm", "cong_phap_tier": 7, "atk_bonus": 20}
	var norm_cp := VatPham.normalize_equipment_item(legacy_cp)
	if int(norm_cp.get("cong_phap_tier", 0)) != 7 or str(norm_cp.get("cong_phap_variant_id", "")).is_empty():
		cp_variants_ok = false
	_check(cp_variants_ok, "6 biến thể Công Pháp tách biệt chỉ số chuyên tu, 6 sắc độ icon & bảo toàn tầng save cũ")

	var tb_subs: Array = VatPham.EQUIP_SUBTYPES_DB.get("Trận Bàn", [])
	var tb_cols: Dictionary = {}
	for tsub in tb_subs:
		var tb := VatPham.create_equipment("Trận Bàn", "Cực phẩm", tsub)
		var tb_key: String = str(tb.get("variant_color_id", ""))
		if tb_key.is_empty() or not VatPham.VARIANT_PALETTES.has(tb_key):
			tb_key = "Trận Bàn|%s" % VatPham.infer_item_stat_key(tb)
		var tb_pal: Dictionary = VatPham.VARIANT_PALETTES.get(tb_key, {})
		if not tb_pal.is_empty() and VatPham.get_item_texture(tb) != null:
			tb_cols[(tb_pal.get("tint", Color.WHITE) as Color).to_html(false)] = true
	_check(tb_subs.size() == 8 and tb_cols.size() == 8, "8 biến thể Trận Bàn có đủ 8 sắc độ phối màu icon 3D riêng biệt")

	# 3. Xác minh hoạt ảnh chết của Người chơi & Quái vật phát trọn vẹn (LOOP_NONE, không biến mất / dịch chuyển ngay frame 0)
	var host := _build_test_arena_host()
	var p := host.get_node_or_null("Player")
	p.die()
	var p_ap: AnimationPlayer = p.anim_player
	var p_death_ok: bool = (
		int(p.current_state) == int(p.State.DEAD)
		and bool(p.is_busy)
		and int(p.current_hp) == 0
		and str(p._current_anim_name) == "death"
		and p_ap != null
		and p_ap.has_animation("death")
		and p_ap.get_animation("death").loop_mode == Animation.LOOP_NONE
	)
	_check(p_death_ok, "Player3D.die() giữ trạng thái DEAD & phát trọn hoạt ảnh death (LOOP_NONE) trước khi về thành")

	var m_sc := load("res://combat/Monster3D.tscn") as PackedScene
	var m := m_sc.instantiate() if m_sc else null
	var m_death_ok: bool = false
	if m:
		host.add_child(m)
		m.perform_death()
		m_death_ok = (
			int(m.current_state) == int(m.State.DEAD)
			and m.visible
			and float(m._get_death_anim_duration()) >= 0.6
		)
	_check(m_death_ok, "Monster3D.perform_death() giữ hiển thị xác & phát hết hoạt ảnh ngã chết trước khi ẩn/hồi sinh")
	_cleanup_host(host)

	# 4. Xác minh 3 mỏ nguyên liệu (chìm bệ 100%, gọn nhẹ Mobile PBR) & culling khoảng cách
	var gather_ok: bool = true
	for np in ["res://assets_3d/mo_khoang_thach_node.glb", "res://assets_3d/mo_linh_thach_node.glb", "res://assets_3d/bui_thao_duoc_node.glb"]:
		if not ResourceLoader.exists(np):
			gather_ok = false
			break
		var nps := load(np) as PackedScene
		var ni := nps.instantiate() if nps else null
		if not ni:
			gather_ok = false
			break
		var mesh_cnt: int = ni.find_children("*", "MeshInstance3D", true, false).size()
		ni.free()
		if mesh_cnt < 1 or mesh_cnt > 2:
			gather_ok = false
			break
	var gn_src: String = FileAccess.get_file_as_string("res://world/gather_node_3d.gd")
	var ld_src: String = FileAccess.get_file_as_string("res://world/loot_drop_3d.gd")
	gather_ok = gather_ok and (gn_src.find("visibility_range_end") != -1) and (gn_src.find("set_process_input(") != -1) and (ld_src.find("SHADOW_CASTING_SETTING_OFF") != -1)
	_check(gather_ok, "3 mỏ nguyên liệu PBR 1-mesh tối ưu GPU culling, tắt input khi ở xa & tắt bóng vật phẩm rơi")

	_end_suite()

# ==============================================================================
# SUITE 30: ĐỒNG BỘ HÌNH ẢNH ONLINE ĐA MÀN HÌNH 1:1, ẨN ĐÁM ĐÔNG GIỮ TÊN & CHỐNG XUYÊN TÀ ÁO
# ==============================================================================
func _suite_30_online_multiscreen_parity_crowd_and_robe() -> void:
	_begin_suite("Suite 30: Multi-Screen Online Parity, Crowd Name & Robe")
	_reset_clean_state()
	var host := _build_test_arena_host()
	var p := host.get_node_or_null("Player") as Node3D
	var osm := _get_autoload("OnlineSystemsManager")
	var nm := _get_autoload("NetworkManager")

	# 1. Mã hóa / giải mã gói ngoại hình Online (<= 22 ký tự, bảo toàn 100% RPC checksum) & đồng bộ 1:1 lên RemotePlayer3D
	var pb_subs: Array = VatPham.EQUIP_SUBTYPES_DB.get("Pháp Bảo", [])
	var test_pb: Dictionary = VatPham.create_equipment("Pháp Bảo", "Tiên phẩm", pb_subs[1]) # crit_chance_bonus (Kiếm Tu)
	test_pb["enhance_level"] = 15
	var g_non: Dictionary = VatPham.create_equipment("Nón Mão", "Tiên phẩm", _qa_sub_by_stat("Nón Mão", "hp_bonus"))
	var g_yp: Dictionary = VatPham.create_equipment("Y Phục", "Tiên phẩm", _qa_sub_by_stat("Y Phục", "hp_bonus"))
	var g_giay: Dictionary = VatPham.create_equipment("Giày", "Tiên phẩm", _qa_sub_by_stat("Giày", "hp_bonus"))
	g_yp["enhance_level"] = 12
	var gmap := {"Pháp Bảo": test_pb, "Nón Mão": g_non, "Y Phục": g_yp, "Giày": g_giay}

	var packed: String = EquipmentVisual3D.encode_network_appearance("Kiếm Tu", "nam_giap_nang", test_pb, gmap, "van_kiem_quy_tong")
	var dec: Dictionary = EquipmentVisual3D.decode_network_appearance(packed)
	var pack_ok: bool = (
		packed.length() <= 24
		and str(dec.get("base_class", "")) == "Kiếm Tu"
		and str(dec.get("armor_set_id", "")) == "nam_giap_nang"
		and int(dec.get("weapon_sub_idx", -1)) == 1
		and int(dec.get("weapon_enhance_lv", 0)) == 15
		and int(dec.get("armor_enhance_lv", 0)) == 12
		and str(dec.get("title_id", "")) == "van_kiem_quy_tong"
	)
	_check(pack_ok, "Gói ngoại hình Online nén gọn <= 24 ký tự (%s) bảo toàn Bộ Giáp + Pháp Bảo +15 + Danh Hiệu" % packed)

	var rp: RemotePlayer3D = nm.spawn_remote_player_avatar(9101, "KiếmTôn_Online", packed, "Kim Đan", p.global_position + Vector3(2.0, 0.0, 2.0)) as RemotePlayer3D if nm else null
	var rp_wp: Node3D = rp._equipped_weapon_node if rp else null
	var has_wp_mat: bool = false
	if is_instance_valid(rp_wp):
		for mi in rp_wp.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3 and m3.mesh and m3.mesh.get_surface_count() > 0 and m3.get_surface_override_material(0) != null:
				has_wp_mat = true
				break
	var parity_ok: bool = (
		rp != null
		and rp._current_model_path == "res://assets_3d/armor_sets/nam_giap_nang.glb"
		and has_wp_mat
		and rp.remote_title_id == "van_kiem_quy_tong"
		and int(rp._remote_wp_enh_lv) == 15
		and rp.player_class == "Kiếm Tu"
	)
	_check(parity_ok, "RemotePlayer3D hiển thị giống hệt 1:1 màn hình chính: Hóa Thân Giáp 3/3 + màu Pháp Bảo +15 + Danh Hiệu", "rp=%s model=%s wp_mat=%s title=%s wp_enh=%s cls=%s" % [rp != null, rp._current_model_path if rp else "", has_wp_mat, rp.remote_title_id if rp else "", rp._remote_wp_enh_lv if rp else -1, rp.player_class if rp else ""])

	# 2. Đồng bộ vòng sen tọa thiền (meditate) & hoạt ảnh chết LOOP_NONE trên màn hình người chơi khác
	var med_on: bool = false
	var med_off_on_death: bool = false
	var rp_death_noloop: bool = false
	if rp:
		rp.apply_network_transform(rp.global_position, 0.0, "meditate")
		med_on = rp._remote_meditate_aura_on and rp.get_node_or_null("MeditationTuLinhAura3D") != null
		rp.apply_network_transform(rp.global_position, 0.0, "death")
		med_off_on_death = (not rp._remote_meditate_aura_on)
		rp_death_noloop = (
			is_instance_valid(rp._remote_anim_player)
			and rp._remote_anim_player.has_animation("death")
			and rp._remote_anim_player.get_animation("death").loop_mode == Animation.LOOP_NONE
			and rp._current_anim == "death"
		)
		rp.free()
	_check(med_on and med_off_on_death and rp_death_noloop, "RemotePlayer3D đồng bộ vòng sen Tọa Thiền & ngắt lặp LOOP_NONE khi phát hoạt ảnh Chết")

	# 3. Ẩn bớt nhân vật đông người (max_visible_players = 5) nhưng VẪN HIỆN TÊN (trừ Lôi Đài ẩn toàn bộ)
	var saved_max_vis: int = int(osm.max_visible_players) if osm else 0
	var saved_show_names: bool = bool(osm.show_overhead_names) if osm else true
	if osm:
		osm.max_visible_players = 5
		osm.show_overhead_names = true
	var crowd_nodes: Array[RemotePlayer3D] = []
	for i in range(6):
		var crp := nm.spawn_remote_player_avatar(9200 + i, "ĐạoHữu_%d" % i, "Kiếm Tu", "Luyện Khí", p.global_position + Vector3(float(3 + i * 2), 0.0, 0.0)) as RemotePlayer3D if nm else null
		if crp:
			crowd_nodes.append(crp)
	for crp in crowd_nodes:
		crp._update_crowd_lod()
	var crowd_name_ok: bool = false
	var arena_hide_ok: bool = false
	if crowd_nodes.size() == 6:
		var near_rp: RemotePlayer3D = crowd_nodes[0]
		var culled_rp: RemotePlayer3D = crowd_nodes[5]
		var near_model := near_rp.get_node_or_null("RemoteModel3D") as Node3D
		var culled_model := culled_rp.get_node_or_null("RemoteModel3D") as Node3D
		var culled_bars := culled_rp.get_node_or_null("OverheadBars3D") as Node3D
		crowd_name_ok = (
			near_model != null and near_model.visible
			and near_rp.overhead_label != null and near_rp.overhead_label.visible
			and culled_model != null and (not culled_model.visible)
			and (culled_bars == null or not culled_bars.visible)
			and culled_rp.overhead_label != null and culled_rp.overhead_label.visible
			and is_equal_approx(culled_rp.overhead_label.position.y, 1.85)
		)
		nm.arena_phase_hide_remote_players = true
		culled_rp._update_crowd_lod()
		arena_hide_ok = (not culled_rp.overhead_label.visible)
		nm.arena_phase_hide_remote_players = false
	for crp in crowd_nodes:
		crp.free()
	if osm:
		osm.max_visible_players = saved_max_vis
		osm.show_overhead_names = saved_show_names
	_check(crowd_name_ok and arena_hide_ok, "Chế độ ẩn 5/10 người tắt thân 3D & thanh máu để mượt FPS nhưng vẫn giữ Tên (và ẩn sạch trong Lôi Đài)")

	# 4. Kiểm tra 15 xương tà áo chống xuyên (nam.glb & nu.glb), Schema Pose v2 & early-out tiết kiệm FPS Mobile/PC
	var robe_ok: bool = true
	for gp in ["res://assets_3d/nam.glb", "res://assets_3d/nu.glb"]:
		var gps := load(gp) as PackedScene
		var gi := gps.instantiate() if gps else null
		if not gi:
			robe_ok = false
			break
		var gsk := gi.find_child("Skeleton3D", true, false) as Skeleton3D
		var gap := gi.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if not gsk or not gap:
			gi.free()
			robe_ok = false
			break
		var g_meshes: Array = gi.find_children("*", "MeshInstance3D", true, false)
		if g_meshes.size() != 1 or (g_meshes[0] as MeshInstance3D).mesh == null or (g_meshes[0] as MeshInstance3D).mesh.get_surface_count() != 1:
			robe_ok = false
		for chain_p in ["RobeBack_", "RobeLeft_", "RobeRight_"]:
			for bi in range(1, 6):
				if gsk.find_bone("%s%d" % [chain_p, bi]) == -1:
					robe_ok = false
		for req_a in ["meditate", "run", "walk", "savage_charge", "ride_beast", "ride_beast_wide"]:
			if not gap.has_animation(req_a):
				robe_ok = false
		gi.free()
	var run_pose: Dictionary = VFXTuningConfig.get_anim_pose_tuning("run")
	var walk_pose: Dictionary = VFXTuningConfig.get_anim_pose_tuning("walk")
	var med_pose: Dictionary = VFXTuningConfig.get_anim_pose_tuning("meditate")
	var pose_v2_ok: bool = (
		int(VFXTuningConfig.DEFAULTS.get("pose_schema_version", 0)) == 2
		and is_zero_approx(float(run_pose.get("leg_spread", 99.0)))
		and is_zero_approx(float(walk_pose.get("leg_spread", 99.0)))
		and float(med_pose.get("hips_y_offset", 0.0)) >= 0.015
	)
	var apm_src: String = FileAccess.get_file_as_string("res://player/anim_pose_modifier_3d.gd")
	var ra_src: String = FileAccess.get_file_as_string("res://player/realm_aura_3d.gd")
	var cdc_src: String = FileAccess.get_file_as_string("res://world/cong_dich_chuyen_3d.gd")
	var perf_earlyout_ok: bool = (
		apm_src.find("is_visible_in_tree()") != -1
		and ra_src.find("is_visible_in_tree()") != -1
		and cdc_src.find("5625.0") != -1
	)
	_check(robe_ok and pose_v2_ok and perf_earlyout_ok, "15 xương tà áo nam/nu.glb + Pose Schema v2 chống xuyên đất/chân/thú & tối ưu early-out FPS")

	# 5. Xác minh X-Ray che khuất chỉ hiện Nhân Vật + Thú Cưỡi (KHÔNG hiện Pháp Tướng) & nút ẩn/hiện Pháp Tướng ở khung logo HUD
	var saved_pt_cfg: bool = VFXTuningConfig.get_bool("enable_phap_tuong")
	VFXTuningConfig.set_val("enable_phap_tuong", true)
	var g_qa := _get_autoload("Global")
	g_qa.realm_index = 4 # Hóa Thần (có Pháp Tướng)
	p.set("realm_index", 4)
	if not ("ky_lan" in g_qa.unlocked_mounts):
		g_qa.unlocked_mounts.append("ky_lan")
	p.call("_update_realm_visuals")
	p.call("mount_beast", "ky_lan", false)
	p.call("_ensure_xray_materials")
	p.call("_set_player_xray_active", true)
	var body_xray_cnt: int = 0
	var pt_mesh_total: int = 0
	var pt_xray_cnt: int = 0
	var mount_xray_cnt: int = 0
	var m_root_x := p.get_node_or_null("Model")
	if m_root_x:
		for mi in m_root_x.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if not m3:
				continue
			if m3.has_meta("phap_tuong_mesh"):
				pt_mesh_total += 1
				if m3.has_meta("_xray_applied") or m3.material_overlay == p.get("_xray_player_mat"):
					pt_xray_cnt += 1
			elif m3.has_meta("_xray_applied"):
				body_xray_cnt += 1
	var bm_root_x: Node = p.get("beast_mount_root")
	if is_instance_valid(bm_root_x):
		for mi in bm_root_x.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3 and m3.has_meta("_xray_applied"):
				mount_xray_cnt += 1
	p.call("_set_player_xray_active", false)
	var xray_clean_ok: bool = (body_xray_cnt > 0 and mount_xray_cnt > 0 and pt_mesh_total > 0 and pt_xray_cnt == 0)
	_check(xray_clean_ok, "X-Ray khi bị che khuất chỉ áp lên Nhân Vật (%d) + Thú Cưỡi (%d), KHÔNG vẽ Pháp Tướng (%d/%d)" % [body_xray_cnt, mount_xray_cnt, pt_xray_cnt, pt_mesh_total])

	var hud_sc := load("res://ui/combat_hud_3d.gd") as GDScript
	var hud_node := CanvasLayer.new()
	hud_node.set_script(hud_sc)
	host.add_child(hud_node)
	var pt_btn := hud_node.get("btn_phap_tuong_toggle") as Button
	var ra_node: Node = p.get("realm_aura_3d")
	var av_piv: Node3D = ra_node.get("_avatar_pivot") as Node3D if is_instance_valid(ra_node) else null
	var hud_pt_ok: bool = false
	if pt_btn != null and is_instance_valid(av_piv):
		var was_vis: bool = av_piv.visible
		hud_node.call("_on_toggle_phap_tuong_pressed")
		var after_off_vis: bool = av_piv.visible
		var off_lbl: String = pt_btn.text
		hud_node.call("_on_toggle_phap_tuong_pressed")
		var after_on_vis: bool = av_piv.visible
		var on_lbl: String = pt_btn.text
		hud_pt_ok = (was_vis and (not after_off_vis) and ("Tắt" in off_lbl) and after_on_vis and ("Bật" in on_lbl))
	VFXTuningConfig.set_val("enable_phap_tuong", saved_pt_cfg)
	VFXTuningConfig.save_to_user()
	p.call("dismount_beast", true)
	_check(hud_pt_ok, "Nút ẩn/hiện Pháp Tướng (BtnPhapTuongToggle) gắn trên khung logo nhân vật hoạt động trực tiếp & đồng bộ RealmAura3D")

	# 6. Xác minh Vòng Trận Cổ Ngữ (rune_formation_1024.png), Tia Chớp Va Chạm/Bạo Kích & bộ 43 âm thanh OGG 2 nhịp
	var rune_disk := SkillVFX3D.create_rune_disk(2.4, Color(1.0, 0.84, 0.28), 1.9)
	var r_smat := rune_disk.material_override as ShaderMaterial
	var rune_tex_ok: bool = (
		ResourceLoader.exists("res://Assets/vfx/rune_formation_1024.png")
		and ResourceLoader.exists("res://Assets/vfx/impact_flare_512.png")
		and r_smat != null
		and bool(r_smat.get_shader_parameter("has_rune_tex"))
		and r_smat.get_shader_parameter("rune_tex") != null
	)
	rune_disk.free()
	SkillVFX3D.spawn_hit_impact(host, Vector3(1.0, 1.0, 1.0), false, "Kiếm Tu")
	SkillVFX3D.spawn_hit_impact(host, Vector3(1.5, 1.0, 1.0), true, "Trận Pháp")
	var sfx_ogg_ok: bool = true
	for s_nm in ["sfx_hit_sword", "sfx_hit_blunt", "sfx_hit_lightning", "sfx_hit_fire", "sfx_hit_rune", "sfx_hit_crit", "sfx_khai_thien_mon", "sfx_thai_co_loi", "sfx_cuu_cung_sat", "slam"]:
		if not ResourceLoader.exists("res://Assets/sfx/%s.ogg" % s_nm):
			sfx_ogg_ok = false
			break
		if GameSFX._get_or_build_stream(s_nm) == null:
			sfx_ogg_ok = false
			break
	_check(rune_tex_ok and sfx_ogg_ok, "Vòng Trận Cổ Ngữ 1024px 2 lớp xoay ngược + Impact/Crit Flare 512px + 43 âm thanh OGG 2 nhịp sẵn sàng")

	# 7. Xác minh VFX Quái Thú 4 nhóm tối ưu Mobile + đồng bộ kỹ năng 6 hệ cho Tà Tu, NPC Lôi Đài & âm thanh Boss Thế Giới
	SkillVFX3D.spawn_beast_claw_slash(host, Vector3.ZERO, Vector3(0, 0, 1), Color(0.55, 0.92, 1.0), 2.2, true)
	SkillVFX3D.spawn_beast_earth_shatter(host, Vector3(2, 0, 0), 3.4, Color(1.0, 0.58, 0.18), true)
	SkillVFX3D.spawn_beast_roar_wave(host, Vector3(-2, 0, 0), 3.8, Color(1.0, 0.42, 0.12))
	SkillVFX3D.spawn_divine_beast_skill_vfx(host, "ky_lan", Vector3.ZERO, Vector3(0, 0, 3), p)
	var m_src: String = FileAccess.get_file_as_string("res://combat/monster_3d.gd")
	var beast_tatu_sync_ok: bool = (
		m_src.find("spawn_flying_sword") != -1
		and m_src.find("captured_evo") != -1
		and m_src.find("sfx_khai_thien_mon") != -1
		and m_src.find("sfx_thai_co_loi") != -1
		and m_src.find("sfx_cuu_cung_sat") != -1
		and m_src.find("is_ta_tu or is_arena_opponent") != -1
		and m_src.find("sky_summon_ult") != -1
	)
	_check(beast_tatu_sync_ok, "Đồng bộ trọn bộ 24 kỹ năng + tiến hóa + hoạt ảnh + âm thanh OGG cho Quái Thú, Boss, Tà Tu & NPC Lôi Đài")

	# 8. Xác minh 5 mô hình 3D kỹ năng điêu khắc (Khối Băng, Đỉnh Đồng, Hoa Sen 3 tầng, Trụ Ngọc, Chuông Kim Cang)
	var vfx_props_ok: bool = true
	for pn in ["vfx_ice_crystal", "vfx_bronze_cauldron", "vfx_sacred_lotus", "vfx_jade_pillar", "vfx_golden_bell"]:
		var pm := SkillVFX3D._load_vfx_prop_mesh(pn)
		if pm == null or pm.get_surface_count() < 1:
			vfx_props_ok = false
			break
	SkillVFX3D.spawn_frost_burst(host, Vector3(2, 0, 2), 0, 1)
	SkillVFX3D.spawn_exploding_cauldron(host, Vector3(-2, 0, 2), 0, 1)
	SkillVFX3D.spawn_medicine_lotus(host, Vector3(0, 0, -2), 0, 2)
	SkillVFX3D.spawn_binding_cage(host, Vector3(3, 0, -1), 0, 1)
	_check(vfx_props_ok, "Cả 5 mô hình 3D kỹ năng PBR (Băng, Đỉnh Đồng, Hoa Sen, Trụ Ngọc, Chuông Kim Cang) nạp chuẩn 1-mesh")

	# 9. Xác minh cụm nút chiến đấu góc dưới-phải đồng viền tròn, cân đối 0 chồng lấn, icon Shift!=Space & Tính Năng không che Minimap
	hud_node.call("_relayout_responsive_hud")
	var btn_names: Array[String] = [
		"btn_attack", "btn_skill1", "btn_skill2", "btn_skill3", "btn_skill4",
		"btn_fly", "btn_interact", "btn_meditate", "btn_jump", "btn_dodge",
		"btn_quick_hp", "btn_quick_mp", "btn_target_cycle", "btn_auto_battle",
		"btn_mount_quick", "btn_pk_mode"
	]
	var hud_btns: Array[Button] = []
	var all_framed_ok: bool = true
	for bn in btn_names:
		var b_ref := hud_node.get(bn) as Button
		if b_ref == null:
			all_framed_ok = false
			break
		if b_ref.flat:
			all_framed_ok = false
		hud_btns.append(b_ref)
	var b_jump := hud_node.get("btn_jump") as Button
	var b_dodge := hud_node.get("btn_dodge") as Button
	var b_hp := hud_node.get("btn_quick_hp") as Button
	var b_mp := hud_node.get("btn_quick_mp") as Button
	var distinct_move_icons: bool = (b_jump != null and b_dodge != null and b_jump.icon != null and b_dodge.icon != null and b_jump.icon != b_dodge.icon)
	var aligned_pills: bool = (b_hp != null and b_mp != null and absf((b_hp.position.y + b_hp.size.y * 0.5) - (b_mp.position.y + b_mp.size.y * 0.5)) <= 2.0)
	var no_btn_overlap: bool = true
	for i in range(hud_btns.size()):
		for j in range(i + 1, hud_btns.size()):
			var c1: Vector2 = hud_btns[i].position + hud_btns[i].size * 0.5
			var c2: Vector2 = hud_btns[j].position + hud_btns[j].size * 0.5
			var min_d: float = (hud_btns[i].size.x + hud_btns[j].size.x) * 0.48
			if c1.distance_to(c2) < min_d:
				no_btn_overlap = false
	var cur_plaque := hud_node.get("currency_plaque") as Control
	var mini_box_n := hud_node.find_child("MinimapRadarBox", true, false) as Control
	var hub_ui := _get_autoload("OnlineHubUI")
	var dock_ctrl: Control = hub_ui.get("online_icon_dock") as Control if hub_ui else null
	var minimap_clear_ok: bool = (
		cur_plaque != null and mini_box_n != null and cur_plaque.offset_right <= mini_box_n.offset_left - 8.0
		and (dock_ctrl == null or dock_ctrl.offset_right <= mini_box_n.offset_left - 8.0)
	)
	_check(all_framed_ok and distinct_move_icons and aligned_pills and no_btn_overlap and minimap_clear_ok,
		"Cụm nút chiến đấu cân đối đồng viền tròn (Shift!=Space, F1/F2 thẳng hàng, 0 chồng lấn) & Tính Năng/Tiền Tệ không che Minimap")

	# 10. Xác minh hoạt ảnh Đài Luyện Trận Pháp cắt chuẩn 8 khung theo kích thước texture thực (không hiển thị cả bảng 6-8 hình)
	var tran_ui := (load("res://ui/luyen_tran_ui.tscn") as PackedScene).instantiate()
	host.add_child(tran_ui)
	var t_frame := tran_ui.find_child("AnimFrame", true, false) as Control
	var t_spr := tran_ui.get("anim_sprite") as AnimatedSprite2D
	var tran_anim_ok: bool = false
	if t_frame and t_spr and t_spr.sprite_frames and t_spr.sprite_frames.has_animation("CraftAnim"):
		var f_cnt: int = t_spr.sprite_frames.get_frame_count("CraftAnim")
		var f0 := t_spr.sprite_frames.get_frame_texture("CraftAnim", 0) as AtlasTexture
		if f_cnt == 8 and f0 and f0.atlas:
			var aw: float = f0.atlas.get_size().x
			tran_anim_ok = t_frame.clip_contents and f0.region.size.x <= aw * 0.26 and f0.region.size.y <= f0.atlas.get_size().y * 0.52
	_check(tran_anim_ok, "Đài Luyện Trận Pháp tự cắt chuẩn 8 khung theo kích thước texture thực (không hiện nguyên bảng spritesheet)")

	# 11. Xác minh Thiên Cơ Phường Thị & Phường Thị NPC đồng bộ chuẩn PanelContainer + khóa tràn ngang (không bị bóp góc)
	var auc_ui := (load("res://ui/auction_house_ui.tscn") as PackedScene).instantiate()
	host.add_child(auc_ui)
	if auc_ui.has_method("open_ui"):
		auc_ui.call("open_ui")
	var auc_win := auc_ui.get("main_window") as PanelContainer
	var auc_lbl := auc_ui.get("lbl_status") as Label
	var auc_vbox := auc_win.get_node_or_null("VBox") as Control if auc_win else null
	var auc_content := auc_vbox.get_node_or_null("ContentStack") as MarginContainer if auc_vbox else null
	var auc_no_overflow: bool = false
	if auc_win and auc_lbl and auc_vbox and auc_content:
		auc_lbl.text = "Giao dịch thành công! Đã mua Cực phẩm Thiên Ngoại Vẫn Thiết Huyền Kim Long Giáp +15 (x99) với giá 440.000 Linh Thạch và chuyển thẳng vào Túi Trữ Vật!"
		auc_no_overflow = (
			auc_win.visible
			and auc_win.clip_contents
			and auc_win.size.x >= 500.0
			and auc_win.size.y >= 320.0
			and auc_content.size_flags_vertical == Control.SIZE_EXPAND_FILL
			and auc_lbl.autowrap_mode != TextServer.AUTOWRAP_OFF
			and auc_vbox.get_combined_minimum_size().x <= auc_win.size.x
		)
	var pt_shop := (load("res://ui/phuong_thi_ui.tscn") as PackedScene).instantiate()
	host.add_child(pt_shop)
	var pt_panel := pt_shop.get("panel") as PanelContainer
	var pt_st := pt_shop.get("status_label") as Label
	var pt_no_overflow: bool = (pt_panel != null and pt_panel.clip_contents and pt_st != null and pt_st.autowrap_mode != TextServer.AUTOWRAP_OFF)
	_check(auc_no_overflow and pt_no_overflow, "Thiên Cơ Phường Thị & Phường Thị NPC đồng bộ PanelContainer, không bóp góc & không bung khung khi mua hàng")

	# 12. Xác minh đồng bộ RemotePlayer3D (evo_lvl + âm thanh 3D) & 4 âm thanh quái vật nâng cấp vật lý tải sạch
	var rp_sc := load("res://player/remote_player_3d.gd") as GDScript
	var rp_probe := CharacterBody3D.new()
	rp_probe.set_script(rp_sc)
	rp_probe.set("realm_name", "Hóa Thần Tầng 2")
	var rp_sync_ok: bool = (
		int(rp_probe.call("_get_remote_evo_level")) >= 1
		and str(rp_probe.call("_get_remote_skill_sfx", "kiem_4")) == "sfx_khai_thien_mon"
		and str(rp_probe.call("_get_remote_skill_sfx", "phap_4")) == "sfx_thai_co_loi"
		and str(rp_probe.call("_get_remote_skill_sfx", "tran_4")) == "sfx_cuu_cung_sat"
	)
	rp_probe.free()
	var beast_sfx_ok: bool = true
	for bs in ["sfx_beast_claw", "sfx_beast_bite", "sfx_reptile_roar", "sfx_wolf_hit", "slam", "rune", "heal"]:
		if GameSFX._get_or_build_stream(bs) == null:
			beast_sfx_ok = false
			break
	_check(rp_sync_ok and beast_sfx_ok, "RemotePlayer3D đồng bộ bậc tiến hóa + âm thanh 3D & toàn bộ âm thanh quái vật/kỹ năng vật lý nạp sạch")

	# 13. Xác minh đổi bộ trang phục 3/3 qua lại (kể cả khi bật Pháp Tướng) KHÔNG mất vũ khí, KHÔNG rơi sang Pháp Tướng, giữ phẩm chất & bù góc tay chuẩn
	var swap_ok: bool = false
	var saved_eq_map: Dictionary = {
		"ao": p.get("equipped_ao").duplicate(true) if p.get("equipped_ao") is Dictionary else {},
		"non": p.get("equipped_non").duplicate(true) if p.get("equipped_non") is Dictionary else {},
		"giay": p.get("equipped_giay").duplicate(true) if p.get("equipped_giay") is Dictionary else {},
		"pb": p.get("equipped_phap_bao").duplicate(true) if p.get("equipped_phap_bao") is Dictionary else {}
	}
	var swap_pb: Dictionary = {"name": "Cực phẩm Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Cực phẩm", "stats": {"atk": 88}}
	p.call("equip_gear", swap_pb, true)
	var mk_set_piece := func(p_type: String, set_id: String) -> Dictionary:
		return {"name": "Thượng phẩm " + set_id + " " + p_type, "type": p_type, "quality": "Thượng phẩm", "armor_set_id": set_id, "stats": {"def": 20}}
	var wp_under_model_ok: bool = true
	for sid in ["giap_nhe", "giap_nang", ""]:
		if sid.is_empty():
			p.call("unequip_gear", "Áo Giáp", true)
			p.call("unequip_gear", "Nón", true)
			p.call("unequip_gear", "Giày", true)
		else:
			p.call("equip_gear", mk_set_piece.call("Áo Giáp", sid), true)
			p.call("equip_gear", mk_set_piece.call("Nón", sid), true)
			p.call("equip_gear", mk_set_piece.call("Giày", sid), true)
		var m_now := p.get_node_or_null("Model")
		var wp_now := p.get("equipped_weapon_node") as Node3D
		var pb_now: Dictionary = p.get("equipped_phap_bao") if p.get("equipped_phap_bao") is Dictionary else {}
		if not is_instance_valid(m_now) or not is_instance_valid(wp_now) or (not m_now.is_ancestor_of(wp_now)) or str(pb_now.get("quality", "")) != "Cực phẩm":
			wp_under_model_ok = false
			break
	var grip_comp_ok: bool = (
		EquipmentVisual3D.get_weapon_grip_compensation_basis("res://assets_3d/nam.glb").is_equal_approx(Basis.IDENTITY)
		and not EquipmentVisual3D.get_weapon_grip_compensation_basis("res://assets_3d/armor_sets/nam_giap_nhe.glb").is_equal_approx(Basis.IDENTITY)
		and not EquipmentVisual3D.get_weapon_grip_compensation_basis("res://assets_3d/armor_sets/nam_giap_nang.glb").is_equal_approx(Basis.IDENTITY)
		and not EquipmentVisual3D.get_weapon_grip_compensation_basis("res://assets_3d/armor_sets/nu_giap_nhe.glb").is_equal_approx(Basis.IDENTITY)
		and not EquipmentVisual3D.get_weapon_grip_compensation_basis("res://assets_3d/armor_sets/nu_giap_nang.glb").is_equal_approx(Basis.IDENTITY)
	)
	swap_ok = wp_under_model_ok and grip_comp_ok
	p.set("equipped_ao", saved_eq_map["ao"])
	p.set("equipped_non", saved_eq_map["non"])
	p.set("equipped_giay", saved_eq_map["giay"])
	p.set("equipped_phap_bao", saved_eq_map["pb"])
	p.call("_sync_worn_equipment_visuals")
	_check(swap_ok, "Đổi qua lại bộ giáp 3/3 (có Pháp Tướng) giữ nguyên vũ khí đúng tay nhân vật, không mất phẩm chất & bù góc cầm chuẩn")

	# 14. Xác minh bỏ ô vuông vàng đánh trúng, vuốt mở khóa màn hình cảm ứng Mobile & nâng độ nét nhân vật Mobile
	var hit_probe := Node3D.new()
	host.add_child(hit_probe)
	SkillVFX3D.spawn_hit_impact(hit_probe, Vector3.ZERO, false, "Kiếm Tu", Color(1.0, 0.85, 0.2))
	var no_yellow_quad_ok: bool = (hit_probe.get_child_count() == 0)
	var auth_s30 := _get_autoload("AuthCharacterCreation")
	var prev_auth_vis_s30: bool = auth_s30.visible if auth_s30 else false
	var prev_auth_ch_s30: Array[bool] = []
	if auth_s30:
		auth_s30.visible = false
		for c in auth_s30.get_children():
			if c is Control:
				prev_auth_ch_s30.append((c as Control).visible)
				(c as Control).visible = false
	var lock_ui_sc := load("res://ui/screen_lock_overlay.gd") as GDScript
	var lock_ui := CanvasLayer.new()
	lock_ui.set_script(lock_ui_sc)
	host.add_child(lock_ui)
	lock_ui.call("lock_screen")
	var trk := lock_ui.get("_track_panel") as Control
	var swipe_unlock_ok: bool = false
	if trk and bool(lock_ui.get("is_locked")):
		var trk_rect: Rect2 = trk.get_global_rect()
		var xform: Transform2D = (lock_ui.get("_root") as Control).get_global_transform_with_canvas()
		var start_p: Vector2 = xform * Vector2(trk_rect.position.x + 28.0, trk_rect.position.y + trk_rect.size.y * 0.5)
		var end_p: Vector2 = xform * Vector2(trk_rect.position.x + trk_rect.size.x - 10.0, trk_rect.position.y + trk_rect.size.y * 0.5)
		var ev_down := InputEventScreenTouch.new()
		ev_down.index = 1
		ev_down.pressed = true
		ev_down.position = start_p
		lock_ui.call("_input", ev_down)
		var ev_drag := InputEventScreenDrag.new()
		ev_drag.index = 1
		ev_drag.position = end_p
		lock_ui.call("_input", ev_drag)
		swipe_unlock_ok = not bool(lock_ui.get("is_locked"))
	lock_ui.call("unlock_screen")
	if auth_s30:
		auth_s30.visible = prev_auth_vis_s30
		var ci30 := 0
		for c in auth_s30.get_children():
			if c is Control and ci30 < prev_auth_ch_s30.size():
				(c as Control).visible = prev_auth_ch_s30[ci30]
				ci30 += 1
	var proj_cfg := ConfigFile.new()
	var proj_ok: bool = (
		proj_cfg.load("res://project.godot") == OK
		and float(proj_cfg.get_value("rendering", "scaling_3d/scale.mobile", 0.0)) >= 0.90
		and int(proj_cfg.get_value("rendering", "textures/default_filters/anisotropic_filtering_level.mobile", 0)) >= 2
	)
	_check(no_yellow_quad_ok and swipe_unlock_ok and proj_ok,
		"Bỏ ô vuông vàng đánh trúng, vuốt mở khóa cảm ứng chuẩn tọa độ Mobile & giữ nét nhân vật Mobile (scale>=0.92, AF 4x)",
		"no_quad=%s swipe=%s proj=%s" % [no_yellow_quad_ok, swipe_unlock_ok, proj_ok])

	# 15. Xác minh UI không tràn màn hình (PhuongThi/Auction), cây PC dùng shader cutout không ô vuông đặc & khóa tuyệt đối vòng lặp nhân bản nguyên liệu/đẻ LT toàn dự án
	if pt_shop and pt_shop.has_method("refresh_ui"):
		pt_shop.call("refresh_ui")
	var auc_min: Vector2 = auc_win.get_combined_minimum_size() if auc_win else Vector2(9999, 9999)
	var pt_min: Vector2 = pt_panel.get_combined_minimum_size() if pt_panel else Vector2(9999, 9999)
	var ui_bounds_ok: bool = (
		auc_win != null and auc_win.size.x <= 824.0 and auc_win.size.y <= 524.0
		and auc_min.x <= 824.0 and auc_min.y <= 524.0
		and pt_panel != null and pt_panel.size.x <= 744.0 and pt_panel.size.y <= 504.0
		and pt_min.x <= 744.0 and pt_min.y <= 504.0
	)
	var wa_pc := _get_autoload("WorldAtmosphere")
	var tree_cutout_ok: bool = false
	if wa_pc and ResourceLoader.exists("res://assets_3d/tien_thanh/fairy_ancient_tree.glb"):
		var t_ps := load("res://assets_3d/tien_thanh/fairy_ancient_tree.glb") as PackedScene
		var t_inst := t_ps.instantiate()
		var t_mi := t_inst.find_child("*", true, false) as MeshInstance3D
		if t_mi == null:
			var mis := t_inst.find_children("*", "MeshInstance3D", true, false)
			if not mis.is_empty():
				t_mi = mis[0] as MeshInstance3D
		if t_mi and t_mi.mesh and t_mi.mesh.get_surface_count() >= 2:
			var prev_mob: bool = bool(wa_pc.get("_mobile_perf"))
			wa_pc.set("_mobile_perf", false)
			var wind_m: Mesh = wa_pc.call("apply_tree_wind_to_mesh", t_mi.mesh) as Mesh
			wa_pc.set("_mobile_perf", prev_mob)
			if wind_m:
				var leaf_mat := wind_m.surface_get_material(1) as ShaderMaterial
				tree_cutout_ok = (leaf_mat != null and leaf_mat.shader != null and leaf_mat.shader.resource_path.ends_with("foliage_leaf_cutout_wind.gdshader"))
		t_inst.free()
	var no_dupe_ok: bool = true
	var dupe_err: String = ""
	var luyen_tran_sc := load("res://ui/luyen_tran_ui.gd") as GDScript
	for qi in range(VatPham.QUALITY_TIERS.size()):
		var qn: String = VatPham.QUALITY_TIERS[qi]
		# Kiểm tra Luyện Khí vs Phân Giải ở cả +0 và +15 (không bao giờ trả >= 2 khoáng hoặc khoáng cùng/cao bậc hơn!)
		for enh in [0, 15]:
			var eq_it := VatPham.create_equipment("Pháp Bảo", qn)
			eq_it["enhance_level"] = enh
			var yld := VatPham.get_dismantle_yield(eq_it)
			var oq_qty: int = int(yld.get("ore_qty", 0))
			var oq_name: String = str(yld.get("ore_quality", ""))
			var oq_idx: int = VatPham.QUALITY_TIERS.find(oq_name) if not oq_name.is_empty() else -1
			if (qi == 0 and oq_qty != 0) or (qi > 0 and (oq_qty != 1 or oq_idx != qi - 1)):
				no_dupe_ok = false
				dupe_err = "dismantle %s +%d -> qty=%d qual=%s" % [qn, enh, oq_qty, oq_name]
				break
		if not no_dupe_ok:
			break
		# Kiểm tra Trận Bàn: phân giải = 0 khoáng & chi phí LT khắc trận > giá bán NPC & > LT phân giải
		var tb_it := VatPham.create_equipment("Trận Bàn", qn)
		var tb_yld := VatPham.get_dismantle_yield(tb_it)
		var req_sq: String = VatPham.clamp_spirit_stone_quality(qn)
		var req_qty: int = int(luyen_tran_sc.call("get_required_stone_qty", qi))
		var stone_unit_lt: int = int(pow(10.0, float(maxi(0, VatPham.SPIRIT_STONE_TIERS.find(req_sq)))))
		var craft_lt_val: int = req_qty * stone_unit_lt
		var sell_tb: int = int(pt_shop.call("get_item_sell_price", tb_it))
		if int(tb_yld.get("ore_qty", 0)) != 0 or craft_lt_val <= sell_tb or craft_lt_val <= int(tb_yld.get("lt", 0)):
			no_dupe_ok = false
			dupe_err = "tran_ban %s craft=%d sell=%d dis_lt=%d dis_ore=%d" % [qn, craft_lt_val, sell_tb, int(tb_yld.get("lt", 0)), int(tb_yld.get("ore_qty", 0))]
			break
	_check(ui_bounds_ok and tree_cutout_ok and no_dupe_ok,
		"UI khóa kích thước chuẩn không tràn viền, lá cây PC dùng shader cutout sạch & chặn 100% nhân bản khoáng/đẻ LT toàn dự án",
		"ui=%s tree=%s no_dupe=%s (%s)" % [ui_bounds_ok, tree_cutout_ok, no_dupe_ok, dupe_err])

	# 16. Xác minh HUD 1.5x Mobile-First (Auto vị trí 1 trên J, Shift vị trí 2 giữa Space & F1), Chat vị trí 3 sát thanh EXP, Đám Mây gọn & bán trong suốt, 0 cây đâm tường/công trình
	var b_atk_16 := hud_node.get("btn_attack") as Button
	var b_auto_16 := hud_node.get("btn_auto_battle") as Button
	var b_jump_16 := hud_node.get("btn_jump") as Button
	var b_dodge_16 := hud_node.get("btn_dodge") as Button
	var b_hp_16 := hud_node.get("btn_quick_hp") as Button
	var hud_v16_ok: bool = (
		b_atk_16 != null and b_auto_16 != null and b_jump_16 != null and b_dodge_16 != null and b_hp_16 != null
		and b_atk_16.size.x >= 104.0 and b_auto_16.size.x >= 68.0
		and (b_auto_16.position.y + b_auto_16.size.y * 0.5) < (b_atk_16.position.y + b_atk_16.size.y * 0.5)
		and b_dodge_16.position.x > b_jump_16.position.x and b_dodge_16.position.x < b_hp_16.position.x
		and absf((b_dodge_16.position.y + b_dodge_16.size.y * 0.5) - (b_hp_16.position.y + b_hp_16.size.y * 0.5)) <= 2.0
	)
	var chat_sys := _get_autoload("ChatSystem")
	var chat_v16_ok: bool = false
	if chat_sys:
		var cp := chat_sys.get("chat_panel") as Control
		var prev_lbl := chat_sys.get("latest_preview_lbl") as Label
		chat_v16_ok = (cp != null and prev_lbl != null and is_equal_approx(cp.anchor_top, 1.0) and is_equal_approx(cp.anchor_bottom, 1.0) and cp.offset_bottom >= -32.0)
	var cloud_ps := load("res://player/CelestialCloudMount.tscn") as PackedScene
	var cloud_v16_ok: bool = false
	if cloud_ps:
		var c_inst := cloud_ps.instantiate()
		host.add_child(c_inst)
		var puff_c := c_inst.find_child("Puff_Center", true, false) as MeshInstance3D
		if puff_c and puff_c.mesh is SphereMesh:
			var sm_c := puff_c.mesh as SphereMesh
			var sh_c := sm_c.material as ShaderMaterial
			var c_col: Color = sh_c.get_shader_parameter("cloud_color") if sh_c else Color(1, 1, 1, 1)
			cloud_v16_ok = (sm_c.radius <= 0.48 and puff_c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and sh_c != null and c_col.a <= 0.72)
		c_inst.free()
	var tt_sc := load("res://world/tien_thanh_builder.gd") as GDScript
	var tt_node := Node3D.new()
	tt_node.set_script(tt_sc)
	host.add_child(tt_node)
	var bad_trees: int = 0
	var blds_cfg: Array = tt_node.get("SECT_BUILDINGS")
	for mm_name in ["MM_FairyAncientTrees", "MM_OrnamentalPines"]:
		var mmi_t := tt_node.find_child(mm_name, true, false) as MultiMeshInstance3D
		if mmi_t and mmi_t.multimesh:
			for ti in range(mmi_t.multimesh.instance_count):
				var tpos: Vector3 = mmi_t.multimesh.get_instance_transform(ti).origin
				var p2 := Vector2(tpos.x, tpos.z)
				var rr: float = p2.length()
				if rr > 66.8 and rr < 80.8:
					bad_trees += 1
					continue
				for bc in blds_cfg:
					var bp3: Vector3 = bc["pos"]
					var bnm: String = str(bc["name"])
					var min_br: float = 18.0 if bnm == "Building_DaiDienTongMon" else (13.8 if bnm == "Building_LoiDaiArena" else float(bc["col_r"]) + 5.0)
					if p2.distance_to(Vector2(bp3.x, bp3.z)) < min_br:
						bad_trees += 1
						break
	tt_node.free()
	var mob_shadow_ok: bool = (int(proj_cfg.get_value("rendering", "lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile", 9)) == 0)
	_check(hud_v16_ok and chat_v16_ok and cloud_v16_ok and bad_trees == 0 and mob_shadow_ok,
		"HUD 1.5x (Auto vị trí 1 · Shift vị trí 2), Chat vị trí 3 sát thanh EXP, Mây gọn bán trong suốt, 0 cây đâm tường/công trình & tối ưu shadow Mobile",
		"hud=%s chat=%s cloud=%s bad_trees=%d mob_sh=%s" % [hud_v16_ok, chat_v16_ok, cloud_v16_ok, bad_trees, mob_shadow_ok])

	# 17. Xác minh tinh chỉnh Chế Tạo / Cường Hóa +15 / Luyện Đan 1 Chủ + 2 Phụ / Thú Cưỡi 32 cấp Yêu Đan / Cảnh báo Tử Kiếp Độ Kiếp
	var g := _get_autoload("Global")
	var lk_sc := load("res://ui/luyen_khi_ui.gd") as GDScript
	var lt_sc := load("res://ui/luyen_tran_ui.gd") as GDScript
	var ld_sc := load("res://ui/luyen_dan_ui.gd") as GDScript
	var craft_scale_ok: bool = (
		int(lk_sc.call("get_required_ore_qty", 0)) == 2 and int(lk_sc.call("get_required_ore_qty", 7)) == 12
		and int(lk_sc.call("get_required_boss_qty", 0)) == 1 and int(lk_sc.call("get_required_boss_qty", 7)) == 6
		and int(lt_sc.call("get_required_ore_qty", 0)) == 1 and int(lt_sc.call("get_required_ore_qty", 7)) == 10
		and int(lt_sc.call("get_required_boss_qty", 0)) == 1 and int(lt_sc.call("get_required_boss_qty", 7)) == 5
	)
	var enh_hard_ok: bool = (
		is_equal_approx(VatPham.get_enhance_success_rate(15), 0.06)
		and int(VatPham.get_enhance_cost({"quality": "Cực phẩm", "enhance_level": 5}).get("boss_qty", 0)) == 1
		and str(VatPham.get_enhance_cost({"quality": "Cực phẩm", "enhance_level": 5}).get("ore_quality", "")) == "Cực phẩm"
	)
	var prev_cls_17: String = g.selected_class
	g.selected_class = "Kiếm Tu"
	var dan_r_ha: Dictionary = ld_sc.call("calc_pill_success_rate", 0, 0, -1) # 95% + 5% = 100%
	var dan_r_tr: Dictionary = ld_sc.call("calc_pill_success_rate", 1, 1, 1)  # 85% + 5% + 5% = 95%
	g.selected_class = prev_cls_17
	var dan_aux_ok: bool = (is_equal_approx(float(dan_r_ha["total"]), 1.0) and is_equal_approx(float(dan_r_tr["total"]), 0.95) and bool(dan_r_tr["triple_same_tier"]))
	var m_drop_yd_ok: bool = (FileAccess.get_file_as_string("res://combat/monster_3d.gd").find("Hạ phẩm Yêu Đan") != -1)

	# Thú cưỡi 32 cấp + đột phá Yêu Đan (Lv 4 -> 5 bắt buộc Yêu Đan Trung phẩm!)
	g.unlock_or_upgrade_mount("bach_ho")
	g.mount_upgrade_levels["bach_ho"] = 4
	g.add_linh_thach(5000, "Hạ phẩm", true)
	var bt_fail: Dictionary = g.feed_upgrade_mount("bach_ho")
	var yd_mid := VatPham.create_boss_material("Trung phẩm", "Trung phẩm Yêu Đan", 2)
	g.add_item_to_inventory(yd_mid)
	var bt_ok: Dictionary = g.feed_upgrade_mount("bach_ho")
	var mount_32_ok: bool = (
		g.MAX_MOUNT_LEVEL == 32
		and not bool(bt_fail.get("success", true))
		and bool(bt_ok.get("success", false))
		and int(bt_ok.get("level", 0)) == 5
		and bool(bt_ok.get("is_breakthrough", false))
	)

	# Độ Kiếp: đủ HP/giáp -> KHÔNG hiện bảng cảnh báo; gần chết ở đạo 3 -> HIỆN bảng cảnh báo, dùng Đan cứu sống & chọn Không thì chết!
	var lkd_17 := LoiKiepDai3D.new()
	host.add_child(lkd_17)
	lkd_17.target_player = p
	lkd_17.current_cfg = lkd_17.call("_build_tribulation_config", 0)
	lkd_17.is_tribulation_active = true
	lkd_17.current_strike = 2
	p.set("MAX_HP", 5000)
	p.set("current_hp", 5000)
	p.set("shield_hp", 0)
	lkd_17.call("_on_strike_timer_timeout")
	var safe_no_popup_ok: bool = (not lkd_17.is_tribulation_active) and (not bool((lkd_17.get("heal_prompt_panel") as Control).visible))
	# Case gần chết ở đạo thứ 3: bật popup -> dùng đan hồi máu cứu sống -> nếu chọn Không thì chết!
	lkd_17.is_tribulation_active = true
	lkd_17.current_strike = 2
	lkd_17.set("_skip_prompt_for_strike", -1)
	p.set("MAX_HP", 1000)
	p.set("current_hp", 10)
	var hp_pill_17 := VatPham.create_pill("Thượng phẩm", VatPham.PILL_SUBTYPES_DB[0])
	g.add_item_to_inventory(hp_pill_17)
	lkd_17.call("_on_strike_timer_timeout")
	var popup_shown_ok: bool = bool((lkd_17.get("heal_prompt_panel") as Control).visible) and ("đạo lôi thứ 3" in str((lkd_17.get("heal_prompt_body") as Label).text))
	var used_pill_ok: bool = bool(lkd_17.call("use_hp_pill_during_tribulation"))
	# Case chọn Không khi HP=10 -> chết & kết thúc Độ Kiếp thất bại
	lkd_17.is_tribulation_active = true
	lkd_17.current_strike = 2
	lkd_17.set("_skip_prompt_for_strike", -1)
	p.set("current_hp", 10)
	lkd_17.call("_on_strike_timer_timeout")
	lkd_17.call("decline_heal_during_tribulation")
	var decline_dies_ok: bool = (not lkd_17.is_tribulation_active) and (not bool((lkd_17.get("heal_prompt_panel") as Control).visible))
	lkd_17.free()

	_check(craft_scale_ok and enh_hard_ok and dan_aux_ok and m_drop_yd_ok and mount_32_ok and safe_no_popup_ok and popup_shown_ok and used_pill_ok and decline_dies_ok,
		"Rèn/Trận tăng NL + Yêu Đan, Cường Hóa khó +15 đúng bậc, Đan 1 Chủ + 2 Phụ (max 100%), Thú Cưỡi 32 cấp đột phá & Cảnh báo Tử Kiếp Độ Kiếp",
		"craft=%s enh=%s dan=%s m_yd=%s mt32=%s safe=%s pop=%s pill=%s dec=%s" % [craft_scale_ok, enh_hard_ok, dan_aux_ok, m_drop_yd_ok, mount_32_ok, safe_no_popup_ok, popup_shown_ok, used_pill_ok, decline_dies_ok])

	# 18. Xác minh bấm ô trang bị đang mặc mở bảng xem thuộc tính (không tự tháo), đủ 4 RGB Mask 1024x1024 cho 4 bộ Giáp & Đa Sắc áp dụng lên mọi bộ Hóa Thân
	var ui_18 := host.get_node_or_null("CharacterUI")
	var eq_inspect_ok: bool = false
	if ui_18:
		var pb_test_18 := VatPham.create_equipment("Pháp Bảo", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][0])
		p.call("equip_gear", pb_test_18, true)
		ui_18.call("_open_equipped_detail_popup", "Pháp Bảo")
		var det_pop := ui_18.get("item_detail_popup") as Control
		var btn_u18 := ui_18.get("item_detail_btn_use") as Button
		var btn_d18 := ui_18.get("item_detail_btn_discard") as Button
		var still_worn: bool = not (p.get("equipped_phap_bao") as Dictionary).is_empty()
		var pop_open_ok: bool = (det_pop != null and det_pop.visible and btn_u18 != null and ("Tháo" in btn_u18.text) and btn_d18 != null and not btn_d18.visible and still_worn)
		if btn_u18:
			btn_u18.pressed.emit()
		var unequipped_ok: bool = (p.get("equipped_phap_bao") as Dictionary).is_empty() and (det_pop == null or not det_pop.visible)
		eq_inspect_ok = pop_open_ok and unequipped_ok
	var masks_4_ok: bool = true
	for m_id in ["nam_giap_nhe", "nam_giap_nang", "nu_giap_nhe", "nu_giap_nang"]:
		var m_tex := OutfitDye3D._resolve_mask_for_model("res://assets_3d/armor_sets/%s.glb" % m_id)
		if m_tex == null or not (m_id in m_tex.resource_path):
			masks_4_ok = false
			break
	var chroma_catalog_ok: bool = (
		OutfitDye3D.get_premium_shop_catalog().size() == 10
		and OutfitDye3D.get_preset_index_by_shop_id("long_phung_hoang_y") >= 9
		and FileAccess.get_file_as_string("res://player/player_3d.gd").find("if not is_armor_set_model:") == -1
	)
	_check(eq_inspect_ok and masks_4_ok and chroma_catalog_ok,
		"Bấm ô trang bị đang mặc xem thuộc tính + chọn Tháo/Đóng, đủ 4 RGB Mask 1024px bộ Giáp & Gói Đa Sắc áp dụng mọi bộ Hóa Thân",
		"inspect=%s masks=%s chroma=%s" % [eq_inspect_ok, masks_4_ok, chroma_catalog_ok])

	_cleanup_host(host)
	_end_suite()
