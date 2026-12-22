extends "res://ui/sheet.gd"
## The library owns its reading position. Summon and dispatch prompts retain
## one question per session and never consume the combat or profile RNG.
const INDEX={"concept":"강의","term":"용어","wrong":"오답 노트"}
const PAGE_SIZE=10
var page_no=0
var listing
var results=[]
var filter_box
var kind=""
var mode=""
var q={}
var course
var chosen=-1
var feedback_y=0.
var guardian=false

func build():
	if not P.HAS_STUDY:
		frame("체험판")
		prose("학습은 정식판에서 이용할 수 있습니다.")
		primary()
		end()
		return
	course=P.curriculum()
	match page_id:
		"study":catalog()
		"lesson":article()
		"quiz":question()

func catalog():
	kind=vm.get("kind","concept")
	page_no=vm.get("page",0)
	frame("별의 서재",course.title,684,912,{"icon":"library","fit":false,"foot":76.})
	tabs(body,Rect2(0,y,bw,46),INDEX,kind,change_kind,17,"study_")
	space(58)
	if kind=="wrong":
		var info="문제 해설을 읽고 하루에 한 번 별을 밝힐 수 있습니다."
		if p.study.library.index>=P.G.CONSTELLATIONS.size():info="별자리를 모두 완성했어요."
		elif p.study.library.day==P.calendar(now).day:info="오늘의 별을 밝혔어요. 내일 또 만나요."
		prose(info,AQUA,16)
		results=p.study.wrong.duplicate()
		results.reverse()
	else:
		var box=plate(body,Rect2(0,y,bw,45),"dark",{"corner":-8.})
		filter_box=LineEdit.new()
		place(box,filter_box,Rect2(10,0,bw-18,45))
		filter_box.mouse_filter=MOUSE_FILTER_PASS
		filter_box.focus_mode=FOCUS_ALL
		filter_box.placeholder_text="제목 또는 분야 검색" if kind=="concept" else "한국어 또는 일본어로 검색"
		filter_box.max_length=50
		filter_box.clear_button_enabled=true
		filter_box.text=vm.get("query","")
		filter_box.add_theme_font_override("font",A.font(610))
		filter_box.add_theme_font_size_override("font_size",17)
		filter_box.add_theme_color_override("font_color",WHITE)
		filter_box.add_theme_color_override("font_placeholder_color",MUTE)
		for k in ["normal","focus"]:filter_box.add_theme_stylebox_override(k,StyleBoxEmpty.new())
		filter_box.text_changed.connect(search)
		filter_box.text_submitted.connect(func(_word):filter_box.release_focus())
		space(57)
		filter_list(filter_box.text)
	listing=layer(body,Rect2(0,y,bw,30))
	populate()

func change_kind(key):
	if key!=kind:app.open("study",{"kind":key},true)

func filter_list(word):
	var needle=word.strip_edges().to_lower()
	results=[]
	for item in course.lectures if kind=="concept" else course.terms:
		var hay=item.category+" "+(item.title+" "+item.titleJa+" "+item.subtitle if kind=="concept" else item.termKo+" "+item.termJa)
		if not needle or needle in hay.to_lower():results.append(item)

func search(word):
	vm.query=word
	page_no=0
	filter_list(word)
	populate()

func turn(num):
	page_no=num
	populate()
	scroll_host.scroll_vertical=0

func populate():
	for parent in [listing,foot]:
		for n in parent.get_children():
			parent.remove_child(n)
			n.queue_free()
	var count=results.size()
	var pages=maxi(1,ceili(count/float(PAGE_SIZE)))
	page_no=clampi(page_no,0,pages-1)
	vm.page=page_no
	var ty=0.
	if not count:
		var label="오답이 없습니다. 강의나 용어 문제를 먼저 풀어 보세요." if kind=="wrong" else "검색 결과가 없습니다."
		ty=para(listing,label,12,14,bw-24,17,WHITE,590,MID,5).size.y+44
		if kind=="wrong":
			btn(listing,Rect2(12,ty,bw-24,48),"browse_concept","강의 보기",change_kind.bind("concept"),"teal",17)
			ty+=60
	for i in range(page_no*PAGE_SIZE,mini((page_no+1)*PAGE_SIZE,count)):
		var entry=results[i]
		var wrong=kind=="wrong"
		var id=entry.id
		var key="review_" if wrong else "read_"
		var qa=P.question(entry.kind,id) if wrong else null
		if wrong and not qa:continue
		var cb=review.bind(entry) if wrong else show_sheet.bind("lesson",{"id":id,"kind":kind})
		var row=click(listing,Rect2(0,ty,bw,73),key+id,cb,"plate")
		var left=51.
		var width=bw-left-65.
		if wrong:
			icon(row,"library",26,36,29,GOLD)
			txt(row,INDEX[entry.kind]+"   ·   "+lesson_title(P.lessons[qa.parent]),Rect2(left,6,bw-left-31,26),16,GOLD,715,LEFT)
			var prompt=qa.prompt.replace("\n"," ")
			var sub=txt(row,prompt,Rect2(left,34,bw-left-34,29),16,WHITE,560,LEFT,"body",0,0,false)
			sub.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			icon(row,"next",bw-18,36,14,MUTE)
		else:
			var done=0
			for item in entry.quizzes:
				if kind+":"+item.id in p.study.solved:done+=1
			var all_done=done==entry.quizzes.size()
			txt(row,"%02d"%(entry.get("no",int(id.substr(1)))),Rect2(2,0,45,73),16,AQUA if all_done else GOLD,740)
			txt(row,lesson_title(entry),Rect2(left,7,width,29),18,CREAM,710,LEFT)
			var byline=entry.category+"   ·   %d분"%entry.minutes if kind=="concept" else entry.termJa
			txt(row,byline,Rect2(left,36,width,26),15,MUTE,540,LEFT)
			tag(row,Rect2(bw-56,22,47,28),"%d/%d"%[done,entry.quizzes.size()],AQUA if all_done else SKY,14)
		ty+=81.
	listing.size.y=ty
	extent(body,y+ty+10.)
	txt(foot,"%d / %d   ·   %d개"%[page_no+1,pages,count],Rect2(64,11,bw-128,47),17,WHITE,680)
	if page_no>0:icbtn(foot,Rect2(0,10,60,48),"prev","prev",turn.bind(page_no-1),"button",19)
	if page_no+1<pages:icbtn(foot,Rect2(bw-60,10,60,48),"next","next",turn.bind(page_no+1),"button",19)

func lesson_title(item):
	return item.title if item.has("title") else item.termKo

func review(entry):
	show_sheet("quiz",{"mode":"review","kind":entry.kind,"id":entry.id,"chosen":entry.choice})

func article():
	kind=vm.kind
	var item=P.lessons[vm.id]
	var lecture=kind=="concept"
	frame(lesson_title(item),("제%d강   ·   "%item.no if lecture else "용어   ·   ")+item.category,710,930,{"icon":"library"})
	if lecture:
		prose(item.titleJa,SKY,17,LEFT,610)
		if item.subtitle:prose(item.subtitle,GOLD,20,LEFT,700)
		prose(item.core,CREAM,19,LEFT,670)
		if item.analogy:prose(item.analogy,AQUA,16)
		divider()
		for line_ in item.body:prose(line_,WHITE,18,LEFT,525,16)
		if item.principles:
			section("핵심 개념")
			for point in item.principles:prose("•  "+point,CREAM,17)
		for pair in [["헷갈리기 쉬운 부분",item.confusion],["시험 포인트",item.point],["한 줄 요약",item.oneLine]]:
			if pair[1]:
				divider()
				section(pair[0])
				prose(pair[1],AQUA if pair[0]=="한 줄 요약" else WHITE,17)
	else:
		prose(item.termJa,GOLD,20,LEFT,705)
		prose(item.explain,WHITE,18)
		if item.hint:
			divider()
			section("출제 포인트")
			prose(item.hint,CREAM,17)
	var ids=item.quizzes.map(func(v):return v.id)
	var done=ids.filter(func(id):return kind+":"+id in p.study.solved).size()
	if vm.get("peek",false):primary("문제로 돌아가기")
	else:primary("%s 문제 풀기    %d / %d"%[INDEX[kind],done,ids.size()],show_sheet.bind("quiz",{"mode":"practice","queue":ids,"id":ids[0],"kind":kind,"cursor":0,"score":0}),"practice","gold","star")
	end()

func question():
	mode=vm.mode
	kind=vm.get("kind","term" if mode=="accel" else "concept")
	if not vm.has("id"):
		var held=app.session.get(mode,{})
		if not held:
			var pool=P.bank.values().filter(func(item):return item.kind==kind)
			var rng=RandomNumberGenerator.new()
			rng.randomize()
			held={"id":pool[rng.randi_range(0,pool.size()-1)].id,"chosen":-1}
			app.session[mode]=held
		vm.id=held.id
		vm.chosen=held.chosen
	q=P.question(kind,vm.id)
	chosen=vm.get("chosen",-1)
	var answered=chosen>=0 or mode=="review"
	var right=chosen==q.answer
	var title=INDEX[kind]+" 문제"
	var subtitle=course.title
	var price=0
	match mode:
		"practice":subtitle="%s   ·   %d / %d"%[lesson_title(P.lessons[q.parent]),vm.cursor+1,vm.queue.size()]
		"gacha":
			title="별빛 퀴즈"
			subtitle="정답 시 보너스 10회 기회" if vm.banner=="relic" else "정답 시 이번 10회 소환의 UR 확률 2배"
			price=(P.T.relicDrawCost if vm.banner=="relic" else P.T.heroDrawCost)*10
		"accel":
			title="파견 가속"
			subtitle="하루 한 번   ·   정답 시 귀환 시간 4시간 단축"
		"review":
			title="오답 노트"
			subtitle=lesson_title(P.lessons[q.parent])
	frame(title,subtitle,724,959,{"icon":"star" if mode!="accel" else "time"})
	if q.get("source",""):prose(q.source,MUTE,15,LEFT,650)
	prose(q.prompt,CREAM,19,LEFT,640,16)
	for i in q.choices.size():
		var hit=answered and q.answer==i
		var miss=answered and chosen==i and not right
		var skin="jade" if hit else "dark" if miss else "plate"
		var button=click(body,Rect2(0,y,bw,55),"answer_"+str(i),null if answered else answer.bind(i),skin,{"corner":-9.})
		var col=AQUA if hit else ROSE if miss else WHITE
		var label=para(button,q.choices[i],46,12,bw-60,17,col,670 if hit else 550,LEFT,4)
		var h=maxf(53.,label.size.y+25.)
		button.size.y=h
		label.position.y=roundf((h-label.size.y)*.5)
		button.pivot_offset=button.size*.5
		if hit:icon(button,"check",23,h*.5,24,AQUA)
		elif miss:icon(button,"close",23,h*.5,19,ROSE)
		else:txt(button,str(i+1),Rect2(5,0,35,h),17,GOLD,790)
		y+=h+9.
	if answered:
		feedback_y=y
		divider()
		var label="정답입니다" if right else "정답은 %d번입니다"%(q.answer+1)
		prose(label,AQUA if right else GOLD,20,LEFT,720)
		prose(q.explain,WHITE,17)
		if mode=="accel":prose(vm.get("message",""),AQUA if right else MUTE,17)
		elif mode=="practice" and vm.cursor+1>=vm.queue.size():prose("%d문제 중 %d문제 정답"%[vm.queue.size(),vm.score],AQUA,17)
		if not right and mode!="review":prose("오답 노트에 저장했습니다.",MUTE,15)
	row_button("hint",("강의" if kind=="concept" else "용어")+" 다시 보기",show_sheet.bind("lesson",{"id":q.parent,"kind":kind,"peek":true}),"button","library")
	if mode=="gacha":
		var phrase="10회 소환" if answered else "퀴즈 없이 10회 소환"
		if right and vm.banner!="relic":phrase="UR 확률 2배로 10회 소환"
		primary(phrase+"   "+fmt(price),commit_draw,"quiz_draw","gold" if answered else "button","dream",17)
	elif mode=="practice" and answered and vm.cursor+1<vm.queue.size():
		primary("다음 문제",next_question,"next","gold","next")
	elif mode=="review":
		var today=p.study.library.day==P.calendar(now).day
		var done=p.study.library.index>=P.G.CONSTELLATIONS.size()
		if done or today:primary("완료")
		else:primary("복습 완료   ·   오늘의 별 밝히기",light,"light","gold","star",18)
	else:primary("확인" if answered else "나중에 풀기",dismiss,"confirm","gold" if answered else "button")
	end()
	if vm.get("focus_feedback",false):
		vm.erase("focus_feedback")
		scroll_host.set_deferred("scroll_vertical",int(maxf(0,feedback_y-bh*.32)))

func answer(i):
	if chosen>=0 or mode=="review":return
	var result=act("studyReward" if mode=="accel" else "answer",{"id":q.id,"kind":kind,"choice":i})
	if not result.ok:return
	chosen=i
	vm.chosen=i
	if mode=="practice":vm.score+=int(result.correct)
	if mode=="gacha":app.session.gacha.chosen=i
	if mode=="accel":
		vm.message=result.message
		app.session.erase("accel")
		app.refresh(app.base)
	vm.focus_feedback=true
	var screen_=refresh()
	app.cue("star_chime" if result.correct else "page")
	if result.correct:sparkle(screen_,Vector2(W*.5,H*.6),AQUA,1.2)

func next_question():
	var idx=vm.cursor+1
	app.open("quiz",{"mode":"practice","id":vm.queue[idx],"kind":kind,"queue":vm.queue,"cursor":idx,"score":vm.score},true)

func commit_draw():
	if app.base.page_id!="summon" or app.base.banner!=vm.banner:return
	if app.base.draw_items(10,true,true,chosen==q.answer):
		app.session.erase("gacha")

func light():
	var old=p.study.library.index
	var r=act("libraryStar",{"kind":kind,"id":q.id})
	if not r.ok:return
	app.cue("star_chime")
	var args={"index":old,"visited":true}
	if r.completed:args.stamp=r.completed
	app.go("library",args,true)
	sparkle(app.base,Vector2(W*.5,H*.42),GOLD,1.6)
	note("별자리를 완성했어요!" if r.completed else "오늘의 별을 밝혔어요.")
