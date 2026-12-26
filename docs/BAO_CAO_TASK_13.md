# Task 13: Hệ thống di chuyển đấu đứng

## Phân tích hiện trạng
- Không có CharacterBody, AnimationPlayer, AnimationTree hay clip Idle/Combat Stance. Dáng được dựng bằng mã (IK)
  trên `HumanRig`; `CombatAnimator` đặt tư thế, `Footwork` đặt bàn chân.
- `Fighter._move` (engine) đổi vị trí theo WASD và luôn quay mặt về đối thủ. Lồng logic là vòng tròn bán kính 4,3 m.
- Camera bám hai võ sĩ, nhìn chéo từ bên.

Lỗi đo được trên mã cũ (cùng bộ test, 22 mục trượt): chạy hoặc tốc độ cao thì sai thứ tự chân, bắt chéo tới 0,47 m,
chân hụt sàn tới 12 cm; đứng yên chân bất động; sát lồng bàn chân lọt ra ngoài.

## Đã sửa (chỉ lớp hoạt ảnh)
- `footwork.gd`: bước - kéo, chân phía hướng đi bước trước rồi luân phiên; bước nhanh dần theo tốc độ;
  bàn chân bị giữ trong bát giác.
- `combat_animator.gd`: idle nhún gối, chuyển trọng tâm, nhả gót, tay đảo nhẹ; khi bước thì dồn hông sang chân trụ,
  xoay hông theo hướng đi; hạ hông khi chân dang xa.
- `human_rig.gd`: ghi lại vị trí mắt cá để test đo.
- Mới: `tests/movement_test.gd`, `tools/movement_shots.gd`.

Không đổi `fighter.gd`, `fight_manager.gd`, `grappling.gd`, AI, điều khiển, tốc độ hay chỉ số.
`footwork.gd` và `combat_animator.gd` cũng được dùng khi võ sĩ ra đòn; `animation_test` vẫn qua.

## Kiểm thử
13/13 bộ test qua. `movement_test`: 4 hướng × đi/chạy × speed 50/100, đứng yên, dừng lại, ép lồng.
Đã xem ảnh chụp 4 khung cho idle và mỗi hướng; chưa xem chuyển động liên tục, chưa chơi tay.

## Thiếu asset và đề xuất
Không có clip mocap nên chuyển động còn đều và máy móc hơn người thật (không có xoay mũi chân, lăn gót).
Nếu muốn nâng cấp: clip Idle + 4 hướng bước (BVH/FBX), chuyển model sang `Skeleton3D`, dùng
`AnimationTree` (BlendSpace2D) và giữ `Footwork` làm IK cắm chân. Đây là việc lớn vì rig hiện tại là skeleton tự dựng.

## Còn tồn tại
- Engine đổi vận tốc tức thì (không gia tốc), nên khởi hành và dừng còn gắt. Sửa cần chạm Combat Engine.
- Nhả gót được làm bằng cách nâng mắt cá khoảng 2 cm, mũi chân cũng rời sàn chừng đó.
- Chỉ có thế thủ thuận tay phải (chân trái trước).
- Sát lồng, thế đứng bị co hẹp để chân không xuyên dây.
