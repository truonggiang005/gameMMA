# Task 15: Hoạt ảnh phòng thủ (Block, Dodge, Slip, Parry)

## Hiện trạng trước khi sửa
- Không có AnimationPlayer, AnimationTree hay clip hoạt ảnh. Dáng dựng bằng mã (IK) trên `HumanRig`.
- Engine chỉ có hai cơ chế phòng thủ: `blocking` (giảm sát thương đầu/thân) và `DODGE` (dời người, né hurtbox đầu).
  Không có Slip, Parry, High/Body Block riêng.

## Cách chọn hoạt ảnh (chỉ đọc trạng thái engine)
| Engine | Tình huống | Hoạt ảnh |
|---|---|---|
| blocking | đá sườn đang tới | Body Block |
| blocking | còn lại | High Block (hook, đá đầu: che thêm phía đòn tới) |
| blocking vừa bật | jab/cross đang tới, khoảng cách < 1,6 m | Parry (jab gạt tay phải, cross gạt tay trái) |
| DODGE | jab/cross đang tới | Slip |
| DODGE | còn lại | Dodge |

"Vừa bật" = bấm đỡ sau khi đối thủ ra đòn, hoặc sớm hơn tối đa 0,15 giây. Parry và Block cho **cùng** kết quả sát thương.

## File
- Mới: `scripts/anim/defense_pose.gd`, `tests/defense_test.gd`, `tools/defense_shots.gd`.
- Sửa: `scripts/anim/combat_animator.gd` (nối lớp phòng thủ, phản ứng khi đỡ, gạt lệch nắm đấm đối thủ lúc parry).
- Không sửa Combat Engine, công thức, AI, điều khiển, `strikes.gd`, `footwork.gd`.

## Asset
Không dùng và không có asset hoạt ảnh. Cả 4 kỹ thuật là **chuyển động thủ tục bằng mã, không phải mocap**.

## Lỗi đã sửa
- Trúng đòn không đỡ được (ví dụ đá thấp) mà vẫn giữ thế đỡ: nay bỏ thế đỡ ngay.
- "Gạt đòn" cũ chỉ là tay trước nhích ngang sau khi đã trúng: nay tay đón đúng lúc rồi gạt.
- Phát hiện khi làm và đã sửa: găng lấn vào mặt khi Slip/Dodge (7,8 cm tính từ tâm đầu, nay ≥ 15 cm);
  Slip và Dodge nhìn giống nhau; khuỷu bè ngang ở Body Block.

## Kiểm thử (Godot 4.3, Linux)
- 15/15 bộ test qua. `animation_test`: 12/12 trận giống hệt khi bật và tắt hoạt ảnh.
- `defense_test` (98 mục, cả hai võ sĩ): 12 mục trong đề, ưu tiên trúng đòn, Dodge bị cắt ngang, chuyển liên tục.
- Trong trận AI đấu AI, cả bốn kỹ thuật đều xuất hiện.
- Đã xem ảnh chụp từng khung. **Chưa xem chuyển động liên tục, chưa chơi tay.**

## Còn tồn tại
- Parry với jab rất khó làm bằng tay: jab chạm sau khoảng 0,12 giây, phải đoán trước. AI phản xạ từ 0,13 giây trở lên, nên theo thời gian thì gần như chỉ parry được cross (suy ra, chưa đếm riêng).
- Khi Slip/Dodge, engine vẫn dời võ sĩ ngang khoảng 0,7 m nên chân phải bước theo. Slip chưa thể giữ nguyên chân,
  và có khung hai chân dang rộng.
- Vị trí đầu hiển thị lệch hurtbox của engine vài cm đến khoảng 15 cm (nhiều nhất ở Slip).
- Xuyên cơ thể mới đo giữa găng và đầu của chính mình; chưa đo cẳng tay, thân, và găng đối thủ với tay đang đỡ.
- Phòng thủ trong clinch và dưới sàn không thuộc task này.
