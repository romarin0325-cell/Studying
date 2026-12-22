extends RefCounted
## Route-local texture residency. The caller (main thread) supplies an itinerary.
## Rendering a page never depends on a request being ready. A regular load()
## reuses the same cache and owned resources outlive the itinerary.
const P=preload("res://profile/journal.gd")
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

func plan(app):
	if disabled or not app.prepared or app.shutting_down or not app.base:return
	var p=app.store.value
	var page=app.base.page_id
	var sheet=app.top().page_id
	var routes=[]
	var day=P.calendar(app.now())
	var trim=app.low or pressure
	var staging=sheet in ["prepare","oath_prepare","twin_prepare","formation","active"]
	var stage=mini(P.C.MAIN_STAGES,p.cleared+1)
	parallel=2 if app.low or OS.get_processor_count()<6 else 4
	if not app.stack or sheet=="result":
		if page in ["battle","home","adventure","garden","summon","draft"]:
			A.trim_books(["faces"] if trim or page in ["battle","home"] else ["faces","relics"])
	if page=="battle":
		# The arena now owns this deck. Resolve adjacent pages gently in
		# the background. A victory may open a map or an announcement.
		parallel=1
		if not trim or sheet=="leave":
			routes=["event-oath","event-twin","bright-garden" if app.bright or stage>P.C.PART_STAGES else "garden"]
			if app.bright:routes.append("bright-lobby")
		if sheet=="leave":
			if app.wide:routes.append("unit-"+day.guardian)
			routes.append_array(["gifts","greenhouse-dawn" if stage>P.C.PART_STAGES else "garden","summon-altar" if not app.wide else "event-twin"])
	elif page in ["adventure","home","draft"] or sheet in ["prepare","active","oath_prepare","twin_prepare","formation"]:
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
		var early=not staging and not p.active and page!="draft"
		if early:
			if not trim:routes=["ur-kit3","creatures","ur-kit2","effects","fx-emblems","ur-kit"]
			routes.append_array(["bosses","bosses-expansion"])
		else:routes=Library.itinerary(deck)
		routes.append("bright-garden" if app.bright else "garden")
		if not trim:
			if not staging and page=="adventure":
				routes.append_array(["unit-"+day.guardian,"gifts","greenhouse-dawn" if stage>P.C.PART_STAGES else "garden"])
				if stage>P.C.PART_STAGES:routes.append("bright-garden") 
				if not app.wide:routes.append("summon-altar") 
			if app.bright:routes.append("bright-lobby") 
		if page in ["home","adventure"] and not trim:
			routes.append("event-oath")
			routes.append("event-twin")
			if not p.active:routes.append("bright-summon-altar" if app.bright else "summon-altar")
	elif page in ["collection","library","garden","summon"]:
		routes=["bright-lobby" if app.bright else "event-twin" if app.wide else "summon-altar"]
		if not trim:
			routes.append_array(["event-twin","event-oath","bright-summon-altar" if app.bright else "summon-altar"])
			if not app.bright:routes.append("garden")
			if page!="library":
				routes.append_array(["gifts","bosses","bosses-expansion","unit-"+day.guardian,"ur-kit"])
				if stage>P.C.PART_STAGES:routes.append_array(["greenhouse-dawn","bright-garden"])
				if page!="garden" and P.feature_open(p,"garden"):
					routes.append_array(["bright-greenhouse" if app.bright else "greenhouse","greenhouse-beds"])
	var next={}
	# Route the rendered portraits through their fitted wardrobe. A full
	# four-view sheet and a front atlas for the same pick waste bandwidth.
	if not trim and not staging and page in ["collection","summon","garden","library","home"]:
		var path="" if app.reduced else Drape.path_for(day.pickup)
		if path:next[path]=true
		else:routes.append("unit-"+day.pickup)
		if app.wide and page=="home" and not p.active:routes.append("eyes-"+p.partner)
		if page=="collection":
			routes.append("eyes-"+day.pickup)
			if app.wide:routes.append("eyes-"+p.partner)
			for icon in ["close","up","edit","sword","plus","history","info","lock","star"]:
				next["res://art/ui/"+icon+".svg"]=true
		elif page=="garden":
			for icon in ["moon","sun","list"]:next["res://art/ui/"+icon+".svg"]=true
	if sheet=="leave" and not app.reduced:
		next["res://art/catalog/lids.png"]=true
	if sheet=="leave" or (page=="adventure" and not staging and not trim) or page in ["collection","library","garden","summon"]:
		var path="" if app.reduced else Drape.path_for(p.partner)
		if path:next[path]=true
		else:routes.append("unit-"+p.partner)
	for id in routes:
		if id in P.textures:next[P.textures[id].file]=true
	# Atlas thumbnails are requested lazily. Only keep sheets relevant to this route.
	if page!="battle":next[A.region.sheets.faces.file]=true
	if page=="summon" and not trim:
		next[A.region.sheets.figures.file]=true
	if page=="collection" and not trim:
		for key in ["figures","album"]:next[A.region.sheets[key].file]=true
	if page in ["collection","home","adventure","draft","summon"] and not trim:
		next["res://art/catalog/lids.png"]=true
	if (page in ["home","adventure","draft"] or staging) and not pressure:
		next[Library.D.carving_path(app)]=true
		var site=P.chapter_for(p.active) if p.active and p.active.has("legacyMainStage") else P.chapters[clampi(stage-1,0,P.chapters.size()-1)]
		if site.has("background"):next[A.scenery_path(site,app.bright)]=true
		elif not trim and not p.active:
			# The departure panel follows the campaign part, even if the
			# selected day/night theme differs from the destination.
			next[A.scenery_path(site,site.part==2)]=true
		var scenery=preload("res://core/scenery.gd").source(site.world)
		if scenery:next[scenery]=true
		for icon in ["coin","gem","heart","up","fast","pause","leave","plus","auto","swap","crown","info","target","lock","check","star","love","spark","play","time","boss","back"]:
			next["res://art/ui/"+icon+".svg"]=true
	if page in ["home","adventure","garden","summon","collection"] and not trim:
		next[preload("res://ui/atlas_plate.gd").PLATE]=true
	elif page=="battle" and not trim:
		# A settlement opens the atlas and the MVP sheet together. Preserve
		# the lobby's chart until then. A first victory also needs Rumi.
		next[preload("res://ui/atlas_plate.gd").PLATE]=true
		if not p.firstTen and not app.reduced:
			next["res://art/catalog/lids.png"]=true
			next[P.textures["unit-rumi"].file]=true
	if page in ["collection","adventure"] or sheet=="formation":
		next[A.region.sheets.relics.file]=true
	if page=="battle" and not pressure:
		for icon in ["crown","info","target","play","adventure","award","close","dream","dust","list","summon","next"]:
			next["res://art/ui/"+icon+".svg"]=true
	wanted=next
	for path in held.keys():
		if path not in wanted:held.erase(path)
	for path in held:wanted.erase(path)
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
