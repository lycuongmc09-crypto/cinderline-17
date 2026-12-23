-- CINDERLINE 17 — story content (src/story.lua)
-- Radio audio is English synthetic voice; Vietnamese text below is the
-- in-game subtitle / UI text. pickup_clamp intentionally describes the
-- REAL controls (hold/release RMB) because the English audio says otherwise.

local story = {}

story.radio = {
    intro_1 = {
        speaker = "nightjar",
        en = "Meridian Seventeen. Once they called it the city of glass. Now it only remembers how to kneel.",
        vi = "Meridian 17. Từng được gọi là thành phố thủy tinh. Giờ nó chỉ còn nhớ cách quỳ gối.",
        dur = 7.1,
    },
    intro_2 = {
        speaker = "nightjar",
        en = "I'm Nightjar. You're Relay Nine. That key in your harness is the only voice this city has left.",
        vi = "Tôi là Nightjar. Bạn là Relay 9. Chiếc chìa khóa trong bộ dây lưng là tiếng nói cuối cùng còn lại của thành phố này.",
        dur = 6.7,
    },
    intro_3 = {
        speaker = "nightjar",
        en = "Directorate checkpoints are sealing the district. Get to the Ashen Quarter, and don't let them scan you.",
        vi = "Các trạm kiểm soát của Directorate đang khóa chặt khu này. Hãy tới Khu Tro Tàn, và đừng để chúng quét được bạn.",
        dur = 6.4,
    },
    ch1_start = {
        speaker = "nightjar",
        en = "Welcome to the Ashen Quarter, Relay. The checkpoint ahead is blind on the east side. Find a way through.",
        vi = "Chào mừng tới Khu Tro Tàn, Relay. Trạm kiểm soát phía trước mù ở phía đông. Hãy tìm đường lách qua.",
        dur = 7.6,
    },
    ch1_barricade = {
        speaker = "nightjar",
        en = "They've jammed the gate. Use the Vector Clamp on that fuel canister. Pick it up, then launch it at the barricade.",
        vi = "Chúng đã khóa cổng. Dùng Vector Clamp kéo bình nhiên liệu kia lên, rồi phóng thẳng vào rào chắn.",
        dur = 7.6,
    },
    ch1_clear = {
        speaker = "nightjar",
        en = "Gate's open. Move through before the Sentinel patrol reacquires you.",
        vi = "Cổng đã mở. Đi qua trước khi tuần tra Sentinel khóa lại được vị trí của bạn.",
        dur = 4.6,
    },
    ch2_start = {
        speaker = "nightjar",
        en = "Dry Canal. The Silence Protocol drained it for the foundries. Keep low, and watch for the husks. They used to be citizens.",
        vi = "Kênh Khô. Giao thức Im Lặng đã rút cạn nước cho các lò đúc. Hãy cúi thấp và coi chừng lũ husk. Chúng từng là dân thường.",
        dur = 9.7,
    },
    ch2_valve = {
        speaker = "nightjar",
        en = "The sluice is jammed. Find the two valves, bring the pressure up, and the canal will do the rest.",
        vi = "Cống đang kẹt. Tìm hai van, tăng áp suất lên, kênh sẽ tự làm phần còn lại.",
        dur = 6.6,
    },
    ch2_done = {
        speaker = "nightjar",
        en = "Sluice is open. Get to the foundry lift.",
        vi = "Cống đã mở. Tới thang máy xưởng đúc đi.",
        dur = 3.2,
    },
    ch3_start = {
        speaker = "nightjar",
        en = "Foundry Line. This is where they melt down the truth. Pulse rounds burn through Sentinel plating faster than their shields recharge.",
        vi = "Dây chuyền lò. Nơi chúng nấu chảy sự thật. Đạn xung xuyên giáp của Sentinel nhanh hơn tốc độ hồi khiên của chúng.",
        dur = 8.2,
    },
    ch3_power = {
        speaker = "nightjar",
        en = "The gantry lift is dead. Route power to the lift console. Three breakers. I'll light them up on your HUD.",
        vi = "Thang máy giàn đã mất điện. Hãy cấp điện vào bàn điều khiển. Ba cầu dao. Tôi sẽ đánh dấu chúng trên HUD.",
        dur = 7.8,
    },
    ch3_lift = {
        speaker = "nightjar",
        en = "Lift is live. All the way to the Relay Spire. You're doing well, Relay.",
        vi = "Thang máy đã có điện. Lên thẳng tới Tháp Truyền Phát. Làm tốt lắm, Relay.",
        dur = 6.1,
    },
    ch4_start = {
        speaker = "nightjar",
        en = "Relay Spire. The broadcast array is at the top. Warden controls the lock. He won't let you through with words.",
        vi = "Tháp Truyền Phát. Đài phát sóng nằm ở đỉnh tháp. Warden giữ khóa. Hắn sẽ không để bạn qua bằng lời nói.",
        dur = 8.6,
    },
    ch4_warden = {
        speaker = "nightjar",
        en = "That's Warden. Hit him while his shield is down, and aim for the core when it opens.",
        vi = "Đó là Warden. Đánh hắn khi khiên sập xuống, và nhắm vào lõi khi nó mở ra.",
        dur = 5.5,
    },
    ch4_core = {
        speaker = "nightjar",
        en = "His shield is down! Pour everything you have into the core!",
        vi = "Khiên của hắn sập rồi! Dồn hết hỏa lực vào lõi đi!",
        dur = 3.8,
    },
    ch4_win = {
        speaker = "nightjar",
        en = "Signal is live. Meridian, this is Nightjar. The Silence is broken. If you can hear this, you are not alone.",
        vi = "Tín hiệu đã lên sóng. Meridian, tôi là Nightjar. Im Lặng đã vỡ. Nếu nghe được tin này, bạn không hề đơn độc.",
        dur = 9.3,
    },
    ["end"] = {
        speaker = "nightjar",
        en = "The fires of Meridian Seventeen are still burning. But for the first time in seventeen years, so is hope. This is Relay Nine, signing off.",
        vi = "Lửa ở Meridian 17 vẫn còn cháy. Nhưng lần đầu sau mười bảy năm, hy vọng cũng vậy. Tôi là Relay 9. Hết tin.",
        dur = 9.9,
    },
    death_1 = {
        speaker = "nightjar",
        en = "Relay? Relay, answer me! Come on...",
        vi = "Relay? Relay, trả lời đi! Nào...",
        dur = 4.3,
    },
    pickup_clamp = {
        speaker = "nightjar",
        en = "Vector Clamp online. Aim at a marked object, pull it in with left mouse button, and launch it with the right.",
        -- REAL controls: hold RMB to pull/latch, release RMB to launch.
        vi = "Vector Clamp trực tuyến. Giữ chuột phải để kéo vật được đánh dấu, thả chuột phải để phóng nó đi.",
        dur = 7.2,
    },
    low_health = {
        speaker = "nightjar",
        en = "You're bleeding out. Find a stim, or don't make me do this alone.",
        vi = "Bạn sắp chết vì mất máu. Tìm stim đi, đừng bắt tôi làm việc này một mình.",
        dur = 4.9,
    },
    checkpoint = {
        speaker = "nightjar",
        en = "Checkpoint synced. Signal is still ours.",
        vi = "Đã đồng bộ trạm kiểm soát. Tín hiệu vẫn thuộc về chúng ta.",
        dur = 3.3,
    },
    warden_taunt = {
        speaker = "warden",
        en = "You carry a voice they fear. I will fold it into silence.",
        vi = "Ngươi mang một tiếng nói khiến chúng khiếp sợ. Ta sẽ bẻ nó thành im lặng.",
        dur = 4.7,
    },
    warden_phase = {
        speaker = "warden",
        en = "The Silence is mercy. You are only noise.",
        vi = "Im lặng là lòng khoan dung. Ngươi chỉ là tạp âm.",
        dur = 3.8,
    },
    warden_death = {
        speaker = "warden",
        en = "No... the signal... it cannot...",
        vi = "Không... tín hiệu... không thể nào...",
        dur = 3.3,
    },
}

story.objectives = {
    ch1_reach = {
        vi = "Tới trạm kiểm soát phía đông",
        hint = "Đi thẳng theo con phố. Nhặt Vector Clamp khi thấy nó ở phía trước.",
    },
    ch1_clamp = {
        vi = "Phá rào chắn bằng bình nhiên liệu",
        hint = "Giữ chuột phải để kéo bình cam lên, thả chuột phải để phóng vào rào chắn.",
    },
    ch1_gate = {
        vi = "Qua cổng đông, rời Khu Tro Tàn",
        hint = "Đi qua chỗ rào vừa nổ, theo dấu kim cương trên HUD.",
    },
    ch2_sluice = {
        vi = "Mở hai van cống",
        hint = "Một van sát tường trái, một van sát tường phải dọc kênh. Tìm đèn báo đỏ là thấy chúng.",
    },
    ch2_cross = {
        vi = "Vượt Kênh Khô tới thang máy xưởng đúc",
        hint = "Cổng cống đã mở. Chạy thẳng tới cuối kênh, coi chừng husk lao tới sau lưng.",
    },
    ch3_breakers = {
        vi = "Cấp điện bằng ba cầu dao",
        hint = "Ba cầu dao nằm sát tường hai bên xưởng. Đèn chuyển xanh là đã đóng xong từng cái.",
    },
    ch3_lift = {
        vi = "Lên thang máy giàn tới Tháp Truyền Phát",
        hint = "Thang máy ở cuối xưởng. Bước vào vùng sáng khi điện đã có.",
    },
    ch4_reach = {
        vi = "Vào sân thượng Tháp Truyền Phát",
        hint = "Qua cầu phụ tới đấu trường phát sóng. Đồng bộ trạm kiểm soát trước khi chạm trán Warden.",
    },
    ch4_boss = {
        vi = "Hạ Warden",
        hint = "Chờ khiên của hắn sập rồi bắn vào lõi. Bắn vào lõi gây sát thương lớn hơn hẳn.",
    },
    ch4_broadcast = {
        vi = "Kích hoạt bảng phát sóng",
        hint = "Tới bàn điều khiển ở cuối sân thượng và đứng vào vòng kích hoạt.",
    },
}

story.chapters = {
    {
        index = 1,
        vi_title = "KHU TRO TÀN",
        en_title = "ASHEN QUARTER",
        vi_subtitle = "Phố ướt mưa và trạm kiểm soát phía đông",
        tagline = "Thành phố từng bằng kính, giờ chỉ biết quỳ gối.",
    },
    {
        index = 2,
        vi_title = "KÊNH KHÔ",
        en_title = "DRY CANAL",
        vi_subtitle = "Cống nước và những người từng là dân thường",
        tagline = "Chúng từng là công dân. Giờ chỉ còn tiếng bước chân trên nền kênh khô.",
    },
    {
        index = 3,
        vi_title = "DÂY CHUYỀN LÒ",
        en_title = "FOUNDRY LINE",
        vi_subtitle = "Xưởng đúc nơi sự thật bị nấu chảy",
        tagline = "Ba cầu dao, một thang máy, và cả xưởng đang nhìn bạn.",
    },
    {
        index = 4,
        vi_title = "THÁP TRUYỀN PHÁT",
        en_title = "RELAY SPIRE",
        vi_subtitle = "Đài phát sóng ở đỉnh thành phố",
        tagline = "Phá khóa im lặng. Phát phần còn lại cho cả thành phố.",
    },
}

story.endingCaption = {
    vi = "Meridian 17 đã lắng nghe. Lần đầu sau mười bảy năm, thành phố không còn im lặng.",
    en = "Meridian-17 is listening. For the first time in seventeen years, the city is no longer silent.",
}

story.credits = {
    {
        heading = "PHÁT TRIỂN & CÂU CHUYỆN",
        lines = {
            "Thiết kế màn chơi, lập trình hệ thống và kiểm thử — nhóm phát triển CINDERLINE 17 cùng các agent lập trình",
            "Cốt truyện, lời thoại radio, mục tiêu nhiệm vụ và phụ đề tiếng Việt — bộ phận cốt truyện (Nightjar narrative)",
            "Nightjar — người điều phối qua radio, tiếng nói dẫn đường của Relay 9 suốt bốn chương",
            "Relay 9 — nhân vật người chơi, người đưa chìa khóa phát sóng xuyên qua Meridian-17",
        },
    },
    {
        heading = "CÔNG NGHỆ",
        lines = {
            "LÖVE 11.5 — runtime và vòng lặp trò chơi",
            "g3d 1.6.0 — thư viện kết xuất 3D mã nguồn mở theo giấy phép MIT, đóng gói kèm dự án",
            "Hệ thống vật lý, vũ khí, kẻ địch và giao diện viết riêng cho CINDERLINE 17",
        },
    },
    {
        heading = "MÔ HÌNH & HÌNH ẢNH",
        lines = {
            "Mô hình 3D low-poly — Kenney (blaster-kit, city-kit-commercial, city-kit-industrial, city-kit-roads, factory-kit, mini-characters, modular-space-kit, space-station-kit, survival-kit), CC0 1.0",
            "Bề mặt asphalt, gạch, bê tông, thép gợn sóng, tấm kim loại, đá lát, gỉ sắt và gạch men — ambientCG, CC0 1.0",
            "Poster tuyên truyền, biển neon, huy hiệu Directorate/Relay và sprite giao diện — vẽ thủ tục tại chỗ bằng Python/PIL",
            "Hiệu ứng hình ảnh, bầu trời đêm và ánh sáng sân khấu biên trình riêng cho từng chương",
        },
    },
    {
        heading = "ÂM THANH & GIỌNG ĐỌC",
        lines = {
            "Giọng radio tiếng Anh tổng hợp bằng Microsoft SAPI — Zira cho Nightjar, David cho Warden; xử lý hậu kỳ, lọc radio và nén OGG tại chỗ",
            "Nhạc nền, âm thanh môi trường và hiệu ứng âm thanh — tổng hợp thủ tục bằng Python/NumPy, không dùng bản thu thương mại",
            "Hiệu ứng phụ — Kenney audio packs, CC0 1.0",
        },
    },
    {
        heading = "CHỮ VIẾT & GIAO DIỆN",
        lines = {
            "Barlow Condensed, Be Vietnam Pro, Oswald, Share Tech Mono, JetBrains Mono, Rajdhani — Google Fonts, SIL Open Font License 1.1 (OFL)",
        },
    },
    {
        heading = "LỜI CẢM ƠN",
        lines = {
            "Cảm ơn các dự án mã nguồn mở và các bộ tài nguyên CC0/OFL đã làm nên trò chơi này.",
            "Và cảm ơn bạn — người đã lắng nghe Meridian-17. Tần số 17 vẫn mở.",
        },
    },
}

-- Vietnamese gameplay tips shown on the death screen.
story.tips = {
    "Khiên của Warden sập xuống là lúc bắn vào lõi. Đừng lãng phí đạn vào giáp năng lượng khi nó còn bật.",
    "Giữ chuột phải để kéo vật đã đánh dấu, thả chuột phải để phóng. Bình nhiên liệu phóng trúng rào chắn sẽ nổ tung.",
    "Husk lao rất nhanh ở cự ly gần. Lùi lại, nấp sau vật cản và bắn khi chúng bắt đầu vồ.",
    "Drone bay cao và khó giữ tâm ngắm khi bạn đứng yên. Di chuyển liên tục và bắn theo đường bay của chúng.",
    "Đạn Pulse xuyên giáp địch nhanh hơn khiên của chúng hồi. Bắn dồn vào một mục tiêu hiệu quả hơn đổi mục tiêu liên tục.",
    "Thùng nhiên liệu gần Sentinel là vũ khí mạnh nhất của bạn. Phóng nó trước khi xả một băng đạn.",
    "Đừng băng thẳng qua giữa Kênh Khô. Husk nghe tiếng động và lao tới từ hai phía tường kênh.",
    "Mỗi cầu dao trong xưởng đúc đều có đèn đỏ. Đi vòng theo tường, tránh băng ngang giữa xưởng khi drone đang tuần tra.",
    "Nghe tín hiệu đồng bộ checkpoint: tới mốc đó rồi vị trí hồi sinh mới được lưu. Đừng vội lao vào trận tiếp theo.",
    "Khi máu thấp, Nightjar sẽ nhắc. Hãy tìm stim ở hai bên đường thay vì cố đi tiếp.",
    "Ở pha hai, Warden bắn nhiều tia hơn và gọi thêm Sentinel. Giữ khoảng cách, dùng vật che chắn và chờ lõi mở.",
    "Nếu vật bị kéo rơi khỏi tầm giữ, thả chuột phải rồi giữ lại để khóa lại. Đừng giữ chuột cho tới khi vật bay khỏi tầm.",
}

return story
