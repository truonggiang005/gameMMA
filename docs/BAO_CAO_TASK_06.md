# Báo cáo Task 6 – Chat & Talk

## 1. Trạng thái kiểm thử: CHƯA CHẠY
Môi trường làm việc không có Godot và không có mạng. **Không mục nào được tính là PASS.**
Đã làm: đọc lại mã, kiểm tra tĩnh (ngoặc, thụt dòng), kiểm tra JSON và tham chiếu dữ liệu bằng script.
Những bước đó không phát hiện được lỗi biên dịch hay lỗi lúc chạy của GDScript.

Cách chạy:
    godot --headless --import
    godot --headless -s res://tests/chat_test.gd
    (chạy lại các test cũ: sim, training, weight_ui, condition, profile, rating, attribute)

`chat_test.gd` phủ các mục 1–19; mục 3 dùng AI giả, **chưa gọi nhà cung cấp thật**.

## 2. File
Tạo: `scripts/chat/` (chat_state, chat_service, ai_chat_client, tactics, round_tracker),
`scripts/ui/chat_screen.gd`, `data/chat/` (npcs, dialogues, events), `tests/chat_test.gd`,
`docs/ai_config.example.json`, báo cáo này.

Sửa:
- `fight_manager.gd`: tín hiệu `round_ended`, `hold_rest`, `end_corner()`.
- `opponent_ai.gd`: tham số chiến thuật `space`, `td_defend`, `escape`, `bias`, `avoid` (mặc định giữ hành vi cũ).
- `fighter_data.gd`: lưu/tải `chat`.
- `main.gd`, `hud.gd`, `README.md`.

Không đổi công thức sát thương, độ trúng, thể lực, chấm điểm; không đổi Training, Condition, Weight.

## 3. Nhân vật (hư cấu)
Thầy Hùng (HLV), Chị Mai (quản lý), Tuấn Đen (đồng đội), Lê Quang Huy / Trần Bá Lực /
Nguyễn Khánh Duy / Phạm Gia Bảo (đối thủ theo 4 phong cách), Ông Phát (ban tổ chức),
Thu Hà (phóng viên), Bác Sáu (chủ phòng tập). Avatar là chữ cái đầu trên nền màu.
Thêm nhân vật: thêm một mục trong `npcs.json`.

## 4. Cơ chế
- **Hội thoại có lựa chọn:** `dialogues.json`; có điều kiện, nhánh, hiệu ứng. Hiệu ứng ngoài danh sách cho phép bị bỏ qua. Chủ đề thường ngày dùng 1 lần/ngày, chủ đề trận 1 lần/trận.
- **AI Chat:** `ai_chat_client.gd`, hỗ trợ Anthropic và API kiểu OpenAI. Chỉ lấy `reply` và `suggestions`. Gửi tối đa 12 tin gần nhất của đúng NPC. Lỗi hoặc chưa cấu hình: dùng câu dự phòng.
- **Tâm lý:** 7 trạng thái; mỗi lựa chọn tối đa ±10, cả trận tối đa ±25 so với mức gốc; có ràng buộc lẫn nhau; hồi 30% về gốc mỗi giờ nghỉ; hết hạn khi sang ngày.
- **Fight Plan:** chiến thuật, nhịp độ, tự điều khiển hay theo chỉ đạo.
- **Góc đài:** nhận xét từ số liệu hiệp (đòn trúng, vật, thời gian nằm trên, máu, điểm). Lựa chọn: làm theo (tin tưởng +2), giữ nguyên, đề xuất, không đồng ý (tin tưởng −3).
- **Đối thủ:** giữa hiệp đổi độ quyết liệt, đòn nhắm vào chỗ đau, chống vật theo điểm và số liệu.
- **Sau trận:** HLV, đối thủ, truyền thông; sự kiện lời hứa, hòa giải, thách đấu, mâu thuẫn.
- **Quan hệ:** thân thiết, tin tưởng, tôn trọng, đối đầu (0–100). Chỉ đổi qua lựa chọn và sự kiện.
- **Lưu:** nằm trong file lưu cũ, khoá `chat`. File cũ vẫn tải được. Mỗi trận có Fight ID riêng; trận dở dang bị huỷ.

## 5. Chiến thuật tác động lên trận thế nào
Võ sĩ của người chơi vốn điều khiển bằng tay, nên:
- **Đánh theo chỉ đạo** (phím T hoặc ô chọn): `OpponentAI` điều khiển võ sĩ đỏ theo tham số chiến thuật. Đây là lúc chiến thuật và tâm lý (tối đa ±0,05) có tác động.
- **Tự điều khiển:** chiến thuật chỉ là chỉ dẫn trên màn hình, **không đổi gì** trong trận. Phản ứng của đối thủ vẫn có.

## 6. Chưa làm được
- Chưa có hệ thống Career: phát ngôn không đổi danh tiếng, chỉ đổi áp lực, quan hệ và ghi vào chuyện đã xảy ra.
- Không tạo hợp đồng, giải đấu, trận mới từ lời thách đấu.
- Màn hình trận cũ vẫn còn chữ tiếng Anh (FIGHT!, KNOCKDOWN!, TAKEDOWN!, Jab, Guard…).
- Khoá API đặt trong file hoặc biến môi trường chỉ hợp cho chơi trên máy cá nhân; bản phát hành cần máy chủ trung gian.
- Chưa xem giao diện thật, chưa cân bằng số liệu chiến thuật.
