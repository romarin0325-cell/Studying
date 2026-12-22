extends "res://sim/rules.gd"
## Astral Bloom · danmaku rules. GDScript port from 9f748e4a.

var BULLET_KINDS = {"orb": {"r": 5.5, "size": 15}, "small": {"r": 3.6, "size": 10}, "rice": {"r": 3.8, "size": 15, "long": true}, "knife": {"r": 4, "size": 20, "long": true}, "needle": {"r": 2.8, "size": 18, "long": true}, "star": {"r": 5, "size": 17, "spin": 5}, "heart": {"r": 5.5, "size": 17}, "petal": {"r": 4.6, "size": 16, "long": true}, "big": {"r": 12, "size": 34}, "crystal": {"r": 5, "size": 17, "long": true}, "bubble": {"r": 7, "size": 20}, "flame": {"r": 5.5, "size": 18, "long": true}, "coin": {"r": 5, "size": 15, "spin": 7}, "giant": {"r": 22, "size": 58}, "sword": {"r": 9, "size": 72, "long": true}}
func aimAt(v_g = null, v_x = null, v_y = null, v_target = null):
	if v_target == null: v_target = v_g.player
	return atan2((v_target.get("y") - v_y), (v_target.get("x") - v_x))

func dense(v_g = null, v_count = null):
	var v_factor = _fallback(_lookup({"easy": 0.72, "normal": 1, "hard": 1.18, "abyss": 1.32}, v_g.difficulty.get("id")), 1)
	return max(1, floori((v_count * v_factor) + 0.5))

func cadence(v_g = null, v_seconds = null):
	return (v_seconds * v_g.difficulty.get("interval"))

func shoot(v_g = null, v_x = null, v_y = null, v_angle = null, v_speed = null, v_o = {}):
	var v_kind = (v_o.get("kind") if _lookup(BULLET_KINDS, v_o.get("kind")) else "orb")
	var v_scale = v_g.enemyProjectileSpeedScale()
	var v_b = {"x": v_x, "y": v_y, "vx": ((cos(v_angle) * v_speed) * v_scale), "vy": ((sin(v_angle) * v_speed) * v_scale), "angle": v_angle, "r": _lookup(BULLET_KINDS, v_kind).get("r"), "age": 0, "color": _either(v_o.get("color"), v_g.stage.get("color"))}.merged(v_o, true).merged({"kind": v_kind, "speedScale": v_scale}, true)
	if v_o.get("accel"):
		v_b.min = (_fallback(v_o.get("min"), 0) * v_scale)
		v_b.max = (_fallback(v_o.get("max"), 900) * v_scale)
		v_b.accel = (v_o.get("accel") * v_scale)
	if v_o.get("gravity"):
		v_b.gravity = (v_o.get("gravity") * v_scale)
	if v_o.get("fall"):
		v_b.fall = (v_o.get("fall") * v_scale)
	if (v_g.bullets.size() < _num(LIMITS.get("bullets"))):
		# The common ballistic path skips optional behavior lookups.
		v_b._plain = not (v_o.get("delay") or v_o.has("stopAt") or v_o.get("turn") or v_o.get("accel") or v_o.get("gravity") or v_o.get("airDrag") or v_o.get("attract") or v_o.get("wave") or v_o.get("ricochet") or v_o.get("emit") or v_o.get("split"))
		v_g.bullets.append(v_b)
	return v_b

func ring(v_g = null, v_x = null, v_y = null, v_count = null, v_speed = null, v_rotation = 0, v_o = {}):
	for v_i in range(int(0), ceili(v_count), 1):
		var v_a = (v_rotation + ((v_i * TAU) / float(v_count)))
		if ((v_o.get("gapAngle") != null) and (abs(atan2(sin((v_a - v_o.get("gapAngle"))), cos((v_a - v_o.get("gapAngle"))))) < _fallback(v_o.get("gapWidth"), 0.3))):
			continue
		shoot(v_g, v_x, v_y, v_a, v_speed, v_o)

func fan(v_g = null, v_x = null, v_y = null, v_count = null, v_speed = null, v_spread = null, v_aim = null, v_o = {}):
	if v_aim == null: v_aim = (PI / float(2))
	for v_i in range(int(0), ceili(v_count), 1):
		shoot(v_g, v_x, v_y, (v_aim + ((v_i - ((v_count - 1) / float(2))) * v_spread)), v_speed, v_o)

func stack(v_g = null, v_x = null, v_y = null, v_count = null, v_angle = null, v_base = null, v_step = null, v_o = {}):
	for v_i in range(int(0), ceili(v_count), 1):
		shoot(v_g, v_x, v_y, v_angle, (v_base + (v_i * v_step)), v_o)

func laser(v_g = null, v_x = null, v_y = null, v_angle = null, v_o = {}):
	var v_l = {"x": v_x, "y": v_y, "angle": v_angle, "length": _fallback(v_o.get("length"), 1500), "width": _fallback(v_o.get("width"), 18), "warn": _fallback(v_o.get("warn"), 0.85), "active": _fallback(v_o.get("active"), 1), "rot": _fallback(v_o.get("rot"), 0), "warnRot": _fallback(v_o.get("warnRot"), 0), "follow": _either(v_o.get("follow"), null), "offsetX": _fallback(v_o.get("offsetX"), 0), "offsetY": _fallback(v_o.get("offsetY"), 0), "color": _either(v_o.get("color"), v_g.stage.get("color")), "age": 0, "source": _either(v_o.get("source"), "pattern"), "harmless": (not (not v_o.get("harmless")))}
	if (v_g.lasers.size() < 24):
		v_g.lasers.append(v_l)
	if (v_l.get("follow") and v_l.get("follow").get("move")):
		v_l.get("follow").move = null
	return v_l

func zone(v_g = null, v_x = null, v_y = null, v_radius = null, v_o = {}):
	var v_h = {"kind": "circle", "x": v_x, "y": v_y, "radius": v_radius, "age": 0, "warn": _fallback(v_o.get("warn"), 1.1), "activeDuration": _fallback(v_o.get("active"), 0.22), "style": _either(v_o.get("style"), "blast"), "color": _either(v_o.get("color"), "#ff5470"), "life": ((_fallback(v_o.get("warn"), 1.1) + _fallback(v_o.get("active"), 0.22)) + 0.45), "hit": false, "source": _either(v_o.get("source"), "pattern"), "onHit": v_o.get("onHit"), "shards": v_o.get("shards")}
	if (v_g.hazards.size() < 14):
		v_g.hazards.append(v_h)
	return v_h

func column(v_g = null, v_x = null, v_width = null, v_o = {}):
	var v_h = {"kind": "line", "axis": "vertical", "x": v_x, "width": v_width, "age": 0, "warn": _fallback(v_o.get("warn"), 1.2), "activeDuration": _fallback(v_o.get("active"), 0.55), "life": ((_fallback(v_o.get("warn"), 1.2) + _fallback(v_o.get("active"), 0.55)) + 0.3), "color": _either(v_o.get("color"), "#ff5470"), "source": _either(v_o.get("source"), "pattern"), "style": _either(v_o.get("style"), "beam")}
	if (v_g.hazards.size() < 14):
		v_g.hazards.append(v_h)
	return v_h

func row(v_g = null, v_y = null, v_width = null, v_o = {}):
	var v_h = column(v_g, v_y, v_width, v_o)
	v_h.axis = "horizontal"
	return v_h

func cell(v_g = null, v_x = null, v_y = null, v_w = null, v_h = null, v_o = {}):
	var v_z = {"kind": "rect", "x": v_x, "y": v_y, "w": v_w, "h": v_h, "age": 0, "warn": _fallback(v_o.get("warn"), 1), "activeDuration": _fallback(v_o.get("active"), 0.35), "life": ((_fallback(v_o.get("warn"), 1) + _fallback(v_o.get("active"), 0.35)) + 0.3), "color": _either(v_o.get("color"), "#ffe19a"), "source": _either(v_o.get("source"), "pattern"), "style": _either(v_o.get("style"), "pillar")}
	if (v_g.hazards.size() < 14):
		v_g.hazards.append(v_z)
	return v_z

func every(v_state = null, v_key = null, v_t = null, v_interval = null, v_fn = null, v_offset = 0):
	var v_next = _fallback(_lookup(v_state, v_key), v_offset)
	if ((v_t + 1e-9) < v_next):
		return false
	v_state[v_key] = (v_next + v_interval)
	_invoke(v_fn, [floori((v_next / float(v_interval)) + 0.5)])
	return true

func stepBullet(v_g = null, v_b = null, v_dt = null):
	v_b.age += v_dt
	if (v_b.get("delay") and (_num(v_b.get("age")) < _num(v_b.get("delay")))):
		return false
	if ((v_b.get("stopAt") != null) and (not v_b.get("released"))):
		if ((_num(v_b.get("age")) >= _num(v_b.get("stopAt"))) and (_num(v_b.get("age")) < _num(v_b.get("releaseAt")))):
			v_b.stopped = true
			return (not (_num(v_b.get("age")) < _num(v_b.get("armAt"))))
		if (_num(v_b.get("age")) >= _num(v_b.get("releaseAt"))):
			v_b.released = true
			v_b.stopped = false
			var v_speed = (_fallback(v_b.get("releaseSpeed"), _len(v_b.get("vx"), v_b.get("vy"))) * (v_b.get("speedScale") if v_b.get("releaseSpeed") else 1))
			var v_angle = atan2(v_b.get("vy"), v_b.get("vx"))
			if (is_same(v_b.get("release"), "aim")):
				v_angle = (aimAt(v_g, v_b.get("x"), v_b.get("y")) + _either(v_b.get("releaseSpread"), 0))
			else:
				if (is_same(v_b.get("release"), "reverse")):
					v_angle += PI
				else:
					if (typeof(v_b.get("release")) in [TYPE_FLOAT,TYPE_INT]):
						v_angle = v_b.get("release")
			v_b.vx = (cos(v_angle) * v_speed)
			v_b.vy = (sin(v_angle) * v_speed)
			if v_b.get("onRelease"):
				_invoke(v_b.get("onRelease"), [v_g, v_b])
	if v_b.get("turn"):
		var v_a = (v_b.get("turn") * v_dt)
		var v_c = cos(v_a)
		var v_s = sin(v_a)
		var v_vx = v_b.get("vx")
		v_b.vx = ((v_vx * v_c) - (v_b.get("vy") * v_s))
		v_b.vy = ((v_vx * v_s) + (v_b.get("vy") * v_c))
	if v_b.get("accel"):
		if ((not v_b.get("vx")) and (not v_b.get("vy"))):
			var v_a = _fallback(v_b.get("angle"), (PI / float(2)))
			v_b.vx = cos(v_a)
			v_b.vy = sin(v_a)
		var v_speed = _either(_len(v_b.get("vx"), v_b.get("vy")), 1)
		var v_next = clamp((v_speed + (v_b.get("accel") * v_dt)), v_b.get("min"), v_b.get("max"))
		v_b.vx *= (v_next / float(v_speed))
		v_b.vy *= (v_next / float(v_speed))
	if v_b.get("gravity"):
		v_b.vy += (v_b.get("gravity") * v_dt)
		if ((v_b.get("fall") != null) and (_num(v_b.get("vy")) > _num(v_b.get("fall")))):
			v_b.vy = v_b.get("fall")
	if v_b.get("airDrag"):
		v_b.vx *= exp(((-v_b.get("airDrag")) * v_dt))
	if v_b.get("attract"):
		var v_p = _either(v_b.get("attract").get("follow"), v_b.get("attract"))
		var v_dx = (v_p.get("x") - v_b.get("x"))
		var v_dy = (v_p.get("y") - v_b.get("y"))
		var v_d = max(30, _len(v_dx, v_dy))
		v_b.vx += (((v_dx / float(v_d)) * v_b.get("attract").get("force")) * v_dt)
		v_b.vy += (((v_dy / float(v_d)) * v_b.get("attract").get("force")) * v_dt)
		if ((v_d < 34) and (_num(v_b.get("age")) > 0.6)):
			v_b.dead = true
	var v_aura = v_g.passive.get("aura")
	var v_calm = ((((v_aura > 0) and (abs((v_b.get("y") - v_g.player.get("y"))) < v_aura)) and (abs((v_b.get("x") - v_g.player.get("x"))) < v_aura)) and (_len((v_b.get("x") - v_g.player.get("x")), (v_b.get("y") - v_g.player.get("y"))) < v_aura))
	var v_slow = (0 if (_num(v_g.timeStop) > 0) else (0.35 if (_num(v_g.frostTime) > 0) else (0.55 if v_calm else 1)))
	v_b.x += ((v_b.get("vx") * v_dt) * v_slow)
	v_b.y += ((v_b.get("vy") * v_dt) * v_slow)
	if v_b.get("wave"):
		v_b.x += (((cos((v_b.get("age") * v_b.get("wave").get("freq"))) * v_b.get("wave").get("amp")) * v_dt) * v_slow)
	if (v_b.get("ricochet") and (_num(v_b.get("age")) < _num(v_b.get("ricochet")))):
		if (((_num(v_b.get("x")) < _num(v_b.get("r"))) and (_num(v_b.get("vx")) < 0)) or ((_num(v_b.get("x")) > (450 - v_b.get("r"))) and (_num(v_b.get("vx")) > 0))):
			v_b.vx = (-v_b.get("vx"))
			v_b.x = clamp(v_b.get("x"), v_b.get("r"), (450 - v_b.get("r")))
			v_g.fxSpark(v_b.get("x"), v_b.get("y"), v_b.get("color"), 3)
		if (((_num(v_b.get("y")) < _num(v_b.get("r"))) and (_num(v_b.get("vy")) < 0)) or ((_num(v_b.get("y")) > (v_g.height - v_b.get("r"))) and (_num(v_b.get("vy")) > 0))):
			v_b.vy = (-v_b.get("vy"))
			v_b.y = clamp(v_b.get("y"), v_b.get("r"), (v_g.height - v_b.get("r")))
			v_g.fxSpark(v_b.get("x"), v_b.get("y"), v_b.get("color"), 3)
	if (v_b.get("emit") and (_num(v_b.get("age")) >= _fallback(v_b.get("emitNext"), v_b.get("emit").get("every")))):
		v_b.emitNext = (v_b.get("age") + v_b.get("emit").get("every"))
		_invoke(v_b.get("emit").get("fn"), [v_g, v_b])
	if (v_b.get("split") and ((_num(v_b.get("age")) >= _fallback(v_b.get("split").get("at"), 99)) or (v_b.get("split").get("near") and (_len((v_b.get("x") - v_g.player.get("x")), (v_b.get("y") - v_g.player.get("y"))) < _num(v_b.get("split").get("near")))))):
		var v_s = v_b.get("split")
		v_b.dead = true
		v_b.split = null
		ring(v_g, v_b.get("x"), v_b.get("y"), _fallback(v_s.get("count"), 9), _fallback(v_s.get("speed"), 120), _fallback(v_s.get("rotation"), (aimAt(v_g, v_b.get("x"), v_b.get("y")) if v_s.get("aim") else (PI / float(2)))), {"kind": _either(v_s.get("kind"), "small"), "color": _either(v_s.get("color"), v_b.get("color"))}.merged(_either(v_s.get("extra"), {}), true))
		v_g.fxBurst(v_b.get("x"), v_b.get("y"), v_b.get("color"), 26)
	return true

func laserHitWidth(v_l = null):
	if (not ((_num(v_l.get("age")) > _num(v_l.get("warn"))) and (_num(v_l.get("age")) < (v_l.get("warn") + v_l.get("active"))))):
		return 0
	var v_left = ((v_l.get("warn") + v_l.get("active")) - v_l.get("age"))
	return (v_l.get("width") * min(1, (v_left / float(0.15))))

func laserSegment(v_l = null):
	var v_x = ((v_l.get("follow").get("x") + v_l.get("offsetX")) if v_l.get("follow") else v_l.get("x"))
	var v_y = ((v_l.get("follow").get("y") + v_l.get("offsetY")) if v_l.get("follow") else v_l.get("y"))
	return {"x": v_x, "y": v_y, "tx": (v_x + (cos(v_l.get("angle")) * v_l.get("length"))), "ty": (v_y + (sin(v_l.get("angle")) * v_l.get("length")))}

func pointSegmentDistance(v_px = null, v_py = null, v_s = null):
	var v_dx = (v_s.get("tx") - v_s.get("x"))
	var v_dy = (v_s.get("ty") - v_s.get("y"))
	var v_q = clamp(((((v_px - v_s.get("x")) * v_dx) + ((v_py - v_s.get("y")) * v_dy)) / float(_either(((v_dx * v_dx) + (v_dy * v_dy)), 1))), 0, 1)
	return _len((v_px - (v_s.get("x") + (v_dx * v_q))), (v_py - (v_s.get("y") + (v_dy * v_q))))

func stepLaser(v_g = null, v_l = null, v_dt = null):
	v_l.age += v_dt
	var v_active = ((_num(v_l.get("age")) > _num(v_l.get("warn"))) and (_num(v_l.get("age")) < (v_l.get("warn") + v_l.get("active"))))
	v_l.angle += (((v_l.get("rot") if v_active else (v_l.get("warnRot") if (_num(v_l.get("age")) <= _num(v_l.get("warn"))) else 0)) * v_dt) * (0 if (_num(v_g.timeStop) > 0) else 1))
	if (v_active and (not v_l.get("fired"))):
		v_l.fired = true
		v_g.emit("laserFire")
	return v_active

