class_name FightManager
extends RefCounted
## Hiệp đấu, đếm knockdown, chấm điểm 10-9 và kết quả.

signal message(text: String)
signal finished(winner: Fighter, method: String)
## Phát khi hết một hiệp (không phải hiệp cuối), trước khi võ sĩ được hồi.
signal round_ended(round_number: int)

enum Phase { FIGHT, COUNT, REST, OVER }

const ROUNDS := 3
const ROUND_TIME := 120.0
const REST_TIME := 6.0
const COUNT_TIME := 4.0

var red: Fighter
var blue: Fighter
var phase := Phase.FIGHT
var round_number := 1
var time_left := ROUND_TIME
## Đặt trước khi trận bắt đầu; trận tranh đai dùng 5 hiệp.
var max_rounds := ROUNDS
var round_length := ROUND_TIME
var score := [0, 0]
var _timer := 0.0
var _downed: Fighter
var grapple: Grappling
## true: kéo dài giờ nghỉ để hội ý góc đài. Mặc định false, luồng cũ không đổi.
var hold_rest := false

func _init(p_red: Fighter, p_blue: Fighter) -> void:
	red = p_red
	blue = p_blue
	red.opponent = blue
	blue.opponent = red
	red.knocked_down.connect(_on_knockdown)
	blue.knocked_down.connect(_on_knockdown)
	grapple = Grappling.new(self)
	reset_positions()

func reset_positions() -> void:
	red.position = Vector3(0, 0, 1.3)
	blue.position = Vector3(0, 0, -1.3)
	red.rotation = Vector3.ZERO
	blue.rotation = Vector3(0, PI, 0)

func tick(delta: float) -> void:
	red.tick(delta)
	blue.tick(delta)
	match phase:
		Phase.FIGHT:
			grapple.tick(delta)
			if phase != Phase.FIGHT:
				return
			time_left -= delta
			if time_left <= 0.0:
				_end_round()
		Phase.COUNT:
			_timer += delta
			if _timer >= COUNT_TIME:
				_downed.get_up()
				reset_positions()
				phase = Phase.FIGHT
				message.emit("FIGHT!")
		Phase.REST:
			if hold_rest:
				return
			_timer += delta
			if _timer >= REST_TIME:
				round_number += 1
				time_left = round_length
				reset_positions()
				phase = Phase.FIGHT
				message.emit("HIỆP %d" % round_number)

## Kết thúc hội ý: còn lại vài giây rồi sang hiệp mới.
func end_corner() -> void:
	hold_rest = false
	_timer = maxf(_timer, REST_TIME - 1.5)

## Dừng trận khi đang vật (khoá siết hoặc đấm dưới sàn).
func stoppage(loser: Fighter, method: String) -> void:
	loser.pose = {}
	loser.state = Fighter.State.OUT
	loser.state_time = 0.0
	_finish(loser.opponent, "%s - hiệp %d" % [method, round_number])

func _on_knockdown(f: Fighter) -> void:
	grapple.action = {}
	if f.opponent.state == Fighter.State.GRAPPLE:
		f.opponent.leave_grapple()
	if f.is_finished():
		var winner := f.opponent
		var method := "KO" if f.head_hp <= 0.0 else "TKO"
		f.state = Fighter.State.OUT
		_finish(winner, "%s - hiệp %d" % [method, round_number])
	else:
		_downed = f
		_timer = 0.0
		phase = Phase.COUNT
		message.emit("KNOCKDOWN!")

func _end_round() -> void:
	time_left = 0.0
	grapple.release("")
	var a := red.round_damage + red.round_knockdowns * 20.0
	var b := blue.round_damage + blue.round_knockdowns * 20.0
	var r := 10
	var u := 10
	if absf(a - b) > 0.5:
		if a > b:
			u = 9 - red.round_knockdowns
		else:
			r = 9 - blue.round_knockdowns
	score[0] += r
	score[1] += u
	if round_number >= max_rounds:
		var w: Fighter = null
		if score[0] != score[1]:
			w = red if score[0] > score[1] else blue
		_finish(w, "Tính điểm %d - %d" % [score[0], score[1]])
		return
	round_ended.emit(round_number)
	red.end_of_round_rest()
	blue.end_of_round_rest()
	_timer = 0.0
	phase = Phase.REST
	message.emit("Nghỉ giữa hiệp  (%d - %d)" % [score[0], score[1]])

func _finish(winner: Fighter, method: String) -> void:
	phase = Phase.OVER
	finished.emit(winner, method)
