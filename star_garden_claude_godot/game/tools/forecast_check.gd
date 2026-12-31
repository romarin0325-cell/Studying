extends SceneTree
## 화면에 보이는 "웨이브 종료 골드"가 실제로 들어오는 골드와 같은지 확인한다.
## godot --headless --path game --script res://tools/forecast_check.gd
const P=preload("res://profile/journal.gd")
const Battle=preload("res://combat/battle.gd")
const SOURCE={"base":"웨이브","dividend":"배당","edict":"붉은 조공","feather":"첫새벽의 깃털","crown":"로열 크라운"}

func _initialize():
	var waves=0
	var wrong=0
	var some={"dividend":0,"edict":0,"feather":0,"crown":0}
	for team in [["queen","rumi","santa","jasmine","luna"],["queen","doom","star_boy","siren","guardian"],["star_boy","snow_rabbit","night_rabbit","siren","great_detective"]]:
		for relics in [[],["feather","royal_crown"]]:
			for seed_value in 3:
				for stage in [4,12]:
					var meta={}
					for id in team:meta[id]={"power":30.,"special":1.}
					var b=Battle.new()
					b.start({"deck":team,"chapter":stage-1,"seed":7919*(seed_value+1)+stage,"mode":"main","tier":"easy","meta":meta,"met":9,"artifacts":relics})
					var guard=0
					while b.s.phase not in ["victory","defeat"] and guard<60000:
						guard+=1
						var wave=b.s.wave
						var fighting=b.s.phase=="combat"
						var promise=b.wave_forecast()
						var income=b.s.stats.income.duplicate()
						b.tick(true)
						b.s.events.clear()
						if not fighting or b.s.phase not in ["reward","victory","intermission"]:continue
						waves+=1
						for key in SOURCE:
							var paid=b.s.stats.income.get(SOURCE[key],0)-income.get(SOURCE[key],0)
							if key in some and paid:some[key]+=1
							if paid!=promise[key]:
								wrong+=1
								print("다름 ",team," 유물 ",relics," 웨이브 ",wave," ",key," 예고 ",promise[key]," 실제 ",paid)
	print("FORECAST waves=",waves," paid=",some," wrong=",wrong)
	quit(1 if wrong or not waves else 0)
