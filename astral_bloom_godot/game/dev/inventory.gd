extends RefCounted
## One row per source image, including all aliases from the address table.
const GROUPS=[
	["heroes","수호자"],["costumes","의상"],["bosses","보스"],["worlds","배경"],
	["enemies","적"],["sentinels","중간 보스"],["relics","유물"],["shopItems","상점"],
	["costumeTickets","티켓"],["companions","동료"],["darkFairy","동료"],["secrets","비밀"],
	["tides","기타"],["astea","기타"],["baseRelics","유물"],["dark","기타"],["sigil","기타"],
	["bloomFx","봄"],["holyFlame","봄"],["combatFx","전투"],["spellFx","주문"],["spellBackdrops","주문 배경"],
	["lunaFx","루나"],["heroFx","빛"],["nightFx","밤토끼"],["dreamFx","꿈"],["wardrobeFx","의상 연출"]
]
const TABS=["전체","수호자","의상","적과 보스","배경","유물","상점","연출","기타"]
const MIPS=["heroes","costumes","companions","secrets","bosses","sentinels","enemies","darkFairy","relics","shopItems","costumeTickets"]
var rows=[]
var by_path={}
var archive
var art
var marks

func _init(a,urls,presentation):
	archive=a
	art=urls
	marks=presentation
	var known={}
	for pair in GROUPS:
		known[pair[0]]=true
		fill(pair[0],pair[1])
	for key in art:
		if not known.has(key):fill(key,key)

func fill(group,title):
	if not art.has(group):return
	var seq=art[group] if art[group] is Array else [art[group]]
	for i in seq.size():
		var path=seq[i]
		var key=group+"["+str(i)+"]" if art[group] is Array else group
		if by_path.has(path):
			by_path[path].aliases.append(key)
			continue
		var d=archive.data
		var label=title+" %02d"%(i+1)
		var tab=8
		match group:
			"heroes":
				tab=1
				if i<d.HEROES.size():label=d.HEROES[i].name
			"costumes":
				tab=2
				if i<d.COSTUMES.size():
					var c=d.COSTUMES[i]
					label=d.HEROES[int(c.hero)].name+" · "+c.name
			"bosses","enemies","sentinels","worlds":
				tab=4 if group=="worlds" else 3
				var prop={"bosses":"boss","enemies":"special","worlds":"name","sentinels":"sentinel"}[group]
				if i<d.DUNGEONS.size():label=d.DUNGEONS[i].get(prop,label)
			"relics":
				tab=5
				if i<d.COLLECTIBLE_ARTIFACTS.size():label=d.COLLECTIBLE_ARTIFACTS[i].name
			"baseRelics":
				tab=8
				label="원본 유물 %02d · 보관용"%(i+1)
			"secrets":
				if i==2:tab=1;label="다크신데렐라 · 변신"
				elif i==3:label="만남의 문장"
			"shopItems","costumeTickets":
				tab=6
				if group=="shopItems" and i<3:label=["꿈의결정","유물 뽑기권","랜덤 리셋권"][i]
				elif group=="costumeTickets" and i<d.COSTUME_TIERS.size():label=d.COSTUME_TIERS[i].name+"권"
			_:
				if group.ends_with("Fx") or group in ["spellBackdrops","holyFlame"]:tab=7
		if group=="holyFlame":label="홀리플레임"
		elif group=="sigil":label="만남의 문장"
		elif group=="darkFairy":label="어둠의 요정"
		var point=marks.get("dark",[]) if path==art.get("dark") else []
		if group in ["heroes","costumes","bosses"] and i<marks.get(group,[]).size():
			point=marks[group][i].eyes if group=="bosses" else marks[group][i]
		var row={"order":rows.size(),"tab":tab,"group":group,"index":i,"key":key,"label":label,"path":path,"aliases":[],"point":point,"mips":group in MIPS}
		rows.append(row)
		by_path[path]=row
