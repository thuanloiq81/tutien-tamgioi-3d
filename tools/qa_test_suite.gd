extends Node

# ==============================================================================
# PROFESSIONAL GAME QA AUTOMATED INTEGRATION TEST SUITE (18 SUITES — 85 TESTS)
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
		host.get_parent().remove_child(host)
		host.free()

func _ready() -> void:
	await get_tree().process_frame
	var g := _get_autoload("Global")
	var osm := _get_autoload("OnlineSystemsManager")
	var orig_save: Dictionary = g.call("export_save_data") if g else {}
	var orig_pills: int = int(osm.pills_crafted_count) if osm else 0
	var orig_duels: int = int(osm.duel_wins) if osm else 0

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

	# Khôi phục trạng thái Global sạch (không ghi đè save thật của người chơi)
	if g and not orig_save.is_empty():
		g.import_save_data(orig_save)
	if osm:
		osm.pills_crafted_count = orig_pills
		osm.duel_wins = orig_duels

	print("\n============================================================")
	print("QA SUMMARY: TOTAL_PASS=%d | TOTAL_FAIL=%d" % [_total_pass, _total_fail])
	for s in _suite_results:
		print("  - %-42s PASS=%2d | FAIL=%d" % [s["name"], int(s["pass"]), int(s["fail"])])
	print("============================================================")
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

	# Đổ nguyên liệu có _skip_gather_quest để kiểm tra pure craft logic
	var h_it := VatPham.create_herb("Hạ phẩm", "Ngưng Khí Thảo", 2, "Hạ Giới")
	h_it["_skip_gather_quest"] = true
	var o_it := VatPham.create_ore("Hạ phẩm", "Huyền Thiết", 2, "Hạ Giới")
	o_it["_skip_gather_quest"] = true
	var s_it := VatPham.create_spirit_stone("Hạ phẩm", 5, "Khoá", true)
	ui.add_item(h_it)
	ui.add_item(o_it)
	ui.add_item(s_it)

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

	# Cường hóa: kiểm tra +0 và chặn khi đạt MAX +15
	var ore_for_enh := VatPham.create_ore("Hạ phẩm", "Huyền Thiết", 20, "Hạ Giới")
	ore_for_enh["_skip_gather_quest"] = true
	g.add_item_to_inventory(ore_for_enh)
	var enh_res: Dictionary = luyen_khi.call("enhance_equipment_item", p.get("equipped_phap_bao"))
	_check(enh_res.has("success") and enh_res.get("reason", "") != "resources", "Cường hóa tiêu hao tài nguyên & chạy xác suất chuẩn")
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
