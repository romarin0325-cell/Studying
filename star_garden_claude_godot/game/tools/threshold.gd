extends "res://tools/day.gd"
## 스테이지마다 적 체력을 어디까지 올려도 자동 편성·자동 전투로 이기는지 잰다. 난이도 곡선을 맞출 때 쓴다(tools/balance/curve.py).
## 봇이 하루를 살면서 새 스테이지에 닿을 때마다 같은 계정, 같은 난수로 체력만 바꿔 본다. 앞 스테이지의 한계에서 시작해 1.22배씩 오르내린다.
## 실제 진행은 지금 곡선으로 한다.
## --script res://tools/threshold.gd -- player=0 [probe=6] [slow=1,1,…36개]
## slow: 그 스테이지에서 평균 몇 번 도전하게 만들 생각인지. 진 만큼의 시간과, 두 번 진 뒤 앞 스테이지를 다시 깨며 버는 보상을 셈에 넣어 성장이 실제 곡선과 비슷해진다.
## 한 줄: K,계정,스테이지,분,마지막으로 이긴 배율,처음 진 배율,전투력,UR 수,이겼을 때 남은 코어
const STEP=1.22
var probed={}
var owed=0.
var limit=5.
var kept=0

func trial(saved,stage,hp) -> bool:
	p=saved.duplicate(true)
	P.chapters[stage-1].hp=hp
	ok("begin",{"mode":"main","stage":stage})
	var r=fight()
	if r.won:kept=r.health
	return r.won

func main(stage) -> Dictionary:
	if stage==p.cleared+1 and not probed.has(stage):
		probed[stage]=true
		if stage>=int(opt.get("probe","6")):
			var base=P.chapters[stage-1].hp
			var saved=p
			var clock=now
			var count=battles
			var low=0.
			var high=0.
			var at=limit
			if trial(saved,stage,at):
				while not high and at<120.:
					low=at
					at*=STEP
					if not trial(saved,stage,at):high=at
			else:
				while not low and at>.25:
					high=at
					at/=STEP
					if trial(saved,stage,at):low=at
			p=saved
			P.chapters[stage-1].hp=base
			now=clock
			battles=count
			if low and high:limit=sqrt(low*high)
			print("K,%s,%d,%.1f,%.3f,%.3f,%d,%d,%d"%[opt.player,stage,(now-start)/60000.,low/base,high/base if high else 99.,P.team_power(p),p.deck.filter(func(id):return P.H[id].rarity=="UR").size(),kept])
		if opt.has("slow"):
			var want=float(opt.slow.split(",")[stage-1])
			now+=roundi((want-1.)*125000.)
			owed+=4.*maxf(0.,want-2.)
			while owed>=1. and p.cleared>0:
				owed-=1.
				now+=125000
				ok("begin",{"mode":"main","stage":p.cleared})
				ok("settle",{"token":p.active.token,"won":true,"round":6,"merges":70,"perfect":false})
			chores()
	return super(stage)
