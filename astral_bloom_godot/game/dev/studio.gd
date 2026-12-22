extends "res://ui/painter.gd"
## Developer workspace. Both previews run the same native flight graph independently.
const Lane=preload("res://dev/lane.gd")
var early_score=preload("res://dev/classic_audio.gd").new()
var comparison=false
var bench_state={}
var former_state={"choice":[0,0],"skin":[-1,-1],"trial":4,"zone":10,"card":0,"mode":1,"gap":380.,"rank":3,"seed":41,"avoid":true}
const Mixer=preload("res://view/sound.gd")
const Archive=preload("res://state/archive.gd")
const Art=preload("res://view/library.gd")
const SPEED=[.25,.5,1.,2.]
const SEEDS=[41,97,203,311,523]
const TONES=[Color("87ecdf"),Color("ffca8b")]
const TRIALS=["고정 표적","좌우 이동","다섯 표적","일반 구간","보스 패턴"]
const HEADS=["무기","100","260","450","이동","다섯","첫 타","보스전","피격","스침","소거","봄 단일","봄 다섯"]
const FIELDS=["label","near","mid","boss","moving","crowd","firstHit","dps","hits","graze","cancelled","single","crowd_ult"]
var frameset=[Rect2(22,122,292,584),Rect2(332,122,292,584)]
var lanes=[]
var choice=[0,3]
var skin=[-1,-1]
var costumes=[[],[]]
var rank=3
var zone=0
var card=0
var mode=1
var rate=2
var trial=0
var gap=260.
var rng_seed=41
var listen=-1
var avoid=true
var stopped=false
var finding=-1
var drag_id=-8
var stats=[]
var stat_column=7
var descending=true
var pick_side=0
var data_ready=false
var sheet_index=0
var label_status="검수 당시의 측정표입니다. 새 밸런스는 ‘측정표 갱신’을 실행하면 반영돼요."
var flare=GradientTexture2D.new()
var mixer=Mixer.new()
var dt_pool=0.
var movie=false
var loading=true
var closing=false
var attempts=0

func _ready():
	W=1280.
	H=800.
	wide=true
	ar=Archive.new()
	d=ar.data
	lib=Art.new(ar)
	font_main=load("res://type/NotoSansKR.ttf")
	font_show=load("res://type/Cinzel.ttf")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ramp=Gradient.new()
	ramp.offsets=PackedFloat32Array([0,.14,.42,.78,1.])
	ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.82),Color(1,1,1,.34),Color(1,1,1,.045),Color(1,1,1,0)])
	flare.width=192;flare.height=192
	flare.gradient=ramp
	flare.fill=GradientTexture2D.FILL_RADIAL
	flare.fill_from=Vector2(.5,.5);flare.fill_to=Vector2(1,.5)
	add_child(mixer)
	add_child(early_score)
	ar.prefs.sound=false
	mixer.sync(ar.prefs)
	for i in 2:
		var v=Lane.new()
		lanes.append(v)
		add_child(v)
		v.bind(self,i)
	resized.connect(arrange)
	arrange()
	read_stats()
	page="play"
	reset()
	loading=false

func arrange():
	if size.x<=0. or size.y<=0.:return
	zoom=minf(size.x/W,size.y/H)
	var dims=Vector2(W,H)*zoom
	safe=Rect2((size-dims)*.5,dims)
	get_viewport().oversampling_override=clampf(ceilf(zoom*4.)*.25,1.,3.5)
	for v in lanes:v.fit()
	queue_redraw()

func read_stats():
	var file="res://../work/measurements/latest.json"
	if not FileAccess.file_exists(file):file="res://../proof/balance.json"
	if not FileAccess.file_exists(file):return
	var doc=JSON.new()
	if doc.parse(FileAccess.get_file_as_string(file))!=OK:return
	var report=doc.data
	if not report is Dictionary or not report.has("units"):return
	stats=[]
	if report.has("signature"):
		if report.signature==preload("res://dev/census.gd").signature():
			label_status="현재 전투 소스와 일치    ·    "+report.timestamp.replace("T","   ")+"    ·    Godot에서 직접 측정"
		else:label_status="이전 측정치    ·    전투 또는 데이터가 바뀌었습니다. ‘측정표 갱신’을 실행하면 반영돼요."
	for hero in report.units:
		for w in hero.weapons:
			var row=w.duplicate(true)
			row.slot=stats.size()
			row.actor=hero.name
			row.label=hero.name+"  /  "+w.name
			for k in row.battle:row[k]=row.battle[k]
			row.ultimate=hero.ultimate
			row.single=hero.ultimate.single
			row.crowd_ult=hero.ultimate.crowd
			stats.append(row)
	data_ready=stats.size()>0

func mode_id():
	return ar.MODES[mode]

func choose(i,idx):
	choice[i]=clampi(idx,0,d.HEROES.size()*2-1)
	skin[i]=-1
	find_costumes(i)

func find_costumes(i):
	costumes[i]=[-1]
	for j in d.COSTUMES.size():
		if d.COSTUMES[j].hero==int(choice[i]/2):costumes[i].append(j)

func reset():
	dt_pool=0.
	for i in 2:
		find_costumes(i)
		lanes[i].start()
		lanes[i].present(0.)
	attempts+=1
	song()
	queue_redraw()

func song():
	var past=listen==0 and comparison
	ar.prefs.sound=listen>=0 and not past
	mixer.sync(ar.prefs)
	if ar.prefs.sound:mixer.play_song(str(zone if trial>=3 or comparison else 0)+("-boss" if trial==4 else "-stage"))
	var ix=mini(6,int(lanes[0].game.dungeon.get("specialType",zone))) if past else 0
	early_score.set_score(past,ix,trial==4)
	early_score.freeze(paused_preview())
	mixer.paused=paused_preview()

func paused_preview():
	return stopped or finding>=0 or page=="table"

func daybreak():
	for v in lanes:
		v.arena.visible=page=="play"
		v.arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_ALWAYS if page=="play" else SubViewport.UPDATE_DISABLED
		v.set_paused(paused_preview())
	mixer.paused=paused_preview()
	early_score.freeze(paused_preview())
	queue_redraw()

func advance():
	for v in lanes:v.tick()

func paint_steps(n):
	for v in lanes:v.present(n/60.)
	queue_redraw()

func _process(delta):
	if loading or closing:return
	now+=delta
	lib.warm_slice(2200)
	if not paused_preview() and not movie:
		dt_pool+=minf(.12,delta)*SPEED[rate]*60.
		var steps=mini(10,int(dt_pool))
		if steps>0:
			for j in steps:advance()
			dt_pool-=steps
			paint_steps(steps)
	if page=="play":queue_redraw()

func shutdown():
	closing=true
	set_process(false)
	hide()
	for lane in lanes:lane.release()
	early_score.set_score(false,0,false)
	mixer.shutdown()

func steer(pt):
	for rect in frameset:
		if rect.has_point(pt):
			var pos=(pt-rect.position)*Vector2(450,900)/rect.size
			for v in lanes:v.command(pos)
			return true
	return false

func tap(id,pt,down):
	if down and page=="play" and finding<0 and steer(pt):
		drag_id=id
		return
	if not down and id==drag_id:
		drag_id=-8
		return
	if down:pressed=hit(pt)
	else:
		var code=pressed
		pressed=""
		if code and hit(pt)==code:execute(code)
	queue_redraw()

func _input(e):
	if loading or closing:return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if finding>=0:finding=-1
			elif page=="table":page="play"
			else:stopped=true
			daybreak()
			return
		if page!="play" or finding>=0:return
		var code={KEY_SPACE:"pause",KEY_PERIOD:"step",KEY_R:"reset",KEY_B:"bomb",KEY_1:"trigger/0",KEY_2:"trigger/1",KEY_LEFT:"speed/"+str(maxi(0,rate-1)),KEY_RIGHT:"speed/"+str(mini(3,rate+1))}.get(e.keycode,"")
		if code:execute(code)
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:tap(-1,(e.position-safe.position)/zoom,e.pressed)
	elif e is InputEventMouseMotion:
		var pt=(e.position-safe.position)/zoom
		if drag_id==-1:steer(pt)
		hot=hit(pt)
		queue_redraw()
	elif e is InputEventScreenTouch:tap(e.index,(e.position-safe.position)/zoom,e.pressed)
	elif e is InputEventScreenDrag and drag_id==e.index:steer((e.position-safe.position)/zoom)

func snapshot():
	return {"choice":choice.duplicate(),"skin":skin.duplicate(),"trial":trial,"zone":zone,"card":card,"mode":mode,"gap":gap,"rank":rank,"seed":rng_seed,"avoid":avoid}

func switch_context(value):
	if value==comparison:return
	if value:bench_state=snapshot()
	else:former_state=snapshot()
	comparison=value
	var next=former_state if value else bench_state
	choice=next.choice.duplicate()
	skin=next.skin.duplicate()
	trial=next.trial
	zone=next.zone
	card=next.card
	mode=next.mode
	gap=next.gap
	rank=next.rank
	rng_seed=next.seed
	avoid=next.avoid
	finding=-1
	reset()

func execute(code):
	var k=code.get_slice("/",0)
	var i=int(code.get_slice("/",1))
	var retry=false
	match k:
		"play":page="play";switch_context(false)
		"classic":page="play";switch_context(true)
		"swap":
			choice.reverse()
			skin.reverse()
			retry=true
		"table":
			switch_context(false)
			read_stats()
			if data_ready:page="table";finding=-1
		"sheet":sheet_index=(sheet_index+1)%ceili(stats.size()/18.)
		"side":pick_side=i
		"assign":
			if i<d.HEROES.size()*2:
				choose(pick_side,i)
				pick_side=1-pick_side
				retry=true
		"sort":
			sheet_index=0
			descending=not descending if i==stat_column else i!=0 and i!=6 and i!=8
			stat_column=i
		"find":finding=i
		"done":finding=-1
		"pilot":
			if finding>=0 and (not comparison or i<18):
				choose(finding,i)
				if comparison:choose(1,i)
				finding=-1
				retry=true
		"outfit":
			var pool=costumes[i]
			skin[i]=pool[(pool.find(skin[i])+1)%pool.size()]
			lanes[i].update_skin()
			lanes[i].present(0.)
		"pause":stopped=not stopped
		"step":
			stopped=true
			advance()
			paint_steps(1)
		"bomb":
			for v in lanes:v.bloom()
			paint_steps(0)
		"trigger":
			lanes[i].bloom()
			paint_steps(0)
		"seed":rng_seed=SEEDS[(SEEDS.find(rng_seed)+1)%SEEDS.size()];retry=true
		"reset":retry=true
		"avoid":avoid=not avoid
		"sound":listen=i;song()
		"power":rank=i;retry=true
		"distance":gap=float(i);retry=true
		"speed":rate=i
		"trial":trial=i;retry=true
		"zone":zone=i;card=0;retry=true
		"card":card=i;retry=true
		"mode":mode=(mode+1)%ar.MODES.size();retry=true
		"fx":ar.prefs.effects=not ar.prefs.effects;paint_steps(0)
	if retry:reset()
	daybreak()

func nickname(idx):
	return d.HEROES[int(idx/2)].name+"   /   "+d.HEROES[int(idx/2)].weapons[idx%2].name

func _draw():
	if loading or closing:return
	canvas()
	areas.clear()
	fill(Rect2(-1600,-1000,4600,3100),Color("050b19"))
	fill(Rect2(0,0,W,H),DEEP)
	fill(Rect2(0,0,W,60),INK)
	picture(lib.get_tex("sigil"),Vector2(40,30),39)
	txt("Astral Bloom",73,29,21,GOLD,-700)
	txt("전투 실험실",269,29,21,MILK,800)
	txt("검수 전용   ·   진행 기록에 영향 없음",424,29,14,BLUE,500,244)
	if page=="play" and not comparison:keycap("swap",Rect2(670,10,111,40),"A · B 교환",0,14)
	keycap("classic",Rect2(789,10,143,40),"개편 전후",2 if comparison else 0,15)
	keycap("play",Rect2(938,10,142,40),"나란히 비교",2 if page=="play" and not comparison else 0,15)
	keycap("table" if data_ready else "",Rect2(1085,10,173,40),"18종 측정표" if stats.size()==18 else "측정표",2 if page=="table" else 0,15)
	rule(0,60,W)
	if page=="table":
		table()
		return
	flight()
	if finding>=0:roster()
	else:controls()

func flight():
	for i in 2:
		var v=lanes[i]
		var r=frameset[i]
		var x=r.position.x
		var dy=Color(TONES[i])
		var g=v.game
		fill(Rect2(x,76,36,34),dy)
		txt("A" if i==0 else "B",x,93,18,DEEP,-800,36,C)
		var title=("개편 전     " if i==0 else "현재     ")+nickname(choice[i]) if comparison else nickname(choice[i])
		txt(title,x+46,93,15 if comparison else 16,MILK,700,r.size.x-46)
		draw_rect(r.grow(1.),alpha(dy,.69),false,2.)
		var ready=g.phase in ["wave","boss","warning"] and g.bombTime<=0.
		keycap("trigger/"+str(i) if ready else "",Rect2(x,722,91,51),"봄  [%d]"%(i+1) if ready else ("%.1f초"%g.bombTime if g.bombTime>0. else "준비"),0,15)
		txt("누적 피해",x+105,727,13,BLUE,500)
		txt(number(g.stats.damage),x+105,758,21,dy,800,92)
		txt("피격  %d"%g.stats.deaths,x+216,731,13,MILK,700,73,R)
		txt("스침  %d"%g.graze,x+216,757,13,BLUE,500,73,R)
	bar(Vector2(642,60),Vector2(642,800),LINE)

func row(x,y,w,h,names,prefix,idx,values=[]):
	var dx=(w+6.)/names.size()
	for i in names.size():
		var id=str(i) if values.is_empty() else str(values[i])
		keycap(prefix+"/"+id,Rect2(x+i*dx,y,dx-6,h),str(names[i]),2 if i==idx else 0,14)

func compare_panel(x,w):
	row(x,77,w,38,["보스 탄막","일반 구간","공격과 필살기"],"trial",[4,3,0].find(trial),[4,3,0])
	var pick=Rect2(x,127,w,62)
	border(pick,PAPER,MINT if active("find/0") else LINE)
	var a=lanes[0]
	var g=a.game
	crop(a.art.actor(a.hero),Rect2(x+9,128,76,59),a.art.eyes(a.hero),.55)
	txt(nickname(choice[0]),x+96,157,19,MILK,800,310)
	txt("양쪽 함께 변경",x+w-180,157,14,BLUE,600,134,R)
	symbol("drop",Vector2(x+w-22,157),10,BLUE)
	target("find/0",pick)
	var old="이전 규칙"
	var now_play="현재 규칙"
	if trial==4:
		old=g.stage.pattern[card]
		now_play=d.SPELLS[zone][card].name
	elif trial==3:
		old=g.dungeon.rooms[0]
		now_play=d.DUNGEONS[zone].rooms[0]
	else:
		old=g.hero.bomb
		now_play=d.HEROES[a.hero].bomb
	for j in 2:
		var xx=x+j*299
		var r=Rect2(xx,201,292,64)
		fill(r,alpha(TONES[j],.08))
		fill(Rect2(xx,201,3,64),TONES[j])
		txt("A   /   개편 전     ad9ba240" if j==0 else "B   /   현재     Godot 4.8",xx+15,217,13,TONES[j],700)
		txt(old if j==0 else now_play,xx+15,246,17,MILK,700,260)
	txt("파워",x,298,15,BLUE,600)
	row(x+58,278,301,40,["P1","P2","P3","P4","P5"],"power",rank-1,[1,2,3,4,5])
	keycap("seed",Rect2(x+370,278,102,40),"시드  %d"%rng_seed,0,14)
	keycap("avoid" if trial!=0 else "",Rect2(x+478,278,113,40),("자동 회피" if avoid else "중앙 고정") if trial!=0 else "시작 380",2 if avoid and trial!=0 else 0,14)
	var names=d.DUNGEONS.map(func(a0):return a0.name)
	for j in 3:row(x,332+j*39,w,34,names.slice(j*4,j*4+4),"zone",zone-j*4,[j*4,j*4+1,j*4+2,j*4+3])
	if trial==4:
		row(x,455,w,36,["1페이즈","2페이즈","3페이즈"],"card",card)
	else:
		txt("첫 방을 반복해서 진행해요." if trial==3 else "거리 380에서 시작해요. 개편 전 보스만 이동하며, 양쪽 모두 공격하지 않아요.",x,474,15,BLUE,600)
	txt("같은 원화와 기본 의상   ·   보통 난이도   ·   음악은 A와 B를 번갈아 들어 보세요.",x,520,14,BLUE,500,w)

func controls():
	var x=663.
	var w=591.
	if comparison:compare_panel(x,w)
	else:regular_panel(x,w)
	playback(x,w)

func regular_panel(x,w):
	row(x,77,w,38,TRIALS,"trial",trial)
	for i in 2:
		var v=lanes[i]
		var y=131.+i*63
		var key="find/"+str(i)
		var r=Rect2(x,y,437,55)
		border(r,PAPER,TONES[i] if active(key) else LINE)
		txt("A" if i==0 else "B",x+14,y+27,19,TONES[i],-800)
		crop(v.art.actor(v.hero),Rect2(x+42,y+3,59,49),v.art.eyes(v.hero),.55)
		txt(nickname(choice[i]),x+120,y+27,17,MILK,800,273)
		symbol("drop",Vector2(x+410,y+27),10,TONES[i])
		target(key,r)
		var label=d.COSTUMES[skin[i]].name if skin[i]>=0 else "기본 의상"
		keycap("outfit/"+str(i) if costumes[i].size()>1 else "",Rect2(x+445,y,146,55),label,0,15)
	rule(x,262,w)
	txt("파워",x,298,15,BLUE,600)
	row(x+58,278,301,40,["P1","P2","P3","P4","P5"],"power",rank-1,[1,2,3,4,5])
	keycap("fx",Rect2(x+371,278,100,40),"효과 켬" if ar.prefs.effects else "간소화",0,14)
	keycap("seed" if trial>=3 else "",Rect2(x+479,278,112,40),"시드  %d"%(rng_seed if trial>=3 else 41),0,14)
	if trial>=3:
		var names=d.DUNGEONS.map(func(a):return a.name)
		for j in 3:
			row(x,332+j*39,w,34,names.slice(j*4,j*4+4),"zone",zone-j*4,[j*4,j*4+1,j*4+2,j*4+3])
		if trial==4:
			var titles=[]
			for i in 3:titles.append("%d   %s"%[i+1,d.SPELLS[zone][i].name])
			row(x,455,w,36,titles,"card",card)
		else:txt("첫 구역을 반복합니다. 전투가 끝나면 처음부터 다시 재생해요.",x,474,15,BLUE)
		keycap("mode",Rect2(x,502,109,37),d.DIFFICULTIES[mode].name,0,14)
		keycap("avoid",Rect2(x+116,502,126,37),"자동 회피" if avoid else "중앙 고정",2 if avoid else 0,14)
		txt(d.DUNGEONS[zone].boss if trial==4 else d.DUNGEONS[zone].rooms[0],x+252,521,15,MILK,700,330,R)
	else:
		if trial==2:
			txt("다섯 표적",x,354,16,MILK,700)
			txt("한 번에 여러 적을 맞힐 때의 총 피해를 측정합니다.",x+104,354,15,BLUE,500,480,R)
		else:
			txt("표적 거리",x,354,15,BLUE,600)
			row(x+95,334,496,40,["100   근거리","260   기준","450   원거리"],"distance",[100,260,450].find(int(gap)),[100,260,450])
		station_chart(Vector2(x,395),w,140)

func playback(x,w):
	rule(x,551,w)
	for i in 2:
		var v=lanes[i]
		var dx=x+305*i
		txt("A" if i==0 else "B",dx,582,16,TONES[i],-700)
		txt("%0.1f"%v.dps() if v.frames>=30 else "—",dx+26,581,28,TONES[i],800,113)
		txt("DPS",dx+136,583,13,BLUE,600)
		txt("첫 타  %.2f초"%(v.first_hit/60.) if v.first_hit>=0 else "명중 대기",dx+179,582,13,MILK,600,103,R)
	var manual=lanes[0].manual_left>0
	txt("수동 이동  %.1f초"%(lanes[0].manual_left/60.) if manual else "플레이 화면을 누르거나 끌면 두 수호자가 함께 움직입니다.",x,618,14,MINT if manual else BLUE,500,425)
	txt("%.2fs    /    %d f"%[lanes[0].frames/60.,lanes[0].frames],x+421,618,14,MILK,600,170,R)
	row(x,644,313,39,["¼ 배","½ 배","1 배","2 배"],"speed",rate)
	row(x+330,644,261,39,["무음","A 듣기","B 듣기"],"sound",listen+1,[-1,0,1])
	keycap("pause",Rect2(x,696,174,46),"재생  Space" if stopped else "정지  Space",0,15)
	keycap("step",Rect2(x+181,696,112,46),"한 프레임",0,15)
	keycap("reset",Rect2(x+300,696,115,46),"재시작  R",0,15)
	keycap("bomb",Rect2(x+422,696,169,46),"동시 봄   B",1,16)
	txt("최근 4초의 초당 피해   ·   유물 없음   ·   고정 파워와 생명 보충   ·   초당 60틱",x,772,14,BLUE,500,591)

func station_chart(pos,w,h):
	var r=Rect2(pos,Vector2(w,h))
	fill(r,Color("0e1e35"))
	var peak=1.
	for v in lanes:
		if v.log_damage:peak=maxf(peak,v.log_damage.max())
	peak=ceilf(peak/100.)*100.
	var top=pos.y+21
	var bottom=pos.y+h-16
	for i in 3:
		var y=lerpf(top,bottom,i*.5)
		rule(pos.x+61,y,w-77,LINE)
		txt(number(peak*(1.-i*.5)),pos.x,y,12,BLUE,600,51,R)
	for j in [1,0]:
		var history=lanes[j].log_damage
		if history.size()<2:continue
		var pts=PackedVector2Array()
		for i in history.size():
			var x=pos.x+w-16-(history.size()-i-1)*(w-77)/72.
			pts.append(Vector2(x,lerpf(bottom,top,history[i]/peak)))
		draw_polyline(pts,TONES[j],2.,true)
		draw_circle(pts[-1],3.,TONES[j],true,-1.,true)

func roster():
	var x=663.
	var w=591.
	txt("함께 비교할 무기" if comparison else ("A에 배치할 무기" if finding==0 else "B에 배치할 무기"),x,98,22,TONES[finding],800)
	keycap("done",Rect2(x+469,76,122,44),"닫기  Esc",0,15)
	var count=mini(9,d.HEROES.size()) if comparison else d.HEROES.size()
	var dy=minf(68.,614./count)
	for j in count:
		var h=d.HEROES[j]
		var y=133+dy*j
		var box=Rect2(x,y,dy-6,dy-6)
		fill(box,PAPER)
		crop(lib.actor(j),box,lib.eyes(j),.58)
		txt(h.name,x+dy+4,y+dy*.5-3,15,MILK,700,121)
		for k in 2:
			var id=j*2+k
			keycap("pilot/"+str(id),Rect2(x+195+200*k,y,195,dy-7),h.weapons[k].name,2 if choice[finding]==id else 0,15)
	txt("개편 전부터 있던 9명의 수호자와 18종 무기를 양쪽에 함께 배치합니다." if comparison else "무기는 실험실 안에서만 바뀝니다. 의상 버튼으로 외형도 비교할 수 있어요.",x,770,14,BLUE,500,w)

func val(row0,k):
	var a=row0.get(FIELDS[k])
	if a==null:return "—"
	if k==0:return a
	if k in [6,8]:return "%.2f"%a
	return "%.1f"%a

func rank_order(a,b):
	var k=FIELDS[stat_column]
	var u=a[k] if a[k]!=null else -1.
	var v=b[k] if b[k]!=null else -1.
	if u==v:return a.slot<b.slot
	return u>v if descending else u<v

func table():
	txt("무기별 고정 측정치",26,98,22,MILK,800)
	txt("열 제목으로 정렬    ·    행을 눌러 해당 무기를 배치",246,98,15,BLUE,500)
	for i in 2:
		keycap("side/"+str(i),Rect2(685+i*292,77,284,42),("A    " if i==0 else "B    ")+nickname(choice[i]),2 if i==pick_side else 0,14)
	var rows=stats.duplicate()
	rows.sort_custom(rank_order)
	if rows.size()>18:
		sheet_index=clampi(sheet_index,0,ceili(rows.size()/18.)-1)
		keycap("sheet",Rect2(566,77,108,42),"%d / %d  〉"%[sheet_index+1,ceili(rows.size()/18.)],0,14)
		rows=rows.slice(sheet_index*18,sheet_index*18+18)
	var columns=[220,82,82,82,82,82,73,92,75,75,75,105,105]
	var y=134.
	var x=24.
	for i in columns.size():
		var chosen=i==stat_column
		var id="sort/"+str(i)
		var bounds=Rect2(x,y,columns[i]-2,36)
		fill(bounds,Color("204251") if chosen or active(id) else PAPER)
		txt(HEADS[i]+(("  ▼" if descending else "  ▲") if chosen else ""),x+11,y+17,15,MINT if chosen else MILK,700,columns[i]-22,L if i==0 else R)
		target(id,bounds)
		x+=columns[i]
	y+=39.
	for j in rows.size():
		var r=rows[j]
		var id="assign/"+str(r.slot)
		var index=choice.find(r.slot)
		var bounds=Rect2(24,y,1230,29.)
		if active(id) or index>=0:fill(bounds,Color("233a51") if active(id) else alpha(TONES[index],.13))
		elif j%2==0:fill(bounds,Color("0f1c33"))
		x=24.
		for k in columns.size():
			var fg=TONES[index] if index>=0 else (MILK if stat_column==k or k==0 else BLUE)
			txt(val(r,k),x+11,y+14,14,fg,700 if k==stat_column else 500,columns[k]-21,L if k==0 else R)
			x+=columns[k]
		target(id,bounds)
		y+=29.5
	rule(24,716,1231)
	txt("P3   ·   거리별 초당 피해와 첫 타 시간(초)   ·   보스전 15회 평균   ·   피격 / 스침 / 소거는 분당 횟수   ·   마지막 두 열은 필살기 총 피해",27,741,15,BLUE,500)
	txt(label_status,27,770,14,GOLD,600)
