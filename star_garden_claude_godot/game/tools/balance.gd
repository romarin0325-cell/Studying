extends SceneTree
## 자동 전투 시뮬레이션. 화면 없이 메인 스테이지를 끝까지 돌려 승패와 남은 생명력을 잰다.
## godot --headless --path game --script res://tools/balance.gd -- stages=10,14,18 decks=0,1 powers=1,2,4 seeds=6 [rule=0] [hp=파일]
## find=6 을 주면 powers 대신 시드마다 이분 탐색 6번으로 "이기기 시작하는 힘(스테이지 체력 대비)"을 찾는다.
const Battle=preload("res://combat/battle.gd")
const P=preload("res://profile/journal.gd")
const DECKS=[
	["star_boy","snow_rabbit","night_rabbit","siren","great_detective"],
	["santa","red_dragon","flame_sage","lightning_sage","guardian"],
	["storm_sage","time_magician","ancient_dragon","phantom","ash"],
	["zeke","rumi","queen","luna","jasmine"],
	["behemoth","avalanche_maid","silver_rabbit","mushroom_king","aurora"],
	["frost_witch","galaxy_whale","great_detective","siren","snow_rabbit"]
]
var opt={"stages":"10","decks":"0","powers":"1","seeds":"4","rule":"0","special":"1.3","mode":"main","tier":"easy","off":"0"}

func _initialize():
	for a in OS.get_cmdline_user_args():
		var at=a.find("=")
		if at>0:opt[a.substr(0,at)]=a.substr(at+1)
	if opt.has("hp"):
		# 체력표는 파일 경로로도, 숫자 배열 그대로도 받는다. 잘못된 값이면 멈춰 서지 않고 바로 끝낸다.
		var table=JSON.parse_string(opt.hp if opt.hp.begins_with("[") else FileAccess.get_file_as_string(opt.hp))
		if not table is Array or table.size()!=P.chapters.size():
			printerr("ERROR hp 표를 읽지 못했습니다: "+str(opt.hp).left(80))
			quit(1)
			return
		for i in table.size():P.chapters[i].hp=float(table[i])
	var began=Time.get_ticks_msec()
	var runs=0
	if opt.has("find"):
		for stage in opt.stages.split(","):
			for d in opt.decks.split(","):
				for seed_value in int(opt.seeds):
					var need=search(int(stage),team(d),seed_value+int(opt.off),int(opt.find))
					print("F,%s,%s,%d,%.4f"%[stage,d,seed_value+int(opt.off),need])
		print("T,0,%.1f"%[(Time.get_ticks_msec()-began)/1000.])
		quit()
		return
	for stage in opt.stages.split(","):
		for d in opt.decks.split(","):
			for power in opt.powers.split(","):
				for seed_value in int(opt.seeds):
					var r=play(int(stage),team(d),float(power)*(float(P.chapters[int(stage)-1].hp) if opt.get("rel","0")=="1" else 1.),seed_value+int(opt.off))
					runs+=1
					print("R,%s,%s,%s,%d,%d,%d,%d,%.1f,%d"%[stage,d,power,seed_value+int(opt.off),int(r.won),r.health,r.wave,r.time,r.damage])
	print("T,%d,%.1f"%[runs,(Time.get_ticks_msec()-began)/1000.])
	quit()

# 덱 번호 대신 동료 id 다섯을 +로 이어 써도 된다: decks=queen+santa+phantom+storm_sage+avalanche_maid
func team(value) -> Array:
	return Array(value.split("+")) if "+" in value else DECKS[int(value)]

func search(stage,deck,seed_value,steps):
	var hp=float(P.chapters[stage-1].hp)
	var low=log(.07)
	var high=log(1.3)
	for i in steps:
		var mid=(low+high)*.5
		if play(stage,deck,exp(mid)*hp,seed_value).won:high=mid
		else:low=mid
	return exp((low+high)*.5)

func play(stage,deck,power,seed_value):
	var b=Battle.new()
	var meta={}
	for id in deck:meta[id]={"power":power,"special":float(opt.special)}
	var args={"deck":deck,"chapter":stage-1,"seed":1000003*(seed_value+1)+stage*977,"mode":opt.mode,"tier":opt.tier,"meta":meta,"met":9}
	if opt.rule!="0":args.rule=P.rule_of(stage-1) if opt.rule=="1" else opt.rule
	b.start(args)
	var n=0
	while b.s.phase not in ["victory","defeat"] and n<40000:
		b.tick(true)
		b.s.events.clear()
		n+=1
	return {"won":b.s.phase=="victory","health":b.s.health,"wave":b.s.wave,"time":b.s.time,"damage":b.s.stats.damage}
