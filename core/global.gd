extends Node

# Chỉ số sinh tồn & tu vi
var player_hp: int = 100
var player_mp: int = 100
var player_exp: int = 0
var max_exp: int = 500
var realm_index: int = 0
var sub_layer: int = 1
var is_ready_for_tribulation: bool = false
var arena_highest_cleared: int = 0
var arena_daily_attempts: int = 3
var arena_last_reset_date: String = ""

# Dữ liệu Lôi Đài PvP & Tổ Đội (Bảng Xếp Hạng Top 100)
var pvp_points: int = 1000
var pvp_wins: int = 0
var pvp_losses: int = 0
var pvp_top_rank: int = 100
var pvp_daily_top100_claimed_date: String = ""
# Lưu trữ thông tin & snapshot chỉ số sức mạnh của Người Chơi chiếm giữ từng Hạng trong Top 100 (key: str(rank) -> Dictionary)
var pvp_top100_records: Dictionary = {}
const PVP_TOP100_SHARED_FILE: String = "user://pvp_top100_leaderboard.json"

# Hệ phái hiện tại: "Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"
var selected_class: String = "Kiếm Tu"
var player_name: String = "Đạo Hữu"
var gender: String = "Nam"

# Áp chế cảnh giới theo giới: "" (không áp chế - Thành Chính), "Hạ Giới", "Thượng Giới", "Tiên Giới"
var active_realm_suppression: String = ""
# Kênh Giới Vực hiện tại khi vào 12 Bí Cảnh ("Hạ Giới", "Thượng Giới", "Tiên Giới")
var current_bi_canh_realm: String = "Hạ Giới"
# Trạng thái Khu An Toàn (Thành Chính = true -> khóa cứng Hòa Bình, cấm PK, gỡ áp chế cảnh giới)
var is_in_safe_zone: bool = true
# Trạng thái PK tự do trong 12 Bí Cảnh (bị khóa false tại Thành Chính)
var pk_mode_enabled: bool = false
# Hệ thống Thú Cưỡi đã thu phục (mảng mount_id, cấp cường hóa & thú đang chọn)
var unlocked_mounts: Array[String] = []
var mount_upgrade_levels: Dictionary = {}
var active_mount_id: String = "" # "" = Đám Mây mặc định, hoặc id 1 trong 12 loài thú
var active_companion_pet_id: String = "" # Linh sủng đang triệu hồi trợ chiến bên cạnh
var unlocked_outfits: Array = []
var active_outfit_id: String = ""
var outfit_dye_index: int = -1 # -1 = chưa tự chọn màu riêng (dùng màu mặc định của hệ phái)
var collected_thien_dao_shards: Array[String] = [] # Danh sách shard_id ("shard_01".."shard_12") đã thu thập
var seen_khi_linh_guides: Array[String] = [] # Các mốc Khí Linh hướng dẫn đã hiển thị cho tài khoản này

func record_thien_dao_shard(shard_id: String) -> Dictionary:
	var sid: String = shard_id.strip_edges()
	if sid.is_empty():
		return {"is_new": false, "total": collected_thien_dao_shards.size()}
	var is_new: bool = false
	if not (sid in collected_thien_dao_shards):
		collected_thien_dao_shards.append(sid)
		is_new = true
		mark_inventory_dirty(true)
	var qm = get_node_or_null("/root/QuestManager")
	if qm and qm.has_method("record_thien_dao_shard_collected"):
		qm.call("record_thien_dao_shard_collected", collected_thien_dao_shards.size())
	return {"is_new": is_new, "total": collected_thien_dao_shards.size(), "all_complete": collected_thien_dao_shards.size() >= 12}

func get_thien_dao_shard_count() -> int:
	return collected_thien_dao_shards.size()

func get_thien_dao_set_bonus() -> Dictionary:
	var cnt: int = collected_thien_dao_shards.size()
	return {
		"count": cnt,
		"atk_pct": float(cnt) * 0.02 + (0.12 if cnt >= 12 else 0.0),
		"hp_pct": float(cnt) * 0.025 + (0.15 if cnt >= 12 else 0.0),
		"def_pct": float(cnt) * 0.02 + (0.10 if cnt >= 12 else 0.0)
	}

func has_seen_khi_linh_guide(guide_id: String) -> bool:
	return guide_id.strip_edges() in seen_khi_linh_guides

func mark_khi_linh_guide_seen(guide_id: String) -> void:
	var gid: String = guide_id.strip_edges()
	if gid.is_empty() or (gid in seen_khi_linh_guides):
		return
	seen_khi_linh_guides.append(gid)
	mark_inventory_dirty(false)

func is_pk_allowed_here() -> bool:
	return not is_in_safe_zone

# ================= KHÓA PHÍM TẮT KHI NHẬP LIỆU HOẶC ĐĂNG NHẬP =================
func is_auth_screen_active() -> bool:
	var auth := get_node_or_null("/root/AuthCharacterCreation")
	if not is_instance_valid(auth):
		var scene := get_tree().current_scene
		if scene:
			auth = scene.find_child("AuthCharacterCreation", true, false)
	if is_instance_valid(auth) and ("visible" in auth) and auth.visible:
		var rc: Variant = auth.get("root_control")
		if rc is Control and (rc as Control).visible:
			return true
		var lp: Variant = auth.get("login_panel")
		if is_instance_valid(lp) and (lp is Control) and (lp as Control).visible:
			return true
		var cp: Variant = auth.get("creation_panel")
		if is_instance_valid(cp) and (cp is Control) and (cp as Control).visible:
			return true
		var ps: Variant = auth.get("_preview_studio")
		if is_instance_valid(ps) and ("visible" in ps) and bool(ps.get("visible")):
			return true
	return false

func is_text_input_focused() -> bool:
	var vp := get_viewport()
	if vp:
		var fo := vp.gui_get_focus_owner()
		if fo is LineEdit or fo is TextEdit:
			return true
	var cs := get_node_or_null("/root/ChatSystem")
	if cs and cs.get("is_typing") == true:
		return true
	return false

var is_screen_locked: bool = false

func is_hotkey_blocked() -> bool:
	return is_screen_locked or is_auth_screen_active() or is_text_input_focused() or bool(get_meta("network_disconnected_lock", false))

# ================= QUẢN LÝ THỨ TỰ HIỂN THỊ UI (ACTIVE WINDOW ON TOP) =================
var _top_ui_layer: int = 100
var _focusable_uis: Array[Dictionary] = []

func bring_ui_to_front(canvas_layer: CanvasLayer) -> void:
	if not is_instance_valid(canvas_layer):
		return
	if canvas_layer.layer == _top_ui_layer and _top_ui_layer > 100:
		return
	_top_ui_layer += 1
	if _top_ui_layer > 10000:
		_top_ui_layer = 101
	canvas_layer.layer = _top_ui_layer

func register_focusable_ui(canvas_layer: CanvasLayer, focus_control: Control = null) -> void:
	if not is_instance_valid(canvas_layer):
		return
	for idx in range(_focusable_uis.size() - 1, -1, -1):
		if not is_instance_valid(_focusable_uis[idx].get("layer")):
			_focusable_uis.remove_at(idx)
		elif _focusable_uis[idx].get("layer") == canvas_layer and _focusable_uis[idx].get("control") == focus_control:
			return
	_focusable_uis.append({"layer": canvas_layer, "control": focus_control})
	var cb := Callable(self, "_on_registered_ui_visibility_changed").bind(weakref(canvas_layer), weakref(focus_control))
	if not canvas_layer.visibility_changed.is_connected(cb):
		canvas_layer.visibility_changed.connect(cb)
	if is_instance_valid(focus_control) and not focus_control.visibility_changed.is_connected(cb):
		focus_control.visibility_changed.connect(cb)

func _on_registered_ui_visibility_changed(layer_ref: WeakRef, ctrl_ref: WeakRef) -> void:
	var cl_raw: Variant = layer_ref.get_ref()
	if not is_instance_valid(cl_raw) or not (cl_raw is CanvasLayer):
		return
	var cl: CanvasLayer = cl_raw as CanvasLayer
	if not cl.is_inside_tree() or not cl.visible:
		return
	var fc_raw: Variant = ctrl_ref.get_ref()
	if is_instance_valid(fc_raw) and (fc_raw is Control):
		var fc: Control = fc_raw as Control
		if not fc.is_inside_tree() or not fc.is_visible_in_tree():
			return
	bring_ui_to_front(cl)

func _input(event: InputEvent) -> void:
	var click_pos: Vector2 = Vector2.ZERO
	var is_press := false
	if event is InputEventMouseButton and event.pressed:
		click_pos = event.position
		is_press = true
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
		is_press = true
	if not is_press:
		return

	var best_layer: CanvasLayer = null
	var best_z: int = -999999
	for idx in range(_focusable_uis.size() - 1, -1, -1):
		var entry: Dictionary = _focusable_uis[idx]
		var raw_cl: Variant = entry.get("layer")
		if not is_instance_valid(raw_cl) or not (raw_cl is CanvasLayer):
			_focusable_uis.remove_at(idx)
			continue
		var cl: CanvasLayer = raw_cl as CanvasLayer
		if not cl.visible:
			continue
		var raw_ctrl: Variant = entry.get("control")
		if is_instance_valid(raw_ctrl) and (raw_ctrl is Control):
			var ctrl: Control = raw_ctrl as Control
			if not ctrl.is_visible_in_tree():
				continue
			if not ctrl.get_global_rect().has_point(click_pos):
				continue
		if cl.layer >= best_z:
			best_z = cl.layer
			best_layer = cl
	if is_instance_valid(best_layer):
		bring_ui_to_front(best_layer)

func set_pk_mode(enabled: bool) -> bool:
	if is_in_safe_zone:
		pk_mode_enabled = false
		return false
	pk_mode_enabled = enabled
	return pk_mode_enabled

const MAX_MOUNT_LEVEL: int = 32 # 8 phẩm bậc Yêu Đan x 4 cấp/bậc (1-4 Hạ, 5-8 Trung, 9-12 Thượng, ..., 29-32 Thánh Khí)
const MOUNT_LEVELS_PER_TIER: int = 4
const MOUNT_YEO_DAN_BASE_QTY: Array[int] = [1, 1, 1, 2, 2, 3, 3, 4]

func get_mount_upgrade_info(mount_id: String) -> Dictionary:
	var cur_lv: int = clampi(int(mount_upgrade_levels.get(mount_id, 1)), 1, MAX_MOUNT_LEVEL)
	var is_max: bool = cur_lv >= MAX_MOUNT_LEVEL
	var next_lv: int = mini(MAX_MOUNT_LEVEL, cur_lv + 1)
	var is_breakthrough: bool = (not is_max) and (cur_lv % MOUNT_LEVELS_PER_TIER == 0)
	# Lv 1..3 -> Hạ phẩm (0); Lv 4 (Đột phá 4->5) & 5..7 -> Trung phẩm (1); Lv 8 (8->9) & 9..11 -> Thượng phẩm (2)...
	var req_tier_idx: int = clampi(int(floor(float(cur_lv) / float(MOUNT_LEVELS_PER_TIER))), 0, QUALITY_TIERS.size() - 1)
	var req_qual: String = QUALITY_TIERS[req_tier_idx]
	var base_yd: int = MOUNT_YEO_DAN_BASE_QTY[req_tier_idx]
	var req_yd: int = (6 if req_tier_idx == 7 else base_yd + 1) if is_breakthrough else base_yd
	var lt_cost: int = 30 * cur_lv * cur_lv
	return {
		"cur_lv": cur_lv,
		"next_lv": next_lv,
		"max_lv": MAX_MOUNT_LEVEL,
		"is_max": is_max,
		"is_breakthrough": is_breakthrough,
		"req_tier_idx": req_tier_idx,
		"req_quality": req_qual,
		"req_yeo_dan": 0 if is_max else req_yd,
		"lt_cost": 0 if is_max else lt_cost
	}

func _get_live_inventory_slots() -> Array:
	var sc := get_tree().current_scene if get_tree() else null
	if sc:
		var ui := sc.get_node_or_null("CharacterUI")
		if ui and "inventory_slots" in ui:
			return ui.inventory_slots
	return inventory_slots

func count_boss_material_by_quality(target_qual: String) -> int:
	var norm_q: String = normalize_quality(target_qual)
	var total: int = 0
	for it in _get_live_inventory_slots():
		if it is Dictionary and str(it.get("type", "")) == "Nguyên Liệu Boss":
			if normalize_quality(str(it.get("quality", "Hạ phẩm"))) == norm_q:
				total += maxi(1, int(it.get("count", 1)))
	return total

func consume_boss_material_by_quality(target_qual: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if count_boss_material_by_quality(target_qual) < qty:
		return false
	var norm_q: String = normalize_quality(target_qual)
	var inv := _get_live_inventory_slots()
	var left: int = qty
	for pass_bound in [true, false]:
		for i in range(inv.size()):
			if left <= 0:
				break
			var it = inv[i]
			if not (it is Dictionary) or str(it.get("type", "")) != "Nguyên Liệu Boss":
				continue
			if normalize_quality(str(it.get("quality", "Hạ phẩm"))) != norm_q:
				continue
			if bool(it.get("is_bound", false)) != pass_bound:
				continue
			var cnt: int = maxi(1, int(it.get("count", 1)))
			if cnt <= left:
				left -= cnt
				inv[i] = null
			else:
				it["count"] = cnt - left
				left = 0
	return left <= 0

func unlock_or_upgrade_mount(mount_id: String) -> Dictionary:
	var info := BiCanhConfig.get_mount_info(mount_id)
	if info.is_empty():
		return {"success": false}
	var is_new := not (mount_id in unlocked_mounts)
	var bonus_yeo_dan_qual: String = ""
	if is_new:
		unlocked_mounts.append(mount_id)
		mount_upgrade_levels[mount_id] = 1
	else:
		var cur_lv: int = clampi(int(mount_upgrade_levels.get(mount_id, 1)), 1, MAX_MOUNT_LEVEL)
		# Không tự vượt qua mốc Đột Phá (4, 8, 12, 16, 20, 24, 28) hoặc trần 32 — thưởng bù 1 Yêu Đan đúng bậc!
		if cur_lv >= MAX_MOUNT_LEVEL or (cur_lv % MOUNT_LEVELS_PER_TIER == 0):
			var next_ti: int = clampi(int(floor(float(cur_lv) / float(MOUNT_LEVELS_PER_TIER))), 0, QUALITY_TIERS.size() - 1)
			bonus_yeo_dan_qual = QUALITY_TIERS[next_ti]
			var yd := VatPham.create_boss_material(bonus_yeo_dan_qual, "%s Yêu Đan" % bonus_yeo_dan_qual, 1)
			add_item_to_inventory(yd)
		else:
			mount_upgrade_levels[mount_id] = mini(MAX_MOUNT_LEVEL, cur_lv + 1)
	return {
		"success": true,
		"is_new": is_new,
		"mount_id": mount_id,
		"name": str(info.get("name", mount_id)),
		"level": int(mount_upgrade_levels.get(mount_id, 1)),
		"can_fly": bool(info.get("can_fly", false)),
		"bonus_yeo_dan_qual": bonus_yeo_dan_qual
	}

func get_mount_speed_bonus(mount_id: String) -> float:
	var lv: int = clampi(int(mount_upgrade_levels.get(mount_id, 1)), 1, MAX_MOUNT_LEVEL)
	return 1.0 + float(lv - 1) * 0.015

func get_mount_upgrade_cost(mount_id: String) -> int:
	return int(get_mount_upgrade_info(mount_id).get("lt_cost", 0))

func _lt(key: String, args: Array = []) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		return str(loc.call("t", key, args))
	return key

func _ltx(text: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func feed_upgrade_mount(mount_id: String) -> Dictionary:
	if not (mount_id in unlocked_mounts):
		return {"success": false, "msg": _lt("GLB_MOUNT_NOT_TAMED")}
	var info := get_mount_upgrade_info(mount_id)
	if bool(info["is_max"]):
		return {"success": false, "msg": _lt("GLB_MOUNT_MAX_LV", [MAX_MOUNT_LEVEL])}
	var lt_cost: int = int(info["lt_cost"])
	var req_yd: int = int(info["req_yeo_dan"])
	var req_qual: String = str(info["req_quality"])
	var req_qual_loc: String = _ltx(req_qual)
	var is_bt: bool = bool(info["is_breakthrough"])
	var have_yd: int = count_boss_material_by_quality(req_qual)
	if have_yd < req_yd:
		var act_lbl: String = _lt("GLB_MOUNT_ACT_BT", [int(info["next_lv"])]) if is_bt else _lt("GLB_MOUNT_ACT_UP", [int(info["next_lv"])])
		return {"success": false, "msg": _lt("GLB_MOUNT_NEED_YD", [req_yd, req_qual_loc, have_yd, act_lbl])}
	if count_all_linh_thach() < lt_cost:
		return {"success": false, "msg": _lt("GLB_MOUNT_NO_LT_YD", [lt_cost, req_yd, req_qual_loc])}
	if not spend_linh_thach(lt_cost):
		return {"success": false, "msg": _lt("GLB_MOUNT_NO_LT", [lt_cost])}
	if not consume_boss_material_by_quality(req_qual, req_yd):
		add_linh_thach_value(lt_cost, true)
		return {"success": false, "msg": _lt("GLB_MOUNT_MISSING_YD", [req_yd, req_qual_loc])}
	mount_upgrade_levels[mount_id] = int(info["next_lv"])
	return {
		"success": true,
		"level": int(mount_upgrade_levels[mount_id]),
		"cost": lt_cost,
		"yeo_dan_used": req_yd,
		"yeo_dan_quality": req_qual,
		"is_breakthrough": is_bt
	}

const REALM_TIER_MAX_INDEX: Dictionary = {
	"Hạ Giới": 4,       # Đỉnh Hạ Giới: Hóa Thần (index 4)
	"Thượng Giới": 8,    # Đỉnh Thượng Giới: Độ Kiếp (index 8)
	"Tiên Giới": 13      # Đỉnh Tiên Giới: Thánh Nhân (index 13)
}

const REALM_TIER_MAX_QUALITY: Dictionary = {
	"Hạ Giới": "Cực phẩm",
	"Thượng Giới": "Hậu Thiên Linh Bảo",
	"Tiên Giới": "Thánh Khí"
}

# Dữ liệu chỉ số vĩnh viễn & số viên đan vĩnh viễn đã dùng theo từng Đại Cảnh Giới
var perm_pill_data: Dictionary = {
	"hp": 0,
	"mp": 0,
	"atk": 0,
	"def": 0,
	"atk_speed": 0.0,
	"speed": 0.0,
	"used_by_realm": {}
}

# Kho đồ và 6 ô trang bị + Công pháp lưu trữ toàn cục
var inventory_slots: Array = []
var equipped_phap_bao: Dictionary = {}
var equipped_y_phuc: Dictionary = {}
var equipped_non_mao: Dictionary = {}
var equipped_phu_kien: Dictionary = {}
var equipped_giay: Dictionary = {}
var equipped_tran_ban: Dictionary = {}
var active_cong_phap: Dictionary = {
	"type": "Công Pháp",
	"name": "Hạ phẩm Khí Cảm Quyết",
	"quality": "Hạ phẩm",
	"hp_reg": 1,
	"mp_reg": 2,
	"exp_reg": 1,
	"atk_bonus": 2,
	"stat_label": "+2 ATK | Hồi 1 HP, 2 MP, 1 EXP/s"
}

# Hệ thống tính tỷ lệ thành công luyện chế (Luyện Đan, Luyện Khí, Luyện Trận)
# Base rate theo phẩm cấp mục tiêu:
# Hạ phẩm: 95%, Trung phẩm: 85%, Thượng phẩm: 75%, Cực phẩm: 65%,
# Tiên phẩm: 50%, Hậu Thiên: 40%, Tiên Thiên: 30%, Thánh Khí: 20%
const CRAFT_SUCCESS_RATES: Dictionary = {
	"Hạ phẩm": 0.95,
	"Trung phẩm": 0.85,
	"Thượng phẩm": 0.75,
	"Cực phẩm": 0.65,
	"Tiên phẩm": 0.50,
	"Hậu Thiên Linh Bảo": 0.40,
	"Tiên Thiên Linh Bảo": 0.30,
	"Thánh Khí": 0.20
}

func get_craft_success_rate(quality: String, craft_type: String) -> float:
	var norm_q = normalize_quality(quality)
	var base_rate: float = float(CRAFT_SUCCESS_RATES.get(norm_q, 0.80))
	
	# Người chơi đúng chuyên hệ được cộng thêm 15% tỷ lệ thành công
	# (Luyện Đan: Dược Vương Thánh Thể, Luyện Khí: Thần Công Khôi Thể, Trận Pháp: Thiên Cơ Đạo Thể)
	if craft_type == "dan" and selected_class == "Luyện Đan":
		base_rate += 0.15
	elif craft_type == "khi" and selected_class == "Luyện Khí":
		base_rate += 0.15
	elif craft_type == "tran" and selected_class == "Trận Pháp":
		base_rate += 0.15
		
	return clampf(base_rate, 0.10, 0.98)

# Tọa độ điểm xuất hiện khi vừa truyền tống sang Scene mới
var spawn_position: Vector2 = Vector2.ZERO

# Dữ liệu nội thất nhà ở đã đặt { Vector2(grid_x, grid_y): item_data }
var placed_furniture: Dictionary = {}

const MAX_INVENTORY_SLOTS: int = 49 # Nâng cấp lên 49 ô (7x7)
const MAX_STACK: int = 9999
const STACKABLE_TYPES: Array[String] = [
	"Thảo Dược",
	"Khoáng Thạch",
	"Linh Thạch",
	"Nguyên Liệu Boss",
	"Đan Dược",
	"Phế Liệu"
]
const GATHER_QUEST_TYPES: Array[String] = [
	"Thảo Dược", "Khoáng Thạch", "Nguyên Liệu", "herb", "ore", "material"
]

# Nguồn chuẩn 14 Đại Cảnh Giới & 8 Bậc Phẩm Chất dùng chung toàn bộ game
const REALM_NAMES: Array[String] = [
	"Luyện Khí", "Trúc Cơ", "Kim Đan", "Nguyên Anh", "Hóa Thần",
	"Luyện Hư", "Hợp Thể", "Đại Thừa", "Độ Kiếp", "Tán Tiên",
	"Chân Tiên", "Kim Tiên", "Đại La Kim Tiên", "Thánh Nhân"
]

const QUALITY_TIERS: Array[String] = VatPham.QUALITY_TIERS
const IMMORTAL_TIER_INDEX: int = VatPham.IMMORTAL_TIER_INDEX
const QUALITY_COLORS: Dictionary = VatPham.QUALITY_COLORS
const CRAFT_STAT_SCALES: Dictionary = VatPham.CRAFT_STAT_SCALES
const EQUIP_BASE_VALUES: Dictionary = VatPham.EQUIP_BASE_VALUES
const TRAN_BAN_BASE_VALUES: Dictionary = VatPham.TRAN_BAN_BASE_VALUES
const EQUIP_SUBTYPES_DB: Dictionary = VatPham.EQUIP_SUBTYPES_DB
const PILL_SUBTYPES_DB: Array[Dictionary] = VatPham.PILL_SUBTYPES_DB
const PILL_EXP_MAP: Dictionary = VatPham.PILL_EXP_MAP
const PILL_BASE_VALUES: Dictionary = VatPham.PILL_BASE_VALUES

func _ready() -> void:
	if inventory_slots.size() < MAX_INVENTORY_SLOTS:
		inventory_slots.resize(MAX_INVENTORY_SLOTS)
	load_pvp_top100_shared()

func load_pvp_top100_shared() -> void:
	if not FileAccess.file_exists(PVP_TOP100_SHARED_FILE):
		return
	var f := FileAccess.open(PVP_TOP100_SHARED_FILE, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in (parsed as Dictionary).keys():
			var rec = parsed[k]
			if rec is Dictionary:
				pvp_top100_records[str(k)] = (rec as Dictionary).duplicate(true)

func save_pvp_top100_shared() -> void:
	var f := FileAccess.open(PVP_TOP100_SHARED_FILE, FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify(pvp_top100_records, "\t"))
	f.close()

# Khi người chơi đánh thắng NPC ở Hạng #rank_num (VD: Hạng 50), lưu chỉ số sức mạnh lúc chiến thắng và thay thế vào Hạng đó
func record_pvp_top100_occupation(rank_num: int, snapshot: Dictionary) -> void:
	var r: int = clampi(rank_num, 1, 100)
	var holder: String = str(snapshot.get("holder_name", player_name))
	# Xóa vị trí hạng cũ của cùng người chơi (nếu có) để người chơi chuyển lên trấn giữ hạng mới
	var keys_to_erase: Array[String] = []
	for k in pvp_top100_records.keys():
		var old_rec = pvp_top100_records[k]
		if old_rec is Dictionary and str(old_rec.get("holder_name", "")) == holder and int(k) != r:
			keys_to_erase.append(str(k))
	for k_del in keys_to_erase:
		pvp_top100_records.erase(k_del)

	var clean_snap: Dictionary = snapshot.duplicate(true)
	clean_snap["rank"] = r
	clean_snap["is_player_snapshot"] = true
	pvp_top100_records[str(r)] = clean_snap
	save_pvp_top100_shared()

## Đồng bộ BXH Top 100 chuẩn từ Server (khi đăng nhập hoặc sau khi Server khôi phục từ Firestore)
func apply_server_pvp_top100(records: Dictionary) -> void:
	if records.is_empty():
		return
	pvp_top100_records.clear()
	for k in records.keys():
		var rk: int = int(str(k))
		var rec = records[k]
		if rk >= 1 and rk <= 100 and rec is Dictionary:
			var copy_r: Dictionary = (rec as Dictionary).duplicate(true)
			copy_r["rank"] = rk
			copy_r["is_player_snapshot"] = true
			pvp_top100_records[str(rk)] = copy_r
	save_pvp_top100_shared()

func get_pvp_rank_name(pts: int = -1) -> String:
	var score: int = pvp_points if pts < 0 else pts
	if score >= 2200: return _lt("GLB_PVP_RANK_DAU_THANH")
	if score >= 1800: return _lt("GLB_PVP_RANK_THIEN_TON")
	if score >= 1500: return _lt("GLB_PVP_RANK_DIA_TONG")
	if score >= 1300: return _lt("GLB_PVP_RANK_HUYEN_SI")
	if score >= 1100: return _lt("GLB_PVP_RANK_LINH_DO")
	return _lt("GLB_PVP_RANK_TAN_TU")

# Tính phần thưởng Linh Thạch tăng dần theo từng thứ hạng trong BXH Top 100 PvP (Hạng 100 -> Hạng 1)
func get_top100_rank_reward(rank_num: int = -1) -> Dictionary:
	var r: int = clampi(pvp_top_rank if rank_num <= 0 else rank_num, 1, 100)
	# Siết chống lạm phát: Phần thưởng Top 100 tính chính xác theo điểm Hạ phẩm LT (Khóa), KHÔNG nhân nhầm x10.000 Tiên phẩm!
	var match_stones: int = 20
	var raw_q: String = "Hạ phẩm"
	if r <= 3:
		match_stones = 400 + (3 - r) * 75          # Hạng 1..3: 550 / 475 / 400 LT
	elif r <= 15:
		match_stones = 200 + (15 - r) * 12         # Hạng 4..15: 200..332 LT
	elif r <= 40:
		match_stones = 95 + int(round(float(40 - r) * 3.4)) # Hạng 16..40: 95..180 LT
	elif r <= 70:
		match_stones = 40 + int(round(float(70 - r) * 1.5)) # Hạng 41..70: 40..85 LT
	else:
		match_stones = 15 + int(round(float(100 - r) * 0.7)) # Hạng 71..100: 15..36 LT
	var daily_stones: int = match_stones * 2       # Bổng lộc ngày: 30..1,100 LT Khóa/ngày!

	var eff_q: String = clamp_quality_to_realm(raw_q, active_realm_suppression)
	var title: String = "● Tân Tú Bách Cường (Hạng #%d)" % r
	if r == 1:
		title = "👑 Đấu Pháp Chí Tôn (Hạng #1)"
	elif r == 2:
		title = "🥈 Thiên Hạ Á Quân (Hạng #2)"
	elif r == 3:
		title = "🥉 Tam Giới Quý Quân (Hạng #3)"
	elif r <= 10:
		title = "★ Thập Đại Cao Thủ (Hạng #%d)" % r
	elif r <= 30:
		title = "✦ Tinh Anh Nội Bảng (Hạng #%d)" % r
	elif r <= 60:
		title = "◆ Cường Giả Đấu Đài (Hạng #%d)" % r

	return {
		"rank": r,
		"title": title,
		"quality": eff_q,
		"raw_quality": raw_q,
		"match_stones": match_stones,
		"daily_stones": daily_stones
	}

const CONG_PHAP_NAMES_BY_QUALITY: Dictionary = VatPham.CONG_PHAP_NAMES_BY_QUALITY

func normalize_quality(q: String) -> String:
	return VatPham.normalize_quality(q)

func get_quality_color(q: String) -> Color:
	return VatPham.get_quality_color(q)

func get_suppressed_realm_index(real_idx: int) -> int:
	var clamped_real: int = clampi(real_idx, 0, REALM_NAMES.size() - 1)
	if active_realm_suppression.is_empty() or active_realm_suppression == "none":
		return clamped_real
	var cap_idx: int = int(REALM_TIER_MAX_INDEX.get(active_realm_suppression, REALM_NAMES.size() - 1))
	return mini(clamped_real, cap_idx)

func get_effective_item_stat_scale(item_quality: String) -> float:
	if active_realm_suppression.is_empty() or active_realm_suppression == "none":
		return 1.0
	var norm_q := normalize_quality(item_quality)
	var item_scale: float = float(CRAFT_STAT_SCALES.get(norm_q, 1.0))
	var max_q: String = str(REALM_TIER_MAX_QUALITY.get(active_realm_suppression, "Thánh Khí"))
	var cap_scale: float = float(CRAFT_STAT_SCALES.get(max_q, item_scale))
	if item_scale <= cap_scale or item_scale <= 0.0:
		return 1.0
	return cap_scale / item_scale

func get_realm_display_name() -> String:
	var eff_idx: int = get_suppressed_realm_index(realm_index)
	var layer: int = 9 if eff_idx < realm_index else clampi(sub_layer, 1, 9)
	var base_name := _ltx("%s Tầng %d" % [REALM_NAMES[eff_idx], layer])
	if not active_realm_suppression.is_empty() and active_realm_suppression != "none":
		return _lt("GLB_REALM_SUPPRESSED_FMT", [base_name, _ltx(active_realm_suppression)])
	return base_name

func format_stat_piece(stat_key: String, val: float) -> String:
	return VatPham.format_stat_piece(stat_key, val)

func calc_crit_stat_value(stat_key: String, base_val: float, norm_q: String, scale_factor: float = 1.0) -> float:
	return VatPham.calc_crit_stat_value(stat_key, base_val, norm_q, scale_factor)

# Nguồn tạo Trang Bị & Trận Bàn dùng chung cho Luyện Khí, Luyện Trận và Boss Drop
func create_crafted_equipment(category: String, quality: String, sub_override: Dictionary = {}, is_boss_relic: bool = false, boss_title: String = "") -> Dictionary:
	return VatPham.create_equipment(category, quality, sub_override, is_boss_relic, boss_title)

func generate_synced_equipment(quality: String, is_boss_relic: bool = false, boss_title: String = "") -> Dictionary:
	return VatPham.generate_synced_equipment(quality, is_boss_relic, boss_title)

# Nguồn tạo Đan Dược dùng chung toàn bộ game
func create_crafted_pill(quality: String, sub_override: Dictionary = {}) -> Dictionary:
	return VatPham.create_pill(quality, sub_override)

func clamp_quality_to_realm(quality: String, realm: String) -> String:
	return VatPham.clamp_quality_to_realm(quality, realm)

func generate_cong_phap(quality: String, specific_name: String = "", realm_tier: String = "") -> Dictionary:
	return VatPham.create_cong_phap(quality, specific_name, realm_tier)

func record_monster_kill() -> void:
	var qm = get_node_or_null("/root/QuestManager")
	if qm and qm.has_method("record_monster_kill"):
		qm.record_monster_kill()
	if not has_meta("bounty_state"):
		return
	var raw_state = get_meta("bounty_state")
	if not (raw_state is Dictionary):
		return
	var state: Dictionary = raw_state as Dictionary
	var bounty_changed = false
	for q_id in state.keys():
		var q_str: String = str(q_id)
		if q_str.begins_with("_"):
			continue
		var entry = state[q_id]
		if not (entry is Dictionary):
			continue
		var entry_dict: Dictionary = entry as Dictionary
		if str(entry_dict.get("status", "")) == "active":
			if q_str.begins_with("thuong_") and not (current_bi_canh_realm in ["Thượng Giới", "Tiên Giới"]):
				continue
			if q_str.begins_with("tien_") and current_bi_canh_realm != "Tiên Giới":
				continue
			entry_dict["kills"] = int(entry_dict.get("kills", 0)) + 1
			bounty_changed = true
	if bounty_changed and qm and qm.has_method("refresh_bounty_tracker"):
		qm.refresh_bounty_tracker()

func add_item_to_inventory(item_data: Dictionary) -> bool:
	if inventory_slots.size() < MAX_INVENTORY_SLOTS:
		inventory_slots.resize(MAX_INVENTORY_SLOTS)

	var item_copy: Dictionary = item_data.duplicate(true)
	var skip_gather_count: bool = bool(item_copy.get("_from_gather_node", false)) or bool(item_copy.get("_skip_gather_quest", false))
	item_copy.erase("_from_gather_node")
	item_copy.erase("_skip_gather_quest")
	item_copy = VatPham.normalize_equipment_item(item_copy)
	if item_copy.has("quality"):
		item_copy["quality"] = normalize_quality(str(item_copy["quality"]))

	var item_type: String = str(item_copy.get("type", ""))
	var incoming_count: int = max(1, int(item_copy.get("count", 1)))
	var stackable: bool = item_copy.get("stackable", true) != false and (item_copy.get("type", "") in STACKABLE_TYPES)
	var added_all: bool = false

	if stackable:
		var available_cap: int = 0
		for i in range(MAX_INVENTORY_SLOTS):
			var s_it = inventory_slots[i]
			if s_it == null:
				available_cap += MAX_STACK
			elif s_it.get("name", "") == item_copy.get("name", "") and s_it.get("type", "") == item_copy.get("type", "") and bool(s_it.get("is_bound", false)) == bool(item_copy.get("is_bound", false)) and normalize_quality(str(s_it.get("quality", "Hạ phẩm"))) == normalize_quality(str(item_copy.get("quality", "Hạ phẩm"))):
				available_cap += max(0, MAX_STACK - int(s_it.get("count", 1)))
		if available_cap < incoming_count:
			return false

		var remaining: int = incoming_count
		for i in range(MAX_INVENTORY_SLOTS):
			if remaining <= 0:
				break
			var slot_item = inventory_slots[i]
			if slot_item != null and slot_item.get("name", "") == item_copy.get("name", "") and slot_item.get("type", "") == item_copy.get("type", "") and bool(slot_item.get("is_bound", false)) == bool(item_copy.get("is_bound", false)) and normalize_quality(str(slot_item.get("quality", "Hạ phẩm"))) == normalize_quality(str(item_copy.get("quality", "Hạ phẩm"))):
				var cur_cnt: int = max(1, int(slot_item.get("count", 1)))
				if cur_cnt < MAX_STACK:
					var add_now: int = min(remaining, MAX_STACK - cur_cnt)
					slot_item["count"] = cur_cnt + add_now
					remaining -= add_now

		for i in range(MAX_INVENTORY_SLOTS):
			if remaining <= 0:
				break
			if inventory_slots[i] == null:
				var new_stack: Dictionary = item_copy.duplicate(true)
				var put_now: int = min(remaining, MAX_STACK)
				new_stack["count"] = put_now
				inventory_slots[i] = new_stack
				remaining -= put_now
		added_all = (remaining == 0)
	else:
		for i in range(MAX_INVENTORY_SLOTS):
			if inventory_slots[i] == null:
				var single_item: Dictionary = item_copy.duplicate(true)
				single_item.erase("count")
				inventory_slots[i] = single_item
				added_all = true
				break

	if added_all:
		if not skip_gather_count and item_type in GATHER_QUEST_TYPES:
			var qm = get_node_or_null("/root/QuestManager")
			if qm and qm.has_method("record_gather"):
				qm.record_gather(item_type)
		_notify_character_ui_refresh()
		mark_inventory_dirty(not stackable)
	return added_all

# Hệ thống tiền tệ & Linh Thạch đa phẩm cấp (tỷ lệ quy đổi x10 mỗi bậc)
# 1 Trung = 10 Hạ | 1 Thượng = 100 Hạ | 1 Cực = 1,000 Hạ | 1 Tiên = 10,000 Hạ
const STONE_RATES: Dictionary = {
	"Hạ phẩm": 1,
	"Trung phẩm": 10,
	"Thượng phẩm": 100,
	"Cực phẩm": 1000,
	"Tiên phẩm": 10000
}

# Tiền nạp Tiên Ngọc (dùng mua đồ độc quyền hoặc đổi 1 chiều sang Linh Thạch Không Khóa)
# Tỷ lệ chuẩn x10: 1 Tiên Ngọc = 10 Hạ phẩm LT = 1 Trung phẩm LT Không Khóa
const TIEN_NGOC_TO_LT_RATE: int = 10
var tien_ngoc: int = 0

func can_add_item_to_inventory(item_data: Dictionary) -> bool:
	if inventory_slots.size() < MAX_INVENTORY_SLOTS:
		inventory_slots.resize(MAX_INVENTORY_SLOTS)
	var item_copy: Dictionary = VatPham.normalize_equipment_item(item_data)
	var incoming_count: int = maxi(1, int(item_copy.get("count", 1)))
	var stackable: bool = item_copy.get("stackable", true) != false and (str(item_copy.get("type", "")) in STACKABLE_TYPES)
	if not stackable:
		for i in range(MAX_INVENTORY_SLOTS):
			if inventory_slots[i] == null:
				return true
		return false
	var norm_q: String = normalize_quality(str(item_copy.get("quality", "Hạ phẩm")))
	var available_cap: int = 0
	for i in range(MAX_INVENTORY_SLOTS):
		var s_it = inventory_slots[i]
		if s_it == null:
			available_cap += MAX_STACK
		elif s_it.get("name", "") == item_copy.get("name", "") and s_it.get("type", "") == item_copy.get("type", "") and bool(s_it.get("is_bound", false)) == bool(item_copy.get("is_bound", false)) and normalize_quality(str(s_it.get("quality", "Hạ phẩm"))) == norm_q:
			available_cap += maxi(0, MAX_STACK - int(s_it.get("count", 1)))
	return available_cap >= incoming_count

func can_fit_linh_thach_value(base_amount: int, is_bound: bool = false, extra_free_slots: int = 0) -> bool:
	if base_amount <= 0:
		return true
	if inventory_slots.size() < MAX_INVENTORY_SLOTS:
		inventory_slots.resize(MAX_INVENTORY_SLOTS)
	var free_slots: int = extra_free_slots
	for i in range(MAX_INVENTORY_SLOTS):
		if inventory_slots[i] == null:
			free_slots += 1
	var rem: int = base_amount
	var needed_slots: int = 0
	for q in ["Tiên phẩm", "Cực phẩm", "Thượng phẩm", "Trung phẩm", "Hạ phẩm"]:
		if rem <= 0:
			break
		var rate: int = get_stone_rate(q)
		var q_cnt: int = int(floor(float(rem) / float(rate)))
		if q_cnt <= 0:
			continue
		rem -= q_cnt * rate
		var target_name: String = q + " Linh Thạch" + (" (Khóa)" if is_bound else "")
		var cap_existing: int = 0
		for s_it in inventory_slots:
			if s_it is Dictionary and s_it.get("type", "") == "Linh Thạch" and s_it.get("name", "") == target_name and bool(s_it.get("is_bound", false)) == is_bound and normalize_quality(str(s_it.get("quality", "Hạ phẩm"))) == q:
				cap_existing += maxi(0, MAX_STACK - int(s_it.get("count", 1)))
		var overflow: int = maxi(0, q_cnt - cap_existing)
		if overflow > 0:
			needed_slots += int(ceil(float(overflow) / float(MAX_STACK)))
	return free_slots >= needed_slots

func add_linh_thach_value(base_amount: int, is_bound: bool = false) -> bool:
	if base_amount <= 0:
		return true
	if not can_fit_linh_thach_value(base_amount, is_bound):
		return false
	_refund_linh_thach_change(base_amount, is_bound)
	_notify_character_ui_refresh()
	mark_inventory_dirty(false)
	return true

func exchange_tien_ngoc_to_linh_thach(jade_amount: int) -> Dictionary:
	if jade_amount <= 0:
		return {"success": false, "message": _lt("GLB_JADE_GT_ZERO")}
	# Game 100% Online-Only: trên thiết bị thật bắt buộc phải đang kết nối Server Online!
	var nm_ex := get_node_or_null("/root/NetworkManager")
	if DisplayServer.get_name() != "headless":
		var online_ex: bool = nm_ex != null and nm_ex.has_method("is_online_connected") and bool(nm_ex.call("is_online_connected")) and bool(get_meta("has_authenticated", false))
		if not online_ex:
			return {"success": false, "message": _lt("GLB_JADE_NEED_ONLINE")}
	if tien_ngoc < jade_amount:
		return {"success": false, "message": _lt("GLB_JADE_INSUFFICIENT", [jade_amount, tien_ngoc])}
	var total_base_lt: int = jade_amount * TIEN_NGOC_TO_LT_RATE
	if not can_fit_linh_thach_value(total_base_lt, false):
		return {"success": false, "message": _lt("GLB_JADE_BAG_FULL")}
	tien_ngoc -= jade_amount
	_refund_linh_thach_change(total_base_lt, false)
	_notify_character_ui_refresh()
	if get_meta("has_authenticated", false):
		bump_save_revision()
		save_online_cache()
		if nm_ex and nm_ex.has_method("request_sync_player_snapshot"):
			nm_ex.call("request_sync_player_snapshot", false)
	return {
		"success": true,
		"jade_spent": jade_amount,
		"lt_gained": total_base_lt,
		"message": _lt("GLB_JADE_EXCHANGE_OK", [jade_amount, VatPham.format_linh_thach_price(total_base_lt)])
	}

func get_stone_rate(quality: String) -> int:
	var norm = normalize_quality(quality)
	return int(STONE_RATES.get(norm, 1))

# Đếm tổng giá trị Linh Thạch trong túi đồ (quy đổi ra điểm Hạ Phẩm)
# include_bound = true: tính cả Linh Thạch Khóa (dùng cho mua đồ NPC, trả phí tu luyện)
# include_bound = false: CHỈ tính Linh Thạch Không Khóa (dùng cho Nhà Đấu Giá / Giao dịch)
func count_all_linh_thach(include_bound: bool = true) -> int:
	var total_base_val := 0
	for item in inventory_slots:
		if item != null and item.get("type", "") == "Linh Thạch":
			var is_bound: bool = bool(item.get("is_bound", false))
			if not include_bound and is_bound:
				continue
			var q: String = str(item.get("quality", "Hạ phẩm"))
			var cnt: int = maxi(0, int(item.get("count", 0)))
			if cnt <= 0:
				continue
			var rate: int = get_stone_rate(q)
			total_base_val += cnt * rate
	return total_base_val

# Đếm riêng Linh Thạch Khóa và Không Khóa
func get_linh_thach_breakdown() -> Dictionary:
	var unbound_val := 0
	var bound_val := 0
	for item in inventory_slots:
		if item != null and item.get("type", "") == "Linh Thạch":
			var is_bound: bool = bool(item.get("is_bound", false))
			var q: String = str(item.get("quality", "Hạ phẩm"))
			var cnt: int = maxi(0, int(item.get("count", 0)))
			if cnt <= 0:
				continue
			var val: int = cnt * get_stone_rate(q)
			if is_bound:
				bound_val += val
			else:
				unbound_val += val
	return {
		"unbound": unbound_val,
		"bound": bound_val,
		"total": unbound_val + bound_val,
		"tien_ngoc": tien_ngoc
	}

# Hoàn tiền thừa theo đúng mệnh giá lớn -> nhỏ (tránh xả hàng triệu viên Hạ phẩm)
func _refund_linh_thach_change(change: int, is_bound: bool) -> void:
	var rem := change
	for q in ["Tiên phẩm", "Cực phẩm", "Thượng phẩm", "Trung phẩm", "Hạ phẩm"]:
		if rem <= 0:
			break
		var rate: int = get_stone_rate(q)
		var q_cnt: int = int(floor(float(rem) / float(rate)))
		if q_cnt > 0:
			add_linh_thach(q_cnt, q, is_bound)
			rem -= q_cnt * rate

# Trừ Linh Thạch theo tổng giá trị (tự động ưu tiên trừ Linh Thạch Khóa trước nếu include_bound=true)
# include_bound = false: BẮT BUỘC chỉ được trừ Linh Thạch Không Khóa (Giao dịch Nhà Đấu Giá)
func spend_linh_thach(amount: int, include_bound: bool = true) -> bool:
	if amount <= 0:
		return true
	if count_all_linh_thach(include_bound) < amount:
		return false

	var remaining := amount

	# Đợt 1: Nếu cho phép dùng đồ khóa, ưu tiên trừ hết các cọc Linh Thạch Khóa từ phẩm thấp đến cao
	if include_bound:
		for target_q in ["Hạ phẩm", "Trung phẩm", "Thượng phẩm", "Cực phẩm", "Tiên phẩm"]:
			if remaining <= 0: break
			var rate = get_stone_rate(target_q)
			for i in range(inventory_slots.size()):
				if remaining <= 0: break
				var it = inventory_slots[i]
				if it != null and it.get("type", "") == "Linh Thạch" and bool(it.get("is_bound", false)):
					if normalize_quality(str(it.get("quality", "Hạ phẩm"))) == target_q:
						var cnt = maxi(0, int(it.get("count", 0)))
						if cnt <= 0:
							inventory_slots[i] = null
							continue
						var item_val = cnt * rate
						if item_val <= remaining:
							remaining -= item_val
							inventory_slots[i] = null
						else:
							var stones_needed = int(ceil(float(remaining) / float(rate)))
							var val_spent = stones_needed * rate
							var change = val_spent - remaining
							var left_cnt: int = cnt - stones_needed
							if left_cnt <= 0:
								inventory_slots[i] = null
							else:
								it["count"] = left_cnt
							remaining = 0
							if change > 0:
								_refund_linh_thach_change(change, true)

	# Đợt 2: Trừ Linh Thạch Không Khóa (từ phẩm thấp đến cao)
	for target_q in ["Hạ phẩm", "Trung phẩm", "Thượng phẩm", "Cực phẩm", "Tiên phẩm"]:
		if remaining <= 0: break
		var rate = get_stone_rate(target_q)
		for i in range(inventory_slots.size()):
			if remaining <= 0: break
			var it = inventory_slots[i]
			if it != null and it.get("type", "") == "Linh Thạch" and not bool(it.get("is_bound", false)):
				if normalize_quality(str(it.get("quality", "Hạ phẩm"))) == target_q:
					var cnt = maxi(0, int(it.get("count", 0)))
					if cnt <= 0:
						inventory_slots[i] = null
						continue
					var item_val = cnt * rate
					if item_val <= remaining:
						remaining -= item_val
						inventory_slots[i] = null
					else:
						var stones_needed = int(ceil(float(remaining) / float(rate)))
						var val_spent = stones_needed * rate
						var change = val_spent - remaining
						var left_cnt: int = cnt - stones_needed
						if left_cnt <= 0:
							inventory_slots[i] = null
						else:
							it["count"] = left_cnt
						remaining = 0
						if change > 0:
							_refund_linh_thach_change(change, false)

	_notify_character_ui_refresh()
	if remaining == 0:
		mark_inventory_dirty(false)
	return (remaining == 0)

# Hàm tiện ích thêm Linh Thạch vào túi đồ với quy định rõ Khóa hay Không Khóa
func add_linh_thach(amount: int, quality: String = "Hạ phẩm", is_bound: bool = false) -> bool:
	if amount <= 0:
		return false
	var norm_q = VatPham.clamp_spirit_stone_quality(quality)
	var item_name = norm_q + " Linh Thạch" + (" (Khóa)" if is_bound else "")
	return add_item_to_inventory({
		"name": item_name,
		"type": "Linh Thạch",
		"quality": norm_q,
		"count": amount,
		"is_bound": is_bound,
		"description": _lt("GLB_LT_DESC_BASE") + (_lt("GLB_LT_DESC_BOUND") if is_bound else _lt("GLB_LT_DESC_UNBOUND"))
	})

# Định dạng tiền tệ hiển thị theo đúng tỷ lệ x10 của STONE_RATES (1 Tiên = 10 Cực = 100 Thượng = 1,000 Trung = 10,000 Hạ)
func format_currency_breakdown(base_amount: int) -> String:
	if base_amount <= 0:
		return _lt("GLB_LT_ZERO_HA")
	var res := ""
	var rem: int = base_amount

	var tien: int = int(floori(rem / 10000.0))
	rem %= 10000
	var cuc: int = int(floori(rem / 1000.0))
	rem %= 1000
	var thuong: int = int(floori(rem / 100.0))
	rem %= 100
	var trung: int = int(floori(rem / 10.0))
	rem %= 10
	var ha: int = rem

	if tien > 0: res += _lt("GLB_LT_TIER_TIEN", [tien])
	if cuc > 0: res += _lt("GLB_LT_TIER_CUC", [cuc])
	if thuong > 0: res += _lt("GLB_LT_TIER_THUONG", [thuong])
	if trung > 0: res += _lt("GLB_LT_TIER_TRUNG", [trung])
	if ha > 0 or res.is_empty(): res += _lt("GLB_LT_TIER_HA", [ha])
	return res.strip_edges()

func show_announcement(text: String, color: Color = Color.WHITE) -> void:
	var tree := get_tree()
	if tree:
		var p := tree.get_first_node_in_group("player")
		if is_instance_valid(p) and p.has_method("show_floating_text"):
			var pos: Variant = p.global_position + Vector3(0.0, 2.2, 0.0) if p is Node3D else p.global_position
			p.call("show_floating_text", pos, text, color)
	print("[Announcement] ", text)

func _notify_character_ui_refresh() -> void:
	var tree := get_tree()
	if not tree or not tree.current_scene:
		return
	var ui = tree.current_scene.get_node_or_null("CharacterUI")
	if not ui:
		ui = tree.current_scene.find_child("CharacterUI", true, false)
	if ui:
		if ui.has_method("refresh_inventory_ui"):
			ui.refresh_inventory_ui()
		elif ui.has_method("refresh_ui"):
			ui.refresh_ui()
		if ui.has_method("_refresh_outfit_section"):
			ui.call("_refresh_outfit_section")

const ONLINE_CACHE_FILE: String = "user://online_cache_save.json"
var current_account_id: String = ""
var save_revision: int = 0
var _last_cache_write_ms: int = 0

func bump_save_revision() -> int:
	save_revision += 1
	return save_revision

## Cập nhật túi đồ tại chỗ theo kho chuẩn do Server xác thực (bảo toàn 100% tham chiếu CharacterUI.inventory_slots!)
func apply_server_inventory_slots(server_slots: Array, server_rev: int = 0) -> void:
	if inventory_slots.size() < MAX_INVENTORY_SLOTS:
		inventory_slots.resize(MAX_INVENTORY_SLOTS)
	for i in range(MAX_INVENTORY_SLOTS):
		if i < server_slots.size() and server_slots[i] is Dictionary and not (server_slots[i] as Dictionary).is_empty():
			inventory_slots[i] = VatPham.normalize_equipment_item((server_slots[i] as Dictionary).duplicate(true))
		else:
			inventory_slots[i] = null
	if server_rev > save_revision:
		save_revision = server_rev
	_notify_character_ui_refresh()
	if get_meta("has_authenticated", false):
		save_online_cache()

func _safe_dict(val: Variant) -> Dictionary:
	return (val as Dictionary) if (val is Dictionary) else {}

func _count_equipped_slots_in_dict(data: Dictionary) -> int:
	var eq: Dictionary = _safe_dict(data.get("equipment", {}))
	var cnt: int = 0
	for k in ["phap_bao", "y_phuc", "non_mao", "phu_kien", "giay", "tran_ban", "cong_phap"]:
		var item_d: Dictionary = _safe_dict(eq.get(k, {}))
		if not item_d.is_empty():
			cnt += 1
	return cnt

func reset_session_state_for_login() -> void:
	save_revision = 0
	_last_cache_write_ms = 0
	player_name = "Đạo Hữu"
	gender = "Nam"
	player_hp = 100
	player_mp = 100
	player_exp = 0
	max_exp = 100
	realm_index = 0
	sub_layer = 1
	is_ready_for_tribulation = false
	selected_class = "Kiếm Tu"
	active_realm_suppression = ""
	inventory_slots.clear()
	inventory_slots.resize(MAX_INVENTORY_SLOTS)
	equipped_phap_bao.clear()
	equipped_y_phuc.clear()
	equipped_non_mao.clear()
	equipped_phu_kien.clear()
	equipped_giay.clear()
	equipped_tran_ban.clear()
	active_cong_phap = {
		"type": "Công Pháp",
		"name": "Hạ phẩm Khí Cảm Quyết",
		"quality": "Hạ phẩm",
		"hp_reg": 1,
		"mp_reg": 2,
		"exp_reg": 1,
		"atk_bonus": 2,
		"stat_label": "+2 ATK | Hồi 1 HP, 2 MP, 1 EXP/s"
	}
	perm_pill_data = {
		"hp": 0, "mp": 0, "atk": 0, "def": 0,
		"atk_speed": 0.0, "speed": 0.0, "used_by_realm": {}
	}
	unlocked_mounts.clear()
	mount_upgrade_levels.clear()
	active_mount_id = ""
	active_companion_pet_id = ""
	unlocked_outfits.clear()
	active_outfit_id = ""
	outfit_dye_index = -1
	collected_thien_dao_shards.clear()
	seen_khi_linh_guides.clear()
	_notify_character_ui_refresh()

func mark_inventory_dirty(immediate: bool = false) -> void:
	if not get_meta("has_authenticated", false):
		return
	var now_ms: int = Time.get_ticks_msec()
	if immediate or (now_ms - _last_cache_write_ms) >= 600:
		bump_save_revision()
		save_online_cache()
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("schedule_sync_player_snapshot"):
		nm.call("schedule_sync_player_snapshot", immediate)

func _get_account_cache_path(acc_id: String = "") -> String:
	var clean := (acc_id if not acc_id.is_empty() else current_account_id).strip_edges().validate_filename()
	if clean.is_empty():
		return ONLINE_CACHE_FILE
	return "user://online_cache_%s.json" % clean

func _write_json_atomic(target_path: String, json_txt: String) -> bool:
	var tmp_path: String = target_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if not f:
		f = FileAccess.open(target_path, FileAccess.WRITE)
		if not f:
			return false
		f.store_string(json_txt)
		f.close()
		return true
	f.store_string(json_txt)
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(target_path))
	if err != OK:
		var f2 := FileAccess.open(target_path, FileAccess.WRITE)
		if f2:
			f2.store_string(json_txt)
			f2.close()
	return true

# Lưu đệm an toàn cục bộ theo từng tài khoản (không ghi đè tiền tệ/ngoại trang chưa sở hữu trên Server)
func save_online_cache(force: bool = false) -> bool:
	if not force and (not get_meta("has_authenticated", false) or current_account_id.strip_edges().is_empty()):
		return false
	var payload: Dictionary = export_save_data()
	payload["cached_at_unix"] = int(Time.get_unix_time_from_system())
	var json_txt: String = JSON.stringify(payload)
	var ok := _write_json_atomic(ONLINE_CACHE_FILE, json_txt)
	var acc_path := _get_account_cache_path()
	if acc_path != ONLINE_CACHE_FILE:
		_write_json_atomic(acc_path, json_txt)
	if ok:
		_last_cache_write_ms = Time.get_ticks_msec()
	return ok

func load_online_cache(acc_id: String = "") -> Dictionary:
	var paths: Array[String] = []
	var acc_path := _get_account_cache_path(acc_id)
	if acc_path != ONLINE_CACHE_FILE:
		paths.append(acc_path)
	paths.append(ONLINE_CACHE_FILE)
	for path in paths:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if not f:
			continue
		var raw: String = f.get_as_text()
		f.close()
		if raw.strip_edges().is_empty():
			continue
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			var d := parsed as Dictionary
			var target_acc := (acc_id if not acc_id.is_empty() else current_account_id).strip_edges().validate_filename()
			var cached_acc := str(d.get("account_id", "")).strip_edges().validate_filename()
			if not target_acc.is_empty() and not cached_acc.is_empty() and cached_acc != target_acc:
				continue
			return d
	return {}

func _calc_realm_progress_score(data: Dictionary) -> int:
	var st: Dictionary = data.get("stats", {}) if data.get("stats") is Dictionary else {}
	var r_idx: int = int(st.get("realm_index", 0))
	var s_lay: int = int(st.get("sub_layer", 1))
	return r_idx * 100 + s_lay

func is_snapshot_newer_than(cand: Dictionary, base: Dictionary) -> bool:
	if cand.is_empty():
		return false
	if base.is_empty():
		return true
	var c_score: int = _calc_realm_progress_score(cand)
	var b_score: int = _calc_realm_progress_score(base)
	if c_score != b_score:
		return c_score > b_score
	var c_rev: int = int(cand.get("save_revision", 0))
	var b_rev: int = int(base.get("save_revision", 0))
	if c_rev != b_rev and (c_rev > 0 or b_rev > 0):
		return c_rev > b_rev
	var c_eq: int = _count_equipped_slots_in_dict(cand)
	var b_eq: int = _count_equipped_slots_in_dict(base)
	if c_eq != b_eq:
		return c_eq > b_eq
	var c_st: Dictionary = _safe_dict(cand.get("stats", {}))
	var b_st: Dictionary = _safe_dict(base.get("stats", {}))
	var c_exp: int = int(c_st.get("exp", 0))
	var b_exp: int = int(b_st.get("exp", 0))
	if c_exp != b_exp:
		return c_exp > b_exp
	return int(cand.get("saved_at_unix", cand.get("cached_at_unix", 0))) > int(base.get("saved_at_unix", base.get("cached_at_unix", 0)))

# Khôi phục an toàn tùy chọn hình ảnh cục bộ (KHÔNG bao giờ tin/khôi phục tien_ngoc hay ngoại trang chưa sở hữu từ cache)
func restore_visual_preferences_from_cache() -> bool:
	var cache: Dictionary = load_online_cache()
	if cache.is_empty():
		return false
	var changed: bool = false
	if outfit_dye_index < 0 and cache.has("outfit_dye_index"):
		var cached_dye: int = int(cache.get("outfit_dye_index", -1))
		if cached_dye >= 0 and cached_dye < OutfitDye3D.OUTFIT_PRESETS.size():
			outfit_dye_index = cached_dye
			changed = true
	if active_outfit_id.is_empty() and cache.has("active_outfit_id"):
		var cached_oid: String = str(cache.get("active_outfit_id", ""))
		if cached_oid == "default" or (not cached_oid.is_empty() and (cached_oid in unlocked_outfits)):
			active_outfit_id = cached_oid
			changed = true
	return changed

func export_save_data() -> Dictionary:
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var sm := get_node_or_null("/root/SocialManager")
	return {
		"version": 2,
		"account_id": current_account_id,
		"save_revision": save_revision,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"stats": {
			"name": player_name,
			"gender": gender,
			"hp": player_hp,
			"mp": player_mp,
			"exp": player_exp,
			"max_exp": max_exp,
			"realm_index": realm_index,
			"sub_layer": sub_layer,
			"is_ready_for_tribulation": is_ready_for_tribulation,
			"selected_class": selected_class,
			"active_realm_suppression": active_realm_suppression
		},
		"arena": {
			"highest_cleared": arena_highest_cleared,
			"daily_attempts": arena_daily_attempts,
			"last_reset_date": arena_last_reset_date,
			"pvp_points": pvp_points,
			"pvp_wins": pvp_wins,
			"pvp_losses": pvp_losses,
			"pvp_top_rank": pvp_top_rank,
			"pvp_daily_top100_claimed_date": pvp_daily_top100_claimed_date,
			"pvp_top100_records": pvp_top100_records.duplicate(true)
		},
		"perm_pill_data": perm_pill_data.duplicate(true),
		"inventory_slots": inventory_slots.duplicate(true),
		"equipment": {
			"phap_bao": equipped_phap_bao.duplicate(true),
			"y_phuc": equipped_y_phuc.duplicate(true),
			"non_mao": equipped_non_mao.duplicate(true),
			"phu_kien": equipped_phu_kien.duplicate(true),
			"giay": equipped_giay.duplicate(true),
			"tran_ban": equipped_tran_ban.duplicate(true),
			"cong_phap": active_cong_phap.duplicate(true)
		},
		"bounty_state": get_meta("bounty_state", {}).duplicate(true),
		"quest_data": get_meta("quest_data", {}).duplicate(true),
		"sect_data": get_meta("sect_data", {}).duplicate(true),
		"online_systems": osm.call("export_sync_data") if (osm and osm.has_method("export_sync_data")) else {},
		"social_data": sm.call("export_sync_data") if (sm and sm.has_method("export_sync_data")) else {},
		"tien_ngoc": tien_ngoc,
		"mounts": {
			"unlocked": unlocked_mounts.duplicate(),
			"levels": mount_upgrade_levels.duplicate(true),
			"active": active_mount_id,
			"companion_pet": active_companion_pet_id
		},
		"unlocked_outfits": unlocked_outfits.duplicate(),
		"active_outfit_id": active_outfit_id,
		"outfit_dye_index": outfit_dye_index,
		"collected_thien_dao_shards": collected_thien_dao_shards.duplicate(),
		"seen_khi_linh_guides": seen_khi_linh_guides.duplicate(),
		"current_bi_canh_realm": current_bi_canh_realm
	}

func import_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	var acc_in := str(data.get("account_id", "")).strip_edges().validate_filename()
	if not acc_in.is_empty():
		current_account_id = acc_in
	save_revision = maxi(save_revision, int(data.get("save_revision", 0)))
	var st: Dictionary = _safe_dict(data.get("stats", {}))
	if st.has("name"):
		player_name = str(st.get("name", "Đạo Hữu"))
	if st.has("gender"):
		gender = str(st.get("gender", "Nam"))
	player_hp = int(st.get("hp", 100))
	player_mp = int(st.get("mp", 100))
	player_exp = int(st.get("exp", 0))
	max_exp = int(st.get("max_exp", 100))
	realm_index = clampi(int(st.get("realm_index", 0)), 0, REALM_NAMES.size() - 1)
	sub_layer = clampi(int(st.get("sub_layer", 1)), 1, 9)
	is_ready_for_tribulation = bool(st.get("is_ready_for_tribulation", false))
	selected_class = str(st.get("selected_class", "Kiếm Tu"))
	active_realm_suppression = str(st.get("active_realm_suppression", ""))

	var ar: Dictionary = _safe_dict(data.get("arena", {}))
	arena_highest_cleared = int(ar.get("highest_cleared", 0))
	arena_daily_attempts = int(ar.get("daily_attempts", 3))
	arena_last_reset_date = str(ar.get("last_reset_date", ""))
	pvp_points = int(ar.get("pvp_points", 1000))
	pvp_wins = int(ar.get("pvp_wins", 0))
	pvp_losses = int(ar.get("pvp_losses", 0))
	pvp_top_rank = clampi(int(ar.get("pvp_top_rank", 100)), 1, 100)
	pvp_daily_top100_claimed_date = str(ar.get("pvp_daily_top100_claimed_date", ""))
	if ar.has("pvp_top100_records") and ar["pvp_top100_records"] is Dictionary:
		for k in (ar["pvp_top100_records"] as Dictionary).keys():
			var rec_v = ar["pvp_top100_records"][k]
			if rec_v is Dictionary:
				pvp_top100_records[str(k)] = (rec_v as Dictionary).duplicate(true)
	load_pvp_top100_shared()

	if data.has("perm_pill_data") and data["perm_pill_data"] is Dictionary:
		perm_pill_data = (data["perm_pill_data"] as Dictionary).duplicate(true)

	if data.has("inventory_slots") and data["inventory_slots"] is Array:
		var saved_slots: Array = data["inventory_slots"]
		inventory_slots.clear()
		for it in saved_slots:
			if it is Dictionary and not (it as Dictionary).is_empty():
				inventory_slots.append(VatPham.normalize_equipment_item(it))
			else:
				inventory_slots.append(null)
		if inventory_slots.size() < MAX_INVENTORY_SLOTS:
			inventory_slots.resize(MAX_INVENTORY_SLOTS)

	var eq: Dictionary = _safe_dict(data.get("equipment", {}))
	equipped_phap_bao = VatPham.normalize_equipment_item(_safe_dict(eq.get("phap_bao", {})))
	equipped_y_phuc = VatPham.normalize_equipment_item(_safe_dict(eq.get("y_phuc", {})))
	equipped_non_mao = VatPham.normalize_equipment_item(_safe_dict(eq.get("non_mao", {})))
	equipped_phu_kien = VatPham.normalize_equipment_item(_safe_dict(eq.get("phu_kien", {})))
	equipped_giay = VatPham.normalize_equipment_item(_safe_dict(eq.get("giay", {})))
	equipped_tran_ban = VatPham.normalize_equipment_item(_safe_dict(eq.get("tran_ban", {})))
	var cp_in: Dictionary = _safe_dict(eq.get("cong_phap", {}))
	if not cp_in.is_empty():
		active_cong_phap = cp_in.duplicate(true)
	elif eq.has("cong_phap"):
		active_cong_phap = {}

	if data.has("bounty_state") and data["bounty_state"] is Dictionary:
		set_meta("bounty_state", (data["bounty_state"] as Dictionary).duplicate(true))
	else:
		remove_meta("bounty_state")
	if data.has("quest_data") and data["quest_data"] is Dictionary:
		set_meta("quest_data", (data["quest_data"] as Dictionary).duplicate(true))
	else:
		remove_meta("quest_data")
	if data.has("sect_data") and data["sect_data"] is Dictionary:
		set_meta("sect_data", (data["sect_data"] as Dictionary).duplicate(true))
	else:
		remove_meta("sect_data")
	if data.has("tien_ngoc"):
		tien_ngoc = int(data.get("tien_ngoc", 0))
	if data.has("current_bi_canh_realm"):
		current_bi_canh_realm = str(data.get("current_bi_canh_realm", "Hạ Giới"))
	unlocked_mounts.clear()
	mount_upgrade_levels.clear()
	active_mount_id = ""
	active_companion_pet_id = ""
	if data.has("mounts") and data["mounts"] is Dictionary:
		var md: Dictionary = data["mounts"]
		var u_arr = md.get("unlocked", [])
		if u_arr is Array:
			for mid in u_arr:
				var s_mid := str(mid)
				if not s_mid.is_empty() and not (s_mid in unlocked_mounts):
					unlocked_mounts.append(s_mid)
		var lv_dict = md.get("levels", {})
		if lv_dict is Dictionary:
			for mk in (lv_dict as Dictionary).keys():
				mount_upgrade_levels[str(mk)] = clampi(int(lv_dict[mk]), 1, MAX_MOUNT_LEVEL)
		active_mount_id = str(md.get("active", ""))
		active_companion_pet_id = str(md.get("companion_pet", ""))
	unlocked_outfits.clear()
	var u_outfits = data.get("unlocked_outfits", [])
	if u_outfits is Array:
		for oid in u_outfits:
			var s_oid := str(oid)
			if not s_oid.is_empty() and not (s_oid in unlocked_outfits):
				unlocked_outfits.append(s_oid)
	var raw_active_oid: String = str(data.get("active_outfit_id", ""))
	if raw_active_oid.is_empty() or raw_active_oid == "default" or (raw_active_oid in unlocked_outfits):
		active_outfit_id = raw_active_oid
	else:
		active_outfit_id = ""
	outfit_dye_index = clampi(int(data.get("outfit_dye_index", -1)), -1, OutfitDye3D.OUTFIT_PRESETS.size() - 1)
	collected_thien_dao_shards.clear()
	var s_shards = data.get("collected_thien_dao_shards", [])
	if s_shards is Array:
		for sh_id in s_shards:
			var s_clean := str(sh_id).strip_edges()
			if not s_clean.is_empty() and not (s_clean in collected_thien_dao_shards):
				collected_thien_dao_shards.append(s_clean)
	seen_khi_linh_guides.clear()
	var s_guides = data.get("seen_khi_linh_guides", [])
	if s_guides is Array:
		for g_id in s_guides:
			var g_clean := str(g_id).strip_edges()
			if not g_clean.is_empty() and not (g_clean in seen_khi_linh_guides):
				seen_khi_linh_guides.append(g_clean)

	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm and osm.has_method("import_sync_data"):
		var os_dict: Dictionary = data.get("online_systems", {}) if data.get("online_systems") is Dictionary else {}
		if not os_dict.is_empty():
			osm.call("import_sync_data", os_dict, false)
	var sm := get_node_or_null("/root/SocialManager")
	if sm and sm.has_method("import_sync_data"):
		var sd_dict: Dictionary = data.get("social_data", {}) if data.get("social_data") is Dictionary else {}
		if not sd_dict.is_empty():
			sm.call("import_sync_data", sd_dict)

	var qm = get_node_or_null("/root/QuestManager")
	if qm and qm.has_method("reload_quest_data"):
		qm.reload_quest_data()
	_notify_character_ui_refresh()

func _exit_tree() -> void:
	GameSFX.cleanup_on_exit()
	CustomAnimations3D._jump_fbx_cache.clear()
	CustomAnimations3D._jump_anim_cache.clear()
	CustomAnimations3D._custom_glb_cache.clear()
	CustomAnimations3D._custom_retarget_cache.clear()