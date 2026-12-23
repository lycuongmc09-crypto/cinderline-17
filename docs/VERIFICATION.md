# VERIFICATION — CINDERLINE 17

Hồ sơ kiểm chứng của bản phát hành ngày 2026-12-23. Mọi số liệu dưới đây lấy từ log CI thật trên GitHub Actions (Ubuntu, LÖVE 11.5, Xvfb + OpenGL phần mềm) và các lần chạy smoke trên Windows.

## 1. Kho mã và commit

- Kho công khai: <https://github.com/lycuongmc09-crypto/cinderline-17> (nhánh `master`).
- Lịch sử commit:

| Commit | Nội dung | CI run | Kết quả |
|--------|----------|--------|---------|
| `60ddbfa` | Bản đầu tiên: engine, 4 chương, giao diện, tài liệu, workflow CI, bộ kiểm thử `--smoke=test` (52 kiểm tra) | [51270633369](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51270633369) | thành công |
| `79414ae` | Sửa lỗi chương 4 (chốt `wardenHandled`), thêm `--smoke=campaign` (29 kiểm tra trigger thật), CI chạy campaign + upload log | [51271844722](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51271844722) | thành công |
| `b4c081c` | Thêm `--smoke=input` (giả lập phím/chuột thật), thêm bước CI | [51272855144](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51272855144) | `test` thất bại — xem mục 5 |
| `81d0e31` | `--smoke=input` chuyển sang thăm dò trạng thái mô phỏng thay vì đồng hồ thực | [51273204717](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51273204717) | thành công |
| `045dfea` | Khung phụ đề tự co giãn theo số dòng xuống dòng, không đè chip Vector Clamp; chụp lại 10 ảnh | [51274647804](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51274647804) | thành công |
| `45394e8` | Vá `pcall` trong `drawObjective` để lấy bảng dòng xuống dòng; khung mục tiêu đo dòng thật; chụp lại ảnh 04–08 | [51275919249](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51275919249) | thành công (gói 39.218.481 bytes, SHA-256 `F1FADB73…ABB9DE5`) |
| `e803ce7` | Khung mục tiêu tự giãn theo tiêu đề + gợi ý xuống dòng; chụp lại ảnh 04–08 | — (được kiểm chứng trong run `51277058163` trên `9e676c2`) | — |
| `9e676c2` | Mở rộng `--smoke=input` từ 9 lên 14 kiểm tra: Ctrl hạ thấp người, F bật/tắt đèn pin, di chuột xoay camera, Esc tạm dừng rồi tiếp tục | [51277058163](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51277058163) | thành công (gói 39.215.990 bytes, SHA-256 `3833F257…9C1D86`) |
| `d6a3f5e` | Mở rộng `--smoke=input` lên 16 kiểm tra: M bật/tắt tiếng qua `love.keypressed`, E kích hoạt phản hồi tương tác của vũ khí | [51277987663](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51277987663) | thành công (gói 39.216.726 bytes, SHA-256 `ECD1D194…0F07D81`) |

## 2. Kết quả CI mới nhất (run `51277987663`, commit `d6a3f5e`)

| Job | Kết quả | Thời gian |
|-----|---------|-----------|
| `lint` (LuaJIT `luajit -bl` toàn bộ `main.lua`, `conf.lua`, `src/`, `tools/`) | success | 14 s (07:38:50–07:39:04Z) |
| `test` (bước test 11 s, campaign 8 s, input 11 s; cài LÖVE + OpenGL phần mềm 33 s) | success | 70 s (07:38:50–07:40:00Z) |
| `package` (đóng gói `cinderline-17.love`) | success | 7 s (07:40:06–07:40:13Z) |

Log kiểm thử tải từ artifact `acceptance-logs` của run này:

| Bộ kiểm thử | Lệnh | Kết quả |
|-------------|------|---------|
| Chấp nhận tổng hợp | `love . --smoke=test` | **52/52 PASS** (`acceptance-test.log`) |
| Chơi xuyên chiến dịch bằng trigger thật | `love . --smoke=campaign` | **29/29 PASS** (`acceptance-campaign.log`) |
| Đường nhập liệu thật | `love . --smoke=input` | **16/16 PASS** (`acceptance-input.log`) |

- Gói phát hành: `cinderline-17.love` (39.216.726 bytes, SHA-256 `ECD1D19488DB09F93E2CABA72BE60EF0DB97DC99737DC5E5E630FF1CB0F07D81`), dựng bởi job `package` của run `51277987663` và được sao chép vào `dist/cinderline-17.love`.
- Bản sao artifact phục vụ đối chiếu nằm ở `artifacts/` (không đưa vào git): `acceptance-logs/{acceptance-test,acceptance-campaign,acceptance-input,console,cl17_debug,cl17_smoke}.log` và `cinderline-17-love/cinderline-17.love`.

### Nội dung từng bộ kiểm thử

- **`--smoke=test` (52 kiểm tra):** màn hình tiêu đề dựng cảnh 3D; bắt đầu chiến dịch; bỏ qua intro; nhặt Vector Clamp; cập nhật mục tiêu; bắn Pulse Repeater (trừ đạn, ghi `shots`); gây sát thương kẻ địch; kích nổ bình nhiên liệu cạnh rào chắn mở cổng; tải lần lượt chương 2, 3, 4 (mô hình, đèn, kẻ địch, vật thể, trigger, mục tiêu); kích hoạt đoạn kết; chạy cinematic kết; credits; quay về màn hình chính.
- **`--smoke=campaign` (29 kiểm tra):** chỉ dùng trigger thật trong game, không gọi tắt hàm kết thúc chương — nhặt Clamp → kéo bình nhiên liệu tới rào chắn → nổ → cổng chương 1 → van A/B chương 2 → cửa xả → 3 cầu dao chương 3 → thang máy → đấu trường Warden → hạ Warden → `ch4_broadcast` → bảng phát sóng → `ending` → credits → tiêu đề.
- **`--smoke=input` (16 kiểm tra):** thay `love.keyboard.isDown`/`love.mouse.isDown` bằng trạng thái giả lập để `Player`, `Weapons`, `Tether` tự thăm dò như người chơi thật: giữ W đi tới, giữ mặt đất, Shift + W chạy nước rút, Space nhảy khỏi mặt đất, tiếp đất, tường nhà chặn không xuyên qua, giữ chuột trái bắn Pulse Repeater, giữ chuột phải khóa thùng hàng bằng Vector Clamp, thả chuột phải phóng thùng đi, giữ Ctrl hạ thấp người (`crouch=true`, `h=1.15`), F bật rồi tắt đèn pin qua `love.keypressed`, di chuột xoay `yaw`/`pitch` qua `love.mousemoved`, Esc tạm dừng (`paused`) rồi Esc tiếp tục (`playing`) qua menu tạm dừng, M bật rồi tắt tiếng qua `love.keypressed` (`Audio.muted` false→true→false), E kích hoạt phản hồi tương tác của vũ khí (`interactPulse=1.00`).

## 3. Kiểm tra cục bộ trên Windows (LÖVE 11.5)

- `lovec.exe . --smoke=title` → EXITED_0 (ảnh `smoke_title.png`).
- `lovec.exe . --smoke=new` → EXITED_0 (`smoke_intro.png`, `smoke_zone1_start.png`).
- `lovec.exe . --smoke=zones` → EXITED_0 sau khi sửa khung mục tiêu (`smoke_zone1.png` … `smoke_zone4.png`, ghi lúc 14:25 ICT).
- `lovec.exe . --smoke=flow` → EXITED_0 sau khi sửa (`smoke_flow_after_explosion.png`, ghi lúc 14:26 ICT).
- `lovec.exe . --smoke=ending` → EXITED_0 (`smoke_zone4_ending_start.png`, `smoke_ending_cine.png`, `smoke_ending_credits.png`).
- `lovec.exe . --smoke=test` → EXITED_0, 52/52 PASS (sau thay đổi `d6a3f5e`).
- `lovec.exe . --smoke=input` → EXITED_0, 16/16 PASS (sau thay đổi `d6a3f5e`, trước khi đẩy lên CI; gồm cả M và E).

### 3b. Kiểm chứng gói phát hành `dist/cinderline-17.love` (Windows, LÖVE 11.5)

Chạy trực tiếp gói `.love` tải từ artifact CI của run `51277987663` (không chạy mã nguồn):

- `lovec.exe dist\\cinderline-17.love --smoke=title` → EXIT 0 sau 4,2 s, log `[SMOKE] DONE title`.
- `lovec.exe dist\\cinderline-17.love --smoke=test` → EXIT 0 sau 6,6 s, `[TEST] SUMMARY passed=52 failed=0 total=52`, `[TEST] ALL PASSED`.
- `lovec.exe dist\\cinderline-17.love --smoke=input` → EXIT 0 sau 11,2 s, `[TEST] SUMMARY passed=16 failed=0 total=16`, `[TEST] ALL PASSED` (đủ cả Ctrl, F, chuột, Esc, M, E).
- `lovec.exe dist\\cinderline-17.love --smoke=campaign` → EXIT 0 sau 8 s, `[TEST] SUMMARY passed=29 failed=0 total=29`, `[TEST] ALL PASSED` (chơi xuyên 4 chương bằng trigger thật).
- Kiểm tra toàn vẹn: 39.216.726 bytes, SHA-256 `ECD1D19488DB09F93E2CABA72BE60EF0DB97DC99737DC5E5E630FF1CB0F07D81` (khớp artifact `cinderline-17-love/cinderline-17.love` của CI).
- Ảnh chụp trong `docs/screenshots/` (10 ảnh) được tạo lại từ các lần chạy trên: ảnh 01–03 và 09–10 lúc 14:16–14:18 ICT, ảnh 04–08 lúc 14:25–14:26 ICT ngày 2026-12-23.

## 4b. Kiểm chứng khung mục tiêu sau thay đổi `e803ce7`

- `drawObjective` (`src/ui.lua`) đo số dòng thực tế của tiêu đề và gợi ý bằng `Font:getWrap` (lấy đúng phần tử thứ ba của `pcall`), chiều cao khung `h = (hintY - y) + hintN * lineHeight + 14`, đường gạch chân và thanh tiến độ boss hạ xuống theo.
- Đối chiếu ảnh `06_zone3_foundry_line.png` (tiêu đề “Cấp điện bằng ba cầu dao”, gợi ý 2 dòng) và `07_zone4_relay_spire.png` (tiêu đề “Vào sân thượng Tháp Truyền Phát”, gợi ý 2 dòng): toàn bộ dòng thứ hai nằm trong viền khung, đường gạch chân màu cam ở dưới viền (đo trên ảnh 1280 px: đường gạch chân tại y = 114–116, các dòng chữ trong khoảng y = 43–97).

## 4. Kiểm chứng giao diện sau thay đổi `045dfea`

- Khung phụ đề radio đo số dòng xuống dòng thực tế của font (`Font:getWrap`) cho cả câu tiếng Việt và tiếng Anh, chiều cao khung cố định trong lúc chạy hiệu ứng máy đánh chữ, mở rộng lên trên từ mép dưới cố định.
- Trong HUD, khung phụ đề nằm giữa dải trống bên trái chip Vector Clamp (chip bắt đầu tại x = 1344 trên lưới 1920) nên không còn đè lên chip; trong cinematic, khung nằm giữa màn hình phía trên dòng "ENTER / SPACE: BỎ QUA".
- Đã đối chiếu ảnh mới: `03_zone1_start_hud.png`, `05_zone2_dry_canal.png`, `06_zone3_foundry_line.png`, `07_zone4_relay_spire.png`, `09_ending_cinematic.png` — không còn dòng tiếng Anh bị cắt ở cạnh dưới.

## 5. Lỗi thật do kiểm thử phát hiện và đã sửa

| Lỗi | Cách phát hiện | Cách sửa |
|-----|----------------|----------|
| Camera đứng yên ở gốc tọa độ | Ảnh smoke / kiểm tra render | Gọi `require("g3d")` trong các tệp dùng `cam:apply(dt, g3d)` |
| Depth buffer không được xóa, vật thể về sau bị che | Ảnh smoke | `love.graphics.clear(fc[1], fc[2], fc[3], 1, false, true)` trong `Gfx.beginScene` |
| `assets.lua` dùng từ khóa `repeat` của Lua | Lint LuaJIT | Đổi tên trường |
| Bloom/glow cháy trắng, letterbox thành màn đen | Ảnh smoke | Cân lại `unlit.glsl`/ngưỡng bright; sửa `composite.glsl` |
| Hạ Warden xong mục tiêu không chuyển sang `ch4_broadcast` | `--smoke=campaign`: `World:event` đặt `flags[id]=true` trước khi gọi `onEvent` nên nhánh `warden_dead` của `zone4.lua` tự thoát sớm | Thêm chốt cục bộ `wardenHandled` trong `zone4.lua`, reset khi dựng lại zone |
| `--smoke=input` đạt cục bộ nhưng trượt trên CI (software GL ~ 50 ms/khung) | CI run `51272855144` | Bộ kiểm thử thăm dò trạng thái mô phỏng (`z`, `onGround`, `speed`, `holding`, `ammo`, `shots`, `vx`) thay vì so mốc thời gian thực |
| Phụ đề đè chip Vector Clamp, dòng tiếng Anh dài bị cắt | Ảnh `03_zone1_start_hud.png` | Bố cục động trong `drawSubtitleBox` (`src/ui.lua`) |
| Khung mục tiêu cắt mất dòng gợi ý thứ hai (chữ tràn qua viền dưới) | Ảnh `07_zone4_relay_spire.png`, `06_zone3_foundry_line.png` | `drawObjective` đo số dòng xuống dòng thật; sửa `pcall` lấy nhầm bề rộng thay vì bảng dòng (`src/ui.lua`) |

## 6. Cách chạy lại kiểm chứng

~~~powershell
cd C:\Users\Admin\Downloads\cinderline-17
& 'C:\Program Files\LOVE\lovec.exe' . --smoke=test
& 'C:\Program Files\LOVE\lovec.exe' . --smoke=campaign
& 'C:\Program Files\LOVE\lovec.exe' . --smoke=input
~~~

Hoặc xem trực tiếp trên GitHub Actions: mỗi lần push vào `master` (trừ khi chỉ đổi `.md`/`docs/`) sẽ chạy `lint` → `test` (3 bộ trên) → `package`.

## 7. Giới hạn của kiểm chứng tự động

- CI chạy không có thiết bị âm thanh thật (`SDL_AUDIODRIVER=dummy`, `ALSOFT_DRIVERS=null`) và dùng OpenGL phần mềm, nên chất lượng âm thanh, cảm giác ngắm bắn và hiệu năng trên GPU thật cần được cảm nhận trực tiếp khi chơi.
- Bộ kiểm thử tự động kiểm tra trạng thái mô phỏng, va chạm, sát thương, trigger và ảnh chụp màn hình; không thay thế việc chơi thử bằng tay toàn bộ 4 chương.
