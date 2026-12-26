class_name Poses
## Tư thế vật: [đầu, ngực, hông, tay trái, tay phải, gối trái, gối phải, chân trái, chân phải].
## Dưới sàn, người nằm dưới quay đầu về phía -Z.

static func _p(a: Array) -> Dictionary:
	return {"head": a[0], "chest": a[1], "hip": a[2], "lhand": a[3], "rhand": a[4], "lknee": a[5], "rknee": a[6], "lfoot": a[7], "rfoot": a[8]}

static func clinch(leader: bool) -> Dictionary:
	var x := 0.13 if leader else -0.13
	var h := 1.52 if leader else 1.40
	return _p([Vector3(x, 1.62, -0.14), Vector3(0, 1.36, 0), Vector3(0, 0.94, 0.12),
		Vector3(-0.22, h, -0.68), Vector3(0.22, h - 0.08, -0.66),
		Vector3(-0.2, 0.5, -0.05), Vector3(0.22, 0.5, 0.14), Vector3(-0.22, 0.08, -0.08), Vector3(0.24, 0.08, 0.3)])

## Thêm hướng ngực: người nằm dưới ngửa lên, side control thì úp xuống.
static func ground(pos: int, is_top: bool) -> Dictionary:
	var p := _ground(pos, is_top)
	if pos != 4:
		if not is_top:
			p.front = Vector3.UP
		elif pos == 2:
			p.front = Vector3.DOWN
	return p

static func _ground(pos: int, is_top: bool) -> Dictionary:
	if pos == 4:
		return _back(is_top)
	if is_top:
		match pos:
			0, 1:
				var s := 0.0 if pos == 0 else 0.2
				return _p([Vector3(s, 1.02, -0.18), Vector3(s, 0.80, 0.06), Vector3(s, 0.40, 0.36),
					Vector3(-0.2 + s, 0.34, -0.32), Vector3(0.22 + s, 0.36, -0.30),
					Vector3(-0.28 + s, 0.09, 0.14), Vector3(0.28 + s, 0.09, 0.14), Vector3(-0.26 + s, 0.08, 0.66), Vector3(0.26 + s, 0.08, 0.66)])
			2:
				return _p([Vector3(-0.34, 0.50, -0.46), Vector3(0.06, 0.46, -0.40), Vector3(0.58, 0.32, -0.36),
					Vector3(-0.40, 0.10, -0.62), Vector3(-0.36, 0.12, -0.22),
					Vector3(0.66, 0.09, -0.66), Vector3(0.66, 0.09, -0.08), Vector3(1.06, 0.08, -0.72), Vector3(1.06, 0.08, -0.02)])
		return _p([Vector3(0, 1.14, -0.34), Vector3(0, 0.88, -0.24), Vector3(0, 0.44, -0.08),
			Vector3(-0.18, 0.55, -0.56), Vector3(0.18, 0.55, -0.56),
			Vector3(-0.36, 0.09, -0.26), Vector3(0.36, 0.09, -0.26), Vector3(-0.36, 0.08, 0.24), Vector3(0.36, 0.08, 0.24)])
	var p := _p([Vector3(0, 0.17, -0.72), Vector3(0, 0.19, -0.40), Vector3(0, 0.17, 0.08),
		Vector3(-0.24, 0.46, -0.50), Vector3(0.24, 0.46, -0.50),
		Vector3(-0.22, 0.42, 0.40), Vector3(0.22, 0.42, 0.40), Vector3(-0.24, 0.09, 0.68), Vector3(0.24, 0.09, 0.68)])
	if pos == 0:
		p.lknee = Vector3(-0.42, 0.52, 0.24)
		p.rknee = Vector3(0.42, 0.52, 0.24)
		p.lfoot = Vector3(-0.08, 0.42, 0.66)
		p.rfoot = Vector3(0.08, 0.50, 0.66)
	elif pos == 1:
		p.rknee = Vector3(0.44, 0.45, 0.22)
		p.rfoot = Vector3(0.08, 0.30, 0.62)
	return p

static func _back(is_top: bool) -> Dictionary:
	if is_top:
		return _p([Vector3(0.20, 0.98, 0.12), Vector3(0.02, 0.68, 0.26), Vector3(0, 0.22, 0.34),
			Vector3(0.06, 0.80, -0.22), Vector3(-0.10, 0.74, -0.16),
			Vector3(-0.40, 0.32, 0.02), Vector3(0.40, 0.32, 0.02), Vector3(-0.16, 0.16, -0.34), Vector3(0.16, 0.16, -0.34)])
	return _p([Vector3(-0.04, 0.94, -0.10), Vector3(0, 0.62, -0.02), Vector3(0, 0.18, 0.04),
		Vector3(-0.06, 0.82, -0.28), Vector3(0.10, 0.78, -0.28),
		Vector3(-0.22, 0.40, -0.38), Vector3(0.22, 0.40, -0.38), Vector3(-0.24, 0.09, -0.74), Vector3(0.24, 0.09, -0.74)])

static func triangle() -> Dictionary:
	var p := ground(0, false)
	p.lknee = Vector3(-0.40, 0.90, 0.0)
	p.rknee = Vector3(0.40, 0.80, -0.05)
	p.lfoot = Vector3(0.16, 0.98, -0.05)
	p.rfoot = Vector3(-0.10, 0.74, 0.12)
	return p
