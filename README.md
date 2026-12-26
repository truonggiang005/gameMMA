# FIGHTER LIFE — Prototype 0.2

## Chạy game
1. Tải Godot 4.3 trở lên (bản Standard) tại https://godotengine.org/download
2. Mở Godot → Import → chọn file `project.godot` → nhấn F5.

## Điều khiển
| Phím | Chức năng |
|---|---|
| WASD, Shift | Di chuyển, chạy |
| Chuột trái | Jab (+W: cross, +A/D: hook) |
| Chuột phải | Đá thấp (+W: đá sườn, +A/D: đá đầu) |
| Ctrl | Đỡ (không đỡ được đá thấp) |
| Space | Né (kèm A/D để chọn hướng) |
| Esc | Về menu |

## Vật và địa chiến
| Phím | Đứng | Clinch | Dưới sàn |
|---|---|---|---|
| E | Ôm clinch | Tách ra | Đứng dậy (người dưới chỉ được từ Guard, Half Guard) |
| Q | Lao vào vật | Quật ngã | Người trên: lên vị trí; người dưới: lật hoặc cải thiện |
| Chuột trái | Đấm | Chỏ | Đấm |
| Chuột phải | Đá | Gối | Khoá siết |
| Space | Né, chống vật | Chống quật | Chặn chuyển vị trí, đòn khoá |
| Ctrl (giữ) | Đỡ | Giảm sát thương | Giảm sát thương |

- Lao vào vật: giữ A/D khi bấm Q để diễn Single Leg, không giữ là Double Leg (kết quả tính như nhau).
- Chống vật: bấm Space đúng lúc vạch trắng nằm trong vùng xanh. Bấm sớm là mất lượt.
- Khoá siết: người khoá bấm chuột phải liên tục, người bị khoá bấm Space liên tục.
- Vị trí: Guard → Half Guard → Side Control → Mount → Back Control.
- Clinch quá 6 giây hoặc địa chiến không có gì xảy ra quá 9 giây thì trọng tài tách.

## Luật
- 3 hiệp x 2 phút, chấm điểm 10-9 nếu hết giờ.
- Knockdown khi choáng tích luỹ vượt sức chịu; 3 knockdown một hiệp là TKO.
- Đánh trúng lúc đối thủ đang ra đòn: phản đòn, +35% sát thương.

## Cấu trúc
- `scripts/combat/` võ sĩ, chỉ số (`fighter_data.gd`), đánh giá (`fighter_ratings.gd`, `fighter_analysis.gd`), cân nặng (`fighter_weight.gd`, `weight_config.gd`), thể trạng (`fighter_condition.gd`, `fighter_injury.gd`), đòn đánh (`move_data.gd`)
- `scripts/ai/` đối thủ và độ khó
- `scripts/systems/` hiệp đấu, khởi động, camera, sàn đấu
- `scripts/player/`, `scripts/ui/`
- `tests/sim_test.gd`: `godot --headless -s res://tests/sim_test.gd`
  (các dòng ERROR về mesh khi chạy headless là vô hại)

## Sự nghiệp (Task 21)
- Menu **Sự nghiệp**: lịch chung, hợp đồng, lời mời thi đấu, Fight Week, sự kiện, hậu trận.
- Số cân bằng: `scripts/career/career_config.gd`. Chi tiết: `docs/BAO_CAO_TASK_21.md`. Test: `tests/career_test.gd`.

## Tập luyện
- Menu **Tập luyện**: 4 bộ môn, 24 bài, 3 cường độ, 30 / 60 / 90 phút.
- Tối đa 2 buổi mỗi ngày. "Ngày" tăng khi nghỉ ngơi (ở bất kỳ màn hình nào).
- Danh sách bài và mọi số cân bằng: `scripts/training/training_config.gd`. Công thức: `fighter_training.gd`.
- Game tự lưu vào `user://fighter_save.json` (`scripts/systems/save_manager.gd`). Xoá file này để chơi lại từ đầu.
- Test: `godot --headless -s res://tests/training_test.gd`

## Giải đấu (Task 7)
- Menu **Giải đấu**: LION Championship, mùa giải (vòng tròn 6 võ sĩ + trận đai), loại trực tiếp 4/8, Thẻ đấu, xếp hạng, danh bạ 162 võ sĩ.
- Dữ liệu võ sĩ chép từ LION Championship Fanzone (trang cộng đồng, **không chính thức**). Cập nhật: sửa `data/tournament/source/` rồi `python3 tools/import_fighters.py YYYY-MM-DD`.
- Luật: `scripts/tournament/tournament_service.gd`. Thêm tổ chức: thêm mục trong `data/tournament/promotions.json`.
- Khi Export, `*.json` phải nằm trong "Filters to export non-resource files".
- Test: `godot --headless --import` rồi `godot --headless -s res://tests/tournament_test.gd`

## Hoạt ảnh chiến đấu (Task 8)
- `scripts/anim/`: chuyển động thủ tục, chỉ đọc trạng thái Combat Engine. Chi tiết: `docs/BAO_CAO_TASK_08.md`.
- Xem thử từng đòn: mở `tools/anim_viewer.tscn` rồi nhấn F6.
- Test: `godot --headless -s res://tests/animation_test.gd`

## Trình diễn chung, Cân ký, AI (Task 9)

- `scripts/stage/`: nhân vật và hoạt ảnh dùng chung cho tập luyện, cân ký, đối mặt, hồi phục.
- Menu "Cân ký": trận của giải bắt buộc đạt cân trước.
- Trò chuyện → "Cài đặt AI" để chọn nhà cung cấp; mẫu: `docs/ai_config.example.json`.
- Test: `tests/stage_test.gd`, `tests/weigh_chat_test.gd` (cần `python3 tests/mock_ai.py 8765 /tmp/mock.log`).
- Chi tiết và giới hạn: `docs/BAO_CAO_TASK_09.md`.

- Di chuyển đấu đứng (Task 13): `docs/BAO_CAO_TASK_13.md`; test `tests/movement_test.gd`.
- Đòn đấm (Task 14): `docs/BAO_CAO_TASK_14.md`; test `tests/punch_test.gd`.
- Phòng thủ (Task 15): `docs/BAO_CAO_TASK_15.md`; test `tests/defense_test.gd`.
- Takedown và Sprawl (Task 16): `docs/BAO_CAO_TASK_16.md`; test `tests/takedown_test.gd`.

## Chưa có
Animation motion-capture, biểu cảm mặt, âm thanh, tạo nhân vật, nhiều ô lưu.

## Nhân vật
Model người dựng từ base mesh, rig và mặt nạ da của dự án MakeHuman / MPFB2
(tài nguyên CC0). Da, tóc, râu, quần, găng được tạo bằng `tools/build_humans.py`.
Muốn đổi màu da, tóc, cơ bắp: sửa 3 dòng `build(...)` cuối file rồi chạy lại.
Khi xuất bản game (Export), thêm `*.bin` vào mục "Filters to export non-resource files".

## Trò chuyện (Task 6)
- Menu **Trò chuyện**: nhắn tin với 10 nhân vật. Menu **Chuẩn bị trận đấu**: bàn chiến thuật, đối đáp, phỏng vấn rồi vào trận.
- Hết hiệp 1 và 2, trận dừng để hội ý góc đài. **Phím T** đổi giữa *Tự điều khiển* và *Đánh theo chỉ đạo*.
- AI trò chuyện (tuỳ chọn): chép `docs/ai_config.example.json` thành `user://ai_config.json`, đặt khoá vào biến môi trường `FIGHTER_LIFE_AI_KEY`. Không cấu hình vẫn chơi được.
- Nội dung nằm ở `data/chat/*.json`. Khi Export, thêm `*.json` vào "Filters to export non-resource files".
- Test: `godot --headless --import` rồi `godot --headless -s res://tests/chat_test.gd`
