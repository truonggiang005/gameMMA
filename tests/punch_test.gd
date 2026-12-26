extends SceneTree
## Chạy: godot --headless -s res://tests/punch_test.gd
## 4 đòn đấm cho cả hai võ sĩ: đúng tay, đường đi khác nhau, thu tay, cắt ngang, đánh liên tiếp.
## Combat Engine chưa có Uppercut: test chèn một MoveData TẠM vào riêng võ sĩ đang thử
## (chỉ để kiểm tra đường nối engine -> hoạt ảnh, không phải số cân bằng).

const STEP := 1.0 / 60.0
var failed := 0
var fm: FightManager
var anim: CombatAnimator
var fs: Array[Fighter] = []

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _setup() -> void:
	fs = []
	for i in 2:
		var f := Fighter.new()
		f.visuals = false
		root.add_child(f)
		f.setup(FighterData.make("F%d" % i, 55, 55, 55, 50, 55, 55), Color.RED)
		f.moves["uppercut"] = MoveData.make("Uppercut", "rhand", 9.0, 10.0, 0.30, 0.10, 0.38, Vector3(0, 1.62, -0.9))
		fs.append(f)
	fm = FightManager.new(fs[0], fs[1])
	fs[0].position = Vector3(0, 0, 0.5)
	fs[1].position = Vector3(0, 0, -0.5)
	anim = CombatAnimator.new()
	root.add_child(anim)
	anim.bind(fm)
	_step(40)

func _free() -> void:
	anim.free()
	for f in fs:
		f.free()

func _step(n := 1) -> void:
	for i in n:
		fm.tick(STEP)
		anim.advance(STEP)

## Tay trong hệ toạ độ của chính võ sĩ.
func _hand(f: Fighter, key: String) -> Vector3:
	var frame := Transform3D(Basis(Vector3.UP, f.rotation.y), Vector3(f.position.x, 0, f.position.z))
	return frame.affine_inverse() * (anim.actors[f].out[key] as Vector3)

## Ném một đòn, trả về số đo. cut: engine chuyển sang HIT lúc đòn đang duỗi.
func _throw(f: Fighter, id: String, cut := false) -> Dictionary:
	var hand: String = f.moves[id].limb
	var start := _hand(f, hand)
	var r := {"ok": f.attack(id), "low": start.y, "side": 0.0, "step": 0.0, "used": false, "end": 0.0}
	var prev := start
	var cut_done := false
	for i in 90:
		_step()
		var h := _hand(f, hand)
		if hand in anim.actors[f].striking:
			r.used = true
		if cut_done:
			r.step = maxf(r.step, h.distance_to(prev))
		prev = h
		r.low = minf(r.low, h.y)
		r.side = maxf(r.side, absf(h.x - start.x))
		if cut and not cut_done and f.state == Fighter.State.ATTACK and f.phase_time() >= f.move.startup:
			cut_done = true
			f._enter(Fighter.State.HIT)
	r.end = _hand(f, hand).distance_to(start)
	return r

func _run() -> void:
	var ids := ["jab", "cross", "hook", "uppercut"]
	for who in 2:
		var side := "đỏ" if who == 0 else "xanh"
		var got := {}
		for id in ids:
			_setup()
			var f := fs[who]
			var r := _throw(f, id)
			got[id] = r
			_check(r.ok and r.used, "%s %s: engine ra đòn, đúng tay %s" % [side, id, f.moves[id].limb])
			_check(f.state == Fighter.State.IDLE and r.end < 0.1, "%s %s: về thế thủ (lệch %.3f m)" % [side, id, r.end])
			_free()
			_setup()
			var c := _throw(fs[who], id, true)
			_check(c.step < 0.15, "%s %s: bị cắt ngang, tay thu tối đa %.3f m/khung" % [side, id, c.step])
			_check(c.end < 0.1, "%s %s: sau khi bị cắt vẫn về thế thủ" % [side, id])
			_free()
		_check(got.hook.side > got.jab.side + 0.1, "%s: hook vòng ngang rộng hơn jab (%.2f / %.2f m)" % [side, got.hook.side, got.jab.side])
		_check(got.uppercut.low < got.cross.low - 0.2, "%s: uppercut đi từ dưới lên (thấp nhất %.2f / cross %.2f m)" % [side, got.uppercut.low, got.cross.low])
		_setup()
		var all := true
		for id in ["jab", "cross", "hook", "uppercut", "jab", "uppercut", "hook", "cross"]:
			all = _throw(fs[who], id).used and all
			fs[who].stamina = 100.0
		_check(all and fs[who].state == Fighter.State.IDLE, "%s: 8 đòn liên tiếp, không kẹt" % side)
		_free()
	quit(1 if failed else 0)
