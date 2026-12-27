extends RefCounted
## Single writer for the campaign. A failed transaction restores the previous in-memory copy.
const START = ["spellbook","frozen","crystal"]
const MODES = ["easy","normal","hard","abyss"]
var HEROES=[]
const CAP = 9007199254740991
var COST = {"reset":1,"artifact":5}
var data = preload("res://state/content.gd").read()
var books = JSON.parse_string(FileAccess.get_file_as_string("res://data/library.json"))
var raw = {}
var p = {}
var prefs = {}
var directory = ""
var locked = false
var error = ""
var quizzes = []
var relics = {}
var outfits = {}
var costume_index = {}
var override_day = ""
var generation = 0
var last_good={}

func _init():
	for i in data.HEROES.size():
		if not data.HEROES[i].get("hidden",false):HEROES.append(i)
	for t in data.COSTUME_TIERS:COST[t.id]=int(t.cost)
	for r in data.COLLECTIBLE_ARTIFACTS: relics[r.id]=r
	for c in data.COSTUMES:
		costume_index[c.id]=outfits.size()
		outfits[c.id]=c
	for l in books.grammar:
		for i in l.quizzes.size():
			var q=l.quizzes[i].duplicate(true)
			q.id="grammar:%d:%d"%[l.id,i]
			q.kind="grammar"
			q.prompt=q.question
			q.lectureId=q.get("lecture_id",l.id)
			if lecture(q.lectureId).is_empty(): q.lectureId=l.id
			q.explanation=q.get("desc",l.title)
			quizzes.append(q)
	adopt(normalize({}))

func today():
	return override_day if override_day else Time.get_date_string_from_system()

func weekday(day=""):
	return int(Time.get_datetime_dict_from_datetime_string(day if day else today(),true).weekday)

func monday(day=""):
	day=day if day else today()
	var stamp=Time.get_unix_time_from_datetime_string(day+"T12:00:00")
	return Time.get_date_string_from_unix_time(stamp-((weekday(day)+6)%7)*86400)

func event(day=""):
	var h=2166136261
	for ch in ("astral-weekly-event:"+monday(day)):
		h=((h^ch.unicode_at(0))*16777619)&4294967295
	return int(data.EVENT_DUNGEONS[h%data.EVENT_DUNGEONS.size()].id)

func available_today():
	var w=weekday()
	if w==0:return HEROES.duplicate()
	return data.WEEKDAY_PAIRS[int((w-1)/2)].map(func(h):return int(h))

func available(h):
	return h in HEROES and (h in available_today() or p.unlocks.get(str(h))==today())

func remaining():
	return 3-p.randomDraws.count if p.randomDraws.date==today() else 3

func draw_random():
	if remaining()<=0:return -1
	p.randomDraws={"date":today(),"count":4-remaining()}
	if not commit(): return -1
	return randi_range(0,data.HEROES.size()-1)

func _dict(v):
	return v if v is Dictionary else {}

func _arr(v):
	return v if v is Array else []

func _count(v):
	if not (v is float or v is int or v is String):return 0
	if v is String and not v.strip_edges().is_valid_float():return 0
	var n=float(v)
	return int(clamp(n,0,CAP)) if is_finite(n) else 0

func _unique(arr,valid):
	var out=[]
	for k in _arr(arr):
		if k is String and valid.has(k) and not out.has(k): out.append(k)
	return out

func normalize(input):
	if not input is Dictionary or not input.get("campaign",{}) is Dictionary:return {}
	var save=input.duplicate(true)
	var d=save.get("campaign",{})
	var version=d.get("version",0)
	if version==null:version=0
	if version is String and version.strip_edges().is_valid_int():version=int(version)
	if not (version is int or version is float) or version!=int(version) or version<0 or version>8:return {}
	var settings=_dict(save.get("settings"))
	var mode=str(settings.get("mode","normal"))
	settings.mode="easy" if mode=="relaxed" and version<8 else (mode if mode in MODES else "normal")
	settings.hero=min(data.HEROES.size()-1,_count(settings.get("hero")))
	for k in ["sound","music","vibration","effects","shake","random"]:
		settings[k]=is_same(settings.get(k,k!="random"),true)
	save.settings=settings
	save.best=_dict(save.get("best"))
	save.tutorial=is_same(save.get("tutorial"),true)
	d.claims=_dict(d.get("claims"))
	if version<3:
		for m in MODES.slice(0,3):
			if save.best.has(m+"-3"):
				save.best[m+"-5"]=save.best[m+"-3"]
				save.best.erase(m+"-3")
		for k in d.claims.keys():
			if k.ends_with(":3"):
				d.claims[k.trim_suffix(":3")+":5"]=d.claims[k]
				d.claims.erase(k)
	for k in save.best.keys():save.best[k]=_count(save.best[k])
	d.version=8
	d.owned=_unique(START+_arr(d.get("owned")),relics)
	d.equipped=_unique(d.equipped if d.get("equipped") is Array else START,relics).slice(0,3)
	d.unlocks=_dict(d.get("unlocks"))
	d.dreamShards=_count(d.get("dreamShards"))
	d.randomResetTickets=_count(d.get("randomResetTickets"))
	var draws=_dict(d.get("randomDraws"))
	d.randomDraws={"date":draws.date,"count":min(3,_count(draws.get("count")))} if draws.get("date") is String else {"date":"","count":0}
	var tickets=[]
	for t in _arr(d.get("tickets")):
		if not t is Dictionary:continue
		if str(t.get("source"))=="shop":
			if str(t.get("kind"))=="artifact":tickets.append({"source":"shop","kind":"artifact"})
			continue
		var n=t.get("dungeon")
		if not (n is int or n is float) or n!=int(n) or n<0 or n>=8 or not str(t.get("difficulty")) in MODES:continue
		if version<3:
			if n>=4:continue
			if n==3:t.dungeon=5
		tickets.append(t)
	d.tickets=tickets
	d.costumesOwned=_unique(d.get("costumesOwned"),outfits)
	var worn=_dict(d.get("costumesEquipped"))
	d.costumesEquipped={}
	for k in worn:
		if worn[k] in d.costumesOwned and str(int(outfits[worn[k]].hero))==k:d.costumesEquipped[k]=worn[k]
	var ct=_dict(d.get("costumeTickets"))
	d.costumeTickets={}
	for tier in data.COSTUME_TIERS:d.costumeTickets[tier.id]=_count(ct.get(tier.id))
	d.achievementClaims=_unique(d.get("achievementClaims"),data.ACHIEVEMENTS.map(func(a):return a.id))
	var pattern=RegEx.create_from_string("^(0|[1-9][0-9]{0,4}):[01]:(easy|normal|hard|abyss):([0-9]|1[01])$")
	var old=_dict(d.get("clears"))
	d.clears={}
	for k in old:
		if not is_same(old[k],true) or not pattern.search(k) or int(k.get_slice(":",0))>=data.HEROES.size():continue
		d.clears[k]=true
	if version<8:
		for a in data.ACHIEVEMENTS:
			if d.clears.keys().any(func(k):return k.ends_with(":abyss:"+str(int(a.dungeon)))):_achievement(d,a.id)
	var l=_dict(d.get("learning"))
	l.correct=_count(l.get("correct"))
	l.total=_count(l.get("total"))
	l.read=_arr(l.get("read"))
	# Legacy ID-only records remain in the archive and on the shelf. Practice only uses intact items.
	l.mistakes=_arr(l.get("mistakes"))
	d.learning=l
	save.campaign=d
	return save

func valid_mistake(q):
	if not (q is Dictionary and q.get("id") is String and q.get("kind") in ["vocab","collocation","grammar"] and q.get("prompt") is String and q.prompt.strip_edges()!="" and q.get("answer") is String and q.get("options") is Array and q.answer in q.options):return false
	return q.options.all(func(answer):return answer is String)

func reviewable():
	var rows=[]
	for i in p.learning.mistakes.size():
		if valid_mistake(p.learning.mistakes[i]):rows.append(i)
	return rows

func practice_item(index):
	if index<0 or index>=p.learning.mistakes.size():return {}
	var q=p.learning.mistakes[index]
	if not valid_mistake(q):return {}
	q=q.duplicate(true)
	if not q.get("explanation") is String or not q.explanation:q.explanation="정답과 선택한 보기를 비교하고 단서를 다시 찾아보세요."
	return q

func active_relics():
	return p.equipped.filter(func(id):return id in p.owned)

func adopt(save):
	raw=save
	last_good=save.duplicate(true)
	p=raw.campaign
	prefs=raw.settings

# Damaged and hand-pasted backups are expected input. Validate without logging their contents.
func parse_record(text):
	var reader=JSON.new()
	if reader.parse(text)!=OK:return null
	return reader.data

func load_file(folder):
	directory=folder
	locked=false
	error=""
	DirAccess.make_dir_recursive_absolute(folder)
	var path=folder+"/astral-bloom-v1.json"
	if not FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".bak"):path+=".bak"
		else:return
	var save=normalize(parse_record(FileAccess.get_file_as_string(path)))
	if not save:
		locked=true
		error="저장 파일을 읽지 못해 그대로 보관하고 있어요. 설정에서 백업을 복원해 주세요."
		return
	adopt(save)

func commit():
	if locked:
		if last_good:adopt(last_good.duplicate(true))
		return false
	if directory=="":
		last_good=raw.duplicate(true)
		return true
	var path=directory+"/astral-bloom-v1.json"
	var tempfile=path+".tmp"
	var file=FileAccess.open(tempfile,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(raw,"  "))
		file.flush()
		file.close()
		var check=FileAccess.get_file_as_string(tempfile)
		if check==JSON.stringify(raw,"  ") and JSON.parse_string(check) is Dictionary:
			var move=OK
			if FileAccess.file_exists(path):move=DirAccess.rename_absolute(path,path+".bak")
			if move==OK:
				if DirAccess.rename_absolute(tempfile,path)==OK:
					error=""
					last_good=raw.duplicate(true)
					generation+=1
					return true
				if FileAccess.file_exists(path+".bak"):DirAccess.rename_absolute(path+".bak",path)
	error="저장하지 못했어요. 기기에 남은 공간을 확인해 주세요."
	if last_good:adopt(last_good.duplicate(true))
	return false

func read_backup(text):
	var value=parse_record(text)
	if not value is Dictionary or not (value.has("campaign") or value.has("settings") or value.has("best") or value.has("tutorial")):return {}
	if "api_key" in text.to_lower() or "apikey" in text.to_lower() or "tutor-key" in text.to_lower():return {}
	return normalize(value)

func restore(value):
	if not value:return false
	var previous=raw
	var was_locked=locked
	if directory!="":
		var path=directory+"/astral-bloom-v1.json"
		var token="%d-%d"%[int(Time.get_unix_time_from_system()*1000),Time.get_ticks_usec()]
		if FileAccess.file_exists(path):
			if DirAccess.copy_absolute(path,directory+"/before-"+token+".json")!=OK:return false
		if was_locked and FileAccess.file_exists(path+".bak"):
			if DirAccess.copy_absolute(path+".bak",directory+"/reserve-"+token+".json")!=OK:return false
	locked=false
	adopt(value)
	if commit():return true
	adopt(previous)
	locked=was_locked
	return false

func _achievement(d,id):
	if id in d.achievementClaims:return
	d.achievementClaims.append(id)
	d.dreamShards=min(CAP,d.dreamShards+3)

func settle(g,route,day,won):
	var key=g.mode+"-"+str(route)
	var best=int(raw.best.get(key,0))
	if not g.challenge:raw.best[key]=max(best,roundi(g.score))
	var shards=p.dreamShards
	var count=0
	if won:
		p.clears["%d:%d:%s:%d"%[g.heroIndex,g.weaponIndex,g.mode,route]]=true
		if g.mode=="abyss":_achievement(p,"abyss-"+str(route))
		var week=monday(day)
		var k=week+":"+str(min(route,7))
		if not p.claims.get(k) and (route<7 or event(day)==route):
			p.claims[k]=g.mode
			count=int(g.difficulty.tickets)
			var ticket={"dungeon":min(7,route),"week":week,"difficulty":g.mode}
			if route>=7:ticket.eventDungeon=route
			for i in count:p.tickets.append(ticket.duplicate())
	var saved=commit()
	return {"best":best,"count":count if saved else 0,"shards":p.dreamShards-shards if saved else 0,"saved":saved}

func buy(item):
	if not COST.has(item) or p.dreamShards<COST[item] or locked:return false
	if item=="reset" and p.randomResetTickets>=CAP:return false
	if p.costumeTickets.get(item,0)>=CAP:return false
	p.dreamShards-=COST[item]
	match item:
		"artifact":p.tickets.append({"source":"shop","kind":"artifact"})
		"reset":p.randomResetTickets+=1
		_:p.costumeTickets[item]+=1
	return commit()

func use_reset():
	if remaining()>0 or p.randomResetTickets<=0 or locked:return false
	p.randomResetTickets-=1
	p.randomDraws={"date":today(),"count":0}
	return commit()

func get_costume(tier,choice="",sample=-1.):
	if locked or not p.costumeTickets.has(tier):return {}
	var pool=data.COSTUME_TIERS.filter(func(t):return t.id==tier)[0].lineup
	if tier=="miracle" and not outfits.has(choice):return {}
	var cost=0 if p.costumeTickets[tier]>0 else COST[tier]
	if cost>p.dreamShards:return {}
	if pool.is_empty():return {}
	if sample<0:sample=randf()
	var c=outfits[choice] if tier=="miracle" else pool[mini(pool.size()-1,floori(sample*pool.size()))]
	p.dreamShards-=cost
	if cost==0:p.costumeTickets[tier]-=1
	var duplicate=c.id in p.costumesOwned
	var refund=mini(3,CAP-p.dreamShards) if duplicate else 0
	if duplicate:p.dreamShards+=refund
	else:p.costumesOwned.append(c.id)
	p.costumesEquipped[str(int(c.hero))]=c.id
	if not commit():return {}
	return {"item":c,"duplicate":duplicate,"refund":refund}

func get_relic(success,roll=-1.0,sample=-1.):
	if not p.tickets or locked:return {}
	if roll<0:roll=randf()
	var rare=.30 if success else .15
	var tier="rare" if roll<rare else ("epic" if roll<rare+(.02 if success else .01) else "normal")
	var pool=relics.values().filter(func(a):return a.rarity==tier)
	if sample<0:sample=randf()
	var r=pool[mini(pool.size()-1,floori(sample*pool.size()))]
	var duplicate=r.id in p.owned
	var refund=mini(CAP-p.dreamShards,{"normal":1,"rare":3,"epic":5}[tier]) if duplicate else 0
	p.tickets.pop_front()
	if duplicate:p.dreamShards=min(CAP,p.dreamShards+refund)
	else:p.owned.append(r.id)
	if not commit():return {}
	return {"item":r,"duplicate":duplicate,"refund":refund}

func lecture(id):
	for l in books.grammar:
		if str(int(l.id))==str(id) or str(int(l.id))+".0"==str(id):return l
	return {}

func question(kind,idx=-1,variant=-1):
	match kind:
		"grammar":
			if idx>=0:
				var l=books.grammar[idx]
				return quizzes.filter(func(q):return q.id.begins_with("grammar:%d:"%l.id)).pick_random().duplicate(true)
			return quizzes.pick_random().duplicate(true)
		"collocation":
			var e=books.collocation[idx] if idx>=0 else books.collocation.pick_random()
			var rows=e.get("quizzes",[])
			if rows.is_empty():rows=[e]
			var i=randi_range(0,rows.size()-1) if variant<0 else clampi(variant,0,rows.size()-1)
			var q=rows[i]
			return {"id":"collocation:%d"%e.id+(":"+str(i) if i else ""),"kind":kind,"prompt":q.question,"options":q.options.duplicate(),"answer":q.answer,"explanation":e.expression+" — "+e.meaning+"\n"+str(q.get("translation",""))}
	if idx<0:idx=randi_range(0,books.vocab.size()-1)
	var entry=books.vocab[idx]
	var pool={}
	for v in books.vocab:
		if v.m!=entry.m:pool[v.m]=true
	if entry.get("tm") and entry.tm!=entry.m:pool[entry.tm]=true
	var choices=pool.keys()
	choices.shuffle()
	choices=choices.slice(0,3)
	choices.append(entry.m)
	choices.shuffle()
	return {"id":"vocab:"+str(idx),"kind":"vocab","prompt":entry.w,"options":choices,"answer":entry.m,"explanation":entry.w+" — "+entry.m+("\n혼동 주의   "+entry.tw+" — "+entry.tm if entry.get("tw") else "")}

func answer(q,selected,review=false):
	var l=p.learning
	var reward=false
	if review and str(l.get("reviewRewardDate",""))<today() and p.dreamShards<CAP:
		for old in l.mistakes:
			if valid_mistake(old) and old.id==q.id and old.prompt==q.prompt and old.answer==q.answer:
				l.reviewRewardDate=today()
				p.dreamShards+=1
				reward=true
				break
	var correct=q.answer==selected
	l.total+=1
	l.mistakes=l.mistakes.filter(func(m):return not m is Dictionary or m.get("id")!=q.id)
	if correct:l.correct+=1
	else:
		var item={"id":q.id,"kind":q.kind,"prompt":q.prompt,"answer":q.answer,"options":q.options.duplicate(),"explanation":q.get("explanation",""),"selectedAnswer":selected}
		if q.has("lectureId"):item.lectureId=q.lectureId
		l.mistakes.push_front(item)
		l.mistakes=l.mistakes.slice(0,200)
	var saved=commit()
	return {"correct":correct,"reward":reward and saved,"pick":selected}
