extends SceneTree
## 메인 외 모드(드래프트·토벌·서약·쌍성)의 웨이브 구성과 고정 시드 전투 결과를 해시로 찍는다.
## 난이도 곡선이나 챕터 규칙을 고친 뒤 이 값이 그대로면 그 모드들은 바뀌지 않은 것이다.
## godot --headless --path game --script res://tools/modes_digest.gd [-- play=0]
const Battle=preload("res://combat/battle.gd")
const P=preload("res://profile/journal.gd")
const DECKS=[["star_boy","snow_rabbit","night_rabbit","siren","great_detective"],["zeke","rumi","queen","luna","jasmine"],["storm_sage","flame_sage","ancient_dragon","frost_witch","guardian"]]

func _initialize():
	var out={}
	for mode in ["weekly","monthly","oath","twin"]:
		var all=[]
		for tier in P.C.TIER_IDS:
			for chapter in [0,4,17,35]:
				for wave in range(1,25):all.append(Battle.wave_plan(wave,chapter,mode,tier))
		out["plan_"+mode]=P.encode(all).sha256_text().substr(0,16)
	var legacy=[]
	for old in [1,9,30,60,108]:
		for wave in range(1,8):legacy.append(Battle.wave_plan(wave,0,"main","easy",old))
	out.plan_legacy_main=P.encode(legacy).sha256_text().substr(0,16)
	if not "play=0" in OS.get_cmdline_user_args():
		for mode in ["weekly","monthly","oath","twin"]:
			var ends=[]
			for d in DECKS.size():
				var b=Battle.new()
				var meta={}
				for id in DECKS[d]:meta[id]={"power":3.,"special":1.2}
				var args={"deck":DECKS[d],"chapter":3,"seed":9176*(d+1),"mode":mode,"tier":"easy","meta":meta,"met":9}
				if mode in ["oath","twin"]:args.lineup=P.event_lineup(mode,3,9,"left" if mode=="twin" else null)
				if mode=="twin":args.side="left"
				b.start(args)
				var n=0
				while b.s.phase not in ["victory","defeat"] and n<9000:
					b.tick(true)
					b.s.events.clear()
					n+=1
				for key in ["rule","moonlit","curve"]:b.s.erase(key)
				ends.append(b.serialize().sha256_text())
				ends.append([b.s.wave,b.s.health,b.s.time])
			out["play_"+mode]=P.encode(ends).sha256_text().substr(0,16)+" "+P.encode(ends.filter(func(v):return v is Array))
	for key in out:print("D ",key," ",out[key])
	quit()
