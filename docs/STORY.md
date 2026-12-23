# CINDERLINE 17 — Kinh thánh kể chuyện

Tài liệu này là bản chuẩn nội dung cho phần cốt truyện của trò chơi: thế giới,
nhân vật, bốn chương, giọng kể và những ranh giới không nên phá vỡ khi viết
thêm thoại, biển hiệu hay phụ đề. Mọi dòng radio trong trò chơi đều nằm trong
`src/story.lua` (mục `radio`); file đó là nguồn thoại chính thức, tài liệu này
giải thích vì sao các dòng thoại lại như vậy.

## 1. Thế giới: Meridian-17

Meridian-17 từng là một thành phố hiện đại xây bằng kính và thép — nơi người ta
tự hào gọi nó là "thành phố thủy tinh". Mười bảy năm trước, Directorate tiếp
quản thành phố bằng một cuộc đổi quyền lực không tiếng súng trên truyền hình:
mọi kênh phát sóng bị hợp nhất làm một, mọi trạm phát tự do bị niêm phong, và
thành phố bị đặt dưới **Giao thức Im Lặng (Silence Protocol)**.

Im Lặng không phải lệnh cấm nói. Nó tinh vi hơn thế. Người dân vẫn nói chuyện,
vẫn đi làm, vẫn xem màn hình — chỉ là không còn ai nghe thấy ai ngoài tiếng nói
được phép phát ra từ Directorate. Thành phố không bị bịt miệng; nó bị chiếm
tần số.

Dưới lớp kính vỡ, Meridian-17 của hiện tại là một nơi run rẩy:

- **Mưa và tro.** Tro từ các lò đúc rơi quanh năm, bám lên mái tôn, lên vai áo,
  lên mặt đường ướt. Người ta gọi quận nghèo nhất là Khu Tro Tàn vì nơi đó
  không bao giờ sạch được.
- **Đèn màu của kiểm soát.** Đường phố sáng bằng đèn đường màu hổ phách, biển
  neon và ánh đỏ của trạm kiểm soát. Đẹp, nhưng là thứ ánh sáng có chủ.
- **Poster hai phía.** Tường thành phố dán song song poster của Directorate
  ("IM LẶNG LÀ TRẬT TỰ") và những poster kháng chiến xé vụn, chữ bị cạo mất
  một nửa. Người đi đường nhìn cả hai và cúi đầu đi tiếp.

Con số 17 ám cả thành phố: mười bảy năm Im Lặng, tần số phát sóng khẩn cấp 17,
khu phố Meridian-17, và tên gọi của chính người đưa tin.

## 2. Directorate và Giao thức Im Lặng

Directorate là cơ quan cầm quyền của thành phố sau cuộc tiếp quản. Nó không cai
trị bằng khủng bố ồn ào mà bằng kiểm soát thông tin và lực lượng tuần tra mang
tên **Sentinel** — những lính bộ binh bọc giáp, khiên năng lượng, súng xung,
nhiệm vụ chính là giữ cho mọi thứ "vào khuôn".

Giao thức Im Lặng gồm ba lớp:

1. **Chiếm sóng.** Mọi kênh truyền thanh, truyền hình và liên lạc vô tuyến đều
   phát một nguồn duy nhất. Ai phát sóng lạ đều bị truy vết.
2. **Kiểm soát thân thể.** Trạm kiểm soát quét nhận diện ở các đầu mối giao
   thông; người bị đánh dấu sẽ bị "cách ly kênh" — cách gọi giảm nhẹ của
   Directorate cho việc đưa đi mà không ai được hỏi.
3. **Biến người thành tín hiệu nhiễu.** Những người chống đối bị giam giữ lâu
   dài trong hệ thống lò đúc và nhà máy của Directorate cuối cùng trở thành
   **husk** — trạng thái kiệt sức, mất phương hướng, chỉ còn phản xạ lao tới
   người sống gần nhất. Chúng không phải quái vật sinh học; chúng là công dân
   bị hệ thống mài mòn tới mức cuối cùng. Nightjar luôn nhắc điều đó khi nhắc
   tới chúng: "They used to be citizens."

Directorate tuyên truyền rằng Im Lặng là khoan dung — là thứ được ban cho để
thành phố khỏi hỗn loạn thêm. Warden, chỉ huy thực địa của nó, tin thật điều đó.
Đó là điểm khiến hắn đáng sợ hơn một kẻ ác đơn thuần.

## 3. Nhân vật

### Relay 9 — người chơi

Relay là danh hiệu của những người đưa tin chạy bằng đường bộ trong thành phố:
họ mang vật, mang thư, và trên hết mang chìa khóa — các mã phát sóng được chia
nhỏ và giao cho nhiều người để một cú bắt giữ không giết chết được toàn bộ
mạng lưới.

Relay 9 là relay cấp chín, cấp cao nhất, và là người cuối cùng còn giữ được
**chìa khóa phát sóng** nguyên vẹn của mạng lưới kháng chiến. Chìa khóa nằm
trong bộ dây lưng của anh ta (trong tài liệu thiết kế gọi là "harness"), không
phải một vật huyền bí: nó là một thiết bị phát được chiếm lại từ hạ tầng cũ của
chính Directorate, có khả năng nối vào đài phát sóng ở đỉnh Tháp Truyền Phát và
phát ra toàn thành phố trên tần số 17.

Relay 9 trầm tính, không có đoạn độc thoại dài. Tính cách của anh ta thể hiện
qua đường chạy: đi xuyên kênh khô, leo xưởng đúc, đứng trước Warden. Người chơi
không nghe tiếng anh ta trong suốt trò chơi — chỉ nghe Nightjar gọi tên anh ta,
và gần cuối, chính anh ta ký bằng tên mình trong dòng kết: "This is Relay Nine,
signing off."

### Nightjar — giọng nói trên radio

Nightjar là người điều phối của mạng kháng chiến, ngồi ở một trạm nghe lén nào
đó trong thành phố và giữ liên lạc bằng radio với Relay 9. Cô là nhân vật kể
chuyện chính trong trò chơi: mười bảy năm theo dõi thành phố bịt miệng người
khiến cô nói ít, chính xác, và luôn để dành một khoảng ấm áp cho những lúc
không cần thiết theo nghĩa chiến thuật.

Giọng của Nightjar trong thoại tiếng Anh là giọng nữ tổng hợp (Microsoft Zira),
đã lọc radio; phụ đề tiếng Việt giữ thái độ của cô: xưng "tôi", gọi người chơi
là "bạn", ngắn gọn khi nguy hiểm, hơi run khi sợ mất Relay (dòng `death_1`).
Cô không bao giờ hô khẩu hiệu dài. Câu nổi tiếng nhất của cô — "If you can hear
this, you are not alone" — được viết như một tin nhắn gửi cho bất kỳ ai đang
nghe, không phải bài diễn văn.

Nightjar biết rõ hạ tầng thành phố: đâu là phía mù của trạm kiểm soát, van nào
mở cổng kênh, cầu dao nào nuôi thang máy giàn. Cô là người duy nhất trong trò
chơi biết toàn bộ đường đi, và cô chia sẻ thông tin đó từng đoạn một, đúng lúc
người chơi cần.

### Warden — người giữ khóa

Warden là chỉ huy an ninh của Directorate tại khu vực Tháp Truyền Phát, bộ giáp
cơ giới cao gần ba mét, một lõi năng lượng lộ ra mỗi khi khiên của hắn sập
xuống. Hắn không giữ tháp vì tham quyền; hắn giữ vì tin rằng thành phố chỉ yên
ổn khi nó im lặng.

Ba câu thoại của hắn (`warden_taunt`, `warden_phase`, `warden_death`) là toàn
bộ triết học của hắn:

- "You carry a voice they fear. I will fold it into silence." — hắn coi tiếng
  nói là mối đe dọa vật lý cần bẻ gãy.
- "The Silence is mercy. You are only noise." — đạo đức của Im Lặng, nói với
  Relay 9 như với một định nghĩa.
- "No... the signal... it cannot..." — khoảnh khắc hệ thống của hắn vỡ trước
  một thứ hắn không có khái niệm: một tiếng nói không xin phép.

Giọng Warden là giọng nam tổng hợp thấp (Microsoft David), chậm lại, hạ tông và
kéo qua loa lọc có méo tiếng — cố ý nghe như phát ra từ một bộ khuếch đại trong
bộ giáp, không phải từ một cổ họng người.

### Các lực lượng còn lại

- **Sentinel:** lính tuần tra của Directorate. Khiên năng lượng, súng xung bắn
  theo loạt ngắn. Chúng là khuôn mặt thường ngày của Im Lặng trên đường phố.
- **Drone tuần tra:** máy bay trinh sát/bắn của xưởng đúc và tháp, bay lảng
  vảng ở độ cao vài mét, bắn tia plasma. Chúng là "mắt" của hệ thống khi
  Sentinel không có mặt.
- **Husk:** xem mục 2. Đừng viết chúng thành zombie ăn thịt; chúng là hậu quả
  của hệ thống, và Nightjar luôn đối xử với chúng như người đã từng là người.

## 4. Vũ khí và thiết bị

### Pulse Repeater

Súng trường xung năng lượng mà Relay 9 mang từ đầu trò chơi (bắn bằng chuột
trái). Đạn xung đốt qua giáp Sentinel nhanh hơn khiên của chúng kịp hồi, theo
lời Nightjar ở chương 3; trong lối chơi, điều đó có nghĩa là bắn dồn vào một
mục tiêu hiệu quả hơn đổi mục tiêu liên tục.

### Vector Clamp

Thiết bị kẹp từ lực thu hồi được ở đầu chương 1 — theo cốt truyện là một kẹp
vận chuyển hàng của Directorate bị kháng chiến can thiệp lại. Cách dùng chuẩn
của trò chơi (và của phụ đề tiếng Việt) là:

> **Giữ chuột phải** để kéo/khóa vật thể được đánh dấu vào trước mặt,
> **thả chuột phải** để phóng nó đi.

Lưu ý sản xuất: bản thu tiếng Anh của dòng `pickup_clamp` đọc ngược ("pull it
in with left mouse button... launch it with the right"). Phụ đề tiếng Việt và
giao diện cố ý ghi đúng điều khiển thật (giữ/thả chuột phải); đừng "sửa" phụ đề
cho khớp bản thu.

Trong truyện, Vector Clamp không chỉ là thang giải đố: nó là biểu tượng ngược
của cả trò chơi. Directorate bẻ gãy tiếng nói thành im lặng; Relay 9 dùng kẹp
để nhặt chính những vật Directorate bỏ lại — bình nhiên liệu, thùng nổ — và
phóng chúng ngược trở lại.

## 5. Bốn chương

### Chương 1 — Khu Tro Tàn (Ashen Quarter)

Mưa trên đường phố ướt neon. Relay 9 đi vào trạm kiểm soát phía đông — phía mù
của hệ thống quét — nhận Vector Clamp, và phá rào chắn đã khóa cổng bằng một
bình nhiên liệu phóng thẳng vào bằng kẹp từ lực. Chương này dạy người chơi vũ
khí thứ hai và đặt ra câu hỏi trung tâm của trò chơi trong hình thức đơn giản
nhất: một cánh cổng bị khóa bởi hệ thống, mở bằng chính vật liệu của hệ thống.

Nightjar ở chương này vẫn còn khoảng cách nghề nghiệp: "Welcome to the Ashen
Quarter, Relay." là câu chào của người điều phối, chưa phải của người bạn.

### Chương 2 — Kênh Khô (Dry Canal)

Im Lặng rút nước kênh để nuôi các lò đúc. Đường đi duy nhất xuống xưởng đúc là
nền kênh cạn, nơi husk — những công dân cũ — lang thang giữa bùn khô và tường
bê tông. Hai van ở hai phía tường kênh phải được mở để cống xả làm việc. Đây là
chương buồn nhất của trò chơi, dù không có cảnh bi kịch nào được dàn dựng: chỉ
là Nightjar nói "They used to be citizens" rồi im lặng, và người chơi tự hiểu
vì sao mình không nên bắn vội.

### Chương 3 — Dây Chuyền Lò (Foundry Line)

Bên trong xưởng đúc — nơi, theo lời Nightjar, "they melt down the truth". Tầng
trệt là một sàn máy rộng với lò chảy dọc hai bên tường, drone tuần tra ở trên
đầu và Sentinel giữ các lối đi. Thang máy giàn lên Tháp Truyền Phát đã mất điện;
ba cầu dao dọc hai bên xưởng phải được đóng lại. Về mặt truyện, chương này là
nơi hệ thống tự bộc lộ: điện, thép nóng chảy và sự thật đều đi qua cùng một
đường ống, và Relay 9 phải đi ngược nó.

### Chương 4 — Tháp Truyền Phát (Relay Spire)

Sân thượng trước bình minh, bầu trời thành phố mở ra bốn phía, đài phát sóng ở
góc xa. Warden chặn đường lên đài. Đây không phải trận đánh để "giải cứu thế
giới": hắn là người giữ khóa cuối cùng, và câu hỏi của trận đấu là liệu một
tiếng nói có cần xin phép hắn hay không.

Khi lõi của Warden bị phá, Relay 9 tới bảng điều khiển và đặt chìa khóa phát
sóng vào hệ thống. Nightjar phát tin đầu tiên lên tần số 17: tín hiệu đã lên
sóng, Im Lặng đã vỡ, và — câu quan trọng nhất của cả trò chơi — nếu bạn nghe
được tin này, bạn không hề đơn độc.

## 6. Kết thúc

Phần cinematic kết thúc đưa camera qua mái của Tháp Truyền Phát trong lúc
Nightjar (và Relay 9 ở câu ký tên) khép lại câu chuyện bằng hình ảnh trung tâm
của nó: lửa của Meridian-17 vẫn còn cháy — thành phố không được cứu trong một
đêm, Directorate không sụp đổ vì một trận đánh — nhưng lần đầu sau mười bảy
năm, hy vọng cũng cháy cùng một cách. Caption kết thúc của trò chơi
(`story.endingCaption`) nói gọn điều đó: thành phố đã lắng nghe.

Kết thúc có chủ ý không thắng trọn. Một đài phát sóng lên sóng không lật đổ
một chế độ; nó chỉ phá thế độc quyền về việc ai được nói. Phần còn lại thuộc về
những người nghe thấy tin đầu tiên — và đó là khoảng trống có chủ ý để người
chơi tự điền.

## 7. Giọng kể và quy ước viết

- **Ngôi xưng:** Nightjar xưng "tôi", gọi Relay 9 là "bạn". Warden xưng "ta",
  gọi người chơi là "ngươi". Relay 9 gần như không nói; khi nói trong câu kết,
  cách xưng là tín hiệu truyền tin, không phải tâm sự.
- **Im Lặng** viết hoa khi chỉ hệ thống (Silence Protocol / Giao thức Im Lặng),
  thường khi chỉ sự im lặng đời thường.
- **Directorate** không dịch; giữ nguyên tên riêng.
- **Husk** viết thường trong lời Nightjar, không Anh hóa thành "zombie" trong
  phụ đề tiếng Việt.
- Phụ đề tiếng Việt ngắn hơn thoại tiếng Anh cùng nghĩa là bình thường: ưu
  tiên câu người bản ngữ nói trong radio thật (mệnh lệnh ngắn, câu cụt khi nguy
  hiểm) hơn là dịch đủ từng chữ.
- Tránh khẩu hiệu sáo rỗng. Kháng chiến trong trò chơi này không nói những câu
  như "đứng lên vì tự do" — họ nói về tần số, về van nước, về việc giữ tín hiệu
  của nhau. Sự thô ráp, cụ thể đó là chất liệu của thế giới.

## 8. Danh sách thoại radio (`src/story.lua`)

24 dòng thoại, chia theo người nói:

- **Nightjar (21):** `intro_1`, `intro_2`, `intro_3`, `ch1_start`,
  `ch1_barricade`, `ch1_clear`, `ch2_start`, `ch2_valve`, `ch2_done`,
  `ch3_start`, `ch3_power`, `ch3_lift`, `ch4_start`, `ch4_warden`, `ch4_core`,
  `ch4_win`, `end`, `death_1`, `pickup_clamp`, `low_health`, `checkpoint`.
- **Warden (3):** `warden_taunt`, `warden_phase`, `warden_death`.

`end` do kênh của Nightjar phát nhưng câu chữ là chữ ký của Relay 9
("This is Relay Nine, signing off") — giữ nguyên như trong bản thu.
