# Báo cáo Task 9: Tập luyện trực quan, Cân ký, Chat AI, hệ trình diễn chung

## File thay đổi
Mới:
- `scripts/stage/activity_library.gd`, `activity_stage.gd`, `stage_actor.gd`, `drill_catalog.gd`
- `scripts/ui/weigh_in_screen.gd`
- `scripts/chat/chat_memory.gd`
- `tests/stage_test.gd`, `tests/weigh_chat_test.gd`, `tests/mock_ai.py`, `tools/shots.gd`

Sửa:
- `training_screen.gd`, `chat_screen.gd`, `tournament_screen.gd`, `hud.gd`, `main.gd`
- `chat_service.gd`, `chat_state.gd`, `ai_chat_client.gd`
- `tournament_service.gd`, `human_rig.gd`, `combat_animator.gd`
- `tests/training_test.gd` (giao diện 6 chế độ), `tests/tournament_test.gd` (bắt buộc cân ký)

## Tính năng đã làm
**Tập luyện:** 6 chế độ, 38 bài, mỗi bài một hoạt ảnh 3D riêng, có HLV hoặc bạn tập và đạo cụ.
Buổi tập chiếu 6 giây (bỏ qua được) rồi mới hiện kết quả. Công thức không đổi: 38 bài này trỏ vào 24 bài cũ.
Các bài cùng trỏ một bài cũ dùng chung chỉ số tăng và mức phạt lặp.

**Cân ký:** menu "Cân ký" gồm chuẩn bị, cân ký, đối mặt, hồi phục; bảng theo dõi cân, năng lượng, mệt, thể trạng, rủi ro.
Trượt cân: ghi lần cân, được cân lại, không đổi thành tích.

**Chat:** cài đặt nhà cung cấp AI trong game, trí nhớ dài hạn chọn lọc, ngữ cảnh theo vai, NPC tự mở lời/phỏng vấn,
HLV đề xuất chiến thuật (chỉ áp dụng khi bấm đồng ý). Nhập tự do và lịch sử đã có từ trước.

**Dùng chung:** các cảnh ngoài trận và trận đấu dùng cùng rig. Mệt và chấn thương đổi dáng ở cả hai.

## Thay đổi luật và số mới (cần bạn duyệt)
- Trận của giải **bắt buộc đạt cân ký** trước. Cân ký mở từ 1 ngày trước ngày đấu.
- Đã đạt cân thì cân tăng sau hồi phục không làm mất quyền thi đấu.
- Hồi phục (1 lần/trận): lấy lại 50% cân đã ép (tối đa 2,5 kg), +25 năng lượng, -20 mệt.
- Đối mặt (1 lần/trận): tác động nhỏ lên tâm lý và quan hệ, xem `ChatService.STANCES`.
- "Tập thể lực nhẹ" ở màn cân dùng đúng bài `cardio`, cường độ Nhẹ, 30 phút.

## Animation asset
Không tích hợp asset hoạt ảnh mới (không có mocap/clip). Toàn bộ là hoạt ảnh thủ tục (IK) viết bằng mã,
dùng lại 3 model `fighter_a/b/c.bin`, `Strikes` và `GroundLibrary`.

## Placeholder / thiếu asset
- Đạo cụ (bao cát, đích, tạ, xà, máy chạy, dây, ghế, bảng, cân, bình nước) và phòng tập là khối hình cơ bản.
- HLV dùng model võ sĩ (cởi trần); chưa có model HLV, phóng viên, quản lý.
- "Tay trần" là lưới găng tô màu da.
- Ảnh đại diện chat là chữ cái.
- Không có âm thanh.

## Kiểm thử (Godot 4.3, Linux)
12/12 bộ test chạy qua. `stage_test` kiểm 45 hoạt động: không NaN, không xuyên sàn, không giật khung, không trùng nhau.
Đã soát bằng ảnh chụp một khung mỗi hoạt động; **chưa xem toàn bộ chuyển động bằng mắt**.

Chạy test chat: mở `python3 tests/mock_ai.py 8765 /tmp/mock.log`, rồi
`godot --headless -s res://tests/weigh_chat_test.gd` (đường dẫn log đang cố định là `/tmp/mock.log`, hợp với Linux/macOS).

## Chưa làm / còn tồn tại
- **Chưa thử với AI thật** (không có khoá). Chỉ thử với máy chủ giả.
- **Chưa thử bản Export, chưa chơi tay** trên máy có GPU.
- Game chưa có hệ thống hợp đồng/tiền: quản lý chỉ trò chuyện, không có "vấn đề hợp đồng" trong ngữ cảnh.
- Nhận biết lời hứa/bất đồng và truy xuất trí nhớ dựa trên từ khoá, sẽ bỏ sót cách nói khác.
- Khi ngoại tuyến vẫn có câu soạn sẵn, được ghi rõ "không phải AI".
- Khoá AI nhập trong game được lưu chữ thường ở `user://ai_config.json` (ngoài gói Export). Biến môi trường an toàn hơn.
- Không kiểm tra va chạm giữa hai cơ thể; chuyển tiếp địa chiến có thể xuyên nhẹ.
- Trận ngoài giải không có cân ký chính thức (chỉ cân thử).
- Có sẵn từ trước, chưa sửa: "Ép cân 1 ngày" không tăng ngày nên bấm được nhiều lần trong một ngày.
- Chiến đấu/địa chiến (ưu tiên 1-2) thuộc Task 8; lần này chỉ thêm dáng mệt/chấn thương, chưa soát lại bằng ảnh trong trận.
