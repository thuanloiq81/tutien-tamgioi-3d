class_name PlayerStats
extends Node

var p: Node

func setup(player_ref: Node) -> void:
	p = player_ref

func _notify_player_text(msg: String, col: Color) -> void:
	if not is_instance_valid(p) or not p.has_method("show_floating_text"):
		return
	if p is Node3D:
		p.show_floating_text((p as Node3D).global_position + Vector3(0, 2.3, 0), msg, col)
	elif p is Node2D:
		p.show_floating_text((p as Node2D).global_position + Vector2(0, -155), msg, col)

# ==============================================================================
# ÁP CHẾ CẢNH GIỚI & TRẦN CHỈ SỐ VẬT PHẨM THEO GIỚI
# ==============================================================================
func get_effective_realm_index() -> int:
	if not p: return 0
	return Global.get_suppressed_realm_index(p.realm_index)

func get_effective_sub_layer() -> int:
	if not p: return 1
	if get_effective_realm_index() < p.realm_index:
		return 9
	return p.sub_layer

func get_effective_total_realm_steps() -> int:
	return (get_effective_realm_index() * 9) + (get_effective_sub_layer() - 1)

func is_realm_suppressed() -> bool:
	return not Global.active_realm_suppression.is_empty() and Global.active_realm_suppression != "none"

func set_realm_suppression(tier_name: String) -> void:
	if not p: return
	var clean = tier_name.strip_edges()
	if clean.is_empty() or clean == "none":
		Global.active_realm_suppression = ""
	else:
		Global.active_realm_suppression = clean
	p.update_canh_gioi_name()
	recalculate_stats()
	p.save_data_to_global()
	var msg = "Đã giải trừ áp chế giới!" if not is_realm_suppressed() else "Áp chế %s: Cảnh giới & trang bị hạ theo giới!" % Global.active_realm_suppression
	_notify_player_text(msg, Color(1.0, 0.85, 0.25))

func _get_class_bal() -> Dictionary:
	if not p:
		return {}
	if p.CLASS_BALANCE.has(p.selected_class):
		return p.CLASS_BALANCE[p.selected_class]
	if p.has_method("get_base_class"):
		var bc: String = str(p.call("get_base_class"))
		if p.CLASS_BALANCE.has(bc):
			return p.CLASS_BALANCE[bc]
	return p.CLASS_BALANCE.get("Kiếm Tu", {})

func _get_suppressed_gear_stat(gear: Dictionary, key: String, default_val: Variant) -> Variant:
	if gear.is_empty():
		return default_val
	var val = gear.get(key, default_val)
	if val is float:
		val = maxf(0.0, float(val))
	elif val is int:
		val = maxi(0, int(val))
	var item_scale: float = Global.get_effective_item_stat_scale(str(gear.get("quality", "Hạ phẩm")))
	var dur_scale: float = VatPham.get_durability_stat_multiplier(gear)
	var enh_scale: float = VatPham.get_enhance_stat_multiplier(gear)
	var cp_scale: float = VatPham.get_cong_phap_stat_multiplier(gear)
	var total_scale: float
	if key in ["atk_speed_bonus", "speed_bonus", "crit_chance_bonus", "crit_dmg_bonus", "armor_pierce_bonus"]:
		# Chỉ số phần trăm/tốc độ: tuân thủ độ bền + áp chế giới vực + tăng mượt từ cường hóa & tầng Công Pháp (tránh bùng nổ!)
		var bonus_growth: float = 1.0 + (enh_scale - 1.0) * 0.35 + (cp_scale - 1.0) * 0.35
		total_scale = item_scale * dur_scale * bonus_growth
		if key == "atk_speed_bonus":
			val = clampf(float(val), 0.0, 0.30)
		elif key == "speed_bonus":
			val = clampf(float(val), 0.0, 120.0)
		elif key == "crit_chance_bonus":
			val = clampf(float(val), 0.0, 0.25)
		elif key == "crit_dmg_bonus":
			val = clampf(float(val), 0.0, 1.00)
		elif key == "armor_pierce_bonus":
			val = clampf(float(val), 0.0, 0.55)
	else:
		total_scale = item_scale * dur_scale * enh_scale * cp_scale
	if absf(total_scale - 1.0) < 0.0001:
		return val
	if val is float:
		return snappedf(float(val) * total_scale, 0.005)
	if val is int:
		return int(round(float(val) * total_scale))
	return val

func _get_realm_suppressed_perm_scale() -> float:
	if not is_realm_suppressed() or not p:
		return 1.0
	var eff = get_effective_realm_index()
	if p.realm_index <= eff or p.realm_index <= 0:
		return 1.0
	return clampf(float(eff + 1) / float(p.realm_index + 1), 0.15, 1.0)

# ==============================================================================
# HỆ THỐNG CHÍ MẠNG (CRIT) & SUY YẾU CẤM HỒI MP 120s
# ==============================================================================
func apply_temp_crit_pill(crit_chance_add: float, crit_dmg_add: float, duration: float) -> void:
	if not p: return
	p.temp_pill_crit_chance = maxf(p.temp_pill_crit_chance, maxf(0.0, crit_chance_add))
	p.temp_pill_crit_dmg_bonus = maxf(p.temp_pill_crit_dmg_bonus, maxf(0.0, crit_dmg_add))
	p.temp_pill_crit_timer = maxf(p.temp_pill_crit_timer, maxf(1.0, duration))
	p.crit_weakened_timer = 0.0
	_notify_player_text("Bạo Kích Đan! +%.0f%% Chí Mạng" % (p.temp_pill_crit_chance * 100.0), Color(1.0, 0.55, 0.15))

func tick_crit_pill_and_weakness(delta: float) -> void:
	if not p: return
	if p.temp_pill_crit_timer > 0.0:
		p.temp_pill_crit_timer -= delta
		if p.temp_pill_crit_timer <= 0.0:
			p.temp_pill_crit_timer = 0.0
			p.temp_pill_crit_chance = 0.0
			p.temp_pill_crit_dmg_bonus = 0.0
			p.crit_weakened_timer = p.WEAKENED_NO_MP_DURATION
			_notify_player_text("Hết đan! Suy yếu 2 phút (Cấm hồi MP)!", Color(1.0, 0.25, 0.25))
	if p.crit_weakened_timer > 0.0:
		p.crit_weakened_timer = maxf(0.0, p.crit_weakened_timer - delta)

func is_mp_recovery_blocked() -> bool:
	if not p: return false
	return p.crit_weakened_timer > 0.0

func get_total_crit_chance() -> float:
	if not p: return 0.05
	var eff_realm = get_effective_realm_index()
	var realm_crit = (float(eff_realm + 1) / 14.0) * p.MAX_REALM_CRIT_CHANCE

	var bal = _get_class_bal()
	var gear_mult: float = float(bal.get("gear_bonus_mult", 1.0))
	var tb_mult: float = float(bal.get("tran_ban_mult", 1.0))

	var weapon_crit: float = float(_get_suppressed_gear_stat(p.equipped_phap_bao, "crit_chance_bonus", 0.0)) * gear_mult
	var array_crit: float = float(_get_suppressed_gear_stat(p.equipped_tran_ban, "crit_chance_bonus", 0.0)) * tb_mult
	var accessory_crit: float = float(_get_suppressed_gear_stat(p.equipped_phu_kien, "crit_chance_bonus", 0.0)) * gear_mult
	var cp_crit: float = float(_get_suppressed_gear_stat(p.active_cong_phap, "crit_chance_bonus", 0.0))

	var permanent_sum: float = maxf(0.0, weapon_crit) + maxf(0.0, array_crit) + maxf(0.0, accessory_crit) + maxf(0.0, cp_crit) + realm_crit
	var permanent_capped: float = minf(permanent_sum, p.MAX_PERMANENT_CRIT_CHANCE)

	var pill_bonus: float = p.temp_pill_crit_chance if p.temp_pill_crit_timer > 0.0 else 0.0
	var total_chance: float = minf(permanent_capped + maxf(0.0, pill_bonus), p.MAX_TEMP_BUFF_CRIT_CHANCE)

	var sect = _sect()
	if sect and sect.has_method("get_passive_value"):
		total_chance += float(sect.get_passive_value("crit"))

	if p.crit_weakened_timer > 0.0:
		total_chance = maxf(0.0, total_chance - 0.10)

	return clampf(total_chance, 0.0, p.MAX_TEMP_BUFF_CRIT_CHANCE)

func get_total_crit_multiplier() -> float:
	if not p: return 1.5
	var base_mult: float = 1.50
	var bal = _get_class_bal()
	var gear_mult: float = float(bal.get("gear_bonus_mult", 1.0))
	var tb_mult: float = float(bal.get("tran_ban_mult", 1.0))

	var weapon_dmg: float = float(_get_suppressed_gear_stat(p.equipped_phap_bao, "crit_dmg_bonus", 0.0)) * gear_mult
	var array_dmg: float = float(_get_suppressed_gear_stat(p.equipped_tran_ban, "crit_dmg_bonus", 0.0)) * tb_mult
	var accessory_dmg: float = float(_get_suppressed_gear_stat(p.equipped_phu_kien, "crit_dmg_bonus", 0.0)) * gear_mult
	var cp_dmg: float = float(_get_suppressed_gear_stat(p.active_cong_phap, "crit_dmg_bonus", 0.0))
	var pill_dmg: float = p.temp_pill_crit_dmg_bonus if p.temp_pill_crit_timer > 0.0 else 0.0

	var total_mult: float = base_mult + maxf(0.0, weapon_dmg) + maxf(0.0, array_dmg) + maxf(0.0, accessory_dmg) + maxf(0.0, cp_dmg) + maxf(0.0, pill_dmg)
	if p.crit_weakened_timer > 0.0:
		total_mult = maxf(1.2, total_mult - 0.35)
	return clampf(total_mult, 1.0, p.MAX_CRIT_DAMAGE_MULT)

func roll_crit_damage(raw_damage: int) -> Dictionary:
	var is_crit: bool = randf() < get_total_crit_chance()
	var final_dmg: int = max(1, int(round(float(raw_damage) * (get_total_crit_multiplier() if is_crit else 1.0))))
	return {"damage": final_dmg, "is_crit": is_crit}

# ==============================================================================
# LOGIC MỞ KHÓA VÀ TIẾN HÓA KỸ NĂNG THEO CẢNH GIỚI HIỆU LỰC
# ==============================================================================
func get_skill_unlock_realm(slot: int) -> int:
	return slot - 1

func is_skill_unlocked(slot: int) -> bool:
	if p and (p.get("test_unlock_all_skills") == true):
		return true
	return get_effective_realm_index() >= get_skill_unlock_realm(slot)

func _sect() -> Node:
	if not p: return null
	return p.get_node_or_null("/root/SectManager")

func get_skill_evolution_level(slot: int) -> int:
	var eff_realm = get_effective_realm_index()
	if not is_skill_unlocked(slot):
		return 0
	var evo: int = 0
	if eff_realm >= 11:
		evo = 2
	elif eff_realm > 3:
		var progress_steps: float = float(eff_realm - 3)
		evo = int(clamp(floor((progress_steps / 8.0) * 3.0), 0.0, 2.0))
	# Tông môn: đúng hệ sở trường được +1 cấp tiến hóa (tối đa cấp 2)
	var sect = _sect()
	if sect and p and sect.has_method("get_evo_bonus"):
		evo += int(sect.get_evo_bonus(p.selected_class))
	return mini(evo, 2)

func get_current_skill_name(slot: int) -> String:
	if not p: return "Kỹ Năng " + str(slot)
	var skill_key = "skill" + str(slot)
	if not is_skill_unlocked(slot):
		var req_realm_name = p.REALMS[get_skill_unlock_realm(slot)]
		return "[Khóa: " + req_realm_name + "]"
		
	var evo_lvl = get_skill_evolution_level(slot)
	if p.EVOLVED_SKILL_NAMES.has(p.selected_class):
		var names_list = p.EVOLVED_SKILL_NAMES[p.selected_class].get(skill_key, [])
		if names_list.size() > evo_lvl:
			return names_list[evo_lvl]
	return "Kỹ Năng " + str(slot)

func compute_evolved_skill_damage(cfg: Dictionary, slot: int) -> int:
	var base_d = cfg.get("damage", 0)
	var ratio = cfg.get("atk_ratio", 1.0)
	var evo_lvl = get_skill_evolution_level(slot)
	var evo_multiplier = 1.0 + (float(evo_lvl) * 0.35)
	var sect_mult: float = 1.0
	var sect = _sect()
	if sect and sect.has_method("get_skill_dmg_mult"):
		sect_mult = float(sect.get_skill_dmg_mult(slot))
	return int((base_d + int(get_total_atk() * ratio)) * evo_multiplier * sect_mult)

# ==============================================================================
# ĐAN DƯỢC VĨNH VIỄN & TÍNH TOÁN CHỈ SỐ
# ==============================================================================
func get_max_perm_pills_for_realm(r_idx: int = -1) -> int:
	if not p: return 3
	var target_idx = p.realm_index if r_idx < 0 else r_idx
	return 3 + (target_idx * 2)

func get_used_perm_pills_in_current_realm() -> int:
	if not p: return 0
	return int(p.perm_pills_used_by_realm.get(p.realm_index, 0))

func consume_perm_stat_pill(item_data: Dictionary, pill_mult: float = 1.0) -> bool:
	if not p: return false
	var raw_hp: int = int(item_data.get("perm_hp", 0))
	var raw_mp: int = int(item_data.get("perm_mp", 0))
	var raw_atk: int = int(item_data.get("perm_atk", 0))
	var raw_def: int = int(item_data.get("perm_def", 0))
	var raw_atk_spd: float = float(item_data.get("perm_atk_speed", 0.0))
	var raw_spd: float = float(item_data.get("perm_speed", 0.0))
	
	if raw_hp == 0 and raw_mp == 0 and raw_atk == 0 and raw_def == 0 and raw_atk_spd == 0.0 and raw_spd == 0.0:
		return false
		
	var used_now = get_used_perm_pills_in_current_realm()
	var max_allowed = get_max_perm_pills_for_realm()
	
	if used_now >= max_allowed:
		GameSFX.play("slam", -6.0)
		_notify_player_text("Đan độc bão hòa! Cảnh giới đã đạt giới hạn.", Color(1.0, 0.35, 0.25))
		return false
		
	var add_hp: int = max(1, int(round(raw_hp * pill_mult))) if raw_hp > 0 else 0
	var add_mp: int = max(1, int(round(raw_mp * pill_mult))) if raw_mp > 0 else 0
	var add_atk: int = max(1, int(round(raw_atk * pill_mult))) if raw_atk > 0 else 0
	var add_def: int = max(1, int(round(raw_def * pill_mult))) if raw_def > 0 else 0
	var add_atk_spd: float = snapped(raw_atk_spd * pill_mult, 0.01) if raw_atk_spd > 0.0 else 0.0
	var add_spd: float = snapped(raw_spd * pill_mult, 1.0) if raw_spd > 0.0 else 0.0
		
	p.perm_pills_used_by_realm[p.realm_index] = used_now + 1
	p.perm_bonus_hp += add_hp
	p.perm_bonus_mp += add_mp
	p.perm_bonus_atk += add_atk
	p.perm_bonus_def += add_def
	p.perm_bonus_atk_speed += add_atk_spd
	p.perm_bonus_speed += add_spd
	
	recalculate_stats()
	p.current_hp = min(p.MAX_HP, p.current_hp + add_hp)
	if not is_mp_recovery_blocked():
		p.current_mp = min(p.MAX_MP, p.current_mp + add_mp)
	p.update_player_overhead_ui()
	p.save_data_to_global()
	
	GameSFX.play("heal", -2.0)
	if p is Node3D:
		SkillVFX3D.spawn_explosion(p.get_parent(), (p as Node3D).global_position, Color(0.25, 1.0, 0.65), 3.0)
	_notify_player_text("Hấp thụ đan dược thành công!", Color(0.25, 1.0, 0.65))
	return true

func get_total_realm_steps() -> int:
	return get_effective_total_realm_steps()

func _get_party_stat_bonus() -> Dictionary:
	if not p: return {}
	var pm = p.get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("get_party_stat_bonus"):
		var res = pm.get_party_stat_bonus()
		if res is Dictionary:
			return res
	return {}

func recalculate_stats() -> void:
	if not p: return
	p.bonus_atk = 0
	p.bonus_max_hp = 0
	p.bonus_def = 0
	p.bonus_max_mp = 0
	p.bonus_atk_speed = 0.0
	p.bonus_speed = 0.0
	
	var bal = _get_class_bal()
	var gear_list = [p.equipped_phap_bao, p.equipped_y_phuc, p.equipped_non_mao, p.equipped_phu_kien, p.equipped_giay]
	var gear_mult = bal.get("gear_bonus_mult", 1.0)
	
	for gear in gear_list:
		if not gear.is_empty():
			p.bonus_atk += int(_get_suppressed_gear_stat(gear, "atk_bonus", 0) * gear_mult)
			p.bonus_max_hp += int(_get_suppressed_gear_stat(gear, "hp_bonus", 0) * gear_mult)
			p.bonus_def += int(_get_suppressed_gear_stat(gear, "def_bonus", 0) * gear_mult)
			p.bonus_max_mp += int(_get_suppressed_gear_stat(gear, "mp_bonus", 0) * gear_mult)
			p.bonus_atk_speed += float(_get_suppressed_gear_stat(gear, "atk_speed_bonus", 0.0)) * gear_mult
			p.bonus_speed += float(_get_suppressed_gear_stat(gear, "speed_bonus", 0.0)) * gear_mult
			
	if not p.equipped_tran_ban.is_empty():
		var tb_mult = bal.get("tran_ban_mult", 1.0)
		p.bonus_atk += int(_get_suppressed_gear_stat(p.equipped_tran_ban, "atk_bonus", 0) * tb_mult)
		p.bonus_max_hp += int(_get_suppressed_gear_stat(p.equipped_tran_ban, "hp_bonus", 0) * tb_mult)
		p.bonus_def += int(_get_suppressed_gear_stat(p.equipped_tran_ban, "def_bonus", 0) * tb_mult)
		p.bonus_max_mp += int(_get_suppressed_gear_stat(p.equipped_tran_ban, "mp_bonus", 0) * tb_mult)
		p.bonus_atk_speed += float(_get_suppressed_gear_stat(p.equipped_tran_ban, "atk_speed_bonus", 0.0)) * tb_mult
		p.bonus_speed += float(_get_suppressed_gear_stat(p.equipped_tran_ban, "speed_bonus", 0.0)) * tb_mult
		
	if not p.active_cong_phap.is_empty():
		p.bonus_atk += int(_get_suppressed_gear_stat(p.active_cong_phap, "atk_bonus", 0))
		p.bonus_max_hp += int(_get_suppressed_gear_stat(p.active_cong_phap, "hp_bonus", 0))
		p.bonus_def += int(_get_suppressed_gear_stat(p.active_cong_phap, "def_bonus", 0))
		p.bonus_max_mp += int(_get_suppressed_gear_stat(p.active_cong_phap, "mp_bonus", 0))
		p.bonus_atk_speed += float(_get_suppressed_gear_stat(p.active_cong_phap, "atk_speed_bonus", 0.0))
		p.bonus_speed += float(_get_suppressed_gear_stat(p.active_cong_phap, "speed_bonus", 0.0))

	# Cộng chỉ số từ Danh Hiệu đang đeo
	var osm = p.get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("get_equipped_title_info"):
		var t_info: Dictionary = osm.get_equipped_title_info()
		if not t_info.is_empty():
			p.bonus_atk += int(t_info.get("bonus_atk", 0))
			p.bonus_max_hp += int(t_info.get("bonus_hp", 0))
			p.bonus_def += int(t_info.get("bonus_def", 0))

	# Cộng chỉ số cơ bản từ Thú Cưỡi đang cưỡi (tuân thủ áp chế giới vực trong 12 Bí Cảnh!)
	if p.get("is_mounted_beast") == true:
		var m_id: String = str(p.get("active_mount_id"))
		if not m_id.is_empty():
			var m_lv: int = int(Global.mount_upgrade_levels.get(m_id, 1))
			var m_stats := BiCanhConfig.get_mount_stat_bonuses(m_id, m_lv, Global.active_realm_suppression)
			p.bonus_max_hp += int(m_stats.get("hp", 0))
			p.bonus_max_mp += int(m_stats.get("mp", 0))
			p.bonus_atk += int(m_stats.get("atk", 0))
			p.bonus_def += int(m_stats.get("def", 0))
			p.bonus_speed += float(m_stats.get("speed", 0.0))
	
	var eff_realm = get_effective_realm_index()
	var steps = get_effective_total_realm_steps()
	var perm_scale = _get_realm_suppressed_perm_scale()
	var realm_hp = steps * 35 + int(pow(eff_realm, 1.65) * 140)
	var realm_mp = steps * 25 + int(pow(eff_realm, 1.55) * 100)
	var party_bonus = _get_party_stat_bonus()
	
	p.MAX_HP = maxi(50, int((p.BASE_MAX_HP + realm_hp + maxi(0, p.bonus_max_hp) + maxi(0, int(round(p.perm_bonus_hp * perm_scale)))) * bal.get("hp_mult", 1.0) * float(party_bonus.get("hp_mult", 1.0))))
	p.MAX_MP = maxi(50, int((p.BASE_MAX_MP + realm_mp + maxi(0, p.bonus_max_mp) + maxi(0, int(round(p.perm_bonus_mp * perm_scale)))) * bal.get("mp_mult", 1.0) * float(party_bonus.get("mp_mult", 1.0))))
	
	p.current_hp = clampi(p.current_hp, 0, p.MAX_HP)
	p.current_mp = clampi(p.current_mp, 0, p.MAX_MP)
	p.update_player_overhead_ui()
	
	var pm = p.get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("sync_self_vitals"):
		pm.sync_self_vitals(p.current_hp, p.MAX_HP)

func get_total_atk() -> int:
	if not p: return 10
	var eff_realm = get_effective_realm_index()
	var steps = get_effective_total_realm_steps()
	var perm_scale = _get_realm_suppressed_perm_scale()
	var realm_atk = steps * 5 + int(pow(eff_realm, 1.6) * 22)
	var bal = _get_class_bal()
	var party_bonus = _get_party_stat_bonus()
	var guild_atk_mult: float = 1.0
	var sm = p.get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("is_guild_daily_buff_active"):
		if bool(sm.call("is_guild_daily_buff_active")):
			guild_atk_mult = 1.10
	elif sm and sm.has_method("has_guild") and sm.has_guild():
		var gd: Dictionary = sm.get("guild_data")
		if bool(gd.get("buff_active", false)):
			guild_atk_mult = 1.10
	return maxi(5, int((p.BASE_ATK + realm_atk + maxi(0, p.bonus_atk) + maxi(0, int(round(p.perm_bonus_atk * perm_scale)))) * bal.get("atk_mult", 1.0) * p.buff_atk_mult * float(party_bonus.get("atk_mult", 1.0)) * guild_atk_mult))

func get_total_def() -> int:
	if not p: return 5
	var eff_realm = get_effective_realm_index()
	var steps = get_effective_total_realm_steps()
	var perm_scale = _get_realm_suppressed_perm_scale()
	var realm_def = steps * 3 + int(pow(eff_realm, 1.55) * 14)
	var bal = _get_class_bal()
	var party_bonus = _get_party_stat_bonus()
	return maxi(0, int((p.BASE_DEF + realm_def + maxi(0, p.bonus_def) + maxi(0, int(round(p.perm_bonus_def * perm_scale)))) * bal.get("def_mult", 1.0) * p.buff_def_mult * float(party_bonus.get("def_mult", 1.0))))

func get_total_armor_pierce() -> float:
	# Chỉ số Xuyên Giáp chỉ đến từ Pháp Bảo bậc mạnh (Tiên phẩm+ / Pháp Bảo Boss) đang cầm
	if not p or p.equipped_phap_bao.is_empty():
		return 0.0
	var raw_ap: float = float(_get_suppressed_gear_stat(p.equipped_phap_bao, "armor_pierce_bonus", 0.0))
	return clampf(raw_ap, 0.0, 0.60)

func get_total_atk_speed() -> float:
	if not p: return 1.0
	var steps = get_effective_total_realm_steps()
	var perm_scale = _get_realm_suppressed_perm_scale()
	var realm_atk_spd = steps * 0.02
	var bal = _get_class_bal()
	var raw_spd: float = p.BASE_ATK_SPEED + realm_atk_spd + p.bonus_atk_speed + (p.perm_bonus_atk_speed * perm_scale) + bal.get("atk_spd_bonus", 0.0) + p.buff_atk_spd_bonus
	return clampf(raw_spd, 0.50, 4.20)

func get_total_move_speed() -> float:
	if not p: return 200.0
	var steps = get_effective_total_realm_steps()
	var perm_scale = _get_realm_suppressed_perm_scale()
	var realm_spd = steps * 1.2
	var raw_move: float = p.BASE_NORMAL_SPEED + realm_spd + (p.bonus_speed * 0.45) + (p.perm_bonus_speed * perm_scale * 0.45)
	return clampf(raw_move, 180.0, 520.0)

func get_combat_speed() -> float:
	# Chỉ số Tốc Độ chiến đấu (Thân Pháp) dùng để tính chênh lệch né/đánh hụt (2x=25%, 3x=50%, 4x=75%, 5x=100%).
	# Tách khỏi trần tốc chạy vật lý (520) để khi vượt cấp lớn có thể chênh >= 5x mà không gây lỗi điều khiển/xuyên tường.
	if not p: return 100.0
	var eff_realm: int = get_effective_realm_index()
	var eff_layer: int = get_effective_sub_layer()
	var perm_scale: float = _get_realm_suppressed_perm_scale()
	var realm_spd: float = VatPham.calc_realm_base_combat_speed(eff_realm, eff_layer)
	var gear_scale: float = 0.85 + float(eff_realm) * 0.15
	var gear_spd: float = (maxf(0.0, p.bonus_speed) + maxf(0.0, p.perm_bonus_speed * perm_scale)) * gear_scale
	var mount_mult: float = 1.0
	if p.get("is_mounted_beast") == true:
		var m_id: String = str(p.get("active_mount_id"))
		if not m_id.is_empty():
			mount_mult = clampf(Global.get_mount_speed_bonus(m_id), 1.0, 1.35)
	return maxf(50.0, round((realm_spd + gear_spd) * mount_mult))

func get_total_fly_speed() -> float:
	if not p: return 700.0
	var steps = get_effective_total_realm_steps()
	var perm_scale = _get_realm_suppressed_perm_scale()
	var realm_spd = steps * 2.2 # Cảnh giới tăng tốc độ bay vừa phải
	var bal = _get_class_bal()
	# Tốc độ bay = (Tốc độ bay cơ bản + tốc độ từ trang bị/đan dược/cảnh giới) * hệ số bay của hệ phái
	var base_fly = p.FLY_SPEED + realm_spd + minf(p.bonus_speed * 0.5, 220.0) + (p.perm_bonus_speed * perm_scale * 0.5)
	return clampf(base_fly * bal.get("fly_mult", 1.0), 400.0, 1080.0)
