# Báo cáo Task 7 – Tournament & Promotion System

## 1. Kiểm thử đã chạy thật (Godot 4.3 stable, Linux)
- `tests/tournament_test.gd`: 71 kiểm tra, 0 lỗi.
- 8 bộ test cũ (attribute, chat, condition, profile, rating, sim, training, weight_ui): chạy lại sau thay đổi, không lỗi.
- `sim_test`: phần kết quả trận **giống hệt** bản trước khi sửa (cùng seed).
- Trận không dựng hình so với có dựng hình: 4 trận cho cùng kết quả, số bước và sát thương.
- Đã chụp và xem các màn: menu, Tổng quan, Giải đấu, Thẻ đấu, Danh bạ (màn hình ảo 1280x720).
- Mô phỏng một trận 5 hiệp mất khoảng 0,27 giây trên máy kiểm thử.

Chưa làm: chơi tay bằng chuột/bàn phím, thử trên Windows, thử bản Export.
Trận của người chơi trong test được điều khiển bằng chế độ "Đánh theo chỉ đạo".
Dòng `ERROR: Parameter "m" is null` khi chạy headless là lỗi mesh đã ghi trong README.

## 2. File tạo mới
- `data/tournament/`: `promotions.json`, `lion_fighters.json`, `source/lion_vo_si.txt`, `source/lion_bxh.json`
- `scripts/tournament/`: `promotion_db.gd`, `tournament_state.gd`, `tournament_service.gd`, `sim_fighter.gd`, `bout_simulator.gd`
- `scripts/ui/tournament_screen.gd`, `tools/import_fighters.py`, `tests/tournament_test.gd`, báo cáo này

## 3. File đã sửa
| File | Thay đổi |
|---|---|
| `combat/fighter_data.gd` | lưu/tải `tournament` |
| `combat/fighter_profile.gd` | thêm `gender` (mặc định "nam") |
| `combat/fighter.gd` | cờ `visuals` để mô phỏng không dựng hình |
| `systems/fight_manager.gd` | `max_rounds`, `round_length` (mặc định như cũ) |
| `chat/chat_service.gd` | nhận tên đối thủ trong giải |
| `systems/main.gd` | nối màn Giải đấu, chạy trận của giải, tự lưu |
| `ui/hud.gd` | nút Giải đấu, "Về giải đấu", số hiệp |
| `README.md` | mục Giải đấu |

Không sửa công thức sát thương, độ trúng, né, thể lực, chấm điểm, AI, Training, Condition, Weight.

## 4. Tích hợp
Profile (thắng/thua/hoà, giới tính), Attributes (chỉ số đối thủ), Condition (điều kiện đăng ký, trận đấu
tốn năng lượng 35 và thêm mệt mỏi 30), Weight (`validate()` với giới hạn của giải), Training (ngày trong
game), Chat & Talk (bàn chiến thuật, sau trận), Combat Engine (mọi kết quả), SaveManager (cùng file lưu).

## 5. Luật game tự đặt (nguồn không quy định, nên xem lại)
- Giới hạn hạng cân: trên mức của hạng dưới, tối đa đúng tên hạng.
- Trận thường 3 hiệp, tranh đai 5 hiệp; mỗi hiệp 2 phút như engine hiện có.
- Thắng 3 điểm, hoà 1. Hết vòng tròn: đai trống thì hạng 1 gặp hạng 2, có chủ thì chủ đai gặp ứng viên số 1.
- Hoà ở loại trực tiếp: ghi hoà, người gây nhiều sát thương hơn đi tiếp.
- Vô địch giải loại trực tiếp **không** nhận đai.
- Đai trong game bắt đầu trống, tách khỏi đai ngoài đời.
- Mỗi lúc chỉ một giải đang diễn ra.

## 6. Dữ liệu
- 162 võ sĩ, chép ngày 24/12/2026. 5 nhà vô địch theo trang danh sách; 60 "Đang thi đấu" (đang giữ đai
  hoặc có trong bảng xếp hạng); còn lại "Chưa xác định". Chưa ai được gán "Võ sĩ cũ" vì thiếu căn cứ.
- Lịch sử thi đấu chỉ có cho vài võ sĩ được nhắc trong bài xếp hạng. Chưa đọc 162 trang hồ sơ riêng.
- Được chép tay qua công cụ đọc web; nên đối chiếu ngẫu nhiên vài mục trước khi phát hành.
- Nguồn tự không nhất quán: đai 65kg (bài viết nêu Nghiêm Văn Ý, bảng xếp hạng ghi "Đang cập nhật" –
  game ghi "Chưa xác định"); thành tích Trần Ngọc Lượng (danh sách 9-2-0, bài viết 9 thắng 1 thua – game dùng danh sách).
- Trước khi phát hành công khai cần xem điều khoản của nguồn và quyền dùng tên người thật.

## 7. Chưa hoàn thành / hạn chế
- Người chơi chưa có màn chọn giới tính (mặc định nam), nên chưa vào được hạng nữ.
- Chưa có giải chỉ gồm võ sĩ máy: mỗi giải luôn có người chơi.
- Giao diện chưa quản lý thêm/sửa tổ chức; thêm bằng file JSON, màn hình hiện mới chọn LION.
- Esc giữa trận của giải: trận chưa tính, có thể đấu lại (người chơi có thể lợi dụng).
- Trận đấu chưa gây chấn thương mới.
- Chữ tiếng Anh cũ trong màn đấu (FIGHT!, KNOCKDOWN!, Jab…) chưa đổi.
- Bản game cũ mở file lưu mới rồi lưu lại sẽ làm mất phần giải đấu.
