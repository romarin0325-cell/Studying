extends SceneTree
## 전투 화면의 보스 띠가 미리 보여 주는 "다음 보스"와 "등장 웨이브"가 실제로 나온 보스와 같은지 본다.
## 규칙은 ui/rounds.gd와 같다: 토벌전은 웨이브마다, 나머지는 세 웨이브마다 보스가 나온다.
## godot --headless --path game --script res://tools/boss_ahead_check.gd
const Battle=preload("res://combat/battle.gd")
const P=preload("res://profile/journal.gd")
const DECK=["zeke","rumi","queen","luna","jasmine"]

func ahead(s):
	return s.wave+1 if s.mode=="monthly" else (s.wave/3+1)*3

func _initialize():
	var seen=0
	var wrong=0
	var total={}
	for mode in ["main","weekly","monthly","oath","twin"]:
		for chapter in ([0,8,17,26,35] if mode=="main" else [3,9,12,18]):
			for side in (["left","right"] if mode=="twin" else [null]):
				for met in [6,12,18]:
					var b=Battle.new()
					var meta={}
					for id in DECK:meta[id]={"power":400.,"special":2.}
					var args={"deck":DECK,"chapter":chapter,"seed":771*(chapter+1)+met,"mode":mode,"tier":"easy","meta":meta,"met":met}
					if mode in ["oath","twin"]:args.lineup=P.event_lineup(mode,chapter,met,side)
					if side:args.side=side
					b.start(args)
					var told={}
					var n=0
					while b.s.phase not in ["victory","defeat"] and n<30000:
						b.s.health=20
						b.tick(true)
						b.s.events.clear()
						var here=b.s.enemies.filter(func(e):return e.boss)
						for e in here:
							var key=b.s.wave
							if told.has(key) and told[key]!="done":
								seen+=1
								total[mode]=total.get(mode,0)+1
								if told[key]!=e.boss:
									wrong+=1
									print("WRONG ",mode," ",chapter," wave ",key," told ",told[key]," came ",e.boss)
								told[key]="done"
							elif not told.has(key):
								# 예고 없이 나온 보스. 첫 웨이브부터 보스인 토벌전만 웨이브가 시작되기 전에 알 수 없다.
								if not(mode=="monthly" and key==1):
									wrong+=1
									print("UNTOLD ",mode," ",chapter," wave ",key," ",e.boss)
								told[key]="done"
						if not here:
							var w=ahead(b.s)
							if not told.has(w):told[w]=Battle.coming_boss(b.s,w)
						n+=1
	print("AHEAD bosses=",seen," wrong=",wrong," ",total)
	quit()
