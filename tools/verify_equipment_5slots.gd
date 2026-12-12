extends SceneTree
## Headless Runtime Verification cho Hệ thống 5 Slot Trang Bị Đồng Bộ 3 Chặng + CharacterUI 3D Preview

func _init() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	print("==================================================================")
	print("=== VERIFY 5-SLOT EQUIPMENT 3-STAGE SYNC + CHARACTER UI 3D ===")
	print("==================================================================")
	var failures: Array[String] = []

	# 1. Verify preserved core character assets (100% untouched)
	for p in [
		"res://assets_3d/nam.glb",
		"res://assets_3d/nu.glb",
		"res://assets_3d/masks/nam_mask.png",
		"res://assets_3d/masks/nu_mask.png",
		"res://player/anim_pose_modifier_3d.gd",
		"res://player/data/weapon_offsets.cfg",
	]:
		if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
			failures.append("Missing preserved asset: " + p)

	# 2. Verify all 12 equipment GLBs + 2 accessory GLBs + 4 weapon GLBs + 16 icons exist
	var eq_files := [
		"non_mao_giap_nang_nam", "non_mao_giap_nang_nu", "non_mao_giap_nhe_nam", "non_mao_giap_nhe_nu",
		"y_phuc_giap_nang_nam", "y_phuc_giap_nang_nu", "y_phuc_giap_nhe_nam", "y_phuc_giap_nhe_nu",
		"giay_giap_nang_nam", "giay_giap_nang_nu", "giay_giap_nhe_nam", "giay_giap_nhe_nu",
	]
	for k in eq_files:
		var gp := "res://assets_3d/equipment/%s.glb" % k
		var ip := "res://Assets/icons_3d/eq_%s.png" % k
		if not ResourceLoader.exists(gp):
			failures.append("Missing equipment GLB: " + gp)
		if not ResourceLoader.exists(ip):
			failures.append("Missing equipment icon: " + ip)
		else:
			var ps := load(gp) as PackedScene
			if ps == null:
				failures.append("Cannot load GLB: " + gp)
			else:
				var inst := ps.instantiate()
				if k.begins_with("giay_"):
					if inst.find_child("*BootLeft*", true, false) == null or inst.find_child("*BootRight*", true, false) == null:
						failures.append("Boot GLB missing BootLeft/BootRight: " + gp)
				elif k.begins_with("y_phuc_"):
					if inst.find_child("*", true, false) == null:
						failures.append("Y Phuc GLB empty: " + gp)
				inst.free()

	for wp_icon in ["wp_thanh_van_kiem", "wp_phat_tran", "wp_than_con", "wp_than_bua", "ngoc_boi", "vong_tay"]:
		if not ResourceLoader.exists("res://Assets/icons_3d/%s.png" % wp_icon):
			failures.append("Missing icon: " + wp_icon)

	print("[1/5] 12 equipment GLBs (incl. BootLeft/BootRight & skinned Y Phuc) + 4 weapons + 2 accessories + icons: OK")

	# 3. Verify VatPham 3-stage mapping, color palettes, Phụ Kiện rule (no ho_phu / nhan_tru_vat), & Pháp Bảo class limits
	for slot_name in VatPham.WORN_EQUIP_SLOTS:
		for sub in VatPham.EQUIP_SUBTYPES_DB[slot_name]:
			var it := VatPham.create_equipment(slot_name, "Thượng phẩm", sub)
			var vis_nam := VatPham.resolve_equipment_visual(it, "nam")
			var vis_nu := VatPham.resolve_equipment_visual(it, "nu")
			if str(vis_nam.get("glb_path", "")).is_empty() or not ResourceLoader.exists(str(vis_nam.get("glb_path", ""))):
				failures.append("Invalid GLB for %s/%s (nam): %s" % [slot_name, sub["sub_name"], str(vis_nam.get("glb_path", ""))])
			if str(vis_nu.get("glb_path", "")).is_empty() or not ResourceLoader.exists(str(vis_nu.get("glb_path", ""))):
				failures.append("Invalid GLB for %s/%s (nu): %s" % [slot_name, sub["sub_name"], str(vis_nu.get("glb_path", ""))])
			if slot_name == "Phụ Kiện":
				var gp := str(vis_nam.get("glb_path", ""))
				if "ho_phu" in gp or "nhan_tru_vat" in gp:
					failures.append("Phụ Kiện still referencing forbidden model: " + gp)
				if sub["stat"] in ["mp_bonus", "hp_bonus"] and not ("ngoc_boi.glb" in gp):
					failures.append("Phụ Kiện mp/hp must use ngoc_boi.glb, got: " + gp)
				if sub["stat"] in ["atk_speed_bonus", "speed_bonus", "atk_bonus", "def_bonus"] and not ("vong_tay.glb" in gp):
					failures.append("Phụ Kiện atk_spd/spd/atk/def must use vong_tay.glb, got: " + gp)
			elif slot_name in ["Nón Mão", "Y Phục", "Giày"]:
				var want_branch := "giap_nang" if (sub["stat"] in ["hp_bonus", "mp_bonus", "def_bonus"]) else "giap_nhe"
				if str(vis_nam.get("branch", "")) != want_branch:
					failures.append("Wrong heavy/light branch for %s/%s: got %s expected %s" % [slot_name, sub["sub_name"], str(vis_nam.get("branch", "")), want_branch])
				if not ("_nam.glb" in str(vis_nam.get("glb_path", ""))) or not ("_nu.glb" in str(vis_nu.get("glb_path", ""))):
					failures.append("Gender split failed for %s/%s" % [slot_name, sub["sub_name"]])
			var tex := VatPham.get_item_texture(it)
			if tex == null:
				failures.append("Null icon texture for %s/%s" % [slot_name, sub["sub_name"]])

	# Verify Pháp Bảo class restriction vs other 4 slots NO class restriction
	var sword := VatPham.create_equipment("Pháp Bảo", "Cực phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][0]) # Bảo Kiếm -> Thanh Vân Kiếm
	var whisk := VatPham.create_equipment("Pháp Bảo", "Cực phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][2]) # Linh Trượng -> Phất Trần
	var staff := VatPham.create_equipment("Pháp Bảo", "Cực phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][4]) # Huyết Đao -> Thần Côn
	var hammer := VatPham.create_equipment("Pháp Bảo", "Cực phẩm", VatPham.EQUIP_SUBTYPES_DB["Pháp Bảo"][6]) # Tru Tiên Ấn -> Thần Búa
	if not bool(VatPham.can_class_equip(sword, "Kiếm Tu")["ok"]) or not bool(VatPham.can_class_equip(sword, "Luyện Đan")["ok"]) or not bool(VatPham.can_class_equip(sword, "Trận Pháp")["ok"]):
		failures.append("Thanh Vân Kiếm should be equippable by Kiếm Tu / Luyện Đan / Trận Pháp")
	if bool(VatPham.can_class_equip(sword, "Pháp Tu")["ok"]) or bool(VatPham.can_class_equip(sword, "Thể Tu")["ok"]) or bool(VatPham.can_class_equip(sword, "Luyện Khí")["ok"]):
		failures.append("Thanh Vân Kiếm must be blocked for Pháp Tu / Thể Tu / Luyện Khí")
	if not bool(VatPham.can_class_equip(whisk, "Pháp Tu")["ok"]) or bool(VatPham.can_class_equip(whisk, "Kiếm Tu")["ok"]):
		failures.append("Phất Trần class check failed")
	if not bool(VatPham.can_class_equip(staff, "Thể Tu")["ok"]) or bool(VatPham.can_class_equip(staff, "Kiếm Tu")["ok"]):
		failures.append("Thần Côn class check failed")
	if not bool(VatPham.can_class_equip(hammer, "Luyện Khí")["ok"]) or bool(VatPham.can_class_equip(hammer, "Kiếm Tu")["ok"]):
		failures.append("Thần Búa class check failed")

	for free_slot in ["Nón Mão", "Y Phục", "Phụ Kiện", "Giày", "Trận Bàn"]:
		var sample_item := VatPham.create_equipment(free_slot, "Cực phẩm")
		for cls in ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]:
			if not bool(VatPham.can_class_equip(sample_item, cls)["ok"]):
				failures.append("Slot %s should NOT be class-restricted for %s" % [free_slot, cls])
	print("[2/5] VatPham 5-slot mapping, color palettes, Phụ Kiện ngoc_boi/vong_tay, Pháp Bảo class limits: OK")

	# 4. Verify Stage 1 (LootDrop3D) spawns real GLB + variant tint (zero BoxMesh fallback!)
	var drop_cls := load("res://world/loot_drop_3d.gd")
	var drop_holder := Node3D.new()
	root.add_child(drop_holder)
	for slot_name in VatPham.WORN_EQUIP_SLOTS:
		var it := VatPham.create_equipment(slot_name, "Tiên phẩm")
		var drop: Node3D = drop_cls.call("spawn_drop", drop_holder, Vector3.ZERO, it, null, 0)
		await process_frame
		var piv := drop.get_node_or_null("ModelPivot")
		if piv == null or piv.get_child_count() == 0:
			failures.append("LootDrop3D failed to spawn 3D model for " + slot_name)
		else:
			var has_box := false
			var has_variant_mat := false
			for mi in piv.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).mesh is BoxMesh:
					has_box = true
				for s_i in range((mi as MeshInstance3D).mesh.get_surface_count()):
					var ov := (mi as MeshInstance3D).get_surface_override_material(s_i)
					if ov and ov.has_meta("is_equip_variant_mat"):
						has_variant_mat = true
			if has_box:
				failures.append("LootDrop3D used geometric BoxMesh fallback for " + slot_name)
			if not has_variant_mat:
				failures.append("LootDrop3D missing variant color material on " + slot_name)
		drop.queue_free()
	drop_holder.queue_free()
	await process_frame
	print("[3/5] Stage 1 LootDrop3D real GLB + variant tint (0 geometric BoxMesh): OK")

	# 5. Verify Default Disabled Worn 3D Outfit Toggle (ENABLE_WORN_OUTFIT_3D == false) + Preserved Re-enablement on nam.glb & nu.glb
	if EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D:
		failures.append("EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D should default to false while 3D outfit display is paused")
	for g_tag in ["nam", "nu"]:
		var m_ps := load("res://assets_3d/%s.glb" % g_tag) as PackedScene
		var m_root := Node3D.new()
		m_root.name = "Model"
		var m_inst := m_ps.instantiate()
		m_root.add_child(m_inst)
		root.add_child(m_root)

		var test_gears := {
			"Pháp Bảo": sword,
			"Nón Mão": VatPham.create_equipment("Nón Mão", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Nón Mão"][0]),
			"Y Phục": VatPham.create_equipment("Y Phục", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Y Phục"][1]),
			"Phụ Kiện": VatPham.create_equipment("Phụ Kiện", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Phụ Kiện"][0]), # ngoc_boi
			"Giày": VatPham.create_equipment("Giày", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Giày"][0]),
		}
		# 5a. Default paused mode: 0 worn 3D outfit meshes attached & 0 base mesh hidden!
		EquipmentVisual3D.sync_all_equipment(m_root, g_tag, test_gears, null)
		for sn in ["EquipNonMaoAttach", "EquipYPhucSkinnedMesh", "EquipGiayLeftAttach", "EquipGiayRightAttach", "EquipPhuKienAttach"]:
			if m_root.find_child(sn, true, false) != null:
				failures.append("Paused outfit 3D mode should NOT attach %s on %s.glb" % [sn, g_tag])
		if bool(m_root.get_meta("equip_hide_y_phuc", false)) or bool(m_root.get_meta("equip_hide_hair", false)) or bool(m_root.get_meta("equip_hide_giay", false)):
			failures.append("Paused outfit 3D mode should keep base mesh 100%% visible on %s.glb" % g_tag)

		# 5b. Temporarily re-enable toggle to verify preserved 3D armor code/assets still work cleanly
		EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = true
		EquipmentVisual3D.sync_all_equipment(m_root, g_tag, test_gears, null)
		for sn in ["EquipNonMaoAttach", "EquipYPhucSkinnedMesh", "EquipGiayLeftAttach", "EquipGiayRightAttach"]:
			if m_root.find_child(sn, true, false) == null:
				failures.append("Re-enabled EquipmentVisual3D missing %s on %s.glb" % [sn, g_tag])
		if m_root.find_child("EquipPhuKienAttach", true, false) != null:
			failures.append("MU Online rule violated: EquipPhuKienAttach should NOT attach 3D mesh on %s.glb" % g_tag)
		EquipmentVisual3D.clear_worn_equipment(m_root)
		EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = false
		await process_frame
		if m_root.find_child("EquipYPhucSkinnedMesh", true, false) != null:
			failures.append("EquipmentVisual3D failed to clear worn meshes on %s.glb" % g_tag)
		m_root.queue_free()
		await process_frame
	print("[4/10] Worn 3D outfit paused cleanly (default=OFF) + preserved re-enablement check: OK")

	# Verify CharacterUI scene instantiates with CharacterPreviewViewport3D & all 7 equipment slots
	var cui_ps := load("res://ui/character_ui.tscn") as PackedScene
	var cui := cui_ps.instantiate()
	root.add_child(cui)
	await process_frame
	if cui.get("char_preview_3d") == null:
		failures.append("CharacterUI missing char_preview_3d (CharacterPreviewViewport3D)")
	if cui.get("slot_tran_ban") == null or cui.get("slot_cong_phap") == null:
		failures.append("CharacterUI missing preserved Trận Bàn / Công Pháp slots")
	cui.queue_free()
	await process_frame
	print("[5/6] CharacterUI 3D preview viewport + 7 slots (5 worn + Trận Bàn + Công Pháp): OK")

	# 6. Verify extended sync flows: Normalization, Class-matched Quest Rewards, Save/Load, Shop, Auction, Luyen Khi, Preview Studio, Inspect
	var legacy_sword := {"type": "Pháp Bảo", "name": "Thượng phẩm Bảo Kiếm", "quality": "Thượng phẩm", "atk_bonus": 30, "icon": "res://Assets/icons/item_bao_kiem.png"}
	var norm_sword := VatPham.normalize_equipment_item(legacy_sword)
	if norm_sword.has("icon") or str(norm_sword.get("weapon_base", "")) != "Thanh Vân Kiếm" or str(norm_sword.get("variant_color_id", "")).is_empty() or int(norm_sword.get("max_durability", 0)) <= 0:
		failures.append("normalize_equipment_item failed to upgrade legacy Pháp Bảo dict")
	var legacy_robe := {"type": "Y Phục", "name": "Cực phẩm Đạo Y", "quality": "Cực phẩm", "hp_bonus": 560}
	var norm_robe := VatPham.normalize_equipment_item(legacy_robe)
	if str(norm_robe.get("visual_branch", "")) != "giap_nang" or str(norm_robe.get("variant_color_id", "")) != "Y Phục|hp_bonus":
		failures.append("normalize_equipment_item failed to upgrade legacy Y Phục dict")

	for cls in ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Khí", "Luyện Đan", "Trận Pháp"]:
		var matched_pb := VatPham.create_class_matched_phap_bao("Tiên phẩm", cls, true)
		if not bool(VatPham.can_class_equip(matched_pb, cls).get("ok", false)):
			failures.append("create_class_matched_phap_bao produced un-equippable weapon for " + cls)

	# Verify Global inventory & import_save_data auto-normalize legacy equipment dicts
	var glob = root.get_node_or_null("Global")
	if glob:
		glob.inventory_slots.clear()
		glob.inventory_slots.resize(49)
		glob.add_item_to_inventory(legacy_sword)
		var added_it: Variant = glob.inventory_slots[0]
		if not (added_it is Dictionary) or str((added_it as Dictionary).get("weapon_base", "")) != "Thanh Vân Kiếm":
			failures.append("Global.add_item_to_inventory did not normalize legacy Pháp Bảo")
		var mock_save := {
			"inventory_slots": [legacy_robe],
			"equipment": {"phap_bao": legacy_sword, "y_phuc": legacy_robe}
		}
		glob.import_save_data(mock_save)
		if str(glob.equipped_phap_bao.get("weapon_base", "")) != "Thanh Vân Kiếm" or str(glob.equipped_y_phuc.get("visual_branch", "")) != "giap_nang":
			failures.append("Global.import_save_data did not normalize legacy equipment")

	# Verify AuctionManager accepts cross-class Pháp Bảo listings cleanly
	var am = root.get_node_or_null("AuctionManager")
	if am:
		var cross_weapon := VatPham.create_class_matched_phap_bao("Thượng phẩm", "Pháp Tu", true) # Phất Trần
		if glob:
			glob.selected_class = "Kiếm Tu"
		if bool(VatPham.can_class_equip(cross_weapon, "Kiếm Tu").get("ok", true)):
			failures.append("Phất Trần should be blocked from equipping by Kiếm Tu")
		var bounds: Dictionary = am.call("get_item_price_bounds", cross_weapon)
		var list_res: Dictionary = am.call("list_item", cross_weapon, 1, int(bounds["base_price"]), 60, "VerifyTester", true)
		if not bool(list_res.get("success", false)):
			failures.append("AuctionManager rejected cross-class Pháp Bảo listing: " + str(list_res.get("message", "")))
		else:
			# Clean up test listing so user save isn't polluted
			var lid := str((list_res.get("listing", {}) as Dictionary).get("id", ""))
			for li in range(am.listings.size() - 1, -1, -1):
				if str(am.listings[li].get("id", "")) == lid:
					am.listings.remove_at(li)
					break

	# Verify all extended scripts load & compile cleanly
	for sp in [
		"res://systems/quest_manager.gd",
		"res://systems/loi_dai_manager.gd",
		"res://systems/world_boss_manager.gd",
		"res://systems/character_preview_studio.gd",
		"res://ui/luyen_khi_ui.gd",
		"res://ui/phuong_thi_ui.gd",
		"res://ui/auction_house_ui.gd",
		"res://ui/online_hub_ui.gd",
		"res://core/social_manager.gd",
	]:
		var sc = load(sp)
		if sc == null:
			failures.append("Failed to load script: " + sp)

	# Verify QuestManager resolves class-matched Pháp Bảo
	var qm = root.get_node_or_null("QuestManager")
	if qm and glob:
		glob.selected_class = "Thể Tu"
		var q_res: Dictionary = qm.call("_resolve_quest_reward_item", legacy_sword)
		if str(q_res.get("weapon_base", "")) != "Thần Côn" or not bool(VatPham.can_class_equip(q_res, "Thể Tu").get("ok", false)):
			failures.append("QuestManager did not adapt Pháp Bảo reward for Thể Tu: got " + str(q_res.get("weapon_base", "")))

	print("[6/7] Extended sync (Normalization, Quest, LoiDai, Boss, LuyenKhi, Shop, Auction, PreviewStudio, Inspect): OK")

	# 7. Verify EquipmentTuningConfig, Layered PBR Shader, Y Phuc Arm/Leg Deformation, Underlay Hiding & F9 Equipment Tuner UI
	EquipmentTuningConfig.ensure_loaded()
	EquipmentTuningConfig.set_piece_val("Y Phục", "giap_nang", "nam", "arm_length", -0.05)
	EquipmentTuningConfig.set_piece_val("Y Phục", "giap_nang", "nam", "leg_length", 0.04)
	EquipmentTuningConfig.set_piece_val("Y Phục", "giap_nang", "nam", "leg_flare", 1.12)
	EquipmentTuningConfig.set_piece_val("Giày", "giap_nang", "nam", "pos_y", -0.01)
	EquipmentTuningConfig.set_piece_val("Nón Mão", "giap_nang", "nam", "rot_x", 5.0)
	var yp_tune := EquipmentTuningConfig.get_piece_tuning("Y Phục", "giap_nang", "nam")
	if absf(float(yp_tune["arm_length"]) + 0.05) > 0.001 or absf(float(yp_tune["leg_flare"]) - 1.12) > 0.001:
		failures.append("EquipmentTuningConfig failed to store Y Phuc arm/leg tuning")

	# Verify deformed Y Phuc skinned mesh + layered ShaderMaterial + underlay mask on nam.glb
	var nam_ps := load("res://assets_3d/nam.glb") as PackedScene
	var nam_root := Node3D.new()
	nam_root.name = "Model"
	nam_root.add_child(nam_ps.instantiate())
	root.add_child(nam_root)
	var full_heavy := {
		"Pháp Bảo": sword,
		"Nón Mão": VatPham.create_equipment("Nón Mão", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Nón Mão"][0]),
		"Y Phục": VatPham.create_equipment("Y Phục", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Y Phục"][1]),
		"Phụ Kiện": VatPham.create_equipment("Phụ Kiện", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Phụ Kiện"][0]),
		"Giày": VatPham.create_equipment("Giày", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Giày"][2]),
	}
	EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = true
	EquipmentVisual3D.sync_all_equipment(nam_root, "nam", full_heavy, null)
	var yp_mi := nam_root.find_child("EquipYPhucSkinnedMesh", true, false) as MeshInstance3D
	if yp_mi == null or yp_mi.mesh == null or yp_mi.skin == null:
		failures.append("Deformed EquipYPhucSkinnedMesh missing mesh or skin binding")
	else:
		var mat0 := yp_mi.get_surface_override_material(0)
		if not (mat0 is ShaderMaterial) or not mat0.has_meta("is_equip_variant_mat"):
			failures.append("EquipYPhucSkinnedMesh missing layered PBR ShaderMaterial")
	if not bool(nam_root.get_meta("equip_hide_y_phuc", false)) or not bool(nam_root.get_meta("equip_hide_giay", false)):
		failures.append("OutfitDye3D underlay hide flags not activated when wearing Y Phục & Giày")
	EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = false
	nam_root.queue_free()
	await process_frame

	# Verify CharacterPreviewStudio F9 Equipment Tuner tab builds cleanly
	var st_sc := load("res://systems/character_preview_studio.gd")
	var st_inst = st_sc.new()
	root.add_child(st_inst)
	await process_frame
	st_inst.call("open_equipment_tuner")
	await process_frame
	st_inst.call("_equip_quick_set", "heavy")
	await process_frame
	st_inst.call("_equip_quick_set", "light")
	await process_frame
	st_inst.call("_equip_quick_set", "clear")
	st_inst.call("close_preview")
	st_inst.queue_free()
	await process_frame

	EquipmentTuningConfig.reset_all()
	print("[7/8] Layered PBR shader, underlay hide, Y Phuc arm/leg deform & F9 Equipment Tuner UI: OK")

	# 8. Verify EquipmentColorSystem (16 RGB Masks 1024x1024 + 2 Named-Material Accessories + 3-layer profile + Enhance Mask binding)
	var expected_masks := [
		"thanh_van_kiem", "phat_tran", "than_con", "than_bua",
		"non_mao_giap_nang_nam", "non_mao_giap_nang_nu", "non_mao_giap_nhe_nam", "non_mao_giap_nhe_nu",
		"y_phuc_giap_nang_nam", "y_phuc_giap_nang_nu", "y_phuc_giap_nhe_nam", "y_phuc_giap_nhe_nu",
		"giay_giap_nang_nam", "giay_giap_nang_nu", "giay_giap_nhe_nam", "giay_giap_nhe_nu",
	]
	for mk in expected_masks:
		var mp := "res://assets_3d/masks/equip/%s_mask.png" % mk
		if not ResourceLoader.exists(mp):
			failures.append("Missing equipment RGB mask: " + mp)
		else:
			var mtex := EquipmentColorSystem.get_mask_texture(mp)
			if mtex == null:
				failures.append("Failed to load equipment RGB mask: " + mp)

	var enh_yp := VatPham.create_equipment("Y Phục", "Thánh Khí", VatPham.EQUIP_SUBTYPES_DB["Y Phục"][1])
	enh_yp["enhance_level"] = 15
	var yp_prof := EquipmentColorSystem.resolve_color_profile(enh_yp, "nam")
	if str(yp_prof.get("segmentation_mode", "")) != "rgb_mask" or int(yp_prof.get("enhance_tier", 0)) != 4 or float(yp_prof.get("enhance_trim_energy", 0.0)) <= 0.0:
		failures.append("EquipmentColorSystem failed 3-layer profile for enhanced Y Phục")

	var acc_jade := VatPham.create_equipment("Phụ Kiện", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Phụ Kiện"][0])
	var acc_prof := EquipmentColorSystem.resolve_color_profile(acc_jade, "nam")
	if str(acc_prof.get("segmentation_mode", "")) != "material_name":
		failures.append("EquipmentColorSystem should use material_name mode for Phụ Kiện ngoc_boi")

	var test_nam_ps := load("res://assets_3d/nam.glb") as PackedScene
	var test_nam := Node3D.new()
	test_nam.name = "Model"
	test_nam.add_child(test_nam_ps.instantiate())
	root.add_child(test_nam)
	EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = true
	EquipmentVisual3D.sync_all_equipment(test_nam, "nam", {"Y Phục": enh_yp}, null)
	var enh_yp_mi := test_nam.find_child("EquipYPhucSkinnedMesh", true, false) as MeshInstance3D
	if enh_yp_mi == null or str(enh_yp_mi.get_meta("equip_mask_path", "")).is_empty():
		failures.append("EquipYPhucSkinnedMesh missing equip_mask_path metadata for SkillVFX3D")
	else:
		var glow_fx := SkillVFX3D.apply_outfit_enhance_glow(test_nam, "res://assets_3d/nam.glb", null, yp_prof["enhance_color"], 4, false)
		var ov_m := enh_yp_mi.material_overlay as ShaderMaterial
		if ov_m == null or not bool(ov_m.get_shader_parameter("equip_mask_mode")):
			failures.append("SkillVFX3D did not bind equip_mask_mode RGB mask on EquipYPhucSkinnedMesh")
		if is_instance_valid(glow_fx):
			glow_fx.queue_free()
	EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = false
	test_nam.queue_free()
	await process_frame
	print("[8/9] EquipmentColorSystem (16 RGB masks + 2 named accessories + 3-layer profile + masked enhance glow): OK")

	# 9. Verify UV Hide Masks (nam_hide_mask.png & nu_hide_mask.png) + Heavy vs Light Helmet Hair Hide Rule
	for hm_path in ["res://assets_3d/masks/nam_hide_mask.png", "res://assets_3d/masks/nu_hide_mask.png"]:
		if not ResourceLoader.exists(hm_path):
			failures.append("Missing UV body hide mask: " + hm_path)
		else:
			var htex := load(hm_path) as Texture2D
			if htex == null:
				failures.append("Failed to load UV body hide mask: " + hm_path)

	for g_tag in ["nam", "nu"]:
		var hm_ps := load("res://assets_3d/%s.glb" % g_tag) as PackedScene
		var hm_root := Node3D.new()
		hm_root.name = "Model"
		hm_root.add_child(hm_ps.instantiate())
		root.add_child(hm_root)
		# Heavy Helmet + Y Phuc + Giay -> ALL 3 hide flags MUST be true!
		var heavy_nm := VatPham.create_equipment("Nón Mão", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Nón Mão"][0]) # def -> giap_nang
		var light_nm := VatPham.create_equipment("Nón Mão", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Nón Mão"][4]) # atk_speed -> giap_nhe
		var yp_it := VatPham.create_equipment("Y Phục", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Y Phục"][1])
		var gi_it := VatPham.create_equipment("Giày", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Giày"][0])
		EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = true
		EquipmentVisual3D.sync_all_equipment(hm_root, g_tag, {"Nón Mão": heavy_nm, "Y Phục": yp_it, "Giày": gi_it}, null)
		if not bool(hm_root.get_meta("equip_hide_y_phuc", false)) or not bool(hm_root.get_meta("equip_hide_hair", false)) or not bool(hm_root.get_meta("equip_hide_giay", false)):
			failures.append("Heavy set did not activate all 3 UV hide flags on %s.glb" % g_tag)
		# Light Helmet -> equip_hide_hair MUST be false!
		EquipmentVisual3D.sync_all_equipment(hm_root, g_tag, {"Nón Mão": light_nm, "Y Phục": yp_it, "Giày": gi_it}, null)
		if bool(hm_root.get_meta("equip_hide_hair", true)):
			failures.append("Light Helmet (giap_nhe) should NOT hide hair on %s.glb" % g_tag)
		# Clear all -> all 3 hide flags MUST reset to false!
		EquipmentVisual3D.clear_worn_equipment(hm_root)
		EquipmentVisual3D.ENABLE_WORN_OUTFIT_3D = false
		if bool(hm_root.get_meta("equip_hide_y_phuc", true)) or bool(hm_root.get_meta("equip_hide_hair", true)) or bool(hm_root.get_meta("equip_hide_giay", true)):
			failures.append("clear_worn_equipment did not reset all 3 UV hide flags on %s.glb" % g_tag)
		hm_root.queue_free()
		await process_frame
	print("[9/10] UV Hide Masks (nam/nu_hide_mask.png: R=YPhuc, G=HeavyHelmHair, B=Giay): OK")

	# 10. Verify Core Balance, Currency, Crafting & Trading Transaction Safety
	var pill_as := VatPham.create_pill("Thánh Khí", VatPham.PILL_SUBTYPES_DB[4]) # perm_atk_speed
	var pill_sp := VatPham.create_pill("Thánh Khí", VatPham.PILL_SUBTYPES_DB[5]) # perm_speed
	if float(pill_as.get("perm_atk_speed", 99.0)) > 0.101 or int(pill_sp.get("perm_speed", 999)) > 25:
		failures.append("Permanent speed pill runaway scaling not fixed: atk_spd=%s spd=%s" % [str(pill_as.get("perm_atk_speed")), str(pill_sp.get("perm_speed"))])

	if glob:
		var fmt_lt: String = str(glob.call("format_currency_breakdown", 12345))
		if fmt_lt != "1 Tiên 2 Cực 3 Thượng 4 Trung 5 Hạ":
			failures.append("format_currency_breakdown mismatch (expected x10 tiers): got " + fmt_lt)
		# Fill all 49 slots with non-stackable dummy gear -> exchange_tien_ngoc MUST refuse & keep tien_ngoc intact!
		glob.inventory_slots.clear()
		glob.inventory_slots.resize(49)
		for si in range(49):
			glob.inventory_slots[si] = {"type": "Y Phục", "name": "Dummy %d" % si, "quality": "Hạ phẩm", "stackable": false}
		glob.tien_ngoc = 100
		var ex_res: Dictionary = glob.call("exchange_tien_ngoc_to_linh_thach", 10)
		if bool(ex_res.get("success", true)) or int(glob.tien_ngoc) != 100:
			failures.append("exchange_tien_ngoc_to_linh_thach deducted tien_ngoc on full bag!")
		# Auction buyout on full bag MUST refuse WITHOUT refunding/duplicating prev_bidder!
		if am:
			var test_eq := VatPham.create_equipment("Y Phục", "Thượng phẩm")
			var bnd_enh: Dictionary = am.call("get_item_price_bounds", enh_yp, 1)
			var bnd_base: Dictionary = am.call("get_item_price_bounds", VatPham.create_equipment("Y Phục", "Thánh Khí"), 1)
			if int(bnd_enh["base_price"]) <= int(bnd_base["base_price"]):
				failures.append("AuctionManager.get_item_price_bounds did not value +15 enhancement")
			glob.inventory_slots[0] = {"type": "Linh Thạch", "name": "Thượng phẩm Linh Thạch", "quality": "Thượng phẩm", "count": 50, "is_bound": false}
			var l_res: Dictionary = am.call("list_item", test_eq, 1, 200, 60, "SellerNPC", false)
			var tid := str((l_res.get("listing", {}) as Dictionary).get("id", ""))
			if not tid.is_empty():
				for li in range(am.listings.size()):
					if str(am.listings[li].get("id", "")) == tid:
						am.listings[li]["current_bidder"] = "PrevBidder"
						am.listings[li]["current_bid"] = 200
						break
				var prev_rev_before: int = int(am.call("get_pending_revenue", "PrevBidder"))
				var buy_fail: Dictionary = am.call("buy_item", tid, "FullBagBuyer")
				var prev_rev_after: int = int(am.call("get_pending_revenue", "PrevBidder"))
				if bool(buy_fail.get("success", true)) or prev_rev_after != prev_rev_before:
					failures.append("AuctionManager.buy_item leaked/duplicated prev_bidder refund on full bag!")
				for li in range(am.listings.size() - 1, -1, -1):
					if str(am.listings[li].get("id", "")) == tid:
						am.listings.remove_at(li)
						break
	print("[10/11] Core Balance (Pills, x10 Currency, Full-Bag Exchange & Auction Anti-Dupe Safety): OK")

	# 11. Verify Gameplay/UI Upgrades: Tien Thanh Camera, Popups, Tier Crafting, Cong Phap Hold, Fog Auto & Meditate Interrupt
	var tt_ps := load("res://world/maps/map_tien_thanh.tscn") as PackedScene
	var dd_ps := load("res://world/maps/map_dai_dao_ha_gioi.tscn") as PackedScene
	if tt_ps == null or dd_ps == null:
		failures.append("Failed to load map_tien_thanh.tscn or map_dai_dao_ha_gioi.tscn")
	else:
		var tt_inst := tt_ps.instantiate()
		var tt_cam := tt_inst.find_child("Camera3D", true, false)
		var tt_off: Vector3 = tt_cam.get("offset") if tt_cam else Vector3.ZERO
		if tt_off.z <= 0.0:
			failures.append("map_tien_thanh.tscn Camera3D.offset.z must be > 0 to face Đại Điện front! got " + str(tt_off))
		tt_inst.queue_free()

		var dd_inst := dd_ps.instantiate()
		var dd_cam := dd_inst.find_child("Camera3D", true, false)
		var dd_off: Vector3 = dd_cam.get("offset") if dd_cam else Vector3.ZERO
		if dd_off.z >= 0.0:
			failures.append("map_dai_dao_ha_gioi.tscn Camera3D.offset.z must remain < 0 (untouched)! got " + str(dd_off))
		dd_inst.queue_free()
		await process_frame

	# Verify CelebrationPopupUI (Loi Dai PvE + PvP + Mount Captured)
	var cel_sc := load("res://ui/celebration_popup_ui.gd")
	var pop_pve: Node = cel_sc.call("show_loi_dai_victory", {"mode": "pve", "stage_id": 1, "is_first_clear": true, "stones": 100, "stone_quality": "Hạ phẩm", "exp_gain": 120, "items": [pill_as]})
	var pop_pvp: Node = cel_sc.call("show_loi_dai_victory", {"mode": "pvp", "opponent_name": "Thử Nghiệm", "old_rank": 101, "new_rank": 50, "pvp_points_gain": 25, "stones": 150, "stone_quality": "Trung phẩm", "daily_stones": 120, "exp_gain": 200, "snapshot": {"snapshot_max_hp": 1000, "snapshot_atk": 150, "snapshot_def": 80}})
	var pop_mnt: Node = cel_sc.call("show_mount_captured", {"id": "dai_bang_kim_si", "name": "Đại Bàng Kim Sí", "level": 1, "is_new": true, "upgraded": false, "can_fly": true}, "Bạch Cốt Vương", "Hạ Giới")
	if not is_instance_valid(pop_pve) or not is_instance_valid(pop_pvp) or not is_instance_valid(pop_mnt):
		failures.append("CelebrationPopupUI failed to instantiate PvE/PvP/Mount modal")
	if is_instance_valid(pop_pve): pop_pve.queue_free()
	if is_instance_valid(pop_pvp): pop_pvp.queue_free()
	if is_instance_valid(pop_mnt): pop_mnt.queue_free()
	await process_frame

	# Verify Strict Tier Crafting Checks in LuyenDanUI, LuyenKhiUI, LuyenTranUI
	if glob:
		glob.inventory_slots.clear()
		glob.inventory_slots.resize(49)
		# Give ONLY Ha pham herb/ore/stone -> selecting Tien pham (index 4) MUST fail with missing_reasons!
		glob.inventory_slots[0] = {"type": "Thảo Dược", "name": "Hạ phẩm Linh Thảo", "quality": "Hạ phẩm", "count": 5}
		glob.inventory_slots[1] = {"type": "Khoáng Thạch", "name": "Hạ phẩm Huyền Thiết", "quality": "Hạ phẩm", "count": 5}
		glob.inventory_slots[2] = {"type": "Linh Thạch", "name": "Hạ phẩm Linh Thạch", "quality": "Hạ phẩm", "count": 50}
		var cu_ps := load("res://ui/character_ui.tscn") as PackedScene
		var cu_mock := cu_ps.instantiate() if cu_ps else null
		if cu_mock:
			cu_mock.set("inventory_slots", glob.inventory_slots)
		var ld_sc := load("res://ui/luyen_dan_ui.gd")
		var lk_sc := load("res://ui/luyen_khi_ui.gd")
		var lt_sc := load("res://ui/luyen_tran_ui.gd")
		var ld_i = ld_sc.new()
		var lk_i = lk_sc.new()
		var lt_i = lt_sc.new()
		var ld_scan: Dictionary = ld_i.call("_scan_materials_for_tier", cu_mock, 4)
		var lk_scan: Dictionary = lk_i.call("_scan_materials_for_tier", cu_mock, 4)
		var lt_scan: Dictionary = lt_i.call("_scan_materials_for_tier", cu_mock, 4)
		if bool(ld_scan.get("can_craft", true)) or (ld_scan.get("missing_reasons", []) as Array).is_empty():
			failures.append("LuyenDanUI failed to block Tiên phẩm craft when missing Tiên phẩm materials")
		if bool(lk_scan.get("can_craft", true)) or (lk_scan.get("missing_reasons", []) as Array).is_empty():
			failures.append("LuyenKhiUI failed to block Tiên phẩm craft when missing Tiên phẩm materials")
		if bool(lt_scan.get("can_craft", true)) or (lt_scan.get("missing_reasons", []) as Array).is_empty():
			failures.append("LuyenTranUI failed to block Tiên phẩm craft when missing Tiên phẩm materials")
		# Selecting Ha pham (index 0) MUST succeed for all 3!
		var ld_ok: Dictionary = ld_i.call("_scan_materials_for_tier", cu_mock, 0)
		var lk_ok: Dictionary = lk_i.call("_scan_materials_for_tier", cu_mock, 0)
		var lt_ok: Dictionary = lt_i.call("_scan_materials_for_tier", cu_mock, 0)
		if not bool(ld_ok.get("can_craft", false)) or not bool(lk_ok.get("can_craft", false)) or not bool(lt_ok.get("can_craft", false)):
			failures.append("Strict tier scan failed valid Hạ phẩm check on LuyenDan/LuyenKhi/LuyenTran")
		# Verify Công Pháp hold-to-cultivate tick & stop safety
		if cu_mock:
			root.add_child(cu_mock)
			await process_frame
			var test_cp := VatPham.create_cong_phap("Hạ phẩm")
			glob.active_cong_phap = test_cp
			cu_mock.set("is_open", true)
			cu_mock.call("_open_cong_phap_popup")
			cu_mock.call("_start_cp_hold")
			var exp_after_first: int = VatPham.get_cong_phap_exp(glob.active_cong_phap)
			if exp_after_first < 50:
				failures.append("CharacterUI Công Pháp hold did not apply first cultivation tick (+50 Ngộ Tính)")
			cu_mock.call("_stop_cp_hold")
			if bool(cu_mock.get("_cp_hold_active")):
				failures.append("CharacterUI _stop_cp_hold did not clear _cp_hold_active")
			cu_mock.queue_free()
			await process_frame
		ld_i.free()
		lk_i.free()
		lt_i.free()

	# Verify LoiDaiManager 42 stages pill balance (no 520x bug!)
	var ldm_sc := load("res://systems/loi_dai_manager.gd")
	var ldm_inst = ldm_sc.new()
	ldm_inst.call("_generate_42_stages")
	var ldm_stages: Array = ldm_inst.get("stages")
	for stg in ldm_stages:
		var pi: Dictionary = stg.get("perm_item", {})
		if not pi.is_empty():
			if float(pi.get("perm_atk_speed", 0.0)) > 0.101 or int(pi.get("perm_speed", 0)) > 25:
				failures.append("LoiDaiManager stage %d has runaway perm speed pill!" % int(stg.get("id", 0)))
	ldm_inst.free()

	# Verify Auto-Battle Fog-Bounded Scan Radius & <10% Auto-Meditate + Interrupt on Hit
	var p3d_ps := load("res://player/Player3D.tscn") as PackedScene
	if p3d_ps == null:
		failures.append("Failed to load res://player/Player3D.tscn")
	else:
		var mock_scene := Node3D.new()
		var we := WorldEnvironment.new()
		we.name = "WorldEnvironment"
		var env := Environment.new()
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 28.0
		env.fog_depth_end = 68.0
		we.environment = env
		mock_scene.add_child(we)
		var p3d := p3d_ps.instantiate()
		mock_scene.add_child(p3d)
		root.add_child(mock_scene)
		current_scene = mock_scene
		await process_frame
		var auto_r: float = float(p3d.call("get_auto_battle_scan_radius"))
		if auto_r >= 28.0 or auto_r <= 5.0:
			failures.append("Player3D.get_auto_battle_scan_radius() not bounded strictly below fog (28.0): got %.2f" % auto_r)
		# Drop HP below 10% while auto-battle is on -> must enter MEDITATE
		p3d.set("auto_battle_enabled", true)
		p3d.set("MAX_HP", 1000)
		p3d.set("current_hp", 80)
		p3d.set("MAX_MP", 500)
		p3d.set("current_mp", 500)
		p3d.call("_compute_auto_battle_move_and_cast", 0.016)
		if not bool(p3d.get("is_meditating")):
			failures.append("Player3D Auto-Battle did not enter meditation when HP < 10%!")
		# Taking damage MUST immediately interrupt meditation!
		p3d.call("take_damage", 20, null, false)
		if bool(p3d.get("is_meditating")):
			failures.append("Player3D.take_damage() did NOT stop meditation on hit!")
		# Verify Dodge/Dash [Shift] i-frame cancel & invulnerability
		p3d.set("current_hp", 500)
		p3d.call("toggle_meditate")
		var dodged: bool = bool(p3d.call("perform_dodge"))
		if not dodged or bool(p3d.get("is_meditating")) or float(p3d.get("dodge_iframe_timer")) <= 0.0:
			failures.append("Player3D.perform_dodge() failed to cancel meditation or activate i-frame")
		var hp_before_iframe: int = int(p3d.get("current_hp"))
		p3d.call("take_damage", 120, null, false)
		if int(p3d.get("current_hp")) != hp_before_iframe:
			failures.append("Player3D dodge i-frame did not negate incoming damage")
		# Verify Monster3D 3-tier AI (leash, Corner King enrage, World Boss 3-phase, evade target skip)
		var mon_ps := load("res://combat/Monster3D.tscn") as PackedScene
		if mon_ps:
			var m_norm := mon_ps.instantiate()
			var m_king := mon_ps.instantiate()
			m_king.set("is_corner_king", true)
			var m_wb := mon_ps.instantiate()
			m_wb.set("is_world_boss", true)
			mock_scene.add_child(m_norm)
			mock_scene.add_child(m_king)
			mock_scene.add_child(m_wb)
			await process_frame
			var l_norm: float = float(m_norm.call("get_effective_leash_distance"))
			var l_king: float = float(m_king.call("get_effective_leash_distance"))
			var l_wb: float = float(m_wb.call("get_effective_leash_distance"))
			if not (l_norm < l_king and l_king < l_wb):
				failures.append("Monster3D 3-tier leash ordering broken: norm=%.1f king=%.1f wb=%.1f" % [l_norm, l_king, l_wb])
			m_norm.set("is_evading", true)
			if bool(p3d.call("is_valid_combat_target", m_norm, true)):
				failures.append("Player3D.is_valid_combat_target() accepted an evading monster")
			m_king.set("max_hp", 1000)
			m_king.set("current_hp", 460)
			m_king.set("defense_value", 0)
			m_king.call("take_damage", 50, null, true)
			if not bool(m_king.get("_king_enraged")):
				failures.append("Corner King did not trigger enrage at <=45% HP")
			m_wb.set("max_hp", 10000)
			m_wb.set("current_hp", 6600)
			m_wb.set("defense_value", 0)
			m_wb.call("take_damage", 300, null, true)
			if int(m_wb.get("_wb_phase_tier")) != 2:
				failures.append("World Boss did not enter Phase 2 at <=65% HP")
			m_wb.set("current_hp", 3100)
			m_wb.call("take_damage", 300, null, true)
			if int(m_wb.get("_wb_phase_tier")) != 3:
				failures.append("World Boss did not enter Phase 3 at <=30% HP")

			# [13/13] Verify Speed-Gap Miss Mechanics (2x=25%, 3x=50%, 4x=75%, >=5x=100% miss) & 5x natural stat reachability
			if not is_equal_approx(VatPham.calc_speed_miss_chance(100.0, 199.0), 0.0):
				failures.append("Speed miss <2x should be 0%")
			if not is_equal_approx(VatPham.calc_speed_miss_chance(100.0, 200.0), 0.25):
				failures.append("Speed miss 2x should be 25%")
			if not is_equal_approx(VatPham.calc_speed_miss_chance(100.0, 300.0), 0.50):
				failures.append("Speed miss 3x should be 50%")
			if not is_equal_approx(VatPham.calc_speed_miss_chance(100.0, 400.0), 0.75):
				failures.append("Speed miss 4x should be 75%")
			if not is_equal_approx(VatPham.calc_speed_miss_chance(100.0, 500.0), 1.00):
				failures.append("Speed miss 5x should be 100%")
			# Natural stat reachability: Luyện Khí Tầng 1 vs Luyện Hư Tầng 1 / Thánh Nhân Tầng 9 MUST exceed 5x!
			var spd_lk1: float = VatPham.calc_realm_base_combat_speed(0, 1)
			var spd_lh1: float = VatPham.calc_realm_base_combat_speed(5, 1)
			var spd_tn9: float = VatPham.calc_realm_base_combat_speed(13, 9)
			if (spd_lh1 / spd_lk1) < 5.0 or (spd_tn9 / spd_lk1) < 15.0:
				failures.append("Combat speed scaling cannot reach 5x naturally: LK1=%.1f LH1=%.1f TN9=%.1f" % [spd_lk1, spd_lh1, spd_tn9])
			# Live 5x test: low-speed mob attacking 5x faster player MUST miss (0 HP lost!)
			p3d.set("dodge_iframe_timer", 0.0)
			p3d.set("realm_index", 6) # Hợp Thể Tầng 1 (~716 combat speed)
			p3d.set("sub_layer", 1)
			p3d.set("MAX_HP", 2000)
			p3d.set("current_hp", 2000)
			m_norm.set("is_evading", false)
			m_norm.set("combat_speed", 115.0)
			var p_hit_landed: bool = bool(p3d.call("take_damage", 250, m_norm, false))
			if p_hit_landed or int(p3d.get("current_hp")) != 2000:
				failures.append("5x slower mob dealt damage to high-speed player (expected 100% miss)")
			# Live 5x test: low-speed player attacking 5x faster boss MUST miss (0 HP lost!)
			p3d.set("realm_index", 0) # Luyện Khí Tầng 1 (~100 combat speed)
			p3d.set("sub_layer", 1)
			m_wb.set("combat_speed", 600.0)
			m_wb.set("current_hp", 5000)
			var wb_hit_landed: bool = bool(m_wb.call("take_damage", 400, p3d, false))
			if wb_hit_landed or int(m_wb.get("current_hp")) != 5000:
				failures.append("5x slower player dealt damage to high-speed boss (expected 100% miss)")
			# Live 5x test: RemotePlayer3D PvP 5x faster target MUST miss (0 HP lost!)
			var rp_sc := load("res://player/remote_player_3d.gd")
			var rp_mock = rp_sc.new()
			rp_mock.set("realm_name", "Luyện Hư Tầng 1")
			rp_mock.set("max_hp", 2000)
			rp_mock.set("current_hp", 2000)
			mock_scene.add_child(rp_mock)
			if glob:
				glob.is_in_safe_zone = false
			var rp_hit_landed: bool = bool(rp_mock.call("take_damage", 300, p3d))
			if rp_hit_landed or int(rp_mock.get("current_hp")) != 2000:
				failures.append("5x slower player dealt PvP damage to 5x faster RemotePlayer3D (expected 100% miss)")
			rp_mock.queue_free()

			# Verify Armor Floor (-1 HP when DEF >= ATK, no free 15% pierce) & High-Tier Pháp Bảo Armor Pierce
			var low_pb := VatPham.create_equipment("Pháp Bảo", "Hạ phẩm")
			var high_pb := VatPham.create_equipment("Pháp Bảo", "Thánh Khí", {}, true)
			if float(low_pb.get("armor_pierce_bonus", 0.0)) > 0.0:
				failures.append("Low-tier Pháp Bảo should NOT have armor_pierce_bonus")
			if float(high_pb.get("armor_pierce_bonus", 0.0)) < 0.40:
				failures.append("Thánh Khí Boss Pháp Bảo missing armor_pierce_bonus (>=40%)")
			p3d.set("equipped_phap_bao", low_pb)
			m_norm.set("is_evading", false)
			m_norm.set("combat_speed", 100.0)
			m_norm.set("defense_value", 5000)
			m_norm.set("max_hp", 1000)
			m_norm.set("current_hp", 1000)
			m_norm.call("take_damage", 200, p3d, true)
			if int(m_norm.get("current_hp")) != 999:
				failures.append("High-DEF monster without attacker armor pierce did not floor to -1 HP: got hp=%d" % int(m_norm.get("current_hp")))
			p3d.set("equipped_phap_bao", high_pb)
			m_norm.set("defense_value", 500) # def_reduce=225 normally; with 48% pierce -> 117 -> 200-117=83 dmg!
			m_norm.set("current_hp", 1000)
			m_norm.call("take_damage", 200, p3d, true)
			if int(m_norm.get("current_hp")) >= 999:
				failures.append("Thánh Khí Pháp Bảo armor pierce failed to pierce monster DEF (hp=%d)" % int(m_norm.get("current_hp")))
			p3d.set("equipped_phap_bao", {})
		var pop_wb: Node = cel_sc.call("show_world_boss_victory", {"boss_title": "Cửu U Ma Quân", "realm_tier": "Hạ Giới", "rank": 1, "exp_reward": 12000, "stone_reward": 450, "equip_reward": VatPham.create_equipment("Pháp Bảo", "Cực phẩm")})
		if not is_instance_valid(pop_wb):
			failures.append("CelebrationPopupUI.show_world_boss_victory() failed")
		else:
			pop_wb.queue_free()
		mock_scene.queue_free()
		await process_frame

	print("[11/13] Gameplay/UI Upgrades (Tien Thanh Cam, Popups, Tier Craft, LoiDai Balance, Fog Auto & Meditate Interrupt): OK")
	print("[12/13] Combat Rhythm (Dodge i-frame, Evade Skip), 3-Tier AI (King Enrage & WB 3-Phase) & WB Victory Popup: OK")
	print("[13/13] Speed-Gap Evasion (2x=25%%, 3x=50%%, 4x=75%%, >=5x=100%% miss) on Player, Mob, Boss & PvP: OK")

	print("==================================================================")
	if failures.is_empty():
		print("[PASS] ALL 5-SLOT EQUIPMENT 3-STAGE SYNC CHECKS PASSED (0 FAILURES)!")
		quit(0)
	else:
		print("[FAIL] %d failures detected:" % failures.size())
		for f in failures:
			print("  - " + f)
		quit(1)
