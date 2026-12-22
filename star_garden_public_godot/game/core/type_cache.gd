extends RefCounted
## Prime the actual TextServer instances while the title or lobby is idle.
## Jobs follow the selected route. No dummy labels live in the scene and the
## player never waits for this queue to finish before using a command.
const A=preload("res://ui/art.gd")
const P=preload("res://profile/journal.gd")
const Layout=preload("res://core/battle_layout.gd")
const DIGITS="0123456789"
var todo=[]
var seen={}
var scale=0.
var start_frame=0

func append(text,px,weight,outline=0,family="body",track=0):
	if not text:return
	# Split long strings into short runs. Rasterizing a full line of new
	# Hangul in one pass would move the same stall to an earlier frame.
	if text.length()>9:
		for at in range(0,text.length(),9):
			append(text.substr(at,9),px,weight,outline,family,track)
		return
	var job=[text,px,weight,outline,family,track]
	var id=hash(job)
	if seen.has(id):return
	seen[id]=true
	todo.push_back(job)

func suggest(app):
	if app.stream.pressure or app.run or not app.base or app.base.page_id not in ["adventure","home","draft"]:return
	var view=app.get_window()
	var new_scale=view.get_oversampling()
	if not is_equal_approx(scale,new_scale):
		scale=new_scale
		todo.clear()
		seen.clear()
		start_frame=Engine.get_process_frames()+3
	var p=app.store.value
	var stage=mini(p.cleared+1,P.C.MAIN_STAGES)
	if p.active:stage=p.active.stage
	elif app.top().page_id=="prepare":stage=app.top().vm.get("stage",stage)
	var chapter=P.chapter_for(p.active) if p.active and p.active.has("legacyMainStage") else P.chapters[clampi(stage-1,0,P.chapters.size()-1)]
	if p.active:field(app,chapter)
	if not app.low:
		append("동료 유물 기억 "+DIGITS+"/",18 if app.wide else 16,800)
		append(DIGITS+"/",16,665)
		append("URSC",14 if app.wide else 13,800)
		var names=""
		var n=0
		for id in P.draft_pool(p):
			if not p.heroes[id].owned:continue
			names+=P.H[id].name
			n+=1
			if n%4==0:
				append(names,17 if app.wide else 16,735)
				names=""
			if n>=20:break
		append(names,17 if app.wide else 16,735)
		if app.wide:
			var partner=P.H[p.partner]
			append(partner.name,28,770,2,"title")
			append(partner.role,17,670)
			append(partner.skill.name,16,520)
			append("자세히 보기",17,710)
	if not p.active:field(app,chapter)
	if not app.low:
		var count=P.C.CHAPTER_STAGES
		var chart=mini(p.cleared,P.C.MAIN_STAGES-1)/count
		if p.active or app.top().page_id in ["prepare","active","oath_prepare","twin_prepare"]:
			settlement(app,chapter,p.active.deck if p.active and p.active.get("deck") else p.deck)
			# Either side of a chapter boundary can be displayed after a match.
			if (p.cleared+1)%count==0 and p.cleared+1<P.C.MAIN_STAGES:
				map_labels(app,chart+1)
		map_labels(app,chart)

# Resolve the likely award glyphs over the route to battle. The list is a
# font cache hint only. It has neither result values nor a victory prediction.
func settlement(app,chapter,deck):
	var wide=app.wide
	var digits=DIGITS+",+"
	var names=""
	for id in deck:
		if id in P.H:names+=P.H[id].name
	append("방어 성공실패원정 종료",26 if wide else 24,700,0,"title")
	append("스테이지 · "+DIGITS+chapter.name,14,640)
	append(digits,24,831)
	append("꿈의결정 별가루",14,610)
	append("처치 총 피해 전투 시간",14,625)
	append(":"+digits+"만억.",18,790)
	append("동료 호감도",18,750)
	append(digits,16,760)
	append("동료별 피해 기여도",16,700)
	append("동료 강화 다시 도전 확인",17,700)
	append("코어 피해 없이 다시 클리어하면 퍼펙트 보상 "+digits,15,520)
	append("파견 보상 %"+digits,15,580)
	append("동료를 키우거나 배치를 바꿔 다시 도전하세요.",15,580)
	append("다시 도전 확인 다음 스테이지",17,800)
	append("퍼펙트 · 첫 클리어 "+digits,15,680)
	append("웨이브 완료 스테이지 클리어 퍼펙트"+DIGITS,22,825,2)
	append("기여 피해 · %"+digits,16,655,1)
	append(names,21,800,1,"title")
	append("모험",29 if wide else 24,700,0,"title")
	append("장"+DIGITS,17,770)
	append("스테이지/"+DIGITS,13,625)
	append("/"+DIGITS,13,655)
	for arc in P.C.PARTS:append("12부 "+arc.name,17,720,0,"title")
	append("원정 기록",16,700)
	if app.store.value.cleared==0:
		append("새 동료 만나러 가기",19,800)
		append("첫 승리 축하해, 형아! 이제 새 동료를 만나러 가자!",20 if wide else 17,660)
	if chapter.get("stage",0) in [P.C.PART_STAGES,P.C.MAIN_STAGES]:
		append("달빛 새벽의 별길 완주",26 if wide else 24,700,0,"title")
		# The fitted byline and the photo button share the available width.
		# Their real size can be smaller than the nominal size, especially
		# when a longer name, a percentage and the core count appear together.
		var narrow=app.view.x<485.
		for px in ([17,16,15,14] if narrow else [17,16]):
			append("MVP  ·  퍼펙트 코어%"+DIGITS+names,px,720,1)
		for px in [16,15]:append("기념사진 보기",px,715)

func map_labels(app,cycle):
	var wide=app.wide
	var edge=0 if app.bright else 2
	var count=P.C.CHAPTER_STAGES
	var arc=P.C.PARTS[1 if cycle*count>=P.C.PART_STAGES else 0]
	append(str(cycle+1)+"장 "+arc.chapters[cycle-arc.chapterAt],27 if wide else 22,720,edge,"title")
	for index in count:
		var site=P.chapters[cycle*count+index]
		var boss=P.C.BOSSES[site.bosses[0]].name
		if app.session.get("chart_list",false):
			append(boss,18,770)
			append(site.name,15,540)
		else:
			append(boss,19 if wide else 16,790,edge)
			append(site.name,15 if wide else 13,625,edge)
	for px in range(12,20):
		append(DIGITS,px,805)

func field(app,chapter):
	var wide=app.wide
	var high=wide or app.view.y>905.
	var edge=0 if app.bright else 1
	var aspect=app.view.aspect()
	# The tablet switches to a different root scale when the board opens.
	# Its glyph cache does not share the lobby's oversampling.
	if not app.reduced and (aspect<.70 or wide):
		var plan=Layout.plan(app.view,wide,false)
		var h=Layout.heading(plan.area.size.x)
		append(chapter.name,h.name,775,2,"title",h.tracking)
		if app.store.value.active:
			append("이어하기   ·    웨이브"+DIGITS,h.overline,735,1,"body",2)
		else:
			append("STAGE   "+DIGITS,h.overline,735,1,"roman",2)
	append("웨이브 보스  · "+DIGITS+"/",14,600)
	append("/"+DIGITS,13,560)
	append(DIGITS,24 if high else 21,860)
	if not wide:
		append(DIGITS,14,760)
		append(DIGITS,12,760)
	append(DIGITS+".",14 if wide else 13,825,1)
	append(chapter.name,21 if wide else 20,800,2,"title")
	append("STAGE",11 if high else 10,720,0,"roman")
	append("WAVE",13,740,0,"roman")
	append("동료 소환",19,830)
	append("훈련",18,700)
	append("이동·합성  드래그     소환  S     훈련  T     기술  1–5" if wide else "드래그로 이동·합성    탭으로 정보    길게 눌러 기술 확인",14,545,edge)
	append("자동",17,750)
	append(DIGITS+"×",18,800)
	append(DIGITS,16,830)
	append(" G"+DIGITS,17,790)
	append(DIGITS,16,840)
	append(DIGITS,17,840)
	append(DIGITS+":",14,660)
	append(DIGITS,14 if wide else 12,810)
	append("ONF",14,790)
	append("남은 적 체력 "+DIGITS,15,750,edge)
	append("축복 선택다음 웨이브 .초코어 소멸방어 성공",15,750,edge)
	append(DIGITS+"웨이브 등장곧%",16,800,edge)
	# Match the measured labels in Rounds, including the short hint that
	# replaces the trait on some encounters and the second boss.
	for id in chapter.bosses:
		var boss=P.C.BOSSES[id]
		var summary=boss.get("trait",boss.get("warning",""))
		append(boss.name,20,825,edge)
		append(summary,16,575,edge)
		append(boss.name,18,825,edge)
		append(summary,15,575,edge)
	append(DIGITS,16,730)
	if app.low:return
	append("일시정지",26,800,0,"title")
	append("터치하면 전투가 이어집니다",15,620)
	if wide:
		var p=app.store.value
		var party=p.active.deck if p.active and p.active.get("deck") else p.deck
		for id in party:
			if id in P.H:
				append(P.H[id].name,15,600,1)
				append(P.H[id].skill.name,18,805,1)

func idle(app):
	if todo.is_empty() or app.blocked or app.stream.pressure or app.suspended:return
	var field_time=app.run!=null
	if Engine.get_process_frames()<start_frame:return
	if field_time:
		if app.low or app.tablet_board or app.dragging or app.hit_stop>0. or app.paused or app.steps<3 or Engine.get_process_frames()%3!=0:return
	elif app.base.page_id not in ["home","adventure","draft"]:return
	if not is_equal_approx(app.get_window().get_oversampling(),scale):return
	var until=Time.get_ticks_usec()+(900 if app.low or Engine.max_fps>60 else 1550)
	var rid=RenderingServer.canvas_item_create()
	for n in (1 if field_time else 4):
		var job=todo.pop_front()
		var f=A.font(job[2],job[4],job[5])
		f.draw_string(rid,Vector2.ZERO,job[0],0,-1.,job[1],Color.WHITE,0,TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,scale)
		if job[3]:
			f.draw_string_outline(rid,Vector2.ZERO,job[0],0,-1.,job[1],job[3],Color.WHITE,0,TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,scale)
		if todo.is_empty() or Time.get_ticks_usec()>=until:break
	RenderingServer.free_rid(rid)
