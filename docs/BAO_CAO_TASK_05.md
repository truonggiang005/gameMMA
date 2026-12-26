# Báo cáo Task 5 – Hệ thống tập luyện

## 1. Kết quả kiểm thử (Godot 4.3, đã chạy thật)

| Bộ test | Đạt | Lỗi |
|---|---|---|
| training_test (mới) | 55 | 0 |
| attribute_test | 10 | 0 |
| condition_test | 23 | 0 |
| profile_test | 15 | 0 |
| rating_test | 27 | 0 |
| sim_test | 11 | 0 |
| weight_ui_test | 24 | 0 |

`training_test` phủ đủ 13 mục trong yêu cầu. Ngoài ra đã chạy game thật trong màn hình ảo: mở Tập luyện, tập một buổi Quyền Anh, tắt, mở lại; lịch sử, chỉ số và thể trạng còn nguyên. Chưa thử trên Windows hay máy thật của bạn.

## 2. File

**Đã đọc:** README.md, project.godot, main.tscn, toàn bộ lớp dữ liệu (fighter_data, fighter_profile, fighter_condition, fighter_injury, fighter_weight, weight_config, fighter_ratings, fighter_analysis), fighter_screen, hud, main, fight_manager và 6 file test cũ. Các file chiến đấu còn lại chỉ tìm kiếm lướt, không sửa.

**Đã tạo:**
- `scripts/training/training_config.gd` – bài tập và mọi số cân bằng
- `scripts/training/fighter_training.gd` – buổi tập, chấn thương, lịch sử, tiến độ
- `scripts/systems/save_manager.gd` – lưu / tải
- `scripts/ui/training_screen.gd` – giao diện
- `tests/training_test.gd`

**Đã sửa (chủ yếu bổ sung):**
- `fighter_data.gd`: gắn hệ tập luyện, lưu/tải, giữ nguyên chỉ số "đi theo"
- `fighter_condition.gd`: tín hiệu `rested`, lưu/tải
- `fighter_profile.gd`, `fighter_injury.gd`, `fighter_weight.gd`: lưu/tải
- `main.gd`: màn hình mới, tự lưu
- `hud.gd`: nút "Tập luyện"
- `fighter_screen.gd`: giới hạn hai nút hồi phục nhanh, sửa câu thông báo căng thẳng
- `README.md`

Combat Engine và các công thức cũ của Attributes, Condition, Weight không đổi.

## 3. Danh sách bài tập

Trọng số 1 = chỉ số chính. Năng lượng, mệt mỏi, kg mất tính cho 60 phút, cường độ Trung bình.

| Bài tập | Bộ môn | Chỉ số (trọng số) | Năng lượng | Mệt | Kg |
|---|---|---|---|---|---|
| Quyền Anh | Đánh đứng | Độ chính xác 1,0, Phối hợp đòn 1,0, Tốc độ đấm 0,5, Phòng thủ 0,5 | 24 | 16 | 0,3 |
| Muay Thái | Đánh đứng | Cận chiến 1,0, Sức mạnh đá 1,0, Cảm giác thời điểm 0,5, Thăng bằng 0,5 | 28 | 20 | 0,4 |
| Kickboxing | Đánh đứng | Phối hợp đòn 1,0, Tốc độ đá 1,0, Tốc độ đấm 0,5, Thể lực 0,5 | 27 | 19 | 0,4 |
| Luyện đòn tay | Đánh đứng | Sức mạnh đấm 1,0, Tốc độ đấm 1,0, Độ chính xác 0,5 | 20 | 14 | 0,2 |
| Luyện đòn chân | Đánh đứng | Sức mạnh đá 1,0, Tốc độ đá 1,0, Thăng bằng 0,5 | 22 | 16 | 0,2 |
| Luyện phản đòn | Đánh đứng | Phản đòn 1,0, Cảm giác thời điểm 1,0, Tư duy chiến đấu 0,5 | 18 | 12 | 0,2 |
| Luyện phòng thủ | Đánh đứng | Phòng thủ 1,0, Cảm giác thời điểm 0,5, Bình tĩnh 0,5 | 18 | 12 | 0,2 |
| Đấu vật | Vật và khóa siết | Quật ngã 1,0, Chống quật ngã 1,0, Sức mạnh 0,5 | 30 | 22 | 0,5 |
| Vật tự do | Vật và khóa siết | Kỹ thuật vật 1,0, Quật ngã 0,5, Linh hoạt 0,5 | 30 | 22 | 0,5 |
| Vật áp sát | Vật và khóa siết | Cận chiến 1,0, Chống quật ngã 0,5, Thăng bằng 0,5 | 26 | 18 | 0,3 |
| Nhu thuật Brazil | Vật và khóa siết | Khóa siết 0,5, Chống khóa siết 0,5, Kiểm soát sàn 0,5, Tư duy chiến đấu 0,5 | 23 | 16 | 0,3 |
| Khóa siết | Vật và khóa siết | Khóa siết 1,0, Kiểm soát sàn 0,5 | 20 | 14 | 0,2 |
| Phòng thủ khóa siết | Vật và khóa siết | Chống khóa siết 1,0, Bình tĩnh 0,5 | 20 | 14 | 0,2 |
| Kiểm soát dưới sàn | Vật và khóa siết | Kiểm soát sàn 1,0, Đánh dưới sàn 1,0, Sức mạnh 0,5 | 24 | 17 | 0,3 |
| Tập sức mạnh | Thể lực | Sức mạnh 1,0, Sức mạnh đấm 0,3, Sức mạnh đá 0,3 | 26 | 20 | 0,1 |
| Tập sức bền | Thể lực | Sức bền 1,0, Thể lực 0,5, Kỷ luật 0,3 | 30 | 22 | 0,6 |
| Tập tốc độ | Thể lực | Tốc độ 1,0, Linh hoạt 0,5 | 24 | 16 | 0,3 |
| Tập sự linh hoạt | Thể lực | Linh hoạt 1,0, Hồi phục 0,5 | 10 | 5 | 0,1 |
| Tập khả năng giữ thăng bằng | Thể lực | Thăng bằng 1,0, Linh hoạt 0,3 | 14 | 8 | 0,1 |
| Tập thể lực tim mạch | Thể lực | Thể lực 1,0, Sức bền 0,5, Hồi phục 0,3 | 30 | 21 | 0,7 |
| Luyện tập trung | Tinh thần | Tập trung 1,0, Độ chính xác 0,3 | 8 | 4 | 0,0 |
| Luyện tư duy chiến đấu | Tinh thần | Tư duy chiến đấu 1,0, Phản đòn 0,3 | 10 | 5 | 0,0 |
| Luyện khả năng giữ bình tĩnh | Tinh thần | Bình tĩnh 1,0, Tự tin 0,5 | 9 | 4 | 0,0 |
| Luyện kỷ luật | Tinh thần | Kỷ luật 1,0, Tập trung 0,3 | 12 | 7 | 0,0 |

## 4. Công thức tăng chỉ số

`Mức tăng = 0,5 × trọng số × cường độ × thời lượng × hệ số chỉ số × hệ số thể trạng × hệ số lặp × ngẫu nhiên (0,85–1,15)`

| Thành phần | Giá trị |
|---|---|
| Cường độ Nhẹ / Trung bình / Cao | 0,6 / 1,0 / 1,4 |
| 30 / 60 / 90 phút | 0,6 / 1,0 / 1,3 |
| Hệ số chỉ số | ((100 − chỉ số) / 50)^1,5, tối đa 1,5 |
| Thể trạng Tuyệt vời → Kiệt sức | 1,05 / 1,0 / 0,9 / 0,6 / 0,3 |
| Lặp bài | 1 / (1 + 0,35 × số lần tập bài đó trong 3 ngày gần nhất) |

Kết quả không vượt 100. Chỉnh tốc độ chung bằng `GROWTH_RATE`.

**Tốc độ thực tế khi mô phỏng** (võ sĩ toàn chỉ số 50, xoay vòng 24 bài, nghỉ mỗi đêm): đánh giá tổng thể 50,7 sau 30 ngày, 51,6 sau 100 ngày, 54,9 sau 365 ngày. Lặp riêng Quyền Anh: độ chính xác khoảng 55 sau 30 ngày, 59–62 sau 100 ngày. Nếu thấy chậm, tăng `GROWTH_RATE` lên 2–3.

## 5. Năng lượng và mệt mỏi

- `Năng lượng tiêu hao = gốc × (0,65 / 1,0 / 1,5) × (0,5 / 1,0 / 1,5 theo 30 / 60 / 90 phút)`
- `Mệt mỏi tăng = gốc × (0,6 / 1,0 / 1,65) × (0,5 / 1,0 / 1,5) × (1 + mệt hiện tại / 200)`
- Cân mất = kg gốc × hệ số năng lượng × hệ số thời lượng; nghỉ ngơi bù lại tối đa 1 kg/ngày.
- Tối đa 2 buổi/ngày; không tập được khi mệt ≥ 90 hoặc thiếu năng lượng.
- Mệt ≥ 70 sau buổi tập, hoặc 2 buổi Cao trong ngày: căng thẳng +8, làm chậm hồi phục.

## 6. Chấn thương

| Tình huống | Xử lý |
|---|---|
| Bài tác động vùng bị thương, mức Trung bình hoặc Nặng | Cấm |
| Bài tác động vùng bị thương, mức Nhẹ | Chỉ cường độ Nhẹ |
| Chấn động não (mọi mức) | Cấm bài có vùng đầu; bài khác chỉ Nhẹ |
| Có chấn thương Nặng ở bất kỳ đâu | Cấm cường độ Cao |
| Bài không đụng vùng bị thương | Tập bình thường |

Tập luyện **không** tự sinh chấn thương.

## 7. Lịch sử và lưu dữ liệu

Mỗi buổi lưu: tên, bộ môn, cường độ, thời lượng, ngày trong game, giờ thực, chỉ số tăng, năng lượng, mệt mỏi, cân nặng. Tiến độ được tính lại từ lịch sử. Tất cả nằm trong `user://fighter_save.json` cùng hồ sơ, chỉ số, thể trạng, chấn thương và cân nặng. Game tự lưu sau mỗi thay đổi; file hỏng được sao sang `.corrupt`.

## 8. Những quyết định mình tự đưa ra (bạn nên xem)

- Dự án chưa có Save/Load, nên mình làm mới bản một ô lưu.
- Dự án chưa có lịch, nên một "ngày" trôi qua mỗi lần nghỉ ngơi.
- "Hồi phục thể lực" và "Giảm mệt mỏi" ở trang Thể trạng trước đây bấm vô hạn; nay mỗi nút 1 lần/ngày.

## 9. Vấn đề còn tồn tại

- **Nhiều chỉ số tập được nhưng chưa ảnh hưởng trận đấu.** Combat Engine chỉ đọc độ chính xác, tốc độ, phòng thủ, thể lực, kỹ thuật vật, khóa siết, chịu đòn và `power`. Ví dụ tập "Sức mạnh đấm" không làm cú đấm mạnh hơn. Cần một task riêng sửa Combat Engine.
- Khả năng chịu đòn, sự quyết liệt không có bài tập nào; `power` cũng không tăng được.
- Trận đấu không tốn năng lượng và không làm trôi ngày (như trước).
- "Ép cân 1 ngày" không làm sang ngày mới.
- Màn hình trận đấu cũ vẫn còn chữ tiếng Anh (FIGHT!, KNOCKDOWN!, KO/TKO, clinch).
- Game chưa có nút chơi lại từ đầu; muốn làm lại phải xoá file lưu.
