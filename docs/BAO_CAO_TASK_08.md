# Báo cáo Task 8 – Hoạt ảnh chiến đấu và chuyển động

## Cần biết trước
- **Không có animation asset thật** (motion-capture hay clip dựng trong Blender). Model cũng không có AnimationPlayer/AnimationTree hay clip nào.
  Toàn bộ chuyển động mới là **hoạt ảnh thủ tục**: các tư thế khoá viết bằng code, nội suy theo thời gian trên bộ xương IK sẵn có.
  Chất lượng tốt hơn rõ so với bản cũ, nhưng chưa bằng mocap (chuyển động còn đều, đôi chỗ cứng, da có thể lún vào nhau khi ôm sát).
- Combat Engine vẫn quyết định mọi kết quả. Công thức, sát thương, tỉ lệ không đổi.

## Hệ thống mới (`scripts/anim/`)
| File | Việc |
|---|---|
| `combat_animator.gd` | Đọc trạng thái engine, phối hợp hai võ sĩ, chuyển tiếp, phản ứng, camera |
| `footwork.gd` | Cắm bàn chân xuống sàn, bước từng chân |
| `strikes.gd` | Đòn đứng: lấy đà → vung → chạm → thu |
| `ground_library.gd` | Tư thế cặp đôi: địa chiến, khoá siết, takedown, sprawl |
| `rig_pose.gd` | Trộn tư thế, chống tay chân xuyên đầu/thân |

File cũ có sửa: `fighter.gd` (cờ để animator lo phần dáng), `grappling.gd` (thêm tín hiệu báo sự kiện), `human_rig.gd` (xoay hông, hướng khuỷu), `main.gd` (gắn animator, camera), `hud.gd` (bảng kết quả hiện chậm 2,4 giây để thấy tap out / KO).

Sửa lỗi có sẵn: ở tư thế nằm ngửa và side control, tay chân trái và phải bị đặt chéo nhau.

## Đã chạy trong trận
- Di chuyển có bước chân; Jab, Cross, Hook trái, đá thấp, đá sườn, đá đầu.
- Đỡ cao, đỡ thấp, gạt đòn, né trái/phải, né ngả sau; phản ứng theo vùng và loại đòn.
- Mệt thì hạ tay và chậm lại; đau thân, choáng, đau chân đổi dáng. Knockdown và đứng dậy.
- Clinch (giành underhook, chỏ, gối, tách), double/single leg, quật từ clinch, sprawl.
- Guard (khép/mở), Half Guard, Side Control, Mount, Back Control; đấm, che đầu, chuyển vị trí, bridge, shrimp, lật thế, đứng dậy kỹ thuật.
- Kimura, Arm Triangle, Armbar, RNC, Triangle: vào thế, siết, giãy chống, thoát, tap out. TKO dưới sàn.

## Đã dựng nhưng CHƯA xuất hiện trong trận
Uppercut, Hook phải, Front Kick, Guillotine, Americana: engine chưa có các đòn này, thêm vào sẽ đổi cân bằng. Chỉ xem được trong công cụ xem thử.

## Còn thiếu hoặc chỉ là cách thể hiện
- Parry và né ngả sau không phải cơ chế riêng, chỉ là dáng khác của đỡ/né.
- Không có động tác phản đòn riêng: đòn phản chỉ làm đối thủ phản ứng mạnh hơn.
- Đỡ thấp chỉ cho đá sườn; không có động tác nhấc ống chân đỡ đá thấp.
- Dưới sàn chỉ có đấm (engine không có chỏ dưới sàn); chỏ chỉ có trong clinch.
- Full Guard = "Guard" của engine; open/closed guard chỉ khác về hình; Turtle chỉ xuất hiện khi chuyển thế.
- Chấn thương dài hạn (`fighter_injury.gd`) chưa đổi dáng, chỉ máu trong trận.
- Đòn trong clinch/dưới sàn: engine tính sát thương ngay khi bấm, hình chạm trễ khoảng 0,2 giây.

## Kiểm tra
| Hạng mục | Kết quả |
|---|---|
| 40 trận mô phỏng + 12 trận có dựng hình, so với bản Task 7 | Giống hệt |
| Test trong `tests/` (10 bộ) | Qua hết |
| 4 trận chơi tự động trong game thật, về menu | Chạy hết |
| Thân người nhảy > 25 cm trong một khung (12 trận AI) | 0 |
| Chân trụ bị trượt khi đứng | 0,027% số mẫu |
| Tay/chân lọt vào đầu khi đánh đứng | 0,003% số mẫu |
| Chi phí CPU của hoạt ảnh | khoảng 0,17 ms/khung |
| FPS dựng hình phần mềm (chỉ để so sánh) | ngang bản cũ, khoảng 6–7 |

**Chưa kiểm tra:** người chơi thật bằng chuột/phím, FPS trên GPU thật, bản Export. Độ xuyên nhau khi clinch và địa chiến mới xem bằng mắt, chưa đo.

## Xem thử
Mở `tools/anim_viewer.tscn`, nhấn F6. ←/→ đổi mục, Space xem lại, S chạy chậm, C đổi góc.
