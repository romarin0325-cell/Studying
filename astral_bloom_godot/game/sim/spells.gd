extends "res://sim/spells_event.gd"
## Astral Bloom · spells rules. GDScript port from 9f748e4a.

var SPELL_TIME = 40
var BOSS_TOTAL_HP = [14000, 16000, 18500, 20500, 22500, 25000, 30000]
var EVENT_TOTAL_HP = 23000
var CARD_WEIGHT = [0.3, 0.33, 0.37]
func bossCardHp(v_stage = null, v_index = null):
	var v_total = (EVENT_TOTAL_HP if (v_stage >= 7) else _fallback(_lookup(BOSS_TOTAL_HP, v_stage), _lookup(BOSS_TOTAL_HP, 0)))
	return floori((v_total * _fallback(_lookup(CARD_WEIGHT, v_index), 0.33)) + 0.5)

func clampX(v_x = null):
	return max(12, min(438, v_x))

func big(v_g = null, v_b = null, v_color = null, v_seconds = 0.85, v_radius = 100):
	v_g.charge(v_b.get("x"), v_b.get("y"), v_color, v_seconds, v_radius, v_b)
	v_g.sfx("charge")

func impact(v_g = null, v_color = null, v_shake = 7, v_flash = 0.22):
	v_g.shake(v_shake)
	v_g.flashScreen(v_color, v_flash)
	v_g.sfx("boom")

var RAINBOW = ["#ff6b81", "#ffa94d", "#ffe066", "#69db7c", "#4dabf7", "#8c7bff", "#e599f7"]
var MAJIN = _make_MAJIN()
func _make_MAJIN():
	var _action178 = func(v_g = null):
		v_g.bossMove(225, 140, 0.8)
	var _action179 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action180 = func(v_n = null):
			var v_dir = ((-1) if fmod(v_n, 2) else 1)
			var v_base = aimAt(v_g, v_b.get("x"), v_b.get("y"))
			big(v_g, v_b, "#9ff4ff", 0.9, 90)
			for v_i in range(int((-1)), floori(1) + 1, 1):
				laser(v_g, v_b.get("x"), v_b.get("y"), (v_base + (v_i * 0.72)), {"follow": v_b, "warn": 0.95, "active": 2.4, "width": 20, "rot": (v_dir * 0.32), "color": "#8ff0ff"})
			var _action181 = func():
				v_g.shake(5)
				v_g.flashScreen("#bff8ff", 0.16)
			v_g.later(0.95, _action181)
		every(v_s, "beam", v_t, cadence(v_g, 4.6), _action180, 0.4)
		var _action182 = func(v_n = null):
			return fan(v_g, v_b.get("x"), (v_b.get("y") + 20), dense(v_g, 5), (140 + (fmod(v_n, 3) * 18)), 0.17, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "rice", "color": "#c9f8ff"})
		every(v_s, "rice", v_t, cadence(v_g, 0.8), _action182, 1.6)
		var _action183 = func(v_n = null):
			return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 14), 80, (v_n * 0.21), {"kind": "crystal", "color": "#7de4f5"})
		every(v_s, "snow", v_t, cadence(v_g, 1.6), _action183, 2.2)
	var _action184 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var v_cols = ["#ff8fb1", "#a6ffbf", "#8fd8ff"]
		var _action185 = func(v_n = null):
			var v_cnt = dense(v_g, 15)
			for v_i in range(int(0), ceili(v_cnt), 1):
				shoot(v_g, v_b.get("x"), v_b.get("y"), ((v_n * 0.37) + ((v_i * TAU) / float(v_cnt))), 170, {"kind": "crystal", "color": _lookup(v_cols, fmod(v_i, 3)), "stopAt": 0.55, "releaseAt": 1.2, "release": "aim", "releaseSpread": ((fmod(v_i, 3) - 1) * 0.16), "releaseSpeed": (150 + (fmod(v_i, 3) * 25))})
			v_g.fxRing(v_b.get("x"), v_b.get("y"), "#e8fbff", 110, 0.45, 3)
			v_g.sfx("chime")
		every(v_s, "prism", v_t, cadence(v_g, 1.9), _action185, 0.3)
		var _action186 = func(v_n = null):
			return shoot(v_g, v_b.get("x"), v_b.get("y"), (v_n * 0.53), 95, {"kind": "small", "color": "#dffaff"})
		every(v_s, "dust", v_t, cadence(v_g, 0.2), _action186, 1)
		var _action187 = func():
			big(v_g, v_b, "#ffffff", 0.9, 110)
			var _action188 = func():
				var _action189 = func(v_c = null, v_k = null):
					return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 22), (120 + (v_k * 28)), (v_k * 0.09), {"kind": "rice", "color": v_c})
				_each(v_cols, _action189)
				impact(v_g, "#e8fbff")
			v_g.later(0.9, _action188)
		every(v_s, "burst", v_t, cadence(v_g, 7), _action187, 3.5)
	var _action190 = func(v_g = null):
		v_g.bossMove(225, 175, 1)
	var _action191 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action192 = func(v_n = null):
			var v_R = 150
			var v_r = 60
			var v_rot = (((-PI) / float(2)) + (v_n * 0.31))
			var v_pts = []
			var v_per = dense(v_g, 5)
			for v_k in range(int(0), ceili(10), 1):
				var v_rad = (v_r if fmod(v_k, 2) else v_R)
				var v_a = (v_rot + ((v_k * PI) / float(5)))
				v_pts.append({"x": (v_b.get("x") + (cos(v_a) * v_rad)), "y": (v_b.get("y") + (sin(v_a) * v_rad))})
			for v_k in range(int(0), ceili(10), 1):
				var v_A = _lookup(v_pts, v_k)
				var v_B = _lookup(v_pts, fmod((v_k + 1), 10))
				for v_j in range(int(0), ceili(v_per), 1):
					var v_q = (v_j / float(v_per))
					var v_x = (v_A.get("x") + ((v_B.get("x") - v_A.get("x")) * v_q))
					var v_y = (v_A.get("y") + ((v_B.get("y") - v_A.get("y")) * v_q))
					var v_out = atan2((v_y - v_b.get("y")), (v_x - v_b.get("x")))
					shoot(v_g, v_x, v_y, v_out, 0, {"kind": "star", "color": ("#ffffff" if fmod(v_k, 2) else "#7de4f5"), "delay": (0.25 + (((v_k * v_per) + v_j) * 0.012)), "stopAt": 0, "armAt": 1.25, "releaseAt": 1.55, "release": v_out, "releaseSpeed": (85 + (0 if fmod(v_k, 2) else 45))})
			v_g.sfx("chime")
			var _action193 = func():
				return impact(v_g, "#bff8ff", 6, 0.18)
			v_g.later(1.55, _action193)
		every(v_s, "star", v_t, cadence(v_g, 5.2), _action192, 0.3)
		var _action194 = func(v_n = null):
			for v_k in range(int(0), ceili(5), 1):
				laser(v_g, v_b.get("x"), v_b.get("y"), (((((-PI) / float(2)) + (PI / float(5))) + ((v_k * TAU) / float(5))) + (v_n * 0.31)), {"follow": v_b, "warn": 1, "active": 1.6, "width": 14, "rot": ((1 if fmod(v_n, 2) else (-1)) * 0.22), "color": "#bff8ff"})
		every(v_s, "pent", v_t, cadence(v_g, 5.2), _action194, 2.8)
		var _action195 = func():
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 3), 190, 0.2, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "rice", "color": "#e9fdff"})
		every(v_s, "rice", v_t, cadence(v_g, 1.1), _action195, 1.2)
	return [{"name": "아이스빔", "declare": "광선 셋. 회전을 개시한다.", "time": 40, "backdrop": "prism", "start": _action178, "tick": _action179}, {"name": "프리즘 세례", "declare": "정지 완료. 결정 분해 개시.", "time": 40, "backdrop": "prism", "tick": _action184}, {"name": "파괴의 형태", "declare": "별의 형상 재현. 소원은 공란.", "time": 45, "backdrop": "prism", "anchored": true, "start": _action190, "tick": _action191}]

func HEART(v_q = null):
	return {"x": (16 * (sin(v_q) ** 3)), "y": (-((((13 * cos(v_q)) - (5 * cos((2 * v_q)))) - (2 * cos((3 * v_q)))) - cos((4 * v_q))))}

var LOVE = _make_LOVE()
func _make_LOVE():
	var _action196 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action197 = func(v_n = null):
			var v_lane = (70 + fmod((v_n * 157), 310))
			for v_x in range(int(40), floori(410) + 1, 74):
				if (abs((v_x - v_lane)) >= 70):
					column(v_g, v_x, 34, {"warn": 1.1, "active": 0.5, "color": "#ffd6ea", "style": "holy"})
			v_g.sfx("charge")
			var _action198 = func():
				v_g.shake(4)
				v_g.flashScreen("#fff0f8", 0.14)
			v_g.later(1.1, _action198)
		every(v_s, "rays", v_t, cadence(v_g, 3.6), _action197, 0.5)
		var _action199 = func(v_n = null):
			for v_side in [(-1), 1]:
				shoot(v_g, v_b.get("x"), v_b.get("y"), ((PI / float(2)) + (v_side * (0.4 + (sin((v_n * 0.45)) * 0.5)))), 130, {"kind": "heart", "color": "#ff9ccc", "turn": ((-v_side) * 0.35)})
		every(v_s, "hearts", v_t, cadence(v_g, 0.5), _action199, 1)
		var _action200 = func():
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 7), 150, 0.13, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "heart", "color": "#ffffff"})
		every(v_s, "aim", v_t, cadence(v_g, 1.8), _action200, 2)
	var _action201 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action202 = func(v_n = null):
			var v_cnt = dense(v_g, 16)
			var v_R = min(330, (v_g.height * 0.4))
			for v_i in range(int(0), ceili(v_cnt), 1):
				var v_a = ((v_n * 0.2) + ((v_i * TAU) / float(v_cnt)))
				var v_x = (v_b.get("x") + (cos(v_a) * v_R))
				var v_y = (v_b.get("y") + ((sin(v_a) * v_R) * 1.2))
				if (((v_y < 20) or (v_x < 10)) or (v_x > 440)):
					continue
				shoot(v_g, v_x, v_y, (v_a + PI), 0, {"kind": "heart", "color": ("#ff9ccc" if fmod(v_i, 2) else "#ffd6ea"), "delay": 0.45, "attract": {"follow": v_b, "force": 120}, "life": 8})
			v_g.fxRing(v_b.get("x"), v_b.get("y"), "#ffb4da", v_R, 0.8, 3)
			v_g.sfx("whoosh")
		every(v_s, "drain", v_t, cadence(v_g, 2.4), _action202, 0.2)
		var _action203 = func(v_n = null):
			return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 12), 110, (v_n * 0.26), {"kind": "orb", "color": "#ff7fb8"})
		every(v_s, "pulse", v_t, cadence(v_g, 1.25), _action203, 0.8)
		var _action204 = func():
			big(v_g, v_b, "#ffc2e0")
			var _action205 = func():
				for v_k in range(int(0), ceili(3), 1):
					var _action206 = func():
						return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 9), (170 + (v_k * 20)), 0.1, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "heart", "color": "#ff5f9f"})
					v_g.later((v_k * 0.18), _action206)
				impact(v_g, "#ffd6ea", 6, 0.16)
			v_g.later(0.85, _action205)
		every(v_s, "kiss", v_t, cadence(v_g, 6), _action204, 3)
	var _action207 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action208 = func(v_n = null):
			var v_cx = v_g.player.get("x")
			var v_cy = v_g.player.get("y")
			var v_R = 200
			var v_cnt = dense(v_g, 34)
			var v_gapA = ((((-PI) / float(2)) + (0.9 if fmod(v_n, 2) else (-0.9))) + ((v_g.random() - 0.5) * 0.6))
			for v_i in range(int(0), ceili(v_cnt), 1):
				var v_a = ((v_i * TAU) / float(v_cnt))
				if (abs(atan2(sin((v_a - v_gapA)), cos((v_a - v_gapA)))) < 0.42):
					continue
				shoot(v_g, (v_cx + (cos(v_a) * v_R)), (v_cy + (sin(v_a) * v_R)), (v_a + PI), 0, {"kind": "heart", "color": "#ffc2e0", "delay": 0.6, "stopAt": 0, "releaseAt": 1.2, "release": (v_a + PI), "releaseSpeed": 50, "turn": 0.12, "life": 8})
			v_g.fxRing(v_cx, v_cy, "#ffb4da", v_R, 0.7, 4)
			v_g.sfx("chime")
		every(v_s, "cage", v_t, cadence(v_g, 4.4), _action208, 0.5)
		var _action209 = func(v_n = null):
			big(v_g, v_b, "#ff5f9f", 0.7, 80)
			var _action210 = func():
				var v_cnt = dense(v_g, 30)
				for v_i in range(int(0), ceili(v_cnt), 1):
					var v_h = HEART(((v_i / float(v_cnt)) * TAU))
					var v_a = (atan2(v_h.get("y"), v_h.get("x")) + ((0.25 if fmod(v_n, 2) else (-0.25)) * 0))
					var v_sp = (_len(v_h.get("x"), v_h.get("y")) * 7)
					shoot(v_g, v_b.get("x"), v_b.get("y"), v_a, v_sp, {"kind": "heart", "color": ("#ff5f9f" if fmod(v_i, 3) else "#ffffff"), "life": 9})
				impact(v_g, "#ffd6ea", 6, 0.15)
			v_g.later(0.7, _action210)
		every(v_s, "heart", v_t, cadence(v_g, 4.4), _action209, 2.7)
		var _action211 = func():
			return shoot(v_g, v_b.get("x"), v_b.get("y"), aimAt(v_g, v_b.get("x"), v_b.get("y")), 175, {"kind": "orb", "color": "#ffffff"})
		every(v_s, "aim", v_t, cadence(v_g, 1.3), _action211, 1.4)
	return [{"name": "홀리 레이", "declare": "고개 들어요. 제 빛이 내려와요.", "time": 40, "backdrop": "rose", "tick": _action196}, {"name": "소울 드레인", "declare": "마음은 결국 제게 돌아와요.", "time": 40, "backdrop": "rose", "tick": _action201}, {"name": "더 홀리", "declare": "조금 더 가까이… 거기 있어요.", "time": 45, "backdrop": "rose", "tick": _action207}]

var CURSE = _make_CURSE()
func _make_CURSE():
	var _action212 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action213 = func(v_n = null):
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 9), (150 + (fmod(v_n, 3) * 20)), 0.12, (aimAt(v_g, v_b.get("x"), v_b.get("y")) + (0.5 if fmod(v_n, 2) else (-0.5))), {"kind": "knife", "color": _lookup(RAINBOW, fmod(v_n, 7)), "turn": (((-1) if fmod(v_n, 2) else 1) * 0.5)})
		every(v_s, "frame", v_t, cadence(v_g, 0.95), _action213, 0.4)
		var _action214 = func(v_n = null):
			var v_gap = (70 + fmod((v_n * 131), 310))
			for v_x in range(int(25), floori(425) + 1, 30):
				if (abs((v_x - v_gap)) < 45):
					continue
				var v_c = (floori((v_x / float(30)) + 0.5) + v_n)
				shoot(v_g, v_x, (-10), (PI / float(2)), 95, {"kind": "crystal", "color": _lookup(RAINBOW, fmod(v_c, 7))})
				shoot(v_g, v_x, (-40), (PI / float(2)), 95, {"kind": "crystal", "color": _lookup(RAINBOW, fmod((v_c + 3), 7))})
			v_g.sfx("chime")
		every(v_s, "pane", v_t, cadence(v_g, 3.2), _action214, 2)
		var _action215 = func():
			big(v_g, v_b, "#ffffff", 0.8, 90)
			var _action216 = func():
				for v_k in range(int(0), ceili(7), 1):
					ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 7), (120 + (v_k * 9)), ((v_k * TAU) / float(49)), {"kind": "crystal", "color": _lookup(RAINBOW, v_k)})
				impact(v_g, "#f3e6ff", 6, 0.2)
			v_g.later(0.8, _action216)
		every(v_s, "shatter", v_t, cadence(v_g, 6.4), _action215, 4.2)
	var _action217 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var v_c = ((225 + (sin((v_t * 0.5)) * 115)) + (sin((v_t * 1.27)) * 28))
		var v_half = max(58, (92 - (v_t * 0.6)))
		var _action218 = func(v_n = null):
			if (fmod(v_n, 9) == 4):
				return
			for v_side in [(-1), 1]:
				shoot(v_g, (v_c + (v_side * v_half)), (-6), (PI / float(2)), 200, {"kind": "rice", "color": ("#cea1ff" if (v_side < 0) else "#ffc9f0")})
				shoot(v_g, (v_c + (v_side * (v_half + 18))), (-6), (PI / float(2)), 200, {"kind": "small", "color": "#ffffff"})
		every(v_s, "wall", v_t, cadence(v_g, 0.14), _action218)
		var _action219 = func():
			var v_x = (10 + (v_g.random() * 430))
			if (abs((v_x - v_c)) > (v_half + 40)):
				shoot(v_g, v_x, (-6), ((PI / float(2)) + ((v_g.random() - 0.5) * 0.3)), 120, {"kind": "small", "color": "#9a76cf"})
		every(v_s, "ash", v_t, cadence(v_g, 0.3), _action219)
		var _action220 = func():
			v_g.charge(v_b.get("x"), v_b.get("y"), "#e6ccff", 0.45, 60, v_b)
			var _action221 = func():
				return stack(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 4), aimAt(v_g, v_b.get("x"), v_b.get("y")), 190, 30, {"kind": "knife", "color": "#ffffff"})
			v_g.later(0.45, _action221)
		every(v_s, "knife", v_t, cadence(v_g, 1.7), _action220, 1.5)
	var _action222 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var v_k = fmod(floori((v_t / float(2.2))), 7)
		var v_mods = [{}, {"accel": 60, "max": 240}, {"turn": 0.6}, {"turn": (-0.6)}, {"wave": {"amp": 60, "freq": 5}}, {"accel": (-45), "min": 45}, {"gravity": 30}]
		var _action223 = func(v_n = null):
			var v_a = ((v_n * 0.37) * ((-1) if fmod(v_k, 2) else 1))
			for v_arm in range(int(0), ceili(3), 1):
				shoot(v_g, v_b.get("x"), v_b.get("y"), (v_a + ((v_arm * TAU) / float(3))), 120, {"kind": ("rice" if fmod(v_k, 2) else "orb"), "color": _lookup(RAINBOW, v_k)}.merged(_lookup(v_mods, v_k), true))
		every(v_s, "sp", v_t, cadence(v_g, 0.1), _action223, 0.5)
		var _action224 = func(v_n = null):
			big(v_g, v_b, "#ffffff", 1.1, 120)
			for v_i in range(int(0), ceili(7), 1):
				laser(v_g, v_b.get("x"), v_b.get("y"), ((PI / float(2)) + ((v_i - 3) * 0.32)), {"follow": v_b, "warn": 1.1, "active": 1.4, "width": 12, "rot": ((1 if fmod(v_n, 2) else (-1)) * 0.25), "color": _lookup(RAINBOW, v_i)})
			var _action225 = func():
				return impact(v_g, "#ffffff", 8, 0.22)
			v_g.later(1.1, _action225)
		every(v_s, "seven", v_t, cadence(v_g, 7), _action224, 3)
	return [{"name": "프레임 샷", "declare": "어느 빛깔에 먼저 베일까?", "time": 40, "backdrop": "glass", "tick": _action212}, {"name": "금단의 회랑", "declare": "틈이 보였어? 벌써 옮겼는데.", "time": 42, "backdrop": "glass", "tick": _action217}, {"name": "아포칼립스", "declare": "일곱 빛 중에 네 마지막을 골라 봐.", "time": 45, "backdrop": "glass", "tick": _action222}]

var FLORA = _make_FLORA()
func _make_FLORA():
	var _action226 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var v_arms = dense(v_g, 4)
		var _action227 = func(v_n = null):
			for v_k in range(int(0), ceili(v_arms), 1):
				shoot(v_g, v_b.get("x"), v_b.get("y"), ((v_n * 0.23) + ((v_k * TAU) / float(v_arms))), 115, {"kind": "petal", "color": "#ffb4de", "turn": 0.38, "life": 7})
		every(v_s, "a", v_t, cadence(v_g, 0.18), _action227, 0.3)
		var _action228 = func(v_n = null):
			for v_k in range(int(0), ceili(v_arms), 1):
				shoot(v_g, v_b.get("x"), v_b.get("y"), ((((-v_n) * 0.23) + ((v_k * TAU) / float(v_arms))) + 0.4), 115, {"kind": "petal", "color": "#b4ffd7", "turn": (-0.38), "life": 7})
		every(v_s, "b", v_t, cadence(v_g, 0.18), _action228, 0.39)
		var _action229 = func():
			big(v_g, v_b, "#ffe0f0", 0.7, 80)
			var _action230 = func():
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 24), 150, 0, {"kind": "petal", "color": "#ffffff"})
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#ffd6ee", 140, 0.5, 4)
				v_g.sfx("chime")
			v_g.later(0.7, _action230)
		every(v_s, "bloom", v_t, cadence(v_g, 5), _action229, 2.5)
	var _action231 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action232 = func(v_n = null):
			var v_nearPlayer = (fmod(v_n, 3) == 2)
			var v_ang = (v_n * 2.4)
			var v_x = (clampX((v_g.player.get("x") + (cos(v_ang) * 95))) if v_nearPlayer else (50 + fmod((v_n * 137), 350)))
			var v_y = (max(120, ((v_g.player.get("y") + (sin(v_ang) * 80)) - 40)) if v_nearPlayer else (150 + fmod((v_n * 89), max(160, (v_g.height * 0.38)))))
			var v_seed = shoot(v_g, v_b.get("x"), v_b.get("y"), atan2((v_y - v_b.get("y")), (v_x - v_b.get("x"))), (_len((v_x - v_b.get("x")), (v_y - v_b.get("y"))) / float(0.9)), {"kind": "big", "color": "#ffc6e6", "stopAt": 0.9, "releaseAt": 99, "life": 2.2})
			var _action233 = func():
				if v_seed.get("dead"):
					return
				v_seed.dead = true
				ring(v_g, v_seed.get("x"), v_seed.get("y"), dense(v_g, 10), 85, (v_n * 0.3), {"kind": "petal", "color": ("#ffffff" if v_nearPlayer else "#ffb4de")})
				v_g.fxBurst(v_seed.get("x"), v_seed.get("y"), "#ffd6ee", 34)
				v_g.sfx("pop")
			v_g.later(1.9, _action233)
		every(v_s, "seed", v_t, cadence(v_g, 1), _action232)
		var _action234 = func(v_n = null):
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 3), 120, 0.25, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "rice", "color": "#9df2c5", "wave": {"amp": 40, "freq": 4}})
		every(v_s, "vine", v_t, cadence(v_g, 1.6), _action234, 0.8)
	var _action235 = func(v_g = null):
		v_g.bossMove(225, 170, 1)
	var _action236 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action237 = func(v_n = null):
			var v_petals = (5 + fmod(v_n, 3))
			var v_cnt = dense(v_g, 40)
			var v_rot = (v_n * 0.4)
			for v_i in range(int(0), ceili(v_cnt), 1):
				var v_q = ((v_i / float(v_cnt)) * TAU)
				var v_rr = (0.3 + (0.7 * abs(cos(((v_petals * v_q) / float(2))))))
				shoot(v_g, v_b.get("x"), v_b.get("y"), (v_q + v_rot), (155 * v_rr), {"kind": "petal", "color": ("#ffffff" if (v_rr > 0.82) else "#ffb4de")})
			v_g.fxRing(v_b.get("x"), v_b.get("y"), "#ffd6ee", 90, 0.45, 3)
			v_g.sfx("chime")
		every(v_s, "bloom", v_t, cadence(v_g, 2.6), _action237, 0.4)
		var _action238 = func():
			big(v_g, v_b, "#fff0f8", 1, 120)
			var _action239 = func():
				shoot(v_g, v_b.get("x"), v_b.get("y"), aimAt(v_g, v_b.get("x"), v_b.get("y")), 70, {"kind": "giant", "color": "#ffd6ee", "split": {"at": 1.6, "near": 130, "count": dense(v_g, 20), "speed": 120, "kind": "petal", "color": "#ff8cc6"}})
				impact(v_g, "#fff0f8", 6, 0.18)
			v_g.later(1, _action239)
		every(v_s, "giant", v_t, cadence(v_g, 7.8), _action238, 4)
		var _action240 = func():
			return shoot(v_g, v_b.get("x"), v_b.get("y"), aimAt(v_g, v_b.get("x"), v_b.get("y")), 185, {"kind": "rice", "color": "#9df2c5"})
		every(v_s, "vine", v_t, cadence(v_g, 1.2), _action240, 1.1)
	return [{"name": "꽃잎의 윤무", "declare": "엇갈려도 함께 춤출 수 있어요.", "time": 40, "backdrop": "garden", "tick": _action226}, {"name": "봄의 미로", "declare": "발끝의 씨앗도 곧 꽃이 되어요.", "time": 42, "backdrop": "garden", "tick": _action231}, {"name": "만개", "declare": "이제 온 뜰이 한 송이예요.", "time": 45, "backdrop": "garden", "anchored": true, "start": _action235, "tick": _action236}]

var SEA = _make_SEA()
func _make_SEA():
	var _action241 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action242 = func(v_n = null):
			var v_a = (aimAt(v_g, v_b.get("x"), v_b.get("y")) + (0.25 if fmod(v_n, 2) else (-0.25)))
			v_g.charge(v_b.get("x"), v_b.get("y"), "#c8f6ff", 0.35, 50, v_b)
			var _action243 = func():
				stack(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 6), v_a, 170, 30, {"kind": "needle", "color": "#e6fbff", "stopAt": 1.3, "releaseAt": 1.85, "release": "reverse", "releaseSpeed": 150})
				v_g.sfx("whoosh")
			v_g.later(0.35, _action243)
		every(v_s, "spear", v_t, cadence(v_g, 1.4), _action242, 0.5)
		var _action244 = func(v_n = null):
			var v_left = (fmod(v_n, 2) == 0)
			shoot(v_g, ((-5) if v_left else 455), (90 + fmod((v_n * 97), max(200, (v_g.height * 0.45)))), (0 if v_left else PI), 90, {"kind": "bubble", "color": "#77e6ff", "wave": {"amp": 50, "freq": 3}})
		every(v_s, "current", v_t, cadence(v_g, 0.4), _action244, 0.2)
		var _action245 = func():
			big(v_g, v_b, "#9ff0ff")
			var _action246 = func():
				for v_o in [(-0.35), 0, 0.35]:
					stack(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 7), (aimAt(v_g, v_b.get("x"), v_b.get("y")) + v_o), 150, 26, {"kind": "needle", "color": "#ffffff"})
				impact(v_g, "#c8f6ff", 6, 0.16)
			v_g.later(0.85, _action246)
		every(v_s, "trident", v_t, cadence(v_g, 6), _action245, 3)
	var _action247 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action248 = func():
			var v_px = v_g.player.get("x")
			var v_py = v_g.player.get("y")
			laser(v_g, (-10), v_py, 0, {"warn": 1, "active": 0.6, "width": 26, "length": 480, "color": "#9ff0ff"})
			laser(v_g, v_px, (-10), (PI / float(2)), {"warn": 1, "active": 0.6, "width": 26, "length": (v_g.height + 20), "color": "#9ff0ff"})
			v_g.sfx("charge")
			var _action249 = func():
				v_g.shake(6)
				for v_k in range(int(0), ceili(4), 1):
					stack(v_g, v_px, v_py, dense(v_g, 4), ((v_k * PI) / float(2)), 110, 45, {"kind": "bubble", "color": "#d5fbff"})
			v_g.later(1, _action249)
		every(v_s, "cross", v_t, cadence(v_g, 3.2), _action248, 0.5)
		var _action250 = func(v_n = null):
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 4), 130, 0.3, ((PI / float(2)) + (sin((v_n * 0.5)) * 0.6)), {"kind": "orb", "color": "#77e6ff"})
		every(v_s, "tide", v_t, cadence(v_g, 0.9), _action250, 1.5)
	var _action251 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action252 = func(v_n = null):
			var v_surge = (fmod(v_n, 4) == 3)
			var v_gap = (70 + fmod(((v_n * 149) + 40), 310))
			var v_cnt = 19
			var _action253 = func(v_gx = null, v_dy = null):
				for v_i in range(int(0), floori(v_cnt) + 1, 1):
					var v_x = (v_i * 24)
					if (abs((v_x - v_gx)) < 48):
						continue
					shoot(v_g, v_x, (((-10) - v_dy) - (sin((v_i * 0.5)) * 12)), (PI / float(2)), 105, {"kind": ("orb" if fmod(v_i, 3) else "bubble"), "color": ("#77e6ff" if fmod(v_i, 2) else "#d5fbff"), "wave": {"amp": 26, "freq": 2.2}})
			var v_wall = _action253
			_invoke(v_wall, [v_gap, 0])
			if v_surge:
				big(v_g, v_b, "#d5fbff", 0.6, 80)
				_invoke(v_wall, [clampX((v_gap + ((-100) if (v_gap > 225) else 100))), 70])
				var _action254 = func():
					return impact(v_g, "#c8f6ff", 7, 0.15)
				v_g.later(0.6, _action254)
			v_g.sfx("whoosh")
		every(v_s, "wave", v_t, cadence(v_g, 2.3), _action252, 0.3)
		var _action255 = func():
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 4), 120, 0.35, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "bubble", "color": "#b4f2ff", "ricochet": 3})
		every(v_s, "spray", v_t, cadence(v_g, 1.3), _action255, 1)
	return [{"name": "해류의 창", "declare": "창끝이 돌아올 때까지 버텨라.", "time": 40, "backdrop": "sea", "tick": _action241}, {"name": "해신의 십자", "declare": "두 물길이 만날 곳에 네가 있구나.", "time": 42, "backdrop": "sea", "tick": _action247}, {"name": "대해일", "declare": "파도에 난 길을 읽을 수 있느냐?", "time": 45, "backdrop": "sea", "tick": _action251}]

var DEMON = _make_DEMON()
func _make_DEMON():
	var _action256 = func(v_g = null):
		v_g.bossMove(225, 190, 1)
	var _action257 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action258 = func(v_n = null):
			var v_a = (v_n * 2.39996)
			var v_R = 420
			var v_x = (v_b.get("x") + (cos(v_a) * v_R))
			var v_y = (v_b.get("y") + ((sin(v_a) * v_R) * 0.9))
			if (v_y < (-20)):
				return
			shoot(v_g, clampX(v_x), min((v_g.height - 10), v_y), 0, 0, {"kind": "star", "color": "#ffd6ff", "delay": 0.35, "attract": {"follow": v_b, "force": 90}, "life": 8})
		every(v_s, "pull", v_t, cadence(v_g, 0.14), _action258, 0.3)
		var _action259 = func(v_n = null):
			return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 18), 95, (v_n * 0.17), {"kind": "orb", "color": "#ed9bff"})
		every(v_s, "ring", v_t, cadence(v_g, 1.6), _action259, 0.8)
		var _action260 = func():
			big(v_g, v_b, "#2a0d3a", 1, 140)
			var _action261 = func():
				for v_k in range(int(0), ceili(3), 1):
					ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 26), (90 + (v_k * 30)), (v_k * 0.12), {"kind": ("big" if (v_k == 1) else "orb"), "color": ("#6b2a8f" if (v_k == 1) else "#ed9bff")})
				impact(v_g, "#ffd6ff", 9, 0.25)
			v_g.later(1, _action261)
		every(v_s, "eclipse", v_t, cadence(v_g, 6), _action260, 3)
	var _action262 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action263 = func(v_n = null):
			var v_dir = (1 if fmod(v_n, 2) else (-1))
			big(v_g, v_b, "#ffd1ff", 1.1, 120)
			for v_i in range(int(0), ceili(8), 1):
				laser(v_g, v_b.get("x"), v_b.get("y"), (((v_i * TAU) / float(8)) + (v_n * 0.2)), {"follow": v_b, "warn": 1.25, "active": 3, "width": 14, "rot": (v_dir * 0.31), "color": ("#ffd1ff" if fmod(v_i, 2) else "#b66bff")})
			var _action264 = func():
				return impact(v_g, "#ffd1ff", 8, 0.2)
			v_g.later(1.25, _action264)
		every(v_s, "crown", v_t, cadence(v_g, 5), _action263, 0.5)
		var _action265 = func(v_n = null):
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 3), 160, 0.2, (aimAt(v_g, v_b.get("x"), v_b.get("y")) + (sin((v_n * 0.7)) * 0.4)), {"kind": "knife", "color": "#ffffff"})
		every(v_s, "kn", v_t, cadence(v_g, 0.45), _action265, 1.6)
	var _action266 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action267 = func(v_n = null):
			var v_cx = v_g.player.get("x")
			var v_cy = v_g.player.get("y")
			var v_R = 260
			var v_cnt = dense(v_g, 24)
			var v_T = 2.1
			var v_exit = (0.35 if (v_cx < 225) else (PI - 0.35))
			v_g.fxRing(v_cx, v_cy, "#ff6ad5", 36, 0.9, 3)
			for v_i in range(int(0), ceili(v_cnt), 1):
				var v_a = (((v_i * TAU) / float(v_cnt)) + (v_n * 0.11))
				if (abs(atan2(sin((v_a - v_exit)), cos((v_a - v_exit)))) < 0.3):
					continue
				shoot(v_g, (v_cx + (cos(v_a) * v_R)), (v_cy + (sin(v_a) * v_R)), (v_a + PI), (v_R / float(v_T)), {"kind": "rice", "color": ("#ed9bff" if fmod(v_i, 2) else "#ffffff"), "delay": 0.7})
			v_g.sfx("whoosh")
		every(v_s, "conv", v_t, cadence(v_g, 2.2), _action267, 0.4)
		var _action268 = func():
			return shoot(v_g, v_b.get("x"), v_b.get("y"), (aimAt(v_g, v_b.get("x"), v_b.get("y")) + ((v_g.random() - 0.5) * 0.6)), 75, {"kind": "giant", "color": "#6b2a8f", "split": {"near": 105, "at": 5, "count": dense(v_g, 12), "speed": 120, "kind": "orb", "color": "#ed9bff"}})
		every(v_s, "giant", v_t, cadence(v_g, 3.4), _action268, 1.8)
		var _action269 = func():
			big(v_g, v_b, "#ffffff", 1.1, 150)
			var _action270 = func():
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 40), 150, 0, {"kind": "rice", "color": "#ffffff", "gapAngle": aimAt(v_g, v_b.get("x"), v_b.get("y")), "gapWidth": 0.22})
				impact(v_g, "#ffd6ff", 10, 0.3)
			v_g.later(1.1, _action270)
		every(v_s, "end", v_t, cadence(v_g, 8), _action269, 4.6)
	return [{"name": "다크니스", "declare": "꺼져 가는 별을 보아라. 그것이 너희다.", "time": 40, "backdrop": "abyss", "anchored": true, "start": _action256, "tick": _action257}, {"name": "멸망의 왕관", "declare": "여덟 빛이 마지막 밤을 받든다.", "time": 42, "backdrop": "abyss", "tick": _action262}, {"name": "제노사이드", "declare": "한 점에 모여라. 함께 스러져라.", "time": 45, "backdrop": "abyss", "tick": _action266}]

var CREATOR = _make_CREATOR()
func _make_CREATOR():
	var _action271 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action272 = func(v_n = null):
			big(v_g, v_b, "#fff3c8", 1, 120)
			var v_side = ((-1) if fmod(v_n, 2) else 1)
			var v_base = ((PI / float(2)) + (v_side * 0.9))
			for v_i in range(int(0), ceili(5), 1):
				laser(v_g, v_b.get("x"), v_b.get("y"), (v_base + ((v_i - 2) * 0.24)), {"follow": v_b, "warn": 1.2, "active": 1.9, "width": 16, "rot": ((-v_side) * 0.42), "color": "#fff0b8"})
			var _action273 = func():
				return impact(v_g, "#fff8e0", 7, 0.22)
			v_g.later(1.2, _action273)
		every(v_s, "dawn", v_t, cadence(v_g, 4.4), _action272, 0.6)
		var _action274 = func(v_n = null):
			return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 20), (105 + (fmod(v_n, 2) * 25)), (v_n * 0.157), {"kind": "star", "color": ("#ffe1a3" if fmod(v_n, 2) else "#ffffff")})
		every(v_s, "stars", v_t, cadence(v_g, 0.62), _action274, 1)
	var _action275 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action276 = func(v_n = null):
			var v_lane = (60 + fmod((v_n * 173), 330))
			for v_x in range(int(30), floori(420) + 1, 48):
				if (abs((v_x - v_lane)) < 56):
					continue
				shoot(v_g, v_x, 34, (PI / float(2)), 0, {"kind": "sword", "color": "#fff4cf", "delay": 0.95, "accel": 520, "max": 560, "life": 5})
			v_g.sfx("charge")
			var _action277 = func():
				v_g.shake(4)
				v_g.sfx("whoosh")
			v_g.later(0.95, _action277)
		every(v_s, "swords", v_t, cadence(v_g, 2.6), _action276, 0.4)
		var _action278 = func(v_n = null):
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 5), 165, 0.16, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "knife", "color": "#ffe1a3"})
		every(v_s, "blades", v_t, cadence(v_g, 1.2), _action278, 1.4)
		var _action279 = func():
			big(v_g, v_b, "#ffffff", 1, 120)
			var v_x = v_g.player.get("x")
			column(v_g, clampX(v_x), 70, {"warn": 1.15, "active": 0.6, "color": "#fff0b8", "style": "holy"})
			var _action280 = func():
				return impact(v_g, "#fffbe8", 8, 0.25)
			v_g.later(1.15, _action280)
		every(v_s, "judge", v_t, cadence(v_g, 7.8), _action279, 5)
	var _action281 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action282 = func(v_n = null):
			var v_left = ((_num(v_g.player.get("x")) < 225) if (fmod(v_n, 3) == 2) else (fmod(v_n, 2) == 0))
			cell(v_g, (0 if v_left else 225), 0, 225, v_g.height, {"warn": 1.3, "active": 0.6, "color": "#fff0b8", "style": "judgment"})
			v_g.sfx("charge")
			var _action283 = func():
				impact(v_g, "#fffbe8", 8, 0.3)
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 16), 120, (v_n * 0.2), {"kind": "star", "color": "#ffe1a3"})
			v_g.later(1.3, _action283)
		every(v_s, "judge", v_t, cadence(v_g, 3.1), _action282, 0.8)
		var _action284 = func(v_n = null):
			return fan(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 2), 140, 0.5, ((PI / float(2)) + (sin((v_n * 0.9)) * 0.9)), {"kind": "orb", "color": "#ffffff"})
		every(v_s, "mercy", v_t, cadence(v_g, 0.7), _action284, 1.2)
	return [{"name": "앱솔루트 라이트", "declare": "빛이 처음 뻗던 날을 보렴.", "time": 42, "backdrop": "dawn", "tick": _action271}, {"name": "디바인 블레이드", "declare": "하늘의 검에도 길이 있단다.", "time": 44, "backdrop": "dawn", "tick": _action275}, {"name": "저지먼트", "declare": "어둠에도 네가 설 자리가 있단다.", "time": 48, "backdrop": "dawn", "tick": _action281}]

var CANDY = ["#ff8fc0", "#fff0a8", "#a8e6ff", "#c8f5c0"]
var HARMONY = _make_HARMONY()
func _make_HARMONY():
	var _action285 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action286 = func(v_n = null):
			var v_k = fmod(v_n, 3)
			if (v_k == 0):
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 18), 120, (v_n * 0.1), {"kind": "heart", "color": "#ff8fc0"})
				v_g.sfx("chime")
				v_g.fxRing(v_b.get("x"), v_b.get("y"), "#ffd6ea", 60, 0.3, 3)
			else:
				ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 9), (90 + (v_k * 15)), ((v_n * 0.1) + (v_k * 0.35)), {"kind": "small", "color": ("#fff0a8" if (v_k == 1) else "#a8e6ff"), "turn": (0.4 if (v_k == 1) else (-0.4))})
		every(v_s, "beat", v_t, cadence(v_g, 0.55), _action286, 0.4)
		var _action287 = func(v_n = null):
			return v_g.bossMove((130 if fmod(v_n, 2) else 320), (140 + (fmod(v_n, 3) * 20)), 1.1)
		every(v_s, "twirl", v_t, cadence(v_g, 3.3), _action287, 1)
		var _action288 = func():
			return fan(v_g, v_b.get("x"), v_b.get("y"), 3, 150, 0.2, aimAt(v_g, v_b.get("x"), v_b.get("y")), {"kind": "heart", "color": "#ff8fc0"})
		every(v_s, "step", v_t, cadence(v_g, 2.2), _action288, 1.6)
	var _action289 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action290 = func():
			for v_side in [(-1), 1]:
				shoot(v_g, (v_b.get("x") + (v_side * 20)), v_b.get("y"), ((PI / float(2)) + (v_side * 0.15)), 150, {"kind": "heart", "color": ("#ff9cc8" if (v_side < 0) else "#a8e6ff"), "wave": {"amp": (v_side * 160), "freq": 2.4}})
		every(v_s, "rib", v_t, cadence(v_g, 0.09), _action290, 0.4)
		var _action291 = func(v_n = null):
			return shoot(v_g, v_b.get("x"), v_b.get("y"), (aimAt(v_g, v_b.get("x"), v_b.get("y")) + ((v_g.random() - 0.5) * 0.5)), 85, {"kind": "big", "color": _lookup(CANDY, fmod(v_n, 4)), "split": {"near": 110, "at": 4, "count": dense(v_g, 10), "speed": 110, "kind": "heart"}})
		every(v_s, "mac", v_t, cadence(v_g, 1.9), _action291, 1)
	var _action292 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action293 = func(v_n = null):
			return shoot(v_g, v_b.get("x"), v_b.get("y"), (((-PI) / float(2)) + (sin((v_n * 0.31)) * 1.1)), (190 + fmod((v_n * 37), 60)), {"kind": ("star" if fmod(v_n, 2) else "small"), "color": _lookup(CANDY, fmod(v_n, 4)), "gravity": 110, "life": 9})
		every(v_s, "fount", v_t, cadence(v_g, 0.1), _action293, 0.5)
		var _action294 = func(v_n = null):
			return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 12), 100, (v_n * 0.3), {"kind": "heart", "color": "#ffb8d6"})
		every(v_s, "rings", v_t, cadence(v_g, 1.6), _action294, 1)
		var _action295 = func():
			return stack(v_g, v_b.get("x"), v_b.get("y"), 3, aimAt(v_g, v_b.get("x"), v_b.get("y")), 150, 30, {"kind": "star", "color": "#fff0a8"})
		every(v_s, "skewer", v_t, cadence(v_g, 3.6), _action295, 1.8)
		var _action296 = func():
			big(v_g, v_b, "#fff0a8", 0.8, 110)
			var _action297 = func():
				shoot(v_g, v_b.get("x"), v_b.get("y"), (PI / float(2)), 80, {"kind": "giant", "color": "#ffd6ea", "split": {"at": 1.3, "count": dense(v_g, 24), "speed": 125, "kind": "heart", "color": "#ff8fc0"}})
				impact(v_g, "#fff0f8", 6, 0.18)
			v_g.later(0.8, _action297)
		every(v_s, "cake", v_t, cadence(v_g, 5.5), _action296, 3)
	return [{"name": "슈가 왈츠", "declare": "스위트-! 하나 둘 셋, 빙글!", "time": 40, "backdrop": "candy", "tick": _action285}, {"name": "마카롱 리본", "declare": "꼬아 묶으면 달콤한 매듭!", "time": 42, "backdrop": "candy", "tick": _action289}, {"name": "스위트 하모니", "declare": "간식도 별빛도 한입에 냠!", "time": 45, "backdrop": "candy", "tick": _action292}]

var SOUL = _make_SOUL()
func _make_SOUL():
	var _action298 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action299 = func():
			var v_a = aimAt(v_g, v_b.get("x"), v_b.get("y"))
			var v_x = v_b.get("x")
			var v_y = v_b.get("y")
			var v_mx = (450 - v_x)
			fan(v_g, v_x, v_y, dense(v_g, 7), 140, 0.16, v_a, {"kind": "orb", "color": "#ffc184"})
			var _action300 = func():
				v_g.fxGhost(v_mx, v_y, "boss", 0.45, 0.6, 120, "#9fd0ff")
				fan(v_g, v_mx, v_y, dense(v_g, 7), 140, 0.16, (PI - v_a), {"kind": "orb", "color": "#9fd0ff", "delay": 0.15})
				v_g.sfx("echo")
			v_g.later(0.7, _action300)
		every(v_s, "v", v_t, cadence(v_g, 1.5), _action299, 0.4)
		var _action301 = func(v_n = null):
			var v_k = (v_n * 0.3)
			var v_x = v_b.get("x")
			var v_y = v_b.get("y")
			ring(v_g, v_x, v_y, dense(v_g, 16), 100, v_k, {"kind": "rice", "color": "#ffd9b0"})
			var _action302 = func():
				return ring(v_g, (450 - v_x), v_y, dense(v_g, 16), 100, (-v_k), {"kind": "rice", "color": "#b9dcff", "delay": 0.1})
			v_g.later(0.6, _action302)
		every(v_s, "ring", v_t, cadence(v_g, 2.2), _action301, 1.2)
	var _action303 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action304 = func(v_n = null):
			for v_k in range(int(0), ceili(3), 1):
				shoot(v_g, v_b.get("x"), v_b.get("y"), ((v_n * 0.29) + ((v_k * TAU) / float(3))), 80, {"kind": "flame", "color": "#ffb070", "turn": 0.9, "accel": 25, "max": 170, "life": 8})
		every(v_s, "sp", v_t, cadence(v_g, 0.13), _action304, 0.3)
		var _action305 = func():
			for v_side in [(-1), 1]:
				shoot(v_g, (v_b.get("x") + (v_side * 60)), v_b.get("y"), ((PI / float(2)) + (v_side * 0.6)), 60, {"kind": "big", "color": "#ffe0a8", "stopAt": 0.9, "releaseAt": 1.45, "release": "aim", "releaseSpeed": 165})
			v_g.sfx("whoosh")
		every(v_s, "lantern", v_t, cadence(v_g, 2.4), _action305, 1)
	var _action306 = func(v_g = null, v_b = null, v_s = null, v_t = null):
		var _action307 = func():
			return shoot(v_g, v_b.get("x"), v_b.get("y"), (((-PI) / float(2)) + ((v_g.random() - 0.5) * 2.2)), (150 + (v_g.random() * 90)), {"kind": "flame", "color": ("#ffc184" if (v_g.random() < 0.5) else "#ff8a5c"), "gravity": 95, "life": 9})
		every(v_s, "emb", v_t, cadence(v_g, 0.1), _action307, 0.3)
		var _action308 = func(v_n = null):
			ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 20), 140, (v_n * 0.2), {"kind": "orb", "color": "#ffe9c4", "stopAt": 0.8, "releaseAt": 1.7, "release": "aim", "releaseSpeed": 125})
			var _action309 = func():
				v_g.sfx("flare")
				v_g.shake(3)
			v_g.later(1.7, _action309)
		every(v_s, "rekindle", v_t, cadence(v_g, 3.2), _action308, 0.8)
		var _action310 = func():
			big(v_g, v_b, "#ffb070", 1, 120)
			var _action311 = func():
				for v_k in range(int(0), ceili(4), 1):
					var _action312 = func():
						return ring(v_g, v_b.get("x"), v_b.get("y"), dense(v_g, 18), (110 + (v_k * 15)), (v_k * 0.17), {"kind": "flame", "color": ("#ffffff" if fmod(v_k, 2) else "#ff8a5c")})
					v_g.later((v_k * 0.2), _action312)
				impact(v_g, "#ffd9b0", 8, 0.22)
			v_g.later(1, _action311)
		every(v_s, "pyre", v_t, cadence(v_g, 7), _action310, 4)
	return [{"name": "혼령의 메아리", "declare": "한 번 더 들리는군. 그날처럼.", "time": 40, "backdrop": "ember", "tick": _action298}, {"name": "속삭이는 나선", "declare": "길 잃은 밤엔 저 불빛을 따랐지.", "time": 42, "backdrop": "ember", "tick": _action303}, {"name": "영원의 불씨", "declare": "꺼진 줄 알았지. 나도 그랬어.", "time": 45, "backdrop": "ember", "tick": _action306}]

func withText(v_cards = null, v_texts = null):
	var _action313 = func(v_card = null, v_i = null):
		return v_card.merged(_either(_lookup(v_texts, v_i), {}), true)
	return _indexed(v_cards, _action313)

var EVENT_TEXT = {8: [{"declare": "비늘마다 볕을 담아 두었단다."}, {"declare": "날개를 펴마. 바람을 타 보아라."}, {"declare": "가장 귀한 볕을 네게 보여 주마."}], 10: [{"declare": "좋아! 땅부터 한바탕 울려 볼까!"}, {"declare": "하하! 이 사슬, 이제 내 거다!"}, {"declare": "거기! 내 주먹이 먼저 간다!"}], 11: [{"declare": "후아암… 열두 눈금이 잠들었네."}, {"declare": "쉼표 뒤엔 한꺼번에 읽어 줄게."}, {"declare": "지나간 순간이 더 볼 만하겠어."}]}
var SPELLS = Content.cards([MAJIN, LOVE, CURSE, FLORA, SEA, DEMON, CREATOR, HARMONY, withText(_lookup(EVENT_SPELLS, 8), _lookup(EVENT_TEXT, 8)), SOUL, withText(_lookup(EVENT_SPELLS, 10), _lookup(EVENT_TEXT, 10)), withText(_lookup(EVENT_SPELLS, 11), _lookup(EVENT_TEXT, 11))],catalog.SPELLS)
var SENTINEL_SPELLS = Content.cards(_make_SENTINEL_SPELLS(),catalog.SENTINEL_SPELLS)
func _make_SENTINEL_SPELLS():
	var _action314 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action315 = func(v_n = null):
			for v_o in [(-0.5), 0.5]:
				laser(v_g, v_e.get("x"), v_e.get("y"), (aimAt(v_g, v_e.get("x"), v_e.get("y")) + v_o), {"follow": v_e, "warn": 0.9, "active": 1.1, "width": 14, "rot": ((-v_o) * 0.3), "color": "#9ff4ff"})
			v_g.sfx("charge")
		every(v_s, "l", v_t, cadence(v_g, 3.4), _action315, 0.4)
		var _action316 = func():
			return fan(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 5), 125, 0.3, aimAt(v_g, v_e.get("x"), v_e.get("y")), {"kind": "crystal", "color": "#c9f8ff", "ricochet": 2})
		every(v_s, "c", v_t, cadence(v_g, 1.2), _action316, 1)
	var _action317 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action318 = func(v_n = null):
			return ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 16), 150, (v_n * 0.2), {"kind": "rice", "color": "#ff9ccc", "stopAt": 0.5, "releaseAt": 1.1, "release": "aim", "releaseSpeed": 135})
		every(v_s, "r", v_t, cadence(v_g, 1.8), _action318, 0.4)
		var _action319 = func(v_n = null):
			return shoot(v_g, v_e.get("x"), v_e.get("y"), ((PI / float(2)) + (sin(v_n) * 0.7)), 110, {"kind": "heart", "color": "#ffd6ea"})
		every(v_s, "h", v_t, cadence(v_g, 0.7), _action319, 1)
	var _action320 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action321 = func():
			column(v_g, clampX(v_g.player.get("x")), 46, {"warn": 1.1, "active": 0.5, "color": "#cea1ff", "style": "beam"})
			v_g.sfx("charge")
		every(v_s, "col", v_t, cadence(v_g, 2.6), _action321, 0.5)
		var _action322 = func(v_n = null):
			return fan(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 4), 150, 0.22, (aimAt(v_g, v_e.get("x"), v_e.get("y")) + (0.3 if fmod(v_n, 2) else (-0.3))), {"kind": "knife", "color": _lookup(RAINBOW, fmod(v_n, 7))})
		every(v_s, "k", v_t, cadence(v_g, 0.9), _action322, 1)
	var _action323 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action324 = func(v_n = null):
			var v_gap = (70 + fmod((v_n * 113), 310))
			for v_x in range(int(20), floori(430) + 1, 26):
				if (abs((v_x - v_gap)) >= 44):
					shoot(v_g, v_x, (-10), (PI / float(2)), 90, {"kind": "petal", "color": ("#9df2c5" if fmod(v_n, 2) else "#ffb4de")})
		every(v_s, "fence", v_t, cadence(v_g, 2.2), _action324, 0.5)
		var _action325 = func():
			return shoot(v_g, v_e.get("x"), v_e.get("y"), aimAt(v_g, v_e.get("x"), v_e.get("y")), 160, {"kind": "big", "color": "#ffc6e6"})
		every(v_s, "a", v_t, cadence(v_g, 1.4), _action325, 1.2)
	var _action326 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action327 = func(v_n = null):
			return fan(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 5), 120, 0.35, ((PI / float(2)) + (0.3 if fmod(v_n, 2) else (-0.3))), {"kind": "bubble", "color": "#77e6ff", "ricochet": 4})
		every(v_s, "b", v_t, cadence(v_g, 1.3), _action327, 0.5)
		var _action328 = func():
			return stack(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 5), aimAt(v_g, v_e.get("x"), v_e.get("y")), 150, 26, {"kind": "needle", "color": "#e6fbff"})
		every(v_s, "n", v_t, cadence(v_g, 2.4), _action328, 1.5)
	var _action329 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action330 = func(v_n = null):
			for v_k in range(int(0), ceili(4), 1):
				laser(v_g, v_e.get("x"), v_e.get("y"), ((((v_k * PI) / float(2)) + (PI / float(4))) + (v_n * 0.3)), {"follow": v_e, "warn": 1, "active": 2, "width": 12, "rot": ((1 if fmod(v_n, 2) else (-1)) * 0.35), "color": "#ed9bff"})
			v_g.sfx("charge")
		every(v_s, "x", v_t, cadence(v_g, 4), _action330, 0.5)
		var _action331 = func(v_n = null):
			return ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 10), 100, (v_n * 0.3), {"kind": "orb", "color": "#ffd6ff"})
		every(v_s, "o", v_t, cadence(v_g, 1), _action331, 1)
	var _action332 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action333 = func(v_n = null):
			return ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 14), 110, (v_n * 0.21), {"kind": "star", "color": ("#ffe1a3" if fmod(v_n, 2) else "#ffffff")})
		every(v_s, "s", v_t, cadence(v_g, 0.9), _action333, 0.4)
		var _action334 = func():
			return fan(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 5), 190, 0.1, aimAt(v_g, v_e.get("x"), v_e.get("y")), {"kind": "knife", "color": "#fff4cf"})
		every(v_s, "g", v_t, cadence(v_g, 2.2), _action334, 1.4)
	var _action335 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action336 = func(v_n = null):
			return shoot(v_g, v_e.get("x"), v_e.get("y"), (((-PI) / float(2)) + (sin((v_n * 0.4)) * 1.1)), 180, {"kind": ("star" if fmod(v_n, 2) else "small"), "color": _lookup(CANDY, fmod(v_n, 4)), "gravity": 115, "life": 8})
		every(v_s, "sp", v_t, cadence(v_g, 0.15), _action336, 0.4)
		var _action337 = func():
			return fan(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 5), 140, 0.2, aimAt(v_g, v_e.get("x"), v_e.get("y")), {"kind": "heart", "color": "#ff8fc0"})
		every(v_s, "h", v_t, cadence(v_g, 1.8), _action337, 1)
	var _action338 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action339 = func(v_n = null):
			return fan(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 6), 130, 0.28, ((PI / float(2)) + (0.4 if fmod(v_n, 2) else (-0.4))), {"kind": "coin", "color": "#ffdc7d", "ricochet": 3})
		every(v_s, "c", v_t, cadence(v_g, 1.1), _action339, 0.4)
		var _action340 = func(v_n = null):
			return ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 14), 105, (v_n * 0.3), {"kind": "crystal", "color": "#76ead5"})
		every(v_s, "r", v_t, cadence(v_g, 2.6), _action340, 1.3)
	var _action341 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action342 = func():
			var v_y = min((v_g.height - 120), v_g.player.get("y"))
			row(v_g, v_y, 40, {"warn": 1.1, "active": 0.5, "color": "#ff8a5c", "style": "ember"})
			v_g.sfx("charge")
		every(v_s, "w", v_t, cadence(v_g, 2.8), _action342, 0.6)
		var _action343 = func():
			return shoot(v_g, v_e.get("x"), v_e.get("y"), (((-PI) / float(2)) + ((v_g.random() - 0.5) * 2)), 150, {"kind": "flame", "color": "#ffc184", "gravity": 90, "life": 8})
		every(v_s, "e", v_t, cadence(v_g, 0.2), _action343, 0.3)
	var _action344 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action345 = func(v_n = null):
			var v_cx = v_g.player.get("x")
			var v_cy = v_g.player.get("y")
			var v_R = 160
			var v_cnt = dense(v_g, 26)
			var v_gapA = (((-PI) / float(2)) + (0.8 if fmod(v_n, 2) else (-0.8)))
			for v_i in range(int(0), ceili(v_cnt), 1):
				var v_a = ((v_i * TAU) / float(v_cnt))
				if (abs(atan2(sin((v_a - v_gapA)), cos((v_a - v_gapA)))) < 0.4):
					continue
				shoot(v_g, (v_cx + (cos(v_a) * v_R)), (v_cy + (sin(v_a) * v_R)), (v_a + PI), 0, {"kind": "small", "color": "#c6ed8b", "delay": 0.6, "stopAt": 0, "releaseAt": 1, "release": (v_a + PI), "releaseSpeed": 60, "life": 6})
			v_g.fxRing(v_cx, v_cy, "#c6ed8b", v_R, 0.6, 3)
			v_g.sfx("chime")
		every(v_s, "cage", v_t, cadence(v_g, 3.6), _action345, 0.5)
		var _action346 = func():
			return shoot(v_g, v_e.get("x"), v_e.get("y"), aimAt(v_g, v_e.get("x"), v_e.get("y")), 150, {"kind": "big", "color": "#a5c46a"})
		every(v_s, "r", v_t, cadence(v_g, 1.4), _action346, 1.2)
	var _action347 = func(v_g = null, v_e = null, v_s = null, v_t = null):
		var _action348 = func(v_n = null):
			laser(v_g, v_e.get("x"), v_e.get("y"), ((PI / float(2)) + (sin((v_n * 1.3)) * 0.9)), {"follow": v_e, "warn": 0.95, "active": 0.5, "width": 12, "color": "#b9d4ff"})
			v_g.sfx("tick")
		every(v_s, "tick", v_t, cadence(v_g, 1.6), _action348, 0.4)
		var _action349 = func(v_n = null):
			return ring(v_g, v_e.get("x"), v_e.get("y"), dense(v_g, 12), 140, (v_n * 0.26), {"kind": "crystal", "color": "#d8b8ff", "stopAt": 0.6, "releaseAt": 1.3, "release": "aim", "releaseSpeed": 130})
		every(v_s, "sg", v_t, cadence(v_g, 2), _action349, 1)
	return [{"name": "굴절 집행", "declare": "굴절각 확인. 통행을 차단한다.", "tick": _action314}, {"name": "장미 가시진", "declare": "여신의 뜰을 가시로 지키겠습니다.", "tick": _action317}, {"name": "황혼의 단죄", "declare": "남은 빛 한 줄기까지 거두겠다.", "tick": _action320}, {"name": "뿌리 울타리", "declare": "어린 싹을 밟지 말아 주세요.", "tick": _action323}, {"name": "산호 방벽", "declare": "이 방패 너머는 해신의 성역이다.", "tick": _action326}, {"name": "심연의 빗장", "declare": "이 문의 손잡이는 안쪽에만 있다.", "tick": _action329}, {"name": "광휘의 문턱", "declare": "문이 열리면 빛이 네 이름을 묻는다.", "tick": _action332}, {"name": "설탕 왕관", "declare": "왕관이 부서지면 설탕비가 와요!", "tick": _action335}, {"name": "금린의 방패", "declare": "왕의 둥지는 이 비늘로 지킨다.", "tick": _action338}, {"name": "잿불 장벽", "declare": "재를 밟거든 그 아래의 숨을 들어라.", "tick": _action341}, {"name": "쇠고리 형틀", "declare": "한 고리씩 죄어 주마.", "tick": _action344}, {"name": "초침의 각인", "declare": "이 순간은 네 발밑에 기록하겠다.", "tick": _action347}]

