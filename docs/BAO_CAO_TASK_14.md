# Task 14: Hoạt ảnh đòn đấm (Jab, Cross, Hook, Uppercut)

## Hiện trạng trước khi sửa
- Không có AnimationPlayer, AnimationTree hay clip hoạt ảnh. Chuyển động dựng bằng mã (IK) trên `HumanRig`
  từ Task 8: `strikes.gd` (quỹ đạo), `combat_animator.gd` (đọc trạng thái engine).
- Engine chỉ có Jab, Cross, Hook (`move_data.gd`). Uppercut chỉ xem được trong `tools/anim_viewer.tscn`.

## Lỗi đo được và đã sửa
| Lỗi | Trước | Sau |
|---|---|---|
| Hook duỗi gần thẳng tay ở cự ly 0,9 m (góc khuỷu) | 171° | 108–113° |
| Jab ở 1,0 m chưa duỗi tay (góc khuỷu) | 117–124° | 139–148° |
| Cross ở 1,05 m chưa duỗi tay | 97–106° | 134–148° |
| Đang đấm mà bị cắt ngang, nắm đấm nhảy về trong một khung | tới 0,44 m | tối đa 0,10 m |

Góc khuỷu: 180° là tay thẳng.

## File đã sửa
- `scripts/anim/strikes.gd`: thêm `reach` riêng cho từng đòn tay; nối tên đòn "Uppercut" với hoạt ảnh.
- `scripts/anim/combat_animator.gd`: thu tay 0,2 giây khi đòn bị cắt; phản ứng trúng Uppercut (cằm hất lên).
- `tests/punch_test.gd` (mới).
- Không sửa Combat Engine, công thức sát thương, AI hay điều khiển.

## Asset
Không dùng và không có asset hoạt ảnh. Cả 4 đòn là chuyển động thủ tục, không phải mocap.

## Kiểm thử (Godot 4.3, Linux)
14/14 bộ test qua. `animation_test`: 12/12 trận có kết quả giống hệt khi bật và tắt hoạt ảnh.
`punch_test`: cả hai võ sĩ, đúng tay, về thế thủ, cắt ngang, 8 đòn liên tiếp. Uppercut trong test dùng
MoveData tạm, chỉ để kiểm tra đường nối.
Đã xem ảnh chụp 6 khung mỗi đòn; chưa xem chuyển động liên tục, chưa chơi tay.

## Còn tồn tại
- Uppercut chưa dùng được trong trận: cần thêm đòn vào engine (sát thương, thể lực, thời gian, phím, AI).
- Hook ở cự ly xa (khoảng 1,15 m) vẫn duỗi gần thẳng (159–170°) để nắm đấm chạm tới.
- Đứng rất sát (0,8 m), Jab và Cross không duỗi hết tay (77–96°).
- Độ xuyên cơ thể mới đo cho nắm đấm so với đầu đối thủ; chưa đo cho cẳng tay.
- Chỉ có thế thủ thuận tay phải (tay trái là tay trước).
