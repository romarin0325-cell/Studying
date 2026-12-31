extends "res://tools/shots.gd"
## 실제 눌림과 키 입력으로 흐름을 끝까지 걸어 보는 점검. 화면을 찍는 shots.gd 위에서 돈다.
##   godot --path game --script res://tools/flow_check.gd -- profile=mid size=390x844 out=폴더 bright t:veil t:income ...
## 한 줄에 하나씩 PASS / FAIL을 적고, 실패가 있으면 종료 코드가 1이다.
var walked=0

func perform(op):
	if op.begins_with("t:"):
		await call("test_"+op.substr(2))
		return
	await super.perform(op)

func check(label,ok,detail=""):
	walked+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label,"  ",detail)

func key(name_):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=OS.find_keycode_from_string(name_)
		e.physical_keycode=e.keycode
		e.pressed=down
		Input.parse_input_event(e)
		await process_frame

func fight(stage_=5,board_=""):
	app.close(true)
	app.store.value.active=null
	app.run=null
	if stage_>app.store.value.cleared+1:app.store.value.cleared=stage_-1
	if board_:
		var own=Array(board_.split(",")).map(func(t):return t.split("*")[0])
		for id in app.store.value.deck:
			if own.size()<5 and id not in own:own.append(id)
		app.store.value.deck=own
	var r=app.act("begin",{"mode":"main","stage":stage_,"deck":app.store.value.deck,"relics":app.store.value.equipped})
	if not r.ok:
		check("전투 시작",false,str(r))
		return
	app.resume()
	if board_:
		await frames(50)
		await perform("board:"+board_)
		# 화면이 걷히기 전에는 눌러도 반응하지 않는다. 느린 컴퓨터에서도 같은 순서로 점검하려면 기다린다.
		await until(func():return app.entry_delay<=0. and not app.veiled(),4.)

func until(ready:Callable,limit):
	var from=Time.get_ticks_msec()
	while not ready.call() and Time.get_ticks_msec()-from<limit*1000.:await process_frame
	return ready.call()

## 전장 화면을 작게 줄인 그림과, 두 그림의 평균 차이.
func thumb():
	var im=app.base.field.get_texture().get_image()
	im.convert(Image.FORMAT_RGBAF)
	im.resize(24,26,Image.INTERPOLATE_TRILINEAR)
	return im

func apart(a,b):
	var sum=0.
	for y in 26:
		for x in 24:
			var p=a.get_pixel(x,y)
			var q=b.get_pixel(x,y)
			sum+=minf(1.,absf(p.r-q.r))+minf(1.,absf(p.g-q.g))+minf(1.,absf(p.b-q.b))
	return sum/(24.*26.*3.)

func words(node,found=[]):
	for c in node.get_children():
		if c is CanvasItem and not c.visible:continue
		if c is Label and c.text:found.append(c)
		elif c is RichTextLabel and c.get_parsed_text():found.append(c)
		words(c,found)
	return found

func spoken(node):
	return words(node,[]).map(func(l):return l.text if l is Label else l.get_parsed_text())

## 화면이 가려진 동안에는 소환도 훈련도 되지 않고, 걷힌 뒤에는 된다.
func test_veil():
	app.go("home",{},true)
	await frames(60)
	await fight(5)
	await frames(2)
	var s=app.run.s
	var count=func():return app.run.s.board.filter(func(u):return u!=null).size()
	var before=count.call()
	check("전환 막이 떠 있음",app.veiled())
	await key("S")
	check("가려진 동안 S 키 무시",count.call()==before,"%d→%d"%[before,count.call()])
	var b=app.by_key("summon_battle")
	if b and app.veiled():
		var at=b.get_global_rect().get_center()
		await motion(at)
		await mouse(at,true)
		await mouse(at,false)
		check("가려진 동안 소환 단추 무시",count.call()==before,"%d→%d"%[before,count.call()])
	var guard=0
	while app.veiled() and guard<200:
		guard+=1
		await process_frame
	await frames(30)
	await key("S")
	await frames(4)
	check("걷힌 뒤 S 키로 소환",count.call()==before+1,"%d→%d"%[before,count.call()])
	s=null

## 골드 내역이 열려 있는 동안 값이 바뀌면 내역도 같이 바뀐다.
func test_income():
	app.store.value.deck=["queen","rumi","jasmine","zeke","luna"]
	app.store.value.settings.auto=false
	await fight(5,"queen*3,rumi*1")
	await frames(20)
	app.run.s.telegraph=null
	await tap("wave_gold")
	var page=app.base
	var tip=page.income_tip
	check("골드 내역 열림",is_instance_valid(tip))
	if not is_instance_valid(tip):return
	var first=spoken(tip)
	await snap("income_a")
	await perform("cast:queen")
	await frames(70)
	tip=page.income_tip
	var second=spoken(tip) if is_instance_valid(tip) else []
	check("붉은 조공 뒤 내역 갱신",second!=first and second.has("붉은 조공"),"%s → %s"%[str(first),str(second)])
	check("상단 예고와 내역 합계 일치",second.size()>1 and page.controls.income.text==second[1],page.controls.income.text)
	await snap("income_b")

## 별빛이 가득하면 별똥별 마중은 실제로 받은 만큼만 알린다.
func test_starlight():
	app.store.value.settings.auto=false
	await fight(3)
	await frames(50)
	for gap in [0.,6.,60.]:
		var s=app.run.s
		s.gauge=float(s.gaugeMax)-gap
		app.run.drain()
		app.run.begin_wave(s.wave+1)
		var got=app.run.drain().filter(func(e):return e.type=="ruleShower")
		var amount=got[0].amount if got else -1
		check("별빛 여유 %d일 때 표시"%gap,amount==mini(15,int(gap)),"+%s"%amount)

## 마지막 한 명이 천벌 칸에 있으면 '대피 완료'가 아니라 소멸하지 않는다고 알린다.
func test_last_ally():
	app.store.value.settings.auto=false
	await fight(9,"zeke*2")
	await frames(10)
	var s=app.run.s
	s.phase="combat"
	var foe=app.run.spawn_enemy({"kind":"boss","hp":900000})
	foe.boss=app.P.chapters[8].bosses[0]
	foe.progress=300.
	app.run._warn(foe,"judgement","천벌",3.5)
	app.command({"ok":true})
	await frames(12)
	check("마지막 동료 문구",app.base.danger.line=="마지막 동료는 소멸하지 않습니다",app.base.danger.line)
	await snap("last_ally")

## 승리 음악은 한 번만 재생된다. 끝나면 목록의 재생 표시도 꺼진다.
func test_jukebox():
	app.open("jukebox",{})
	await frames(30)
	app.audio.listen("result")
	app.refresh()
	await frames(20)
	check("승리 음악 미리듣기 시작",app.audio.preview=="result")
	var t=app.audio.tracks["result"]
	if not await until(func():return t.ready and t.player.playing,6.):
		check("승리 음악 재생",false)
		return
	var n=t.player.stream.get_length()
	t.player.seek(n-1.2)
	var guard=Time.get_ticks_msec()
	while app.audio.preview!="" and Time.get_ticks_msec()-guard<9000:await process_frame
	await frames(20)
	check("끝나면 재생 표시 해제",app.audio.preview=="","%.1f초 곡, %.1f초 뒤"%[n,(Time.get_ticks_msec()-guard)/1000.])
	var playing=words(app.top(),[]).filter(func(l):return l.text=="10").size()
	check("목록이 번호 표시로 돌아옴",playing==1)
	await snap("jukebox_end")
	app.back()
	await frames(10)

## 훈련 단계가 높고 공격력이 네 자리인 동료의 수치 줄이 단추에 닿지 않는다.
func test_stat_fit():
	app.store.value.settings.auto=false
	for hero in ["behemoth","flame_sage","luna"]:
		app.store.value.deck=[hero,"rumi","jasmine","queen","zeke"]
		await fight(17,hero+"*4")
		app.run.s.upgrades[hero]=5
		await frames(10)
		await perform("pick:"+hero)
		await frames(10)
		var page=app.base
		var info=app.by_key("unit_info")
		if not info:
			check(hero+" 정보 칸",false,"고른 칸 %s 멈춤 %s 창 %s 지연 %.2f 판 %s"%[page.get("selected"),app.paused,app.stack.map(func(n):return n.page_id),app.entry_delay,app.run.s.board.filter(func(u):return u!=null).map(func(u):return u.hero)])
			await snap("miss_"+hero)
			continue
		var limit=info.get_global_rect().position.x
		var far=0.
		var line_=[]
		for l in page.drawer.get_children():
			if l is Label and l.position.y>=26. and l.position.y<=30.:
				line_.append(l.text)
				var w=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x
				far=maxf(far,(l.global_position.x+w*l.get_global_transform().get_scale().x))
		check(hero+" 수치 줄이 정보 단추 앞에서 끝남",far<=limit,"%s 끝 %.0f / 단추 %.0f"%[" ".join(line_),far,limit])
		await snap("stat_"+hero)

## 경고 띠가 점멸하는 동안 스타일 자원이 쌓이지 않는다.
func test_alarm():
	app.store.value.settings.auto=false
	await fight(5,"zeke*2,rumi*2")
	await frames(20)
	var s=app.run.s
	s.phase="combat"
	var foe=app.run.spawn_enemy({"kind":"boss","hp":900000})
	foe.boss=app.P.chapters[0].bosses[0]
	foe.progress=300.
	app.speed=1
	app.run._warn(foe,"seal","봉쇄",.98)
	s.telegraph.cells=[10,11,12,13,14]
	app.command({"ok":true})
	for i in 20:
		if app.base.danger.visible and app.base.danger.urgent:break
		await process_frame
	app.paused=true
	check("경고 띠가 떠 있음",app.base.danger.visible and app.base.danger.urgent)
	await frames(30)
	var a=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	await frames(240)
	var b=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	check("경고 점멸 중 자원 증가",b-a<=12,"%+d (240프레임)"%(b-a))
	app.paused=false

## 편성: 다섯 명이 찬 상태에서 새 동료를 고르면 교체 창이 열리고, 바꾼 자리가 반짝인다.
func test_swap():
	app.go("home",{},true)
	app.store.value.active=null
	app.store.value.deck=["zeke","rumi","jasmine","queen","flame_sage"]
	app.open("formation",{})
	await frames(30)
	await reveal("pick_luna")
	await tap("pick_luna")
	check("교체 창 열림",app.top().page_id=="substitute",app.top().page_id)
	await snap("swap_a")
	await tap_fast("replace_queen")
	await frames(5)
	await snap("swap_b")
	await frames(30)
	var page=app.top()
	check("교체 반영",page.page_id=="formation" and page.vm.deck.has("luna") and not page.vm.deck.has("queen"),str(page.vm.get("deck")))
	check("확정 전에는 저장되지 않음",app.store.value.deck.has("queen"))
	await tap("preset_1")
	check("빈 프리셋 안내",is_instance_valid(app._toast),str(spoken(app._toast)) if is_instance_valid(app._toast) else "")
	await tap("preset_save")
	var stored=app.store.value.presets[1]
	check("프리셋 2 저장",stored!=null and stored.deck.has("luna"),str(stored))
	await tap("preset_0")
	await tap("preset_1")
	await snap("swap_c")
	check("프리셋 2 불러오기",app.top().vm.deck.has("luna"))
	await tap("save_team")
	await frames(20)
	check("편성 확정 저장",app.store.value.deck.has("luna") and not app.store.value.deck.has("queen"),str(app.store.value.deck))

## 접힌 목록 아래에 있는 단추는 보이는 곳까지 굴린 뒤 누른다.
func reveal(key_):
	var node=app.by_key(key_)
	if not is_instance_valid(node):return
	var host=node.get_parent()
	while host and not host is ScrollContainer:host=host.get_parent()
	if host:
		host.ensure_control_visible(node)
		await frames(4)

func tap_fast(key_):
	await reveal(key_)
	var node=app.by_key(key_)
	if not is_instance_valid(node):
		check("단추 "+key_,false,"없음")
		return
	var at=node.get_global_rect().get_center()
	await motion(at)
	await mouse(at,true)
	await frames(2)
	await mouse(at,false)

## 강화: 재료가 있는 동료를 강화하면 수치가 오르고 연출이 제자리에 뜬다.
func test_enhance():
	app.go("home",{},true)
	var e=app.store.value.heroes.zeke
	e.enhance=1
	e.copies=20
	app.store.value.dust=90000
	app.open("hero",{"id":"zeke"})
	await frames(40)
	var before=app.P.power_of(app.store.value,"zeke")
	await tap_fast("enhance")
	for i in 6:
		await frames(7)
		await snap("enhance_%d"%i)
	await frames(30)
	check("강화 단계 상승",app.store.value.heroes.zeke.enhance==2,"전투력 %d→%d"%[before,app.P.power_of(app.store.value,"zeke")])

## 파견을 보내면 정원의 진행 수와 자리가 바뀐다.
func test_dispatch():
	app.go("garden",{},true)
	await frames(50)
	await tap("dispatch_0")
	await frames(20)
	check("파견 창 열림",app.top().page_id=="dispatch",app.top().page_id)
	await snap("dispatch_a")
	await tap("send_doom")
	await frames(40)
	var said=spoken(app.base).filter(func(t):return "파견 중" in t)
	check("파견 수 표시",said.size()>0 and said[0].begins_with("1 / %d "%app.P.dispatch_slots(app.store.value.cleared)),str(said))
	await snap("dispatch_b")

## 처음 클리어한 스테이지의 결과
func test_first_clear():
	app.store.value.cleared=17
	app.store.value.settings.auto=false
	await fight(18)
	await frames(30)
	await perform("settle:won:0")
	await snap("first_clear")
	var said=spoken(app.top())
	check("퍼펙트 보상 표시",said.any(func(t):return "퍼펙트" in t),str(said).left(700))
	check("다음 스테이지 열림",app.store.value.cleared==18)

## 로비에서 선물하면 이름표에 호감도가 바로 바뀐다.
func test_gift():
	app.store.value.active=null
	app.run=null
	app.close(true)
	app.store.value.partner="rumi"
	app.store.value.gifts={"candy":12,"letter":7,"bouquet":4}
	app.go("home",{},true)
	await frames(60)
	app.close(true)
	await frames(10)
	var was=app.store.value.heroes.rumi.bond
	await tap("gift_tray")
	await snap("gift_a")
	await tap_fast("give_candy")
	for i in 3:
		await frames(10)
		await snap("gift_b%d"%i)
	await frames(150)
	await snap("gift_c")
	var note_=app.base.affinity_note
	var now_=app.store.value.heroes.rumi.bond
	check("호감도 표시가 실제 값과 같음",is_instance_valid(note_) and note_.visible and (str(now_) in note_.text or "최대" in note_.text),"%s→%s  '%s'"%[was,now_,note_.text if is_instance_valid(note_) else "?"])

## 소환 배너를 옮겨 다녀도 화면이 비지 않는다.
func test_banners():
	app.go("summon",{},true)
	await frames(50)
	for id in ["season","relic","normal"]:
		await tap_fast("banner_"+id)
		for i in 3:
			await frames(4)
			await snap("banner_%s_%d"%[id,i])
		await frames(40)
		check("배너 "+id,app.base.vm.get("banner","normal")==id,str(app.base.vm))

## 저장된 전투: 로비로 나갔다가 이어 한다.
func test_resume():
	app.store.value.settings.auto=false
	await fight(14,"zeke*3,luna*2")
	await frames(40)
	var moon=app.run.s.moonlit.duplicate()
	var rule=app.run.s.rule
	await tap("pause")
	await frames(20)
	await tap("leave")
	await frames(20)
	await snap("leave_a")
	print("쪽 ",app.top().page_id)
	if app.top().page_id=="leave":
		await tap("save_leave")
		await frames(60)
	check("로비로 나감",app.base.page_id!="battle",app.base.page_id)
	app.open("active",{})
	await frames(30)
	await snap("resume_card")
	await tap("resume") if app.by_key("resume") else await tap("begin")
	await frames(90)
	check("이어 하기",app.run!=null and app.base.page_id=="battle",app.base.page_id)
	if app.run:check("장 규칙 유지",app.run.s.rule==rule and app.run.s.moonlit==moon,"%s %s"%[app.run.s.rule,app.run.s.moonlit])
	await snap("resumed")

## 일시 정지에서 설정을 열어 연출·화질·테마·음악을 바꾸고 돌아와도 전투가 이어진다.
func test_pause_settings():
	app.store.value.settings.auto=false
	await fight(14,"zeke*3,luna*2")
	await frames(60)
	await tap("pause")
	await frames(20)
	await snap("pause_menu")
	var when=app.run.s.time
	await tap("settings")
	await frames(30)
	check("설정이 열림",app.top().page_id=="settings",app.top().page_id)
	check("전투 중에는 진행 기록 칸이 없음",words(app.top(),[]).filter(func(l):return l is Label and l.text=="진행 기록").is_empty())
	await snap("pause_settings")
	var was=app.store.value.settings.reduced
	await tap("reduced")
	await frames(30)
	check("연출 줄이기 전환",app.store.value.settings.reduced!=was)
	await tap("reduced")
	await frames(30)
	app.top().choose_tab("sound")
	await frames(20)
	var look=app.bright
	app.set_theme_mode("night" if look else "day")
	app.refresh()
	await frames(40)
	check("테마 전환",app.bright!=look)
	app.top().change("quality","low")
	await frames(30)
	app.top().change("quality","standard")
	await frames(30)
	app.open("jukebox",{})
	await frames(30)
	app.audio.listen("summon")
	check("멈춘 전투에서도 고른 곡 재생",await until(func():return app.audio.scene=="summon" and app.audio.tracks.summon.player.playing,6.))
	app.back()
	await frames(30)
	check("닫으면 전투 곡으로 돌아감",await until(func():return app.audio.scene!="summon",3.),app.audio.scene)
	app.back()
	await frames(30)
	check("일시 정지로 돌아옴",app.stack.is_empty() and app.paused and app.run!=null)
	check("그동안 전투 시간은 멈춤",is_equal_approx(app.run.s.time,when),"%.2f → %.2f"%[when,app.run.s.time])
	await snap("pause_back")
	# 멈춘 채 화면을 다시 만들어도 전장이 제대로 그려져 있어야 한다.
	var still=thumb()
	app.refresh(app.base)
	await frames(12)
	var gap=apart(still,thumb())
	check("멈춘 채 다시 만든 전장이 그대로",gap<.06,"차이 %.3f"%gap)
	var win=root.size
	root.size=Vector2i(win.x+40,win.y-24)
	await frames(30)
	gap=apart(still,thumb())
	check("멈춘 채 창 크기를 바꿔도 전장이 보임",gap<.10,"차이 %.3f"%gap)
	await snap("pause_resized")
	root.size=win
	await frames(30)
	await tap("resume")
	await frames(120)
	check("이어서 진행",app.run.s.time>when,"%.2f → %.2f"%[when,app.run.s.time])
	await snap("pause_resumed")
	app.set_theme_mode("day" if look else "night")
	await frames(20)

## 전투 성능 측정: 예약하고 한 판을 돌리면 결과 화면이 채워진다.
func test_pace():
	app.close(true)
	app.pace.arm()
	app.store.value.settings.auto=true
	await fight(3)
	var guard=Time.get_ticks_msec()
	while app.pace.active or app.pace.armed or not app.pace.report:
		await process_frame
		if Time.get_ticks_msec()-guard>42000:break
	check("성능 측정 완료",app.pace.report!=null and not app.pace.report.is_empty(),str(app.pace.report).left(200))
	app.paused=true
	app.open("pace",{})
	await frames(30)
	await snap("pace")
	app.back()
	app.paused=false

## 사진: 결과 화면에서 기념사진을 연다.
func test_photo():
	app.store.value.settings.auto=false
	app.store.value.deck=["zeke","rumi","jasmine","queen","luna"]
	app.store.value.cleared=maxi(17,app.store.value.cleared)
	await fight(18,"zeke*3,rumi*2,jasmine*2,queen*3,luna*2")
	await frames(40)
	await perform("settle:won:0")
	await reveal("photo")
	await tap("photo")
	await frames(40)
	check("기념사진 열림",app.top().page_id=="postcard",app.top().page_id)
	await snap("photo")
	app.back()
	await frames(20)

## 이야기와 그림: 호감도 10의 기억과 완성한 별자리 그림이 열린다.
func test_books():
	app.close(true)
	app.go("home",{},true)
	await frames(40)
	app.close(true)
	app.store.value.heroes.rumi.bond=10
	await perform("lib:3:2")
	app.open("memory",{"id":"rumi"})
	await frames(90)
	check("기억 열림",app.top().page_id=="memory",app.top().page_id)
	await snap("book_cover")
	for i in 3:
		var next_=app.by_key("next_page")
		if not next_:next_=app.by_key("next")
		if not next_:break
		await tap(next_.get_meta("action"))
		await frames(50)
		await snap("book_%d"%i)
	app.close(true)
	app.open("artwork",{"id":"boat"})
	await frames(90)
	check("그림 열림",app.top().page_id=="artwork",app.top().page_id)
	await snap("artwork")
	app.close(true)

# ---------------------------------------------------------------- 외부 검수에서 나온 경계 상황

## 정산 저장이 실패한 뒤 마음을 바꿔 계속 싸우면 원정이 저절로 끝나지 않는다.
func test_surrender():
	app.store.value.settings.auto=false
	await fight(5,"zeke*2,rumi*1")
	await frames(20)
	await tap("pause")
	await tap("leave")
	await tap("retire")
	check("포기 확인 창",app.top().page_id=="retire",app.top().page_id)
	app.store._in_commit=true
	await tap("retire_yes")
	check("저장 실패 안내",app.top().page_id=="recovery" and app.run!=null,app.top().page_id)
	app.store._in_commit=false
	app.retry_write()
	await frames(20)
	check("확인 창으로 돌아옴",app.top().page_id=="retire" and app.complete_wait<0.,"%s %.2f"%[app.top().page_id,app.complete_wait])
	await tap("return")
	var when=app.run.s.time
	await frames(90)
	check("전투가 이어짐",app.run!=null and app.store.value.active!=null and app.base.page_id=="battle" and app.run.s.time>when,app.base.page_id)
	# 승패가 난 전투의 정산 실패는 저절로 다시 시도한다.
	app.run.s.phase="victory"
	app.run.s.won=true
	app.store._in_commit=true
	await until(func():return app.top().page_id=="recovery",6.)
	check("승리 정산 실패 안내",app.top().page_id=="recovery" and app.run!=null)
	app.store._in_commit=false
	app.retry_write()
	check("다시 저장하면 결과가 열림",await until(func():return app.top().page_id=="result",6.),app.top().page_id)
	check("승리로 기록",app.last_result.won)

## 코어가 무너질 때마다 같은 스테이지의 다음 도전이 쉬워진다. 포기는 세지 않고, 클리어하면 사라진다.
func test_retry():
	var p=app.store.value
	p.cleared=9
	p.erase("retry")
	p.settings.auto=false
	var attack=func():return app.P.battle_snapshot(app.store.value).meta.zeke.power
	var lose=func():
		app.run.s.phase="defeat"
		app.run.s.health=0
		await until(func():return app.top().page_id=="result",8.)
		await frames(20)
	await fight(10,"zeke*2,rumi*1")
	var base=attack.call()
	app.settle(true)
	await until(func():return app.top().page_id=="result",8.)
	check("포기는 세지 않음",not app.store.value.has("retry") and app.last_result.get("retry",0)==0,str(app.store.value.get("retry")))
	await fight(10,"zeke*2,rumi*1")
	await lose.call()
	var said=spoken(app.top())
	check("패배하면 보너스가 붙음",app.store.value.get("retry")=={"stage":10,"count":1} and "+5%" in said and "재도전 보너스" in said,str(app.store.value.get("retry")))
	await fight(10,"zeke*2,rumi*1")
	check("다음 도전 공격력 +5%",is_equal_approx(attack.call(),base*1.05),"%.3f → %.3f"%[base,attack.call()])
	check("저장이 올바름",app.P.validate_profile(app.store.value) and app.flush())
	app.run=null
	app.go("home",{},true)
	await frames(50)
	app.resume()
	await until(func():return app.base.page_id=="battle" and app.entry_delay<=0. and not app.veiled(),6.)
	check("껐다가 이어해도 그대로",app.run!=null and is_equal_approx(attack.call(),base*1.05))
	app.settle(true)
	await until(func():return app.top().page_id=="result",8.)
	check("포기해도 보너스는 남음",app.store.value.get("retry")=={"stage":10,"count":1},str(app.store.value.get("retry")))
	for i in 6:
		await fight(10,"zeke*2,rumi*1")
		await lose.call()
	check("최대 +25%",app.store.value.retry.count==5 and "+25%" in spoken(app.top()),str(app.store.value.retry))
	await fight(6,"zeke*2,rumi*1")
	check("깬 스테이지에는 붙지 않음",is_equal_approx(attack.call(),base),"%.3f"%attack.call())
	await lose.call()
	check("깬 스테이지의 패배는 세지 않음",app.store.value.retry.stage==10 and app.last_result.get("retry",0)==0,str(app.store.value.retry))
	await fight(10,"zeke*2,rumi*1")
	app.run.s.phase="victory"
	app.run.s.won=true
	await until(func():return app.top().page_id=="result",8.)
	check("클리어하면 사라짐",app.store.value.cleared==10 and not app.store.value.has("retry"),"클리어 %d"%app.store.value.cleared)
	await frames(40)
	app.close(true)
	for bad in [{"stage":0,"count":1},{"stage":10,"count":0},{"stage":10},{"stage":37,"count":2},7]:
		var copy=app.store.value.duplicate(true)
		copy.retry=bad
		check("잘못된 저장값은 거름 %s"%[bad],not app.P.validate_profile(copy))

## 자동 편성은 보스에 맞춰 고르고, 로열 크라운은 스스로 끼우지 않는다. 진 뒤에는 더 나은 편성을 권한다.
func test_formation():
	var p=app.store.value
	p.cleared=17
	p.erase("retry")
	p.settings.auto=false
	for id in app.P.R:p.relics[id].owned=true
	var P=app.P
	var picks={}
	for stage in range(1,37):
		var party=P.auto_party(p,"main",stage)
		picks[P.chapters[stage-1].bosses[0]]=party.ids
		if party.ids.size()!=5 or P.unique(party.ids).size()!=5 or party.relics.size()!=3 or "royal_crown" in party.relics:
			check("스테이지 %d 자동 편성"%stage,false,str(party))
	check("보스마다 다섯 명과 유물 셋, 로열 크라운 없음",picks.size()==9)
	check("중독 면역인 플로라에게 머쉬룸킹을 내보내지 않음","mushroom_king" not in picks.flora,str(picks.flora))
	check("보유한 UR을 벤치에 두지 않음",picks.values().filter(func(d):return d.any(func(id):return P.H[id].rarity=="UR")).size()>=7,str(picks))
	check("보스에 따라 편성이 달라짐",P.unique(picks.values().map(func(d):return "+".join(d))).size()>1)
	var pair=P.auto_twin(p,{"left":["thor"],"right":["flora"]})
	var all=pair.left.deck+pair.right.deck
	var gear=pair.left.relics+pair.right.relics
	check("쌍성 두 부대가 겹치지 않음",all.size()==10 and P.unique(all).size()==10 and gear.size()==6 and P.unique(gear).size()==6 and "royal_crown" not in gear,str(pair))
	p.deck=["star_boy","silver_rabbit","siren","underdog","joker"]
	p.equipped=["royal_crown"]
	app.go("home",{},true)
	await frames(40)
	app.open("prepare",{"mode":"main","stage":18})
	await frames(30)
	await tap("auto_prepare")
	await frames(20)
	var want=P.auto_party(app.store.value,"main",18)
	check("출격 준비의 자동 편성",app.store.value.deck==want.ids and app.store.value.equipped==want.relics,str(app.store.value.deck))
	app.close(true)
	p=app.store.value
	p.deck=["star_boy","silver_rabbit","siren","underdog","joker"]
	p.equipped=["royal_crown"]
	await fight(18,"star_boy*2,joker*1")
	app.run.s.phase="defeat"
	app.run.s.health=0
	await until(func():return app.top().page_id=="result",8.)
	await frames(30)
	check("패배 화면의 추천 편성",app.by_key("advice")!=null)
	await tap("advice")
	await until(func():return app.top().page_id=="prepare",5.)
	want=P.auto_party(app.store.value,"main",18,0.)
	check("누르면 바꾸고 출격 준비로",app.top().page_id=="prepare" and app.store.value.deck==want.ids and "royal_crown" not in app.store.value.equipped,str(app.store.value.deck))
	await fight(18,"%s*2"%want.ids[0])
	app.run.s.phase="defeat"
	app.run.s.health=0
	await until(func():return app.top().page_id=="result",8.)
	await frames(30)
	check("이미 가장 좋은 편성이면 권하지 않음",app.by_key("advice")==null)
	app.close(true)

## 이긴 직후에 껐다가 이어해도 승리가 남는다. 그 사이의 포기는 받지 않는다.
func test_victory_resume():
	app.store.value.cleared=9
	app.store.value.settings.auto=false
	await fight(10,"zeke*2,rumi*1")
	await frames(20)
	app.run.s.phase="victory"
	app.run.s.won=true
	app.unsaved=true
	check("승리 상태 저장",app.flush())
	app.run=null
	app.go("home",{},true)
	await frames(50)
	app.resume()
	await frames(3)
	check("이어하기 직후 조작 잠금",app.base.page_id=="battle" and app.base.end_state and not app.base.input_allowed())
	app.settle(true)
	await until(func():return app.top().page_id=="result",6.)
	check("승리로 정산",app.last_result.won and not app.last_result.abandoned and app.store.value.cleared==10,"클리어 %d"%app.store.value.cleared)
	await frames(40)
	app.close(true)

## 축복을 고른 뒤 다음 웨이브를 기다리는 동안에도 마친 웨이브 수가 줄지 않는다.
func test_rounds():
	app.store.value.settings.auto=false
	app.store.value.deck=["queen","rumi","jasmine","zeke","luna"]
	await fight(12,"queen*3,rumi*1")
	var run=app.run
	run.s.wave=3
	run.s.enemies=[]
	run.s.queue=[]
	run.complete_wave()
	var a=run.cleared_rounds()
	var paid=run.wave_forecast()
	app.command({"ok":true})
	await until(func():return app.top().page_id=="reward",4.)
	run.choose_reward(run.s.reward[0])
	check("마친 웨이브 수",a==3 and run.cleared_rounds()==3,"%d → %d (%s)"%[a,run.cleared_rounds(),run.s.phase])
	for i in run.s.board.size():
		if run.s.board[i] and run.s.board[i].hero=="queen":run.sell(i)
	var after=run.wave_forecast()
	check("이미 받은 보상은 그대로",after.total==paid.total and after.dividend==paid.dividend,"%s → %s"%[paid,after])
	app.close(true)

## 자리가 섞이면 정보 칸이 그 동료를 따라가고, 다른 동료가 대신 회수되지 않는다.
func test_shuffle():
	app.store.value.settings.auto=false
	await fight(7,"zeke*3,rumi*1,luna*2")
	await frames(10)
	var s=app.run.s
	var at=func(id):
		for i in s.board.size():
			if s.board[i] and s.board[i].hero==id:return i
		return -1
	await perform("pick:rumi")
	await frames(12)
	var rumi=s.board[at.call("rumi")].uid
	# 화면이 알아채기 전에 칸의 주인이 바뀐 순간
	var a=at.call("rumi")
	var z=at.call("zeke")
	var b=s.board.duplicate()
	b[a]=s.board[z]
	b[z]=s.board[a]
	s.board=b
	var n=s.board.filter(func(u):return u!=null).size()
	app.base.refund()
	check("바뀐 칸의 동료는 회수되지 않음",s.board.filter(func(u):return u!=null).size()==n and at.call("zeke")==a)
	check("보고 있던 동료를 따라감",app.base.selected==z and s.board[z].uid==rumi,"%d → %d"%[a,app.base.selected])
	app.base.refund()
	check("그 동료가 회수됨",at.call("rumi")==-1 and s.board.filter(func(u):return u!=null).size()==n-1)
	await perform("pick:luna")
	await frames(12)
	var luna=s.board[at.call("luna")].uid
	var foe=app.run.spawn_enemy({"kind":"boss","hp":900000})
	foe.boss="ares"
	foe.progress=300.
	app.run._warn(foe,"shuffle","투신의 난무",.2)
	app.command({"ok":true})
	var from=at.call("luna")
	await until(func():return s.telegraph==null,4.)
	await frames(10)
	check("난무 뒤에도 같은 동료",app.base.selected>=0 and s.board[app.base.selected].uid==luna,"%d → %d"%[from,app.base.selected])

## 컷인 중에 받아 둔 필살기는 창 크기를 바꿔도 이어서 나간다.
func test_reserve():
	app.store.value.settings.auto=false
	app.store.value.settings.cutin=true
	app.store.value.deck=["queen","cure_master","rumi","zeke","luna"]
	await fight(6,"queen*2,cure_master*2,rumi*1")
	await frames(20)
	app.speed=1
	app.run.spawn_enemy({"kind":"boss","hp":900000}).progress=300.
	app.run.s.gauge=float(app.run.s.gaugeMax)
	await frames(6)
	app.base.cast_now("queen")
	await frames(4)
	app.base.cast_now("cure_master")
	check("다음 필살기로 받아 둠",app.base.next_cast=="cure_master",app.base.next_cast)
	await key("P")
	await frames(4)
	var win=root.size
	root.size=Vector2i(win.x+40,win.y-24)
	await frames(30)
	check("창 크기를 바꿔도 남아 있음",app.base.next_cast=="cure_master" and app.base.cards.cure_master.queued,app.base.next_cast)
	await key("P")
	await until(func():return app.run.s.stats.skills>=2,4.)
	check("이어서 나감",app.run.s.stats.skills==2 and app.base.next_cast=="","필살기 %d회"%app.run.s.stats.skills)
	root.size=win
	await frames(30)

## 적이 없으면 필살기 카드가 켜져 보이지 않는다.
func test_ready():
	app.store.value.settings.auto=false
	app.store.value.deck=["queen","cure_master","rumi","zeke","luna"]
	await fight(5,"cure_master*2,queen*1")
	await frames(30)
	var s=app.run.s
	s.gauge=float(s.gaugeMax)
	var card=app.base.cards.cure_master
	app.run.spawn_enemy({"kind":"boss","hp":900000}).progress=300.
	await frames(12)
	check("적이 있으면 켜짐",card.ready_now and app.run.cast_problem("cure_master")==null)
	s.queue=[{"kind":"grunt","hp":9000000}]
	s.spawnIn=99.
	s.enemies=[]
	await frames(4)
	check("짧은 틈에는 그대로",card.ready_now)
	await until(func():return not card.ready_now,3.)
	check("적이 없으면 꺼짐",not card.ready_now and app.run.cast_problem("cure_master")!=null)
	await snap("ready_off")
	s.spawnIn=.01
	await until(func():return card.ready_now,3.)
	check("다시 나타나면 켜짐",card.ready_now)

## 정보 칸의 가장 위쪽을 눌러도 전장이 가로채지 않는다.
func test_edge():
	app.store.value.settings.auto=false
	await fight(5,"zeke*2")
	await frames(20)
	var r=app.base.strip_hotspot.get_global_rect()
	var field=app.base.board.get_global_rect()
	var at=Vector2(r.get_center().x,r.position.y+2.)
	await motion(at)
	await mouse(at,true)
	await frames(2)
	await mouse(at,false)
	await frames(20)
	check("정보 칸 윗단 누르기",app.top().page_id=="intel","전장 아래 %.0f, 칸 위 %.0f, 열린 창 %s"%[field.end.y,r.position.y,app.top().page_id])
	app.close(true)

## 전환 막에 가려진 결과 창은 보기 전에 닫히지 않는다.
func test_unseen():
	app.store.value.settings.auto=false
	await fight(5,"zeke*2")
	await frames(20)
	app.run.s.phase="victory"
	app.run.s.won=true
	await until(func():return app.top().page_id=="result",8.)
	check("결과 창 위로 막이 지나는 중",app.top().page_id=="result" and app.veiled())
	var at=Vector2(6,app.view.y*.5)
	await motion(at)
	await mouse(at,true)
	await mouse(at,false)
	await key("Escape")
	await frames(6)
	check("가려진 동안 닫히지 않음",app.top().page_id=="result",app.top().page_id)
	await until(func():return not app.veiled(),3.)
	await frames(20)
	await snap("unseen")
	app.close(true)

## 해돋이 행렬도 마지막 적이 나오는 때는 원래와 같다.
func test_march():
	app.store.value.settings.auto=false
	await fight(28,"zeke*2")
	app.paused=true
	var run=app.run
	var span=func(rule,wave):
		run.s.rule=rule
		run.begin_wave(wave)
		var first=-1.
		var last=0.
		var left=run.s.queue.size()
		while run.s.queue:
			run.step(.05)
			run.s.enemies=[]
			run.s.phase="combat"
			run.s.health=20
			run.s.telegraph=null
			if run.s.queue.size()<left:
				left=run.s.queue.size()
				if first<0.:first=run.s.waveTime
				last=run.s.waveTime
		run.drain()
		return last-first
	var rows=[]
	var same=true
	for wave in range(1,7):
		var a=span.call("",wave)
		var c=span.call("march",wave)
		rows.append("%d: %.2f/%.2f"%[wave,a,c])
		if absf(a-c)>.026:same=false
	check("등장 시간이 같음",same,"  ".join(rows))
	app.paused=false

## 배경음이 0이면 재생 표시 대신 까닭을 알린다.
func test_mute():
	var was=app.prefs.get_value("audio","music",60)
	app.prefs.set_value("audio","music",0)
	app.audio.listen("")
	app.open("jukebox",{})
	await frames(30)
	await tap("song_title")
	check("재생 표시가 켜지지 않음",app.audio.preview=="",app.audio.preview)
	check("까닭 안내",is_instance_valid(app._toast) and spoken(app._toast).any(func(t):return "배경음" in t),str(spoken(app._toast)) if is_instance_valid(app._toast) else "")
	await snap("mute")
	app.prefs.set_value("audio","music",was)
	app.close(true)

## 승패가 난 채로 저장된 전투를 이어하고 곧바로 앱을 바꿨다 돌아와도 정산이 진행된다.
func test_ended_away():
	app.store.value.cleared=9
	app.store.value.settings.auto=false
	await fight(10,"zeke*2,rumi*1")
	await frames(20)
	app.run.s.phase="victory"
	app.run.s.won=true
	app.unsaved=true
	check("승리 상태 저장",app.flush())
	app.run=null
	app.go("home",{},true)
	await frames(50)
	app.resume()
	await frames(2)
	check("아직 정산 전",app.complete_wait<0. and app.run!=null)
	app.app_hidden=true
	app.update_presence()
	await frames(4)
	app.app_hidden=false
	app.update_presence()
	check("돌아와도 멈추지 않음",not app.paused)
	await until(func():return app.top().page_id=="result",8.)
	check("결과 화면까지 진행",app.top().page_id=="result" and app.store.value.cleared==10,"%s · 클리어 %d"%[app.top().page_id,app.store.value.cleared])
	app.close(true)

## 화면이 가려진 동안 누르기 시작했다면 걷힌 뒤에 손을 떼도 실행되지 않는다.
func test_held_press():
	app.store.value.settings.auto=false
	await fight(5,"zeke*2")
	await frames(20)
	app.run.s.phase="victory"
	app.run.s.won=true
	await until(func():return app.top().page_id=="result",8.)
	check("막이 지나는 중",app.veiled())
	var at=Vector2(6,app.view.y*.5)
	await motion(at)
	await mouse(at,true)
	await until(func():return not is_instance_valid(app.curtain),3.)
	await frames(6)
	await mouse(at,false)
	await frames(8)
	check("걷힌 뒤 손을 떼도 닫히지 않음",app.top().page_id=="result",app.top().page_id)
	app.close(true)

## 진행 중인 도전이 있으면 난이도를 바꿀 수 없고, 목표 카드는 실제로 이어질 전투를 보인다.
func test_running():
	app.close(true)
	app.store.value.active=null
	app.run=null
	app.store.value.cleared=20
	app.session.tier="easy"
	var r=app.act("begin",{"mode":"monthly","tier":"easy","deck":app.store.value.deck,"relics":app.store.value.equipped})
	if not r.ok:
		check("토벌 시작",false,str(r))
		return
	app.go("adventure",{"mode":"monthly"},true)
	await frames(60)
	await tap("tier_hard")
	check("난이도 고정",app.session.tier=="easy",str(app.session.tier))
	await snap("running_trial")
	app.go("adventure",{"mode":"main"},true)
	await frames(60)
	var card=app.by_key("goal")
	if card:check("목표 카드가 진행 중인 전투를 보임",spoken(card).has("만월 토벌전") and spoken(card).has("이어하기"),str(spoken(card)))
	else:check("넓은 화면의 단추",spoken(app.by_key("preview_stage")).has("진행 중인 전투 보기"),str(spoken(app.by_key("preview_stage"))))
	await snap("running_goal")
	app.store.value.active=null

## 화면에 보인 픽업이 지금 회차와 다르면 재화를 쓰지 않는다. 시계를 되돌린 경우도 같다.
func test_stale_banner():
	app.go("summon",{"banner":"normal"})
	await frames(20)
	var page=app.base
	var before=app.store.value.dreams
	page.period=page.period.duplicate()
	page.period.start+=3600000*3
	page.period.end+=3600000*3
	check("시계를 되돌리면 보이던 픽업은 지난 것으로 본다",page.outdated())
	var r=app.act("draw",{"banner":"normal","count":10,"free":false,"first":false,"period":"P0"},false)
	check("회차가 다른 소환은 거절된다",not r.ok and app.store.value.dreams==before,str(r.get("reason",r.get("message",""))))
	var now_id=app.P.period("pickup",app.now()).id
	r=app.act("draw",{"banner":"normal","count":1,"free":false,"first":false,"period":now_id},false)
	check("같은 회차의 소환은 된다",r.ok)
	r=app.act("begin",{"mode":"weekly","stage":1,"tier":"easy","period":"D0"},false)
	check("회차가 다른 드래프트 입장은 거절된다",not r.ok and app.store.value.active==null,str(r.get("reason",r.get("message",""))))

## 전투 기록만 깨진 저장은 바로 앞 저장의 같은 전투에서 이어지고, 켤 때의 확인은 저장을 밀어내지 않는다.
func test_mend():
	var folder=out.path_join("mend_%d"%Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(folder)
	var J=app.P
	var one=J.new(folder,app.now())
	one.value=app.store.value.duplicate(true)
	one.value.active=null
	one.raw=null
	check("준비 저장",one._commit(one.value))
	check("출격",one.transact("begin",{"mode":"main","stage":2,"deck":one.value.deck},app.now()).ok)
	var b=J.create_battle(one.value)
	for i in 40:b.tick(false,false)
	check("첫 저장",one.save_run(b.serialize(),J.new_feats()))
	var good=one.value.active.run
	for i in 40:b.tick(false,false)
	check("다음 저장",one.save_run(b.serialize(),J.new_feats()))
	var raw=J.read_text(one.path)
	var data=J.decode(raw)
	data.active.run="{깨진 기록"
	var f=FileAccess.open(one.path,FileAccess.WRITE)
	f.store_string(J.encode(data))
	f.close()
	var prev=J.read_text(one.path+".prev")
	var two=J.new(folder,app.now())
	check("직전 저장의 전투로 이어진다",two.mended and not two.restarted and two.value.active.run==good)
	two.transact("tick",{},app.now())
	check("바뀐 것이 없는 확인은 저장하지 않는다",J.read_text(one.path+".prev")==prev)
	# 사용자가 고른 백업에 덮어쓰기
	var shelf=folder.path_join("보관함")
	DirAccess.make_dir_absolute(shelf)
	var copy=shelf.path_join("mine.json")
	check("내보내기",two.write_copy(app.now(),"",copy).ok)
	var again=two.write_copy(app.now(),"",copy)
	check("같은 파일에 다시 내보내기",again.ok and not FileAccess.file_exists(copy+".tmp") and J.parse_profile(J.read_text(copy),{},app.now())!=null)
	var stuck=shelf.path_join("held.json")
	two.write_copy(app.now(),"",stuck)
	var kept=J.read_text(stuck)
	check("덮어쓸 백업",kept is String)
	DirAccess.make_dir_absolute(stuck+".tmp")
	check("쓰지 못하면 원래 백업이 남는다",not two.write_copy(app.now(),"",stuck).ok and J.read_text(stuck)==kept)

## 훈련 창을 열어 둔 사이에 쓴 골드도 저장된다.
func test_train_saved():
	await fight(5,"zeke*2,rumi*1")
	app.run.s.gold=500
	await tap("training")
	check("훈련 창",app.top().page_id=="training")
	var id=app.run.s.deck[0]
	var level=app.run.s.upgrades.get(id,0)
	await tap("train_"+id)
	check("훈련됨",app.run.s.upgrades.get(id,0)==level+1)
	var saved=await until(func():return not app.unsaved and app.store._pending==-1,4.)
	var again=app.P.resume_battle(app.store.value)
	check("창을 닫지 않아도 저장된다",saved and app.top().page_id=="training" and again and again.s.upgrades.get(id,0)==level+1)
	app.close(true)

## 일시 정지 화면이 덮은 단추에는 키보드로 닿지 않는다.
func test_pause_focus():
	await fight(5,"zeke*2,rumi*1")
	await key("P")
	await frames(6)
	check("멈춤",app.paused)
	var shade=app.base.pause_overlay
	var wrong=[]
	var saw=[]
	for i in 26:
		await key("Tab")
		await process_frame
		var n=app.keypad.mark
		if not is_instance_valid(n):continue
		var k=n.get_meta("action")
		if k in saw:break
		saw.append(k)
		if not shade.is_ancestor_of(n) and shade.get_global_rect().has_point(n.get_global_rect().get_center()):wrong.append(k)
	check("덮인 단추를 건너뛴다",wrong.is_empty() and "resume" in saw,"%s / %s"%[wrong,saw])
	await key("P")
	await frames(6)

## 별빛이 많을 때 강해지는 유물을 차도, 필살기 예상 피해가 실제와 같다.
func test_paid_power():
	await fight(5,"star_boy*2,rumi*1")
	var b=app.run
	b.s.artifacts=["tide"]
	var key_="artifacts" if b.s.has("artifacts") else "relics"
	var u=b.best_unit("star_boy")
	b.s.gauge=float(b.s.gaugeMax)
	var rich=b.combat_stats(u).damage
	var paid=b.paid_damage("star_boy",u)
	var g=b.s.gauge
	b.s.gauge=g-b.skill_cost("star_boy")
	var real=b.combat_stats(u).damage
	b.s.gauge=g
	# 유물만 바꿔 끼운 전투는 저장 검증을 통과하지 못한다. 다음 시험에 남기지 않는다.
	app.run=null
	app.store.value.active=null
	app.go("home",{},true)
	check("예상 피해는 비용을 치른 뒤의 공격력",is_equal_approx(paid,real) and is_equal_approx(b.s.gauge,g),"%s 가득 %.1f · 치른 뒤 %.1f"%[b.has_relic("tide"),rich,real])

## 유물을 바꿔 낀 뒤 돌아온 상세 창이 장착 상태를 보인다.
func test_grid_back():
	# 정보만 보고 돌아오면 도감을 그대로 두고, 강화하고 돌아오면 카드의 표시가 바뀐다.
	var e=app.store.value.heroes.zeke
	e.enhance=1
	e.copies=20
	app.store.value.dust=90000
	app.go("collection",{},true)
	await frames(30)
	var first=app.base
	await tap("hero_zeke")
	await frames(20)
	app.close()
	await frames(10)
	check("보기만 하면 다시 짓지 않는다",app.base==first)
	await tap("hero_zeke")
	await frames(30)
	await tap_fast("enhance")
	await frames(60)
	while app.stack:
		app.close()
		await frames(8)
	var card=app.base.tiles.zeke
	check("강화한 단계가 카드에 보인다",app.base!=first and card.badge=="+2",card.badge)

func test_relic_back():
	app.close(true)
	app.go("collection",{"tab":"relic"})
	await frames(12)
	var p=app.store.value
	var spare=p.relics.keys().filter(func(id):return p.relics[id].owned and id not in p.equipped)[0]
	app.open("relic",{"id":spare})
	await frames(12)
	var act_=app.act("loadout",{"ids":p.deck,"relics":[spare]+p.equipped.slice(1)})
	check("교체",act_.ok,str(act_))
	app.top().uncovered()
	await frames(6)
	check("장착 중으로 바뀐다",spoken(app.top()).has("장착 중"))
	app.close(true)

## 끝까지 깬 뒤에는 다음 목표 대신 퍼펙트가 남은 곳을 가리킨다.
func test_all_clear():
	app.close(true)
	var p=app.store.value
	p.cleared=36
	p.perfect=range(1,12)
	check("퍼펙트가 남은 첫 스테이지",app.P.goal_stage(p)==12)
	app.go("home")
	await frames(20)
	var said=" / ".join(spoken(app.base))
	check("로비가 퍼펙트 도전을 권한다",said.contains("퍼펙트 도전"),said.left(160))
	p.perfect=range(1,37)
	app.go("adventure",{"mode":"main"})
	await frames(20)
	check("모두 깨면 강조하지 않는다",app.base.get("chart")==null or app.base.chart.goal==-1)

## 이전 판에서 넘어온 해금은 화면에서도 열려 있다.
func test_old_gate():
	app.close(true)
	var p=app.store.value
	p.cleared=10
	p.stageGate=18
	check("해금 기준",app.P.unlock_stage(p)>=18,str(app.P.unlock_stage(p)))
	app.go("adventure",{"mode":"monthly"})
	await frames(20)
	await tap("tier_hard")
	check("어려움을 고를 수 있다",app.session.get("tier","easy")=="hard",str(app.session.get("tier")))

