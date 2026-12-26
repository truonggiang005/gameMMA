# Task 21 – Core Career Integration

## 1. Vòng lặp đã nối

| Giai đoạn | Trong game |
|---|---|
| 1. Quản lý | Menu → **Sự nghiệp**: thành tích, hạng, hợp đồng, tiền, danh tiếng, chấn thương, thông báo, sự kiện chờ |
| 2. Lập kế hoạch | Lịch tuần theo 6 mục tiêu; Fight Plan cho trận kế tiếp |
| 3. Tập luyện, sinh hoạt | Tập theo lịch (Training System), kết thúc ngày, tua ngày, trị liệu |
| 4. Sự kiện | HLV, đối thủ hư cấu, truyền thông, mạng xã hội, nhãn hàng, sự cố; mỗi lựa chọn có hệ quả |
| 5. Fight Week | Tự mở khi còn 7 ngày: họp báo, họp HLV, phân tích đối thủ, cân ký, đối mặt |
| 6. Fight Night | Combat Engine nhận chỉ số, thể trạng, chấn thương, Fight Plan thật |
| 7. Hậu trận | Thành tích, xếp hạng, thù lao, thưởng, danh tiếng, chấn thương, rivalry, HLV, hợp đồng |
| 8. Tiếp tục | Hồi phục, tạm nghỉ sau KO, lời mời và hợp đồng mới |

## 2. Liên kết hệ thống

```mermaid
flowchart LR
  Cond[FighterCondition.rest] -->|rested| Train[FighterTraining.day]
  Cond -->|rested| Career[CareerService]
  Career --> Tour[TournamentService]
  Tour -->|bout_recorded| Career
  Career --> Chat[ChatService]
  Career -->|chấn thương| Cond
  Train --> Attr[FighterData]
  Train --> Cond
  Train --> Weight[FighterWeight]
  Attr --> Ready[FightReadiness]
  Cond --> Ready
  Ready --> Combat[Combat Engine]
  Chat -->|Fight Plan| Combat
  Combat --> Tour
```

## 3. Nguồn dữ liệu chính (không có bản sao)

| Dữ liệu | Nơi quản lý | Nơi ghi |
|---|---|---|
| Ngày | `FighterTraining.day` | chỉ qua `FighterCondition.rest` |
| Hồ sơ, cân, thành tích | `FighterProfile` | FighterWeight, TournamentService |
| Chỉ số | `FighterData` | Training |
| Năng lượng, mệt mỏi, chấn thương | `FighterCondition` | Training, Tournament, Career |
| Lịch đấu, xếp hạng, đai | `TournamentState` | TournamentService |
| Quan hệ NPC, hội thoại | `ChatState` | ChatService |
| Tiền, danh tiếng, hợp đồng, sự kiện, rivalry với võ sĩ danh bạ | `CareerState` (mới) | CareerService |

Kênh sự kiện: `CareerService.career_event(type, payload)` và `TournamentState.bout_recorded`.

## 4. Lỗi kết nối đã sửa

1. Không nơi nào tạo chấn thương: nay sinh từ máu còn lại sau trận sự nghiệp và khi thua KO.
2. Nhiều thuộc tính tập được (takedown, punch_power, endurance…) không được engine đọc: `FightReadiness` cộng 50% phần vượt vào chỉ số engine đọc.
3. Fight Plan và tâm lý mất khi sang ngày: nay giữ theo trận.
4. Ép cân không tốn ngày: giao diện giới hạn một lần mỗi ngày.

**Công thức chiến đấu không đổi.** Thay đổi là ở dữ liệu đầu vào của trận sự nghiệp (chỉ số, máu và thể lực đầu trận). Đây là lựa chọn thiết kế, chỉnh hoặc tắt trong `fight_readiness.gd`.

## 5. Save

- `version` từ 1 lên 2, thêm mục `career`. Save cũ nhận giá trị mặc định; bản gốc được sao sang `*.v1.bak`.
- Bản game cũ sẽ không ghi đè save phiên bản 2.
- "Tạo sự nghiệp mới" sao lưu sang `*.old-career.bak`.

## 6. File

Thêm: `scripts/career/` (`game_calendar.gd`, `career_config.gd`, `career_state.gd`, `career_service.gd`, `fight_readiness.gd`), `scripts/ui/career_screen.gd`, `data/career/events.json`, `tests/career_test.gd`, báo cáo này.

Sửa: `fighter_data.gd`, `tournament_state.gd`, `tournament_service.gd`, `tournament_screen.gd`, `chat_service.gd`, `save_manager.gd`, `hud.gd`, `fighter_screen.gd`, `weigh_in_screen.gd`, `main.gd`, `README.md`.

## 7. Kiểm thử (Godot 4.3, Linux)

- Trước khi sửa: 16/16 bộ test đạt. Sau khi sửa: 17/17 đạt (thêm `career_test.gd`).
- `career_test.gd` phủ: save cũ, sự nghiệp mới, hợp đồng, tập luyện, sự kiện, nhận trận, Fight Week, cân ký, vào trận, hậu trận (kết quả KO được đưa vào trực tiếp), bỏ lỡ trận, lưu và tải lại.
- Chạy thêm 2 trận sự nghiệp trọn vẹn qua Combat Engine (đánh theo chỉ đạo), cập nhật hậu trận đúng.
- Chụp màn hình menu và 5 tab ở 1280×720.
- Chưa làm: chơi tay bằng chuột/bàn phím, thử AI thật, export bản PC.
- Cảnh báo `Parameter "m" is null` khi chạy headless đã có từ trước.

## 8. Chưa hoàn thành / giới hạn

- Đấu tập từ menu chính không tính vào sự nghiệp.
- Strength, agility, balance và nhóm tinh thần (focus, fight_iq…) chưa ảnh hưởng trận đấu.
- Tâm lý chỉ tác động khi chọn "Đánh theo chỉ đạo".
- Võ sĩ thật trong danh bạ không có lời thoại hay trash talk (giữ quy tắc sẵn có); rivalry với họ chỉ là điểm số.
- Hợp đồng chỉ quyết định thù lao; vẫn đăng ký mùa giải/cup được khi chưa ký. Chỉ có LION.
- Bỏ lỡ trận mùa giải/cup chưa bị phạt.
- Tiền chỉ dùng cho trị liệu và tư vấn dinh dưỡng; chưa có chi phí sinh hoạt.
- Số cân bằng (thù lao, danh tiếng, mức phạt) chưa được tinh chỉnh.
