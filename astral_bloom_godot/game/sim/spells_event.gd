extends "res://sim/waves.gd"
## Astral Bloom · spells_event rules. GDScript port from 9f748e4a.

var EVENT_SPELLS = _make_EVENT_SPELLS()
func _make_EVENT_SPELLS():
	var _action111 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove(133, 154, 0.65)
	var _action112 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.35, cadence(v_g, 4.7)))
		var v_spacing = max(0.18, cadence(v_g, 0.26))
		var _action113 = func(v_n = null):
			var v_side = (1 if fmod(v_n, 2) else (-1))
			v_g.bossMove(((v_g.width / float(2)) + (v_side * 92)), 154, 0.62)
			v_g.charge(v_b.get("x"), v_b.get("y"), "#ffda66", 0.86, 85, v_b)
			v_g.sfx("charge")
			for v_wave in range(int(0), ceili(3), 1):
				var _action114 = func():
					var v_coins = (v_wave != 1)
					var v_count = dense(v_g, (13 if v_coins else 11))
					var v_x = (v_b.get("x") + ((v_side * v_wave) * 7))
					var v_angle = (((-PI) / float(2)) + (v_side * (0.12 + (v_wave * 0.05))))
					var v_color = _lookup(["#ffce52", "#76ead5", "#fff0ad"], v_wave)
					for v_i in range(int(0), ceili(v_count), 1):
						shoot(v_g, v_x, v_b.get("y"), (v_angle + (((v_i - ((v_count - 1) / float(2))) * 1.05) / float(max(1, (v_count - 1))))), ((138 + (v_wave * 16)) + (fmod((v_i * 7), 5) * 11)), {"kind": ("coin" if v_coins else "crystal"), "color": v_color, "gravity": 150, "fall": ((104 + (v_wave * 14)) + (fmod((v_i * 3), 4) * 9)), "airDrag": 0.36, "life": 10})
					v_g.fxRing(v_x, v_b.get("y"), v_color, (43 + (v_wave * 13)), 0.42, 3)
					if (v_wave == 0):
						v_g.shake(5)
						v_g.flashScreen("#ffe191", 0.23)
						v_g.sfx("chime")
				v_g.later((0.86 + (v_wave * v_spacing)), _action114)
			var _action115 = func():
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 20), 105, (v_n * 0.27), {"kind": "crystal", "color": "#a1f7e2", "life": 8})
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#a1f7e2", 90, 0.4, 3)
				v_g.sfx("pop")
			v_g.later((v_period * 0.45), _action115)
			var _action116 = func():
				var v_y = (v_b.get("y") + 13)
				v_g.fxBurst(v_b.get("x"), v_y, "#a1f7e2", 25)
				stack(v_g, v_b.get("x"), v_y, 3, aimAt(v_g, v_b.get("x"), v_y), 182, 23, {"kind": "crystal", "color": "#a1f7e2", "life": 4.25})
			v_g.later((v_period * 0.7), _action116)
		every(v_s, "rain", v_t, v_period, _action113, 0.35)
	var _action117 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove(96, 145, 0.65)
	var _action118 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.25, cadence(v_g, 4.65)))
		var _action119 = func(v_n = null):
			var v_direction = ((-1) if fmod(v_n, 2) else 1)
			var v_edge = (16 if (v_direction > 0) else (v_g.width - 16))
			var v_opening = (v_g.height * (0.74 if fmod(v_n, 2) else 0.55))
			var v_rows = max(2, dense(v_g, 25))
			v_g.bossMove((96 if (v_direction > 0) else (v_g.width - 96)), 145, 0.62)
			v_g.charge(v_b.get("x"), v_b.get("y"), "#8cffe1", 1.09, 94, v_b)
			v_g.sfx("charge")
			var _action120 = func():
				for v_w in [(-1), 1]:
					fan(v_g, (v_b.get("x") + (v_w * 30)), v_b.get("y"), dense(v_g, 9), 150, 0.11, ((-0.35) if (v_w > 0) else (PI + 0.35)), {"kind": "coin", "color": "#ffe58f", "turn": (v_w * 0.5), "life": 4.6})
				for v_i in range(int(0), ceili(v_rows), 1):
					var v_u = (v_i / float((v_rows - 1)))
					var v_y = (56 + (v_u * (v_g.height - 80)))
					var v_feather = sin((PI * v_u))
					for v_layer in range(int(0), ceili(2), 1):
						var v_featherY = (v_y + (v_layer * 8))
						if (abs((v_featherY - v_opening)) < 88):
							continue
						var v_x = (v_edge + (v_direction * ((52 * v_feather) - (12 * v_layer))))
						shoot(v_g, v_x, v_featherY, (0 if (v_direction > 0) else PI), (188 + (v_layer * 11)), {"kind": ("crystal" if v_layer else "coin"), "color": ("#67e5cb" if v_layer else "#ffdb70"), "delay": ((0.85 + ((1 - v_feather) * 0.24)) + (v_layer * 0.13)), "life": 3.65})
			v_g.later(0.24, _action120)
			var _action121 = func():
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#b7ffe9", 133, 0.57, 5)
				v_g.shake(7)
				v_g.flashScreen("#c0ffea", 0.23)
				v_g.sfx("whoosh")
			v_g.later(1.09, _action121)
			var _action122 = func():
				v_g.charge(v_b.get("x"), v_b.get("y"), "#ffac4f", 0.82, 65, v_b)
				v_g.sfx("charge")
				var _action123 = func():
					var v_y = (v_b.get("y") + 18)
					v_g.fxBurst(v_b.get("x"), v_y, "#ffdc8a", 46)
					v_g.sfx("roar")
					stack(v_g, v_b.get("x"), v_y, 3, aimAt(v_g, v_b.get("x"), v_y), 278, 43, {"kind": "flame", "color": "#ffb94f", "life": 3.8})
				v_g.later(0.82, _action123)
			v_g.later((v_period * 0.69), _action122)
		every(v_s, "wing", v_t, v_period, _action119, 0.45)
	var _action124 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 138, 0.72)
	var _action125 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.5, cadence(v_g, 4.9)))
		var _action126 = func(v_n = null):
			var v_side = ((-1) if fmod(v_n, 2) else 1)
			var v_warn = 1.05
			v_g.charge(v_b.get("x"), v_b.get("y"), "#ffdf75", v_warn, 112, v_b)
			v_g.sfx("charge")
			laser(v_g, v_b.get("x"), v_b.get("y"), ((PI / float(2)) - (v_side * 0.61)), {"follow": v_b, "warn": v_warn, "active": 2.2, "width": 32, "length": _len(v_g.width, v_g.height), "rot": (v_side * 0.34), "color": "#ffe786"})
			var _action127 = func():
				v_g.shake(8)
				v_g.flashScreen("#fff0ad", 0.29)
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#ffdc73", 146, 0.58, 5)
				v_g.sfx("roar")
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 16), 70, (v_n * 0.4), {"kind": "coin", "color": "#ffe7a0", "life": 6.5})
			v_g.later(v_warn, _action127)
			var _action128 = func():
				var v_x = ((v_g.width / float(2)) + (v_side * 117))
				var v_y = min(320, (v_g.height * 0.34))
				var v_flight = 1.1
				var v_dx = (v_x - v_b.get("x"))
				var v_dy = (v_y - v_b.get("y"))
				var _action129 = func(v_world = null, v_sb = null):
					var v_a = (v_sb.get("age") * 7)
					for v_k in [0, PI]:
						shoot(v_world, v_sb.get("x"), v_sb.get("y"), (v_a + v_k), 55, {"kind": "coin", "color": "#ffe7a0", "life": 3.2})
				var v_sun = shoot(v_g, v_b.get("x"), v_b.get("y"), atan2(v_dy, v_dx), (_len(v_dx, v_dy) / float(v_flight)), {"kind": "giant", "color": "#ffd054", "life": 1.28, "emit": {"every": 0.075, "fn": _action129}})
				var _action130 = func():
					if v_sun.get("dead"):
						return
					v_sun.dead = true
					var v_gapAngle = atan2(((v_g.height * 0.78) - v_sun.get("y")), ((v_g.width / float(2)) - v_sun.get("x")))
					v_g.fxBurst(v_sun.get("x"), v_sun.get("y"), "#fff5b4", 87)
					v_g.fxRing(v_sun.get("x"), v_sun.get("y"), "#ffd454", 117, 0.55, 5)
					v_g.sfx("boom")
					ring(v_g, v_sun.get("x"), v_sun.get("y"), dense(v_g, 25), 204, (v_n * 0.31), {"kind": "coin", "color": "#ffd454", "gapAngle": v_gapAngle, "gapWidth": 1.44, "life": 4.05})
					ring(v_g, v_sun.get("x"), v_sun.get("y"), dense(v_g, 18), 158, ((v_n * 0.31) + 0.12), {"kind": "crystal", "color": "#80ead0", "gapAngle": v_gapAngle, "gapWidth": 1.44, "life": 5.1})
				v_g.later(v_flight, _action130)
			v_g.later(2.15, _action128)
		every(v_s, "sun", v_t, v_period, _action126, 0.68)
	var _action131 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 150, 0.68)
	var _action132 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.25, cadence(v_g, 4.65)))
		var v_spacing = max(0.3, cadence(v_g, 0.43))
		var _action133 = func(v_n = null):
			var v_exits = [98, 342, 198, 318, 130, 257]
			var v_gapAngle = atan2(((v_g.height * 0.78) - v_b.get("y")), (_lookup(v_exits, fmod(v_n, v_exits.size())) - v_b.get("x")))
			var v_gapWidth = (2 * atan2(64, ((v_g.height * 0.52) - v_b.get("y"))))
			v_g.charge(v_b.get("x"), v_b.get("y"), "#d8eb81", 0.91, 105, v_b)
			v_g.sfx("charge")
			var v_exitX = _lookup(v_exits, fmod(v_n, v_exits.size()))
			var _action134 = func(v_x = null):
				return (abs((v_x - v_exitX)) > 110)
			for v_x in [60, 390, 150, 300].filter(_action134).slice(0, 2):
				column(v_g, v_x, 54, {"warn": 1.15, "active": 0.5, "color": "#ffb05a", "style": "crack"})
			for v_wave in range(int(0), ceili(3), 1):
				var _action135 = func():
					var v_color = _lookup(["#ffb568", "#cfe582", "#ae875e"], v_wave)
					var v_count = dense(v_g, _lookup([29, 33, 35], v_wave))
					ring(v_g, v_b.get("x"), v_b.get("y"), v_count, (216 - (v_wave * 24)), (v_gapAngle + ((v_wave * TAU) / float((4 * v_count)))), {"kind": ("big" if (v_wave == 0) else "orb"), "color": v_color, "gapAngle": v_gapAngle, "gapWidth": v_gapWidth, "life": (5.05 + (v_wave * 0.82))})
					v_g.fxRing(v_b.get("x"), v_b.get("y"), v_color, (150 - (v_wave * 24)), 0.56, (6 - v_wave))
					if (v_wave == 0):
						v_g.shake(10)
						v_g.flashScreen("#ffbd79", 0.26)
						v_g.sfx("boom")
				v_g.later((0.91 + (v_wave * v_spacing)), _action135)
			var _action136 = func():
				column(v_g, max(30, min((v_g.width - 30), v_g.player.get("x"))), 50, {"warn": 1.1, "active": 0.45, "color": "#ffb05a", "style": "crack"})
			v_g.later((v_period * 0.38), _action136)
			var _action137 = func():
				for v_side in [(-1), 1]:
					shoot(v_g, v_b.get("x"), v_b.get("y"), (v_gapAngle + (v_side * ((v_gapWidth / float(2)) + 0.23))), 129, {"kind": "big", "color": "#be865b", "gravity": 15, "life": 5.7})
			v_g.later((v_period * 0.73), _action137)
		every(v_s, "tremor", v_t, v_period, _action133, 0.55)
	var _action138 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 158, 0.65)
	var _action139 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.3, cadence(v_g, 4.7)))
		var _action140 = func(v_n = null):
			var v_side = ((-1) if fmod(v_n, 2) else 1)
			var v_base = ((PI / float(2)) + (v_side * 0.21))
			var v_step = 0.44
			v_g.charge(v_b.get("x"), v_b.get("y"), "#d8ee91", 1.02, 107, v_b)
			v_g.sfx("charge")
			for v_i in range(int(0), ceili(5), 1):
				laser(v_g, v_b.get("x"), v_b.get("y"), (v_base + ((v_i - 2) * v_step)), {"follow": v_b, "warn": 1.02, "active": 0, "width": 8, "harmless": true, "color": "#d8ee91"})
			var _action141 = func():
				var v_links = dense(v_g, 13)
				for v_i in range(int(0), ceili(5), 1):
					var v_a = (v_base + ((v_i - 2) * v_step))
					for v_k in range(int(0), ceili(v_links), 1):
						shoot(v_g, v_b.get("x"), v_b.get("y"), v_a, (120 + (v_k * 19)), {"kind": ("small" if fmod(v_k, 2) else "orb"), "color": ("#dfab70" if fmod(v_k, 2) else "#dcf591"), "stopAt": 1, "releaseAt": 1.5, "release": (v_a + (0.95 if fmod(v_k, 2) else (-0.95))), "releaseSpeed": (62 + (fmod(v_k, 3) * 10)), "life": 7})
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#edf7b8", 132, 0.5, 4)
				v_g.shake(7)
				v_g.flashScreen("#e3f2ae", 0.22)
				v_g.sfx("whoosh")
			v_g.later(1.02, _action141)
			var _action142 = func():
				v_g.shake(5)
				v_g.flashScreen("#f3ffd0", 0.18)
				v_g.sfx("slash")
				for v_k in range(int(0), ceili(2), 1):
					var _action143 = func():
						return fan(v_g, v_b.get("x"), (v_b.get("y") + 14), 3, 165, 0.16, aimAt(v_g, v_b.get("x"), (v_b.get("y") + 14)), {"kind": "orb", "color": "#dcf591"})
					v_g.later((v_k * 0.3), _action143)
			v_g.later(2.52, _action142)
			var _action144 = func():
				v_g.fxBurst(v_b.get("x"), v_b.get("y"), "#df9b62", 45)
				var v_count = dense(v_g, 5)
				fan(v_g, v_b.get("x"), (v_b.get("y") + 16), v_count, 136, (0.7 / float(max(1, (v_count - 1)))), ((PI / float(2)) + (v_side * 0.24)), {"kind": "big", "color": "#d69a61", "gravity": 16, "life": 5.45})
			v_g.later((v_period * 0.65), _action144)
		every(v_s, "chains", v_t, v_period, _action140, 0.56)
	var _action145 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 172, 0.7)
	var _action146 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.45, cadence(v_g, 4.85)))
		var v_beat = min(1.16, max(0.94, cadence(v_g, 1.08)))
		var _action147 = func(v_n = null):
			var v_hits = (3 if fmod(v_n, 2) else 2)
			var v_marks = [0.42, (0.42 + v_beat), (0.42 + (v_beat * 1.76))]
			v_g.charge(v_b.get("x"), v_b.get("y"), "#ff9c48", 1.15, 113, v_b)
			v_g.sfx("charge")
			for v_hit in range(int(0), ceili(v_hits), 1):
				var _action148 = func():
					var v_x = v_g.player.get("x")
					var v_y = v_g.player.get("y")
					var v_radius = (94 + (v_hit * 3))
					var v_warn = (1.24 - (v_hit * 0.11))
					var v_gapAngle = (0 if (v_x < (v_g.width / float(2))) else PI)
					v_g.sfx("tick")
					v_g.fxRing(v_x, v_y, "#fff1a0", v_radius, 0.46, 6)
					var _action149 = func(v_world = null, v_h = null):
						_invoke(v_world.get("shake"), [(8 + (2 * v_hit))])
						_invoke(v_world.get("flashScreen"), ["#ffb96b", (0.23 + (v_hit * 0.035))])
						_invoke(v_world.get("fxBurst"), [v_x, v_y, "#ffe19a", v_radius])
						_invoke(v_world.get("fxRing"), [v_x, v_y, "#ffbf72", (v_radius + 48), 0.54, 6])
						_invoke(v_world.get("sfx"), ["boom"])
						for v_k in range(int(0), ceili(dense(v_world, 4)), 1):
							var v_rx = (24 + (_invoke(v_world.get("random"), []) * 402))
							if (abs((v_rx - v_x)) < 80):
								v_rx = (max(24, ((v_x - 80) - (_invoke(v_world.get("random"), []) * 60))) if (v_rx < v_x) else min(426, ((v_x + 80) + (_invoke(v_world.get("random"), []) * 60))))
							shoot(v_world, v_rx, (-20), (PI / float(2)), 40, {"kind": "big", "color": "#9c7a55", "gravity": 160, "fall": 190, "life": 7})
						ring(v_world, v_x, v_y, dense(v_world, (16 + (v_hit * 2))), (136 + (v_hit * 14)), (v_gapAngle + (v_hit * 0.17)), {"kind": ("big" if (v_hit == (v_hits - 1)) else "orb"), "color": ("#d4e68a" if (v_hit == (v_hits - 1)) else "#bf8e58"), "gapAngle": v_gapAngle, "gapWidth": 1.54, "life": 1.78})
					zone(v_g, v_x, v_y, v_radius, {"warn": v_warn, "active": 0.2, "style": "slam", "color": "#ff9c43", "onHit": _action149})
				v_g.later(_lookup(v_marks, v_hit), _action148)
			var _action150 = func():
				var v_count = dense(v_g, 5)
				fan(v_g, v_b.get("x"), (v_b.get("y") + 14), v_count, 154, (0.7 / float(max(1, (v_count - 1)))), ((PI / float(2)) + ((-0.24) if fmod(v_n, 2) else 0.24)), {"kind": "orb", "color": "#b88b5c", "gravity": 13, "life": 5.2})
			v_g.later((v_period * 0.84), _action150)
		every(v_s, "fists", v_t, v_period, _action147, 0.58)
	var _action151 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 205, 0.7)
	var _action152 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.35, cadence(v_g, 4.65)))
		var _action153 = func(v_n = null):
			var v_turn = ((-0.76) if fmod(v_n, 2) else 0.76)
			var v_phase = ((TAU / float(24)) if fmod(v_n, 2) else 0)
			var v_windup = 0.84
			var v_stopAt = 1.03
			var v_releaseAt = 2.16
			v_g.charge(v_b.get("x"), v_b.get("y"), "#bbdcff", v_windup, 108, v_b)
			v_g.sfx("charge")
			var _action154 = func():
				for v_hour in range(int(0), ceili(12), 1):
					var v_angle = ((v_phase - (PI / float(2))) + ((v_hour * TAU) / float(12)))
					var v_accent = (fmod(v_hour, 3) == 0)
					var v_count = dense(v_g, (3 if v_accent else 2))
					for v_i in range(int(0), ceili(v_count), 1):
						var v_fraction = (v_i / float(max(1, (v_count - 1))))
						shoot(v_g, v_b.get("x"), v_b.get("y"), v_angle, (136 + (47 * v_fraction)), {"kind": ("knife" if v_accent else "crystal"), "color": ("#edecff" if v_accent else "#98d9ff"), "stopAt": v_stopAt, "releaseAt": v_releaseAt, "release": (v_angle + v_turn), "releaseSpeed": (151 + (17 * v_fraction)), "life": 8.05})
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#d2ecff", 185, 0.65, 4)
				v_g.flashScreen("#c8e7ff", 0.23)
				v_g.shake(4)
				v_g.sfx("chime")
			v_g.later(v_windup, _action154)
			var _action155 = func():
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#e8ddff", 194, 0.47, 2)
				v_g.sfx("tick")
			v_g.later((v_windup + v_stopAt), _action155)
			var _action156 = func():
				var v_marks = dense(v_g, 30)
				for v_i in range(int(0), ceili(v_marks), 1):
					var v_a = (((v_i * TAU) / float(v_marks)) + (v_n * 0.05))
					shoot(v_g, v_b.get("x"), v_b.get("y"), v_a, 110, {"kind": "small", "color": "#c9e6ff", "stopAt": 1, "releaseAt": 2.6, "release": (v_a + (sign(v_turn) * 0.7)), "releaseSpeed": 72, "life": 9})
			v_g.later((v_windup + 0.35), _action156)
			var _action157 = func():
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#c9e6ff", 120, 0.4, 2)
				v_g.sfx("chime")
			v_g.later((v_windup + 2.95), _action157)
			var _action158 = func():
				v_g.fxBurst(v_b.get("x"), v_b.get("y"), "#dccaff", 78)
				v_g.sfx("whoosh")
				stack(v_g, v_b.get("x"), (v_b.get("y") + 12), 3, aimAt(v_g, v_b.get("x"), (v_b.get("y") + 12)), 160, 28, {"kind": "needle", "color": "#edecff"})
			v_g.later((v_windup + v_releaseAt), _action158)
			var _action159 = func():
				var v_count = dense(v_g, 5)
				fan(v_g, v_b.get("x"), (v_b.get("y") + 15), v_count, 181, (0.66 / float(max(1, (v_count - 1)))), ((PI / float(2)) + (v_turn * 0.36)), {"kind": "star", "color": "#d1b7ff", "life": 5.15})
			v_g.later((v_period * 0.79), _action159)
		every(v_s, "dial", v_t, v_period, _action153, 0.58)
	var _action160 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 155, 0.68)
	var _action161 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.45, cadence(v_g, 4.8)))
		if (not (_num(v_g.timeStop) > 0)):
			var _action162 = func(v_k = null):
				for v_arm in [0, (TAU / float(3)), ((2 * TAU) / float(3))]:
					shoot(v_g, v_b.get("x"), v_b.get("y"), (v_arm + (v_k * 0.23)), 78, {"kind": "star", "color": "#b9c8ff", "life": 9})
			every(v_s, "drift", v_t, cadence(v_g, 0.42), _action162, 0.2)
		if (v_s.get("stasis") and (not (_num(v_g.timeStop) > 0))):
			var _t163 = v_s.get("stasis")
			var v_x = _t163.get("x", null)
			var v_y = _t163.get("y", null)
			var v_knives = _t163.get("knives", null)
			v_s.stasis = null
			v_g.flashScreen("#eff4ff", 0.36)
			v_g.fxRing(v_x, v_y, "#e1d9ff", 151, 0.52, 4)
			v_g.sfx("whoosh")
			var _action164 = func():
				for v_knife in v_knives:
					v_knife.dead = true
			v_g.later(1.47, _action164)
			var _action165 = func():
				var v_count = dense(v_g, 5)
				fan(v_g, v_b.get("x"), (v_b.get("y") + 14), v_count, 186, (0.74 / float(max(1, (v_count - 1)))), aimAt(v_g, v_b.get("x"), (v_b.get("y") + 14)), {"kind": "star", "color": "#b9e1ff", "life": 4.85})
			v_g.later(1.56, _action165)
		var _action166 = func(v_n = null):
			v_g.charge(v_b.get("x"), v_b.get("y"), "#dfcaff", 0.85, 117, v_b)
			v_g.sfx("charge")
			var _action167 = func():
				var v_x = v_g.player.get("x")
				var v_y = v_g.player.get("y")
				var v_escape = (0 if (v_x < (v_g.width / float(2))) else PI)
				var v_halfGap = 0.94
				var v_knives = []
				var v_colors = ["#eff4ff", "#a5dcff", "#dfbaff"]
				v_s.stasis = {"x": v_x, "y": v_y, "knives": v_knives}
				v_g.flashScreen("#c3caff", 0.34)
				v_g.shake(4)
				v_g.sfx("tick")
				v_g.timeStop = 1.23
				for v_arc in range(int(0), ceili(3), 1):
					var v_radius = (110 + (41 * v_arc))
					var v_count = dense(v_g, (17 if (v_arc == 2) else 15))
					var v_offset = (0.18 + (fmod((v_arc + v_n), 3) * 0.21))
					for v_i in range(int(0), ceili(v_count), 1):
						var v_angle = ((v_escape + v_halfGap) + (((TAU - (2 * v_halfGap)) * (v_i + v_offset)) / float(v_count)))
						var v_knifeX = (v_x + (cos(v_angle) * v_radius))
						var v_knifeY = (v_y + (sin(v_angle) * v_radius))
						if ((((v_knifeX < 11) or (v_knifeX > (v_g.width - 11))) or (v_knifeY < 11)) or (v_knifeY > (v_g.height - 11))):
							continue
						v_knives.append(shoot(v_g, v_knifeX, v_knifeY, (v_angle + PI), (v_radius / float(0.9)), {"kind": "knife", "color": _lookup(v_colors, v_arc), "delay": 0.45, "life": 1.98}))
			v_g.later(0.85, _action167)
		every(v_s, "stasisBeat", v_t, v_period, _action166, 0.6)
	var _action168 = func(v_g = null, v_b = null, v_s = null):
		v_g.bossMove((v_g.width / float(2)), 157, 0.7)
	var _action169 = func(v_g = null, v_b = null, v_s = null, v_t = null, v_dt = null):
		var v_period = min(5, max(4.5, cadence(v_g, 4.85)))
		var _action170 = func(v_n = null):
			var v_minuteSide = (1 if fmod(v_n, 2) else (-1))
			var v_laneX = ((v_g.width / float(2)) + (0 if (v_n == 0) else ((-v_minuteSide) * 64)))
			var v_travelTime = 0.42
			v_g.bossMove(v_laneX, 157, v_travelTime)
			v_g.sfx("tick")
			var _action171 = func():
				var v_targetY = (v_g.height - 42)
				var v_depth = (v_targetY - v_b.get("y"))
				var v_opening = 98
				var v_edge = atan2(v_opening, v_depth)
				var v_minuteSpeed = 0.51
				var v_hourSpeed = 0.19
				var v_minuteActive = 2.16
				var v_warn = 1.12
				var v_length = _len(v_g.width, v_g.height)
				v_g.charge(v_b.get("x"), v_b.get("y"), "#dbddff", v_warn, 113, v_b)
				v_g.sfx("charge")
				laser(v_g, v_b.get("x"), v_b.get("y"), ((PI / float(2)) + (v_minuteSide * ((v_edge + 0.065) + (v_minuteSpeed * v_minuteActive)))), {"follow": v_b, "warn": v_warn, "active": v_minuteActive, "width": 15, "length": v_length, "rot": ((-v_minuteSide) * v_minuteSpeed), "color": "#9ae3ff"})
				laser(v_g, v_b.get("x"), v_b.get("y"), ((PI / float(2)) - (v_minuteSide * (v_edge + 0.1))), {"follow": v_b, "warn": v_warn, "active": 2.36, "width": 28, "length": v_length, "rot": ((-v_minuteSide) * v_hourSpeed), "color": "#dec7ff"})
				var _action172 = func():
					var v_p = v_g.player
					var v_x = v_p.get("x")
					var v_y = v_p.get("y")
					v_g.fxRing(v_x, v_y, "#dfe3ff", 40, 0.5, 2)
					v_g.sfx("tick")
					var _action173 = func():
						zone(v_g, v_x, v_y, 36, {"warn": 0.95, "active": 0.22, "color": "#c9b8ff", "style": "blast"})
					v_g.later(0.7, _action173)
				v_g.later(0.42, _action172)
				var _action174 = func():
					v_g.shake(6)
					v_g.flashScreen("#dde9ff", 0.27)
					v_g.fxRing(v_b.get("x"), v_b.get("y"), "#dfd4ff", 145, 0.6, 4)
					v_g.sfx("chime")
					ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 18), 123, (v_n * 0.22), {"kind": "star", "color": "#ded7ff", "stopAt": 0.62, "releaseAt": 1.22, "release": "aim", "releaseSpeed": 158, "life": 6})
					var v_count = max(2, dense(v_g, 29))
					var v_travel = (v_depth / float(205))
					var v_pause = 0.31
					for v_i in range(int(0), ceili(v_count), 1):
						var v_x = (17 + (((v_g.width - 34) * v_i) / float((v_count - 1))))
						var v_dx = (v_x - v_b.get("x"))
						if (abs(v_dx) < v_opening):
							continue
						var v_speed = ((_len(v_dx, v_depth) / float(v_travel)) / float(v_g.enemyProjectileSpeedScale()))
						shoot(v_g, v_b.get("x"), v_b.get("y"), atan2(v_depth, v_dx), v_speed, {"kind": ("knife" if (fmod(v_i, 3) == 0) else "crystal"), "color": ("#eadcff" if (fmod(v_i, 3) == 0) else "#a4ddff"), "stopAt": v_travel, "releaseAt": (v_travel + v_pause), "release": "reverse", "releaseSpeed": v_speed, "life": ((v_travel + v_pause) + 0.3)})
					for v_k in range(int(0), ceili(4), 1):
						var _action175 = func():
							fan(v_g, v_b.get("x"), (v_b.get("y") + 12), 3, 150, 0.13, aimAt(v_g, v_b.get("x"), (v_b.get("y") + 12)), {"kind": "needle", "color": "#e6ecff"})
							v_g.sfx("tick")
						v_g.later((0.25 + (v_k * cadence(v_g, 0.5))), _action175)
					var _action176 = func():
						v_g.fxRing(((v_b.get("x") - v_opening) - 34), v_targetY, "#aadfff", 59, 0.42, 3)
						v_g.fxRing(((v_b.get("x") + v_opening) + 34), v_targetY, "#dec7ff", 59, 0.42, 3)
						v_g.sfx("tick")
					v_g.later((v_travel + v_pause), _action176)
				v_g.later(v_warn, _action174)
			v_g.later((v_travelTime + 0.03), _action171)
			var _action177 = func():
				var v_y = (v_b.get("y") + 15)
				stack(v_g, v_b.get("x"), v_y, 4, aimAt(v_g, v_b.get("x"), v_y), 172, 26, {"kind": "star", "color": "#f1eaff", "life": 4.42})
			v_g.later((v_period * 0.8), _action177)
		every(v_s, "rewind", v_t, v_period, _action170, 0.57)
	return {8: [{"name": "황금 비늘", "time": 40, "backdrop": "gold", "anchored": true, "start": _action111, "tick": _action112}, {"name": "드래곤 윙", "time": 42, "backdrop": "gold", "anchored": true, "start": _action117, "tick": _action118}, {"name": "태양의 보물", "time": 44, "backdrop": "ember", "anchored": true, "start": _action124, "tick": _action125}], 10: [{"name": "대지의 맥동", "time": 41, "backdrop": "earth", "anchored": true, "start": _action131, "tick": _action132}, {"name": "끊어진 사슬", "time": 43, "backdrop": "abyss", "anchored": true, "start": _action138, "tick": _action139}, {"name": "거인의 각성", "time": 45, "backdrop": "earth", "anchored": true, "start": _action145, "tick": _action146}], 11: [{"name": "시계의 정원", "time": 41, "backdrop": "clock", "anchored": true, "start": _action151, "tick": _action152}, {"name": "정지한 문장", "time": 43, "backdrop": "stars", "anchored": true, "start": _action160, "tick": _action161}, {"name": "다시 흐르는 시간", "time": 45, "backdrop": "clock", "anchored": true, "start": _action168, "tick": _action169}]}

