extends RefCounted
## Instantaneous forecast for the board, HUD and paused bestiary. This reads
## the live rules without simulating a tick, drawing RNG or sending commands.
enum { EMPTY, TARGET, GUARDED, LAST }
const AREA = ["seal","storm","stun1","thunder","judgement"]
const GUIDE = {
	"seal":"붉게 표시된 가로 한 줄을 2.4초 동안 기절시킵니다.",
	"stun1":"지목한 한 칸을 2초 동안 기절시킵니다.",
	"storm":"세 칸에 낙뢰가 떨어집니다. 맞은 동료마다 1.8초 동안 기절하고 별빛을 5씩 잃습니다.",
	"thunder":"길의 절반을 지나면 한 번, 세로 세 줄을 3초 동안 기절시킵니다. 시전 중에 토르를 기절시키거나 얼리면 취소됩니다.",
	"warp":"감속·기절·빙결이 걸리지 않은 적이 남은 거리와 관계없이 전체 길의 15%만큼 전진합니다.",
	"judgement":"지목한 칸의 동료를 소멸시킵니다. 칸을 비우거나 무적으로 막을 수 있습니다. 상태 이상 면역으로는 막을 수 없으며, 마지막 한 명은 소멸하지 않습니다.",
	"starlust":"발동 순간 별빛이 가득 차 있으면 60을 빼앗습니다. 발동 전에 필살기로 별빛을 소모하면 피할 수 있습니다.",
	"curse":"무작위 동료 한 명에게 저주를 겁니다. 합성하거나 회수하면 사라지며, 저주를 해제하는 필살기로도 풀 수 있습니다.",
	"shuffle":"별빛을 모으는 동료를 제외하고 최대 세 번 자리를 섞습니다.",
}

static func status(b,i:int,pattern:String,board:Array) -> int:
	if not board[i]:return EMPTY
	if pattern=="judgement":
		if b.invincible(i,board):return GUARDED
		if board.count(null)>=board.size()-1:return LAST
	elif b.immune(i,board):return GUARDED
	return TARGET

static func counts(b,t,layout:Array) -> Dictionary:
	var result={"targets":0,"guarded":0,"last":false,"index":-1}
	for i in t.cells:
		match status(b,i,t.pattern,layout):
			TARGET:
				result.targets+=1
				if result.index==-1:result.index=i
			GUARDED:result.guarded+=1
			LAST:result.last=true
	return result

static func forecast(b,t) -> Dictionary:
	var s=b.s
	var info={"line":"","risk":0,"safe":false,"count":0,"protected":0,"last":false}
	if not t:return info
	match t.pattern:
		"starlust":
			info.risk=1 if s.gauge>=s.gaugeMax-1e-6 else 0
			info.line="별빛 최대  ·  필살기를 사용하세요" if info.risk else "강탈까지 별빛 %d 남음"%ceili(s.gaugeMax-s.gauge)
		"warp":
			for mob in s.enemies:
				if mob.hp<=0:continue
				if mob.statusEffects.any(func(a):return a.type in ["stun","freeze"] and a.until-s.time>b.EPS):continue
				if mob.slowEffects.any(func(a):return a.until-s.time>b.EPS):continue
				info.count+=1
			info.risk=info.count
			info.line="적 %d명 전진  ·  감속·기절·빙결로 저지"%info.count if info.count else "전진할 수 있는 적 없음"
		"shuffle":
			for u in s.board:
				if u and not b.charging(u):info.count+=1
			info.risk=info.count
			info.line="동료 %d명 재배치  ·  충전 중인 동료 제외"%info.count
		_:
			var groups=counts(b,t,s.board)
			info.risk=groups.targets
			info.count=groups.targets+groups.guarded+int(groups.last)
			info.protected=groups.guarded
			info.last=groups.last
			if groups.targets>0:
				var name_=b.unit_hero(s.board[groups.index]).name
				if groups.targets>1:name_+=" 외 %d명"%(groups.targets-1)
				var effect={"seal":"2.4초 기절","stun1":"2초 기절","storm":"기절 · 별빛 −%d"%(5*groups.targets),"thunder":"3초 기절","judgement":"소멸 위험"}
				info.line=name_+"  ·  "+effect.get(t.pattern,"위험")
			elif groups.last:info.line="마지막 동료는 소멸하지 않습니다"
			elif groups.guarded>0:info.line="동료 %d명 보호 중  ·  현재 안전"%groups.guarded
			else:info.line="위험 칸에 동료 없음"
	info.safe=info.risk==0
	return info

## The projected layout borrows immutable neighbours. A freshly merged ally
## has no previous wards, stun or curse. Never call make_unit in a preview.
static func placement(b,u,to) -> Dictionary:
	var plan=b.move_plan(u,to)
	plan.risk=-1
	if not plan.has("unit"):return plan
	var layout=b.s.board.duplicate()
	var origin=layout.find(u)
	if origin<0:return {"kind":"away","risk":-1}
	layout[origin]=null if plan.kind=="merge" else layout[to]
	layout[to]=plan.unit
	plan.layout=layout
	var t=b.s.telegraph
	if t and t.pattern in AREA:plan.risk=counts(b,t,layout).targets
	return plan

static func after_move(b,u,to) -> int:
	return placement(b,u,to).risk
