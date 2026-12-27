extends "res://sim/arsenal.gd"
## Astral Bloom · traits rules. GDScript port from 9f748e4a.

var CONSTELLATION = 5
var PRAYER = 40
var CHIME = 12
var STILL_SPEED = 95
var STILL_SECONDS = 0.7
var REWIND = 2
var REWIND_SLIDE = 0.3
func newTrait():
	return {"stars": [], "starAt": (-9), "prayer": 0, "chime": 0, "still": 0, "aura": 0, "speed": 0, "sleepAt": 0, "trail": [], "rewindUsed": false, "slide": null}

func traitRoom(v_g = null):
	v_g.passive.get("stars").resize(int(0))
	v_g.passive.still = 0
	v_g.passive.aura = 0
	v_g.passive.speed = 0
	v_g.passive.get("trail").resize(int(0))
	v_g.passive.rewindUsed = false
	v_g.passive.slide = null
	if ((v_g.kit == 7) and (v_g.room == 2)):
		v_g.player.barrier = true

func plantStar(v_g = null, v_x = null, v_y = null):
	var v_t = v_g.passive
	if (v_t.get("stars").size() >= CONSTELLATION):
		return
	v_t.get("stars").append({"x": v_x, "y": max(40, v_y)})
	v_g.fxRing(v_x, v_y, "#bdf6ff", 18, 0.3, 2)
	if (v_t.get("stars").size() == CONSTELLATION):
		drawConstellation(v_g)

func drawConstellation(v_g = null):
	var v_left = ([] + v_g.passive.get("stars"))
	var v_points = [v_left.pop_front()]
	v_g.passive.get("stars").resize(int(0))
	while v_left.size():
		var v_from = _lookup(v_points, (v_points.size() - 1))
		var _action62 = func(v_a = null, v_b = null):
			return (_len((v_a.get("x") - v_from.get("x")), (v_a.get("y") - v_from.get("y"))) - _len((v_b.get("x") - v_from.get("x")), (v_b.get("y") - v_from.get("y"))))
		_sort(v_left, _action62)
		v_points.append(v_left.pop_front())
	if ((_num(_lookup(v_g.boss, "hp")) > 0) and (v_g.phase == "boss")):
		v_points.append({"x": v_g.boss.get("x"), "y": v_g.boss.get("y")})
	var v_hit = []
	var v_amount = (weaponDamageBase(v_g) * 7)
	v_g.effect("starline", {"x": _lookup(v_points, 0).get("x"), "y": _lookup(v_points, 0).get("y"), "points": v_points, "life": 0.9, "color": "#bdf6ff"})
	var _action63 = func():
		for v_i in range(int(1), ceili(v_points.size()), 1):
			var v_a = _lookup(v_points, (v_i - 1))
			var v_b = _lookup(v_points, v_i)
			var v_steps = max(1, ceili((_len((v_b.get("x") - v_a.get("x")), (v_b.get("y") - v_a.get("y"))) / float(26))))
			for v_k in range(int(0), floori(v_steps) + 1, 1):
				var v_x = (v_a.get("x") + (((v_b.get("x") - v_a.get("x")) * v_k) / float(v_steps)))
				var v_y = (v_a.get("y") + (((v_b.get("y") - v_a.get("y")) * v_k) / float(v_steps)))
				cutBullets(v_g, v_x, v_y, 34, "#bdf6ff")
				var _action64 = func(v_e = null):
					if (not _has(v_hit, v_e)):
						_put(v_hit, v_e)
						v_g.damage(v_e, v_amount, v_e.get("x"), v_e.get("y"), "attack", {"heavy": true, "spark": "#e8fdff"})
				near(v_g, v_x, v_y, 24, _action64)
		v_g.shake(3)
		v_g.sfx("flare")
	v_g.later(0.22, _action63)

func traitKill(v_g = null, v_enemy = null):
	if v_enemy.get("boss"):
		return
	if (v_g.kit == 0):
		plantStar(v_g, v_enemy.get("x"), v_enemy.get("y"))
	if ((v_g.kit == 6) and cutBullets(v_g, v_enemy.get("x"), v_enemy.get("y"), 78, "#dcadff")):
		v_g.fxRing(v_enemy.get("x"), v_enemy.get("y"), "#dcadff", 78, 0.4, 3)

func traitStrike(v_g = null, v_enemy = null, v_kind = null):
	if ((((v_g.kit != 6) or (v_kind != "attack")) or v_enemy.get("boss")) or (_num(v_enemy.get("hp")) <= 0)):
		return
	v_enemy.slow = max(_either(v_enemy.get("slow"), 0), 0.9)
	if (_num(v_g.passive.get("sleepAt")) <= _num(v_g.totalTime)):
		v_g.passive.sleepAt = (v_g.totalTime + 0.45)
		v_g.fxPopup((v_enemy.get("x") + 12), (v_enemy.get("y") - 16), "z", "#e5c6ff")

func traitGraze(v_g = null):
	var v_t = v_g.passive
	var v_p = v_g.player
	if ((v_g.kit == 0) and ((v_g.totalTime - v_t.get("starAt")) > 0.6)):
		v_t.starAt = v_g.totalTime
		plantStar(v_g, v_p.get("x"), v_p.get("y"))
	if (v_g.kit == 1):
		v_g.ws.step = min(5, (_either(v_g.ws.get("step"), 0) + 1))
		v_g.ws.stepTime = 1.6
	var _guard65 = not not ((v_g.kit == 5))
	if _guard65:
		v_t.chime += 1
		_guard65 = not not ((v_t.chime >= CHIME))
	if _guard65:
		v_t.chime = 0
		cutBullets(v_g, v_p.get("x"), v_p.get("y"), 135, "#ffc4e3")
		v_g.fxRing(v_p.get("x"), v_p.get("y"), "#ffe6f6", 135, 0.5, 5)
		v_g.emit("chime")
		for v_i in range(int(0), ceili(CHIME), 1):
			var v_a = ((v_i * PI) / float(6))
			v_g.shot(v_a, (weaponDamageBase(v_g) * 1.1), "glass", {"x": v_p.get("x"), "y": v_p.get("y"), "vx": (sin(v_a) * 620), "vy": ((-cos(v_a)) * 620), "pierce": true, "r": 9, "life": 0.9})

func traitRewind(v_g = null):
	var v_t = v_g.passive
	var v_p = v_g.player
	if (((v_g.kit != 8) or v_t.get("rewindUsed")) or (not v_t.get("trail").size())):
		return false
	var v_to = _lookup(v_t.get("trail"), 0)
	var _action66 = func(v_q = null):
		return {"x": v_q.get("x"), "y": v_q.get("y")}
	var v_path = ([] + [{"x": v_p.get("x"), "y": v_p.get("y")}] + _reverse(v_t.get("trail").map(_action66)))
	v_t.rewindUsed = true
	v_t.get("trail").resize(int(0))
	v_t.slide = {"path": v_path, "age": 0}
	v_p.invincible = max(v_p.get("invincible"), 1.5)
	v_g.cancelBullets(false, {"x": v_p.get("x"), "y": v_p.get("y"), "radius": 110})
	v_g.cancelBullets(false, {"x": v_to.get("x"), "y": v_to.get("y"), "radius": 110})
	v_g.hitStop(0.12)
	v_g.flashScreen("#3a3448", 0.5)
	v_g.shake(5)
	v_g.effect("rewind", {"x": v_to.get("x"), "y": v_to.get("y"), "from": {"x": v_p.get("x"), "y": v_p.get("y")}, "path": v_path, "life": 1, "radius": 90, "color": "#efa5ed"})
	v_g.fxPopup(v_p.get("x"), (v_p.get("y") - 46), "되감기", "#ffd9fb", true)
	v_g.emit("chime")
	return true

func traitPickup(v_g = null):
	if (v_g.kit != 3):
		return
	v_g.passive.prayer = min(PRAYER, (v_g.passive.get("prayer") + 1))

func traitHurt(v_g = null):
	if (v_g.kit != 2):
		return
	var v_p = v_g.player
	var radius = 400
	v_g.fxExplosion(v_p.get("x"), v_p.get("y"), 240, "#ff9a55")
	v_g.fxRing(v_p.get("x"), v_p.get("y"), "#ffd0a0", radius, 0.5, 8, "counter")
	var _action67 = func(v_e = null):
		return v_g.damage(v_e, (weaponDamageBase(v_g) * 14), v_e.get("x"), v_e.get("y"), "attack", {"heavy": true, "spark": "#ffd0a0"})
	near(v_g, v_p.get("x"), v_p.get("y"), radius, _action67)

func traitTick(v_g = null, v_dt = null):
	var v_t = v_g.passive
	var v_p = v_g.player
	if (((v_g.kit == 3) and (_num(v_t.get("prayer")) >= PRAYER)) and v_g.grantBarrier()):
		v_t.prayer = 0
		v_g.fxRing(v_p.get("x"), v_p.get("y"), "#f5dba2", 90, 0.6, 5)
	if (v_g.kit == 4):
		var v_moved = (0 if (v_t.get("lastX") == null) else (_len((v_p.get("x") - v_t.get("lastX")), (v_p.get("y") - v_t.get("lastY"))) / float(v_dt)))
		v_t.lastX = v_p.get("x")
		v_t.lastY = v_p.get("y")
		v_t.speed += ((v_moved - v_t.get("speed")) * min(1, (v_dt * 9)))
		v_t.still = (min(STILL_SECONDS, (v_t.get("still") + v_dt)) if (_num(v_t.get("speed")) < STILL_SPEED) else max(0, (v_t.get("still") - (v_dt * 3))))
		v_t.aura = (min(112, (v_t.get("aura") + (v_dt * 340))) if (_num(v_t.get("still")) >= STILL_SECONDS) else max(0, (v_t.get("aura") - (v_dt * 300))))
	if (v_g.kit == 8):
		if v_t.get("slide"):
			var v_s = v_t.get("slide")
			v_s.age += v_dt
			var v_k = min(1, (v_s.get("age") / float(REWIND_SLIDE)))
			var v_at = _lookup(v_s.get("path"), floori((v_k * (v_s.get("path").size() - 1)) + 0.5))
			var _t68 = v_at.get("x")
			v_p.x = _t68
			v_p.targetX = _t68
			var _t69 = v_at.get("y")
			v_p.y = _t69
			v_p.targetY = _t69
			if (v_k >= 1):
				v_t.slide = null
		else:
			if (not v_t.get("rewindUsed")):
				v_t.get("trail").append({"x": v_p.get("x"), "y": v_p.get("y"), "at": v_g.totalTime})
				while ((v_t.get("trail").size() > 1) and (_num(_lookup(v_t.get("trail"), 1).get("at")) <= (v_g.totalTime - REWIND))):
					v_t.get("trail").pop_front()

func traitMeter(v_g = null):
	var v_t = v_g.passive
	match v_g.kit:
		0:
			return {"value": v_t.get("stars").size(), "max": CONSTELLATION}
		1:
			return {"value": _either(v_g.ws.get("step"), 0), "max": 5}
		3:
			return {"value": floori(((v_t.get("prayer") / float(PRAYER)) * 8)), "max": 8}
		4:
			return {"value": floori(((v_t.get("still") / float(STILL_SECONDS)) * 4) + 0.5), "max": 4}
		5:
			return {"value": v_t.get("chime"), "max": CHIME}
		8:
			return {"value": (0 if v_t.get("rewindUsed") else 1), "max": 1}
		_:
			return null

