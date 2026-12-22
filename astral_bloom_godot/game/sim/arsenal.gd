extends "res://sim/danmaku.gd"
## Astral Bloom · arsenal rules. GDScript port from 9f748e4a.

var WEAPON_COEF = catalog.WEAPON_COEF
var C = WEAPON_COEF
func weaponDamageBase(v_g = null):
	var v_boost = (1.75 if ((((v_g.kit == 2) and v_g.usesHeroBomb) and (_num(v_g.bombTime) > 0)) and (v_g.bombKind == "hero")) else 1)
	return (((10 + (v_g.power * 2.5)) * v_boost) * (1.1 if (v_g.kit == 2) else 1))

func live(v_g = null):
	return _has(["wave", "boss"], v_g.phase)

func near(v_g = null, v_x = null, v_y = null, v_radius = null, v_fn = null):
	for v_e in ([] + v_g.enemies):
		if (((_num(v_e.get("hp")) > 0) and (_len((v_e.get("x") - v_x), (v_e.get("y") - v_y)) < (v_radius + v_e.get("r")))) and (not (v_e.get("boss") and (v_g.phase != "boss")))):
			_invoke(v_fn, [v_e])

func cutBullets(v_g = null, v_x = null, v_y = null, v_radius = null, v_color = "#ffffff"):
	var v_n = 0
	for v_b in v_g.bullets:
		if (((v_b.get("dead") or (abs((v_b.get("x") - v_x)) > v_radius)) or (abs((v_b.get("y") - v_y)) > v_radius)) or (_len((v_b.get("x") - v_x), (v_b.get("y") - v_y)) > v_radius)):
			continue
		v_b.dead = true
		v_n += 1
		v_g.turnToStar(v_b, _either(v_b.get("color"), v_color), ((v_g.fxRandom() - 0.5) * 50), ((-30) - (v_g.fxRandom() * 40)))
	if v_n:
		v_g.stats.cancelled += v_n
		v_g.emit("cancel", {"count": v_n})
	return v_n

func strongest(v_g = null):
	var _action1 = func(v_a = null, v_b = null):
		return _either(((3 if v_b.get("boss") else (2 if v_b.get("miniboss") else (1 if v_b.get("elite") else 0))) - (3 if v_a.get("boss") else (2 if v_a.get("miniboss") else (1 if v_a.get("elite") else 0)))), (v_b.get("hp") - v_a.get("hp")))
	var _action2 = func(v_e = null):
		return (((_num(v_e.get("hp")) > 0) and (not (v_e.get("boss") and (v_g.phase != "boss")))) and (_num(v_e.get("y")) > (-20)))
	return _sort(v_g.enemies.filter(_action2), _action1)

var MELEE = {"back": 20, "half": 0.84, "reach": 180, "turn": 0.09, "hit": 0.05, "rest": [0.27, 0.27, 0.8], "force": [1, 1, 3], "cover": 0.42, "toss": 0.3, "quick": 0.04}
func meleeReach(v_g = null):
	return (MELEE.get("reach") + (v_g.power * 5))

func inMeleeArc(v_g = null, v_e = null, v_reach = null):
	if v_reach == null: v_reach = meleeReach(v_g)
	var v_p = v_g.player
	var v_dx = abs((v_e.get("x") - v_p.get("x")))
	var v_up = ((v_p.get("y") + MELEE.get("back")) - v_e.get("y"))
	var v_side = sin(MELEE.get("half"))
	var v_ahead = cos(MELEE.get("half"))
	if ((v_up > 0) and ((v_dx * v_ahead) <= (v_up * v_side))):
		return (_len(v_dx, v_up) < (v_reach + v_e.get("r")))
	var v_along = clamp(((v_dx * v_side) + (v_up * v_ahead)), 0, v_reach)
	return (_len((v_dx - (v_along * v_side)), (v_up - (v_along * v_ahead))) < _num(v_e.get("r")))

func meleeTarget(v_g = null, v_e = null, v_reach = null):
	return (((((((((_num(v_e.get("hp")) > 0) and (not (_num(v_e.get("age")) < 0))) and (not (_num(v_e.get("spawnInvincible")) > 0))) and (not (_num(v_e.get("invuln")) > 0))) and (not (v_e.get("boss") and (v_g.phase != "boss")))) and (_num(v_e.get("y")) > (-v_e.get("r")))) and (_num(v_e.get("x")) > (-v_e.get("r")))) and (_num(v_e.get("x")) < (450 + v_e.get("r")))) and inMeleeArc(v_g, v_e, v_reach))

func meleeSwing(v_g = null, v_p = null, v_amount = null, v_beat = null, v_shadow = false):
	var v_heavy = (v_beat == 2)
	var v_reach = meleeReach(v_g)
	v_g.effect("slash", {"x": v_p.get("x"), "y": v_p.get("y"), "follow": v_p, "radius": v_reach, "life": (0.36 if (v_heavy or v_shadow) else 0.24), "beat": v_beat, "shadow": v_shadow, "color": v_g.hero.get("color")})
	var _action3 = func():
		if (not live(v_g)):
			return
		var _action4 = func(v_e = null):
			return meleeTarget(v_g, v_e, v_reach)
		var v_hit = v_g.enemies.filter(_action4)
		var v_cut = 0
		for _t5 in _pairs(v_hit):
			var _t6 = _t5
			var v_i = _lookup(_t6, 0)
			var v_e = _lookup(_t6, 1)
			if (v_i < 10):
				v_g.effect("wound", {"x": v_e.get("x"), "y": v_e.get("y"), "follow": v_e, "radius": (clamp(v_e.get("r"), 24, 46) * (2.1 if v_heavy else 1.5)), "delay": 0, "life": (0.42 if v_heavy else 0.28), "angle": (atan2((v_e.get("x") - v_p.get("x")), (v_p.get("y") - v_e.get("y"))) + ((-0.6) if fmod(v_beat, 2) else 0.6)), "deep": v_heavy, "shadow": v_shadow, "color": "#d9c4ff"})
			v_g.damage(v_e, v_amount, v_e.get("x"), v_e.get("y"), "attack", {"heavy": _either(v_heavy, v_shadow), "spark": ("#d58cff" if v_shadow else "#e8dcff"), "push": (3 if v_heavy else 1)})
		for v_b in v_g.bullets:
			if ((not v_b.get("dead")) and inMeleeArc(v_g, v_b, v_reach)):
				v_b.dead = true
				v_cut += 1
				v_g.turnToStar(v_b, "#cdb5ff", ((v_g.fxRandom() - 0.5) * 60), (-40))
		if v_cut:
			v_g.stats.cancelled += v_cut
			v_g.emit("cancel", {"count": v_cut})
			if v_heavy:
				v_g.ws.step = min(5, (_either(v_g.ws.get("step"), 0) + 1))
				v_g.ws.stepTime = 1.6
		if v_hit.size():
			v_g.hitStop((0.045 if v_heavy else 0.015))
			v_g.shake((3.5 if v_heavy else 1.2))
	v_g.later(MELEE.get("hit"), _action3)
	v_g.sfx("slash", {"heavy": v_heavy})

func bladeWork(v_g = null, v_p = null, v_ws = null, v_dt = null):
	v_ws.rest = max(0, (_either(v_ws.get("rest"), 0) - v_dt))
	v_ws.beatTime = max(0, (_either(v_ws.get("beatTime"), 0) - v_dt))
	var _action7 = func(v_e = null):
		return meleeTarget(v_g, v_e)
	if ((not live(v_g)) or (not v_g.enemies.any(_action7))):
		return false
	if (_num(v_ws.get("rest")) > 0):
		return true
	var v_steps = _either(v_ws.get("step"), 0)
	var v_pace = (1 - (v_steps * MELEE.get("quick")))
	var v_beat = (v_ws.get("beat") if (_num(v_ws.get("beatTime")) > 0) else 0)
	var v_d = weaponDamageBase(v_g)
	v_ws.rest = (_lookup(MELEE.get("rest"), v_beat) * v_pace)
	v_ws.beat = fmod((v_beat + 1), 3)
	v_ws.beatTime = (v_ws.get("rest") + 0.5)
	meleeSwing(v_g, v_p, ((v_d * C.get("melee")) * _lookup(MELEE.get("force"), v_beat)), v_beat)
	if ((v_beat == 2) and (v_steps >= 5)):
		var _action8 = func():
			var _action9 = func(v_e = null):
				return meleeTarget(v_g, v_e)
			if (live(v_g) and v_g.enemies.any(_action9)):
				meleeSwing(v_g, v_p, (v_d * C.get("meleeShadow")), 1, true)
		v_g.later((MELEE.get("cover") * v_pace), _action8)
	v_p.recoil = 1
	return true

var WEAPONS = _make_WEAPONS()
func _make_WEAPONS():
	var _action10 = func(v_g = null, v_p = null, v_d = null, v_ws = null):
		var v_n = (2 + floori((v_g.power / float(2))))
		v_p.fire = 0.2
		v_ws.n = (_either(v_ws.get("n"), 0) + 1)
		for v_i in range(int(0), ceili(v_n), 1):
			var v_side = (1 if fmod(v_i, 2) else (-1))
			var v_k = floori((v_i / float(2)))
			var v_a = (v_side * ((1.85 + (v_k * 0.38)) + (fmod(v_ws.get("n"), 3) * 0.05)))
			var v_s = (300 + (v_k * 40))
			v_g.shot(v_a, (v_d * C.get("homing")), "star", {"x": (v_p.get("x") + (v_side * 10)), "y": (v_p.get("y") - 4), "vx": (sin(v_a) * v_s), "vy": ((-cos(v_a)) * v_s), "homing": true, "launch": 0.2, "speed": 720, "turnRate": 7.5, "r": 7, "trail": "#bdf6ff", "life": 2.6})
	var _action11 = func(v_g = null, v_p = null, v_d = null, v_ws = null):
		v_p.fire = 0.075
		var v_width = (13 + (v_g.power * 3))
		v_ws.beam = {"on": 0.12, "width": v_width, "heat": max(0, (_either(_lookup(v_ws.get("beam"), "heat"), 0) - 0.1)), "top": (-20)}
		var v_beam = v_ws.beam
		for v_e in v_g.enemies:
			if ((((_num(v_e.get("hp")) <= 0) or (_num(v_e.get("y")) >= _num(v_p.get("y")))) or (abs((v_e.get("x") - v_p.get("x"))) >= (v_e.get("r") + (v_width / float(2))))) or (v_e.get("boss") and (v_g.phase != "boss"))):
				continue
			if ((v_e.get("lastLaserHit") == null) or ((v_g.totalTime - v_e.get("lastLaserHit")) > 0.15)):
				v_e.lock = 0
			v_e.lastLaserHit = v_g.totalTime
			v_e.lock = min(3.25, (_either(v_e.get("lock"), 0) + 0.075))
			var v_heat = min(0.65, (v_e.get("lock") * 0.2))
			v_beam.heat = max(v_beam.get("heat"), (v_heat / float(0.65)))
			v_g.damage(v_e, ((v_d * C.get("laser")) * (1 + v_heat)), (v_e.get("x") + ((v_g.fxRandom() - 0.5) * v_e.get("r"))), (v_e.get("y") + (v_e.get("r") * 0.4)), "attack", {"spark": ("#ffffff" if (v_heat > 0.6) else "#ffe9a0"), "push": 0.35})
			if (((_num(v_e.get("lock")) >= 3.25) and (_either(v_e.get("flareAt"), 0) <= _num(v_g.totalTime))) and (_num(v_e.get("hp")) > 0)):
				v_e.flareAt = (v_g.totalTime + 1.1)
				var v_x = v_e.get("x")
				var v_y = v_e.get("y")
				v_g.effect("flare", {"x": v_x, "y": v_y, "radius": 74, "life": 0.4, "color": "#fff1b0"})
				v_g.shake(3)
				v_g.sfx("flare")
				var _action12 = func(v_o = null):
					return v_g.damage(v_o, (v_d * C.get("laserFlare")), v_o.get("x"), v_o.get("y"), "attack", {"heavy": (is_same(v_o, v_e)), "spark": "#fff1b0"})
				near(v_g, v_x, v_y, 74, _action12)
		return "quiet"
	var _action13 = func(v_g = null, v_p = null, v_d = null, v_ws = null):
		var v_st = _either(v_ws.get("step"), 0)
		v_p.fire = (0.1 * (1 - (v_st * 0.07)))
		v_ws.vol = (_either(v_ws.get("vol"), 0) + 1)
		for v_x in [(-9), 9]:
			v_g.shot(0, (v_d * C.get("dagger")), "dagger", {"x": (v_p.get("x") + v_x), "vx": 0, "vy": (-1000), "pierce": true, "r": 8, "trail": ("#e4d2ff" if (v_st >= 5) else null)})
		if (fmod(v_ws.get("vol"), 5) == 0):
			for v_i in [(-2), (-1), 1, 2]:
				v_g.shot((v_i * 0.15), (v_d * C.get("crescent")), "crescent", {"speed": 900, "pierce": true, "r": 9})
		if (v_st >= 5):
			for v_s in [(-1), 1]:
				v_g.shot((v_s * 0.2), (v_d * C.get("flurry")), "shadowknife", {"x": (v_p.get("x") + (v_s * 30)), "y": (v_p.get("y") + 14), "speed": 980, "pierce": true, "r": 8})
	var _action14 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = MELEE.get("toss")
		v_g.shot(0, (v_d * C.get("moon")), "moon", {"vx": 0, "vy": (-620), "r": 15})
	var _action15 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.15
		for v_i in range(int((-1)), floori(1) + 1, 1):
			v_g.shot((v_i * 0.22), (v_d * (C.get("spreadSide") if v_i else C.get("spreadMid"))), "fire", {"r": 9, "speed": 320, "accel": 2600, "maxSpeed": 1150})
		if (_num(v_g.power) >= 3):
			for v_s in [(-1), 1]:
				v_g.shot((v_s * 0.62), (v_d * C.get("wing")), "wing", {"x": (v_p.get("x") + (v_s * 18)), "r": 7, "speed": 520, "curve": ((-v_s) * 2.3), "accel": 900, "maxSpeed": 900, "life": 1.4})
	var _action16 = func(v_g = null, v_p = null, v_d = null, v_ws = null):
		v_p.fire = 0.5
		v_g.effect("windup", {"x": v_p.get("x"), "y": (v_p.get("y") - 30), "radius": 34, "life": 0.14, "color": "#ffb27e", "follow": v_p})
		var _action17 = func():
			if (not live(v_g)):
				return
			var v_q = v_g.player
			var _action18 = func(v_g2 = null, v_s = null, v_e = null):
				_invoke(v_g2.get("effect"), ["scar", {"x": v_e.get("x"), "y": v_e.get("y"), "life": 0.42, "color": "#ff8a4a", "follow": v_e}])
				var _action19 = func():
					var v_x = (v_e.get("x") if (_num(v_e.get("hp")) > 0) else v_s.get("x"))
					var v_y = (v_e.get("y") if (_num(v_e.get("hp")) > 0) else v_s.get("y"))
					_invoke(v_g2.get("fxExplosion"), [v_x, v_y, 72, "#ff9a55"])
					_invoke(v_g2.get("shake"), [2])
					var _action20 = func(v_o = null):
						return _invoke(v_g2.get("damage"), [v_o, (v_d * C.get("scar")), v_o.get("x"), v_o.get("y"), "attack", {"spark": "#ffd0a0"}])
					near(v_g2, v_x, v_y, 60, _action20)
					_invoke(v_g2.get("sfx"), ["boom", {"small": true}])
				_invoke(v_g2.get("later"), [0.35, _action19])
			v_g.shot(0, (v_d * C.get("lance")), "lance", {"x": v_q.get("x"), "y": (v_q.get("y") - 34), "vx": 0, "vy": (-1150), "pierce": true, "r": 21, "heavy": true, "spark": "#ffb27e", "onHit": _action18})
			v_q.recoil = 1.8
			v_g.shake(1.5)
			v_g.emit("shot", {"weapon": "lance", "heavy": true})
		v_g.later(0.12, _action17)
		return "quiet"
	var _action21 = func(v_g = null, v_p = null, v_d = null):
		var v_target = v_g.nearest(v_p.get("x"), (v_p.get("y") - 70), 560)
		if (not (v_target != null)):
			v_p.fire = 0.05
			v_p.recoil = 0
			return false
		v_p.fire = 0.26
		v_g.fxBeam((v_target.get("x") + ((v_g.fxRandom() - 0.5) * 60)), (-20), v_target.get("x"), v_target.get("y"), "#f2feff", 11, 0.2, "bolt")
		v_g.fxBeam(v_p.get("x"), (v_p.get("y") - 20), v_target.get("x"), v_target.get("y"), "#bff4ff", 3, 0.12, "bolt")
		v_g.damage(v_target, (v_d * C.get("chainFirst")), v_target.get("x"), v_target.get("y"), "attack", {"spark": "#e8fdff", "push": 1.6})
		var v_hops = (2 + floori((v_g.power / float(2))))
		var v_hit = [v_target].duplicate()
		var v_chainMemo = {"from": v_target, "broken": false}
		for v_i in range(int(1), floori(v_hops) + 1, 1):
			var _action22 = func():
				if (v_chainMemo.get("broken") or (not live(v_g))):
					return
				var v_next = null
				var v_best = 220
				for v_enemy in v_g.enemies:
					if (((_num(v_enemy.get("hp")) <= 0) or _has(v_hit, v_enemy)) or (v_enemy.get("boss") and (v_g.phase != "boss"))):
						continue
					var v_distance = _len((v_enemy.get("x") - v_chainMemo.get("from").get("x")), (v_enemy.get("y") - v_chainMemo.get("from").get("y")))
					if (v_distance < v_best):
						v_best = v_distance
						v_next = v_enemy
				if (not v_next):
					v_chainMemo.broken = true
					return
				v_g.fxBeam(v_chainMemo.get("from").get("x"), v_chainMemo.get("from").get("y"), v_next.get("x"), v_next.get("y"), "#bff4ff", 6, 0.16, "bolt")
				v_g.damage(v_next, (v_d * C.get("chainHop")), v_next.get("x"), v_next.get("y"), "attack", {"spark": "#d3faff"})
				_put(v_hit, v_next)
				v_chainMemo.from = v_next
				v_g.sfx("zap")
			v_g.later((0.055 * v_i), _action22)
	var _action23 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.2
		for v_i in range(int((-1)), floori(1) + 1, 1):
			var v_bud = v_g.shot((v_i * 0.16), (v_d * C.get("bud")), "bud", {"r": 10, "speed": 560, "life": 1.2})
			if (not v_bud):
				continue
			var _action24 = func():
				if ((_num(v_bud.get("life")) <= 0) or (not live(v_g))):
					return
				v_bud.life = 0
				var v_dir = atan2(v_bud.get("vx"), (-v_bud.get("vy")))
				v_g.fxRing(v_bud.get("x"), v_bud.get("y"), "#fff1c8", 20, 0.25, 2)
				for v_k in range(int((-2)), floori(2) + 1, 1):
					v_g.shot((v_dir + (v_k * 0.2)), ((v_d * C.get("petalShard")) * (0.75 if (_num(v_g.power) >= 5) else 1)), "petal", {"x": v_bud.get("x"), "y": v_bud.get("y"), "r": 8, "speed": 640, "homing": (_num(v_g.power) >= 5), "turnRate": 3, "life": 1.5})
			v_g.later(0.3, _action24)
	var _action25 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.19
		for v_x in [(-12), 12]:
			var _action26 = func(v_g2 = null, v_s = null, v_e = null):
				if v_s.get("shed"):
					return
				v_s.shed = true
				for v_k in [(-1), 1]:
					_invoke(v_g2.get("shot"), [0, (v_d * C.get("frostShard")), "iceshard", {"x": v_e.get("x"), "y": v_e.get("y"), "vx": (v_k * 420), "vy": (-360), "r": 6, "life": 0.55}])
			v_g.shot(0, (v_d * C.get("frost")), "ice", {"x": (v_p.get("x") + v_x), "vx": 0, "vy": (-640), "pierce": true, "slow": (2 if (v_g.power == 5) else 1.6), "r": 8, "onHit": _action26})
	var _action27 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.24
		v_g.shot(0, (v_d * C.get("snow")), "snow", {"homing": true, "bounce": (4 if (v_g.power == 5) else 3), "r": 13, "speed": 640, "turnRate": 6})
	var _action28 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.23
		var v_w = (30 if (v_g.power == 5) else 26)
		for v_s in [(-1), 1]:
			var _action29 = func(v_g2 = null, v_shot = null, v_e = null):
				var v_run = (v_shot.get("age") * 700)
				if ((v_run > 150) and (v_run < 270)):
					_invoke(v_g2.get("damage"), [v_e, (v_d * C.get("glassFocus")), v_shot.get("x"), v_shot.get("y"), "attack", {"heavy": true, "spark": "#ffe6f6"}])
					_invoke(v_g2.get("fxRing"), [v_shot.get("x"), v_shot.get("y"), "#ffffff", 26, 0.2, 2])
			v_g.shot(((-v_s) * 0.13), (v_d * C.get("glass")), "glass", {"x": (v_p.get("x") + (v_s * v_w)), "speed": 700, "pierce": true, "r": (12 * (1.1 if (v_g.power == 5) else 1)), "onHit": _action29})
	var _action30 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.14
		v_g.shot((sin((v_g.totalTime * 5)) * 0.18), (v_d * C.get("midnight")), "clock", {"homing": true, "mark": true, "markRadius": (120 if (v_g.power == 5) else 100), "r": 10})
	var _action31 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.5
		var _action32 = func(v_g2 = null, v_s = null, v_e = null):
			_invoke(v_g2.get("effect"), ["dreampulse", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": 74, "life": 0.4, "color": "#cfa3ff"}])
			_invoke(v_g2.get("shake"), [2.5])
			_invoke(v_g2.get("hitStop"), [0.02])
			var _action33 = func(v_o = null):
				if (not is_same(v_o, v_e)):
					_invoke(v_g2.get("damage"), [v_o, (v_d * C.get("crater")), v_o.get("x"), v_o.get("y"), "attack", {"spark": "#e5c6ff"}])
			near(v_g2, v_e.get("x"), v_e.get("y"), 70, _action33)
		v_g.shot(0, (v_d * C.get("nightmoon")), "nightmoon", {"r": (28.8 + (10 if (v_g.power == 5) else 0)), "vx": 0, "vy": (-90), "accel": 1500, "maxSpeed": 980, "heavy": true, "spark": "#e5c6ff", "onHit": _action32})
	var _action34 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.18
		v_g.shot(0, (v_d * C.get("nightstar")), "nightstar", {"r": 7, "vx": 0, "vy": (-620)})
		if (_num(v_g.totalTime) >= _num(v_g.areaFire)):
			v_g.areaFire = (v_g.totalTime + 1.15)
			v_g.shot(0, (v_d * C.get("seed")), "seed", {"r": 14, "vx": 0, "vy": (-400), "homing": true, "speed": 420, "zone": true, "zoneDamage": (v_d * C.get("field")), "zoneRadius": (100 if (v_g.power == 5) else 90), "fuse": 1.45})
	var _action35 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.2
		for v_side in [(-1), 1]:
			v_g.shot((v_side * 0.12), (v_d * C.get("promise")), "promise", {"x": (v_p.get("x") + (v_side * 20)), "homing": true, "speed": 620, "r": 10, "wave": (v_side * 2.4), "echo": true, "echoRadius": (96 if (v_g.power == 5) else 80)})
	var _action36 = func(v_g = null, v_p = null, v_d = null):
		v_p.fire = 0.42
		v_g.shot(0, (v_d * C.get("haven")), "promise", {"r": 16, "homing": true, "speed": 560, "zone": true, "zoneDamage": (v_d * C.get("havenField")), "zoneRadius": (110 if (v_g.power == 5) else 100), "fuse": 1, "zoneKind": "haven"})
	var _action37 = func(v_g = null, v_p = null, v_d = null, v_ws = null):
		v_p.fire = 0.15
		v_ws.k = (_either(v_ws.get("k"), 0) + 1)
		var v_side = (1 if fmod(v_ws.get("k"), 2) else (-1))
		var v_reach = (30 + (fmod(v_ws.get("k"), 5) * 30))
		v_g.shot(0, (v_d * C.get("stillhand")), "timehand", {"x": (v_p.get("x") + (v_side * 9)), "r": 11, "pierce": true, "speed": 1150, "stopY": max(24, ((v_p.get("y") - 26) - v_reach)), "life": 99})
		return "quiet"
	var _action38 = func(v_g = null, v_p = null):
		v_p.fire = 0.12
		return false
	return {"homing": _action10, "laser": _action11, "dagger": _action13, "melee": _action14, "spread": _action15, "lance": _action16, "chain": _action21, "petal": _action23, "frost": _action25, "snowflake": _action27, "glass": _action28, "midnight": _action30, "nightfall": _action31, "dreamfield": _action34, "promise": _action35, "haven": _action36, "stillhand": _action37, "orbit": _action38}

var STILL_BEAT = 3
var STILL_HALT = 0.6
func tickStillHands(v_g = null, v_ws = null, v_dt = null):
	var _action39 = func(v_s = null):
		return v_s.get("frozen")
	var v_held = v_g.shots.filter(_action39)
	for v_s in v_held:
		for v_e in v_g.enemies:
			if (((((_num(v_e.get("hp")) <= 0) or v_e.get("boss")) or v_e.get("miniboss")) or (_either(v_e.get("haltCd"), 0) > _num(v_g.totalTime))) or (_len((v_e.get("x") - v_s.get("x")), (v_e.get("y") - v_s.get("y"))) > (v_s.get("r") + v_e.get("r")))):
				continue
			v_e.halt = STILL_HALT
			v_e.haltCd = (v_g.totalTime + 2.5)
			v_g.fxRing(v_e.get("x"), v_e.get("y"), "#f6c2f2", (v_e.get("r") + 10), 0.3, 2)
	v_ws.beat = (_fallback(v_ws.get("beat"), (STILL_BEAT / float(2))) - v_dt)
	if (_num(v_ws.get("beat")) > 0):
		return
	v_ws.beat += STILL_BEAT
	if (not v_held.size()):
		return
	for v_s in v_held:
		v_s.frozen = false
		v_s.released = true
		v_s.hit = null
		v_s.vx = 0
		v_s.vy = (-1350)
		v_s.life = 1.4
	v_g.fxRing(v_g.player.get("x"), (v_g.player.get("y") - 40), "#f6c2f2", 46, 0.3, 3)
	v_g.sfx("tick")
	v_g.emit("shot", {"weapon": "stillhand"})

func fireWeapon(v_g = null, v_dt = null):
	var v_p = v_g.player
	var v_ws = v_g.ws
	if (_num(v_ws.get("stepTime")) > 0):
		v_ws.stepTime -= v_dt
		if (_num(v_ws.get("stepTime")) <= 0):
			v_ws.step = 0
	if v_ws.get("beam"):
		v_ws.get("beam").on -= v_dt
		if (_num(v_ws.get("beam").get("on")) <= 0):
			v_ws.beam = null
	if (v_g.weapon == "petal"):
		v_ws.ward = max(0, (_either(v_ws.get("ward"), 0) - v_dt))
		v_ws.wardCd = (_fallback(v_ws.get("wardCd"), 1) - v_dt)
		if (_num(v_ws.get("wardCd")) <= 0):
			v_ws.wardCd = 2.2
			v_ws.ward = 0.45
			v_ws.wardRadius = (72 + (v_g.power * 4))
			v_g.effect("ward", {"x": v_p.get("x"), "y": v_p.get("y"), "radius": v_ws.get("wardRadius"), "life": 0.45, "color": "#ffe9b0", "follow": v_p})
			v_g.emit("ward")
	if (v_g.weapon == "stillhand"):
		tickStillHands(v_g, v_ws, v_dt)
	if ((v_g.weapon == "melee") and bladeWork(v_g, v_p, v_ws, v_dt)):
		v_p.fire = max(v_p.get("fire"), 0.12)
		return
	v_p.fire -= v_dt
	if (_num(v_p.get("fire")) > 0):
		return
	var v_d = weaponDamageBase(v_g)
	if ((((v_g.kit == 8) and v_g.usesHeroBomb) and (_num(v_g.bombTime) > 0)) and (v_g.bombKind == "hero")):
		v_p.fire = 0.16
		v_p.recoil = 1
		v_p.muzzle = 0.07
		for v_side in [(-1), 1]:
			v_g.shot((v_side * 0.055), ((v_d * C.get("darkglass")) * v_g.loadout.get("bomb")), "darkglass", {"x": (v_p.get("x") + (v_side * 14)), "r": 17, "pierce": true, "vx": (sin((v_side * 0.055)) * 760), "vy": (-760), "damageKind": "bomb", "spark": "#ff9ce6"})
		v_g.emit("shot", {"weapon": "darkglass"})
		return
	var v_result = _invoke(_lookup(WEAPONS, v_g.weapon), [v_g, v_p, v_d, v_ws])
	if (is_same(v_result, false)):
		return
	v_p.recoil = 1
	v_p.muzzle = 0.06
	var _guard40 = not not ((not is_same(v_result, "quiet")))
	if not _guard40:
		v_ws.shotSound = (_either(v_ws.get("shotSound"), 0) + 1)
		_guard40 = not not ((fmod(v_ws.shotSound, 2) == 0))
	if _guard40:
		v_g.emit("shot", {"weapon": v_g.weapon})

var BOMB_SPECS = catalog.BOMB_SPECS
func bombTimer(v_g = null, v_t = null, v_fn = null):
	v_g.timers.append({"at": (v_g.totalTime + v_t), "fn": v_fn, "bomb": true})

func bombHit(v_g = null, v_e = null, v_amount = null, v_color = null, v_heavy = true):
	return v_g.damage(v_e, (v_amount * v_g.loadout.get("bomb")), v_e.get("x"), v_e.get("y"), "bomb", {"heavy": v_heavy, "spark": v_color, "push": 2})

func everyone(v_g = null):
	var _action41 = func(v_e = null):
		return ((_num(v_e.get("hp")) > 0) and (not (v_e.get("boss") and (v_g.phase != "boss"))))
	return v_g.enemies.filter(_action41)

func startHeroBomb(v_g = null, _args42 = {}):
	var _t43 = _args42
	var v_paidWithLife = _t43.get("paidWithLife", false)
	var v_spec = _either(_lookup(BOMB_SPECS.get("heroes"), v_g.kit), _lookup(BOMB_SPECS.get("heroes"), 0))
	var v_p = v_g.player
	var v_color = v_g.hero.get("color")
	var _t44 = v_spec.get("duration")
	v_g.bombTime = _t44
	v_g.bombDuration = _t44
	v_g.bombElapsed = 0
	v_g.bombTicks = 0
	v_g.bombDamagePool = 0
	v_g.bombInvincibility = v_spec.get("invuln")
	v_g.bombState = {"hit": [], "next": 0}
	v_p.invincible = max(v_p.get("invincible"), v_spec.get("invuln"))
	cutBullets(v_g, v_p.get("x"), v_p.get("y"), 170, v_color)
	v_g.lasers.resize(int(0))
	v_g.hazards.resize(int(0))
	v_g.hitStop(0.06)
	v_g.flashScreen(v_color, 0.35)
	var v_st = v_g.bombState
	match v_spec.get("id"):
		"rumi":
			var v_targets = strongest(v_g)
			var v_pts = []
			for v_i in range(int(0), ceili(8), 1):
				var v_t = (_lookup(v_targets, fmod(v_i, v_targets.size())) if v_targets.size() else null)
				v_pts.append(({"x": v_t.get("x"), "y": v_t.get("y"), "target": v_t} if (v_t != null) else {"x": (60 + fmod((v_i * 137), 330)), "y": (90 + fmod((v_i * 89), max(120, (v_g.height * 0.35))))}))
			var _action45 = func(v_q = null):
				return {"x": v_q.get("x"), "y": v_q.get("y")}
			v_g.effect("constellation", {"points": v_pts.map(_action45), "life": 3.7, "color": "#bff6ff"})
			v_g.cancelBullets(true)
			var _action46 = func(v_q = null, v_i = null):
				var _action47 = func():
					var v_x = (v_q.get("target").get("x") if (_num(_lookup(v_q.get("target"), "hp")) > 0) else v_q.get("x"))
					var v_y = (v_q.get("target").get("y") if (_num(_lookup(v_q.get("target"), "hp")) > 0) else v_q.get("y"))
					v_g.effect("meteor", {"x": v_x, "y": v_y, "life": 0.2, "color": "#dffaff"})
					var _action48 = func():
						v_g.fxExplosion(v_x, v_y, 110, "#bff6ff")
						v_g.fxRing(v_x, v_y, "#ffffff", 90, 0.35, 4)
						v_g.shake(5)
						v_g.sfx("boom")
						var _action49 = func(v_e = null):
							return bombHit(v_g, v_e, v_spec.get("meteor"), "#bff6ff")
						near(v_g, v_x, v_y, 85, _action49)
						v_g.cancelBullets(true, {"x": v_x, "y": v_y, "radius": 120})
					bombTimer(v_g, 0.18, _action48)
				return bombTimer(v_g, (1 + (v_i * 0.24)), _action47)
			_each(v_pts, _action46)
			var _action50 = func():
				v_g.flashScreen("#e9fdff", 0.6)
				v_g.shake(10)
				v_g.sfx("boom")
				for v_e in everyone(v_g):
					bombHit(v_g, v_e, v_spec.get("finale"), "#ffffff")
				v_g.cancelBullets(true)
			bombTimer(v_g, 3.3, _action50)
		"luna":
			v_g.timeStop = 1.3
			v_g.flashScreen("#1a0f2e", 0.55)
			v_g.effect("eclipse", {"x": v_p.get("x"), "y": v_p.get("y"), "life": 2.2, "color": "#c7a4ff"})
			var v_targets = strongest(v_g)
			var v_lines = []
			for v_i in range(int(0), ceili(8), 1):
				var v_t = (_lookup(v_targets, fmod(v_i, v_targets.size())) if v_targets.size() else {"x": 225, "y": 220})
				var v_a = ((v_i * 1.9) + 0.4)
				var v_L = (150 + (fmod(v_i, 3) * 40))
				var v_line = {"x1": (v_t.get("x") - (cos(v_a) * v_L)), "y1": (v_t.get("y") - (sin(v_a) * v_L)), "x2": (v_t.get("x") + (cos(v_a) * v_L)), "y2": (v_t.get("y") + (sin(v_a) * v_L))}
				v_lines.append(v_line)
				var _action51 = func():
					v_g.effect("slashline", v_line.merged({"life": (1.4 - (v_i * 0.1)), "color": "#e8dcff"}, true))
					v_g.sfx("tick")
				bombTimer(v_g, (0.08 + (v_i * 0.12)), _action51)
			var _action52 = func():
				v_g.hitStop(0.12)
				v_g.shake(14)
				v_g.flashScreen("#ffffff", 0.7)
				v_g.sfx("slash", {"big": true})
				v_g.cancelBullets(true)
				for v_line in v_lines:
					v_g.effect("slashcut", v_line.merged({"life": 0.46, "color": "#ffffff"}, true))
					for v_e in everyone(v_g):
						var v_dx = (v_line.get("x2") - v_line.get("x1"))
						var v_dy = (v_line.get("y2") - v_line.get("y1"))
						var v_q = max(0, min(1, ((((v_e.get("x") - v_line.get("x1")) * v_dx) + ((v_e.get("y") - v_line.get("y1")) * v_dy)) / float(((v_dx * v_dx) + (v_dy * v_dy))))))
						if (_len(((v_e.get("x") - v_line.get("x1")) - (v_dx * v_q)), ((v_e.get("y") - v_line.get("y1")) - (v_dy * v_q))) < (26 + v_e.get("r"))):
							bombHit(v_g, v_e, v_spec.get("cut"), "#e8dcff")
			bombTimer(v_g, 1.32, _action52)
		"zeke":
			v_g.effect("phoenix", {"x": 225, "y": (v_g.height + 80), "life": 1.5, "color": "#ffb27e", "band": 140})
			v_g.shake(6)
			v_g.sfx("roar")
			v_st.bandFrom = (v_g.height + 80)
			v_st.bandTo = (-120)
			v_st.bandTime = 1.3
		"jasmine":
			if (not v_paidWithLife):
				v_p.lives = min(v_g.maxLife, (v_p.get("lives") + 1))
				v_g.emit("heal")
			v_st.pillarX = v_p.get("x")
			v_g.effect("pillar", {"x": v_p.get("x"), "y": 0, "life": 3, "color": "#fff1c8", "follow": null, "width": 120})
			v_g.sfx("chime")
		"snow":
			v_g.frostTime = (v_spec.get("duration") + 5)
			v_g.cancelBullets(true)
			v_g.effect("blizzard", {"x": 225, "y": (v_g.height / float(2)), "life": 3, "color": "#dff7ff"})
			v_g.sfx("whoosh")
			var _action53 = func():
				v_g.flashScreen("#e8fbff", 0.55)
				v_g.shake(9)
				v_g.sfx("boom")
				for v_e in everyone(v_g):
					bombHit(v_g, v_e, v_spec.get("shatter"), "#dff7ff")
					v_g.fxExplosion(v_e.get("x"), v_e.get("y"), 80, "#dff7ff")
			bombTimer(v_g, 2.95, _action53)
		"cinderella":
			v_g.effect("midnightclock", {"x": 225, "y": min(260, (v_g.height * 0.3)), "life": 3.6, "color": "#ffc4e3"})
			for v_i in range(int(0), ceili(12), 1):
				var _action54 = func():
					var v_targets = strongest(v_g)
					var v_t = (_lookup(v_targets, fmod(v_i, v_targets.size())) if v_targets.size() else null)
					v_g.sfx("chime", {"step": v_i})
					v_g.cancelBullets(true, {"x": v_p.get("x"), "y": v_p.get("y"), "radius": 200})
					if (not (v_t != null)):
						return
					var v_x = (v_t.get("x") + (cos((v_i * 2.1)) * 18))
					var v_y = (v_t.get("y") + (sin((v_i * 2.1)) * 14))
					v_g.fxExplosion(v_x, v_y, 70, ("#ffffff" if fmod(v_i, 2) else "#ffc4e3"))
					v_g.fxRing(v_x, v_y, "#ffe2f2", 60, 0.3, 3)
					var _action55 = func(v_e = null):
						return bombHit(v_g, v_e, v_spec.get("chime"), "#ffc4e3")
					near(v_g, v_x, v_y, 70, _action55)
				bombTimer(v_g, (0.55 + (v_i * 0.24)), _action54)
			var _action56 = func():
				v_g.flashScreen("#fff0fa", 0.75)
				v_g.shake(12)
				v_g.hitStop(0.08)
				v_g.sfx("boom", {"big": true})
				v_g.cancelBullets(true)
				for v_e in everyone(v_g):
					bombHit(v_g, v_e, v_spec.get("midnight"), "#ffffff")
					v_g.fxExplosion(v_e.get("x"), v_e.get("y"), 120, "#ffc4e3")
			bombTimer(v_g, 3.3, _action56)
		"night":
			v_g.power = max(1, (v_g.power - 1))
			v_g.powerPoints = 0
			v_g.lull = 3
			v_g.cancelBullets(true)
			for v_e in v_g.enemies:
				if (not v_e.get("boss")):
					v_e.sleep = 4
			v_g.effect("blanket", {"x": 225, "y": 0, "life": 3, "color": "#dcadff"})
			v_g.sfx("lullaby")
			var _action57 = func():
				v_g.flashScreen("#b98cff", 0.3)
				v_g.shake(8)
				v_g.effect("dreamfinale", {"x": 225, "y": (v_g.height * 0.3), "life": 1, "color": "#dcadff"})
				for v_e in everyone(v_g):
					bombHit(v_g, v_e, v_spec.get("finale"), "#dcadff")
			bombTimer(v_g, 2.9, _action57)
		"sisters":
			var v_t = _lookup(strongest(v_g), 0)
			v_st.cx = (v_t.get("x") if (v_t != null) else 225)
			v_st.cy = (v_t.get("y") if (v_t != null) else min(260, (v_g.height * 0.3)))
			v_g.effect("infinity", {"x": v_st.get("cx"), "y": v_st.get("cy"), "life": 4, "color": "#e3c4fa", "a": 165})
			v_g.cancelBullets(true)
			v_g.sfx("chime")
			var _action58 = func():
				v_g.flashScreen("#f6eaff", 0.6)
				v_g.shake(10)
				v_g.sfx("boom", {"big": true})
				for v_e in everyone(v_g):
					bombHit(v_g, v_e, v_spec.get("finale"), "#ffffff")
				v_g.cancelBullets(true)
			bombTimer(v_g, 3.75, _action58)
		"time":
			v_g.cancelBullets(true)
			v_g.flashScreen("#2a1033", 0.5)
			v_g.effect("darkcinder", {"x": v_p.get("x"), "y": v_p.get("y"), "life": 1, "color": "#efa5ed", "follow": v_p})
			for v_e in everyone(v_g):
				bombHit(v_g, v_e, v_spec.get("hit"), "#efa5ed", false)
			v_g.sfx("roar")

func updateHeroBomb(v_g = null, v_dt = null):
	var v_spec = _lookup(BOMB_SPECS.get("heroes"), v_g.kit)
	var v_st = _either(v_g.bombState, {})
	var v_t = v_g.bombElapsed
	if (not v_spec):
		return
	match v_spec.get("id"):
		"rumi", "snow", "sisters":
			v_st.clear = (_either(v_st.get("clear"), 0) - v_dt)
			if (v_st.clear <= 0):
				v_st.clear = 0.25
				v_g.cancelBullets(true)
	if (v_spec.get("id") == "zeke"):
		var v_q = min(1, (v_t / float(v_st.get("bandTime"))))
		var v_y = (v_st.get("bandFrom") + ((v_st.get("bandTo") - v_st.get("bandFrom")) * (1 - pow((1 - v_q), 1.6))))
		v_st.bandY = v_y
		if (v_q < 1):
			for v_e in everyone(v_g):
				if ((not _has(v_st.get("hit"), v_e)) and (abs((v_e.get("y") - v_y)) < (70 + v_e.get("r")))):
					_put(v_st.get("hit"), v_e)
					bombHit(v_g, v_e, v_spec.get("sweep"), "#ffb27e")
					v_e.burnT = 1.6
					v_e.burnTick = 0.2
					v_g.fxExplosion(v_e.get("x"), v_e.get("y"), 90, "#ff9a55")
			var v_keep = []
			for v_b in v_g.bullets:
				if (abs((v_b.get("y") - v_y)) >= 80):
					v_keep.append(v_b)
				else:
					if (not v_b.get("dead")):
						v_b.dead = true
						v_g.turnToStar(v_b, "#ffb27e", 0, (-40))
			v_g.bullets = v_keep
		for v_e in everyone(v_g):
			if (_num(v_e.get("burnT")) > 0):
				v_e.burnT -= v_dt
				v_e.burnTick -= v_dt
				if (_num(v_e.get("burnTick")) <= 0):
					v_e.burnTick += 0.2
					bombHit(v_g, v_e, v_spec.get("burn"), "#ffcf9a", false)
					v_g.fxSpark(v_e.get("x"), v_e.get("y"), "#ffb27e", 3, 0.8, ((-PI) / float(2)))
	if (v_spec.get("id") == "jasmine"):
		v_st.pillarX += ((v_g.player.get("x") - v_st.get("pillarX")) * min(1, (v_dt * 3.2)))
		var _action59 = func(v_f = null):
			return (v_f.get("type") == "pillar")
		var v_fx = _find(v_g.effects, _action59)
		if v_fx:
			v_fx.x = v_st.get("pillarX")
		v_st.tick = (_fallback(v_st.get("tick"), 0) - v_dt)
		if (v_st.tick <= 0):
			v_st.tick += 0.25
			for v_e in everyone(v_g):
				if (abs((v_e.get("x") - v_st.get("pillarX"))) < (60 + v_e.get("r"))):
					bombHit(v_g, v_e, v_spec.get("pillar"), "#fff1c8", false)
					v_g.fxSpark(v_e.get("x"), v_e.get("y"), "#fff7d8", 4, 1, ((-PI) / float(2)))
			for v_b in v_g.bullets:
				if ((not v_b.get("dead")) and (abs((v_b.get("x") - v_st.get("pillarX"))) < 64)):
					v_b.dead = true
					v_g.turnToStar(v_b, "#fff1c8", 0, (-30))
		if ((not v_st.get("final")) and (v_t >= 2.85)):
			v_st.final = true
			v_g.flashScreen("#fffbe8", 0.6)
			v_g.shake(9)
			v_g.sfx("boom")
			v_g.cancelBullets(true)
			for v_e in everyone(v_g):
				bombHit(v_g, v_e, v_spec.get("finale"), "#fff1c8")
	var _guard60 = not not ((v_spec.get("id") == "snow"))
	if _guard60:
		v_st.tick = (_fallback(v_st.get("tick"), 0.25) - v_dt)
		_guard60 = not not ((v_st.tick <= 0))
	if _guard60:
		v_st.tick += 0.25
		for v_e in everyone(v_g):
			bombHit(v_g, v_e, v_spec.get("blizzard"), "#dff7ff", false)
	var _guard61 = not not ((v_spec.get("id") == "night"))
	if _guard61:
		v_st.tick = (_fallback(v_st.get("tick"), 0.5) - v_dt)
		_guard61 = not not ((v_st.tick <= 0))
	if _guard61:
		v_st.tick += 0.5
		v_g.cancelBullets(true)
		for v_e in everyone(v_g):
			bombHit(v_g, v_e, v_spec.get("pulse"), "#dcadff", false)
			v_g.effect("dreampulse", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": (clamp(v_e.get("r"), 22, 60) * 1.7), "life": 0.46, "color": "#efdcff"})
	if (v_spec.get("id") == "sisters"):
		for v_phase in [0, PI]:
			var v_u = ((v_t * 3.9) + v_phase)
			var v_den = (1 + (sin(v_u) ** 2))
			var v_x = (v_st.get("cx") + ((165 * cos(v_u)) / float(v_den)))
			var v_y = (v_st.get("cy") + (((165 * sin(v_u)) * cos(v_u)) / float(v_den)))
			if (v_phase == 0):
				v_st.ax = v_x
				v_st.ay = v_y
			else:
				v_st.bx = v_x
				v_st.by = v_y
			for v_e in everyone(v_g):
				var v_key = ("" + _fmt(v_phase) + "")
				v_e.sisterCd = _either(v_e.get("sisterCd"), {})
				if (_either(_lookup(v_e.get("sisterCd"), v_key), 0) > _num(v_g.totalTime)):
					continue
				if (_len((v_e.get("x") - v_x), (v_e.get("y") - v_y)) < (58 + v_e.get("r"))):
					v_e.get("sisterCd")[v_key] = (v_g.totalTime + 0.22)
					bombHit(v_g, v_e, v_spec.get("touch"), "#f6eaff", false)
					v_g.fxSpark(v_x, v_y, "#ffffff", 4, 1)

