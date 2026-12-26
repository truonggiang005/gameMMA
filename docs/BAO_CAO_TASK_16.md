# Task 16: Takedown (Double Leg, Single Leg, Body Lock, Sprawl)

## Hiện trạng trước khi sửa
- Không có AnimationPlayer, AnimationTree hay clip. Dáng dựng bằng mã (IK) trên `HumanRig`.
- Engine chỉ có hai đòn vật: `shot` (lao vào khi đứng) và `throw` (quật từ clinch). Không có Double/Single riêng.
- Chống vật: bấm Space trong vùng xanh. Thất bại còn có hai đường khác: hụt (né, ngoài tầm) và bị đấm gãy đòn.

## Chọn hoạt ảnh
| Engine | Hoạt ảnh |
|---|---|
| `shot`, người chơi giữ A/D lúc bấm Q | Single Leg |
| `shot`, người chơi không giữ A/D | Double Leg |
| `shot` của máy | đang đi ngang: Single Leg; còn lại luân phiên |
| `throw` (Q trong clinch) | Body Lock |
| `shot` bị chặn | Sprawl |
| `throw` bị chặn | đẩy bật ra, vẫn clinch |

Double và Single có **cùng** xác suất, sát thương, thể lực: chỉ khác hình.

## Cách đồng bộ hai võ sĩ
- `takedown_library.gd`: mỗi mốc là một **cặp** tư thế trong một hệ toạ độ chung; tay bám vào điểm trên người kia
  (sau gối, ngực, hông).
- `takedown_director.gd`: một bộ điều khiển cho cả cặp (ENTRY, FALL, SPRAWL, SHRUG, RECOVER), một đồng hồ chung,
  tiến trình lấy từ đúng thời gian hành động của engine. Mỗi người neo theo vị trí engine của chính mình.
- Chân đi bằng `Footwork`, đổi chỗ thì nhấc khỏi sàn.

## File
- Mới: `scripts/anim/takedown_library.gd`, `scripts/anim/takedown_director.gd`, `tests/takedown_test.gd`, `tools/takedown_shots.gd`.
- Sửa: `scripts/anim/combat_animator.gd`, `tools/anim_viewer.gd`, `README.md`.
- Sửa: `scripts/combat/grappling.gd` chỉ thêm tuỳ chọn `sprawl_hold`, **mặc định tắt**. Với mặc định, `sim_test` cho log
  giống hệt trước khi sửa.
- Không đổi xác suất, Takedown Defense, sát thương, thể lực, chỉ số, đòn đấm, phòng thủ, Ground & Pound, khoá siết.

## Asset
Không dùng và không có asset hoạt ảnh. Tất cả là **chuyển động thủ tục bằng mã, không phải mocap**.

## Lỗi đã khắc phục
- Clinch: hai võ sĩ bị đặt cùng một phía, thân chồng lên nhau (khoảng cách trục thân 0,07 m; sau sửa 0,67 m).
- Takedown cũ: người chống chỉ hạ tay, hạ hông nhẹ; Sprawl chỉ là một tư thế trộn vào trong 0,75 giây.
- Single Leg và Double Leg trước đây tự luân phiên theo số lần vật; nay người chơi chọn được.
- Đòn lao vào bị hụt hoặc bị đánh gãy: trước đây không có chuyển tiếp riêng.

## Kết quả kiểm tra (Godot 4.3, Linux)
16/16 bộ test qua. `takedown_test`: 227 mục, cả hai võ sĩ.

| # | Mục trong đề | Kết quả |
|---|---|---|
| 1, 3, 5 | Double / Single / Body Lock thành công | PASS |
| 2, 4 | Double / Single thất bại (chống, hụt, bị đấm) | PASS |
| 6 | Body Lock bị chống | PASS |
| 7, 8 | Sprawl chống Double / Single | PASS khi không ai đi tiếp; xem mục dưới |
| 9 | Đồng bộ khi ngã | PASS |
| 10 | Không xuyên mô hình | PASS theo số đo trục thân và đầu; chưa đo tay, chân |
| 11 | Không trượt, không bay | PASS theo ngưỡng: dưới 8% mẫu chân chạm sàn, hông dưới 1 m |
| 12 | Vào Ground Combat đúng | PASS |

Đã xem ảnh chụp từng khung. **Chưa xem chuyển động liên tục bằng mắt, chưa chơi tay.**

## Còn tồn tại
- **Sprawl trong trận thật thường bị cắt ngang.** Engine cho cả hai đi và đánh ngay sau khi chặn. Đo 60 trận AI
  (mặc định): 174 lần Sprawl, trung vị hiển thị 0,20 giây, chỉ 1 lần trọn. Bật `sprawl_hold = 1.45`:
  203/203 lần trọn, nhưng nhịp trận đổi vì cả hai bị giữ 1,45 giây. Đang chờ quyết định.
- Tên đòn (Double/Single) chưa hiện trên giao diện.
- Sát lồng, engine kéo điểm ngã vào trong (tối đa khoảng 1 m) nên cặp đấu dịch vào khi đổ.
- Độ xuyên của cẳng tay, cẳng chân chưa đo.
- Người chống không có nhánh "chống hụt rồi vẫn bị quật": bấm sai thời điểm thì ngã như khi không chống.
