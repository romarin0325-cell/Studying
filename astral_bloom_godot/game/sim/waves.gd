extends "res://sim/traits.gd"
## Astral Bloom · waves rules. GDScript port from 9f748e4a.

var ENEMY_SCORE = {"pop": 100, "gunner": 200, "turret": 400, "diver": 150, "sniper": 300, "special": 500, "carrier": 1000, "sentinel": 5000}
var DROP_VALUE = {"pop": 1, "gunner": 2, "diver": 1, "turret": 4, "sniper": 3, "special": 3}
var HP = {"pop": [30, 7], "gunner": [55, 12], "turret": [150, 30], "diver": [40, 9], "sniper": [85, 16], "carrier": [300, 70], "special": [115, 35]}
var RADIUS = {"pop": 17, "gunner": 21, "turret": 26, "diver": 19, "sniper": 22, "carrier": 30, "special": 25}
func speedOf(v_g = null):
	return (105 + (min(6, v_g.level) * 10))

func imageOf(v_g = null):
	return _fallback(v_g.dungeon.get("specialType"), v_g.stageIndex)

func unit(v_g = null, v_kind = null, v_extra = {}):
	return {"kind": v_kind, "r": _lookup(RADIUS, v_kind), "hp": (_lookup(_lookup(HP, v_kind), 0) + (_lookup(_lookup(HP, v_kind), 1) * v_g.level)), "image": imageOf(v_g), "dropValue": _fallback(_lookup(DROP_VALUE, v_kind), 1)}.merged(v_extra, true)

func wave_ease(v_q = null):
	return (1 - pow((1 - v_q), 3))

var PLANS = [[[0.5, "snake", {"side": 1}], [3, "snake", {"side": (-1)}], [6, "vee"], [9, "column"], [11.5, "loop", {"side": 1}], [13, "special"], [15, "turret"], [19, "snake", {"side": 1, "count": 8}], [21, "pincer"], [24, "vee"], [25.5, "divers"], [27.5, "carrier"], [30.5, "loop", {"side": (-1)}], [31.5, "special"]], [[0.5, "vee"], [2.5, "snake", {"side": (-1)}], [4, "snake", {"side": 1}], [6.5, "sniper"], [8.5, "loop", {"side": 1}], [10, "special"], [11, "pincer"], [13.5, "sentinel"], [14.5, "column"], [17, "divers"], [19.5, "turret"], [22, "snake", {"side": (-1), "count": 8}], [24, "special"], [25, "carrier"]], [[0.5, "column"], [2.5, "loop", {"side": 1}], [4.5, "loop", {"side": (-1)}], [7, "turret"], [9.5, "special"], [10, "snake", {"side": 1, "count": 8}], [13, "divers"], [13.5, "sniper"], [16.5, "vee"], [18.5, "pincer"], [20.5, "loop", {"side": 1}]]]
var BASE_DURATION = [34, 30, 24]
func roomPlan(v_g = null):
	var v_scale = (v_g.stage.get("duration") / float(_lookup(BASE_DURATION, v_g.room)))
	var _action70 = func(_args71 = null):
		var _t72 = _args71
		var v_t = _lookup(_t72, 0)
		var v_kind = _lookup(_t72, 1)
		var v_opts = _lookup(_t72, 2)
		return ({"t": (v_t * v_scale), "sentinel": true} if (v_kind == "sentinel") else {"t": (v_t * v_scale), "kind": v_kind}.merged(_either(v_opts, {}), true))
	return _lookup(PLANS, v_g.room).map(_action70)

var FORMATIONS = _make_FORMATIONS()
func _make_FORMATIONS():
	var _action73 = func(v_g = null, v_st = null):
		var v_s = _fallback(v_st.get("side"), 1)
		var v_x0 = (225 - (v_s * 165))
		var v_x1 = (225 + (v_s * 165))
		var v_n = (_fallback(v_st.get("count"), 6) + floori((v_g.level / float(3))))
		var v_depth = min(360, (v_g.height * 0.4))
		for v_i in range(int(0), ceili(v_n), 1):
			v_g.spawnEnemy(v_x0, (-30), unit(v_g, "pop", {"move": "bezier", "bz": [[v_x0, (-30)], [v_x0, v_depth], [v_x1, v_depth], [v_x1, (-80)]], "bzT": 4.6, "age": ((-v_i) * 0.28), "fireKind": "aim", "fire": (1 + (fmod(v_i, 3) * 0.5)), "fireEvery": 2.4}))
	var _action74 = func(v_g = null):
		for v_i in range(int(0), ceili(5), 1):
			var v_tx = (225 + ((v_i - 2) * 62))
			var v_ty = (120 + (abs((v_i - 2)) * 32))
			v_g.spawnEnemy(v_tx, ((-40) - (abs((v_i - 2)) * 20)), unit(v_g, "gunner", {"move": "hover", "tx": v_tx, "ty": v_ty, "enterT": 0.9, "holdT": 3.6, "exitX": ((-1) if (v_i < 2) else (1 if (v_i > 2) else 0)), "fireKind": "aim3", "fire": (1 + (v_i * 0.12)), "fireEvery": 1.5, "age": ((-abs((v_i - 2))) * 0.12)}))
	var _action75 = func(v_g = null):
		for v_x in [70, 380]:
			for v_i in range(int(0), ceili(5), 1):
				v_g.spawnEnemy(v_x, ((-40) - (v_i * 48)), unit(v_g, "pop", {"move": "fall", "speed": 230, "sway": 22, "swayF": 3, "fireKind": ("aim" if (v_i == 2) else "none"), "fire": 0.8, "fireEvery": 9}))
	var _action76 = func(v_g = null, v_st = null):
		var v_s = _fallback(v_st.get("side"), 1)
		var v_xs = ((-30) if (v_s > 0) else 480)
		var v_n = 7
		for v_i in range(int(0), ceili(v_n), 1):
			v_g.spawnEnemy(v_xs, 110, unit(v_g, "pop", {"move": "bezier", "bz": [[v_xs, 110], [(225 + (v_s * 40)), min(560, (v_g.height * 0.6))], [(225 + (v_s * 170)), 20], [(450 - v_xs), 260]], "bzT": 5, "age": ((-v_i) * 0.26), "fireKind": "stopgo", "fire": (1.6 + (v_i * 0.05)), "fireEvery": 9}))
	var _action77 = func(v_g = null):
		for _t78 in [[1, 150], [(-1), 215]]:
			var _t79 = _t78
			var v_s = _lookup(_t79, 0)
			var v_y = _lookup(_t79, 1)
			for v_i in range(int(0), ceili(4), 1):
				var v_x0 = ((-30) if (v_s > 0) else 480)
				var v_x3 = (480 if (v_s > 0) else (-30))
				v_g.spawnEnemy(v_x0, v_y, unit(v_g, "pop", {"move": "bezier", "bz": [[v_x0, v_y], [(225 - (v_s * 60)), (v_y + 40)], [(225 + (v_s * 60)), (v_y + 40)], [v_x3, v_y]], "bzT": 5.2, "age": ((-v_i) * 0.4), "fireKind": "drop", "fire": 0.7, "fireEvery": 0.9}))
	var _action80 = func(v_g = null):
		for v_tx in [125, 325]:
			v_g.spawnEnemy(v_tx, (-50), unit(v_g, "turret", {"move": "hover", "tx": v_tx, "ty": 150, "enterT": 1.2, "holdT": 6.5, "exitX": 0, "fireKind": "spiral", "fire": 1.4, "fireEvery": 0.14, "spinDir": (1 if (v_tx < 225) else (-1))}))
	var _action81 = func(v_g = null):
		for v_tx in [62, 388]:
			v_g.spawnEnemy(v_tx, (-40), unit(v_g, "sniper", {"move": "hover", "tx": v_tx, "ty": 92, "enterT": 1, "holdT": 6, "exitX": ((-1) if (v_tx < 225) else 1), "fireKind": "sniper", "fire": (1.3 + (1.2 if (v_tx > 225) else 0)), "fireEvery": 2.5}))
	var _action82 = func(v_g = null):
		var _action83 = func(v_tx = null, v_i = null):
			return v_g.spawnEnemy(v_tx, (-40), unit(v_g, "diver", {"move": "diver", "tx": v_tx, "ty": (100 + (fmod(v_i, 2) * 30)), "enterT": 0.8, "hoverT": (0.6 + (v_i * 0.45)), "fireKind": "none", "fire": 9, "fireEvery": 9}))
		_each([110, 225, 340], _action83)
	var _action84 = func(v_g = null):
		v_g.spawnEnemy(225, (-60), unit(v_g, "carrier", {"elite": true, "move": "hover", "tx": 225, "ty": 150, "enterT": 1.4, "holdT": 40, "exitX": 0, "fireKind": "carrier", "fire": 1.6, "fireEvery": 1.5, "sway": 70}))
	var _action85 = func(v_g = null):
		var v_code = imageOf(v_g)
		var v_x = (80 + (v_g.random() * 290))
		v_g.spawnEnemy(v_x, (-60), {"kind": "special", "special": v_code, "elite": (v_code == 4), "r": RADIUS.get("special"), "hp": (_lookup(HP.get("special"), 0) + (_lookup(HP.get("special"), 1) * v_g.level)), "image": v_code, "dropValue": 3, "move": "hover", "tx": v_x, "ty": (130 + (v_g.random() * 60)), "enterT": 1.4, "holdT": 11, "exitX": 0, "fireKind": ("ricochet" if (v_code == 4) else ("embryo" if (v_code == 5) else "aim3")), "fire": 1.6, "fireEvery": (1.5 if (v_code == 4) else 2.4), "countdown": 3})
	return {"snake": _action73, "vee": _action74, "column": _action75, "loop": _action76, "pincer": _action77, "turret": _action80, "sniper": _action81, "divers": _action82, "carrier": _action84, "special": _action85}

func spawnFormation(v_g = null, v_step = null):
	_invoke(_either(_lookup(FORMATIONS, v_step.get("kind")), FORMATIONS.get("snake")), [v_g, v_step])
	v_g.emit("wave", {"wave": v_g.wave, "kind": v_step.get("kind")})

var MOVES = _make_MOVES()
func _make_MOVES():
	var _action86 = func(v_g = null, v_e = null, v_dt = null):
		var v_T = v_e.get("bzT")
		var v_P = v_e.get("bz")
		if (_num(v_e.get("age")) < v_T):
			var v_q = clamp((v_e.get("age") / float(v_T)), 0, 1)
			var v_u = (1 - v_q)
			var _action87 = func(v_i = null):
				return ((((((v_u * v_u) * v_u) * _lookup(_lookup(v_P, 0), v_i)) + ((((3 * v_u) * v_u) * v_q) * _lookup(_lookup(v_P, 1), v_i))) + ((((3 * v_u) * v_q) * v_q) * _lookup(_lookup(v_P, 2), v_i))) + (((v_q * v_q) * v_q) * _lookup(_lookup(v_P, 3), v_i)))
			var v_at = _action87
			var v_nx = _invoke(v_at, [0])
			var v_ny = _invoke(v_at, [1])
			if ((v_dt > 0) and (_num(v_e.get("age")) > 0)):
				v_e.vx = ((v_nx - v_e.get("x")) / float(v_dt))
				v_e.vy = ((v_ny - v_e.get("y")) / float(v_dt))
			v_e.x = v_nx
			v_e.y = v_ny
		else:
			v_e.exiting = true
			v_e.x += (_either(v_e.get("vx"), 0) * v_dt)
			v_e.y += (_either(v_e.get("vy"), (-120)) * v_dt)
	var _action88 = func(v_g = null, v_e = null, v_dt = null):
		var v_a = v_e.get("age")
		if (v_a < 0):
			return
		if (v_a < _num(v_e.get("enterT"))):
			var v_q = wave_ease((v_a / float(v_e.get("enterT"))))
			v_e.x = (v_e.get("ox") + ((v_e.get("tx") - v_e.get("ox")) * v_q))
			v_e.y = (v_e.get("oy") + ((v_e.get("ty") - v_e.get("oy")) * v_q))
		else:
			if (v_a < (v_e.get("enterT") + v_e.get("holdT"))):
				var v_h = (v_a - v_e.get("enterT"))
				v_e.x = (v_e.get("tx") + (sin(((v_h * (0.7 if v_e.get("sway") else 1.3)) + v_e.get("tx"))) * _fallback(v_e.get("sway"), 8)))
				v_e.y = (v_e.get("ty") + (sin((v_h * 2.1)) * 4))
			else:
				v_e.exiting = true
				var v_k = ((v_a - v_e.get("enterT")) - v_e.get("holdT"))
				v_e.y -= ((60 + (v_k * 260)) * v_dt)
				v_e.x += ((_either(v_e.get("exitX"), 0) * (60 + (v_k * 200))) * v_dt)
	var _action89 = func(v_g = null, v_e = null, v_dt = null):
		v_e.y += (v_e.get("speed") * v_dt)
		if v_e.get("sway"):
			v_e.x = (v_e.get("ox") + (sin((v_e.get("age") * _either(v_e.get("swayF"), 2))) * v_e.get("sway")))
	var _action90 = func(v_g = null, v_e = null, v_dt = null):
		var v_a = v_e.get("age")
		if (v_a < 0):
			return
		if (v_a < _num(v_e.get("enterT"))):
			var v_q = wave_ease((v_a / float(v_e.get("enterT"))))
			v_e.x = (v_e.get("ox") + ((v_e.get("tx") - v_e.get("ox")) * v_q))
			v_e.y = (v_e.get("oy") + ((v_e.get("ty") - v_e.get("oy")) * v_q))
			return
		if (not v_e.get("diving")):
			if (v_a < (v_e.get("enterT") + v_e.get("hoverT"))):
				return
			if (not v_e.get("aimPoint")):
				v_e.aimPoint = {"x": v_g.player.get("x"), "y": v_g.player.get("y")}
				v_e.telegraph = 0.7
				v_g.sfx("lock")
			v_e.telegraph -= v_dt
			v_e.x += (sin((v_a * 40)) * 0.6)
			if (_num(v_e.get("telegraph")) <= 0):
				v_e.diving = true
				var v_d = max(1, _len((v_e.get("aimPoint").get("x") - v_e.get("x")), (v_e.get("aimPoint").get("y") - v_e.get("y"))))
				v_e.vx = (((v_e.get("aimPoint").get("x") - v_e.get("x")) / float(v_d)) * 140)
				v_e.vy = (((v_e.get("aimPoint").get("y") - v_e.get("y")) / float(v_d)) * 140)
				v_g.sfx("whoosh")
			return
		var v_sp = _either(_len(v_e.get("vx"), v_e.get("vy")), 1)
		var v_next = min(600, (v_sp + (1100 * v_dt)))
		v_e.vx *= (v_next / float(v_sp))
		v_e.vy *= (v_next / float(v_sp))
		v_e.x += (v_e.get("vx") * v_dt)
		v_e.y += (v_e.get("vy") * v_dt)
		v_e.trailCd = (_either(v_e.get("trailCd"), 0) - v_dt)
		if (v_e.trailCd <= 0):
			v_e.trailCd = 0.03
			v_g.fxSpark(v_e.get("x"), v_e.get("y"), v_g.stage.get("color"), 1, 0.4, atan2((-v_e.get("vy")), (-v_e.get("vx"))))
	var _action91 = func(v_g = null, v_e = null, v_dt = null):
		if (_num(v_e.get("y")) < 150):
			v_e.y += (max(40, ((150 - v_e.get("y")) * 1.8)) * v_dt)
		else:
			v_e.x += (((225 + (sin((v_e.get("age") * 0.45)) * 105)) - v_e.get("x")) * min(1, (v_dt * 2)))
	var _action92 = func(v_g = null, v_e = null, v_dt = null):
		v_e.y += (v_e.get("speed") * v_dt)
		v_e.x = clamp((v_e.get("ox") + ((sin((v_e.get("age") * 1.4)) * 95) * _either(v_e.get("side"), 1))), 25, 425)
	var _action93 = func(v_g = null, v_e = null, v_dt = null):
		v_e.y += (v_e.get("speed") * v_dt)
		v_e.x = clamp((v_e.get("ox") + (sin((v_e.get("age") * 2.3)) * 55)), 25, 425)
	var _action94 = func(v_g = null, v_e = null, v_dt = null):
		v_e.y += (v_e.get("speed") * v_dt)
		v_e.x = (v_e.get("ox") + (sin(v_e.get("age")) * 18))
	var _action95 = func(v_g = null, v_e = null, v_dt = null):
		v_e.y += ((v_e.get("speed") * 1.4) * v_dt)
	var _action96 = func(v_g = null, v_e = null, v_dt = null):
		v_e.y += (v_e.get("speed") * v_dt)
		if (_num(v_e.get("y")) > 155):
			v_e.y -= ((v_e.get("speed") * v_dt) * (1 if v_e.get("miniboss") else 0.85))
	return {"bezier": _action86, "hover": _action88, "fall": _action89, "diver": _action90, "sentinel": _action91, "curve": _action92, "zigzag": _action93, "drift": _action94, "dive": _action95, "sentry": _action96}

var FIRE = _make_FIRE()
func _make_FIRE():
	var _action97 = func():
		return 9
	var _action98 = func(v_g = null, v_e = null):
		shoot(v_g, v_e.get("x"), (v_e.get("y") + 8), aimAt(v_g, v_e.get("x"), v_e.get("y")), speedOf(v_g), {"kind": "small", "color": v_g.stage.get("color")})
	var _action99 = func(v_g = null, v_e = null):
		fan(v_g, v_e.get("x"), (v_e.get("y") + 10), dense(v_g, 3), (speedOf(v_g) + 15), 0.2, aimAt(v_g, v_e.get("x"), v_e.get("y")), {"kind": "rice", "color": ("#ffc184" if v_e.get("elite") else v_g.stage.get("color"))})
	var _action100 = func(v_g = null, v_e = null):
		shoot(v_g, v_e.get("x"), (v_e.get("y") + 8), ((PI / float(2)) + ((v_g.random() - 0.5) * 0.5)), 35, {"kind": "small", "color": "#ffffff", "gravity": 130, "life": 8})
	var _action101 = func(v_g = null, v_e = null):
		v_e.spin = (_either(v_e.get("spin"), 0) + (0.36 * _either(v_e.get("spinDir"), 1)))
		for v_k in [0, PI]:
			shoot(v_g, v_e.get("x"), v_e.get("y"), (v_e.get("spin") + v_k), (speedOf(v_g) * 0.8), {"kind": "rice", "color": "#ffe3a8"})
		if (((v_e.get("age") - v_e.get("enterT")) > 3.4) and (not v_e.get("ringed"))):
			v_e.ringed = true
			ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 14), (speedOf(v_g) * 0.7), v_e.get("spin"), {"kind": "orb", "color": v_g.stage.get("color")})
	var _action102 = func(v_g = null, v_e = null):
		var v_a = aimAt(v_g, v_e.get("x"), v_e.get("y"))
		laser(v_g, v_e.get("x"), v_e.get("y"), v_a, {"warn": 0.75, "active": 0.1, "width": 3, "harmless": true, "color": "#ff6b8a"})
		v_g.sfx("lock")
		var _action103 = func():
			if ((_num(v_e.get("hp")) <= 0) or (not _has(["wave", "boss"], v_g.phase))):
				return
			stack(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 5), v_a, 240, 28, {"kind": "needle", "color": "#ffd1dc"})
			v_g.fxBurst(v_e.get("x"), v_e.get("y"), "#ffd1dc", 20)
		v_g.later(0.75, _action103)
	var _action104 = func(v_g = null, v_e = null):
		ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 8), 130, (v_g.random() * TAU), {"kind": "small", "color": v_g.stage.get("color"), "stopAt": 0.45, "releaseAt": 1.1, "release": "aim", "releaseSpeed": speedOf(v_g)})
	var _action105 = func(v_g = null, v_e = null):
		v_e.volley = (_either(v_e.get("volley"), 0) + 1)
		var v_n = fmod(v_e.volley, 3)
		if (v_n == 1):
			for v_k in range(int(0), ceili(2), 1):
				var _action106 = func():
					if (_num(v_e.get("hp")) > 0):
						ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 16), (speedOf(v_g) * 0.85), ((v_k * 0.2) + v_e.get("age")), {"kind": "orb", "color": "#ffc184"})
				v_g.later((v_k * 0.22), _action106)
		else:
			if (v_n == 2):
				fan(v_g, v_e.get("x"), (v_e.get("y") + 14), dense(v_g, 5), (speedOf(v_g) + 40), 0.14, aimAt(v_g, v_e.get("x"), v_e.get("y")), {"kind": "knife", "color": "#ffffff"})
			else:
				shoot(v_g, v_e.get("x"), (v_e.get("y") + 14), aimAt(v_g, v_e.get("x"), v_e.get("y")), 70, {"kind": "big", "color": "#ffb27e", "split": {"near": 120, "count": dense(v_g, 10), "speed": 110, "kind": "small"}})
		return (1.7 if (v_n == 1) else 1.3)
	var _action107 = func(v_g = null, v_e = null):
		fan(v_g, v_e.get("x"), v_e.get("y"), 4, 130, 0.3, aimAt(v_g, v_e.get("x"), v_e.get("y")), {"kind": "bubble", "r": 6, "ricochet": 5, "color": v_g.stage.get("color")})
	var _action108 = func(v_g = null, v_e = null):
		shoot(v_g, v_e.get("x"), v_e.get("y"), aimAt(v_g, v_e.get("x"), v_e.get("y")), 58, {"kind": "big", "r": 17, "color": v_g.stage.get("color"), "split": {"near": 130, "at": 4, "count": dense(v_g, 9), "speed": 115, "kind": "crystal"}})
	return {"none": _action97, "aim": _action98, "aim3": _action99, "drop": _action100, "spiral": _action101, "sniper": _action102, "stopgo": _action104, "carrier": _action105, "ricochet": _action107, "embryo": _action108}

func stepEnemy(v_g = null, v_e = null, v_dt = null):
	if (_num(v_e.get("sleep")) > 0):
		v_e.sleep = max(0, (v_e.get("sleep") - v_dt))
		return
	if (_num(v_e.get("halt")) > 0):
		v_e.halt = max(0, (v_e.get("halt") - v_dt))
		return
	_invoke(_either(_lookup(MOVES, v_e.get("move")), MOVES.get("fall")), [v_g, v_e, v_dt])
	var v_live = _has(["wave", "boss"], v_g.phase)
	if (((v_e.get("special") == 3) and (_num(v_e.get("y")) > 35)) and v_live):
		v_e.teleportClock = (_either(v_e.get("teleportClock"), 0) + v_dt)
		if ((_num(v_e.get("teleportClock")) >= 2.3) and (not v_e.get("teleportTarget"))):
			v_e.teleportTarget = {"x": (55 + (v_g.random() * 340)), "y": (70 + (v_g.random() * min(260, (v_g.height * 0.35))))}
			v_g.effect("teleport", v_e.get("teleportTarget").merged({"radius": 32, "life": 0.75, "color": v_g.stage.get("color")}, true))
		if (_num(v_e.get("teleportClock")) >= 3):
			var _t109 = v_e.get("teleportTarget").get("x")
			v_e.x = _t109
			v_e.ox = _t109
			v_e.tx = _t109
			var _t110 = v_e.get("teleportTarget").get("y")
			v_e.y = _t110
			v_e.ty = _t110
			v_e.prevX = v_e.get("x")
			v_e.prevY = v_e.get("y")
			v_e.teleportClock = 0
			v_e.teleportTarget = null
			v_g.fxBurst(v_e.get("x"), v_e.get("y"), v_g.stage.get("color"), 40)
	if (((v_e.get("special") == 2) and (_num(v_e.get("y")) > 0)) and v_live):
		v_e.countdown -= v_dt
		if (_num(v_e.get("countdown")) <= 0):
			ring(v_g, v_e.get("x"), v_e.get("y"), 20, 145, 0, {"kind": "crystal"})
			v_e.countdown = 3
			v_g.shake(3)
			v_g.emit("curseBurst")
	if ((((v_e.get("miniboss") or (not v_live)) or (_num(v_e.get("age")) < 0)) or (_num(v_e.get("y")) < 30)) or (_num(v_e.get("y")) > (v_g.height * 0.62))):
		return
	v_e.fire -= v_dt
	if (_num(v_e.get("fire")) > 0):
		return
	var v_next = _invoke(_either(_lookup(FIRE, v_e.get("fireKind")), (FIRE.get("ricochet") if (v_e.get("special") == 4) else (FIRE.get("embryo") if (v_e.get("special") == 5) else FIRE.get("aim")))), [v_g, v_e])
	v_e.fire = (_fallback(_fallback(v_next, v_e.get("fireEvery")), 2.6) * (1 if (v_e.get("fireKind") == "spiral") else v_g.difficulty.get("interval")))

func enemyDeath(v_g = null, v_e = null):
	if ((v_e.get("elite") or v_e.get("miniboss")) or (v_e.get("kind") == "special")):
		return
	if (v_g.difficulty.get("id") == "abyss"):
		ring(v_g, v_e.get("x"), v_e.get("y"), 5, 85, (v_g.random() * TAU), {"kind": "small", "color": "#ffd1dc", "delay": 0.12})
	else:
		if ((v_g.difficulty.get("id") == "hard") and (v_g.random() < 0.35)):
			shoot(v_g, v_e.get("x"), v_e.get("y"), aimAt(v_g, v_e.get("x"), v_e.get("y")), 95, {"kind": "small", "color": "#ffd1dc", "delay": 0.12})

