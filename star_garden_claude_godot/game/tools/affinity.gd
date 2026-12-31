extends SceneTree
## 자동 편성의 근거 자료를 만든다. 무작위 동료 다섯과 무작위 유물 셋으로 보스 아홉 종류와 싸우게 하고,
## 누가 무엇으로 보스와 일반 적에게 피해를 주는지 잰다.
## 보스는 쓰러지는 순간 생명력을 다시 채우고 코어도 무너지지 않게 한다. 쓰러뜨린 뒤의 화력도 기록에 남기기 위해서다.
## 쓰는 법: --script res://tools/affinity.gd -- from=0 count=100   (한 줄에 전투 하나, "A,"로 시작하는 JSON)
const P=preload("res://profile/journal.gd")
const HARDY=1.0e12

class Probe extends "res://combat/battle.gd":
	var tally={}
	var kills=0.0
	func kind_of(opts) -> String:
		if opts.get("dotType",""):return opts.dotType
		if opts.get("dot",false):return "zone"
		return "basic" if opts.get("basic",false) else "skill"
	func damage(e,value,hero,opts:Dictionary={}) -> float:
		if not e or e.hp<=0:return 0.
		var slot=tally.get(hero,{})
		tally[hero]=slot
		var kind=kind_of(opts)
		if not e.boss or opts.get("instant",false):
			var got=super.damage(e,value,hero,opts)
			slot["m_"+kind]=slot.get("m_"+kind,0.)+got/maxf(1.,e.maxHp)
			return got
		var real=e.hp
		e.hp=real+HARDY
		var dealt=super.damage(e,value,hero,opts)
		e.hp=real-dealt
		while e.hp<=0:
			e.hp+=e.maxHp
		var share=dealt/float(e.maxHp)
		kills+=share
		slot["b_"+kind]=slot.get("b_"+kind,0.)+share
		return dealt

func _initialize():
	var opt={"from":"0","count":"40","power":"1.6"}
	for a in OS.get_cmdline_user_args():
		var at=a.find("=")
		if at>0:opt[a.substr(0,at)]=a.substr(at+1)
	var now=int(Time.get_unix_time_from_datetime_string("2026-11-23T00:30:00"))*1000
	var p=P.create_profile(now)
	p.cleared=18
	for id in p.beds:p.beds[id]=30
	var stages=range(9,18) # 2장. 보스 아홉 종류가 한 번씩 나온다.
	for n in range(int(opt.from),int(opt.from)+int(opt.count)):
		var dice=RandomNumberGenerator.new()
		dice.seed=n*7919+13
		var pool=P.H.keys()
		var deck=[]
		while deck.size()<5:deck.append(pool.pop_at(dice.randi_range(0,pool.size()-1)))
		var bag=P.R.keys()
		var wear=[]
		while wear.size()<3:wear.append(bag.pop_at(dice.randi_range(0,bag.size()-1)))
		var chapter=stages[n%9]
		var meta={}
		var levels={}
		for id in deck:meta[id]={"power":float(opt.power),"special":P.special_multiplier(3)}
		for id in wear:levels[id]=3
		var b=Probe.new()
		var s=b.start({"deck":deck,"chapter":chapter,"seed":n*31+7,"artifacts":wear,"meta":meta,"relicAttack":.1,"relicLevels":levels,
			"mode":"main","boon":0,"tier":"easy","met":9,"gaugeMax":P.bed_effect("spring",p.beds.spring),"startGold":P.bed_effect("seed",p.beds.seed),
			"crit":P.crit_stats(p.beds,18),"oaths":[],"rule":""})
		s.health=100000
		var ticks=0
		var worst=0
		while s.phase not in ["victory","defeat"] and ticks<16000:
			b.tick(true)
			for e in s.events:
				if e.type=="leak" and not e.boss:worst+=1
			s.events.clear()
			ticks+=1
		print("A,"+JSON.stringify({"n":n,"boss":P.chapters[chapter].bosses[-1],"deck":deck,"wear":wear,"kills":b.kills,"leaks":worst,"seconds":roundi(ticks*.05),"casts":s.stats.get("casts",0),"tally":b.tally}))
	quit()
