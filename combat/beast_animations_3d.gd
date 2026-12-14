class_name BeastAnimations3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG TẠO HOẠT ẢNH TỰ ĐỘNG CHUẨN SINH HỌC CHO 12+ LOÀI QUÁI THÚ 3D
# - Tự phân loại chính xác từng khớp giải phẫu (Scapula/Shoulder/Elbow/Wrist/Paw
#   và Hip/Knee/Hock/Paw, Spine, Neck/Head, Jaw/Beak, Tail, Wing L/R) từ tọa độ Rest 3D.
# - Động học chân chuẩn thực tế:
#     * Chân trước: Khuỷu (Elbow) gập về TRƯỚC (-X), Cổ chân (Wrist) thu về SAU (+X)
#     * Chân sau & Chân chim: Gối (Knee) gập về SAU (+X), Cổ chân (Hock) gập về TRƯỚC (-X)
#     * Pha chống đất (Stance): bàn chân ở thấp đẩy từ +Z -> -Z (đẩy thân tiến về +Z)
#     * Pha bước tới (Swing): bàn chân nhấc cao di chuyển từ -Z -> +Z
# - Hỗ trợ bay (animation "fly") cho 4 Thần Thú Ngự Không:
#     * Ứng Long, Chu Tước, Cùng Kỳ (vỗ cánh bay trên không)
#     * Kỳ Lân (đạp vân bay trên không + tự gắn 4 đám mây nhỏ ở 4 chân!)
# ==============================================================================

static func install_quadruped_animations(
	anim_player: AnimationPlayer,
	skel: Skeleton3D,
	model_hint: String = ""
) -> Dictionary:
	return install_beast_animations(anim_player, skel, model_hint)

static func install_beast_animations(
	anim_player: AnimationPlayer,
	skel: Skeleton3D,
	model_hint: String = ""
) -> Dictionary:
	if not is_instance_valid(anim_player) or not is_instance_valid(skel):
		return {}
	var root_node := anim_player.get_node_or_null(anim_player.root_node)
	if not root_node:
		return {}
	var skel_path := String(root_node.get_path_to(skel))

	var rig := _analyze_beast_rig(skel)
	if rig.is_empty():
		push_warning("BeastAnimations3D: Không thể phân loại khung xương!")
		return {}

	var style := _resolve_style(rig, model_hint)
	rig["style"] = style
	var can_fly := _can_beast_fly(rig, style, model_hint)
	rig["can_fly"] = can_fly
	rig["hoof_clouds"] = (style == "regal" and ("ky_lan" in model_hint.to_lower() or "kylan" in model_hint.to_lower()))

	# Tiền tính rest rotation, rest pos và global parent rest quaternion
	var rest_q: Dictionary = {}
	var parent_rest_q: Dictionary = {}
	var rest_pos: Dictionary = {}
	for i in range(skel.get_bone_count()):
		var bn := skel.get_bone_name(i)
		var r := skel.get_bone_rest(i)
		rest_q[bn] = r.basis.orthonormalized().get_rotation_quaternion().normalized()
		rest_pos[bn] = r.origin
		var par := skel.get_bone_parent(i)
		if par >= 0:
			parent_rest_q[bn] = skel.get_bone_global_rest(par).basis.orthonormalized().get_rotation_quaternion().normalized()
		else:
			parent_rest_q[bn] = Quaternion.IDENTITY

	# Tự động nắn thẳng cổ/đầu theo trục +Z nếu model gốc bị điêu khắc ngoái đầu
	_straighten_neck_head_neutral(skel, rig, rest_q, parent_rest_q)

	var lib := AnimationLibrary.new()
	if rig.get("body_type", "quadruped") == "bird":
		lib.add_animation("idle", _build_bird_idle(skel_path, rig, rest_q, parent_rest_q, rest_pos))
		lib.add_animation("walk", _build_bird_walk(skel_path, rig, rest_q, parent_rest_q, rest_pos))
		lib.add_animation("run", _build_bird_fly(skel_path, rig, rest_q, parent_rest_q, rest_pos, 0.42))
		lib.add_animation("fly", _build_bird_fly(skel_path, rig, rest_q, parent_rest_q, rest_pos, 0.72))
		lib.add_animation("jump", _build_bird_jump(skel_path, rig, rest_q, parent_rest_q, rest_pos))
		lib.add_animation("attack", _build_bird_attack(skel_path, rig, rest_q, parent_rest_q, rest_pos))
		lib.add_animation("skill", _build_bird_skill(skel_path, rig, rest_q, parent_rest_q, rest_pos))
		lib.add_animation("hit", _build_bird_hit(skel_path, rig, rest_q, parent_rest_q, rest_pos))
		lib.add_animation("dead", _build_bird_dead(skel_path, rig, rest_q, parent_rest_q, rest_pos))
	else:
		lib.add_animation("idle", _build_quad_idle(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("walk", _build_quad_walk(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("run", _build_quad_run(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("jump", _build_quad_jump(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		if can_fly:
			lib.add_animation("fly", _build_quad_fly(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("attack", _build_quad_attack(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("skill", _build_quad_skill(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("hit", _build_quad_hit(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))
		lib.add_animation("dead", _build_quad_dead(skel_path, rig, rest_q, parent_rest_q, rest_pos, style))

	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)
	return rig

# ==============================================================================
# GẮN 4 ĐÁM MÂY TIÊN NHỎ Ở 4 MÓNG CHÂN CHO KỲ LÂN (DÙNG ĐƯỢC MỌI SCENE)
# ==============================================================================
static func attach_hoof_clouds(skel: Skeleton3D, rig: Dictionary) -> Array[Node3D]:
	var created: Array[Node3D] = []
	if not is_instance_valid(skel):
		return created

	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.90, 0.97, 1.0, 0.88)
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color(0.58, 0.88, 1.0)
	cloud_mat.emission_energy_multiplier = 0.75
	cloud_mat.roughness = 0.75
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(1.0, 0.94, 0.76, 0.72)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(1.0, 0.86, 0.45)
	rim_mat.emission_energy_multiplier = 0.55
	rim_mat.roughness = 0.8
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var puff_specs := [
		{"pos": Vector3(0.0, -0.02, 0.0),    "scale": Vector3(0.24, 0.11, 0.26), "gold": false},
		{"pos": Vector3(0.11, 0.01, -0.05),  "scale": Vector3(0.17, 0.09, 0.19), "gold": false},
		{"pos": Vector3(-0.11, 0.01, -0.04), "scale": Vector3(0.16, 0.09, 0.18), "gold": false},
		{"pos": Vector3(0.0, 0.02, -0.14),   "scale": Vector3(0.15, 0.08, 0.18), "gold": true},
		{"pos": Vector3(0.02, 0.03, 0.10),   "scale": Vector3(0.14, 0.07, 0.15), "gold": true},
	]

	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 14
	sphere.rings = 8

	for leg_key: String in ["fl", "fr", "bl", "br"]:
		var leg: Array = rig.get(leg_key, [])
		if leg.is_empty():
			continue
		# Lấy xương bàn chân / móng chân (áp chót hoặc cuối cùng gần mặt đất nhất)
		var hoof_bone: String = leg[leg.size() - 1]
		var att := BoneAttachment3D.new()
		att.name = "HoofCloudAtt_" + leg_key.to_upper()
		att.bone_name = hoof_bone
		skel.add_child(att)

		# Node chứa đám mây giữ thẳng mặt phẳng ngang nhờ RemoteTransform3D (không bị nghiêng theo móng)
		var holder := Node3D.new()
		holder.name = "HoofCloud_" + leg_key.to_upper()
		skel.add_child(holder)

		var rt := RemoteTransform3D.new()
		rt.update_position = true
		rt.update_rotation = false
		rt.update_scale = false
		att.add_child(rt)
		rt.remote_path = rt.get_path_to(holder)

		for spec in puff_specs:
			var mi := MeshInstance3D.new()
			mi.mesh = sphere
			mi.material_override = rim_mat if spec["gold"] else cloud_mat
			mi.position = spec["pos"]
			mi.scale = spec["scale"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)

		# Hạt vân khí nhỏ bốc lên quanh móng chân (chỉ bật trên PC để giữ 60 FPS Mobile khi nhiều người cưỡi Thần Thú!)
		var is_mob_beast: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
		if not is_mob_beast and SkillVFX3D.vfx_quality_level > 0:
			var pt := CPUParticles3D.new()
			pt.name = "CloudWisps"
			pt.amount = 10
			pt.lifetime = 0.75
			pt.explosiveness = 0.0
			pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			pt.emission_sphere_radius = 0.12
			pt.direction = Vector3(0.0, 0.4, -1.0)
			pt.spread = 35.0
			pt.gravity = Vector3(0.0, 0.35, 0.0)
			pt.initial_velocity_min = 0.15
			pt.initial_velocity_max = 0.42
			pt.scale_amount_min = 0.04
			pt.scale_amount_max = 0.09
			var pm := SphereMesh.new()
			pm.radius = 0.5
			pm.height = 1.0
			pm.radial_segments = 8
			pm.rings = 4
			pm.material = cloud_mat
			pt.mesh = pm
			holder.add_child(pt)

		created.append(holder)

	return created

static func _resolve_style(rig: Dictionary, model_hint: String) -> String:
	var btype: String = rig.get("body_type", "quadruped")
	if btype == "bird":
		return "bird"
	var h := model_hint.to_lower()
	if btype == "winged_quadruped":
		if "long" in h or "dragon" in h:
			return "dragon"
		return "winged_feline"
	if "soi" in h or "wolf" in h or "lang" in h:
		return "canine"
	if "hung" in h or "bear" in h:
		return "heavy"
	if "nguu" in h or "tru" in h or "boar" in h or "ox" in h:
		return "horned"
	if "tich" in h or "ngac" in h or "lizard" in h or "croc" in h or "drake" in h:
		return "reptile"
	if "ky_lan" in h or "kylan" in h or "loc" in h or "stag" in h:
		return "regal"
	if "ho" in h or "bao" in h or "su_tu" in h or "sutu" in h or "tiger" in h or "lion" in h:
		return "feline"
	return "feline"

static func _can_beast_fly(rig: Dictionary, style: String, model_hint: String) -> bool:
	var btype: String = rig.get("body_type", "quadruped")
	if btype in ["bird", "winged_quadruped"]:
		return true
	var h := model_hint.to_lower()
	if style == "regal" and ("ky_lan" in h or "kylan" in h):
		return true
	return false

# ==============================================================================
# PHÂN LOẠI KHUNG XƯƠNG & KHỚP GIẢI PHẪU CHÍNH XÁC TỪ TỌA ĐỘ REST 3D
# ==============================================================================
static func _analyze_quadruped_rig(skel: Skeleton3D) -> Dictionary:
	return _analyze_beast_rig(skel)

static func _analyze_beast_rig(skel: Skeleton3D) -> Dictionary:
	var n := skel.get_bone_count()
	if n < 10:
		return {}

	var children: Dictionary = {}
	for i in range(n):
		children[i] = []
	var root_idx := 0
	for i in range(n):
		var par := skel.get_bone_parent(i)
		if par < 0:
			root_idx = i
		else:
			children[par].append(i)

	var gpos: Array[Vector3] = []
	gpos.resize(n)
	for i in range(n):
		gpos[i] = skel.get_bone_global_rest(i).origin

	var leg_hubs: Dictionary = {}
	var wing_hubs: Dictionary = {}

	for hub in range(n):
		var ch: Array = children[hub]
		if ch.size() < 2:
			continue
		var hpos := gpos[hub]
		for c_var in ch:
			var c_i: int = int(c_var)
			var ext := _subtree_extents(children, gpos, c_i)
			var min_y: float = ext["min_y"]
			var min_y_pos: Vector3 = ext["min_y_pos"]
			var max_abs_x: float = ext["max_abs_x"]
			var max_x_pos: Vector3 = ext["max_x_pos"]

			if max_abs_x > 0.55 and min_y > 0.35 and absf(max_x_pos.x - hpos.x) > 0.45:
				if not wing_hubs.has(hub):
					wing_hubs[hub] = []
				var wside := 1 if max_x_pos.x > hpos.x else -1
				(wing_hubs[hub] as Array).append({"start": c_i, "side": wside, "reach": max_abs_x})
				continue

			var avg_x: float = (gpos[c_i].x + min_y_pos.x) * 0.5
			if min_y < 0.28 and (hpos.y - min_y) > 0.35 and absf(avg_x - hpos.x) > 0.08:
				var leg_has_both_sides: bool = (ext["min_x"] < hpos.x - 0.12) and (ext["max_x"] > hpos.x + 0.12)
				if not leg_has_both_sides:
					if not leg_hubs.has(hub):
						leg_hubs[hub] = []
					var lside := 1 if avg_x > hpos.x else -1
					(leg_hubs[hub] as Array).append({"start": c_i, "side": lside, "z": min_y_pos.z})

	var valid_leg_hubs: Array[int] = []
	for hub_k in leg_hubs.keys():
		var arr: Array = leg_hubs[hub_k]
		var has_l := false
		var has_r := false
		for item in arr:
			if item["side"] > 0:
				has_l = true
			else:
				has_r = true
		if has_l and has_r:
			valid_leg_hubs.append(int(hub_k))

	valid_leg_hubs.sort_custom(func(a: int, b: int) -> bool: return gpos[a].z < gpos[b].z)

	var valid_wing_hubs: Array[int] = []
	for hub_k in wing_hubs.keys():
		var arr: Array = wing_hubs[hub_k]
		var has_l := false
		var has_r := false
		for item in arr:
			if item["side"] > 0:
				has_l = true
			else:
				has_r = true
		if has_l and has_r:
			valid_wing_hubs.append(int(hub_k))

	if valid_leg_hubs.is_empty():
		return {}

	var pelvis_idx: int = valid_leg_hubs[0]
	var chest_idx: int = -1
	var is_bird := false

	if valid_leg_hubs.size() >= 2:
		chest_idx = valid_leg_hubs[valid_leg_hubs.size() - 1]
	elif not valid_wing_hubs.is_empty():
		chest_idx = valid_wing_hubs[0]
		is_bird = true
	else:
		return {}

	var bl_start := -1
	var br_start := -1
	for item in leg_hubs[pelvis_idx]:
		if item["side"] > 0:
			bl_start = int(item["start"])
		else:
			br_start = int(item["start"])

	var fl_start := -1
	var fr_start := -1
	if not is_bird and leg_hubs.has(chest_idx):
		for item in leg_hubs[chest_idx]:
			if item["side"] > 0:
				fl_start = int(item["start"])
			else:
				fr_start = int(item["start"])

	var wing_l_start := -1
	var wing_r_start := -1
	var wing_hub := chest_idx if wing_hubs.has(chest_idx) else (valid_wing_hubs[0] if not valid_wing_hubs.is_empty() else -1)
	if wing_hub >= 0 and wing_hubs.has(wing_hub):
		for item in wing_hubs[wing_hub]:
			if item["side"] > 0:
				wing_l_start = int(item["start"])
			else:
				wing_r_start = int(item["start"])

	var spine_chain: Array[String] = []
	var spine_indices: Array[int] = []
	var ancestor_set: Dictionary = {}
	var p_walk := pelvis_idx
	while p_walk >= 0:
		ancestor_set[p_walk] = true
		p_walk = skel.get_bone_parent(p_walk)

	var c_walk := chest_idx
	while c_walk >= 0 and not ancestor_set.has(c_walk):
		spine_indices.append(c_walk)
		c_walk = skel.get_bone_parent(c_walk)
	spine_indices.reverse()
	for si in spine_indices:
		spine_chain.append(skel.get_bone_name(si))

	var excluded_chest: Dictionary = {}
	if fl_start >= 0:
		excluded_chest[fl_start] = true
	if fr_start >= 0:
		excluded_chest[fr_start] = true
	if wing_l_start >= 0:
		excluded_chest[wing_l_start] = true
	if wing_r_start >= 0:
		excluded_chest[wing_r_start] = true

	var neck_start := -1
	var best_neck_score := -999.0
	var chest_pos := gpos[chest_idx]
	for c_var in children[chest_idx]:
		var c_i: int = int(c_var)
		if excluded_chest.has(c_i):
			continue
		var ext := _subtree_extents(children, gpos, c_i)
		var score: float = (ext["max_z"] - chest_pos.z) + (ext["max_y"] - chest_pos.y) * 1.2
		if score > best_neck_score:
			best_neck_score = score
			neck_start = c_i

	var neck_head: Array[String] = []
	var jaw_bones: Array[String] = []
	if neck_start >= 0:
		var n_cur: int = neck_start
		while n_cur >= 0:
			neck_head.append(skel.get_bone_name(n_cur))
			var nch: Array = children[n_cur]
			if nch.size() == 1:
				n_cur = int(nch[0])
			elif nch.size() > 1:
				var head_pos := gpos[n_cur]
				var best_jaw := -1
				var best_jaw_z := -999.0
				for hc_var in nch:
					var hc: int = int(hc_var)
					var hpos := gpos[hc]
					var chain := _collect_longest_chain(children, gpos, hc)
					var tip_pos := gpos[chain[chain.size() - 1]]
					var near_center := absf(hpos.x - head_pos.x) < 0.09 and absf(tip_pos.x - head_pos.x) < 0.11
					var lower_or_beak := hpos.y <= head_pos.y + 0.03
					var goes_forward := tip_pos.z > head_pos.z + 0.04 and tip_pos.z >= hpos.z - 0.01
					if near_center and lower_or_beak and goes_forward and tip_pos.z > best_jaw_z:
						best_jaw_z = tip_pos.z
						best_jaw = hc
				if best_jaw >= 0:
					jaw_bones.append(skel.get_bone_name(best_jaw))
				break
			else:
				break

	var tail_start := -1
	var best_tail_back := 0.12
	var tail_candidates: Array[int] = []
	var t_hub := pelvis_idx
	while t_hub >= 0:
		tail_candidates.append(t_hub)
		t_hub = skel.get_bone_parent(t_hub)

	var excluded_pelvis: Dictionary = {}
	if bl_start >= 0:
		excluded_pelvis[bl_start] = true
	if br_start >= 0:
		excluded_pelvis[br_start] = true
	for si in spine_indices:
		excluded_pelvis[si] = true
	for th in tail_candidates:
		excluded_pelvis[th] = true

	for th in tail_candidates:
		var th_pos := gpos[th]
		for c_var in children[th]:
			var c_i: int = int(c_var)
			if excluded_pelvis.has(c_i):
				continue
			var ext := _subtree_extents(children, gpos, c_i)
			var back_reach: float = th_pos.z - ext["min_z"]
			var center_ok := absf(gpos[c_i].x - th_pos.x) < 0.15 and absf(ext["min_z_pos"].x - th_pos.x) < 0.25
			if center_ok and back_reach > best_tail_back:
				best_tail_back = back_reach
				tail_start = c_i

	var body_type := "quadruped"
	if is_bird:
		body_type = "bird"
	elif wing_l_start >= 0 and wing_r_start >= 0:
		body_type = "winged_quadruped"

	var fl_idx := _collect_leg_chain(children, gpos, fl_start)
	var fr_idx := _collect_leg_chain(children, gpos, fr_start)
	var bl_idx := _collect_leg_chain(children, gpos, bl_start)
	var br_idx := _collect_leg_chain(children, gpos, br_start)

	var rig := {
		"body_type": body_type,
		"root": skel.get_bone_name(root_idx),
		"pelvis": skel.get_bone_name(pelvis_idx),
		"pelvis_y": gpos[pelvis_idx].y,
		"chest": skel.get_bone_name(chest_idx),
		"spine": spine_chain,
		"neck_head": neck_head,
		"jaw": jaw_bones,
		"tail": _chain_to_names(skel, _collect_longest_chain(children, gpos, tail_start)),
		"fl": _chain_to_names(skel, fl_idx),
		"fr": _chain_to_names(skel, fr_idx),
		"bl": _chain_to_names(skel, bl_idx),
		"br": _chain_to_names(skel, br_idx),
		# Lưu chính xác bản đồ khớp giải phẫu (Shoulder/Elbow/Wrist & Hip/Knee/Hock) từng chân!
		"fl_map": _map_front_leg_joints(skel, gpos, fl_idx),
		"fr_map": _map_front_leg_joints(skel, gpos, fr_idx),
		"bl_map": _map_back_leg_joints(skel, gpos, bl_idx),
		"br_map": _map_back_leg_joints(skel, gpos, br_idx),
		"wing_l": _chain_to_names(skel, _collect_wing_chain(children, gpos, wing_l_start)),
		"wing_r": _chain_to_names(skel, _collect_wing_chain(children, gpos, wing_r_start)),
	}
	return rig

# Tìm chính xác khớp Vai / Khuỷu tay / Cổ chân trước từ hình học Rest 3D
# (Khuỷu tay luôn là khớp nằm giữa chân có tọa độ Z nhỏ nhất - chĩa về phía sau!)
static func _map_front_leg_joints(skel: Skeleton3D, gpos: Array[Vector3], chain: Array[int]) -> Dictionary:
	var out := {"scapula": "", "shoulder": "", "elbow": "", "wrist": "", "paw": "", "wrist_scale": 1.0}
	var cnt := chain.size()
	if cnt < 3:
		return out
	var top_y := gpos[chain[0]].y
	var elbow_k := 1
	var min_z := 999.0
	for k in range(1, cnt - 1):
		var py := gpos[chain[k]].y
		if py > top_y * 0.22 and py < top_y * 0.85:
			if gpos[chain[k]].z < min_z:
				min_z = gpos[chain[k]].z
				elbow_k = k
	var shoulder_k := maxi(0, elbow_k - 1)
	if shoulder_k >= 1:
		out["scapula"] = skel.get_bone_name(chain[0])
	out["shoulder"] = skel.get_bone_name(chain[shoulder_k])
	out["elbow"] = skel.get_bone_name(chain[elbow_k])
	if elbow_k + 1 < cnt:
		out["wrist"] = skel.get_bone_name(chain[elbow_k + 1])
		var wy := gpos[chain[elbow_k + 1]].y
		# Cổ chân cao (hổ/ngựa/trâu/sói) gập cổ chân mạnh hơn; cổ chân thấp + bàn chân dài (gấu/thằn lằn/cùng kỳ) gập vừa để mũi chân không chúi xuống đất!
		out["wrist_scale"] = clampf((wy - 0.12) / 0.20, 0.20, 1.0)
	if elbow_k + 2 < cnt:
		out["paw"] = skel.get_bone_name(chain[elbow_k + 2])
	return out

# Tìm chính xác khớp Hông / Đầu gối / Khuỷu cổ chân sau (Hock) từ hình học Rest 3D
# (Hock luôn là khớp ở vùng 18%..65% chiều cao hông có Z nhỏ nhất - chĩa mạnh về sau!)
static func _map_back_leg_joints(skel: Skeleton3D, gpos: Array[Vector3], chain: Array[int]) -> Dictionary:
	var out := {"bridge": "", "hip": "", "knee": "", "hock": "", "paw": ""}
	var cnt := chain.size()
	if cnt < 3:
		return out
	var top_y := gpos[chain[0]].y
	var hock_k := mini(2, cnt - 2)
	var min_z := 999.0
	for k in range(1, cnt - 1):
		var py := gpos[chain[k]].y
		if py > top_y * 0.18 and py < top_y * 0.65:
			if gpos[chain[k]].z < min_z:
				min_z = gpos[chain[k]].z
				hock_k = k
	var knee_k := maxi(1, hock_k - 1)
	var hip_k := maxi(0, knee_k - 1)
	if hip_k >= 1:
		out["bridge"] = skel.get_bone_name(chain[0])
	out["hip"] = skel.get_bone_name(chain[hip_k])
	out["knee"] = skel.get_bone_name(chain[knee_k])
	out["hock"] = skel.get_bone_name(chain[hock_k])
	if hock_k + 1 < cnt:
		out["paw"] = skel.get_bone_name(chain[hock_k + 1])
	return out

static func _subtree_extents(children: Dictionary, gpos: Array[Vector3], start_idx: int) -> Dictionary:
	var stack: Array[int] = [start_idx]
	var min_y := 999.0
	var max_y := -999.0
	var min_z := 999.0
	var max_z := -999.0
	var min_x := 999.0
	var max_x := -999.0
	var max_abs_x := 0.0
	var min_y_pos := gpos[start_idx]
	var min_z_pos := gpos[start_idx]
	var max_x_pos := gpos[start_idx]
	while not stack.is_empty():
		var cur: int = stack.pop_back()
		var p := gpos[cur]
		if p.y < min_y:
			min_y = p.y
			min_y_pos = p
		if p.y > max_y:
			max_y = p.y
		if p.z < min_z:
			min_z = p.z
			min_z_pos = p
		if p.z > max_z:
			max_z = p.z
		if p.x < min_x:
			min_x = p.x
		if p.x > max_x:
			max_x = p.x
		if absf(p.x) > max_abs_x:
			max_abs_x = absf(p.x)
			max_x_pos = p
		for c_var in children[cur]:
			stack.append(int(c_var))
	return {
		"min_y": min_y, "max_y": max_y,
		"min_z": min_z, "max_z": max_z,
		"min_x": min_x, "max_x": max_x,
		"max_abs_x": max_abs_x,
		"min_y_pos": min_y_pos,
		"min_z_pos": min_z_pos,
		"max_x_pos": max_x_pos,
	}

static func _collect_longest_chain(children: Dictionary, gpos: Array[Vector3], start_idx: int) -> Array[int]:
	var res: Array[int] = []
	if start_idx < 0:
		return res
	var c := start_idx
	while c >= 0:
		res.append(c)
		var ch: Array = children[c]
		if ch.is_empty():
			break
		if ch.size() == 1:
			c = int(ch[0])
		else:
			var best_c := int(ch[0])
			var best_len := -1.0
			for cv in ch:
				var ci := int(cv)
				var sub := _collect_longest_chain(children, gpos, ci)
				var l := float(sub.size()) + gpos[c].distance_to(gpos[sub[sub.size() - 1]])
				if l > best_len:
					best_len = l
					best_c = ci
			c = best_c
	return res

static func _collect_leg_chain(children: Dictionary, gpos: Array[Vector3], start_idx: int) -> Array[int]:
	var res: Array[int] = []
	if start_idx < 0:
		return res
	var c := start_idx
	while c >= 0:
		res.append(c)
		var ch: Array = children[c]
		if ch.is_empty():
			break
		if ch.size() == 1:
			c = int(ch[0])
		else:
			if gpos[c].y < 0.12:
				break
			var best_c := int(ch[0])
			var best_y := 999.0
			for cv in ch:
				var ci := int(cv)
				var ext := _subtree_extents(children, gpos, ci)
				if ext["min_y"] < best_y:
					best_y = ext["min_y"]
					best_c = ci
			c = best_c
	return res

static func _collect_wing_chain(children: Dictionary, gpos: Array[Vector3], start_idx: int) -> Array[int]:
	var res: Array[int] = []
	if start_idx < 0:
		return res
	var c := start_idx
	while c >= 0:
		res.append(c)
		var ch: Array = children[c]
		if ch.is_empty():
			break
		if ch.size() == 1:
			c = int(ch[0])
		else:
			var best_c := int(ch[0])
			var best_reach := -1.0
			for cv in ch:
				var ci := int(cv)
				var ext := _subtree_extents(children, gpos, ci)
				if ext["max_abs_x"] > best_reach:
					best_reach = ext["max_abs_x"]
					best_c = ci
			c = best_c
	return res

static func _chain_to_names(skel: Skeleton3D, indices: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for idx in indices:
		out.append(skel.get_bone_name(idx))
	return out

# ==============================================================================
# TỰ ĐỘNG NẮN THẲNG CỔ/ĐẦU VỀ TRỤC +Z
# ==============================================================================
static func _straighten_neck_head_neutral(
	skel: Skeleton3D,
	rig: Dictionary,
	rest_q: Dictionary,
	parent_rest_q: Dictionary
) -> void:
	var neck_head: Array = rig.get("neck_head", [])
	if neck_head.is_empty():
		return
	var jaw: Array = rig.get("jaw", [])
	var n := skel.get_bone_count()

	var local_q: Array[Quaternion] = []
	var local_p: Array[Vector3] = []
	var global_x: Array[Transform3D] = []
	local_q.resize(n)
	local_p.resize(n)
	global_x.resize(n)

	for i in range(n):
		var bn := skel.get_bone_name(i)
		local_q[i] = rest_q[bn]
		local_p[i] = skel.get_bone_rest(i).origin

	var recompute_globals := func() -> void:
		for i in range(n):
			var par := skel.get_bone_parent(i)
			var lt := Transform3D(Basis(local_q[i]), local_p[i])
			if par >= 0:
				global_x[i] = global_x[par] * lt
			else:
				global_x[i] = lt

	recompute_globals.call()

	for k in range(neck_head.size()):
		var bn: String = neck_head[k]
		var idx := skel.find_bone(bn)
		if idx < 0:
			continue
		var next_idx := -1
		if k + 1 < neck_head.size():
			next_idx = skel.find_bone(neck_head[k + 1])
		elif not jaw.is_empty():
			next_idx = skel.find_bone(jaw[0])
		if next_idx < 0:
			continue

		var cur_pos := global_x[idx].origin
		var next_pos := global_x[next_idx].origin
		var d := next_pos - cur_pos
		if Vector2(d.x, d.z).length() < 0.025:
			continue

		var yaw := atan2(d.x, d.z)
		if absf(yaw) <= deg_to_rad(2.5) or absf(yaw) >= deg_to_rad(65.0):
			continue

		var par := skel.get_bone_parent(idx)
		var par_q := global_x[par].basis.orthonormalized().get_rotation_quaternion().normalized() if par >= 0 else Quaternion.IDENTITY
		var dq_model := Quaternion(Vector3.UP, -yaw)
		var dq_local := (par_q.inverse() * dq_model * par_q).normalized()
		local_q[idx] = (dq_local * local_q[idx]).normalized()
		recompute_globals.call()

	for i in range(n):
		var bn := skel.get_bone_name(i)
		rest_q[bn] = local_q[i]
		skel.set_bone_pose_rotation(i, local_q[i])
		var par := skel.get_bone_parent(i)
		if par >= 0:
			parent_rest_q[bn] = global_x[par].basis.orthonormalized().get_rotation_quaternion().normalized()
		else:
			parent_rest_q[bn] = Quaternion.IDENTITY

# ==============================================================================
# HELPER TẠO TRACK & ĐẶT GÓC KHỚP CHÂN CHUẨN SINH HỌC
# ==============================================================================
static func _euler_deg_to_quat(deg: Vector3) -> Quaternion:
	var qy := Quaternion(Vector3.UP, deg_to_rad(deg.y))
	var qx := Quaternion(Vector3.RIGHT, deg_to_rad(deg.x))
	var qz := Quaternion(Vector3.BACK, deg_to_rad(deg.z))
	return (qy * qx * qz).normalized()

static func _model_rot_to_local(bn: String, deg: Vector3, rest_q: Dictionary, parent_rest_q: Dictionary) -> Quaternion:
	var rq: Quaternion = rest_q.get(bn, Quaternion.IDENTITY)
	var pq: Quaternion = parent_rest_q.get(bn, Quaternion.IDENTITY)
	var dq_model := _euler_deg_to_quat(deg)
	var dq_local := (pq.inverse() * dq_model * pq).normalized()
	return (dq_local * rq).normalized()

static func _build_anim(
	skel_path: String,
	rest_q: Dictionary,
	parent_rest_q: Dictionary,
	rest_pos: Dictionary,
	length: float,
	loop_mode: Animation.LoopMode,
	keyframes: Array
) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = loop_mode

	var rot_bones: Dictionary = {}
	var pos_bones: Dictionary = {}
	for kf in keyframes:
		var rots: Dictionary = kf.get("rot", {})
		for bn in rots.keys():
			rot_bones[bn] = true
		var poss: Dictionary = kf.get("pos", {})
		for bn in poss.keys():
			pos_bones[bn] = true

	for bn in rot_bones.keys():
		if not rest_q.has(bn):
			continue
		var track_idx := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track_idx, NodePath(skel_path + ":" + bn))
		anim.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(track_idx, loop_mode != Animation.LOOP_NONE)
		for kf in keyframes:
			var t: float = kf["t"]
			var deg: Vector3 = (kf.get("rot", {}) as Dictionary).get(bn, Vector3.ZERO)
			var q := _model_rot_to_local(bn, deg, rest_q, parent_rest_q)
			anim.rotation_track_insert_key(track_idx, t, q)

	for bn in pos_bones.keys():
		if not rest_pos.has(bn):
			continue
		var track_idx := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(track_idx, NodePath(skel_path + ":" + bn))
		anim.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(track_idx, loop_mode != Animation.LOOP_NONE)
		var base_p: Vector3 = rest_pos[bn]
		for kf in keyframes:
			var t: float = kf["t"]
			var dp: Vector3 = (kf.get("pos", {}) as Dictionary).get(bn, Vector3.ZERO)
			anim.position_track_insert_key(track_idx, t, base_p + dp)

	return anim

# ĐẶT GÓC CHÂN TRƯỚC CHUẨN GIẢI PHẪU:
#   shoulder_deg: (-) đưa về TRƯỚC (+Z), (+) đưa về SAU (-Z)
#   elbow_flex  : (>= 0) gập khuỷu tay về TRƯỚC (-X), tự nhiên 100%
#   wrist_tuck  : (>= 0) thu gập cổ chân trước về SAU (+X), móng nhấc gọn không quẹt đất
static func _set_front_leg(rot: Dictionary, fmap: Dictionary, shoulder_deg: float, elbow_flex: float, wrist_tuck: float, paw_deg: float = 0.0, roll_z: float = 0.0) -> void:
	var sc: String = fmap.get("scapula", "")
	var sh: String = fmap.get("shoulder", "")
	var el: String = fmap.get("elbow", "")
	var wr: String = fmap.get("wrist", "")
	var pw: String = fmap.get("paw", "")
	if sc != "":
		rot[sc] = Vector3(shoulder_deg * 0.25, 0.0, roll_z * 0.30)
		if sh != "":
			rot[sh] = Vector3(shoulder_deg * 0.75, 0.0, roll_z * 0.70)
	elif sh != "":
		rot[sh] = Vector3(shoulder_deg, 0.0, roll_z)
	if el != "":
		# Khuỷu tay gập về TRƯỚC = góc âm (-X)!
		rot[el] = Vector3(-elbow_flex, 0.0, 0.0)
	if wr != "":
		# Cổ chân trước gập thu về SAU = góc dương (+X)!
		rot[wr] = Vector3(wrist_tuck, 0.0, 0.0)
	if pw != "":
		rot[pw] = Vector3(paw_deg, 0.0, 0.0)

# ĐẶT GÓC CHÂN SAU & CHÂN CHIM CHUẨN GIẢI PHẪU:
#   hip_deg   : (-) đưa đùi về TRƯỚC (+Z), (+) duỗi đùi về SAU (-Z)
#   knee_flex : (>= 0) gập đầu gối về SAU (+X), giống đầu gối thật 100%
#   hock_flex : (>= 0) gập cổ chân sau (Hock) về TRƯỚC (-X), nhấc bàn chân gọn lên cao
static func _set_back_leg(rot: Dictionary, bmap: Dictionary, hip_deg: float, knee_flex: float, hock_flex: float, paw_deg: float = 0.0, roll_z: float = 0.0) -> void:
	var br: String = bmap.get("bridge", "")
	var hp: String = bmap.get("hip", "")
	var kn: String = bmap.get("knee", "")
	var hk: String = bmap.get("hock", "")
	var pw: String = bmap.get("paw", "")
	if br != "":
		rot[br] = Vector3(hip_deg * 0.25, 0.0, roll_z * 0.30)
		if hp != "":
			rot[hp] = Vector3(hip_deg * 0.75, 0.0, roll_z * 0.70)
	elif hp != "":
		rot[hp] = Vector3(hip_deg, 0.0, roll_z)
	if kn != "":
		# Đầu gối gập về SAU = góc dương (+X)!
		rot[kn] = Vector3(knee_flex, 0.0, 0.0)
	if hk != "":
		# Cổ chân sau (Hock) gập về TRƯỚC = góc âm (-X)!
		rot[hk] = Vector3(-hock_flex, 0.0, 0.0)
	if pw != "":
		rot[pw] = Vector3(paw_deg, 0.0, 0.0)

# Pha bước bất đối xứng chuẩn sinh học (duty = tỷ lệ chân chạm đất đẩy thân về sau):
# - Stance (0..duty): quét tuyến tính đều từ +1 (trước) -> -1 (sau), triệt tiêu trượt chân (foot-sliding),
#   đẩy gót (push-off) tăng lực ngay trước lúc nhấc chân.
# - Swing (duty..1): thu khuỷu/gối mạnh ở nửa đầu để nhấc móng cao khỏi mặt đất, rồi vươn ra trước đáp đất êm.
static func _eval_gait_phase(ph: float, duty: float = 0.65) -> Dictionary:
	var u: float = fposmod(ph, TAU) / TAU
	var d: float = clampf(duty, 0.25, 0.80)
	if u < d:
		var st: float = u / d
		var stance_pos: float = lerpf(1.0, -1.0, st)
		# Nhún nhẹ chịu lực ở giữa pha chống đất + đẩy bật gót (push) ở 35% cuối pha chống
		var bear: float = sin(st * PI)
		var push: float = pow(maxf(0.0, (st - 0.55) / 0.45), 1.35)
		return {
			"swing_pos": stance_pos,
			"lift": 0.0,
			"lift_early": push * 0.25,
			"bear": bear,
			"push": push,
		}
	var sw: float = (u - d) / (1.0 - d)
	# Quỹ đạo S mượt mà đưa chân từ sau (-1) ra trước (+1)
	var ease_s: float = sw * sw * (3.0 - 2.0 * sw)
	var swing_pos: float = lerpf(-1.0, 1.0, ease_s)
	# Nhấc mạnh sớm (đỉnh khoảng sw = 0.42) rồi duỗi vươn thẳng chuẩn bị tiếp đất (sw -> 1.0)
	var lift: float = pow(sin(clampf(sw, 0.0, 1.0) * PI), 0.78)
	var lift_early: float = pow(sin(clampf(sw * 1.15, 0.0, 1.0) * PI), 0.68)
	return {
		"swing_pos": swing_pos,
		"lift": lift,
		"lift_early": lift_early,
		"bear": 0.0,
		"push": 0.0,
	}

# Chu kỳ bước chân TRƯỚC chuẩn sinh học theo pha ph (0..TAU) với tỷ lệ chạm/nhấc thực tế:
static func _eval_front_gait(rot: Dictionary, fmap: Dictionary, ph: float, stride: float, lift_scale: float = 1.0, roll_z: float = 0.0, duty: float = 0.65) -> void:
	var g := _eval_gait_phase(ph, duty)
	var swing_pos: float = float(g["swing_pos"])
	var lift: float = float(g["lift"]) * lift_scale
	var lift_early: float = float(g["lift_early"]) * lift_scale
	var bear: float = float(g["bear"])
	var push: float = float(g["push"])
	var w_scale: float = fmap.get("wrist_scale", 1.0)
	var shoulder_deg := -swing_pos * stride + lift_early * 14.0
	var elbow_flex := lift * 66.0 + bear * 6.0
	var wrist_tuck := lift_early * (86.0 * w_scale) - push * (12.0 * w_scale)
	var paw_deg := lift_early * (16.0 * w_scale) + push * (18.0 * w_scale)
	_set_front_leg(rot, fmap, shoulder_deg, elbow_flex, wrist_tuck, paw_deg, roll_z)

# Chu kỳ bước chân SAU chuẩn sinh học theo pha ph (0..TAU):
static func _eval_back_gait(rot: Dictionary, bmap: Dictionary, ph: float, stride: float, lift_scale: float = 1.0, roll_z: float = 0.0, duty: float = 0.65) -> void:
	var g := _eval_gait_phase(ph, duty)
	var swing_pos: float = float(g["swing_pos"])
	var lift: float = float(g["lift"]) * lift_scale
	var lift_early: float = float(g["lift_early"]) * lift_scale
	var bear: float = float(g["bear"])
	var push: float = float(g["push"]) * lift_scale
	var hip_deg := -swing_pos * stride
	var knee_flex := lift_early * 50.0 + bear * 7.0 - push * 14.0
	var hock_flex := lift_early * 58.0 + bear * 6.0 - push * 18.0
	var paw_deg := -lift * 12.0 + push * 20.0
	_set_back_leg(rot, bmap, hip_deg, knee_flex, hock_flex, paw_deg, roll_z)

# Vỗ cánh hình số 8 (55% đập xuống mở rộng lực nâng + 45% thu gập khử lực cản không khí):
static func _eval_wing_figure8(ph: float, wing_amp: float = 1.0) -> Dictionary:
	var u: float = fposmod(ph, TAU) / TAU
	var down_frac: float = 0.55
	var inner_up: float
	var mid_up: float
	var tip_up: float
	var inner_back: float
	var mid_back: float
	var twist_pitch: float
	var lift_wave: float
	if u < down_frac:
		# Pha đập xuống toàn lực: duỗi rộng cánh, mép trước chúc xuống cắt gió tạo lực đẩy tiến lên
		var p: float = u / down_frac
		var sw: float = 0.5 - 0.5 * cos(p * PI)
		var stroke: float = sin(p * PI)
		inner_up = lerpf(46.0, -34.0, sw) * wing_amp
		mid_up = (6.0 + stroke * 10.0) * wing_amp
		tip_up = (-4.0 + sin(maxf(0.0, p - 0.15) * PI) * 18.0) * wing_amp
		inner_back = lerpf(8.0, -14.0, sw)
		mid_back = lerpf(10.0, 2.0, sw)
		twist_pitch = -20.0 * stroke
		lift_wave = sin(p * PI - 0.3)
	else:
		# Pha thu cánh lên: vai kéo nhanh lên trong khi khuỷu/cổ cánh gập gọn lại phía sau giảm cản gió
		var r: float = (u - down_frac) / (1.0 - down_frac)
		var sw: float = 0.5 - 0.5 * cos(r * PI)
		var fold: float = sin(r * PI)
		inner_up = lerpf(-34.0, 46.0, sw) * wing_amp
		mid_up = lerpf(-6.0, -38.0, fold) * wing_amp
		tip_up = lerpf(-8.0, -24.0, fold) * wing_amp
		inner_back = lerpf(-14.0, 8.0, sw)
		mid_back = 4.0 + fold * 22.0
		twist_pitch = 18.0 * fold
		lift_wave = -sin(r * PI) * 0.75
	return {
		"inner_up": inner_up,
		"mid_up": mid_up,
		"tip_up": tip_up,
		"inner_back": inner_back,
		"mid_back": mid_back,
		"twist_pitch": twist_pitch,
		"lift_wave": lift_wave,
	}

static func _set_tail_wave(rot: Dictionary, tail: Array, base_pitch: float, base_yaw: float, tip_pitch: float, tip_yaw: float) -> void:
	var n := tail.size()
	if n == 0:
		return
	for i in range(n):
		var frac := float(i) / maxf(1.0, float(n - 1))
		var scale_n := 5.0 / maxf(4.0, float(n))
		var px := lerpf(base_pitch, tip_pitch, frac) * scale_n
		var py := lerpf(base_yaw, tip_yaw, frac) * scale_n
		rot[tail[i]] = Vector3(px, py, 0.0)

static func _set_chain_angles(rot: Dictionary, chain: Array, total_deg: Vector3) -> void:
	var n := chain.size()
	if n == 0:
		return
	var per := total_deg / float(n)
	for bn in chain:
		rot[bn] = per

static func _set_wings_pose(
	rot: Dictionary,
	wing_l: Array,
	wing_r: Array,
	inner_up: float,
	mid_up: float,
	tip_up: float,
	inner_back: float = 0.0,
	mid_back: float = 0.0,
	twist_pitch: float = 0.0
) -> void:
	_apply_one_wing(rot, wing_l, 1.0, inner_up, mid_up, tip_up, inner_back, mid_back, twist_pitch)
	_apply_one_wing(rot, wing_r, -1.0, inner_up, mid_up, tip_up, inner_back, mid_back, twist_pitch)

static func _apply_one_wing(
	rot: Dictionary,
	wing: Array,
	side_sign: float,
	inner_up: float,
	mid_up: float,
	tip_up: float,
	inner_back: float,
	mid_back: float,
	twist_pitch: float
) -> void:
	var n := wing.size()
	if n == 0:
		return
	var b_inner := maxi(1, int(round(float(n) * 0.34)))
	var b_mid := maxi(b_inner + 1, int(round(float(n) * 0.68)))
	var c_in := float(b_inner)
	var c_mid := float(maxi(1, b_mid - b_inner))
	var c_tip := float(maxi(1, n - b_mid))
	for i in range(n):
		var up_d := 0.0
		var back_d := 0.0
		var pitch_d := 0.0
		if i < b_inner:
			up_d = inner_up / c_in
			back_d = inner_back / c_in
			pitch_d = twist_pitch * 0.4 / c_in
		elif i < b_mid:
			up_d = mid_up / c_mid
			back_d = mid_back / c_mid
			pitch_d = twist_pitch * 0.6 / c_mid
		else:
			up_d = tip_up / c_tip
			back_d = (mid_back * 0.25) / c_tip
			pitch_d = 0.0
		rot[wing[i]] = Vector3(pitch_d, back_d * side_sign, up_d * side_sign)

# ==============================================================================
# PHẦN A: 8 HOẠT ẢNH CHO QUÁI THÚ 4 CHÂN & 4 CHÂN CÓ CÁNH / ĐẠP VÂN (11 LOÀI)
# ==============================================================================

static func _build_quad_idle(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var dur := 2.6 if style in ["heavy", "horned", "dragon"] else 2.2
	var breath := 0.028 if style in ["heavy", "dragon"] else 0.022
	var head_pitch_base := -4.0 if style in ["regal", "dragon"] else (4.0 if style == "horned" else 0.0)
	var kfs: Array = []

	for step in range(9):
		var frac := float(step) / 8.0
		var t := frac * dur
		var ang := frac * TAU
		var s := sin(ang)
		var c := cos(ang)
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		pos[root] = Vector3(0.0, s * breath, 0.0)
		rot[root] = Vector3(s * 1.5, 0.0, c * 0.7)
		_set_chain_angles(rot, spine, Vector3(-s * 4.5, sin(ang * 0.5) * (3.5 if style == "reptile" else 1.5), 0.0))
		_set_chain_angles(rot, head, Vector3(head_pitch_base - s * 4.5, sin(ang) * 4.0, 0.0))
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(3.0 + maxf(0.0, s) * 6.0, 0.0, 0.0)

		var tail_amp := 18.0 if style in ["feline", "reptile", "dragon"] else (12.0 if style == "canine" else 7.0)
		_set_tail_wave(rot, tail, 4.0 + s * 4.0, s * tail_amp, -4.0 + c * 5.0, c * (tail_amp * 1.2))

		# Nhún nhẹ đúng chiều giải phẫu khi thở (gập khuỷu trước -, gập gối sau +)
		var dip := maxf(0.0, -s) * 4.0
		_set_front_leg(rot, flm, dip * 0.5, dip * 1.0, dip * 0.5)
		_set_front_leg(rot, frm, dip * 0.5, dip * 1.0, dip * 0.5)
		_set_back_leg(rot, blm, -dip * 0.6, dip * 1.2, dip * 1.0)
		_set_back_leg(rot, brm, -dip * 0.6, dip * 1.2, dip * 1.0)

		if not wl.is_empty():
			var w_base := 12.0 if style == "dragon" else 14.0
			_set_wings_pose(rot, wl, wr, w_base + s * 8.0, -14.0 + c * 6.0, -8.0 - s * 5.0, 20.0 + s * 4.0, 12.0, -6.0)

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

static func _build_quad_walk(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var dur := 1.16 if style in ["heavy", "horned", "dragon"] else (0.94 if style in ["canine", "feline", "regal"] else 1.06)
	var stride := 20.0 if style in ["heavy", "horned"] else (26.0 if style in ["feline", "canine", "regal"] else 23.0)
	var lift_s := 1.15 if style == "regal" else (0.82 if style in ["heavy", "horned"] else 0.96)
	var spine_yaw_amp := 15.0 if style == "reptile" else (8.0 if style in ["dragon", "feline"] else 5.0)
	var kfs: Array = []

	for step in range(17):
		var frac := float(step) / 16.0
		var t := frac * dur
		var ph := frac * TAU
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		# Chu kỳ bước 4 nhịp thực tế của thú 4 chân (65% stance / 35% swing, lệch pha 90°: BL -> FL -> BR -> FR)
		_eval_back_gait(rot, blm, ph, stride, lift_s, 0.0, 0.65)
		_eval_front_gait(rot, flm, ph + PI * 0.5, stride, lift_s, 0.0, 0.65)
		_eval_back_gait(rot, brm, ph + PI, stride, lift_s, 0.0, 0.65)
		_eval_front_gait(rot, frm, ph + PI * 1.5, stride, lift_s, 0.0, 0.65)

		var bob := sin(ph * 2.0) * (0.024 if style in ["heavy", "horned"] else 0.018)
		pos[root] = Vector3(sin(ph) * (0.018 if style == "heavy" else 0.010), bob - 0.012, 0.0)
		var walk_roll := 1.0 if not wl.is_empty() else (3.2 if style == "heavy" else 2.0)
		rot[root] = Vector3(sin(ph * 2.0) * 1.8, sin(ph) * (5.0 if style == "reptile" else 2.4), cos(ph) * walk_roll)

		_set_chain_angles(rot, spine, Vector3(-sin(ph * 2.0) * 2.8, -sin(ph) * spine_yaw_amp, 0.0))
		_set_chain_angles(rot, head, Vector3((-5.0 if style == "regal" else 2.0) + sin(ph * 2.0) * 3.0, sin(ph) * (spine_yaw_amp * 0.45), 0.0))
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(3.0, 0.0, 0.0)

		var t_amp := 22.0 if style in ["reptile", "dragon"] else 13.0
		_set_tail_wave(rot, tail, 4.0, sin(ph + 0.8) * t_amp, -4.0, sin(ph + 1.9) * (t_amp * 1.25))

		if not wl.is_empty():
			_set_wings_pose(rot, wl, wr, 16.0 + sin(ph * 2.0) * 9.0, -10.0 + cos(ph * 2.0) * 7.0, -8.0, 24.0, 14.0, -5.0)

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

static func _build_quad_run(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var dur := 0.72 if style in ["heavy", "horned", "dragon"] else 0.56
	var is_reptile := (style == "reptile")
	var kfs: Array = []

	for step in range(17):
		var frac := float(step) / 16.0
		var t := frac * dur
		var ph := frac * TAU
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		if is_reptile:
			# Thằn lằn chạy nước rút chân chéo + cột sống uốn chữ S chuẩn sinh học
			_eval_front_gait(rot, flm, ph, 32.0, 1.0, 8.0, 0.45)
			_eval_back_gait(rot, brm, ph + 0.35, 32.0, 1.0, -8.0, 0.45)
			_eval_front_gait(rot, frm, ph + PI, 32.0, 1.0, -8.0, 0.45)
			_eval_back_gait(rot, blm, ph + PI + 0.35, 32.0, 1.0, 8.0, 0.45)

			pos[root] = Vector3(sin(ph) * 0.032, -0.035 + absf(sin(ph)) * 0.035, 0.0)
			rot[root] = Vector3(4.0, sin(ph) * 9.0, cos(ph) * 3.5)
			_set_chain_angles(rot, spine, Vector3(0.0, -sin(ph) * 24.0, 0.0))
			_set_chain_angles(rot, head, Vector3(-5.0, sin(ph) * 12.0, 0.0))
			_set_tail_wave(rot, tail, 4.0, sin(ph + 1.0) * 30.0, -4.0, sin(ph + 2.2) * 36.0)
		else:
			# Phi nước đại chuẩn thực tế (Rotary Gallop: 38% stance / 62% suspension-swing):
			var s_amp := 30.0 if style in ["heavy", "horned"] else 38.0
			var l_amp := 1.05 if style in ["heavy", "horned"] else 1.25
			_eval_front_gait(rot, flm, ph, s_amp, l_amp, 0.0, 0.38)
			_eval_front_gait(rot, frm, ph - 0.90, s_amp, l_amp, 0.0, 0.38)
			_eval_back_gait(rot, blm, ph + PI, s_amp, l_amp, 0.0, 0.38)
			_eval_back_gait(rot, brm, ph + PI - 0.90, s_amp, l_amp, 0.0, 0.38)

			var jump_h := 0.11 if not wl.is_empty() else (0.065 if style in ["heavy", "horned"] else 0.09)
			pos[root] = Vector3(0.0, sin(ph - 0.55) * jump_h + 0.02, cos(ph) * 0.035)
			var run_roll := 0.5 if not wl.is_empty() else 2.2
			var body_p: float = sin(ph) * (8.0 if style in ["heavy", "horned", "dragon"] else 11.5)
			rot[root] = Vector3(body_p, 0.0, cos(ph) * run_roll)

			var flex := -sin(ph) * (10.0 if style in ["heavy", "horned"] else 19.0)
			_set_chain_angles(rot, spine, Vector3(flex, 0.0, 0.0))
			# Ổn định tầm nhìn đầu săn mồi (khử ~75% độ gật của thân & cột sống)
			var head_p := (10.0 if style == "horned" else -4.0) - (body_p + flex) * 0.72
			_set_chain_angles(rot, head, Vector3(head_p, 0.0, 0.0))
			if not jaw.is_empty():
				rot[jaw[0]] = Vector3(12.0 + maxf(0.0, -sin(ph)) * 8.0, 0.0, 0.0)
			_set_tail_wave(rot, tail, 6.0 + sin(ph) * 14.0, cos(ph) * 8.0, -6.0 - sin(ph) * 12.0, cos(ph + 1.0) * 12.0)

			if not wl.is_empty():
				var w_scale := 0.72 if style == "dragon" else 0.92
				var w8 := _eval_wing_figure8(ph + 0.35, w_scale * 0.78)
				_set_wings_pose(rot, wl, wr, 10.0 + float(w8["inner_up"]), float(w8["mid_up"]), float(w8["tip_up"]), float(w8["inner_back"]), float(w8["mid_back"]), float(w8["twist_pitch"]))

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

# ==============================================================================
# HOẠT ẢNH BAY NGỰ KHÔNG ("fly") CHO ỨNG LONG, CÙNG KỲ & KỲ LÂN (ĐẠP VÂN!)
# ==============================================================================
static func _build_quad_fly(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []

	if style == "regal":
		# KỲ LÂN ĐẠP VÂN PHI HÀNH (bay cao +0.62m, 4 chân đạp mây uy nghi thanh thoát!)
		var regal_dur := 0.88
		for step in range(17):
			var frac := float(step) / 16.0
			var t := frac * regal_dur
			var ph := frac * TAU
			var rot: Dictionary = {}
			var pos: Dictionary = {}

			# Bước đạp vân nhẹ nhàng (45% chạm mây / 55% nhấc vó bay bổng!)
			_eval_front_gait(rot, flm, ph, 34.0, 1.35, 0.0, 0.45)
			_eval_front_gait(rot, frm, ph - 0.90, 34.0, 1.35, 0.0, 0.45)
			_eval_back_gait(rot, blm, ph + PI, 32.0, 1.30, 0.0, 0.45)
			_eval_back_gait(rot, brm, ph + PI - 0.90, 32.0, 1.30, 0.0, 0.45)

			var float_y := 0.62 + sin(ph - 0.5) * 0.11
			pos[root] = Vector3(0.0, float_y, cos(ph) * 0.04)
			rot[root] = Vector3(-5.0 + sin(ph) * 7.0, 0.0, sin(ph) * 1.8)
			_set_chain_angles(rot, spine, Vector3(-sin(ph) * 14.0, 0.0, 0.0))
			_set_chain_angles(rot, head, Vector3(-10.0 + sin(ph) * 7.0, 0.0, 0.0))
			if not jaw.is_empty():
				rot[jaw[0]] = Vector3(6.0 + maxf(0.0, -sin(ph)) * 5.0, 0.0, 0.0)
			_set_tail_wave(rot, tail, 10.0 + sin(ph) * 12.0, cos(ph) * 10.0, 6.0 - sin(ph) * 12.0, cos(ph + 1.0) * 14.0)

			kfs.append({"t": t, "rot": rot, "pos": pos})
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, regal_dur, Animation.LOOP_LINEAR, kfs)

	# ỨNG LONG & CÙNG KỲ: BAY LƯỢN TRÊN KHÔNG TRUNG (vỗ cánh số 8 mở rộng đập xuống / thu gập kéo lên + thu 4 chân gọn uy phong!)
	var is_dragon := (style == "dragon")
	var dur := 0.94 if is_dragon else 0.78
	var hover_h := 0.82 if is_dragon else 0.70

	for step in range(17):
		var frac := float(step) / 16.0
		var t := frac * dur
		var ph := frac * TAU
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		var w_amp := 0.86 if is_dragon else 1.0
		var w8 := _eval_wing_figure8(ph, w_amp)
		_set_wings_pose(rot, wl, wr,
			8.0 + float(w8["inner_up"]),
			float(w8["mid_up"]),
			float(w8["tip_up"]),
			float(w8["inner_back"]),
			float(w8["mid_back"]),
			float(w8["twist_pitch"])
		)

		# Thân nhấp nhô theo lực đẩy Newton khi đập cánh xuống -> thân bồng lên!
		var lift_wave: float = float(w8["lift_wave"])
		var lift_y := hover_h + lift_wave * 0.16
		pos[root] = Vector3(0.0, lift_y, cos(ph) * 0.045)
		rot[root] = Vector3((-6.0 if is_dragon else -4.0) - lift_wave * 5.5, 0.0, 0.0)

		var sp_pitch := -lift_wave * (14.0 if is_dragon else 9.0)
		var sp_yaw := sin(ph) * (9.0 if is_dragon else 3.0)
		_set_chain_angles(rot, spine, Vector3(sp_pitch, sp_yaw, 0.0))
		_set_chain_angles(rot, head, Vector3((-12.0 if is_dragon else -8.0) - sp_pitch * 0.65, -sp_yaw * 0.6, 0.0))
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(8.0 + maxf(0.0, lift_wave) * 8.0, 0.0, 0.0)

		var leg_sway := lift_wave * 5.0
		_set_front_leg(rot, flm, 22.0 + leg_sway, 40.0, 56.0, 16.0)
		_set_front_leg(rot, frm, 22.0 + leg_sway, 40.0, 56.0, 16.0)
		_set_back_leg(rot, blm, 34.0 - leg_sway, 44.0, 42.0, 18.0)
		_set_back_leg(rot, brm, 34.0 - leg_sway, 44.0, 42.0, 18.0)

		_set_tail_wave(rot, tail, 6.0 + sin(ph - 0.8) * 18.0, cos(ph) * (16.0 if is_dragon else 8.0), -6.0 + sin(ph - 1.6) * 22.0, cos(ph + 1.1) * (20.0 if is_dragon else 10.0))

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

# ==============================================================================
# HOẠT ẢNH NHẢY VỌT ("jump") CHO THÚ CƯỠI & QUÁI 4 CHÂN
# ==============================================================================
static func _build_quad_jump(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var is_heavy := style in ["heavy", "horned"]
	var jump_peak := 0.36 if is_heavy else 0.50
	var kfs: Array = []

	var make_kf := func(t: float, r_pos: Vector3, r_rot: Vector3, sp: Vector3, hd: Vector3, jw: float,
		fl_a: Array, fr_a: Array, bl_a: Array, br_a: Array, t_p: float, w_cfg: Array) -> Dictionary:
		var rot: Dictionary = {}
		rot[root] = r_rot
		_set_chain_angles(rot, spine, sp)
		_set_chain_angles(rot, head, hd)
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(jw, 0.0, 0.0)
		_set_front_leg(rot, flm, fl_a[0], fl_a[1], fl_a[2], fl_a[3])
		_set_front_leg(rot, frm, fr_a[0], fr_a[1], fr_a[2], fr_a[3])
		_set_back_leg(rot, blm, bl_a[0], bl_a[1], bl_a[2], bl_a[3])
		_set_back_leg(rot, brm, br_a[0], br_a[1], br_a[2], br_a[3])
		_set_tail_wave(rot, tail, t_p, 0.0, -t_p * 0.5, 0.0)
		if not wl.is_empty():
			_set_wings_pose(rot, wl, wr, w_cfg[0], w_cfg[1], w_cfg[2], w_cfg[3], w_cfg[4], w_cfg[5])
		return {"t": t, "rot": rot, "pos": {root: r_pos}}

	# 1. Chuẩn bị -> 2. Nhún gối lấy đà -> 3. Bật phóng lên đỉnh -> 4. Vươn chân tiếp đất -> 5. Hấp thụ xung lực -> 6. Đứng thẳng
	kfs.append(make_kf.call(0.00, Vector3.ZERO,                    Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,     2.0,  [0,0,0,0],      [0,0,0,0],      [0,0,0,0],      [0,0,0,0],      4.0,  [12,-12,-8,20,12,-6]))
	kfs.append(make_kf.call(0.13, Vector3(0, -0.11, -0.06),      Vector3(8,0,0),   Vector3(12,0,0), Vector3(-10,0,0), 6.0,  [12,24,18,0],   [12,24,18,0],   [-22,34,32,0],  [-22,34,32,0],  12.0, [36,14,8,20,10,-12]))
	kfs.append(make_kf.call(0.32, Vector3(0, jump_peak, 0.06),   Vector3(-18,0,0), Vector3(-14,0,0),Vector3(10,0,0),  12.0, [-36,42,58,14], [-30,46,62,14], [34,26,24,16],  [30,26,24,16],  18.0, [-20,-16,-12,-10,-6,14]))
	kfs.append(make_kf.call(0.50, Vector3(0, jump_peak * 0.42, 0.04), Vector3(11,0,0), Vector3(10,0,0), Vector3(-8,0,0), 8.0, [-28,16,14,0], [-24,18,16,0], [-14,30,28,10], [-14,30,28,10], -10.0, [24,8,4,10,6,-8]))
	kfs.append(make_kf.call(0.62, Vector3(0, -0.09, 0.0),        Vector3(4,0,0),   Vector3(8,0,0),  Vector3(-4,0,0),  4.0,  [6,22,16,0],    [6,22,16,0],    [-16,28,26,0],  [-16,28,26,0],  8.0,  [6,-10,-6,16,10,-4]))
	kfs.append(make_kf.call(0.76, Vector3.ZERO,                    Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,     2.0,  [0,0,0,0],      [0,0,0,0],      [0,0,0,0],      [0,0,0,0],      4.0,  [12,-12,-8,20,12,-6]))

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.76, Animation.LOOP_NONE, kfs)

static func _build_quad_attack(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	# fl_a/fr_a = [shoulder, elbow_flex, wrist_tuck, paw]
	# bl_a/br_a = [hip, knee_flex, hock_flex, paw]
	var make_kf := func(t: float, r_pos: Vector3, r_rot: Vector3, sp: Vector3, hd: Vector3, jw: float,
		fl_a: Array, fr_a: Array, bl_a: Array, br_a: Array, t_p: float, t_y: float, w_cfg: Array) -> Dictionary:
		var rot: Dictionary = {}
		rot[root] = r_rot
		_set_chain_angles(rot, spine, sp)
		_set_chain_angles(rot, head, hd)
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(jw, 0.0, 0.0)
		_set_front_leg(rot, flm, fl_a[0], fl_a[1], fl_a[2], fl_a[3])
		_set_front_leg(rot, frm, fr_a[0], fr_a[1], fr_a[2], fr_a[3])
		_set_back_leg(rot, blm, bl_a[0], bl_a[1], bl_a[2], bl_a[3])
		_set_back_leg(rot, brm, br_a[0], br_a[1], br_a[2], br_a[3])
		_set_tail_wave(rot, tail, t_p, t_y, -t_p * 0.5, t_y * 1.2)
		if not wl.is_empty() and w_cfg.size() >= 5:
			_set_wings_pose(rot, wl, wr, w_cfg[0], w_cfg[1], w_cfg[2], w_cfg[3], w_cfg[4], w_cfg[5] if w_cfg.size() > 5 else 0.0)
		return {"t": t, "rot": rot, "pos": {root: r_pos}}

	if style == "horned":
		kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		kfs.append(make_kf.call(0.22, Vector3(0, -0.10, -0.14), Vector3(8, 0, 0), Vector3(14, -8, 0), Vector3(30, -10, 0), 8.0, [14,18,12,0], [10,14,10,0], [-18,26,24,0], [-18,26,24,0], 10, 14, []))
		kfs.append(make_kf.call(0.42, Vector3(0, 0.08, 0.28), Vector3(-12, 6, 0), Vector3(-22, 12, 0), Vector3(-28, 16, 0), 22.0, [-36,16,20,0], [-20,12,14,0], [32,8,8,0], [28,8,8,0], 20, -20, []))
		kfs.append(make_kf.call(0.62, Vector3(0, 0.02, 0.16), Vector3(-4, 4, 0), Vector3(-8, 6, 0), Vector3(-12, 8, 0), 10.0, [-14,10,8,0], [-10,8,6,0], [14,10,10,0], [12,10,10,0], 12, -8, []))
		kfs.append(make_kf.call(0.88, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.88, Animation.LOOP_NONE, kfs)

	if style == "heavy":
		kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		kfs.append(make_kf.call(0.26, Vector3(0, 0.16, -0.10), Vector3(-24, -10, 0), Vector3(-16, -10, 0), Vector3(-6, 10, 0), 24.0, [-44,32,26,0], [-28,24,18,0], [-22,30,28,0], [-18,26,24,0], 12, 14, []))
		kfs.append(make_kf.call(0.48, Vector3(0, -0.06, 0.24), Vector3(12, 14, 0), Vector3(18, 14, 0), Vector3(12, -8, 0), 30.0, [-60,12,8,14], [14,18,12,0], [28,12,10,0], [24,12,10,0], 18, -18, []))
		kfs.append(make_kf.call(0.70, Vector3(0, -0.04, 0.10), Vector3(6, 4, 0), Vector3(8, 4, 0), Vector3(4, 0, 0), 10.0, [-12,12,8,0], [6,10,6,0], [10,12,10,0], [10,12,10,0], 10, -6, []))
		kfs.append(make_kf.call(0.95, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.95, Animation.LOOP_NONE, kfs)

	if style == "canine" or style == "reptile":
		kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		kfs.append(make_kf.call(0.18, Vector3(0, -0.14, -0.16), Vector3(8, 0, 0), Vector3(12, 0, 0), Vector3(-16, 0, 0), 34.0, [14,24,16,0], [14,24,16,0], [-24,36,34,0], [-24,36,34,0], 18, 16, []))
		kfs.append(make_kf.call(0.36, Vector3(0, 0.08, 0.34), Vector3(-10, 0, 0), Vector3(-14, 6, 0), Vector3(12, -6, 0), 38.0, [-48,14,18,10], [-38,18,20,10], [38,10,10,0], [38,10,10,0], 14, -22, []))
		kfs.append(make_kf.call(0.50, Vector3(0, 0.00, 0.24), Vector3(4, 0, 0), Vector3(8, -6, 0), Vector3(16, 8, 0), 2.0, [-16,14,10,0], [-16,14,10,0], [18,16,14,0], [18,16,14,0], 10, 12, []))
		kfs.append(make_kf.call(0.78, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.78, Animation.LOOP_NONE, kfs)

	# Feline / Regal / Winged Beast: Nhún co chân chuẩn sinh học → Bật vồ tát móng vuốt!
	kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, [12,-12,-8,20,12,-6]))
	kfs.append(make_kf.call(0.20, Vector3(0, -0.14, -0.16), Vector3(10, 0, 0), Vector3(14, 0, 0), Vector3(-16, 0, 0), 24.0, [16,26,18,0], [14,22,16,0], [-24,38,36,0], [-24,38,36,0], 20, 16, [42,18,10,26,12,-16]))
	kfs.append(make_kf.call(0.40, Vector3(0, 0.16, 0.26), Vector3(-18, 8, 0), Vector3(-20, 10, 0), Vector3(-10, -8, 0), 36.0, [-66,18,22,16], [-38,24,28,12], [40,12,12,0], [36,12,12,0], 16, -24, [-16,-16,-12,-16,-8,14]))
	kfs.append(make_kf.call(0.58, Vector3(0, -0.05, 0.14), Vector3(6, -4, 0), Vector3(10, -4, 0), Vector3(10, 4, 0), 8.0, [-12,16,10,0], [-18,20,12,0], [14,20,18,0], [14,20,18,0], 10, 10, [-2,-12,-8,8,6,4]))
	kfs.append(make_kf.call(0.86, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, [12,-12,-8,20,12,-6]))
	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.86, Animation.LOOP_NONE, kfs)

static func _build_quad_skill(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var make_kf := func(t: float, r_pos: Vector3, r_rot: Vector3, sp: Vector3, hd: Vector3, jw: float,
		fl_a: Array, fr_a: Array, bl_a: Array, br_a: Array, t_p: float, t_y: float, w_cfg: Array) -> Dictionary:
		var rot: Dictionary = {}
		rot[root] = r_rot
		_set_chain_angles(rot, spine, sp)
		_set_chain_angles(rot, head, hd)
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(jw, 0.0, 0.0)
		_set_front_leg(rot, flm, fl_a[0], fl_a[1], fl_a[2], fl_a[3])
		_set_front_leg(rot, frm, fr_a[0], fr_a[1], fr_a[2], fr_a[3])
		_set_back_leg(rot, blm, bl_a[0], bl_a[1], bl_a[2], bl_a[3])
		_set_back_leg(rot, brm, br_a[0], br_a[1], br_a[2], br_a[3])
		_set_tail_wave(rot, tail, t_p, t_y, -t_p * 0.4, t_y * 1.2)
		if not wl.is_empty() and w_cfg.size() >= 5:
			_set_wings_pose(rot, wl, wr, w_cfg[0], w_cfg[1], w_cfg[2], w_cfg[3], w_cfg[4], w_cfg[5] if w_cfg.size() > 5 else 0.0)
		return {"t": t, "rot": rot, "pos": {root: r_pos}}

	if style == "canine":
		kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		kfs.append(make_kf.call(0.26, Vector3(0, -0.06, -0.06), Vector3(-6, 0, 0), Vector3(-12, 0, 0), Vector3(-16, 0, 0), 10.0, [-6,10,6,0], [-6,10,6,0], [-16,22,20,0], [-16,22,20,0], -8, 10, []))
		kfs.append(make_kf.call(0.55, Vector3(0, 0.06, 0.0), Vector3(-14, 0, 0), Vector3(-22, 0, 0), Vector3(-44, 0, 0), 34.0, [-10,6,4,0], [-10,6,4,0], [-20,24,22,0], [-20,24,22,0], 18, -14, []))
		kfs.append(make_kf.call(0.95, Vector3(0, 0.08, 0.0), Vector3(-16, 0, 0), Vector3(-24, 0, 0), Vector3(-48, 4, 0), 38.0, [-10,6,4,0], [-10,6,4,0], [-22,26,24,0], [-22,26,24,0], 22, 16, []))
		kfs.append(make_kf.call(1.30, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.30, Animation.LOOP_NONE, kfs)

	if style == "heavy":
		kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		kfs.append(make_kf.call(0.32, Vector3(0, 0.24, -0.10), Vector3(-32, 0, 0), Vector3(-20, 0, 0), Vector3(-18, 0, 0), 34.0, [-48,34,26,0], [-48,34,26,0], [-28,36,34,0], [-28,36,34,0], 14, 10, []))
		kfs.append(make_kf.call(0.58, Vector3(0, 0.28, -0.08), Vector3(-36, 0, 0), Vector3(-22, 0, 0), Vector3(-24, 0, 0), 38.0, [-56,28,22,0], [-56,28,22,0], [-30,38,36,0], [-30,38,36,0], 16, -12, []))
		kfs.append(make_kf.call(0.80, Vector3(0, -0.14, 0.22), Vector3(16, 0, 0), Vector3(22, 0, 0), Vector3(18, 0, 0), 16.0, [10,24,14,0], [10,24,14,0], [-18,22,20,0], [-18,22,20,0], 18, 0, []))
		kfs.append(make_kf.call(1.22, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.22, Animation.LOOP_NONE, kfs)

	if style == "horned":
		kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		kfs.append(make_kf.call(0.24, Vector3(0, -0.08, -0.10), Vector3(8, 0, 0), Vector3(14, 0, 0), Vector3(28, -14, 0), 10.0, [-26,28,44,0], [8,12,8,0], [-16,20,18,0], [-16,20,18,0], 14, 18, []))
		kfs.append(make_kf.call(0.44, Vector3(0, -0.12, -0.14), Vector3(10, 0, 0), Vector3(16, -12, 0), Vector3(32, -20, 0), 16.0, [12,14,10,0], [10,12,8,0], [-22,28,26,0], [-22,28,26,0], 18, -18, []))
		kfs.append(make_kf.call(0.72, Vector3(0, 0.10, 0.34), Vector3(-14, 12, 0), Vector3(-20, 18, 0), Vector3(-30, 26, 0), 28.0, [-38,16,20,0], [-28,16,18,0], [34,12,10,0], [30,12,10,0], 24, 24, []))
		kfs.append(make_kf.call(1.16, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, []))
		return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.16, Animation.LOOP_NONE, kfs)

	# Hổ Khiếu / Long Ngâm / Thần Thú Uy Áp
	kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, [12,-12,-8,20,12,-6]))
	kfs.append(make_kf.call(0.24, Vector3(0, -0.12, -0.10), Vector3(8, 0, 0), Vector3(14, 0, 0), Vector3(12, 0, 0), 12.0, [12,20,12,0], [12,20,12,0], [-20,28,26,0], [-20,28,26,0], 12, 16, [-10,-16,-10,32,16,8]))
	kfs.append(make_kf.call(0.50, Vector3(0, 0.14, 0.06), Vector3(-18, 0, 0), Vector3(-24, 0, 0), Vector3(-28, 0, 0), 42.0, [-28,18,22,0], [-28,18,22,0], [-20,24,22,0], [-20,24,22,0], 26, -24, [48,22,14,-12,-8,-18]))
	kfs.append(make_kf.call(0.76, Vector3(0, 0.12, 0.08), Vector3(-16, 4, 0), Vector3(-20, -6, 0), Vector3(-24, 10, 0), 44.0, [-24,16,18,0], [-24,16,18,0], [-18,22,20,0], [-18,22,20,0], 24, 24, [-12,-12,-10,-22,-10,16]))
	kfs.append(make_kf.call(1.02, Vector3(0, 0.05, 0.02), Vector3(-8, -3, 0), Vector3(-10, 4, 0), Vector3(-12, -6, 0), 26.0, [-10,10,10,0], [-10,10,10,0], [-10,14,14,0], [-10,14,14,0], 14, -14, [32,12,6,4,4,-12]))
	kfs.append(make_kf.call(1.30, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, [0,0,0,0], [0,0,0,0], [0,0,0,0], [0,0,0,0], 4, 0, [12,-12,-8,20,12,-6]))
	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.30, Animation.LOOP_NONE, kfs)

static func _build_quad_hit(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, _style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var pts := [
		[0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, [12,-12,-8,20,12,-6]],
		[0.12, Vector3(0, -0.09, -0.18), Vector3(-14, 8, -8), Vector3(14, -14, 0), Vector3(-20, 18, 0), 26.0, 18.0, [40,16,8,-8,-6,-16]],
		[0.26, Vector3(0, -0.04, -0.10), Vector3(-6, 4, -4), Vector3(8, -8, 0), Vector3(-10, 10, 0), 14.0, 10.0, [22,4,0,8,4,-8]],
		[0.44, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, [12,-12,-8,20,12,-6]],
	]
	for p in pts:
		var rot: Dictionary = {}
		rot[root] = p[2]
		_set_chain_angles(rot, spine, p[3])
		_set_chain_angles(rot, head, p[4])
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(p[5], 0.0, 0.0)
		var f: float = p[6]
		_set_front_leg(rot, flm, -f * 0.8, f * 1.1, f * 1.2)
		_set_front_leg(rot, frm, f * 0.5, f * 0.8, f * 0.8)
		_set_back_leg(rot, blm, -f * 0.7, f * 1.2, f * 1.1)
		_set_back_leg(rot, brm, -f * 0.7, f * 1.2, f * 1.1)
		_set_tail_wave(rot, tail, -f * 0.6, f * 1.1, -f * 0.4, f * 1.4)
		if not wl.is_empty():
			var w: Array = p[7]
			_set_wings_pose(rot, wl, wr, w[0], w[1], w[2], w[3], w[4], w[5])
		kfs.append({"t": p[0], "rot": rot, "pos": {root: p[1]}})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.44, Animation.LOOP_NONE, kfs)

static func _build_quad_dead(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, _style: String) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var flm: Dictionary = rig["fl_map"]
	var frm: Dictionary = rig["fr_map"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var py: float = rig.get("pelvis_y", 1.0)
	var drop_mid := -py * 0.25
	var drop_end := -maxf(0.35, py * 0.64)

	var kfs: Array = []
	var make_kf := func(t: float, r_pos: Vector3, r_rot: Vector3, sp: Vector3, hd: Vector3, jw: float,
		leg_bend: float, leg_splay: float, t_p: float, t_y: float, w_cfg: Array) -> Dictionary:
		var rot: Dictionary = {}
		rot[root] = r_rot
		_set_chain_angles(rot, spine, sp)
		_set_chain_angles(rot, head, hd)
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(jw, 0.0, 0.0)
		_set_front_leg(rot, flm, -leg_bend * 0.4, leg_bend * 0.85, leg_bend * 0.75, 14.0, leg_splay)
		_set_front_leg(rot, frm, -leg_bend * 0.3, leg_bend * 0.70, leg_bend * 0.65, 10.0, -leg_splay * 0.6)
		_set_back_leg(rot, blm, -leg_bend * 0.3, leg_bend * 0.90, leg_bend * 0.75, 12.0, leg_splay)
		_set_back_leg(rot, brm, -leg_bend * 0.2, leg_bend * 0.75, leg_bend * 0.65, 10.0, -leg_splay * 0.6)
		_set_tail_wave(rot, tail, t_p, t_y, t_p * 0.6, t_y * 1.2)
		if not wl.is_empty():
			_set_wings_pose(rot, wl, wr, w_cfg[0], w_cfg[1], w_cfg[2], w_cfg[3], w_cfg[4], w_cfg[5])
		return {"t": t, "rot": rot, "pos": {root: r_pos}}

	kfs.append(make_kf.call(0.00, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, 4.0, 0.0, [12,-12,-8,20,12,-6]))
	kfs.append(make_kf.call(0.24, Vector3(0, -0.06, -0.10), Vector3(-12, 0, 12), Vector3(-10, -8, 0), Vector3(-16, 10, 0), 28.0, 22.0, 6.0, 12.0, 14.0, [34,12,6,14,8,-12]))
	kfs.append(make_kf.call(0.54, Vector3(0, drop_mid, -0.06), Vector3(8, 0, 48), Vector3(10, 12, 0), Vector3(14, 12, 10), 22.0, 36.0, 14.0, -10.0, 20.0, [-14,-20,-16,32,20,10]))
	kfs.append(make_kf.call(0.84, Vector3(0, drop_end, 0.0), Vector3(6, 0, 82), Vector3(12, 16, 0), Vector3(20, 14, 16), 14.0, 44.0, 18.0, -16.0, 26.0, [-30,-28,-20,48,26,12]))
	kfs.append(make_kf.call(1.06, Vector3(0, drop_end - 0.03, 0.0), Vector3(5, 0, 86), Vector3(10, 18, 0), Vector3(22, 16, 18), 10.0, 46.0, 20.0, -18.0, 28.0, [-34,-30,-22,52,28,14]))

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.06, Animation.LOOP_NONE, kfs)

# ==============================================================================
# PHẦN B: 8 HOẠT ẢNH RIÊNG CHO LINH ĐIỂU 2 CHÂN CÓ CÁNH (CHU TƯỚC / PHƯỢNG HOÀNG)
# ==============================================================================

static func _build_bird_idle(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var dur := 2.4
	var kfs: Array = []
	for step in range(9):
		var frac := float(step) / 8.0
		var t := frac * dur
		var ang := frac * TAU
		var s := sin(ang)
		var c := cos(ang)
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		pos[root] = Vector3(0.0, s * 0.024, 0.0)
		rot[root] = Vector3(s * 2.0, 0.0, c * 1.0)
		_set_chain_angles(rot, spine, Vector3(-s * 5.0, 0.0, 0.0))
		_set_chain_angles(rot, head, Vector3(-4.0 + s * 6.0, sin(ang) * 10.0, cos(ang) * 3.0))
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(2.0 + maxf(0.0, s) * 5.0, 0.0, 0.0)

		_set_tail_wave(rot, tail, 6.0 + s * 8.0, c * 6.0, 4.0 + c * 8.0, s * 8.0)

		var k := maxf(0.0, -s) * 4.5
		_set_back_leg(rot, blm, -k * 0.6, k * 1.2, k * 1.2)
		_set_back_leg(rot, brm, -k * 0.6, k * 1.2, k * 1.2)

		_set_wings_pose(rot, wl, wr, -8.0 + s * 10.0, -14.0 + c * 8.0, -10.0 - s * 6.0, 26.0 + s * 4.0, 14.0, -6.0)

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

static func _build_bird_walk(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var dur := 0.96
	var kfs: Array = []
	for step in range(17):
		var frac := float(step) / 16.0
		var t := frac * dur
		var ph := frac * TAU
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		# Chu kỳ bước 2 chân chim bất đối xứng 62% chạm đất / 38% nhấc bước
		_eval_back_gait(rot, blm, ph, 26.0, 1.08, 0.0, 0.62)
		_eval_back_gait(rot, brm, ph + PI, 26.0, 1.08, 0.0, 0.62)

		# Chuyển trọng tâm sang chân đang trụ (cos(ph) > 0 lúc ph≈0 khi chân Trái chống đất) + đầu gật ổn định tầm nhìn
		var weight_x := cos(ph) * 0.036
		pos[root] = Vector3(weight_x, absf(sin(ph)) * 0.036 - 0.012, 0.0)
		rot[root] = Vector3(5.0 + sin(ph * 2.0) * 2.8, sin(ph) * 5.5, -cos(ph) * 4.5)
		_set_chain_angles(rot, spine, Vector3(-4.0 - sin(ph * 2.0) * 3.5, -sin(ph) * 4.0, 0.0))
		# Head-bob đặc trưng của loài chim (giật tiến tới khi nhấc chân, giữ ổn định khi trụ)
		var head_bob := maxf(0.0, sin(ph * 2.0)) * 13.0 - 4.0
		_set_chain_angles(rot, head, Vector3(head_bob, -sin(ph) * 5.0, 0.0))
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(2.0, 0.0, 0.0)

		_set_tail_wave(rot, tail, 8.0 + sin(ph * 2.0) * 8.0, -sin(ph) * 10.0, 4.0, -sin(ph) * 12.0)
		_set_wings_pose(rot, wl, wr, -6.0 + sin(ph * 2.0) * 9.0, -14.0 + cos(ph * 2.0) * 6.0, -10.0, 28.0, 14.0, -4.0)

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

static func _build_bird_fly(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary, base_height: float = 0.68) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var dur := 0.74
	var kfs: Array = []
	for step in range(17):
		var frac := float(step) / 16.0
		var t := frac * dur
		var ph := frac * TAU
		var rot: Dictionary = {}
		var pos: Dictionary = {}

		var w8 := _eval_wing_figure8(ph, 1.0)
		_set_wings_pose(rot, wl, wr,
			4.0 + float(w8["inner_up"]),
			float(w8["mid_up"]),
			float(w8["tip_up"]),
			float(w8["inner_back"]),
			float(w8["mid_back"]),
			float(w8["twist_pitch"])
		)

		var lift_wave: float = float(w8["lift_wave"])
		var lift_y := base_height + lift_wave * 0.14
		pos[root] = Vector3(0.0, lift_y, cos(ph) * 0.04)
		rot[root] = Vector3(22.0 - lift_wave * 5.5, 0.0, 0.0)

		_set_chain_angles(rot, spine, Vector3(-10.0 + lift_wave * 3.5, 0.0, 0.0))
		_set_chain_angles(rot, head, Vector3(-14.0 - lift_wave * 4.5, 0.0, 0.0))
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(6.0, 0.0, 0.0)

		# Thu gọn 2 chân chim đúng giải phẫu (gối gập sau +, hock gập trước -)
		_set_back_leg(rot, blm, 34.0 + lift_wave * 4.0, 44.0, 40.0, 22.0)
		_set_back_leg(rot, brm, 34.0 + lift_wave * 4.0, 44.0, 40.0, 22.0)

		_set_tail_wave(rot, tail, 14.0 - lift_wave * 12.0, 0.0, 10.0 - lift_wave * 16.0, 0.0)

		kfs.append({"t": t, "rot": rot, "pos": pos})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, dur, Animation.LOOP_LINEAR, kfs)

static func _build_bird_jump(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var data := [
		[0.00, Vector3.ZERO,          Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,    2.0, [0,0,0,0],      [-8,-14,-10,26,14,-6]],
		[0.14, Vector3(0,-0.09,0.0),  Vector3(8,0,0),   Vector3(10,0,0), Vector3(-8,0,0), 4.0, [-18,32,28,0],  [-20,-18,-12,32,16,8]],
		[0.34, Vector3(0, 0.50,0.04), Vector3(-10,0,0), Vector3(-10,0,0),Vector3(6,0,0),  8.0, [26,38,34,16],  [48,24,14,-8,-4,-16]],
		[0.54, Vector3(0, 0.16,0.02), Vector3(6,0,0),   Vector3(6,0,0),  Vector3(-4,0,0), 4.0, [-14,24,20,6],  [-14,-16,-10,16,8,8]],
		[0.72, Vector3.ZERO,          Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,    2.0, [0,0,0,0],      [-8,-14,-10,26,14,-6]],
	]
	for d in data:
		var rot: Dictionary = {}
		rot[root] = d[2]
		_set_chain_angles(rot, spine, d[3])
		_set_chain_angles(rot, head, d[4])
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(d[5], 0.0, 0.0)
		var l: Array = d[6]
		_set_back_leg(rot, blm, l[0], l[1], l[2], l[3])
		_set_back_leg(rot, brm, l[0], l[1], l[2], l[3])
		_set_tail_wave(rot, tail, 10.0, 0.0, 8.0, 0.0)
		var w: Array = d[7]
		_set_wings_pose(rot, wl, wr, w[0], w[1], w[2], w[3], w[4], w[5])
		kfs.append({"t": d[0], "rot": rot, "pos": {root: d[1]}})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.72, Animation.LOOP_NONE, kfs)

static func _build_bird_attack(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var data := [
		[0.00, Vector3.ZERO,           Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,     2.0,  [0,0,0,0],      [-8,-14,-10,26,14,-6]],
		[0.20, Vector3(0, 0.34,-0.16), Vector3(-12,0,0), Vector3(-14,0,0),Vector3(-18,0,0), 18.0, [24,38,34,10],  [48,26,14,18,10,-16]],
		[0.42, Vector3(0, 0.20, 0.34), Vector3(24,0,0),  Vector3(18,0,0), Vector3(26,0,0),  32.0, [-42,16,22,16], [-34,-24,-18,-22,-10,20]],
		[0.62, Vector3(0, 0.14, 0.14), Vector3(8,0,0),   Vector3(6,0,0),  Vector3(8,0,0),   10.0, [-14,18,16,0],  [22,10,4,12,6,-10]],
		[0.86, Vector3.ZERO,           Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,     2.0,  [0,0,0,0],      [-8,-14,-10,26,14,-6]],
	]
	for d in data:
		var rot: Dictionary = {}
		rot[root] = d[2]
		_set_chain_angles(rot, spine, d[3])
		_set_chain_angles(rot, head, d[4])
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(d[5], 0.0, 0.0)
		var l: Array = d[6]
		_set_back_leg(rot, blm, l[0], l[1], l[2], l[3])
		_set_back_leg(rot, brm, l[0], l[1], l[2], l[3])
		_set_tail_wave(rot, tail, 14.0, 0.0, 12.0, 0.0)
		var w: Array = d[7]
		_set_wings_pose(rot, wl, wr, w[0], w[1], w[2], w[3], w[4], w[5])
		kfs.append({"t": d[0], "rot": rot, "pos": {root: d[1]}})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.86, Animation.LOOP_NONE, kfs)

static func _build_bird_skill(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var data := [
		[0.00, Vector3.ZERO,          Vector3(0,0,0),   Vector3.ZERO,     Vector3.ZERO,     2.0,  [0,0,0,0],      [-8,-14,-10,26,14,-6]],
		[0.22, Vector3(0,-0.08, 0.0), Vector3(10,0,0),  Vector3(12,0,0),  Vector3(10,0,0),  8.0,  [-16,28,26,0],  [-24,-22,-16,38,18,10]],
		[0.48, Vector3(0, 0.62, 0.0), Vector3(-14,0,0), Vector3(-18,0,0), Vector3(-28,0,0), 34.0, [30,38,34,16],  [54,30,18,-10,-6,-20]],
		[0.72, Vector3(0, 0.56, 0.10),Vector3(4,0,0),   Vector3(-12,0,0), Vector3(-24,0,0), 38.0, [26,34,30,14],  [-36,-24,-16,-24,-12,22]],
		[0.98, Vector3(0, 0.44, 0.0), Vector3(-8,0,0),  Vector3(-14,0,0), Vector3(-18,0,0), 26.0, [20,28,24,10],  [44,22,12,0,0,-16]],
		[1.22, Vector3(0, 0.18, 0.0), Vector3(4,0,0),   Vector3(4,0,0),   Vector3(4,0,0),   8.0,  [-10,18,16,0],  [-18,-16,-10,16,8,10]],
		[1.42, Vector3.ZERO,          Vector3(0,0,0),   Vector3.ZERO,     Vector3.ZERO,     2.0,  [0,0,0,0],      [-8,-14,-10,26,14,-6]],
	]
	for d in data:
		var rot: Dictionary = {}
		rot[root] = d[2]
		_set_chain_angles(rot, spine, d[3])
		_set_chain_angles(rot, head, d[4])
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(d[5], 0.0, 0.0)
		var l: Array = d[6]
		_set_back_leg(rot, blm, l[0], l[1], l[2], l[3])
		_set_back_leg(rot, brm, l[0], l[1], l[2], l[3])
		_set_tail_wave(rot, tail, 18.0, 0.0, 14.0, 0.0)
		var w: Array = d[7]
		_set_wings_pose(rot, wl, wr, w[0], w[1], w[2], w[3], w[4], w[5])
		kfs.append({"t": d[0], "rot": rot, "pos": {root: d[1]}})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.42, Animation.LOOP_NONE, kfs)

static func _build_bird_hit(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var pts := [
		[0.00, Vector3.ZERO,           Vector3.ZERO,       Vector3.ZERO,     Vector3.ZERO,     2.0,  [-8,-14,-10,26,14,-6]],
		[0.12, Vector3(0, 0.06,-0.18), Vector3(-18,10,-8), Vector3(-14,0,0), Vector3(-22,16,0),26.0, [44,18,12,-8,-4,-16]],
		[0.28, Vector3(0, 0.02,-0.08), Vector3(-8,4,-4),   Vector3(-6,0,0),  Vector3(-10,8,0), 12.0, [18,4,0,10,6,-8]],
		[0.46, Vector3.ZERO,           Vector3.ZERO,       Vector3.ZERO,     Vector3.ZERO,     2.0,  [-8,-14,-10,26,14,-6]],
	]
	for p in pts:
		var rot: Dictionary = {}
		rot[root] = p[2]
		_set_chain_angles(rot, spine, p[3])
		_set_chain_angles(rot, head, p[4])
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(p[5], 0.0, 0.0)
		var f := 1.0 if (p[0] > 0.05 and p[0] < 0.35) else 0.0
		_set_back_leg(rot, blm, -12.0 * f, 20.0 * f, 18.0 * f)
		_set_back_leg(rot, brm, -10.0 * f, 16.0 * f, 14.0 * f)
		_set_tail_wave(rot, tail, -10.0 if f > 0.0 else 6.0, 12.0 * f, -8.0 * f, 14.0 * f)
		var w: Array = p[6]
		_set_wings_pose(rot, wl, wr, w[0], w[1], w[2], w[3], w[4], w[5])
		kfs.append({"t": p[0], "rot": rot, "pos": {root: p[1]}})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 0.46, Animation.LOOP_NONE, kfs)

static func _build_bird_dead(skel_path: String, rig: Dictionary, rest_q: Dictionary, parent_rest_q: Dictionary, rest_pos: Dictionary) -> Animation:
	var root: String = rig["root"]
	var spine: Array = rig["spine"]
	var head: Array = rig["neck_head"]
	var jaw: Array = rig["jaw"]
	var tail: Array = rig["tail"]
	var blm: Dictionary = rig["bl_map"]
	var brm: Dictionary = rig["br_map"]
	var wl: Array = rig["wing_l"]
	var wr: Array = rig["wing_r"]

	var kfs: Array = []
	var pts := [
		[0.00, Vector3.ZERO,          Vector3(0,0,0),   Vector3.ZERO,    Vector3.ZERO,     2.0,  [0,0,0],    [-8,-14,-10,26,14,-6]],
		[0.24, Vector3(0, 0.14,-0.08),Vector3(-16,0,8), Vector3(-10,0,0),Vector3(-18,8,0), 22.0, [18,28,24], [38,16,10,8,4,-12]],
		[0.56, Vector3(0,-0.28, 0.08),Vector3(38,0,18), Vector3(14,8,0), Vector3(26,10,8), 14.0, [34,42,36], [-18,-18,-14,24,12,10]],
		[0.86, Vector3(0,-0.56, 0.16),Vector3(64,0,22), Vector3(22,12,0),Vector3(38,14,12), 8.0, [44,50,42], [-34,-26,-18,32,16,14]],
		[1.06, Vector3(0,-0.60, 0.18),Vector3(68,0,24), Vector3(24,14,0),Vector3(42,14,14), 6.0, [46,52,44], [-38,-28,-20,34,18,16]],
	]
	for p in pts:
		var rot: Dictionary = {}
		rot[root] = p[2]
		_set_chain_angles(rot, spine, p[3])
		_set_chain_angles(rot, head, p[4])
		if not jaw.is_empty():
			rot[jaw[0]] = Vector3(p[5], 0.0, 0.0)
		var l: Array = p[6]
		_set_back_leg(rot, blm, l[0], l[1], l[2], 12.0)
		_set_back_leg(rot, brm, l[0] * 0.9, l[1] * 0.9, l[2] * 0.9, 10.0)
		_set_tail_wave(rot, tail, -12.0, 8.0, -8.0, 10.0)
		var w: Array = p[7]
		_set_wings_pose(rot, wl, wr, w[0], w[1], w[2], w[3], w[4], w[5])
		kfs.append({"t": p[0], "rot": rot, "pos": {root: p[1]}})

	return _build_anim(skel_path, rest_q, parent_rest_q, rest_pos, 1.06, Animation.LOOP_NONE, kfs)
