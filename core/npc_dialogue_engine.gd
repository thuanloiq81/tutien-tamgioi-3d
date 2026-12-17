class_name NpcDialogueEngine
extends RefCounted

# ==============================================================================
# HỆ THỐNG NGÔN NGỮ GIAO TIẾP TIÊN HIỆP THÔNG MINH (15+ PHÚT KHÔNG TRÙNG LẶP)
# - Tổ hợp 3 tầng: Xưng hô (Cảnh giới / Hệ phái) + Nội dung chuyên sâu theo nhân cách
#   & ngữ cảnh sống (Ngày/Đêm, Bản đồ, Mảnh Thiên Đạo, Cốt truyện) + Câu gợi mở tự nhiên.
# - Nhận diện 30+ nhóm từ khóa / ý định tiếng Việt (có dấu & không dấu).
# - Bộ nhớ chống lặp 140 lượt -> Trò chuyện liên tục 80+ lượt (~15-20 phút) 0 câu trùng!
# ==============================================================================

const MAX_HISTORY: int = 140
static var _recent_lines: Array[String] = []
static var _turn_counter: int = 0
static var _rng := RandomNumberGenerator.new()
static var _rng_ready: bool = false

const PERSONAS: Dictionary = {
	# --- 9 NPC CHỨC NĂNG HIỆN TẠI ---
	"luyen_dan": {
		"name": "Tiên Đan Đại Sư · Dược Lão", "role": "Chưởng Quầy Đan Các",
		"style": "hiền hòa, am tường dược tính & hỏa hầu",
		"topics": ["luyen_che", "tu_luyen", "thien_dao", "xuyen_khong", "bi_canh", "tam_gioi"],
		"specialty": [
			"Luyện đan cốt ở tĩnh tâm và phối 1 Chủ Dược với 2 Phụ Dược cùng phẩm — đủ 3 vị thì tỷ lệ thành đan nhảy vọt tới mức thập toàn!",
			"Đan hỏa quá gấp thì đan cháy thành tro, quá yếu thì linh khí tản mát; dùng Đan Hồi Huyết trước khi độ Lôi Kiếp chính là bảo mệnh chi đạo.",
			"Linh Chi ở Rừng Rậm, U Lan Hoa nơi Đầm Lầy, Tuyết Liên vùng Thượng Giới — mỗi loại dược thảo đều hút tinh hoa nhật nguyệt của vùng đất đó.",
			"Ta từng luyện một lò Cửu Chuyển Hoàn Hồn Đan suốt bảy đêm không ngủ, chỉ thiếu một giọt linh lộ mà suýt nổ cả đan lô!",
			"Đan tăng chỉ số vĩnh viễn như Cuồng Lực Đan hay Kim Cang Đan tuy quý, nhưng phải nhớ giới hạn hấp thụ của từng cảnh giới để tránh đan độc tích tụ.",
			"Tu sĩ xuyên giới như đạo hữu có thần thức thanh minh lạ thường, nếu thử Luyện Đan chắc chắn cảm nhận hỏa hầu nhanh hơn người thường gấp đôi."
		]
	},
	"luyen_khi": {
		"name": "Thần Công Thiết Tâm Chân Nhân", "role": "Luyện Khí Tông Sư",
		"style": "hào sảng, đam mê rèn binh khí & giáp bộ",
		"topics": ["phap_bao", "luyen_che", "vuong_thu", "khi_linh", "kinh_te", "thien_dao"],
		"specialty": [
			"Muốn rèn đủ bộ Giáp Kim Long hay Giáp Huyết Long thượng hạng, ngoài khoáng thạch còn phải dung hợp Yêu Đan Vương Thú cùng bậc mới có linh tính!",
			"Cường hóa từ +1 đến +5 chỉ là khởi đầu, lên +10 trở đi ánh hào quang mới thực sự thức tỉnh — đừng quên mang theo Đá Bảo Hộ kẻo công cốc.",
			"Mỗi hệ phái gắn liền một loại Pháp Bảo: Kiếm Tu dùng Thanh Vân Kiếm, Pháp Tu cầm Phất Trần, Thể Tu vung Thần Côn, còn Luyện Khí sư phải vung Thần Búa mới thuận tay!",
			"Búa ta đã rèn hơn ba ngàn thanh linh binh, nhưng thanh làm ta nhớ nhất vẫn là Thanh Vân Kiếm khắc phù văn Lôi Đình từ tinh thiết Thượng Giới.",
			"Đừng vội vứt trang bị dư thừa — đem phân giải lấy lại khoáng thạch tinh khiết hoặc mang qua Phường Thị đổi lấy Linh Thạch mới là bậc thức thời.",
			"Khí Linh trong vũ khí bản mệnh của đạo hữu đang rất hưng phấn đấy! Ngự nó dưới chân bay giữa tầng mây, phong thái không kém gì cổ tiên."
		]
	},
	"luyen_tran": {
		"name": "Huyền Cơ Trưởng Lão", "role": "Trận Pháp Đại Sư",
		"style": "thâm trầm, nhìn thấu âm dương & thiên cơ",
		"topics": ["thien_dao", "tu_luyen", "luyen_che", "tam_gioi", "xuyen_khong", "khi_linh"],
		"specialty": [
			"Trận Bàn tuy nhỏ bằng bàn tay nhưng chứa cả càn khôn: Sát Thần tăng công, Bát Quái tăng thủ, Cửu Cung gia tốc xuất chiêu — khắc đúng bậc sẽ lật ngược chiến cục!",
			"Vòm Thất Sắc Kết Giới bao quanh Tiên Thành này là đại trận hộ thành ngàn năm, ngăn yêu thú và tà tu từ Đại Đảo xâm phạm.",
			"Ta bấm quẻ thấy khí số của đạo hữu không thuộc bản giới — người từ dị giới giáng lâm mang theo biến số có thể hàn gắn 12 Mảnh Thiên Đạo!",
			"Trước khi bước vào Lôi Kiếp Đài hay khiêu chiến Đảo Boss, nhớ trang bị Trận Bàn tương khắc với điểm yếu của bản thân.",
			"Trận pháp cao thâm nhất không nằm ở đường nét vẽ trên đất, mà ở sự hòa nhịp giữa linh lực bản thân và địa mạch Tam Giới.",
			"Khi hợp nhất đủ 12 Mảnh Thiên Đạo, cổ trận phong ấn của Thái Cổ Ma Long sẽ suy yếu, mở ra con đường Chứng Đạo Thánh Nhân."
		]
	},
	"phuong_thi": {
		"name": "Chưởng Quầy Thiên Cơ Phường Thị", "role": "Chủ Thương Hội",
		"style": "lanh lợi, vui vẻ, rành giá cả Tam Giới",
		"topics": ["kinh_te", "phap_bao", "luyen_che", "bi_canh", "tam_gioi", "vuong_thu"],
		"specialty": [
			"Phường Thị ta thu mua mọi trang bị dư thừa giá công đạo và cung cấp Đan Dược, Công Pháp chuẩn theo từng giới vực Hạ – Thượng – Tiên!",
			"Đạo hữu nhớ phân biệt rõ: Linh Thạch Khóa dùng mua đồ Phường Thị, cường hóa, tu luyện; còn Linh Thạch Không Khóa quý hiếm hơn, dành riêng cho Sàn Đấu Giá!",
			"Kinh nghiệm làm giàu của giới thương nhân: săn Yêu Vương kiếm trang bị lệch hệ có dòng đẹp, đem lên Đấu Giá bán cho các hệ phái khác là lời nhất!",
			"Dạo này thảo dược Thượng Giới và Yêu Đan Vương Thú rất được săn đón, đạo hữu mà chăm đi Bí Cảnh thì chẳng mấy chốc túi đầy Linh Thạch.",
			"Tiền tệ Tam Giới quy chuẩn rất rõ: 10 Hạ phẩm đổi 1 Trung phẩm, 100 Hạ phẩm đổi 1 Thượng phẩm — không lo lạm phát mất giá!",
			"Nếu cần thêm công pháp nền tảng để luyện tầng, ghé quầy ta xem qua một lượt trước khi ra trận nhé!"
		]
	},
	"dau_gia": {
		"name": "Vạn Bảo Đấu Giá Sư", "role": "Chủ Sàn Đấu Giá",
		"style": "sang trọng, lịch lãm, công minh",
		"topics": ["kinh_te", "phap_bao", "thien_dao", "tam_gioi", "vuong_thu", "loi_dai"],
		"specialty": [
			"Sàn Đấu Giá Vạn Bảo xác thực mọi giao dịch trực tiếp qua Thiên Đạo Lệnh trên máy chủ — công bằng tuyệt đối, không ai có thể gian lận!",
			"Những món Thánh Khí hay Tiên Thiên Linh Bảo có dòng Xuyên Giáp luôn khiến các đại cao thủ tranh nhau nâng giá đến nghẹt thở.",
			"Nếu đạo hữu đánh rơi Pháp Bảo cực phẩm không khớp hệ phái mình đang tu, đừng phân giải vội — mang lên Sàn Đấu Giá chắc chắn có cao nhân thu mua!",
			"Phí sàn 8% là lệ phí bảo chứng của Thương Hội để giữ giá trị Linh Thạch Không Khóa luôn ổn định và tránh đầu cơ.",
			"Hôm qua có một vị Kim Đan đạo hữu bán được một thanh Tử Lôi Kiếm Cực phẩm, đủ vốn mua đan dược đột phá thẳng lên Nguyên Anh đấy!",
			"Mỗi lần chốt giá thành công, Linh Thạch hoặc vật phẩm sẽ chuyển thẳng vào Kho Nhận Thưởng của đạo hữu, an toàn tuyệt đối."
		]
	},
	"bounty": {
		"name": "Thiết Diện Bổ Đầu", "role": "Chấp Pháp Tiên Thành",
		"style": "cương trực, ngắn gọn, đầy khí phách",
		"topics": ["bi_canh", "vuong_thu", "tong_mon", "loi_dai", "tam_gioi", "tu_luyen"],
		"specialty": [
			"Mỗi ngày Bảng Treo Thưởng ban hành tối đa 10 lệnh truy nã — hoàn thành vừa tích lũy Linh Thạch vừa nhận điểm Cống Hiến Tông Môn!",
			"Trong Tiên Thành cấm tuyệt đối PK đồ sát, nhưng bước qua Truyền Tống Trận ra Đại Đảo thì mạnh được yếu thua — hãy luôn cảnh giác Tà Tu!",
			"Bọn Yêu Vương ở bốn góc Đồng Bằng, Rừng Rậm, Sa Mạc và Đầm Lầy ngày càng hung hãn; chỉ những tu sĩ đạt Kim Đan trở lên mới nên đơn thương độc mã khiêu chiến.",
			"Nếu gặp Boss Thế Giới giáng lâm, hãy lập Tổ Đội với các đạo hữu khác cùng hợp lực — sát thương và phần thưởng đều được ghi nhận công bằng.",
			"Kẻ nào gây rối trong thành sẽ bị Hộ Thành Đại Trận trấn áp ngay lập tức. Ở đây đạo hữu cứ yên tâm tĩnh tâm tu luyện.",
			"Ta đã giữ cổng thành này ba trăm năm, nhìn ánh mắt đạo hữu biết ngay là bậc tu sĩ kiên định không lùi bước trước kiếp nạn!"
		]
	},
	"arena": {
		"name": "Lôi Đài Sứ Giả", "role": "Chưởng Quản Lôi Đài 42 Tầng",
		"style": "kiêu hùng, trọng thực lực & danh dự",
		"topics": ["loi_dai", "tu_luyen", "phap_bao", "tong_mon", "khi_linh", "tam_gioi"],
		"specialty": [
			"Lôi Đài Luận Kiếm chỉ khai mở từ cảnh giới Kim Đan Kỳ trở lên — Luyện Khí hay Trúc Cơ lên đài chỉ tổ bị kiếm khí đánh bay trong chớp mắt!",
			"Tháp 42 Tầng chia đều 14 cảnh giới; vượt các tầng Đỉnh Phong còn thưởng Công Pháp quý và Đan tăng chỉ số vĩnh viễn!",
			"Đấu Pháp Đài Top 100 là nơi lưu danh toàn cõi Tam Giới — giữ hạng cao mỗi ngày đều nhận được bổng lộc Linh Thạch hậu hĩnh.",
			"Thực chiến trên Lôi Đài không mất máu thật sau khi kết thúc, nhưng giúp đạo hữu rèn phản xạ lướt né và phối hợp 4 chiêu thức cực chuẩn.",
			"Muốn leo cao trên Top 100, đừng chỉ dựa vào ATK — Thân Pháp cao giúp né đòn chí mạng, còn Xuyên Giáp phá tan lớp thủ của Thể Tu!",
			"Chừng nào đạo hữu đánh bại được phân thân của các cổ đế trên bảng vàng, tên tuổi đạo hữu sẽ vang vọng khắp Tam Giới!"
		]
	},
	"chuong_mon": {
		"name": "Thanh Vân Đạo Tổ", "role": "Chưởng Môn Chí Tôn",
		"style": "uy nghiêm, từ ái, nhìn xa trông rộng",
		"topics": ["tong_mon", "tu_luyen", "thien_dao", "xuyen_khong", "tam_gioi", "khi_linh"],
		"specialty": [
			"Đạt Trúc Cơ Kỳ là có thể bái sư gia nhập 1 trong 6 đại Tông Môn để học nội tại trấn phái và Tuyệt Kỹ Tông Môn!",
			"Tu tiên không phải chạy đua một ngày một đêm: Luyện Khí dưỡng căn cơ, Trúc Cơ ngự khí phi hành, Kim Đan mở Lôi Đài, Hóa Thần hiện Pháp Tướng!",
			"Thái Cổ Ma Long từng đánh vỡ Thiên Đạo Đỉnh thành 12 mảnh tán lạc Tam Giới — đạo hữu mang mệnh cách xuyên không chính là người được Khí Linh lựa chọn.",
			"Tâm bất loạn thì kiếp nan qua. Trước mỗi lần độ Lôi Kiếp, hãy ngồi thiền điều hòa chân khí giữa Quảng Trường Tiên Thành.",
			"Mỗi môn phái đều có sở trường riêng: Thanh Vân sắc bén, Tử Tiêu huyền ảo, Huyết Sát cương mãnh, Tiêu Dao dưỡng sinh, Thiên Công rèn bảo, Huyền Cơ định trận.",
			"Sau này khi đạo hữu bước lên Tiên Giới, nhớ quay về chỉ điểm hậu bối Tiên Thành nhé!"
		]
	},
	"tang_kinh": {
		"name": "Vô Nhai Trưởng Lão", "role": "Thủ Các Tàng Kinh Các",
		"style": "uyên bác, trầm tĩnh, yêu cổ thư",
		"topics": ["thien_dao", "tu_luyen", "tong_mon", "xuyen_khong", "tam_gioi", "phap_bao"],
		"specialty": [
			"Tàng Kinh Các lưu giữ cổ điển của vạn năm: từ Khí Cảm Quyết sơ cấp tới Hồng Mông Khai Thiên Điển cấp Thánh Khí!",
			"Công Pháp sau khi trang bị còn có thể Luyện Tầng trong Túi [C] để tăng mạnh cả chỉ số chiến đấu lẫn tốc độ hồi Tu Vi mỗi giây.",
			"Theo cổ tịch ghi chép, 12 Mảnh Thiên Đạo mang 12 đạo vận khác nhau: Phong, Thổ, Sa, Thủy ở Hạ Giới; Lôi, Băng, Hỏa, Hư Không ở Thượng Giới; Kim Cang, Sinh Mệnh, Thời Gian, Hỗn Độn tại Tiên Giới!",
			"Người xưa nói: 'Tài – Lữ – Pháp – Địa' là bốn yếu tố thành tiên. Pháp ở đây chính là Công Pháp hợp căn cốt của bản thân.",
			"Mỗi bộ Công Pháp có một biến thể chuyên tu riêng như Huyết Long, Tru Tiên, Kim Cang, Thái Thanh, Ngự Phong hay Hỗn Độn — chọn đúng mới phát huy uy lực tối đa!",
			"Đọc vạn quyển sách không bằng đi vạn dặm đường — đạo hữu vừa đọc điển tịch vừa du ngoạn Ngũ Đảo sẽ ngộ đạo rất nhanh."
		]
	},

	# --- 6 NPC SINH HOẠT MỚI TẠI TIÊN THÀNH ---
	"tieu_dong": {
		"name": "Tiểu Thanh Đồng", "role": "Tiểu Đồng Quét Sân Tiên Thành",
		"style": "hồn nhiên, lễ phép, hay nghe lỏm chuyện giang hồ",
		"topics": ["tu_luyen", "khi_linh", "bi_canh", "xuyen_khong", "vuong_thu", "kinh_te"],
		"specialty": [
			"Tiền bối cẩn thận bậc đá nhé, đệ mới quét sạch lá đào rơi sáng nay đó! Hì hì, nhìn Khí Linh của tiền bối phát sáng đẹp quá!",
			"Đệ nghe mấy vị sư huynh kháo nhau ngồi thiền ngay giữa Quảng Trường Tiên Thành tăng Tu Vi nhanh gấp đôi bình thường đấy tiền bối!",
			"Hôm qua có một vị tỷ tỷ Hóa Thần bật Pháp Tướng cao ngang mái điện làm đệ giật bắn cả mình, ngầu ơi là ngầu!",
			"Tiền bối có thấy mấy dải mây trong suốt trên trời không? Đệ ước gì sớm lên Trúc Cơ để ngự kiếm bay xuyên qua đám mây đó!",
			"Lúc nào tiền bối đi săn Yêu Vương nhớ mang theo Đan Hồi Máu nhé, hôm trước có huynh kia quên mua đan phải chạy tóe khói về thành luôn!",
			"Chưởng Môn bảo đệ chăm quét sân cũng là một cách luyện tâm — quét sạch bụi trần thì đạo tâm mới sáng trong!"
		]
	},
	"tan_tu": {
		"name": "Bạch Vân Tán Tu", "role": "Tán Tu Đàm Đạo",
		"style": "tiêu sái, tự do, hay bàn luận tâm đắc tu luyện",
		"topics": ["tu_luyen", "thien_dao", "xuyen_khong", "tam_gioi", "khi_linh", "loi_dai"],
		"specialty": [
			"Làm tán tu sướng nhất là thích đi đâu thì đi, tối ngắm trăng Tiên Thành, sáng ngự khí bay qua mấy ngọn đồi trên Đại Đảo!",
			"Đạo hữu có cảm giác thế giới này quen mà lạ không? Đôi khi ta nằm mơ thấy những tòa tháp thép chọc trời không có linh khí... kỳ lạ thật!",
			"Ta ngộ ra một chân lý: bộ giáp cùng tên như Mũ Kim Long – Giáp Kim Long – Giày Kim Long mặc đủ bộ nhìn vừa uy phong vừa cực kỳ trâu bò!",
			"Muốn lên cảnh giới nhanh đừng chỉ đánh quái chay — kết hợp Nhiệm Vụ Cốt Truyện, Treo Thưởng và Tọa Thiền Quảng Trường mới tối ưu thời gian.",
			"Nghe bảo trên Thượng Giới có bọn Tà Tu biết bay săn đuổi người qua đường, ta đang tích góp thêm ít đan dược rồi mới dám phi thăng.",
			"Gặp được người cùng chí hướng đàm đạo thế này, còn quý hơn nhặt được trăm viên Linh Thạch!"
		]
	},
	"ve_binh": {
		"name": "Hộ Thành Kim Giáp Vệ", "role": "Vệ Binh Tuần Tra Tiên Thành",
		"style": "nghiêm nghị, tận tâm, cảnh giác cao độ",
		"topics": ["bi_canh", "vuong_thu", "loi_dai", "tong_mon", "tam_gioi", "phap_bao"],
		"specialty": [
			"Báo cáo đạo hữu! Tường thành bốn hướng hôm nay yên ổn, kết giới bảo hộ vận hành 100% công suất!",
			"Đại Truyền Tống Trận ở phía Nam Quảng Trường dẫn thẳng ra vùng Đồng Bằng trên Đại Đảo Hạ Giới — quái ở đó hiền nhất, rất thích hợp cho tân thủ Luyện Khí thử kiếm.",
			"Còn vùng Đầm Lầy Đông-Bắc và Thiên Ma Huyết Đài ở giữa tâm Đại Đảo cực kỳ hung hiểm — chưa đủ Kim Đan hoặc Nguyên Anh thì chớ nên mạo hiểm một mình!",
			"Chúng ta tuần tra ngày đêm không nghỉ, bất kể ban ngày nắng ấm hay đêm trăng thanh đều giữ bình yên cho đạo hữu an tâm tu luyện.",
			"Thấy đạo hữu cưỡi linh thú hay ngự vũ khí bay lượn trên bầu trời thành, anh em vệ binh chúng tôi ai nấy đều lấy làm tự hào!",
			"Nhớ kiểm tra độ bền trang bị trước khi ra thành nhé — đánh nhau hăng quá vỡ giáp giữa rừng thì nguy to đấy!"
		]
	},
	"thuong_khach": {
		"name": "Hồ Tam Lang", "role": "Thương Khách Vạn Giới",
		"style": "dí dỏm, khéo ăn nói, hay kể chuyện lạ bốn phương",
		"topics": ["kinh_te", "tam_gioi", "vuong_thu", "luyen_che", "phap_bao", "thien_dao"],
		"specialty": [
			"Chào đạo hữu! Ta đi buôn xuyên suốt ba giới, thấy nơi nào cũng không sầm uất và an lành bằng Tiên Thành Tam Giới này!",
			"Mách nhỏ bí kíp kiếm Linh Thạch Không Khóa: săn Boss Thế Giới hoặc bán trang bị Cực phẩm/Tiên phẩm trên Đấu Giá Hành!",
			"Hôm rồi ta qua Sa Mạc Hạ Giới định mua ít Xích Thiết, ai ngờ đụng ngay Yêu Vương khổng lồ, may mà cưỡi thú chạy kịp!",
			"Đạo hữu có sưu tầm 12 Mảnh Thiên Đạo không? Nghe đồn mỗi mảnh đều tăng thẳng khí vận và thuộc tính hộ thể cho chủ nhân đấy!",
			"Người khôn ngoan biết dùng Đá Bảo Hộ khi đập đồ cấp cao — tiết kiệm một viên đá mà rơi cấp cường hóa thì tiếc đứt ruột!",
			"Ngồi uống chén trà với ta vài câu cho thư giãn, buôn bán hay tu tiên cũng đều cần giữ đầu óc tỉnh táo!"
		]
	},
	"kiem_khach": {
		"name": "Lãnh Phong Kiếm Khách", "role": "Kiếm Khách Du Phương",
		"style": "lạnh lùng ngoài mặt nhưng trọng nghĩa khí, mê kiếm đạo",
		"topics": ["loi_dai", "phap_bao", "khi_linh", "vuong_thu", "tu_luyen", "bi_canh"],
		"specialty": [
			"Kiếm trong tay chỉ là sắt thép, Khí Linh trong kiếm mới là linh hồn. Ngự kiếm phi hành mà tâm động thì kiếm sẽ chao đảo!",
			"Ta vừa đánh xong tầng 24 Lôi Đài, đối thủ dùng chiêu khống chế gắt thật — may mà kịp lướt né [Shift] thoát khỏi vòng sát thương.",
			"Đánh Boss đừng đứng yên chịu trận! Canh lúc nó gồng vòng đỏ thì né ra sau lưng rồi dồn trọn bộ 4 chiêu, sát thương chí mạng sướng tay vô cùng!",
			"Bộ Chu Tước tăng công, bộ Tử Lôi tăng tốc đánh, bộ Thanh Phong tăng thân pháp — người thích đánh nhanh thắng nhanh nhất định phải thử!",
			"Khi nào đạo hữu đạt Hóa Thần hiện Pháp Tướng, nhớ gọi ta lên Lôi Đài luận kiếm một trận cho thỏa chí nhé!",
			"Một chiêu xuất ra không cần hoa mỹ, chỉ cần chuẩn xác và dứt khoát!"
		]
	},
	"an_si": {
		"name": "Thanh Hư Ẩn Sĩ", "role": "Lão Ẩn Sĩ Thưởng Trà",
		"style": "ung dung, triết lý, thấu hiểu nhân sinh & thiên đạo",
		"topics": ["thien_dao", "xuyen_khong", "tu_luyen", "tam_gioi", "khi_linh", "tong_mon"],
		"specialty": [
			"Ngồi xuống uống chén trà sen đi đạo hữu! Tu tiên cầu trường sinh, nhưng quên ngắm mây trôi hoa nở thì sống vạn năm cũng uổng phí.",
			"Ngươi từ dị giới rơi vào Tam Giới này không phải ngẫu nhiên đâu — Thiên Đạo thiếu một mảnh cân bằng, nên mới dẫn hồn phách ngươi tới đây.",
			"Lúc bình minh linh khí ôn hòa, lúc đêm trăng tĩnh mịch dễ ngộ đạo; mỗi thời khắc trong chu kỳ 30 phút ngày đêm đều có vẻ đẹp riêng.",
			"Nhiều kẻ chỉ mải tranh đoạt tài nguyên mà quên mất đạo tâm. Chậm một nhịp để rèn kỹ trang bị, luyện vững Công Pháp mới đi được đường dài.",
			"Mười hai Mảnh Thiên Đạo thực chất là mười hai khía cạnh của vũ trụ: gió, đất, cát, nước, sấm, băng, lửa, hư không, kim cang, sinh mệnh, thời gian và hỗn độn.",
			"Trà đã nguội một nửa, còn con đường của đạo hữu mới chỉ bắt đầu — cứ thong thả mà tận hưởng tiên đồ này!"
		]
	},

	# --- 3 NPC SINH HOẠT TRÊN CÁC ĐẠI ĐẢO QUÁI ---
	"hai_thuoc": {
		"name": "Dược Đồng Sơn Lâm", "role": "Hái Thuốc Lão Nhân",
		"style": "chất phác, am hiểu địa hình thảo dược trên Đại Đảo",
		"topics": ["luyen_che", "bi_canh", "vuong_thu", "tu_luyen", "kinh_te", "thien_dao"],
		"specialty": [
			"Suỵt, nói nhỏ thôi đạo hữu! Quanh mấy bụi cỏ bên hồ sen hay mọc Linh Thảo và Linh Chi quý lắm, đừng làm kinh động bầy yêu thú phía xa!",
			"Ta cắm trại ở rìa đảo an toàn này nên yêu thú không dám bén mảng tới — đạo hữu đánh mệt cứ chạy lại đây nghỉ hồi máu!",
			"Nhớ ghé gần mỏ thảo dược chạm nút Dùng để hái ngay nhé, thảo dược hái ở Thượng Giới với Tiên Giới luyện ra đan cực phẩm thơm nức cả vùng!",
			"Muốn luyện đan đạt tỷ lệ 100%, cứ gom nhiều thảo dược cùng phẩm làm Chủ Dược và Phụ Dược rồi mang về gặp Dược Lão!",
			"Đỉnh đồi phía kia gió mát lắm, đạo hữu lên Trúc Cơ rồi thử bay lên đỉnh đồi ngắm toàn cảnh Đại Đảo xem, đẹp mê hồn!",
			"Chúc đạo hữu thu hoạch đầy giỏ thảo dược, nhớ chừa chỗ trong túi kẻo nhặt không xuể nhé!"
		]
	},
	"tho_mo": {
		"name": "Thạch Khôi Thợ Mỏ", "role": "Thợ Mỏ Huyền Thiết",
		"style": "khỏe khoắn, thực tế, mê khoáng thạch & rèn giáp",
		"topics": ["luyen_che", "phap_bao", "bi_canh", "kinh_te", "vuong_thu", "tam_gioi"],
		"specialty": [
			"Keng! Keng! Nghe tiếng cuốc chạm vào mạch Huyền Thiết là ta thấy sướng rơn cả người! Đạo hữu tới đào khoáng hay săn quái vậy?",
			"Khu này nhiều mạch Thanh Đồng và Huyền Thiết lắm; sang Sa Mạc còn có Xích Thiết và Thiên Ngoại Thần Thiết để rèn giáp bộ Kim Long!",
			"Đừng coi thường mấy con quái thường Hạ Giới nhé — thỉnh thoảng chúng cũng rơi Yêu Đan Hạ Phẩm, gom lại rèn đồ cực kỳ tiện!",
			"Nghe bảo Yêu Vương trấn góc đằng kia đang giữ một Mảnh Thiên Đạo phát sáng rực rỡ, tiếc là sức ta chỉ biết đào mỏ chứ không đánh nổi nó!",
			"Đào xong khoáng nhớ chạy về gặp Thiết Tâm Chân Nhân ở Tiên Thành rèn giáp nâng lực chiến ngay cho nóng!",
			"Có đạo hữu qua lại khu mỏ này trò chuyện, công việc cuốc đá giữa hoang đảo bớt cô quạnh hẳn đi!"
		]
	},
	"tuan_sat": {
		"name": "Tiên Minh Tuần Sát Sứ", "role": "Tuần Sát Sứ Đại Đảo",
		"style": "cẩn mật, giàu kinh nghiệm chiến trường & săn Boss",
		"topics": ["vuong_thu", "bi_canh", "thien_dao", "tam_gioi", "loi_dai", "tong_mon"],
		"specialty": [
			"Chào đạo hữu! Ta phụ trách giám sát dị động của Thập Nhị Yêu Vương và Boss Thế Giới trên Đại Đảo này!",
			"Mẹo sống sót khi săn Yêu Vương: giữ khoảng cách khi nó vung đòn diện rộng, để Kim Đan trở lên hãy đơn đấu, còn không thì gọi thêm Tổ Đội!",
			"Hạ gục Yêu Vương trấn góc không chỉ rơi Yêu Đan, trang bị quý và Mảnh Thiên Đạo mà còn có cơ hội thu phục chính nó làm Thú Cưỡi [M]!",
			"Tỷ lệ thu phục Thú Cưỡi ở Hạ Giới là 10%, Thượng Giới 5%, Tiên Giới 1% — mỗi con Thần Thú Bay như Kỳ Lân hay Ứng Long đều cực kỳ quý hiếm!",
			"Nếu gặp Tà Tu tuần tra trên không ở Thượng Giới, hãy chủ động bật Ngự Khí Phi Hành không chiến hoặc dụ chúng xuống thấp!",
			"Tiên Minh ghi nhận công lao của mọi đạo hữu bảo vệ Đại Đảo — tiến lên đi, Tam Giới trông cậy vào ngươi!"
		]
	},

	# --- ĐẠO HỮU AI (ĐÓNG VAI NGƯỜI CHƠI THẬT LÚC SERVER MỚI) ---
	"dao_huu_ai": {
		"name": "Đạo Hữu Đồng Hành", "role": "Tu Sĩ Lữ Hành",
		"style": "thân thiện, tự nhiên như người chơi thật đang cày game cùng",
		"topics": ["tu_luyen", "vuong_thu", "kinh_te", "phap_bao", "loi_dai", "bi_canh", "khi_linh"],
		"specialty": [
			"Chào đạo hữu! Mới vào server cày chung hả? Ta vừa đập được cái Giáp Kim Long lên +7 xong, phê lắm!",
			"Nãy ta mới thử Ngự Kiếm bay xuyên qua mấy tầng mây phía trên Tiên Thành, cảnh đẹp xỉu luôn đạo hữu ạ!",
			"Đạo hữu kiếm được mấy Mảnh Thiên Đạo rồi? Ta mới săn được mảnh Thanh Phong ở Đồng Bằng, đang rủ người đi săn mảnh Rừng Rậm!",
			"Lúc nãy đánh Yêu Vương rơi đúng cây Thần Búa cực phẩm mà ta lại chơi Kiếm Tu, chắc lát đem lên Sàn Đấu Giá treo bán kiếm ít Linh Thạch!",
			"Mấy cái nhiệm vụ cốt truyện mới cuốn thật sự, kiểu xuyên không có Khí Linh đi theo hướng dẫn đỡ bỡ ngỡ hẳn!",
			"Đạo hữu lên Kim Đan nhớ vào Lôi Đài đánh thử nhé, leo tháp nhận Công Pháp ngon lắm mà đánh PvP cũng căng thẳng nữa!",
			"Ta đang định ngồi thiền ở Quảng Trường gom nốt ít Tu Vi để lát độ kiếp, đạo hữu có dư đan hồi máu không?",
			"Chơi hệ nào cũng có cái hay riêng, ta thấy cưỡi thú chạy vòng vòng hái thảo dược giải trí phết!"
		]
	}
}

const TOPIC_LABELS: Dictionary = {
	"tu_luyen":    "🧘 Hỏi kinh nghiệm Tu Luyện & Độ Kiếp",
	"thien_dao":   "✨ Hỏi về 12 Mảnh Thiên Đạo & Cốt Truyện",
	"vuong_thu":   "🐉 Hỏi cách săn Yêu Vương & bắt Thú Cưỡi",
	"luyen_che":   "🔥 Hỏi bí quyết Luyện Đan / Rèn Giáp / Trận",
	"loi_dai":     "⚔ Hỏi về Lôi Đài 42 Tầng & Top 100",
	"tong_mon":    "⛩ Hỏi về 6 Đại Tông Môn & Công Pháp",
	"phap_bao":    "🛡 Hỏi về Pháp Bảo & Bộ Giáp (Kim Long...)",
	"kinh_te":     "💎 Hỏi cách kiếm Linh Thạch & Đấu Giá",
	"tam_gioi":    "🌌 Hỏi về Hạ Giới – Thượng Giới – Tiên Giới",
	"khi_linh":    "🗡 Hỏi về Khí Linh & Ngự Khí Phi Hành",
	"xuyen_khong": "🌀 Chuyện Xuyên Không & Cuộc Sống Tiên Thành",
	"bi_canh":     "🗺 Hỏi đường đi Đại Đảo 5 Vùng & Truyền Tống"
}

const OPENERS_LOW_REALM: Array[String] = [
	"Chào tiểu đạo hữu %s,",
	"Hữu duyên gặp mặt, %s đạo hữu!",
	"Nhìn khí sắc %s hôm nay sáng sủa lắm —",
	"Đạo hữu %s dừng chân nghe ta đôi lời:",
	"Hồ lô trà còn ấm, %s cứ thoải mái hỏi —",
	"Thiện tai! Đạo hữu %s mang căn cốt %s thật không tầm thường —",
	"À, là %s đạo hữu vừa ghé qua đấy ư?",
	"Gặp được người mới nhập đạo ham học hỏi như %s thật quý hóa:"
]

const OPENERS_MID_REALM: Array[String] = [
	"Kính chào %s đạo hữu (%s)!",
	"Đạo hữu %s khí thế càng lúc càng vững vàng —",
	"Ha ha, bậc tinh anh hệ %s như %s hỏi đúng chỗ rồi:",
	"Gặp lại %s đạo hữu giữa lúc %s thế này thật hữu duyên!",
	"Với tu vi %s hiện tại của %s, ta xin chia sẻ thật lòng:",
	"Khí vận quanh %s đang chuyển mạnh rồi đấy —",
	"Nghe danh %s đã lâu, hôm nay có dịp đàm đạo thật vui:",
	"Đạo hữu %s đã tiến bộ thần tốc thật!"
]

const OPENERS_HIGH_REALM: Array[String] = [
	"Bái kiến %s tiền bối (%s)!",
	"Uy áp cảnh giới %s của tiền bối %s khiến thiên địa rung chuyển —",
	"Thật vinh hạnh được đàm đạo cùng bậc đại năng %s như tiền bối %s!",
	"Tiền bối %s tung hoành Tam Giới, chuyện này hẳn cũng đã nghe qua:",
	"Dưới ánh %s, được hầu chuyện tiền bối %s thật là phúc phận lớn:",
	"Bậc cường giả %s như tiền bối %s chắc hẳn hiểu rõ đạo lý này:"
]

const TOPIC_BODIES: Dictionary = {
	"tu_luyen": [
		"Tọa thiền [Z] ngay giữa Quảng Trường Tiên Thành được nhân đôi tốc độ hấp thụ linh khí — rất thích hợp gom Tu Vi trước khi độ kiếp.",
		"Khi đạt Tầng 9 đầy 100% Tu Vi, đừng quên chuẩn bị Đan Hồi Máu rồi mới bước lên Lôi Kiếp Đài [E] kẻo bị đạo lôi cuối đánh trọng thương!",
		"Tầng 1 đến Tầng 9 chỉ là tích lũy lượng; vượt Thiên Kiếp lên Đại Cảnh Giới mới là biến đổi chất, mở khóa thêm chiêu thức và quyền năng mới.",
		"Nếu bị kẹt Tu Vi, hãy kết hợp làm Nhiệm Vụ Cốt Truyện, 10 lệnh Treo Thưởng mỗi ngày và đeo Công Pháp có dòng Hồi Tu Vi/giây.",
		"Đạt Trúc Cơ mở Chiêu 2 & Ngự Khí Bay, Kim Đan mở Chiêu 3 & Lôi Đài, Nguyên Anh mở Chiêu 4, còn Hóa Thần sẽ hiện Pháp Tướng cực kỳ uy nghiêm!",
		"Cường giả chân chính không bao giờ bỏ qua nền tảng: ăn đủ Đan tăng chỉ số vĩnh viễn theo từng cảnh giới sẽ giúp lực chiến bỏ xa đồng cấp."
	],
	"thien_dao": [
		"Tương truyền Thái Cổ Ma Long đã đánh vỡ Thiên Đạo Đỉnh thành 12 Mảnh Thiên Đạo rơi xuống 12 Yêu Vương trấn giữ khắp Hạ – Thượng – Tiên Giới.",
		"Mỗi Mảnh Thiên Đạo đều mang một đạo vận riêng (Thanh Phong, Hậu Thổ, Xích Sa, Huyền Thủy... cho tới Thời Gian và Hỗn Độn), thu thập càng nhiều khí vận càng mạnh!",
		"Lần đầu hạ gục mỗi Yêu Vương Trấn Góc chắc chắn rơi ra Mảnh Thiên Đạo của vùng đó — hãy thu thập đủ bộ để chấn hưng Thiên Đạo Đỉnh!",
		"Đạo hữu có thấy không, đến Hồi 13 của cốt truyện, việc gom Mảnh Thiên Đạo chính là chìa khóa để đột phá lên Tiên Giới đấy!",
		"Mỗi mảnh Thiên Đạo khi thu vào người đều cộng hưởng vĩnh viễn tăng Sinh Lực, Công Kích và Phòng Thủ cho đạo hữu.",
		"Truyền thuyết kể ai gom trọn 12 Mảnh Thiên Đạo sẽ được Thiên Địa gia trì sức mạnh đủ sức nghênh chiến Ma Vương Tiên Giới!"
	],
	"vuong_thu": [
		"Bốn góc mỗi Đại Đảo (Đồng Bằng, Rừng Rậm, Sa Mạc, Đầm Lầy) đều có một Yêu Vương trấn giữ, bảo vệ kho báu, Yêu Đan và Mảnh Thiên Đạo.",
		"Theo kinh nghiệm thực chiến, nên đạt từ Kim Đan Kỳ trở lên (có đủ 3 chiêu + giáp cơ bản) mới nên đơn đấu Yêu Vương Hạ Giới cho an toàn.",
		"Hạ gục Yêu Vương Trấn Góc có cơ hội thu phục nó làm Thú Cưỡi: 10% ở Hạ Giới, 5% Thượng Giới và 1% Tiên Giới — 4 Thần Thú Tiên Giới còn bay lượn 0 tốn MP!",
		"Khi Yêu Vương gồng vòng đỏ cảnh báo dưới đất, hãy nhấn Lướt Né [Shift] thoát khỏi tâm chiêu rồi lập tức phản công dồn sát thương.",
		"Nếu đánh Yêu Vương Thượng Giới hoặc Boss Thế Giới hơi đuối sức, hãy gọi thêm Tổ Đội — cả đội cùng đánh vừa nhanh vừa được cộng thêm EXP!",
		"Nâng cấp Thú Cưỡi cần Yêu Đan đúng bậc: cấp 1-4 dùng Yêu Đan Hạ, 5-8 dùng Trung, 9-12 dùng Thượng... săn Yêu Vương thường xuyên sẽ không bao giờ thiếu!"
	],
	"luyen_che": [
		"Luyện Đan cần 1 Chủ Dược cùng phẩm cộng thêm tối đa 2 Phụ Dược cùng phẩm để đẩy tỷ lệ thành công từ 80% lên tròn 100%!",
		"Rèn trang bị tại Thiết Tâm Chân Nhân cần Khoáng Thạch cùng bậc kết hợp Yêu Đan Vương Thú — độ phẩm càng cao nguyên liệu càng quý.",
		"Luyện Trận Bàn cũng tương tự: phối Linh Thạch, Khoáng Thạch và Yêu Đan cùng bậc để khắc ra 8 loại Trận Bàn tăng công, thủ hoặc chí mạng.",
		"Cường hóa từ +6 trở lên nhớ chuẩn bị thêm Đá Bảo Hộ và Yêu Đan để giữ an toàn bậc cường hóa — chậm mà chắc vẫn hơn mất công rèn lại.",
		"Đừng quên sửa chữa trang bị khi độ bền xuống thấp nhé, giáp bị hư hại sẽ giảm hiệu quả bảo vệ đáng kể trong chiến đấu.",
		"Phân giải trang bị dư thừa hoàn lại khoáng thạch đúng tỷ lệ cân bằng, giúp đạo hữu tái chế tài nguyên gọn gàng sạch túi."
	],
	"loi_dai": [
		"Lôi Đài 42 Tầng và Đấu Pháp Đài Top 100 chỉ khai mở khi đạo hữu đột phá thành công Kim Đan Kỳ — đủ bản lĩnh mới được bước lên võ đài!",
		"Mỗi 3 tầng Lôi Đài tương ứng Sơ Kỳ – Trung Kỳ – Đỉnh Phong của 1 cảnh giới; phá tầng Đỉnh Phong thưởng thẳng Công Pháp và Đan vĩnh viễn!",
		"Đấu Pháp Đài Top 100 lưu giữ chiến lực thực tế của người chơi đoạt hạng — mỗi ngày bấm nhận thưởng Top 100 để lĩnh Linh Thạch đều đặn.",
		"Lên Lôi Đài nhớ căn hồi chiêu và giữ khoảng cách hợp lý: Pháp Tu/Đan Tu cần thả diều, còn Thể Tu/Kiếm Tu áp sát dồn sát thương cực rát.",
		"Trên Lôi Đài bạn được hồi đầy sinh lực trước trận và không mất đồ nếu thua, cứ thoải mái thử nghiệm lối build trang bị mới!",
		"Tốc Độ (Thân Pháp) chênh lệch lớn có thể khiến đòn đánh của đối phương bị né hụt — đừng xem nhẹ Giày Thanh Phong và Trận Bàn Phong Sương!"
	],
	"tong_mon": [
		"Từ Trúc Cơ Kỳ trở lên, đạo hữu có thể bái sư vào 1 trong 6 Tông Môn lớn ngay tại các điện thờ quanh Tiên Thành.",
		"Làm Nhiệm Vụ Tông Môn hàng ngày tích điểm Cống Hiến để vào Tàng Kinh Các lĩnh ngộ bí tịch và Tuyệt Kỹ Tông Môn độc quyền.",
		"Nếu sau này muốn chuyển sang Đường khác, đạo hữu vẫn có thể đổi Tông Môn một cách êm đẹp mà không mất toàn bộ công sức.",
		"Công Pháp sau khi học sẽ liên tục hồi HP, MP và Tu Vi mỗi giây kể cả khi đang đi dạo — nhớ vào Túi [C] luyện tầng Công Pháp lên cao!",
		"Mỗi quyển Công Pháp mang một đạo vận riêng (Huyết Long, Tru Tiên, Kim Cang, Thái Thanh, Ngự Phong, Hỗn Độn), chọn đúng lối chơi sẽ mạnh vượt trội.",
		"Đồng môn trong cùng Tông Môn và Tổ Đội thường xuyên hỗ trợ nhau săn Boss Thế Giới và trao đổi nguyên liệu trên Sàn Đấu Giá."
	],
	"phap_bao": [
		"Trang bị giờ đã chia thành 6 bộ cực rõ: Kim Long (DEF), Huyết Long (HP), Huyền Vũ (MP) là Giáp Nặng; Chu Tước (ATK), Tử Lôi (Tốc Đánh), Thanh Phong (Tốc Chạy) là Giáp Nhẹ!",
		"Mặc đủ 3 món cùng dòng Giáp Nặng hay Giáp Nhẹ sẽ kích hoạt hóa thân ngoại hình chiến giáp 3D đồng bộ cực kỳ oai phong!",
		"Pháp Bảo chia đúng 4 binh khí: Kiếm Tu/Đan/Trận dùng Kiếm, Pháp Tu dùng Phất Trần, Thể Tu dùng Thần Côn, Luyện Khí dùng Thần Búa.",
		"Từ Tiên Phẩm trở lên (hoặc Cực Phẩm Boss), Pháp Bảo còn mang thêm dòng đặc hữu Xuyên Giáp — vũ khí tối thượng để chém xuyên phòng thủ Boss!",
		"Nếu thích đổi phong cách màu sắc, đạo hữu có thể dùng hệ thống Đa Sắc Ngoại Trang áp lên mọi bộ giáp đang hóa thân.",
		"Chạm vào ô trang bị đang mặc trong Túi [C] để xem chi tiết thuộc tính trước khi quyết định tháo hay thay món mới!"
	],
	"kinh_te": [
		"Kinh tế Tam Giới chia hai luồng rõ rệt: Linh Thạch Khóa dùng chi tiêu NPC/cường hóa, còn Linh Thạch Không Khóa dùng đấu giá giữa người chơi!",
		"Mọi giao dịch Đấu Giá và đổi tiền đều được Server xác thực trực tiếp, giúp giá trị trang bị và công sức cày cuốc luôn bền vững.",
		"Một nguồn thu rất ổn cho tân thủ là săn Boss Thế Giới (rơi Linh Thạch Không Khóa trực tiếp) và bán trang bị lệch hệ phẩm chất cao.",
		"Nhớ làm tối đa 10 lệnh Treo Thưởng mỗi ngày và nhận thưởng Top 100 Lôi Đài để duy trì dòng Linh Thạch Khóa ổn định.",
		"Thảo dược và khoáng thạch bậc Thượng Giới / Tiên Giới luôn giữ giá cao vì giới cao thủ cần số lượng lớn để hợp luyện Tiên Phẩm và Thánh Khí.",
		"Đừng tích trữ quá nhiều đồ trắng rác làm đầy 49 ô túi — đem bán Phường Thị hoặc phân giải ngay sau mỗi chuyến đi săn!"
	],
	"tam_gioi": [
		"Tam Giới chia làm ba tầng trời: Hạ Giới (Luyện Khí → Hóa Thần), Thượng Giới (Luyện Hư → Độ Kiếp) và Tiên Giới (Tán Tiên → Thánh Nhân).",
		"Ở Hạ Giới phẩm chất tối đa là Cực Phẩm; bước lên Thượng Giới mới rèn được Tiên Phẩm & Hậu Thiên Linh Bảo; lên Tiên Giới mới đúc được Thánh Khí!",
		"Đạt Luyện Hư Kỳ hãy tới Đại Truyền Tống Trận chuyển sang Thượng Giới — nơi có những ngọn núi cao chót vót và Tà Tu bay trên không!",
		"Mỗi giới vực đều có hệ sinh thái, thảo dược, khoáng thạch và 4 Yêu Vương trấn góc hoàn toàn khác biệt về sức mạnh lẫn phần thưởng.",
		"Đừng vội vượt giới khi trang bị còn yếu: rèn vững một bộ giáp Cực Phẩm ở Hạ Giới sẽ giúp đạo hữu đặt chân lên Thượng Giới dễ thở hơn nhiều.",
		"Tiên Thành là trung tâm giao thương an toàn duy nhất kết nối cả ba giới — mọi con đường lớn đều bắt đầu từ Quảng Trường này!"
	],
	"khi_linh": [
		"Khí Linh bản mệnh thức tỉnh cùng hồn phách đạo hữu ngay lúc xuyên không — mỗi khi mở cảnh giới mới nó đều hiện ra dẫn đường chỉ lối!",
		"Khi đạt Trúc Cơ Kỳ nhấn [V], Khí Linh sẽ hóa lớn nằm ngang dưới chân giúp đạo hữu Ngự Kiếm / Ngự Trần / Ngự Côn / Ngự Búa bay xuyên tầng mây!",
		"Nếu lỡ quên cách dùng một tính năng nào đó, đạo hữu chỉ cần mở nút Cẩm Nang / [✨ Hỏi Khí Linh] để gọi nó hướng dẫn lại bất cứ lúc nào.",
		"Khí Linh thích nhất là lúc chủ nhân bay lên cao xuyên qua những đám mây và dải sương trong suốt trên bầu trời Đại Đảo!",
		"Càng lên cảnh giới cao, hào quang quanh Khí Linh dưới chân khi phi hành càng chuyển sắc rực rỡ theo đúng cảnh giới của chủ nhân.",
		"Giữa thế giới rộng lớn này, có một vị Khí Linh trung thành đồng hành từ Luyện Khí đến Thánh Nhân thực sự là cơ duyên nghìn năm có một."
	],
	"xuyen_khong": [
		"Hóa ra đạo hữu cũng có ký ức mơ hồ về một thế giới khác không có linh khí ư? Giới cổ thư gọi đó là 'Dị Giới Độ Hồn' — trăm vạn năm mới xuất hiện một người!",
		"Ở đây không có khói bụi hay áp lực phàm trần — chỉ có núi non trùng điệp, tiếng kiếm ngân, mây trắng lững lờ và con đường trường sinh bất lão.",
		"Mỗi lần nhìn bình minh lên trên mái ngói Tiên Thành rồi tối đến ngắm trăng thanh, ta lại thấy sống giữa thế giới tu tiên này thật xứng đáng.",
		"Ban đầu ai mới xuyên tới cũng bỡ ngỡ đủ thứ, nhưng cứ đi từng bước theo Khí Linh và trò chuyện cùng người dân thành thị là quen ngay thôi!",
		"Nếu đạo hữu thấy mệt vì đánh quái lâu, cứ bay lên mái nhà cao nhất Tiên Thành hoặc đỉnh núi Đại Đảo ngồi ngắm mây trôi một lát cho nhẹ lòng.",
		"Dù ở thế giới cũ hay Tam Giới này, điều đáng quý nhất vẫn là gặp được những đạo hữu hợp ý để cùng đồng hành!"
	],
	"bi_canh": [
		"Mỗi Giới Vực là một Đại Đảo khổng lồ gồm 5 vùng liền mạch: Đồng Bằng (Tây-Nam, dễ nhất), Rừng Rậm (Tây-Bắc), Đầm Lầy (Đông-Bắc), Sa Mạc (Đông-Nam) và Thiên Ma Huyết Đài Boss Thế Giới ngay Tâm Đảo!",
		"Đồi núi trên Đại Đảo được nâng cao rất hùng vĩ — đạo hữu đạt Trúc Cơ cứ ngự khí bay lên đỉnh núi ngắm toàn cảnh nhé!",
		"Đại Truyền Tống Trận phía Nam Quảng Trường Tiên Thành cho phép dịch chuyển thẳng tới từng vùng trên Đại Đảo và chuyển đổi giữa Hạ Giới, Thượng Giới, Tiên Giới.",
		"Trên Đại Đảo cũng có những người hái thuốc, thợ mỏ và tuần sát sứ cắm trại ở vùng an toàn — gặp họ nhớ dừng lại hỏi thăm tin tức!",
		"Bật nút [Auto] khi đi farm nguyên liệu rất nhàn, nhưng khi gặp Yêu Vương hoặc Tà Tu nhớ tự điều khiển né chiêu để tối ưu sát thương.",
		"Chạm vào Bản Đồ Lớn hoặc nút [🧭 Đi] trên bảng Nhiệm Vụ sẽ hiện mũi tên dẫn đường trực tiếp — không bao giờ sợ đi lạc!"
	]
}

const CLOSING_HOOKS: Array[String] = [
	"Đạo hữu còn muốn đàm đạo thêm về chủ đề nào nữa không?",
	"Hôm nay trời đang %s, rất hợp để xuất hành đấy — đạo hữu định làm gì tiếp theo?",
	"Nghe nói đạo hữu đã thu được %d/12 Mảnh Thiên Đạo rồi phải không?",
	"Nếu đạo hữu gõ bất kỳ câu hỏi nào vào ô trò chuyện bên dưới, ta sẵn sàng giải đáp!",
	"Cứ thong thả nhé, ta rảnh lắm — có thể trò chuyện cùng đạo hữu cả buổi trà cũng không hết chuyện!",
	"Đạo hữu thử bấm các chủ đề gợi ý bên dưới hoặc tự hỏi điều đạo hữu đang thắc mắc xem!",
	"Chúc đạo hữu sớm ngày đột phá cảnh giới mới — còn thắc mắc gì cứ hỏi tiếp đi!",
	"Nói chuyện với đạo hữu hợp ý thật, lần sau ghé ngang nhớ lại trò chuyện tiếp nhé!"
]

# 30+ nhóm từ khóa tiếng Việt (đã bỏ dấu) + English + 繁體中文 để nhận diện câu chat tự do 3 ngôn ngữ!
const KEYWORD_INTENTS: Array[Dictionary] = [
	{"keys": ["xin chao", "chao ", "hello", "hi ", "hey ", "alo", "chao ban", "chao huynh", "chao ty", "chao lao", "你好", "您好", "哈囉", "道友安"], "intent": "greet"},
	{"keys": ["tam biet", "bye", "goodbye", "see you", "gap lai", "thoi di", "di day", "再見", "告辭", "掰掰"], "intent": "farewell"},
	{"keys": ["cam on", "da ta", "thank", "tks", "tot qua", "謝謝", "多謝", "感謝"], "intent": "thanks"},
	{"keys": ["manh thien dao", "thien dao", "12 manh", "dinh", "cot truyen", "ma long", "shard", "heavenly dao", "story", "lore", "天道", "碎片", "劇情", "魔龍"], "intent": "thien_dao"},
	{"keys": ["vuong thu", "thu cuoi", "bat thu", "boss", "linh sung", "cuoi thu", "ky lan", "ung long", "beast", "mount", "tame", "pet", "妖王", "坐騎", "收服", "靈獸", "麒麟", "應龍"], "intent": "vuong_thu"},
	{"keys": ["loi dai", "42 tang", "top 100", "pvp", "luan kiem", "so tai", "arena", "tower", "duel", "rank", "擂台", "論劍", "排行", "登天塔"], "intent": "loi_dai"},
	{"keys": ["luyen dan", "dan duoc", "thao duoc", "phu duoc", "chu duoc", "hoi mau", "hp", "mp", "alchemy", "elixir", "pill", "herb", "煉丹", "丹藥", "靈草"], "intent": "luyen_che"},
	{"keys": ["ren", "luyen khi", "cuong hoa", "khoang", "sua chua", "phan giai", "tran ban", "luyen tran", "forge", "craft", "enhance", "repair", "ore", "array", "formation", "煉器", "強化", "靈礦", "陣盤", "煉陣"], "intent": "luyen_che"},
	{"keys": ["kim long", "huyet long", "huyen vu", "chu tuoc", "tu loi", "thanh phong", "giap", "vu khi", "phap bao", "kiem", "bua", "con", "phat tran", "armor", "weapon", "sword", "artifact", "gear", "金龍", "血龍", "法寶", "戰甲", "武器", "裝備"], "intent": "phap_bao"},
	{"keys": ["linh thach", "tien", "giau", "ngheo", "dau gia", "phuong thi", "ban do", "mua do", "tien ngoc", "stone", "jade", "auction", "market", "sell", "buy", "gold", "靈石", "仙玉", "拍賣", "坊市", "交易"], "intent": "kinh_te"},
	{"keys": ["do kiep", "loi kiep", "tu vi", "toa thien", "dot pha", "canh gioi", "truc co", "kim dan", "nguyen anh", "hoa than", "thanh nhan", "tribulation", "realm", "meditate", "cultivat", "breakthrough", "渡劫", "雷劫", "修煉", "突破", "境界", "打坐"], "intent": "tu_luyen"},
	{"keys": ["phap tuong", "an phap tuong", "avatar", "soul formation", "法相", "化神"], "intent": "phap_tuong"},
	{"keys": ["bay", "ngu kiem", "ngu khi", "dam may", "may troi", "khi linh", "fly", "flight", "cloud", "spirit", "御劍", "御器", "飛行", "器靈", "雲海"], "intent": "khi_linh"},
	{"keys": ["tong mon", "cong phap", "bai su", "tang kinh", "cong hien", "tuyet ky", "sect", "technique", "guild", "宗門", "功法", "拜師", "藏經閣"], "intent": "tong_mon"},
	{"keys": ["thuong gioi", "tien gioi", "ha gioi", "tam gioi", "phi thang", "truyen tong", "upper realm", "immortal realm", "lower realm", "ascend", "portal", "上界", "仙界", "下界", "飛升", "傳送"], "intent": "tam_gioi"},
	{"keys": ["xuyen khong", "trai dat", "the gioi", "chan", "buon", "met", "vui", "ngam canh", "tra", "transmigrat", "isekai", "tea", "tired", "view", "穿越", "異界", "喝茶", "風景"], "intent": "xuyen_khong"},
	{"keys": ["bi canh", "dai dao", "dong bang", "rung ram", "sa mac", "dam lay", "ta tu", "quai", "duong di", "map", "island", "monster", "swamp", "desert", "forest", "秘境", "島嶼", "妖獸", "地圖"], "intent": "bi_canh"},
	{"keys": ["ten gi", "ban la ai", "nguoi la ai", "ong la ai", "lam gi", "who are you", "your name", "你是誰", "名字"], "intent": "identity"},
	{"keys": ["troi", "dem", "ngay", "thoi tiet", "trang", "nang", "may", "weather", "night", "day", "moon", "sun", "天氣", "月亮", "白晝", "夜晚"], "intent": "weather"},
	{"keys": ["manh", "yeu", "tang luc chien", "bi chet", "kho qua", "strong", "power", "weak", "died", "help", "變強", "戰力", "好難", "幫忙"], "intent": "advice_power"}
]

const OPENERS_EN: Array[String] = [
	"Greetings, Fellow Daoist %s!",
	"What a fortunate encounter, %s (%s) —",
	"Your Spiritual Qi flows steadily today, %s:",
	"Welcome! A cultivator of the %s path like %s surely appreciates this:",
	"Have a seat over spirit tea, %s —",
	"Well met under the %s sky, Fellow Daoist %s!"
]

const OPENERS_ZHTW: Array[String] = [
	"見過 %s 道友！",
	"有緣相逢，%s 道友（%s）——",
	"今日 %s 道友靈氣流轉甚是穩健：",
	"身負 %s 傳承的 %s 道友問得正好：",
	"請坐下來品盞靈茶吧，%s 道友——",
	"在仙城 %s 之際遇見 %s 道友，實乃緣分！"
]

const TOPIC_BODIES_EN: Dictionary = {
	"tu_luyen": [
		"Meditating at the Immortal City Grand Plaza grants double Cultivation EXP — the fastest way to prepare for Lightning Tribulation.",
		"Once you reach Layer 9 at 100% EXP, bring Origin-Gathering Elixirs before stepping onto the Tribulation Altar to survive the final strike!",
		"Foundation Establishment unlocks Skill 2 & Artifact Flight; Core Formation unlocks Skill 3, the 42-Floor Arena & Beast Taming; Soul Formation awakens your Dao Avatar!",
		"Permanent stat Elixirs and daily Sect Bounties steadily widen the gap between you and peers of the same realm."
	],
	"thien_dao": [
		"Ages ago, the Primordial Demon Dragon shattered the Heavenly Dao Cauldron into 12 Heavenly Dao Shards claimed by the 12 Beast Kings across the Three Realms.",
		"Defeating each Beast King for the first time guarantees its unique Heavenly Dao Shard — collecting them permanently empowers your HP, ATK, and DEF!",
		"The 12 Shards span Wind, Earth, Sand, Water in the Lower Realm; Thunder, Frost, Flame, Void in the Upper Realm; and Vajra, Life, Time, Chaos in the Immortal Realm.",
		"Uniting the 12 Heavenly Dao Shards in Chapter II & III is the ultimate key to breaking the Primordial Seal and ascending to Dao Saint!"
	],
	"vuong_thu": [
		"Each Great Island corner houses a mighty Beast King guarding Beast Cores, rare gear, and a Heavenly Dao Shard — Core Formation or higher is recommended for solo hunts.",
		"Slaying a Beast King grants a chance to tame it as a permanent Spirit Mount (10% Lower, 5% Upper, 1% Immortal Realm) — and the 4 Immortal Divine Beasts fly for 0 MP!",
		"Watch the crimson warning ring beneath Beast Kings: use Dash to evade lethal slams, then counter with your full 4-skill rotation.",
		"Forming a Party boosts EXP gain and makes Upper/Immortal Realm World Boss hunts smooth and rewarding."
	],
	"luyen_che": [
		"Alchemy uses 1 Primary Herb plus up to 2 matching Auxiliary Herbs to raise pill success rate from 80% to a guaranteed 100%!",
		"Forging Golden Dragon or Blood Dragon armor at Master Tie Xin requires matching Spirit Ores and Beast Cores — higher tiers demand rarer Boss materials.",
		"Inscribing Formation Disks combines Spirit Stones, Ores, and Beast Cores to grant powerful ATK, DEF, Speed, or Critical bonuses.",
		"Always bring Protection Stones when enhancing past +6, and dismantle surplus gear to recycle pure Spirit Ores."
	],
	"loi_dai": [
		"The 42-Floor Sword Arena and Top 100 PvP Leaderboard unlock upon reaching Core Formation — true cultivators prove their Dao in combat!",
		"Clearing every 3rd peak floor rewards rare Cultivation Techniques and permanent stat Elixirs.",
		"Holding a high spot in the Top 100 grants daily Spirit Stone stipends; Movement Speed lets you evade slower rivals while Armor Pierce shreds Body Cultivators!",
		"Arena duels restore your HP/MP afterward and never risk your items, making them ideal for testing new armor sets."
	],
	"tong_mon": [
		"At Foundation Establishment, you may join one of the Six Great Sects around Immortal City to learn exclusive passive buffs and Sect Secret Arts.",
		"Complete up to 10 daily Sect Missions to earn Contribution Points and unlock rare scriptures inside the Scripture Pavilion.",
		"Cultivation Techniques continuously regenerate HP, MP, and Cultivation EXP every second — level them up inside your Storage Bag!",
		"Each technique carries a unique Dao specialty such as Blood Dragon, Immortal-Slaying, Vajra, Supreme Clarity, Windstride, or Chaos."
	],
	"phap_bao": [
		"Armor sets follow 6 distinct paths: Heavy sets (Golden Dragon DEF, Blood Dragon HP, Black Tortoise MP) and Light sets (Vermilion Bird ATK, Purple Thunder Atk Spd, Azure Wind Move Spd).",
		"Equipping 3 matching Heavy or Light pieces transforms your cultivator into a full 3D battle-armor form!",
		"Dharma Artifacts match each path: Swords for Sword/Alchemist/Array, Spirit Whisks for Spell, Divine Staves for Body, and Hammers for Forgers.",
		"Immortal-Grade and Boss Artifacts carry innate Armor Pierce — essential for breaking through high-realm Beast King defenses."
	],
	"kinh_te": [
		"The Three Realms use two currencies: Bound Spirit Stones for NPC markets & forging, and Unbound Spirit Stones for the 100% Server-verified Auction House.",
		"Looted a high-grade Artifact for another class? List it on the Myriad Treasures Auction House to earn Unbound Spirit Stones!",
		"Hunting World Bosses drops Unbound Spirit Stones directly alongside True Dragon Essence Blood.",
		"10 Low-Grade Stones equal 1 Mid-Grade, and 100 equal 1 High-Grade — keeping the realm economy rock-solid."
	],
	"tam_gioi": [
		"The Three Realms ascend from Lower Realm (Qi Condensation to Soul Formation), to Upper Realm (Void Refinement to Tribulation), and finally Immortal Realm (Loose Immortal to Dao Saint).",
		"Use the Grand Teleport Array south of Immortal City's Grand Plaza to shift realms and teleport straight to any zone on the 5-Region Great Island.",
		"Lower Realm gear caps at Supreme-Grade; ascend to Upper Realm for Immortal-Grade & Acquired Spirit Treasures, and Immortal Realm for Saint Artifacts!",
		"Beware aerial Rogue Cultivators patrolling the Upper & Immortal skies — engage them with Artifact Flight!"
	],
	"khi_linh": [
		"Your Bonded Weapon Spirit awakened the moment your soul transmigrated here — tap 'Ask Weapon Spirit' in the Guide anytime to replay its guidance.",
		"Upon Foundation Establishment, summon your oversized Weapon Spirit underfoot to soar straight through the translucent sky clouds!",
		"Watch your MP while flying on your Weapon Spirit (5 MP/s) — running dry high in the sky will send you plummeting!",
		"Taming one of the 4 Immortal Flying Divine Beasts (Qilin, Yinglong, Qiongqi, Vermilion Bird) lets you fly across the heavens at 0 MP cost."
	],
	"xuyen_khong": [
		"Transmigrating from a Qi-less world into this 3D Immortal City is a once-in-a-million-years fate — the Heavenly Dao itself chose you!",
		"Between hunts, try soaring to the highest pagoda roof or island mountain peak to watch the 30-minute sunrise, dusk, and moonlit cycle.",
		"Every resident in Immortal City and the camps on the Great Islands has stories to share — you're never alone on this immortal journey.",
		"True immortality isn't only about raw combat power, but savoring the clouds, comrades, and mysteries of the Three Realms."
	],
	"bi_canh": [
		"Each Realm features one massive interconnected 5-Region Great Island: Plains (SW, beginner-friendly), Ancient Forest (NW), Mystic Swamp (NE), Crimson Desert (SE), and the World Boss Blood Altar at the center!",
		"Tall mountain ridges across the islands are perfect for Artifact Flight sightseeing and spotting distant Spirit Ore veins.",
		"Friendly herb gatherers, miners, and Immortal Alliance scouts camp safely near island borders — stop by to chat anytime!",
		"Enable Auto-Battle for relaxed farming, or take manual control to Dash past Beast King AoE rings."
	]
}

const TOPIC_BODIES_ZHTW: Dictionary = {
	"tu_luyen": [
		"在仙城廣場打坐修煉可獲得雙倍修為，是衝刺第九層準備渡劫最快的途徑！",
		"修煉至第九層圓滿後，踏上雷劫台前記得備妥聚元丹，以防最後幾道天雷重創肉身。",
		"築基解鎖第二招與御器飛行；金丹開啟第三招、四十二層擂台與收服坐騎；化神則覺醒威震天地的法相！",
		"搭配每日宗門懸賞與永久屬性丹藥，戰力將遠超同境界修士。"
	],
	"thien_dao": [
		"太古魔龍曾擊碎天道鼎，化作十二塊天道碎片散落三界，由十二尊鎮角妖王各自盤踞守護。",
		"首次擊敗每尊妖王必掉落該區域專屬的天道碎片，收集越多，氣血、攻擊與防禦的永久增幅就越強！",
		"十二碎片涵蓋下界青風、厚土、赤沙、玄水；上界雷霆、冰魄、烈焰、虛空；以及仙界金剛、生命、時間、混沌。",
		"在主線第二、三章集齊天道碎片，便是重鑄天道鼎、破開魔龍封印證道成聖的關鍵！"
	],
	"vuong_thu": [
		"大島四角生態區皆有強大妖王鎮守，守護妖丹、極品裝備與天道碎片——建議達金丹期後再單挑下界妖王。",
		"斬殺妖王有機率將其收服為永久坐騎（下界10%、上界5%、仙界1%），其中仙界四大神獸更可免消耗靈力御空飛行！",
		"留意妖王腳下的紅色預警法陣，善用閃避脫離攻擊範圍後再連貫施展四招反擊。",
		"與道友組隊討伐上界妖王或世界首領，不僅效率大增，全隊更能享有額外修為加成！"
	],
	"luyen_che": [
		"煉丹需放入 1 份同品主藥，再搭配最多 2 份同品輔藥，即可將成丹率由 80% 提升至十成必成！",
		"在鐵心真人處鍛造金龍、血龍等套裝時，除了靈礦還需融合同階妖王妖丹，方能賦予法寶靈性。",
		"煉製陣盤需結合靈石、靈礦與妖丹，共有殺神、八卦、九宮等八種陣圖可大幅補強戰力。",
		"強化 +6 以上建議備妥保護石，多餘的低階裝備則可分解回收純淨靈礦。"
	],
	"loi_dai": [
		"論劍擂台四十二層與百強鬥法榜於金丹期正式開啟——唯有真正強者方能登台論道！",
		"每突破三層巔峰關卡皆會贈送稀有功法與永久屬性丹藥，千萬別錯過。",
		"佔據百強榜高位每日皆可領取豐厚靈石俸祿；提升移速可閃避慢速敵手，穿甲則能克制高防體修！",
		"擂台切磋結束後自動回滿氣血靈力且不損裝備，最適合測試新套裝搭配。"
	],
	"tong_mon": [
		"突破築基期即可拜入仙城六大宗門之一，習得鎮派被動心法與專屬宗門絕技！",
		"每日最多完成十次宗門懸賞，累積貢獻點前往藏經閣兌換上古秘笈。",
		"裝備功法後每時每刻皆會自動回復氣血、靈力與修為，記得在儲物袋中持續修煉功法層數！",
		"每本功法皆蘊含血龍、誅仙、金剛、太清、御風或混沌六種專精流派，選對方向威力倍增。"
	],
	"phap_bao": [
		"防具現已統一為六大套裝：重甲（金龍防禦、血龍氣血、玄武靈力）與輕甲（朱雀攻擊、紫雷攻速、青風移速）。",
		"穿齊三件同系重甲或輕甲即可觸發帥氣的 3D 戰甲化身外觀！",
		"法寶依流派區分四大神兵：劍／丹／陣修持青雲劍，法修持拂塵，體修持神棍，器修持神錘。",
		"仙品以上或妖王掉落法寶更自帶稀有穿甲屬性，是擊潰高階妖王護體的利器！"
	],
	"kinh_te": [
		"三界通行兩種靈石：綁定靈石用於坊市消費與強化；非綁定靈石則專用於全伺服器驗證的萬寶拍賣行！",
		"打到不合本門流派的極品法寶別急著分解，上架拍賣行售予其他道友即可輕鬆賺取非綁定靈石。",
		"討伐世界首領可直接掉落非綁定靈石與真龍精血，是累積財富的絕佳途徑。",
		"靈石採十進位換算（10 下品 = 1 中品，100 下品 = 1 上品），物價穩健抗通膨！"
	],
	"tam_gioi": [
		"修仙三界分為下界（煉氣至化神）、上界（煉虛至渡劫）與仙界（散仙至聖人）三重天域。",
		"透過仙城廣場南側的大傳送陣可切換三界界域，並直達大島五大生態區與中央首領戰場。",
		"下界裝備上限為極品；飛升上界後方可鍛造仙品與後天靈寶；踏足仙界更能鑄就至高聖器！",
		"上界與仙界高空常有邪修御空巡邏，記得施展御器飛行正面迎擊！"
	],
	"khi_linh": [
		"本命器靈自道友穿越降臨仙城那刻起便已覺醒，隨時可於攻略指南點擊「詢問器靈」重溫教學！",
		"築基後點擊御空，本命神兵便會化大承載於足下，帶你自由穿梭雲海與薄霧之間！",
		"以器靈御空每秒消耗 5 點靈力，若在高空耗盡靈力可是會直接墜落摔傷甚至身亡的喔！",
		"收服仙界四大飛行神獸（麒麟、應龍、窮奇、朱雀）後，御空飛行將完全不消耗靈力！"
	],
	"xuyen_khong": [
		"自無靈氣的異界魂穿至此 3D 仙城實屬萬古奇緣——正是天道冥冥之中選中了道友！",
		"斬妖累了不妨御劍飛上仙城屋簷或孤峰之巔，靜看三十分鐘一輪的破曉、黃昏與明月。",
		"仙城街巷與秘境營地處處皆有同道與居民相伴，漫漫仙途絕不孤單。",
		"修仙不只追求戰力巔峰，更在於體驗御風穿雲、結交道友的自在逍遙！"
	],
	"bi_canh": [
		"每一重界域皆為一座遼闊的五區大島：西南平原最適合初入道途，西北古林、東北幽澤、東南赤沙，以及大島正中央的世界首領天魔血台！",
		"各島群山巍峨高聳，築基後御器飛上山頂俯瞰全境風景極為壯麗！",
		"島嶼安全區駐有採藥老者、礦工與仙盟巡察使，路過不妨停步寒暄打探情報。",
		"刷材料時開啟掛機相當輕鬆，遇上妖王或邪修則建議手動閃避紅圈技能以打出最高傷害。"
	]
}

const CLOSINGS_EN: Array[String] = [
	"What else would you like to discuss, Fellow Daoist?",
	"The sky is %s right now — a fine moment to venture forth!",
	"I hear you have gathered %d/12 Heavenly Dao Shards so far!",
	"Feel free to type any question below — I can chat for hours!",
	"May your cultivation soar unhindered — ask away whenever you wish!",
	"Good company makes the immortal path twice as enjoyable!"
]

const CLOSINGS_ZHTW: Array[String] = [
	"道友還想聊聊哪方面的修仙見聞呢？",
	"此刻天色正值 %s，正是出城歷練的好時機！",
	"聽聞道友已收集到 %d/12 塊天道碎片了呢！",
	"道友儘管在下方輸入任何問題，老夫知無不言！",
	"祝道友道心穩固、早日突破新境界！",
	"與道友品茶論道真是暢快，隨時歡迎再來！"
]

static func _ensure_rng() -> void:
	if not _rng_ready:
		_rng.randomize()
		_rng_ready = true

static func strip_vn_diacritics(text: String) -> String:
	var s: String = text.to_lower().strip_edges()
	var repl: Array = [
		["àáạảãâầấậẩẫăằắặẳẵ", "a"],
		["èéẹẻẽêềếệểễ", "e"],
		["ìíịỉĩ", "i"],
		["òóọỏõôồốộổỗơờớợởỡ", "o"],
		["ùúụủũưừứựửữ", "u"],
		["ỳýỵỷỹ", "y"],
		["đ", "d"]
	]
	for pair in repl:
		var chars: String = pair[0]
		var target: String = pair[1]
		for i in range(chars.length()):
			s = s.replace(chars.substr(i, 1), target)
	return s

static func get_persona(persona_id: String) -> Dictionary:
	if PERSONAS.has(persona_id):
		return PERSONAS[persona_id]
	return PERSONAS["tan_tu"]

static func get_rotating_topic_choices(persona_id: String, turn_idx: int = 0) -> Array[Dictionary]:
	var p: Dictionary = get_persona(persona_id)
	var base_topics: Array = p.get("topics", ["tu_luyen", "thien_dao", "vuong_thu", "kinh_te"])
	var all_keys: Array = TOPIC_LABELS.keys()
	var picked: Array[String] = []
	# Luôn trộn 2 chủ đề đặc trưng nhân cách + 2 chủ đề xoay vòng toàn Tam Giới -> 15 phút luôn có đề tài mới!
	for i in range(2):
		if base_topics.size() > 0:
			var tk: String = str(base_topics[(turn_idx + i) % base_topics.size()])
			if not (tk in picked):
				picked.append(tk)
	var offset: int = (turn_idx * 3 + absi(persona_id.hash())) % all_keys.size()
	for j in range(all_keys.size()):
		if picked.size() >= 4:
			break
		var cand: String = str(all_keys[(offset + j) % all_keys.size()])
		if not (cand in picked):
			picked.append(cand)

	var loc_n: Node = null
	var ml_c := Engine.get_main_loop()
	if ml_c is SceneTree:
		loc_n = (ml_c as SceneTree).root.get_node_or_null("Loc")
	var out: Array[Dictionary] = []
	for k in picked:
		var lbl_v: String = str(TOPIC_LABELS.get(k, k))
		if loc_n and loc_n.has_method("tx"):
			lbl_v = str(loc_n.call("tx", lbl_v))
		out.append({"id": k, "label": lbl_v})
	return out

static func _get_active_lang() -> String:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var loc := (ml as SceneTree).root.get_node_or_null("Loc")
		if loc and loc.has_method("get_language"):
			return str(loc.call("get_language"))
	return "vi"

static func _generate_multilingual_reply(lang: String, persona: Dictionary, resolved_intent: String, ctx: Dictionary) -> String:
	var loc_n: Node = null
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		loc_n = (ml as SceneTree).root.get_node_or_null("Loc")
	var p_name: String = str(ctx["name"])
	var cls_tr: String = str(loc_n.call("tx", str(ctx["class"]))) if (loc_n and loc_n.has_method("tx")) else str(ctx["class"])
	var realm_tr: String = str(loc_n.call("tx", str(ctx["realm_disp"]))) if (loc_n and loc_n.has_method("tx")) else str(ctx["realm_disp"])
	var phase_tr: String = str(loc_n.call("tx", str(ctx["phase"]))) if (loc_n and loc_n.has_method("tx")) else str(ctx["phase"])
	var npc_nm: String = str(loc_n.call("tx", str(persona["name"]))) if (loc_n and loc_n.has_method("tx")) else str(persona["name"])

	var openers: Array[String] = OPENERS_EN if lang == "en" else OPENERS_ZHTW
	var bodies_map: Dictionary = TOPIC_BODIES_EN if lang == "en" else TOPIC_BODIES_ZHTW
	var closings: Array[String] = CLOSINGS_EN if lang == "en" else CLOSINGS_ZHTW
	var fallback_topics: Array = persona.get("topics", ["tu_luyen", "thien_dao", "xuyen_khong"])

	for attempt in range(24):
		var salt: int = _turn_counter * 19 + attempt * 37 + _rng.randi_range(0, 991)
		var op_tpl: String = openers[absi(salt) % openers.size()]
		var opener: String = op_tpl
		if op_tpl.count("%s") == 1:
			opener = op_tpl % p_name
		elif op_tpl.count("%s") == 2:
			if "sky" in op_tpl or "之際" in op_tpl:
				opener = op_tpl % [phase_tr, p_name]
			elif "path" in op_tpl or "傳承" in op_tpl:
				opener = op_tpl % [cls_tr, p_name]
			else:
				opener = op_tpl % [p_name, realm_tr]

		var body: String = ""
		match resolved_intent:
			"greet":
				body = ("I am %s. Seeing you cultivate at %s brings joy to Immortal City!" % [npc_nm, realm_tr]) if lang == "en" else ("老夫乃 %s。見道友已修至 %s，仙城上下皆感欣慰！" % [npc_nm, realm_tr])
			"farewell":
				body = "Safe travels across the Three Realms! Return with tales of your breakthroughs!" if lang == "en" else "願道友三界歷練一路平安，突破新境記得再來品茶！"
			"thanks":
				body = "No need for formalities — fellow cultivators always aid one another on the Dao!" if lang == "en" else "道友客氣了！同修大道理當守望相助！"
			"identity":
				body = ("I am %s. Whenever you need wisdom on cultivation or the Three Realms, just speak with me." % npc_nm) if lang == "en" else ("在下便是 %s，凡有關三界修煉與秘境之事皆可前來詢問。" % npc_nm)
			"weather":
				body = ("It is currently %s. The 30-minute day-night cycle paints the sky and translucent clouds beautifully!" % phase_tr) if lang == "en" else ("此刻正值 %s，三十分鐘日夜輪轉令天際雲海流光溢彩！" % phase_tr)
			"phap_tuong":
				body = ("Your Dao Avatar awakens at Soul Formation! You can toggle it beneath your portrait anytime.") if lang == "en" else ("化神法相需達化神期方可覺醒，開啟後可於頭像下方隨時切換顯示！")
			"advice_power":
				body = ("To surge in Combat Power: equip a matching %s Dharma Artifact + 3-piece Armor Set, level your Cultivation Technique, and refine Formation Disks!" % cls_tr) if lang == "en" else ("想快速提升戰力：穿戴本命 %s 法寶與三件套裝、修煉功法層數，並搭配高階陣盤！" % cls_tr)
			_:
				var tk: String = resolved_intent if bodies_map.has(resolved_intent) else str(fallback_topics[absi(salt) % fallback_topics.size()])
				var pool: Array = bodies_map.get(tk, bodies_map["tu_luyen"])
				body = str(pool[absi(salt + attempt) % pool.size()])

		var cl_tpl: String = closings[absi(salt + 11) % closings.size()]
		var closing: String = (cl_tpl % int(ctx["shards"])) if "%d" in cl_tpl else ((cl_tpl % phase_tr) if "%s" in cl_tpl else cl_tpl)
		var cand: String = "%s %s %s" % [opener, body, closing]
		if not (cand in _recent_lines):
			return cand
	return "%s %s (#%d)" % [openers[0] % p_name, str((bodies_map["tu_luyen"] as Array)[0]), _turn_counter]

static func _get_live_context() -> Dictionary:
	var p_name: String = "Đạo Hữu"
	var cls: String = "Kiếm Tu"
	var r_idx: int = 0
	var realm_disp: String = "Luyện Khí Tầng 1"
	var shards: int = 0
	var phase: String = "Ban Ngày"
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var tree := ml as SceneTree
		var g := tree.root.get_node_or_null("Global")
		if g:
			if "player_name" in g and not str(g.get("player_name")).is_empty():
				p_name = str(g.get("player_name"))
			if "selected_class" in g:
				cls = str(g.get("selected_class"))
			if "realm_index" in g:
				r_idx = int(g.get("realm_index"))
			if g.has_method("get_realm_display_name"):
				realm_disp = str(g.call("get_realm_display_name"))
			if g.has_method("get_thien_dao_shard_count"):
				shards = int(g.call("get_thien_dao_shard_count"))
		var wam := tree.root.get_node_or_null("WorldAtmosphere")
		if wam and ("current_phase_name" in wam):
			phase = str(wam.get("current_phase_name"))
	return {
		"name": p_name,
		"class": cls,
		"realm_index": r_idx,
		"realm_disp": realm_disp,
		"shards": shards,
		"phase": phase
	}

static func _detect_intent(user_text: String) -> String:
	var norm: String = " " + strip_vn_diacritics(user_text) + " "
	for row in KEYWORD_INTENTS:
		var keys: Array = row["keys"]
		for kw in keys:
			if str(kw) in norm:
				return str(row["intent"])
	return ""

static func _format_opener(ctx: Dictionary, salt: int) -> String:
	var r_idx: int = int(ctx["realm_index"])
	var p_name: String = str(ctx["name"])
	var cls: String = str(ctx["class"])
	var r_disp: String = str(ctx["realm_disp"])
	var phase: String = str(ctx["phase"])
	var bank: Array[String] = OPENERS_LOW_REALM if r_idx < 2 else (OPENERS_MID_REALM if r_idx < 7 else OPENERS_HIGH_REALM)
	var tpl: String = bank[absi(salt) % bank.size()]
	var ph_cnt: int = tpl.count("%s")
	if ph_cnt == 1:
		return tpl % p_name
	if ph_cnt == 2:
		if "hệ %s" in tpl or "căn cốt %s" in tpl:
			return tpl % [p_name, cls]
		if "ánh %s" in tpl or "lúc %s" in tpl:
			return tpl % [phase, p_name] if tpl.find("ánh") < tpl.find("%s") else (tpl % [p_name, phase])
		if "tu vi %s" in tpl or "cảnh giới %s" in tpl or "cường giả %s" in tpl or "đại năng %s" in tpl:
			return tpl % [r_disp, p_name]
		return tpl % [p_name, r_disp]
	return tpl

static func _format_closing(ctx: Dictionary, salt: int) -> String:
	var tpl: String = CLOSING_HOOKS[absi(salt) % CLOSING_HOOKS.size()]
	if "%d" in tpl:
		return tpl % int(ctx["shards"])
	if "%s" in tpl:
		return tpl % str(ctx["phase"])
	return tpl

static func _build_intent_body(intent: String, persona: Dictionary, ctx: Dictionary, salt: int) -> String:
	var spec: Array = persona.get("specialty", [])
	var r_idx: int = int(ctx["realm_index"])
	match intent:
		"greet":
			var greets: Array[String] = [
				"Rất vui được gặp mặt! Ta là %s (%s). Hôm nay %s ở Tiên Thành thật dễ chịu." % [str(persona["name"]), str(persona["role"]), str(ctx["phase"])],
				"Đạo hữu khỏe chứ? Thấy %s tu luyện tới %s mà ta cũng thấy phấn chấn lây!" % [str(ctx["name"]), str(ctx["realm_disp"])],
				"Chào nhé! Vừa đúng lúc ta đang rảnh tay, đạo hữu muốn bàn chuyện tu hành hay săn Yêu Vương?"
			]
			return greets[absi(salt) % greets.size()]
		"farewell":
			var byes: Array[String] = [
				"Bảo trọng trên tiên lộ nhé! Khi nào săn được bảo vật quý hay độ kiếp xong nhớ quay lại kể ta nghe!",
				"Hẹn sớm gặp lại đạo hữu! Chúc đạo hữu vạn sự thuận lợi, trảm yêu bách phát bách trúng!",
				"Đi đường bình an nhé — nhớ mang theo Đan Hồi Máu và giữ vững đạo tâm!"
			]
			return byes[absi(salt) % byes.size()]
		"thanks":
			var thx: Array[String] = [
				"Có gì đâu mà khách sáo! Đồng đạo Tam Giới giúp đỡ lẫn nhau là chuyện nên làm.",
				"Đa lễ rồi! Thấy đạo hữu ngày càng cường đại chính là niềm vui lớn nhất của ta.",
				"Haha, không có chi! Sau này thành Thánh Nhân đừng quên người quen cũ ở Tiên Thành là được!"
			]
			return thx[absi(salt) % thx.size()]
		"identity":
			return "Ta là %s — %s. Tính ta vốn %s. %s" % [
				str(persona["name"]), str(persona["role"]), str(persona["style"]),
				str(spec[absi(salt) % spec.size()]) if not spec.is_empty() else ""
			]
		"weather":
			var w_lines: Array[String] = [
				"Hiện tại đang là %s! Chu kỳ ngày đêm ở Tam Giới dài 30 phút (20 phút ngày, 10 phút đêm trăng) — mỗi khắc đều đổi màu bầu trời và mây rất đẹp!" % str(ctx["phase"]),
				"Trời %s thế này mà ngự khí bay xuyên qua tầng mây trong suốt trên đỉnh thành thì tuyệt trần luôn đấy!" % str(ctx["phase"]),
				"Lúc %s linh khí lưu chuyển êm dịu lắm, rất hợp ngồi thiền hoặc dạo quanh Quảng Trường đàm đạo." % str(ctx["phase"])
			]
			return w_lines[absi(salt) % w_lines.size()]
		"phap_tuong":
			if r_idx >= 4:
				return "Đạo hữu đã đạt %s rồi — Pháp Tướng Hóa Thần đã mở khóa! Đạo hữu có thể bấm nút [✦ PT:Bật/Tắt] dưới chân dung để tùy chỉnh hiển thị." % str(ctx["realm_disp"])
			return "Pháp Tướng chỉ chính thức thức tỉnh khi đạo hữu đột phá Hóa Thần Kỳ (cảnh giới thứ 5)! Hiện tại đạo hữu đang ở %s, cứ vững bước tu luyện nhé!" % str(ctx["realm_disp"])
		"advice_power":
			var advs: Array[String] = [
				"Muốn tăng lực chiến nhanh nhất: 1) Đeo đủ Pháp Bảo đúng hệ %s & Bộ Giáp; 2) Luyện tầng Công Pháp trong Hành Trang; 3) Rèn thêm Trận Bàn và uống Đan chỉ số vĩnh viễn!" % str(ctx["class"]),
				"Nếu thấy quái đánh đau, hãy thử chuyển sang bộ Giáp Nặng (Kim Long tăng DEF hoặc Huyết Long tăng HP) kết hợp Trận Bàn Bát Quái!",
				"Cường hóa Pháp Bảo và Y Phục lên +5 trước rất dễ và tăng lực chiến thấy rõ ngay lập tức, đạo hữu thử xem!"
			]
			return advs[absi(salt) % advs.size()]
		_:
			if TOPIC_BODIES.has(intent):
				var t_arr: Array = TOPIC_BODIES[intent]
				# Luân phiên giữa câu đặc trưng nhân cách & kho kiến thức chủ đề
				if (salt % 3 == 0) and not spec.is_empty():
					return str(spec[absi(salt / 3) % spec.size()])
				return str(t_arr[absi(salt) % t_arr.size()])
	return ""

static func generate_reply(persona_id: String, topic_or_input: String = "", is_free_text: bool = false) -> String:
	_ensure_rng()
	_turn_counter += 1
	var persona: Dictionary = get_persona(persona_id)
	var ctx: Dictionary = _get_live_context()
	var spec: Array = persona.get("specialty", [])

	var resolved_intent: String = ""
	if is_free_text and not topic_or_input.strip_edges().is_empty():
		resolved_intent = _detect_intent(topic_or_input)
	elif not topic_or_input.is_empty() and TOPIC_BODIES.has(topic_or_input):
		resolved_intent = topic_or_input

	var active_lang: String = _get_active_lang()
	if active_lang != "vi":
		var ml_line: String = _generate_multilingual_reply(active_lang, persona, resolved_intent, ctx)
		_recent_lines.append(ml_line)
		if _recent_lines.size() > MAX_HISTORY:
			_recent_lines.pop_front()
		return ml_line

	# Nếu người chơi gõ tự do không trúng từ khóa cụ thể -> chọn ngẫu nhiên 1 chủ đề của nhân vật & phản hồi tự nhiên
	var fallback_topics: Array = persona.get("topics", ["tu_luyen", "thien_dao", "xuyen_khong"])
	var best_line: String = ""
	for attempt in range(28):
		var salt: int = _turn_counter * 17 + attempt * 31 + _rng.randi_range(0, 997)
		var opener: String = _format_opener(ctx, salt)
		var body: String = ""
		if not resolved_intent.is_empty():
			body = _build_intent_body(resolved_intent, persona, ctx, salt + attempt)
		if body.is_empty():
			if attempt % 2 == 0 and not spec.is_empty():
				body = str(spec[absi(salt) % spec.size()])
			else:
				var ft: String = str(fallback_topics[absi(salt) % fallback_topics.size()])
				var t_pool: Array = TOPIC_BODIES.get(ft, TOPIC_BODIES["tu_luyen"])
				body = str(t_pool[absi(salt / 2) % t_pool.size()])
		var closing: String = _format_closing(ctx, salt + 7 + attempt * 5)
		var candidate: String = "%s %s %s" % [opener, body, closing]
		if not (candidate in _recent_lines):
			best_line = candidate
			break

	if best_line.is_empty():
		# Đảm bảo tuyệt đối 0 câu trùng ngay cả sau 100+ lượt liên tục!
		var fallback_spec: String = str(spec[_turn_counter % spec.size()]) if not spec.is_empty() else "Tiên lộ dài rộng, chúc đạo hữu luôn vững bước!"
		best_line = "%s %s (Lượt đàm đạo thứ %d — %s)" % [_format_opener(ctx, _turn_counter), fallback_spec, _turn_counter, str(ctx["phase"])]

	_recent_lines.append(best_line)
	if _recent_lines.size() > MAX_HISTORY:
		_recent_lines.pop_front()
	return best_line

static func generate_ambient_bubble(persona_id: String) -> String:
	_ensure_rng()
	var active_lang: String = _get_active_lang()
	if active_lang != "vi":
		var b_map: Dictionary = TOPIC_BODIES_EN if active_lang == "en" else TOPIC_BODIES_ZHTW
		var p: Dictionary = get_persona(persona_id)
		var topics: Array = p.get("topics", ["tu_luyen"])
		var tk: String = str(topics[_rng.randi() % topics.size()])
		var pool: Array = b_map.get(tk, b_map["tu_luyen"])
		var raw_ml: String = str(pool[_rng.randi() % pool.size()])
		return raw_ml.substr(0, 72) + ("..." if raw_ml.length() > 72 else "")
	var persona: Dictionary = get_persona(persona_id)
	var spec: Array = persona.get("specialty", [])
	if spec.is_empty():
		return "Chúc đạo hữu tu luyện thuận lợi!"
	var raw: String = str(spec[_rng.randi() % spec.size()])
	# Rút gọn gọn gàng cho bong bóng 3D trên đầu NPC (tối đa ~78 ký tự)
	if raw.length() > 78:
		var dot_idx: int = raw.find(".")
		if dot_idx > 18 and dot_idx <= 78:
			return raw.substr(0, dot_idx + 1)
		return raw.substr(0, 75) + "..."
	return raw

static func clear_history() -> void:
	_recent_lines.clear()
	_turn_counter = 0
