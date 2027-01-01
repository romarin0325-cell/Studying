extends RefCounted
## Route-local texture residency. The caller (main thread) supplies an itinerary.
## Rendering a page never depends on a request being ready. A regular load()
## reuses the same cache and owned resources outlive the itinerary.
const P=preload("res://profile/journal.gd")
const Landmarks=preload("res://field/landmarks.gd")
const Library=preload("res://field/library.gd")
const A=preload("res://ui/art.gd")
const Drape=preload("res://ui/drape.gd")
var wanted={}
var pending={}
var held={}
var parallel=3
var disabled=false
var pressure=false

# The inspection stand owns the current picture. Keep at most one read
# in flight, even when a pointer crosses a dozen cards during a fling.
var stand_path=""
var stand_live=""
var stand_deliver=Callable()
var stand_last=-100000
var stand_due=0

func inspect_picture(path:String,deliver:Callable,continuation=false):
	# A pointer crossing adjacent cards should not start a disk read for
	# each of them. The grid always supplies the correct frame immediately.
	var now=Time.get_ticks_usec()
	stand_due=now+(26500 if not continuation and now-stand_last<26500 else 0)
	stand_last=now
	stand_path=path
	stand_deliver=deliver
	_poll_stand()

func _show_picture(tex):
	var deliver=stand_deliver
	stand_path=""
	stand_deliver=Callable()
	if deliver.is_valid() and tex:deliver.call(tex)

func _poll_stand():
	if stand_live:
		if ResourceLoader.load_threaded_get_status(stand_live)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		var result=ResourceLoader.load_threaded_get(stand_live)
		var current=stand_path==stand_live
		stand_live=""
		if current:
			_show_picture(result)
			return
	if not stand_path:return
	if not stand_deliver.is_valid():
		stand_path=""
		stand_deliver=Callable()
	elif ResourceLoader.has_cached(stand_path) or disabled:
		_show_picture(load(stand_path))
	elif Time.get_ticks_usec()<stand_due:return
	elif ResourceLoader.load_threaded_request(stand_path,"Texture2D",false)==OK:
		stand_live=stand_path
	else:
		_show_picture(load(stand_path))

const STAGING=["prepare","oath_prepare","twin_prepare","formation","active"]
const MODE_ART={"weekly":"mode-draft","monthly":"mode-moon","oath":"mode-oath","twin":"mode-twin"}
const ICONS=["back","image","prev","auto","play","close","edit","sword","history","list","people","perfect-mark","moon","sun","plus","info","lock","star","up","time","check","next","rule-shower","rule-moonlit","rule-mist","rule-march","rule-empire","rule-temple","rule-ruins","rule-canyon"]
const FIGHT_ICONS=["coin","gem","heart","up","fast","pause","leave","plus","auto","swap","crown","info","target","lock","check","star","ray","love","spark","play","time","boss","back","adventure"]
const RESULT_ICONS=["duo-award","crown","info","target","play","adventure","award","close","dream","dust","list","summon","next"]
# 읽을 차례. 앞에 넣은 것부터 읽으므로 가장 먼저 눌릴 화면을 앞에 둔다.
var list={}

func _file(path):
	if path:list[path]=true

func _key(id):
	if id in P.textures:list[P.textures[id].file]=true

func _sheet(id):list[A.region.sheets[id].file]=true

func _icons(names):
	for id in names:list["res://art/ui/"+id+".svg"]=true

# 움직이는 모습은 옷자락을 나눈 그림을 쓰고, 없으면 원래 네 방향 그림을 쓴다.
func _doll(app,id):
	var path="" if app.reduced else Drape.path_for(id)
	if path:_file(path)
	else:_key("unit-"+id)

func _lobby(app,p,day):
	_key(("lobby-wide" if app.wide else "bright-lobby") if app.bright else "event-twin" if app.wide else "summon-altar")
	_file("res://art/brand/logo.webp")
	_doll(app,p.partner)
	if P.feature_open(p,"season"):
		_key("bright-summon-altar" if app.bright else "event-oath")
		if app.wide:_key("unit-"+day.guardian)

func _map(_app,stage):
	_key("map-%d"%(int((stage-1)/P.C.CHAPTER_STAGES)%4+1))
	_sheet("royal")
	for path in stage_art(stage):_file(path)

func _heroes():
	_sheet("figures")

func _summon(app,day):
	_key("place-sanctum")
	_doll(app,day.pickup)

func _greenhouse(app,p):
	if not P.feature_open(p,"garden"):return
	_key(A.greenhouse(app.wide,app.bright,false))
	_key("garden-beds")
	_key("gifts")

func _study(app,p):
	if not P.feature_open(p,"library"):return
	_key("library-wide" if app.wide else "hall-library")
	var items=P.G.CONSTELLATIONS
	_key("library-"+items[clampi(p.study.library.index,0,items.size()-1)].id)

func plan(app):
	if disabled or not app.prepared or app.shutting_down or not app.base:return
	var p=app.store.value
	var page=app.base.page_id
	var sheet=app.top().page_id
	var day=P.calendar(app.now())
	var trim=app.low or pressure
	var staging=sheet in STAGING
	var stage=mini(P.C.MAIN_STAGES,p.cleared+1)
	var goal=P.goal_stage(p)
	parallel=2 if app.low or OS.get_processor_count()<6 else 4
	list={}
	if not app.stack or sheet=="result":
		if page in ["battle","home","adventure","garden","summon","draft"]:
			A.trim_books(["faces"] if trim or page in ["battle","home"] else ["faces","relics"])
	if page!="battle":_sheet("faces")
	if page=="battle":
		# 이번 전투의 그림은 전장이 들고 있다. 끝난 뒤 열 결과 창과 지도, 로비를 천천히 준비한다.
		parallel=1
		_key("blessings")
		if not pressure:_icons(RESULT_ICONS)
		if not trim or sheet=="leave":
			var next=p.active and p.active.mode=="main" and p.active.stage==goal and goal<P.C.MAIN_STAGES
			_map(app,goal+1 if next else goal)
			_lobby(app,p,day)
			_file("res://art/catalog/lids.png")
			if sheet=="leave":_summon(app,day)
		if not trim and not p.firstTen and not app.reduced:_key("unit-rumi")
	elif staging or page=="draft" or p.active:
		var deck=p.deck
		if p.active:
			stage=p.active.stage
			if P.pending_draft(p.active):
				# Confirmed picks are IDs. Each live offer is a {id, boon} record.
				deck=p.active.draft+p.active.offers.map(func(offer):return offer.id)
			else:deck=p.active.deck
		elif sheet=="formation":
			deck=app.top().vm.get("deck",deck)
		elif sheet=="prepare":
			stage=app.top().vm.get("stage",stage)
		elif sheet=="twin_prepare" and app.top().side:
			deck=P.twin_party(p)[app.top().side].deck
		var mode=p.active.mode if p.active else app.top().vm.get("mode","main") if sheet=="prepare" else ""
		var region_id=app.run.s.get("rule","") if app.run else stage_rule(stage,mode,p.active)
		var site=P.chapter_for(p.active) if p.active and p.active.has("legacyMainStage") else P.chapters[clampi(stage-1,0,P.chapters.size()-1)]
		for path in field_art(site,region_id):_file(path)
		_sheet("royal")
		for id in Library.itinerary(deck):_key(id)
		_key("blessings")
		_file("res://art/vfx/grain.png")
		if not pressure:_icons(FIGHT_ICONS+RESULT_ICONS)
	if page!="battle" and not staging:
		_file("res://art/catalog/lids.png")
		if trim:
			if page in ["home","adventure"]:_map(app,goal)
		else:
			# 아래 줄에서 한 번에 갈 수 있는 화면을 모두 준비한다. 지금 화면의 다른 탭이 먼저다.
			match page:
				"adventure":
					_key(MODE_ART.weekly)
					_key(MODE_ART.monthly)
					_key(MODE_ART.get(P.active_event(app.now(),p.eventFlip),""))
				"collection":
					_sheet("relics")
					_sheet("album")
				"summon":
					if P.feature_open(p,"season"):
						_doll(app,day.guardian)
					var then=P.calendar(int(day.periods.pickup.end)+1000)
					_doll(app,then.pickup)
					if P.feature_open(p,"relic"):
						_key("hall-relic")
						_sheet("relics")
				"garden":
					if P.bed_open("crit",P.unlock_stage(p)):
						_key(A.greenhouse(app.wide,app.bright,true))
						_key("garden-beds-dawn")
			_lobby(app,p,day)
			_map(app,goal)
			_icons(ICONS)
			_heroes()
			_summon(app,day)
			_greenhouse(app,p)
			if page=="home":_study(app,p)
	if sheet=="formation":_sheet("relics")
	wanted=list
	for path in held.keys():
		if path not in wanted:held.erase(path)
	for path in held:wanted.erase(path)
	poll()

## 누르는 순간부터 떼는 순간까지의 짧은 틈에 다음 화면의 큰 그림을 읽기 시작한다.
func on_press(node,list_paths:Callable):
	if not disabled:node.button_down.connect(func():soon(list_paths.call()))

static func stage_rule(stage,mode,active=null):
	if mode!="main" or (active and active.has("legacyMainStage")):return ""
	# Resuming an older chapter must warm its saved rule, even when it was empty.
	if active and active.get("run"):
		var state=P.decode(active.run) if active.run is String else active.run
		if state is Dictionary:return state.get("rule","")
	return P.rule_of(stage-1)

static func field_art(site,region_id):
	var paths=[A.scenery_path(Landmarks.place(site,region_id))]
	if region_id in P.trail_rules:paths.append("res://art/ui/rule-"+region_id+".svg")
	return paths

func stage_art(n):
	var site=P.chapters[clampi(n-1,0,P.chapters.size()-1)]
	var paths=field_art(site,stage_rule(n,"main"))
	paths.append(A.bust_path("boss-"+site.bosses[0]))
	return paths

func hero_art(app,id):
	var worn="" if app.reduced else Drape.path_for(id)
	return [A.scenery_path({}),worn if worn else P.textures["unit-"+id].file]

## 지금 화면이 곧 쓸 그림을 목록에 더한다.
func soon(paths):
	if disabled:return
	# Preserve caller order when prepending a group of on-press requests.
	for i in range(paths.size()-1,-1,-1):
		var path=paths[i]
		if path and path not in held and path not in pending:
			# 곧 쓸 그림이므로 줄의 맨 앞에 세운다.
			var rest=wanted
			wanted={path:true}
			wanted.merge(rest)
	poll()

func poll():
	if stand_path or stand_live:_poll_stand()
	if pending.is_empty() and wanted.is_empty():return
	for path in pending.keys():
		var state=ResourceLoader.load_threaded_get_status(path)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var asset=ResourceLoader.load_threaded_get(path)
		pending.erase(path)
		if wanted.erase(path) and asset:held[path]=asset
	if wanted.is_empty() or pending.size()>=parallel:return
	for path in wanted.keys():
		if path in pending:continue
		if ResourceLoader.has_cached(path):
			held[path]=load(path)
			wanted.erase(path)
		elif ResourceLoader.load_threaded_request(path,"Texture2D",false)==OK:
			pending[path]=true
			if pending.size()>=parallel:break
		else:
			# A missing reference is reported by the catalog audit and by load()
			# if a view asks for it. Do not retry it on every idle frame.
			wanted.erase(path)

func release(wait=false):
	held.clear()
	wanted.clear()
	A.trim_books()
	if wait:
		stand_deliver=Callable()
		stand_path=""
		if stand_live:ResourceLoader.load_threaded_get(stand_live)
		stand_live=""
		for path in pending:ResourceLoader.load_threaded_get(path)
		pending.clear()
