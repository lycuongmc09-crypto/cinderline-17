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
| `a9aed71` | Đồng bộ đồng hồ `--smoke` với bước mô phỏng đã kẹp (`Smoke.t += min(dt, 0.05)`) để khung hình tải zone chậm không nhảy qua mốc kiểm tra; hết chập chờn `--smoke=input` trên máy yếu | [51279890767](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51279890767) | thành công (gói 39.217.102 bytes, SHA-256 `FC35F75F…ADD48FD7`) |

## 2. Kết quả CI mới nhất (run `51279890767`, commit `a9aed71`)

| Job | Kết quả | Thời gian |
|-----|---------|-----------|
| `lint` (LuaJIT `luajit -bl` toàn bộ `main.lua`, `conf.lua`, `src/`, `tools/`) | success | 14 s (07:50:05–07:50:19Z) |
| `test` (bước test 10 s, campaign 10 s, input 13 s; cài LÖVE + OpenGL phần mềm 10 s) | success | 49 s (07:50:03–07:50:52Z) |
| `package` (đóng gói `cinderline-17.love`) | success | 8 s (07:50:59–07:51:07Z) |

Log kiểm thử tải từ artifact `acceptance-logs` của run này:

| Bộ kiểm thử | Lệnh | Kết quả |
|-------------|------|---------|
| Chấp nhận tổng hợp | `love . --smoke=test` | **52/52 PASS** (`acceptance-test.log`) |
| Chơi xuyên chiến dịch bằng trigger thật | `love . --smoke=campaign` | **29/29 PASS** (`acceptance-campaign.log`) |
| Đường nhập liệu thật | `love . --smoke=input` | **16/16 PASS** (`acceptance-input.log`) |

- Gói phát hành: `cinderline-17.love` (39.217.102 bytes, SHA-256 `FC35F75FD7868E55ABEA7E9BA54493C48E70744B8099BC35E8A2C5E0ADD48FD7`), dựng bởi job `package` của run `51279890767` và được sao chép vào `dist/cinderline-17.love`.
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
- `lovec.exe . --smoke=test` → EXITED_0, 52/52 PASS (sau thay đổi `a9aed71`, 7,1 s).
- `lovec.exe . --smoke=input` → EXITED_0, 16/16 PASS (sau thay đổi `a9aed71`, ba lần liền nhau 11,6 / 11,8 / 11,7 s; trước đó sau `d6a3f5e` cũng đạt 16/16 gồm cả M và E).
- `lovec.exe . --smoke=campaign` → EXITED_0, 29/29 PASS (sau thay đổi `a9aed71`, 10,0 s).
- `lovec.exe . --smoke=title` → EXITED_0 (sau thay đổi `a9aed71`, 4,7 s).

### 3b. Kiểm chứng gói phát hành `dist/cinderline-17.love` (Windows, LÖVE 11.5)

Chạy trực tiếp gói `.love` tải từ artifact CI của run `51279890767` (không chạy mã nguồn):

- `lovec.exe dist\\cinderline-17.love --smoke=title` → EXIT 0 sau 4,9 s, log `[SMOKE] DONE title`.
- `lovec.exe dist\\cinderline-17.love --smoke=test` → EXIT 0 sau 7,3 s, `[TEST] SUMMARY passed=52 failed=0 total=52`, `[TEST] ALL PASSED`.
- `lovec.exe dist\\cinderline-17.love --smoke=input` → EXIT 0 sau 11,7 s, `[TEST] SUMMARY passed=16 failed=0 total=16`, `[TEST] ALL PASSED` (đủ cả Ctrl, F, chuột, Esc, M, E).
- `lovec.exe dist\\cinderline-17.love --smoke=campaign` → EXIT 0 sau 9,7 s, `[TEST] SUMMARY passed=29 failed=0 total=29`, `[TEST] ALL PASSED` (chơi xuyên 4 chương bằng trigger thật).
- Kiểm tra toàn vẹn: 39.217.102 bytes, SHA-256 `FC35F75FD7868E55ABEA7E9BA54493C48E70744B8099BC35E8A2C5E0ADD48FD7` (khớp artifact `cinderline-17-love/cinderline-17.love` của CI).
- Ảnh chụp trong `docs/screenshots/` (10 ảnh) được tạo lại từ các lần chạy trên: ảnh 01–03 và 09–10 lúc 14:16–14:18 ICT, ảnh 04–08 lúc 14:25–14:26 ICT ngày 2026-12-23.

## 4b. Kiểm chứng khung mục tiêu sau thay đổi `e803ce7`

- `drawObjective` (`src/ui.lua`) đo số dòng thực tế của tiêu đề và gợi ý bằng `Font:getWrap` (lấy đúng phần tử thứ ba của `pcall`), chiều cao khung `h = (hintY - y) + hintN * lineHeight + 14`, đường gạch chân và thanh tiến độ boss hạ xuống theo.
- Đối chiếu ảnh `06_zone3_foundry_line.png` (tiêu đề “Cấp điện bằng ba cầu dao”, gợi ý 2 dòng) và `07_zone4_relay_spire.png` (tiêu đề “Vào sân thượng Tháp Truyền Phát”, gợi ý 2 dòng): toàn bộ dòng thứ hai nằm trong viền khung, đường gạch chân màu cam ở dưới viền (đo trên ảnh 1280 px: đường gạch chân tại y = 114–116, các dòng chữ trong khoảng y = 43–97).

## 4. Kiểm chứng giao diện sau thay đổi `045dfea`

- Khung phụ đề radio đo số dòng xuống dòng thực tế của font (`Font:getWrap`) cho cả câu tiếng Việt và tiếng Anh, chiều cao khung cố định trong lúc chạy hiệu ứng máy đánh chữ, mở rộng lên trên từ mép dưới cố định.
- Trong HUD, khung phụ đề nằm giữa dải trống bên trái chip Vector Clamp (chip bắt đầu tại x = 1344 trên lưới 1920) nên không còn đè lên chip; trong cinematic, khung nằm giữa màn hình phía trên dòng "ENTER / SPACE: BỎ QUA".
- Đã đối chiếu ảnh mới: `03_zone1_start_hud.png`, `05_zone2_dry_canal.png`, `06_zone3_foundry_line.png`, `07_zone4_relay_spire.png`, `09_ending_cinematic.png` — không còn dòng tiếng Anh bị cắt ở cạnh dưới.

## 4c. Kiểm chứng độ ổn định của đồng hồ `--smoke` sau `a9aed71`

- **Hiện tượng:** gói `.love` chạy cục bộ trên máy yếu có lúc báo `FAIL input: holding W walks forward (2.00->2.16)` (15/16), trong khi CI và các lần chạy đơn lẻ đạt 16/16.
- **Nguyên nhân:** `Game:update` và `Player.update` kẹp `dt ≤ 0,05` giây mô phỏng mỗi khung hình, còn `Smoke.update` cộng `dt` thô của LÖVE. Khi một khung hình tải zone 1 mất ~0,4–0,7 s, `Smoke.t` nhảy qua cả mốc 0.8 (bật W) lẫn mốc 1.5 (kiểm tra) trong cùng một khung; người chơi chỉ kịp mô phỏng một bước 0,05 s nên dịch chuyển 0,16–0,24 m thay vì > 0,8 m.
- **Sửa:** `Smoke.update` cộng `math.min(dt, 0.05)` giống bước mô phỏng của game (`src/smoke.lua`, commit `a9aed71`).
- **Sau sửa:** nguồn chạy liên tiếp `--smoke=input` 3 lần đều 16/16 (11,6 / 11,8 / 11,7 s), `--smoke=test` 52/52 (7,1 s), `--smoke=campaign` 29/29 (10,0 s), `--smoke=title` EXIT 0 (4,7 s); CI run `51279890767` xanh (52/52, 29/29, 16/16); gói `.love` mới chạy đủ 4 chế độ đều EXIT 0. Sau sửa, các chế độ ảnh chụp `--smoke=new|zones|flow|ending` chạy tuần tự từ nguồn đều EXIT 0 (11,4 / 17,5 / 8,5 / 12,6 s), log xác nhận `[SMOKE] DONE ending`, ảnh trong `%APPDATA%\LOVE\cinderline17\smoke_*.png` ghi lúc 14:55:52–14:56:37 ICT.

## 5. Lỗi thật do kiểm thử phát hiện và đã sửa

| Lỗi | Cách phát hiện | Cách sửa |
|-----|----------------|----------|
| Camera đứng yên ở gốc tọa độ | Ảnh smoke / kiểm tra render | Gọi `require("g3d")` trong các tệp dùng `cam:apply(dt, g3d)` |
| Depth buffer không được xóa, vật thể về sau bị che | Ảnh smoke | `love.graphics.clear(fc[1], fc[2], fc[3], 1, false, true)` trong `Gfx.beginScene` |
| `assets.lua` dùng từ khóa `repeat` của Lua | Lint LuaJIT | Đổi tên trường |
| Bloom/glow cháy trắng, letterbox thành màn đen | Ảnh smoke | Cân lại `unlit.glsl`/ngưỡng bright; sửa `composite.glsl` |
| Hạ Warden xong mục tiêu không chuyển sang `ch4_broadcast` | `--smoke=campaign`: `World:event` đặt `flags[id]=true` trước khi gọi `onEvent` nên nhánh `warden_dead` của `zone4.lua` tự thoát sớm | Thêm chốt cục bộ `wardenHandled` trong `zone4.lua`, reset khi dựng lại zone |
| `--smoke=input` đạt cục bộ nhưng trượt trên CI (software GL ~ 50 ms/khung) | CI run `51272855144` | Bộ kiểm thử thăm dò trạng thái mô phỏng (`z`, `onGround`, `speed`, `holding`, `ammo`, `shots`, `vx`) thay vì so mốc thời gian thực |
| `--smoke=input` chập chờn trên máy yếu (`holding W walks forward (2.00->2.16)`) | Chạy gói `.love` cục bộ nhiều lần | `Smoke.update` cộng `min(dt, 0.05)` cùng bước mô phỏng đã kẹp của game (`a9aed71`) |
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

Khi chạy lặp nhiều lượt để kiểm tra độ ổn định, xem lưu ý ở mục 9: chạy tuần tự và tránh để các script có `taskkill /F /IM lovec.exe` chạy chồng nhau.

## 7. Giới hạn của kiểm chứng tự động

- CI chạy không có thiết bị âm thanh thật (`SDL_AUDIODRIVER=dummy`, `ALSOFT_DRIVERS=null`) và dùng OpenGL phần mềm, nên chất lượng âm thanh, cảm giác ngắm bắn và hiệu năng trên GPU thật cần được cảm nhận trực tiếp khi chơi.
- Phím E hiện chỉ tạo phản hồi tương tác trên viewmodel vũ khí (pulse); cầu dao, van điều áp, bảng phát sóng và việc nhặt Vector Clamp đều kích hoạt tự động theo vùng tiếp cận (trigger), chưa có hệ thống dùng E để tương tác thế giới.
- Bộ kiểm thử tự động kiểm tra trạng thái mô phỏng, va chạm, sát thương, trigger và ảnh chụp màn hình; không thay thế việc chơi thử bằng tay toàn bộ 4 chương.

## 8. Bản phát hành GitHub

- **Release [v1.0.0](https://github.com/lycuongmc09-crypto/cinderline-17/releases/tag/v1.0.0)** phát hành lúc 2026-12-23T07:59:23Z, trỏ tới commit `98435ba816ceb6127dad7c8f05394692ab35a547` (bản tài liệu của bản dựng `a9aed71`).
- Asset duy nhất: `cinderline-17.love` — **39.217.102 bytes**, digest GitHub xác nhận `sha256:fc35f75fd7868e55abea7e9ba54493c48e70744b8099bc35e8a2c5e0add48fd7` (khớp `dist/cinderline-17.love` và artifact job `package` của CI run [51279890767](https://github.com/lycuongmc09-crypto/cinderline-17/actions/runs/51279890767)).
- Bản phát hành gồm mô tả tiếng Việt, bảng điều khiển, kết quả kiểm chứng và danh sách hạn chế đã biết.

## 9. Ghi chú về độ ổn định của script smoke cục bộ

- Các lượt chạy đơn lẻ/tuần tự trên bản tải từ Release (cùng hash với `dist/`): 5/5 lượt `campaign` đạt 29/29, và 12/12 lượt `test`/`campaign`/`input` (4 vòng) đạt 52/52, 29/29, 16/16; stdout đầy đủ, stderr 47 byte.
- Một lượt `test` từng trả `rc=1` với stdout/stderr rỗng, smoke log dừng giữa chừng và `cl17_debug.log` không có `LOVE ERROR`/traceback. Nguyên nhân: hai script kiểm chứng cục bộ chạy chồng nhau; script sau gọi `taskkill /F /IM lovec.exe` ở bước khởi động đúng lúc lượt `test` của script trước đang chạy (15:07:04 ICT, sau 4,7 s; tiến trình script sau bắt đầu 15:07:04). Đây là nhiễu do công cụ kiểm chứng, không phải lỗi game. Hãy chạy tuần tự từng script và không dùng lệnh `taskkill` khi cửa sổ `love.exe` đang mở.
- Sau khi các script trùng kết thúc, 12/12 lượt nêu trên hoàn tất không lỗi. Một cửa sổ game thật `love.exe` (`CINDERLINE 17`, mở từ Explorer lúc 15:11:14 ICT) được ghi nhận đang phản hồi bình thường.
- Lượt kiểm tra sạch cuối (15:13:23–15:14:59 ICT, script chỉ hủy nếu có `lovec.exe` khác đang chạy, không gọi `taskkill`): 9/9 lượt OK (3 vòng `test`+`campaign`+`input`), rc=0, `ALL PASSED` 52/52, 29/29, 16/16, stdout 2389/1920/1213 byte, stderr 47 byte; cửa sổ `love.exe` mở tay vẫn được giữ nguyên.
