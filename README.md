# CINDERLINE 17

> **Meridian-17 // Tần số 17** — FPS 3D góc nhìn thứ nhất lấy cảm hứng từ *Half-Life 2*, viết bằng **LÖVE 11.5 + g3d 1.6.0**. Giao diện, phụ đề và cốt truyện bằng tiếng Việt; radio trong game dùng giọng tổng hợp tiếng Anh kèm phụ đề song ngữ.

![Màn hình tiêu đề](docs/screenshots/01_title.png)

## Điểm nổi bật

- **4 chương liên hoàn** trong một thành phố phong tỏa: Ashen Quarter → Dry Canal → Foundry Line → Relay Spire, kết thúc bằng trận đấu trùm Warden và đoạn kết có credits cuộn.
- **Chiến đấu và vật lý:** Pulse Repeater bắn tia năng lượng; **Vector Clamp** (giữ Chuột phải để kéo vật, thả để phóng) dùng để dời bình nhiên liệu tới rào chắn, kéo vật cản, ném thùng nổ vào kẻ địch.
- **Kẻ địch đa dạng:** Sentinel bắn xa có giáp năng lượng, Drone bay, Husk cận chiến đông đảo và trùm Warden nhiều pha với lõi năng lượng.
- **Hệ thống nhiệm vụ:** mục tiêu theo chương, điểm đánh dấu khoảng cách, thông báo (toast), radio Nightjar, checkpoint tự động, Continue từ lần chơi gần nhất.
- **Cinematic:** đoạn mở đầu và kết thúc dựng bằng camera script trong thế giới thật (có thể bỏ qua bằng Enter/Space), phần thưởng và bảng điểm cuối game.
- **Đồ họa tự viết:** 6 shader GLSL (world lighting 16 điểm sáng + đèn pin + sương mù, unlit, bầu trời panorama, bright pass, blur, composite với bloom / vignette / scanline / film grain / chỉnh màu teal–amber), mặt nước phản chiếu, mưa, tro tàn, tia lửa.
- **Màn hình tiêu đề 3D sống động:** một góc phố Khu Tro Tàn đổ mưa với Tháp Truyền Phát ở hậu cảnh.
- **Bản địa hóa tiếng Việt:** toàn bộ menu, HUD, tên chương, mục tiêu, phụ đề, credits; font Be Vietnam Pro / Oswald / JetBrains Mono (OFL).
- **Âm thanh:** 8 bản nhạc nền, 6 vòng lặp không khí, 24 câu thoại radio, 165 hiệu ứng âm thanh (Kenney CC0 + tổng hợp bằng script).

## Cốt truyện

Năm 17 sau khi chế độ **Directorate** tiếp quản, thành phố **Meridian-17** bị phong tỏa và câm lặng. Một kỹ thuật viên vô tuyến mang mật danh **Relay 9** nhận được chỉ dẫn từ **Nightjar** — người điều phối cuối cùng của mạng lưới Relay. Chiếc chìa khóa phát sóng trong bộ dây lưng của Relay 9 là cách duy nhất để đánh thức thành phố. Hành trình đi xuyên Khu Tro Tàn, Kênh Khô, Dây Chuyền Lò và leo lên Tháp Truyền Phát, nơi Warden đang canh giữ đài phát.

Chi tiết kịch bản trong [docs/STORY.md](docs/STORY.md); hướng dẫn từng chương trong [docs/WALKTHROUGH.md](docs/WALKTHROUGH.md).

## Các chương

| # | Chương | Bối cảnh | Mục tiêu chính |
|---|--------|----------|----------------|
| 1 | Ashen Quarter — Khu Tro Tàn | Phố mưa neon, trạm kiểm soát phía đông | Nhặt Vector Clamp, dùng nó đưa bình nhiên liệu tới rào chắn và kích nổ để mở cổng |
| 2 | Dry Canal — Kênh Khô | Lòng kênh thoát nước đầy Husk | Mở hai van điều áp (thấp và cao), vượt cửa xả tới thang máy |
| 3 | Foundry Line — Dây Chuyền Lò | Xưởng đúc khổng lồ có Sentinel canh gác | Bật ba cầu dao, mở khóa thang máy lên tháp |
| 4 | Relay Spire — Tháp Truyền Phát | Sân thượng đài phát giữa vòng skyline | Hạ Warden, kích hoạt bảng điều khiển phát sóng, xem đoạn kết |

![Khu Tro Tàn](docs/screenshots/04_zone1_ashen_quarter.png)
![Kênh Khô](docs/screenshots/05_zone2_dry_canal.png)
![Dây Chuyền Lò](docs/screenshots/06_zone3_foundry_line.png)
![Tháp Truyền Phát](docs/screenshots/07_zone4_relay_spire.png)

## Điều khiển

| Phím | Hành động |
|------|-----------|
| W A S D | Di chuyển |
| Chuột | Ngắm / nhìn xung quanh |
| Chuột trái (giữ) | Bắn Pulse Repeater |
| Chuột phải (giữ để kéo, thả để phóng) | Vector Clamp — kéo vật về phía mình rồi phóng đi |
| Space | Nhảy |
| Shift | Chạy nhanh |
| Ctrl | Ngồi xuống / nép người |
| E | Phản hồi tương tác của vũ khí (pulse viewmodel); cầu dao, van, bảng điều khiển tự kích hoạt khi tới gần |
| F | Bật / tắt đèn pin |
| Tab (hoặc H) | Hiện / ẩn bảng điều khiển |
| M | Tắt / bật tiếng |
| Esc | Tạm dừng (tiếp tục, cài đặt, về màn hình chính) |
| Enter / Space | Bỏ qua đoạn cinematic đang chiếu |

## Chạy game

**Yêu cầu:** [LÖVE 11.5](https://love2d.org/) (bản 32/64-bit tương ứng với hệ điều hành).

~~~powershell
# Cách 1: chạy trực tiếp từ mã nguồn
cd C:\Users\Admin\Downloads\cinderline-17
& 'C:\Program Files\LOVE\love.exe' .

# Cách 2: chạy gói .love đã đóng gói trong dist/ (hoặc tải từ Release v1.0.0)
& 'C:\Program Files\LOVE\love.exe' dist\cinderline-17.love
~~~

Trên Linux/macOS: **love .** hoặc **love cinderline-17.love**.

Bản phát hành chính thức: **[CINDERLINE 17 v1.0.0](https://github.com/lycuongmc09-crypto/cinderline-17/releases/tag/v1.0.0)** — tải `cinderline-17.love` (39.217.102 bytes, SHA-256 `FC35F75F…ADD48FD7`).

Tiến trình được lưu tự động ở mỗi đầu chương/checkpoint (thư mục save của LÖVE, ví dụ **%APPDATA%\LOVE\cinderline17** trên Windows); mục **TIẾP TỤC** ở màn hình chính sẽ khôi phục lần chơi gần nhất.

## Kiểm thử và CI

Bộ kiểm thử tự động chạy trong chính game qua chế độ **--smoke=test**:

~~~powershell
& 'C:\Program Files\LOVE\lovec.exe' . --smoke=test
~~~

Kết quả lần chạy gần nhất: **52/52 kiểm tra đạt** — màn hình tiêu đề dựng thế giới 3D; bắt đầu chiến dịch, bỏ qua intro; nhặt Vector Clamp và cập nhật mục tiêu; bắn Pulse Repeater (trừ đạn, ghi nhận phát bắn); gây sát thương lên kẻ địch; kích nổ bình nhiên liệu cạnh rào chắn mở cổng, sinh thêm Sentinel; tải lần lượt chương 2, 3, 4 (mô hình, đèn, kẻ địch, vật thể, trigger, mục tiêu chương); kích hoạt đoạn kết, kết thúc cinematic, credits và quay về màn hình chính.

**--smoke=input** kiểm tra đường nhập liệu thật (giả lập phím/chuột ở tầng hệ điều hành để Player/Weapons/Tether tự thăm dò như người chơi): giữ W đi tới, Shift chạy nước rút, Space nhảy và tiếp đất, tường nhà chặn không cho xuyên qua, giữ chuột trái bắn Pulse Repeater (trừ đạn, tăng shots), giữ chuột phải khóa thùng hàng bằng Vector Clamp rồi thả để phóng đi, giữ Ctrl ngồi xuống, F bật/tắt đèn pin, di chuột xoay camera, Esc tạm dừng rồi Esc tiếp tục, M bật/tắt tiếng (rồi bật lại), E kích hoạt phản hồi tương tác của vũ khí. Kết quả: **16/16 kiểm tra đạt**.

Ngoài ra **--smoke=campaign** là bài kiểm tra chơi xuyên chiến dịch: mọi chương chỉ được mở khóa bằng trigger thật trong game (nhặt Clamp → kích nổ canister → trigger cổng chương 1 → hai van chương 2 → ba cầu dao chương 3 → sảnh boss, hạ Warden, bảng phát sóng → đoạn kết → credits → tiêu đề). Kết quả lần chạy gần nhất: **29/29 kiểm tra đạt**.

Các chế độ chụp ảnh khác (lưu PNG vào thư mục save của LÖVE): **--smoke=title**, **--smoke=new**, **--smoke=zones**, **--smoke=flow**, **--smoke=ending**.

**GitHub Actions** ([.github/workflows/ci.yml](.github/workflows/ci.yml)) gồm 3 job:

1. **lint** — kiểm tra cú pháp toàn bộ mã Lua bằng LuaJIT.
2. **test** — cài LÖVE 11.5 + Xvfb + OpenGL phần mềm trên Ubuntu, chạy **--smoke=test** (52 kiểm tra), **--smoke=campaign** (29 kiểm tra chơi xuyên chiến dịch) và **--smoke=input** (16 kiểm tra nhập liệu thật), lưu log chẩn đoán làm artifact.
3. **package** — đóng gói **cinderline-17.love** (chỉ chạy khi lint và test đều đạt).

Hồ sơ kiểm chứng đầy đủ (commit, mã run CI, log artifact, SHA-256 gói phát hành, danh sách lỗi do kiểm thử bắt được): [docs/VERIFICATION.md](docs/VERIFICATION.md).

## Cấu trúc thư mục

~~~
cinderline-17/
+-- main.lua                 điểm vào LÖVE, bắt lỗi và ghi log
+-- conf.lua                 cấu hình cửa sổ 1280x720
+-- g3d/                     thư viện 3D g3d 1.6.0 (MIT, đóng gói kèm dự án)
+-- src/
|   +-- game.lua             máy trạng thái trò chơi, vòng lặp, chiến dịch, checkpoint
|   +-- title_scene.lua      diorama 3D màn hình tiêu đề
|   +-- gfx.lua, fx.lua      hậu kỳ, shader, hạt, thời tiết
|   +-- world.lua, physics.lua, meshgen.lua, camera.lua, assets.lua, audio.lua, util.lua
|   +-- player.lua, weapons.lua, tether.lua, props.lua, enemies.lua
|   +-- ui.lua, cinematics.lua, story.lua, smoke.lua
|   +-- zones/zone1.lua … zone4.lua
|   +-- shaders/             world, unlit, sky, bright, blur, composite (.glsl)
+-- assets/                  models, textures, audio, fonts, ui
+-- tools/                   script tạo bầu trời, texture, âm thanh, giọng đọc
+-- docs/                    STORY, WALKTHROUGH, CREDITS, CONTRACT, screenshots/
+-- .github/workflows/ci.yml
~~~

## Đội ngũ phát triển (agent song song)

Dự án được xây dựng trong một phiên làm việc có giới hạn thời gian bởi một agent điều phối cùng nhiều agent chuyên trách chạy song song trên các tệp rời rạc:

| Vai trò | Phụ trách |
|---------|-----------|
| Điều phối / tích hợp | Kiến trúc, renderer + shader, máy trạng thái game, title scene, giao diện tích hợp, sửa lỗi, kiểm thử, CI, đóng gói |
| Agent hạ tầng | meshgen, physics AABB, camera, assets, audio, world, fx, gfx |
| Agent Khu Tro Tàn | Bố cục, ánh sáng, vật thể, trigger và sự kiện chương 1 |
| Agent Kênh Khô + Dây Chuyền Lò | Hai chương 2 và 3 |
| Agent Tháp Truyền Phát | Sân thượng, ăng-ten, đấu trường trùm, sự kiện chương 4 |
| Agent người chơi & vũ khí | Player controller, Pulse Repeater, Vector Clamp, props, kẻ địch |
| Agent giao diện & cinematic | HUD, menu, cài đặt, pause, credits, intro/ending |
| Agent cốt truyện & tài liệu | Story, radio, STORY.md, WALKTHROUGH.md, CREDITS.md, CONTRACT.md |
| Agent kẻ địch | Sentinel, Drone, Husk, Warden (được hoàn thiện nốt và tích hợp sau khi agent bị gián đoạn bởi giới hạn sử dụng) |

## Tài nguyên và giấy phép

- **Mô hình 3D:** 616 mô hình low-poly từ 9 gói của **Kenney** (CC0 1.0), chuyển trục Y-up → Z-up và tạo manifest bằng công cụ trong dự án.
- **Texture nền:** 10 ảnh PBR 1K từ **ambientCG** (CC0 1.0).
- **Hiệu ứng âm thanh:** các gói SFX của **Kenney** (CC0 1.0) cùng âm thanh tổng hợp bằng `tools/gen_audio_assets.py`.
- **Nhạc nền, không khí, giọng radio:** tổng hợp bằng script trong `tools/`.
- **Bầu trời panorama, texture tùy chỉnh, biển hiệu, poster, logo:** tạo bằng `tools/gen_sky.py`, `tools/gen_custom_textures.py`.
- **Font:** Be Vietnam Pro, Oswald, JetBrains Mono (SIL OFL 1.1).
- **Thư viện:** g3d 1.6.0 (MIT) — `g3d/LICENSE`.

Đầy đủ nguồn gốc từng tài nguyên trong [docs/CREDITS.md](docs/CREDITS.md).

## Hạn chế đã biết

- Đồ họa low-poly theo phong cách Kenney; không có nhân vật có xương sống hay animation mo-cap.
- Chuyển động nhân vật và kẻ địch là thủ tục (thân, chân, tay xoay theo trạng thái), không có animation gắn xương.
- Giọng radio là giọng tổng hợp; câu thoại nhặt Clamp trong bản audio tiếng Anh nói nhầm nút trái, phụ đề tiếng Việt trong game đã ghi đúng thao tác (giữ Chuột phải để kéo, thả để phóng).
- Vật lý dùng AABB tự viết (không dùng love.physics); chưa hỗ trợ tay cầm, chưa có nhiều ô lưu thủ công (chỉ checkpoint tự động).
- Các kiểm thử tự động chạy render phần mềm qua Xvfb trong CI; trải nghiệm âm thanh và cảm giác chơi thực tế nên được kiểm tra thêm trên máy có card đồ họa.
- Phím E hiện chỉ kích hoạt phản hồi tương tác trên viewmodel vũ khí (pulse); cầu dao, van điều áp, bảng phát sóng và việc nhặt Vector Clamp đều tự kích hoạt theo vùng tiếp cận (trigger), chưa có hệ thống tương tác thế giới gán riêng cho E.
