extends "res://tools/day.gd"
## 같은 계정에서 자동 편성 방식을 바꿔 가며 같은 스테이지에 도전한다. 어느 방식이 실제로 더 이기는지 잰다.
## --script res://tools/duel.gd -- from=0 count=20 [stages=9,12,15,18,21,24,27,30] [ways=old,mix,new]
## 한 줄: U,계정,스테이지,방식,승(1/0),지나온 웨이브,놓친 보스의 남은 비율,일반 적 누수,남은 코어,편성,유물
# 스테이지에 처음 닿을 때의 가운데 값(하루 봇 14개, 확정한 체력): 소환 횟수, 유물 소환 횟수, 정원 단계의 바탕이 되는 별가루
const LEVELS={6:[60,40],9:[90,60],12:[140,90],15:[220,140],18:[300,180],21:[390,230],24:[460,260],27:[550,310],30:[660,370],33:[740,410]}

func old_relics() -> Array:
	var all=P.R.keys()
	var pool=all.filter(func(id):return p.relics[id].owned)
	pool.sort_custom(func(a,b):
		if P.R[a].rarity!=P.R[b].rarity:return P.rarity(a,P.R)>P.rarity(b,P.R)
		if p.relics[a].enhance!=p.relics[b].enhance:return p.relics[a].enhance>p.relics[b].enhance
		return all.find(a)<all.find(b))
	return pool.slice(0,3)

func grow(stage):
	p.cleared=stage-1
	p.maxUnlocked=stage-1 if p.has("maxUnlocked") else p.get("maxUnlocked",0)
	p.dreams=LEVELS[stage][0]*100+LEVELS[stage][1]*80
	p.dust=maxi(p.dust,int(P.stage_dust(stage-1,false,false)*8))
	chores()
	p.dreams=0

func attempt(stage,way) -> Array:
	var ids
	var wear
	if way=="old":
		ids=P.ranked_deck(p)
		wear=old_relics()
	elif way.begins_with("rand"):
		# 보유한 동료와 유물에서 아무렇게나 고른다. 편성의 어떤 점이 승패를 가르는지 재는 데 쓴다.
		var dice=RandomNumberGenerator.new()
		dice.seed=hash([opt.player,stage,way])
		var pool=P.available(p)
		ids=[]
		while ids.size()<5:ids.append(pool.pop_at(dice.randi_range(0,pool.size()-1)))
		var bag=P.R.keys().filter(func(id):return p.relics[id].owned and id!="royal_crown")
		wear=[]
		while wear.size()<3 and bag:wear.append(bag.pop_at(dice.randi_range(0,bag.size()-1)))
	elif way=="mix":
		ids=P.ranked_deck(p)
		wear=P.auto_relics(p,[],3,ids,P.bosses_of(p,"main",stage))
	else:
		# new0.06 처럼 쓰면 등급 한 단계마다 더하는 값을 바꿔 본다.
		if way.length()>3:P.grade_lean=float(way.substr(3))
		var party=P.auto_party(p,"main",stage)
		ids=party.ids
		wear=party.relics
	ok("deck",{"ids":ids})
	ok("relics",{"ids":wear})
	var began=ok("begin",{"mode":"main","stage":stage})
	assert(began.ok,str(began))
	p.active.seed=(int(opt.player)*7919+stage*131)&0xffffff
	var b=P.create_battle(p)
	# 코어가 무너져도 끝까지 간다. 진 전투끼리도 얼마나 크게 졌는지 비교할 수 있다.
	var open=way.begins_with("rand") or opt.get("open","0")=="1"
	if open:b.s.health=100000
	var n=0
	var left=0.
	var small=0
	while b.s.phase not in ["victory","defeat"] and n<36000:
		b.tick(true)
		for e in b.s.events:
			if e.type!="leak":continue
			if e.boss:left=maxf(left,e.left)
			else:small+=1
		b.s.events.clear()
		n+=1
	var health=b.s.health-(100000-20 if open else 0)
	return [int(health>0 and b.s.phase=="victory"),b.cleared_rounds(),left,small,health,"+".join(ids),"+".join(wear),"+".join(ids.map(func(id):return "%.3f"%P.growth(p,id)))]

func _initialize():
	opt.stages="9,12,15,18,21,24,27,30"
	opt.ways="old,mix,new"
	for a in OS.get_cmdline_user_args():
		var at=a.find("=")
		if at>0:opt[a.substr(0,at)]=a.substr(at+1)
	start=int(Time.get_unix_time_from_datetime_string("2026-11-23T00:30:00"))*1000
	for k in range(int(opt.from),int(opt.from)+int(opt.count)):
		for text in opt.stages.split(","):
			var stage=int(text)
			now=start
			opt.player=str(k)
			p=P.create_profile(start)
			p.rng=(0x9e3779b9*(k*37+stage+1))&0xffffffff
			grow(stage)
			var saved=p.duplicate(true)
			for way in opt.ways.split(","):
				p=saved.duplicate(true)
				var foe=stage
				if way.begins_with("rand"):foe=maxi(1,stage-int(opt.get("ease","3"))-posmod(hash([k,stage,way]),5))
				var r=attempt(foe,way)
				print("U,%d,%d,%s,%d,%d,%.2f,%d,%d,%s,%s,%s,%d"%([k,foe,way]+r+[stage]))
	quit()
