class_name BoutSimulator
extends RefCounted
## Cho hai võ sĩ máy đấu trọn trận bằng Combat Engine (FightManager + Fighter + OpponentAI), không dựng hình.
## Không tự quyết định kết quả.

const STEP := 1.0 / 60.0
const LEVEL := "Thường"

## Trả về {winner: "red" | "blue" | "", method, damage: [đỏ, xanh]}; rỗng nếu trận không kết thúc.
static func run(parent: Node, red_data: FighterData, blue_data: FighterData, red_pref: float, blue_pref: float, rounds: int, seed_value: int) -> Dictionary:
	var ring := Node3D.new()
	ring.visible = false
	parent.add_child(ring)
	var fighters: Array[Fighter] = []
	for data in [red_data, blue_data]:
		var f := Fighter.new()
		f.visuals = false
		ring.add_child(f)
		f.setup(data, Color.WHITE)
		fighters.append(f)
	var fm := FightManager.new(fighters[0], fighters[1])
	fm.max_rounds = rounds
	var ais: Array = []
	for i in 2:
		var ai := OpponentAI.new(fighters[i], LEVEL, absi(seed_value) + 1 + i * 7919)
		ai.fm = fm
		ai.grapple_pref = [red_pref, blue_pref][i]
		ais.append(ai)
	var done := []
	fm.finished.connect(func(w, m): done.append([w, m]))
	var limit := int((rounds * (fm.round_length + 60.0)) / STEP)
	while done.is_empty() and limit > 0:
		if fm.phase == FightManager.Phase.FIGHT:
			for ai in ais:
				ai.tick(STEP)
		fm.tick(STEP)
		limit -= 1
	var result := {}
	if not done.is_empty():
		var w: Fighter = done[0][0]
		result = {"winner": "" if w == null else ("red" if w == fighters[0] else "blue"), "method": done[0][1], "damage": [fighters[0].total_damage, fighters[1].total_damage]}
	ring.free()
	return result
