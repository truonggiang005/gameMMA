class_name RoundTracker
extends RefCounted
## Ghi số liệu từng hiệp bằng cách NGHE tín hiệu của Fighter. Không sửa gì trong trận.
## me = võ sĩ đỏ (người chơi), foe = võ sĩ xanh.

var fm: FightManager
var _sides := [{}, {}]

func _init(p_fm: FightManager) -> void:
	fm = p_fm
	reset()
	fm.red.landed.connect(_on_landed)
	fm.blue.landed.connect(_on_landed)

func reset() -> void:
	for i in 2:
		var f: Fighter = [fm.red, fm.blue][i]
		_sides[i] = {"landed": 0, "damage": 0.0, "head": 0, "body": 0, "leg": 0, "takedowns": 0, "control": 0.0, "thrown_start": f.total_thrown}

func _on_landed(a: Fighter, m: MoveData, amount: float, zone: String, _blocked: bool, _counter: bool) -> void:
	var side: Dictionary = _sides[0 if a == fm.red else 1]
	side.damage += amount
	if m.title == "Takedown":
		side.takedowns += 1
		return
	side.landed += 1
	side[zone] += 1

## Gọi mỗi khung hình trong hiệp để đo thời gian nằm trên.
func tick(delta: float) -> void:
	var g := fm.grapple
	if g.mode == Grappling.Mode.GROUND or g.mode == Grappling.Mode.SUB:
		_sides[0 if g.top == fm.red else 1].control += delta

## Gọi khi hết hiệp, TRƯỚC khi võ sĩ được hồi trong giờ nghỉ.
func summary() -> Dictionary:
	var out := {"round": fm.round_number, "score": [fm.score[0], fm.score[1]]}
	for i in 2:
		var f: Fighter = [fm.red, fm.blue][i]
		var side: Dictionary = _sides[i].duplicate()
		side.thrown = f.total_thrown - int(side.thrown_start)
		side.knockdowns = f.round_knockdowns
		side.stamina = f.stamina
		side.hp = {"head": f.head_hp, "body": f.body_hp, "leg": f.leg_hp}
		out["me" if i == 0 else "foe"] = side
	return out
