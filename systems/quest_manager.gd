class_name QuestManagerNode
extends CanvasLayer

signal quest_updated(quest_id: String)
signal quest_completed(quest_id: String)
signal quest_claimed(quest_id: String)

const STORY_QUESTS: Array[Dictionary] = [
	# ================= CHƯƠNG I: HẠ GIỚI — HUYỀN THIÊN VẪN LẠC (Luyện Khí -> Luyện Hư) =================
	{
		"id": "story_1",
		"name": "[Hồi 1] Xuyên Không Giáng Thế — Khí Linh Thức Tỉnh",
		"story_intro": "Hồn phách xuyên không rơi xuống Tiên Thành Tam Giới. Khí Linh bản mệnh thức tỉnh, dẫn lối trảm yêu nhập đạo!",
		"desc": "Tới Đại Truyền Tống Trận (phía Nam Quảng Trường) dịch chuyển ra Đại Đảo Hạ Giới — Đồng Bằng, trảm diệt 5 Thanh Phong Yêu Lang (có thể bật Auto). Xong mở Túi Đồ chạm vào đan thưởng để dùng.",
		"type": "kill_monster",
		"target": 5,
		"exp_reward": 220,
		"stone_reward": 65,
		"item_reward": {"name": "Hạ phẩm Tụ Nguyên Đan", "type": "Đan Dược", "quality": "Hạ phẩm", "count": 3, "hp_restore": 50, "exp_gain": 50}
	},
	{
		"id": "story_2",
		"name": "[Hồi 2] Tầm Linh Thu Thảo — Khai Thác Tứ Phương",
		"story_intro": "Thiên Đạo Đỉnh vỡ tan từ vạn cổ khiến linh mạch tản mát. Hãy thu thập linh thảo & khoáng thạch để tự luyện bảo vật.",
		"desc": "Thu thập 4 mỏ Thảo Dược, Khoáng Thạch hoặc Linh Thạch trên Đại Đảo Hạ Giới để tích lũy nguyên liệu Luyện Đan / Luyện Khí.",
		"type": "gather",
		"target": 4,
		"exp_reward": 380,
		"stone_reward": 120,
		"item_reward": {"name": "Trung phẩm Tụ Nguyên Đan", "type": "Đan Dược", "quality": "Trung phẩm", "count": 2, "hp_restore": 90, "exp_gain": 150}
	},
	{
		"id": "story_3",
		"name": "[Hồi 3] Cửu Thiên Dẫn Lôi — Trúc Cơ Nhập Đạo",
		"story_intro": "Tích tụ linh khí đạt Luyện Khí Tầng 9, bước lên Lôi Kiếp Đài đón thiên lôi tẩy tủy, chính thức bước vào tiên lộ!",
		"desc": "Tọa thiền tại Tiên Thành đạt Tầng 9 rồi tới Lôi Kiếp Đài đột phá Trúc Cơ Kỳ (Mở khóa Chiêu 2, Ngự Khí Phi Hành, Tông Môn & Tổ Đội!).",
		"type": "realm",
		"target": 1,
		"exp_reward": 850,
		"stone_reward": 260,
		"item_reward": {"name": "Thượng phẩm Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Thượng phẩm", "stat_type": "atk_bonus", "atk_bonus": 30, "stat_label": "+30 ATK"}
	},
	{
		"id": "story_4",
		"name": "[Hồi 4] Bách Nghệ Tiên Thành — Khai Lò Luyện Chế",
		"story_intro": "Đạt Trúc Cơ Kỳ, đạo hữu đã có thể ngự khí phi hành khắp thành. Hãy học luyện đan, rèn giáp và khắc trận cùng tam đại trưởng lão!",
		"desc": "Gặp Dược Lão (Luyện Đan), Thiết Tâm Chân Nhân (Luyện Khí & Cường Hóa) hoặc Huyền Cơ Trưởng Lão (Luyện Trận) luyện chế thành công 3 lần.",
		"type": "craft",
		"target": 3,
		"exp_reward": 1600,
		"stone_reward": 480,
		"item_reward": {"name": "Thượng phẩm Giáp Huyết Long", "type": "Y Phục", "quality": "Thượng phẩm", "stat_type": "hp_bonus", "hp_bonus": 240, "stat_label": "+240 MAX_HP"}
	},
	{
		"id": "story_5",
		"name": "[Hồi 5] Kim Đan Đại Đạo — Khai Mở Lôi Đài & Ngự Thú",
		"story_intro": "Ngưng tụ Kim Đan giữa đan điền! Từ đây Lôi Đài 42 Tầng, Công Pháp và đường săn Vương Thú bắt Thú Cưỡi chính thức khai mở!",
		"desc": "Tu luyện đạt Trúc Cơ Tầng 9 rồi độ kiếp đột phá Kim Đan Kỳ (Mở khóa Chiêu 3, Lôi Đài 42 Tầng & Top 100, Công Pháp và săn Vương Thú thu phục Thú Cưỡi!).",
		"type": "realm",
		"target": 2,
		"exp_reward": 2600,
		"stone_reward": 750,
		"item_reward": {"name": "Cực phẩm Sát Thần Trận Bàn", "type": "Trận Bàn", "quality": "Cực phẩm", "stat_type": "atk_bonus", "atk_bonus": 56, "stat_label": "+56 ATK"}
	},
	{
		"id": "story_6",
		"name": "[Hồi 6] Liệp Sát Yêu Vương — Thu Phục Linh Thú",
		"story_intro": "Đạt Kim Đan Kỳ mới đủ thực lực đơn đấu Yêu Vương Trấn Góc, đoạt Mảnh Thiên Đạo Hạ Giới và thu phục Thú Cưỡi!",
		"desc": "Thử sức Lôi Đài nhận Công Pháp, rồi trảm sát 2 Yêu Vương Trấn Góc tại 4 vùng Đại Đảo Hạ Giới (Đồng Bằng, Rừng Rậm, Đầm Lầy, Sa Mạc) để lấy Yêu Đan, Mảnh Thiên Đạo & cơ hội thu phục Thú Cưỡi!",
		"type": "kill_boss",
		"target": 2,
		"exp_reward": 3600,
		"stone_reward": 1000,
		"item_reward": {"name": "Thượng phẩm Cuồng Lực Đan", "type": "Đan Dược", "quality": "Thượng phẩm", "count": 2, "perm_atk": 6, "exp_gain": 450}
	},
	{
		"id": "story_7",
		"name": "[Hồi 7] Đầm Lầy Trừ Tà — Quét Sạch Độc Yêu",
		"story_intro": "Ma khí từ vùng Đầm Lầy Đông-Bắc trên Đại Đảo Hạ Giới đang hội tụ về Thiên Ma Huyết Đài. Hãy quét sạch yêu vật mở đường tiến vào Tâm Đảo!",
		"desc": "Tới vùng Đầm Lầy (Đông-Bắc Đại Đảo Hạ Giới, hoặc dịch chuyển qua Đại Truyền Tống Trận), tiêu diệt 20 yêu thú để mở đường tiến vào Thiên Ma Huyết Đài.",
		"type": "kill_monster",
		"target": 20,
		"exp_reward": 5200,
		"stone_reward": 1400,
		"item_reward": {"name": "Cực phẩm Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Cực phẩm", "stat_type": "atk_bonus", "atk_bonus": 70, "stat_label": "+70 ATK"}
	},
	{
		"id": "story_8",
		"name": "[Hồi 8] Nguyên Anh Xuất Khiếu — Quyết Chiến Thiên Ma Đảo",
		"story_intro": "Phá Đan thành Anh mở khóa Tuyệt Chiêu 4 & Linh Sủng đồng hành! Tiến công Thiên Ma Huyết Đài giữa tâm Đại Đảo Hạ Giới trấn áp Ma Quân!",
		"desc": "Đột phá Nguyên Anh Kỳ (Mở khóa Đại Chiêu 4 & Linh Sủng) và chinh phạt 4 Yêu Vương / Ma Quân trên Đại Đảo Hạ Giới.",
		"type": "kill_boss",
		"target": 4,
		"exp_reward": 8500,
		"stone_reward": 2200,
		"item_reward": {"name": "Cực phẩm Cuồng Lực Đan", "type": "Đan Dược", "quality": "Cực phẩm", "count": 2, "perm_atk": 14, "exp_gain": 1200}
	},
	{
		"id": "story_9",
		"name": "[Hồi 9] Hóa Thần Pháp Tướng — Phi Thăng Thượng Giới",
		"story_intro": "Đạt Hóa Thần ngưng tụ Pháp Tướng uy chấn thiên địa, rồi vượt 9 đạo Cửu Tiêu Thần Lôi phá toái hư không lên Thượng Giới!",
		"desc": "Đột phá Hóa Thần Kỳ (Mở khóa Pháp Tướng Cảnh Giới!), sau đó độ kiếp đạt Luyện Hư Kỳ và mở Đại Truyền Tống Trận chuyển sang Thượng Giới!",
		"type": "realm",
		"target": 5,
		"exp_reward": 15000,
		"stone_reward": 1200,
		"item_reward": {"name": "Tiên phẩm Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Tiên phẩm", "stat_type": "atk_bonus", "atk_bonus": 175, "stat_label": "+175 ATK"}
	},

	# ================= CHƯƠNG II: THƯỢNG GIỚI — TÌM MẢNH THIÊN ĐẠO (Luyện Hư -> Tán Tiên) =================
	{
		"id": "story_10",
		"name": "[Hồi 10] Uy Áp Thượng Giới — Trảm Yêu Luyện Hư",
		"story_intro": "Thượng Giới linh khí đậm đặc gấp bội, Tà Tu ngự không hoành hành. Hãy lập uy trên Đại Đảo Thượng Giới!",
		"desc": "Mở Đại Truyền Tống Trận chuyển sang Đại Đảo Thượng Giới và tiêu diệt 35 yêu thú / Tà Tu Thượng Giới.",
		"type": "kill_monster",
		"target": 35,
		"exp_reward": 24000,
		"stone_reward": 1500,
		"item_reward": {"name": "Tiên phẩm Giáp Huyết Long", "type": "Y Phục", "quality": "Tiên phẩm", "stat_type": "hp_bonus", "hp_bonus": 1400, "stat_label": "+1400 MAX_HP"}
	},
	{
		"id": "story_11",
		"name": "[Hồi 11] Tầm Bảo Thượng Giới — Khai Thác Tiên Mạch",
		"story_intro": "Muốn rèn Tiên Phẩm đối kháng Thập Nhị Yêu Vương, cần gom đủ Tiên Thảo & Tinh Thiết từ những linh mạch cổ xưa.",
		"desc": "Khai thác 10 mỏ Linh Thạch, Tiên Thảo hoặc Tinh Thiết tại Thượng Giới.",
		"type": "gather",
		"target": 10,
		"exp_reward": 32000,
		"stone_reward": 1800,
		"item_reward": {"name": "Tiên phẩm Yêu Hoàng Nội Đan", "type": "Nguyên Liệu Boss", "quality": "Tiên phẩm", "count": 2}
	},
	{
		"id": "story_12",
		"name": "[Hồi 12] Hợp Luyện Tiên Phẩm — Rèn Bảo Định Đạo",
		"story_intro": "Dung hợp Yêu Đan Vương Thú cùng Tiên Khoáng để tạo nên bộ trang bị Tiên Phẩm sắc bén, sẵn sàng săn Thập Nhị Yêu Vương!",
		"desc": "Kết hợp Tiên Thảo/Tiên Khoáng cùng Yêu Đan Vương Thú để luyện chế thành công 6 vật phẩm tại Tiên Thành.",
		"type": "craft",
		"target": 6,
		"exp_reward": 45000,
		"stone_reward": 2200,
		"item_reward": {"name": "Tiên phẩm Cuồng Lực Đan", "type": "Đan Dược", "quality": "Tiên phẩm", "count": 2, "perm_atk": 35, "exp_gain": 4000}
	},
	{
		"id": "story_13",
		"name": "[Hồi 13] Thập Nhị Yêu Vương — Thu Thập Mảnh Thiên Đạo",
		"story_intro": "12 Mảnh Thiên Đạo rơi vào tay 12 Yêu Vương Tam Giới! Hãy trảm Yêu Vương thu thập ít nhất 6 Mảnh Thiên Đạo đánh thức đạo vận!",
		"desc": "Săn các Yêu Vương Trấn Góc tại Hạ Giới & Thượng Giới để thu thập đủ 6/12 Mảnh Thiên Đạo (mỗi Yêu Vương rơi mảnh riêng biệt!).",
		"type": "thien_dao_shards",
		"target": 6,
		"exp_reward": 68000,
		"stone_reward": 3000,
		"item_reward": {"name": "Hậu Thiên Linh Bảo Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Hậu Thiên Linh Bảo", "stat_type": "atk_bonus", "atk_bonus": 425, "stat_label": "+425 ATK"}
	},
	{
		"id": "story_14",
		"name": "[Hồi 14] Hỗn Độn Tiên Kiếp — Phi Thăng Tiên Giới",
		"story_intro": "Đạo vận hội tụ! Tu luyện đạt Độ Kiếp Tầng 9, vượt 9 đạo Hỗn Độn Tiên Kiếp phá mở cổng Tiên Giới!",
		"desc": "Tu luyện đạt Độ Kiếp Tầng 9, vượt 9 đạo Hỗn Độn Tiên Kiếp tại Lôi Kiếp Đài để tấn thăng Tán Tiên Kỳ và mở khóa Tiên Giới!",
		"type": "realm",
		"target": 9,
		"exp_reward": 120000,
		"stone_reward": 4200,
		"item_reward": {"name": "Hậu Thiên Linh Bảo Giáp Huyết Long", "type": "Y Phục", "quality": "Hậu Thiên Linh Bảo", "stat_type": "hp_bonus", "hp_bonus": 3400, "stat_label": "+3400 MAX_HP"}
	},

	# ================= CHƯƠNG III: TIÊN GIỚI — QUY TỤ THIÊN ĐẠO, CHỨNG THÁNH (Tán Tiên -> Thánh Nhân) =================
	{
		"id": "story_15",
		"name": "[Hồi 15] Chinh Phạt Cửu Trùng — Trảm Thần Thú Tiên Giới",
		"story_intro": "Đặt chân tới Tiên Giới Cửu Trùng Thiên, nơi tàn dư Thái Cổ Ma Long giấu 4 Mảnh Thiên Đạo tối thượng!",
		"desc": "Mở Đại Truyền Tống Trận chuyển sang Đại Đảo Tiên Giới, tiêu diệt 60 hung thú Tiên Giới.",
		"type": "kill_monster",
		"target": 60,
		"exp_reward": 200000,
		"stone_reward": 5500,
		"item_reward": {"name": "Tiên Thiên Linh Bảo Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Tiên Thiên Linh Bảo", "stat_type": "atk_bonus", "atk_bonus": 1050, "stat_label": "+1050 ATK"}
	},
	{
		"id": "story_16",
		"name": "[Hồi 16] Thái Cổ Tiên Mạch — Thu Thập Thần Tài",
		"story_intro": "Khai thác Hỗn Độn Thần Thiết & Bất Tử Thần Dược để đúc thành Tiên Thiên Linh Bảo và Thánh Khí chấn thế!",
		"desc": "Khai thác 18 mỏ Hỗn Độn Thần Thiết, Bất Tử Thần Dược và Tiên Tinh Thạch tại Tiên Giới.",
		"type": "gather",
		"target": 18,
		"exp_reward": 280000,
		"stone_reward": 6800,
		"item_reward": {"name": "Tiên Thiên Linh Bảo Chân Long Tinh Huyết", "type": "Nguyên Liệu Boss", "quality": "Tiên Thiên Linh Bảo", "count": 3}
	},
	{
		"id": "story_17",
		"name": "[Hồi 17] Vạn Cổ Ma Vương — Quy Tụ Thập Nhị Thiên Đạo",
		"story_intro": "Trảm diệt chư Yêu Vương & Ma Vương Tiên Giới, hợp nhất 12 Mảnh Thiên Đạo trùng đúc Thiên Đạo Đỉnh!",
		"desc": "Trảm sát 15 Yêu Vương / Thái Cổ Ma Vương tại Tiên Giới (sưu tầm trọn bộ 12 Mảnh Thiên Đạo!).",
		"type": "kill_boss",
		"target": 15,
		"exp_reward": 420000,
		"stone_reward": 8500,
		"item_reward": {"name": "Thánh Khí Thanh Vân Kiếm", "type": "Pháp Bảo", "quality": "Thánh Khí", "stat_type": "atk_bonus", "atk_bonus": 2600, "stat_label": "+2600 ATK"}
	},
	{
		"id": "story_18",
		"name": "[Hồi 18] Chứng Đạo Thánh Nhân — Vạn Kiếp Bất Diệt",
		"story_intro": "Từ kẻ xuyên không vô danh nay đã đứng trên đỉnh Tam Giới! Vượt kiếp cuối cùng, Chứng Đạo Thánh Nhân vạn cổ trường tồn!",
		"desc": "Đột phá cảnh giới tối cao Thánh Nhân Kỳ, độc bá Tam Giới Tu Tiên!",
		"type": "realm",
		"target": 13,
		"exp_reward": 1000000,
		"stone_reward": 12000,
		"item_reward": {"name": "Thánh Khí Hồng Mông Khai Thiên Điển", "type": "Công Pháp", "quality": "Thánh Khí", "atk_bonus": 1040, "hp_bonus": 13000, "hp_regen": 58, "mp_regen": 140, "exp_regen": 48, "stat_label": "+1040 ATK, +13000 HP | Hồi 58 HP, 140 MP, 48 EXP/s"}
	}
]

# Nhiệm Vụ Tông Môn / Treo Thưởng (giá trị quy chuẩn Hạ phẩm LT Khóa, tối đa 10 lần/ngày chống lạm phát!)
const MAX_DAILY_BOUNTIES: int = 10
const BOUNTY_QUESTS: Array[Dictionary] = [
	{"id": "ha_1", "tab": "Hạ Giới", "min_realm": 0, "title": "Trừ Yêu Thanh Vân Sơn", "desc": "Tiêu diệt 5 yêu thú bất kỳ.", "target_kills": 5, "reward_stones": 25, "reward_stone_qual": "Hạ phẩm", "reward_exp": 150, "reward_contrib": 15},
	{"id": "ha_2", "tab": "Hạ Giới", "min_realm": 0, "title": "Thanh Trừng Sơn Lâm", "desc": "Tiêu diệt 15 yêu thú Hạ Giới.", "target_kills": 15, "reward_stones": 70, "reward_stone_qual": "Hạ phẩm", "reward_exp": 500, "reward_contrib": 35},
	{"id": "thuong_1", "tab": "Thượng Giới", "min_realm": 5, "title": "Săn Yêu Vạn Yêu Sâm Lâm", "desc": "Tiêu diệt 10 yêu thú Thượng Giới.", "target_kills": 10, "reward_stones": 180, "reward_stone_qual": "Hạ phẩm", "reward_exp": 2500, "reward_contrib": 60},
	{"id": "thuong_2", "tab": "Thượng Giới", "min_realm": 5, "title": "Bình Định Yêu Triều", "desc": "Tiêu diệt 25 yêu thú Thượng Giới.", "target_kills": 25, "reward_stones": 420, "reward_stone_qual": "Hạ phẩm", "reward_exp": 6000, "reward_contrib": 120},
	{"id": "tien_1", "tab": "Tiên Giới", "min_realm": 10, "title": "Chinh Phạt Cửu Trùng Thiên", "desc": "Tiêu diệt 15 hung thú Tiên Giới.", "target_kills": 15, "reward_stones": 650, "reward_stone_qual": "Hạ phẩm", "reward_exp": 20000, "reward_contrib": 200},
	{"id": "tien_2", "tab": "Tiên Giới", "min_realm": 10, "title": "Trấn Áp Thái Cổ Ma Thần", "desc": "Tiêu diệt 30 hung thú Tiên Giới.", "target_kills": 30, "reward_stones": 1250, "reward_stone_qual": "Hạ phẩm", "reward_exp": 50000, "reward_contrib": 400}
]

var quest_progress: Dictionary = {}

# Scene Node References (từ quest_manager.tscn)
@onready var tracker_panel: PanelContainer = $TrackerPanel
@onready var tracker_vbox: VBoxContainer = $TrackerPanel/TrackerVBox
@onready var tracker_title_btn: Button = $TrackerPanel/TrackerVBox/HeaderHBox/TitleBtn
@onready var tracker_collapse_btn: Button = $TrackerPanel/TrackerVBox/HeaderHBox/CollapseBtn
@onready var tracker_content: VBoxContainer = $TrackerPanel/TrackerVBox/TrackerContent
@onready var story_track_lbl: Label = $TrackerPanel/TrackerVBox/TrackerContent/StoryTrackLabel
@onready var sect_track_lbl: Label = $TrackerPanel/TrackerVBox/TrackerContent/SectTrackLabel
@onready var bounty_track_lbl: Label = $TrackerPanel/TrackerVBox/TrackerContent/BountyTrackLabel

@onready var ui_panel: PanelContainer = $QuestWindow
@onready var btn_close: Button = $QuestWindow/MainVBox/HeaderHBox/CloseBtn
@onready var btn_tab_story: Button = $QuestWindow/MainVBox/TabHBox/BtnTabStory
@onready var btn_tab_bounty: Button = $QuestWindow/MainVBox/TabHBox/BtnTabBounty
@onready var list_vbox: VBoxContainer = $QuestWindow/MainVBox/ScrollList/QuestListVBox

var is_ui_open: bool = false
var current_tab: String = "story" # "story", "bounty"
var is_tracker_collapsed: bool = false

func _lt(key: String, fallback: String = "", args: Array = []) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		var r: String = str(loc.call("t", key, args))
		if not r.is_empty() and r != key:
			return r
	var out: String = fallback if not fallback.is_empty() else key
	for i in range(args.size()):
		out = out.replace("{%d}" % i, str(args[i]))
	return out

func _ltx(text: String) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _apply_static_localized_labels() -> void:
	if is_instance_valid(tracker_title_btn):
		tracker_title_btn.text = _lt("QM_TRK_BTN", "📜 [Nhiệm Vụ]")
	if is_instance_valid(ui_panel):
		var win_title := ui_panel.get_node_or_null("MainVBox/HeaderHBox/Title") as Label
		if win_title:
			win_title.text = _lt("QM_WIN_TITLE", "✦ TIÊN LỘ THIÊN THƯ - NHIỆM VỤ ✦")
	if is_instance_valid(btn_tab_story):
		btn_tab_story.text = _lt("QM_TAB_STORY", "📜 Cốt Truyện Cảnh Giới")
	if is_instance_valid(btn_tab_bounty):
		btn_tab_bounty.text = _lt("QM_TAB_SECT", "⛩ Nhiệm Vụ Tông Môn")

func _on_language_changed(_lang: String) -> void:
	_apply_static_localized_labels()
	_update_tracker_display()
	if is_ui_open:
		_refresh_quest_list()

func _ready() -> void:
	layer = 52
	_load_quest_data()
	_setup_scene_connections()
	if is_instance_valid(tracker_panel):
		tracker_panel.visible = false
	if is_instance_valid(ui_panel):
		UITheme.apply_ancient_window(ui_panel, Vector2(760, 490))
		UITheme.ensure_modal_backdrop(self, ui_panel)
		Global.register_focusable_ui(self, ui_panel)
		var qmv := ui_panel.get_node_or_null("MainVBox") as VBoxContainer
		if qmv and not qmv.get_node_or_null("XianxiaHeaderDivider"):
			var div := UITheme.make_header_divider()
			qmv.add_child(div)
			var qhb := qmv.get_node_or_null("HeaderHBox")
			if qhb:
				qmv.move_child(div, qhb.get_index() + 1)
	if is_instance_valid(btn_close):
		UITheme.apply_close_button(btn_close)
	var th: float = 40.0 if UITheme.is_mobile() else 34.0
	for tb in [btn_tab_story, btn_tab_bounty]:
		if is_instance_valid(tb):
			tb.custom_minimum_size = Vector2(0, th)
			tb.focus_mode = Control.FOCUS_NONE
			UITheme.apply_gold_button(tb, false)
	_apply_static_localized_labels()
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)
	sync_retroactive_progress(true)
	_update_tracker_display()

func _setup_scene_connections() -> void:
	if is_instance_valid(btn_close):
		btn_close.pressed.connect(close_quest_ui)
	if is_instance_valid(tracker_title_btn):
		tracker_title_btn.pressed.connect(toggle_quest_ui)
	if is_instance_valid(tracker_collapse_btn):
		tracker_collapse_btn.pressed.connect(_toggle_tracker_collapse)
	if is_instance_valid(btn_tab_story):
		btn_tab_story.pressed.connect(func(): _switch_tab("story"))
	if is_instance_valid(btn_tab_bounty):
		btn_tab_bounty.text = _lt("QM_TAB_SECT", "⛩ Nhiệm Vụ Tông Môn")
		btn_tab_bounty.pressed.connect(func(): _switch_tab("bounty"))

func _load_quest_data() -> void:
	quest_progress = {}
	if Global.has_meta("quest_data"):
		var data = Global.get_meta("quest_data")
		if data is Dictionary:
			quest_progress = (data.get("progress", {}) as Dictionary).duplicate(true)

	for q in STORY_QUESTS:
		if not quest_progress.has(q["id"]):
			quest_progress[q["id"]] = {"current": 0, "claimed": false}

func reload_quest_data() -> void:
	_load_quest_data()
	sync_retroactive_progress(true)
	_update_tracker_display()
	if is_ui_open:
		_refresh_quest_list()

func sync_retroactive_progress(silent: bool = false) -> void:
	var changed: bool = false
	var bag_gather_count: int = 0
	for slot_item in Global.inventory_slots:
		if slot_item is Dictionary:
			var t := str((slot_item as Dictionary).get("type", ""))
			if t in ["Thảo Dược", "Khoáng Thạch", "herb", "ore"]:
				bag_gather_count += maxi(1, int((slot_item as Dictionary).get("count", 1)))

	for q in STORY_QUESTS:
		var q_id: String = str(q["id"])
		var st: Dictionary = quest_progress.get(q_id, {"current": 0, "claimed": false})
		if bool(st.get("claimed", false)):
			continue
		var target_val: int = int(q["target"])
		var cur_val: int = int(st.get("current", 0))
		if q["type"] == "realm" and Global.realm_index >= target_val and cur_val < target_val:
			st["current"] = target_val
			quest_progress[q_id] = st
			changed = true
			quest_updated.emit(q_id)
		elif q["type"] == "thien_dao_shards":
			var sh_cnt: int = Global.get_thien_dao_shard_count()
			if sh_cnt > cur_val:
				st["current"] = mini(target_val, sh_cnt)
				quest_progress[q_id] = st
				changed = true
				quest_updated.emit(q_id)
				if st["current"] >= target_val:
					quest_completed.emit(q_id)
					if not silent:
						_on_quest_ready_to_claim(q)
		elif q_id == "story_2" and cur_val < target_val and bag_gather_count > cur_val:
			st["current"] = mini(target_val, bag_gather_count)
			quest_progress[q_id] = st
			changed = true
			quest_updated.emit(q_id)
			if st["current"] >= target_val:
				quest_completed.emit(q_id)
				if not silent:
					_on_quest_ready_to_claim(q)

	if changed:
		_save_quest_data()

func _is_quest_valid_for_current_realm(q: Dictionary) -> bool:
	var q_id: String = str(q.get("id", ""))
	var q_type: String = str(q.get("type", ""))
	var cur_tier: String = str(Global.current_bi_canh_realm)
	# Chương II (story_10..14): yêu cầu Thượng Giới / Tiên Giới cho nhiệm vụ đánh quái / thu thập
	if q_id in ["story_10", "story_11", "story_13"] and q_type in ["kill_monster", "kill_boss", "gather"]:
		return cur_tier in ["Thượng Giới", "Tiên Giới"]
	# Chương III (story_15..18): yêu cầu Tiên Giới cho nhiệm vụ đánh quái / thu thập
	if q_id in ["story_15", "story_16", "story_17"] and q_type in ["kill_monster", "kill_boss", "gather"]:
		return cur_tier == "Tiên Giới"
	return true

func _save_quest_data() -> void:
	var data = {
		"progress": quest_progress.duplicate(true)
	}
	Global.set_meta("quest_data", data)

func record_monster_kill(_monster_name: String = "", is_boss: bool = false) -> void:
	if is_boss:
		_add_progress_by_type("kill_boss", 1)
	else:
		_add_progress_by_type("kill_monster", 1)

func record_boss_kill(_boss_name: String = "", is_world_boss: bool = false) -> void:
	_add_progress_by_type("kill_boss", 1)
	if is_world_boss:
		_add_progress_by_type("kill_world_boss", 1)

func record_world_boss_kill() -> void:
	_add_progress_by_type("kill_world_boss", 1)
	_add_progress_by_type("kill_boss", 1)

func record_gather(_res_type: String = "") -> void:
	_add_progress_by_type("gather", 1)

func record_craft(_craft_type: String = "") -> void:
	_add_progress_by_type("craft", 1)

func record_thien_dao_shard_collected(total_shards: int) -> void:
	var changed: bool = false
	for q in STORY_QUESTS:
		if q["type"] == "thien_dao_shards":
			var q_id: String = str(q["id"])
			var st: Dictionary = quest_progress.get(q_id, {"current": 0, "claimed": false})
			if not bool(st.get("claimed", false)):
				var target_val: int = int(q["target"])
				var next_v: int = mini(target_val, total_shards)
				if next_v > int(st.get("current", 0)):
					st["current"] = next_v
					quest_progress[q_id] = st
					changed = true
					quest_updated.emit(q_id)
					if next_v >= target_val:
						quest_completed.emit(q_id)
						_on_quest_ready_to_claim(q)
	if changed:
		_save_quest_data()
		_update_tracker_display()
		if is_ui_open:
			_refresh_quest_list()

func record_realm_breakthrough(realm_idx: int) -> void:
	for q in STORY_QUESTS:
		if q["type"] == "realm":
			if realm_idx >= q["target"]:
				var st = quest_progress.get(q["id"], {"current": 0, "claimed": false})
				st["current"] = q["target"]
				quest_progress[q["id"]] = st
				quest_updated.emit(q["id"])
	_save_quest_data()
	_update_tracker_display()
	if is_ui_open:
		_refresh_quest_list()

func _add_progress_by_type(target_type: String, amount: int) -> void:
	var sect_mgr: Node = get_node_or_null("/root/SectManager")
	if sect_mgr != null and sect_mgr.has_method("on_progress"):
		sect_mgr.on_progress(target_type, amount)

	var changed = false
	for q in STORY_QUESTS:
		if q["type"] == target_type and _is_quest_valid_for_current_realm(q):
			var q_id = q["id"]
			var st = quest_progress.get(q_id, {"current": 0, "claimed": false})
			if not st.get("claimed", false) and st.get("current", 0) < q["target"]:
				st["current"] = min(q["target"], st.get("current", 0) + amount)
				quest_progress[q_id] = st
				changed = true
				quest_updated.emit(q_id)
				if st["current"] >= q["target"]:
					quest_completed.emit(q_id)
					_on_quest_ready_to_claim(q)

	if changed:
		_save_quest_data()
		_update_tracker_display()
		if is_ui_open:
			_refresh_quest_list()

func _get_active_player() -> Node:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
	var scene = get_tree().current_scene
	return scene.find_child("player", true, false) if scene else null

func _notify_player_floating(p: Node, msg: String, col: Color) -> void:
	if not is_instance_valid(p) or not p.has_method("show_floating_text"):
		return
	var pos: Variant = p.global_position if p is Node3D else (p.global_position + Vector2(0, -170))
	p.show_floating_text(pos, msg, col)

func _on_quest_ready_to_claim(q: Dictionary) -> void:
	GameSFX.play("rune", -3.0)
	var p = _get_active_player()
	_notify_player_floating(p, _lt("QM_READY_FLOAT", "✦ Hoàn thành: {0}!", [_ltx(str(q["name"]))]), Color(1.0, 0.9, 0.3))

func claim_reward(quest_id: String) -> bool:
	var q = _find_quest_by_id(quest_id)
	if q.is_empty():
		return false

	var st = quest_progress.get(quest_id, {})
	if st.get("current", 0) < q["target"] or st.get("claimed", false):
		return false

	st["claimed"] = true
	quest_progress[quest_id] = st
	_save_quest_data()

	# Give exp
	var exp_reward = q.get("exp_reward", 0)
	var stone_reward = q.get("stone_reward", 0)
	var p = _get_active_player()

	if exp_reward > 0 and p and p.has_method("add_exp"):
		p.add_exp(exp_reward)

	# Give linh thach (Khóa — tự quy đổi mệnh giá gọn tránh đầy ô túi)
	if stone_reward > 0:
		Global.add_linh_thach_value(stone_reward, true)

	# Give special item (chuẩn hóa & khớp hệ phái cho Pháp Bảo thưởng cốt truyện)
	var rewarded_item_name: String = ""
	if q.has("item_reward") and not q["item_reward"].is_empty():
		var it := _resolve_quest_reward_item(q["item_reward"])
		rewarded_item_name = str(it.get("name", ""))
		if p and p.has_method("collect_item"):
			p.collect_item(it)
		elif Global.has_method("add_item_to_inventory"):
			Global.add_item_to_inventory(it)

	GameSFX.play("heal", -2.0)
	var extra_it_str := (" | %s" % _ltx(rewarded_item_name)) if not rewarded_item_name.is_empty() else ""
	_notify_player_floating(p, _lt("QM_CLAIM_FLOAT", "✦ Nhận thưởng: +{0} Tu Vi, +{1} Linh Thạch{2}!", [exp_reward, stone_reward, extra_it_str]), Color(0.4, 1.0, 0.6))

	quest_claimed.emit(quest_id)
	_update_tracker_display()
	_refresh_quest_list()
	return true

func _resolve_quest_reward_item(raw_item: Dictionary) -> Dictionary:
	if raw_item.is_empty():
		return {}
	if str(raw_item.get("type", "")) == "Pháp Bảo":
		var q_str: String = str(raw_item.get("quality", "Hạ phẩm"))
		var matched: Dictionary = VatPham.create_class_matched_phap_bao(q_str, Global.selected_class, true)
		return VatPham.normalize_equipment_item(matched)
	return VatPham.normalize_equipment_item(raw_item)

func _find_quest_by_id(q_id: String) -> Dictionary:
	for q in STORY_QUESTS:
		if q["id"] == q_id: return q
	return {}

# ==============================================================================
# UI XÂY DỰNG: CỬA SỔ NHIỆM VỤ TIÊN HIỆP (GẮN LIỀN VỚI quest_manager.tscn)
# ==============================================================================
func toggle_quest_ui() -> void:
	if is_ui_open:
		close_quest_ui()
	else:
		open_quest_ui()

func open_quest_ui() -> void:
	is_ui_open = true
	sync_retroactive_progress(true)
	_update_tracker_display()
	if is_instance_valid(ui_panel):
		ui_panel.visible = true
		Global.bring_ui_to_front(self)
		_refresh_quest_list()
	GameSFX.play("equip", -6.0)

func close_quest_ui() -> void:
	is_ui_open = false
	if is_instance_valid(ui_panel):
		ui_panel.visible = false
	GameSFX.play("equip", -8.0)

func _switch_tab(tab_name: String) -> void:
	current_tab = tab_name
	if is_instance_valid(btn_tab_story):
		btn_tab_story.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40) if tab_name == "story" else Color(0.70, 0.80, 0.90))
	if is_instance_valid(btn_tab_bounty):
		btn_tab_bounty.add_theme_color_override("font_color", Color(1.0, 0.80, 0.35) if tab_name == "bounty" else Color(0.70, 0.80, 0.90))
	_refresh_quest_list()

func _refresh_quest_list() -> void:
	if not is_instance_valid(list_vbox):
		return
	for child in list_vbox.get_children():
		child.queue_free()

	if current_tab == "bounty":
		_build_bounty_list_rows()
		return

	for q in STORY_QUESTS:
		var q_id = q["id"]
		var st = quest_progress.get(q_id, {"current": 0, "claimed": false})
		var cur = st.get("current", 0)
		var target = q["target"]
		var claimed = st.get("claimed", false)
		var completed = cur >= target

		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_bg = StyleBoxFlat.new()
		card_bg.bg_color = Color(0.10, 0.14, 0.20, 0.90)
		card_bg.border_color = Color(0.85, 0.75, 0.35, 0.5) if not completed else Color(0.35, 1.0, 0.65, 0.8)
		card_bg.set_border_width_all(1)
		card_bg.set_corner_radius_all(6)
		card_bg.content_margin_left = 12
		card_bg.content_margin_right = 12
		card_bg.content_margin_top = 8
		card_bg.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", card_bg)
		list_vbox.add_child(card)

		var hbox = HBoxContainer.new()
		hbox.set("theme_override_constants/separation", 14)
		card.add_child(hbox)

		var info_vbox = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_vbox)

		# Name & Status
		var name_lbl = Label.new()
		name_lbl.text = _ltx(str(q["name"]))
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45) if not completed else Color(0.45, 1.0, 0.7))
		info_vbox.add_child(name_lbl)

		var desc_lbl = Label.new()
		desc_lbl.text = _ltx(str(q["desc"]))
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_vbox.add_child(desc_lbl)

		# Progress Bar
		var prog_bar = ProgressBar.new()
		prog_bar.custom_minimum_size = Vector2(260, 14)
		prog_bar.max_value = target
		prog_bar.value = cur
		prog_bar.show_percentage = false
		info_vbox.add_child(prog_bar)

		var prog_lbl = Label.new()
		prog_lbl.text = _lt("QM_PROG_LINE", "Tiến độ: {0} / {1}", [cur, target])
		prog_lbl.add_theme_font_size_override("font_size", 11)
		prog_lbl.add_theme_color_override("font_color", Color(0.65, 0.92, 1.0))
		info_vbox.add_child(prog_lbl)

		# Rewards info (đồng bộ icon 3D phối màu & hệ phái cho vật phẩm thưởng)
		var reward_str = _lt("QM_RWD_LINE", "Thưởng: +{0} Tu Vi, +{1} Linh Thạch", [q.get("exp_reward", 0), q.get("stone_reward", 0)])
		var resolved_it: Dictionary = {}
		if q.has("item_reward") and not q["item_reward"].is_empty():
			resolved_it = _resolve_quest_reward_item(q["item_reward"])
			reward_str += " | %s (%s)" % [_ltx(str(resolved_it.get("name", ""))), _ltx(str(resolved_it.get("quality", "Hạ phẩm")))]
		var reward_row = HBoxContainer.new()
		reward_row.add_theme_constant_override("separation", 6)
		info_vbox.add_child(reward_row)
		if not resolved_it.is_empty():
			var rw_icon = TextureRect.new()
			rw_icon.custom_minimum_size = Vector2(28, 28)
			rw_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rw_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rw_icon.texture = VatPham.get_item_texture(resolved_it)
			reward_row.add_child(rw_icon)
		var reward_lbl = Label.new()
		reward_lbl.text = reward_str
		reward_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reward_lbl.add_theme_font_size_override("font_size", 11)
		reward_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
		reward_row.add_child(reward_lbl)
		if not resolved_it.is_empty():
			var req_txt: String = _ltx(VatPham.format_class_requirement_text(resolved_it, Global.selected_class))
			if not req_txt.is_empty():
				var req_lbl = Label.new()
				req_lbl.text = req_txt
				req_lbl.add_theme_font_size_override("font_size", 10)
				req_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
				info_vbox.add_child(req_lbl)

		# Action Button
		var btn_act = Button.new()
		btn_act.custom_minimum_size = Vector2(140, 42)
		btn_act.focus_mode = Control.FOCUS_NONE
		if claimed:
			btn_act.text = _lt("OH_WF_CLAIMED_BTN", "✓ Đã Nhận")
			btn_act.disabled = true
			_style_gold_button(btn_act, Color(0.4, 0.4, 0.4))
		elif completed:
			btn_act.text = _lt("QM_BTN_CLAIM", "✦ Nhận Thưởng")
			_style_gold_button(btn_act, Color(0.95, 0.75, 0.2))
			var captured_id = q_id
			btn_act.pressed.connect(func(): claim_reward(captured_id))
		else:
			btn_act.text = _lt("QM_BTN_DOING", "Đang Làm...")
			btn_act.disabled = true
			_style_gold_button(btn_act, Color(0.25, 0.35, 0.45))
		hbox.add_child(btn_act)

func _build_bounty_list_rows() -> void:
	var b_state = Global.get_meta("bounty_state", {}) if Global.has_meta("bounty_state") else {}
	var player_realm: int = Global.realm_index
	for q in BOUNTY_QUESTS:
		var q_id = q["id"]
		var unlocked: bool = player_realm >= int(q.get("min_realm", 0))
		var st = b_state.get(q_id, {"status": "available", "kills": 0})
		var q_status: String = str(st.get("status", "available"))
		var cur_kills: int = int(st.get("kills", 0))
		var target_kills: int = int(q["target_kills"])
		var completed: bool = (q_status == "active" and cur_kills >= target_kills)

		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_bg = StyleBoxFlat.new()
		card_bg.bg_color = Color(0.10, 0.14, 0.20, 0.90)
		card_bg.border_color = Color(0.35, 1.0, 0.65, 0.8) if completed else (Color(0.85, 0.75, 0.35, 0.5) if unlocked else Color(0.4, 0.4, 0.4, 0.4))
		card_bg.set_border_width_all(1)
		card_bg.set_corner_radius_all(6)
		card_bg.content_margin_left = 12
		card_bg.content_margin_right = 12
		card_bg.content_margin_top = 8
		card_bg.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", card_bg)
		list_vbox.add_child(card)

		var hbox = HBoxContainer.new()
		hbox.set("theme_override_constants/separation", 14)
		card.add_child(hbox)

		var info_vbox = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_vbox)

		var name_lbl = Label.new()
		name_lbl.text = _lt("QM_BNT_HDR", "[Tông Môn {0}] {1}", [_ltx(str(q["tab"])), _ltx(str(q["title"]))])
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45) if unlocked else Color(0.6, 0.6, 0.6))
		info_vbox.add_child(name_lbl)

		var desc_lbl = Label.new()
		desc_lbl.text = _ltx(str(q["desc"]))
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_vbox.add_child(desc_lbl)

		var prog_bar = ProgressBar.new()
		prog_bar.custom_minimum_size = Vector2(260, 14)
		prog_bar.max_value = target_kills
		prog_bar.value = cur_kills if q_status == "active" else 0
		prog_bar.show_percentage = false
		info_vbox.add_child(prog_bar)

		var prog_lbl = Label.new()
		prog_lbl.text = _lt("QM_PROG_LINE", "Tiến độ: {0} / {1}", [cur_kills if q_status == "active" else 0, target_kills])
		prog_lbl.add_theme_font_size_override("font_size", 11)
		prog_lbl.add_theme_color_override("font_color", Color(0.65, 0.92, 1.0))
		info_vbox.add_child(prog_lbl)

		var reward_lbl = Label.new()
		reward_lbl.text = _lt("QM_BNT_RWD", "Thưởng: +{0} Cống Hiến, +{1} {2} Linh Thạch & +{3} Tu Vi", [int(q.get("reward_contrib", 25)), q["reward_stones"], _ltx(str(q["reward_stone_qual"])), q["reward_exp"]])
		reward_lbl.add_theme_font_size_override("font_size", 11)
		reward_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
		info_vbox.add_child(reward_lbl)

		var btn_act = Button.new()
		btn_act.custom_minimum_size = Vector2(140, 42)
		btn_act.focus_mode = Control.FOCUS_NONE
		var captured_q: Dictionary = q
		if not unlocked:
			btn_act.text = _lt("PT_BNT_LOCKED", "Chưa Mở Khóa")
			btn_act.disabled = true
			_style_gold_button(btn_act, Color(0.4, 0.4, 0.4))
		elif q_status == "available":
			btn_act.text = _lt("PT_BNT_ACCEPT", "Nhận Nhiệm Vụ")
			_style_gold_button(btn_act, Color(0.4, 0.8, 1.0))
			btn_act.pressed.connect(func():
				_accept_bounty_from_manager(captured_q)
			)
		elif q_status == "active":
			if cur_kills >= target_kills:
				btn_act.text = _lt("QM_BTN_CLAIM", "✦ Nhận Thưởng")
				_style_gold_button(btn_act, Color(0.45, 1.0, 0.55))
				btn_act.pressed.connect(func():
					_claim_bounty_from_manager(captured_q)
				)
			else:
				btn_act.text = _lt("QM_BTN_DOING", "Đang Làm...")
				btn_act.disabled = true
				_style_gold_button(btn_act, Color(0.25, 0.35, 0.45))
		hbox.add_child(btn_act)

func _accept_bounty_from_manager(q: Dictionary) -> void:
	if not Global.has_meta("bounty_state"):
		Global.set_meta("bounty_state", {})
	var state = Global.get_meta("bounty_state")
	state[q["id"]] = {"status": "active", "kills": 0}
	GameSFX.play("equip", -6.0)
	var p = _get_active_player()
	_notify_player_floating(p, _lt("PT_BNT_ACCEPTED_MSG", "Đã nhận ủy thác: {0}", [_ltx(str(q["title"]))]), Color(0.45, 0.9, 1.0))
	_update_tracker_display()
	_refresh_quest_list()

func _claim_bounty_from_manager(q: Dictionary) -> void:
	if not Global.has_meta("bounty_state"): return
	var state = Global.get_meta("bounty_state")
	if not (state is Dictionary): return
	var q_prog = state.get(q["id"], {})
	if not (q_prog is Dictionary) or str(q_prog.get("status", "")) != "active" or int(q_prog.get("kills", 0)) < int(q["target_kills"]):
		_refresh_quest_list()
		return
	var today_str: String = Time.get_date_string_from_system()
	var prev_date: String = str(state.get("_daily_date", ""))
	if prev_date.is_empty() or today_str > prev_date:
		state["_daily_date"] = today_str
		state["_daily_count"] = 0
	var used_today: int = int(state.get("_daily_count", 0))
	var p = _get_active_player()
	if used_today >= MAX_DAILY_BOUNTIES:
		GameSFX.play("slam", -6.0)
		_notify_player_floating(p, _lt("QM_BNT_CAP_F", "Đã đạt giới hạn {0}/{1} Treo Thưởng hôm nay!", [used_today, MAX_DAILY_BOUNTIES]), Color(1.0, 0.45, 0.32))
		return
	var lt_val: int = maxi(1, int(q["reward_stones"]))
	if not Global.can_fit_linh_thach_value(lt_val, true):
		GameSFX.play("slam", -6.0)
		_notify_player_floating(p, _lt("QM_BNT_BAG_FULL", "Túi đồ đầy, không thể nhận thưởng!"), Color(1.0, 0.35, 0.35))
		return
	state["_daily_count"] = used_today + 1
	state[q["id"]] = {"status": "available", "kills": 0}

	# Add exp & Sect Contribution
	if p and p.has_method("add_exp"):
		p.add_exp(int(q["reward_exp"]))
	var sm = get_node_or_null("/root/SectManager")
	if sm and sm.has_method("add_contribution"):
		sm.call("add_contribution", int(q.get("reward_contrib", 25)))

	# Add Linh Thach (Khóa - quy đổi mệnh giá chuẩn, chống lạm phát & dồn tiền acc phụ)
	Global.add_linh_thach_value(lt_val, true)

	GameSFX.play("craft", -3.0)
	_notify_player_floating(p, _lt("QM_BNT_DONE_F", "✦ Hoàn thành ({0}/{1}): +{2} (Khóa) & +{3} Tu Vi!", [used_today + 1, MAX_DAILY_BOUNTIES, _ltx(VatPham.format_linh_thach_price(lt_val)), q["reward_exp"]]), Color(0.45, 1.0, 0.55))

	_update_tracker_display()
	_refresh_quest_list()

# ==============================================================================
# UI: QUEST TRACKER MINI TRÊN MÀN HÌNH HUD (TỰ ĐỘNG THU PHÓNG KÍCH THƯỚC)
# ==============================================================================
func _toggle_tracker_collapse() -> void:
	is_tracker_collapsed = not is_tracker_collapsed
	if is_instance_valid(tracker_content):
		tracker_content.visible = not is_tracker_collapsed
	if is_instance_valid(tracker_collapse_btn):
		tracker_collapse_btn.text = "+" if is_tracker_collapsed else "—"
	_update_tracker_size()

func _update_tracker_size() -> void:
	if not is_instance_valid(tracker_panel):
		return
	if is_instance_valid(tracker_vbox):
		tracker_vbox.reset_size()
	tracker_panel.reset_size()
	# Ép offset_bottom co sát với chiều cao nội dung tối thiểu thực tế
	var min_h = tracker_panel.get_combined_minimum_size().y
	tracker_panel.offset_bottom = tracker_panel.offset_top + min_h

func refresh_bounty_tracker() -> void:
	_update_tracker_display()
	if is_ui_open and current_tab == "bounty":
		_refresh_quest_list()

func refresh_sect_tracker() -> void:
	_update_tracker_display()

func _update_tracker_display() -> void:
	# Story Quest Tracker
	var active_story: Dictionary = {}
	for q in STORY_QUESTS:
		var st = quest_progress.get(q["id"], {})
		if not st.get("claimed", false):
			active_story = q
			break
	if is_instance_valid(story_track_lbl):
		if not active_story.is_empty():
			var cur = quest_progress.get(active_story["id"], {}).get("current", 0)
			var status = _lt("QM_TRK_READY", " (Đủ nhận!)") if cur >= active_story["target"] else " (%d/%d)" % [cur, active_story["target"]]
			story_track_lbl.text = "• " + _ltx(str(active_story["name"])) + status
		else:
			story_track_lbl.text = _lt("QM_TRK_STORY_DONE", "• Cốt truyện: Đã viên mãn!")

	# Sect Mission Tracker
	var sect_mgr: Node = get_node_or_null("/root/SectManager")
	if is_instance_valid(sect_track_lbl):
		if sect_mgr != null and sect_mgr.has_method("get_tracker_mission_info") and sect_mgr.has_method("is_in_sect") and sect_mgr.is_in_sect():
			var s_info: Dictionary = sect_mgr.get_tracker_mission_info()
			if not s_info.is_empty():
				sect_track_lbl.visible = true
				if s_info.get("all_done", false):
					sect_track_lbl.text = _lt("QM_TRK_SECT_DONE", "• [Tông Môn] Đã xong hết!")
					sect_track_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
				elif s_info.get("ready", false):
					sect_track_lbl.text = _lt("QM_TRK_SECT_READY", "• [Tông Môn] {0} (Đủ nhận!)", [_ltx(str(s_info["name"]))])
					sect_track_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
				else:
					sect_track_lbl.text = _lt("QM_TRK_SECT_PROG", "• [Tông Môn] {0} ({1}/{2})", [_ltx(str(s_info["name"])), int(s_info["current"]), int(s_info["target"])])
					sect_track_lbl.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0))
			else:
				sect_track_lbl.visible = false
		else:
			sect_track_lbl.visible = false

	# Phường Thị Bounty Tracker
	var bounty_state: Dictionary = Global.get_meta("bounty_state", {}) if Global.has_meta("bounty_state") else {}
	var active_bounty: Dictionary = {}
	var active_bounty_kills: int = 0
	for b in BOUNTY_QUESTS:
		var b_id = b["id"]
		var b_entry = bounty_state.get(b_id, null)
		if b_entry is Dictionary and str((b_entry as Dictionary).get("status", "")) == "active":
			active_bounty = b
			active_bounty_kills = int((b_entry as Dictionary).get("kills", 0))
			break

	if is_instance_valid(bounty_track_lbl):
		if not active_bounty.is_empty():
			bounty_track_lbl.visible = true
			var b_target = int(active_bounty["target_kills"])
			var status = _lt("QM_TRK_READY", " (Đủ nhận!)") if active_bounty_kills >= b_target else " (%d/%d)" % [active_bounty_kills, b_target]
			bounty_track_lbl.text = _lt("QM_TRK_BNT_PREFIX", "• [Ủy Thác] {0}{1}", [_ltx(str(active_bounty["title"])), status])
			bounty_track_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65) if active_bounty_kills >= b_target else Color(1.0, 0.82, 0.35))
		else:
			bounty_track_lbl.visible = false

	_update_tracker_size()

func _style_gold_button(btn: Button, accent_col: Color) -> void:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.18, 0.95)
	sb.border_color = accent_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.3))
	btn.add_theme_font_size_override("font_size", 13)
