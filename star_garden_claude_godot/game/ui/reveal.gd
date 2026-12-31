extends "res://ui/page.gd"
## 소환 결과 연출. 보상은 이 화면이 열리기 전에 이미 저장되어 있다.
## 화면 회전, 빠른 탭, 건너뛰기는 보여 주는 방식만 바꾼다.
##
## 1. meteor: 등급 색 꼬리를 단 별이 떨어지고 빗면이 화면을 덮는다.
## 2. spot: SR 이상과 처음 만난 동료를 한 명씩 소개한다.
##    한 색 그림자 → 타격 → 제 색 → 이름판 → 대사 순서로 나온다.
##    UR 동료는 타격 뒤에 상반신 원화가 화면을 열고, 전투 모습이 그 앞으로 뛰어 내려온다.
## 3. grid: 기울어진 카드가 차례로 뒤집힌다.
const Starfall=preload("res://ui/starfall.gd")
const Confetti=preload("res://ui/confetti.gd")
const Shade=preload("res://ui/silhouette.gdshader")
const LOOK={
	"C":{"day":["f6fbff","d3e4f2"],"night":["2b3a72","151d47"],"hue":"7f98c2","bits":["ffffff","9fb6d8","6cd6e8"]},
	"R":{"day":["f0f9ff","b3dbfb"],"night":["24509d","121c4e"],"hue":"2f8cf0","bits":["ffffff","45b8ff","2f83ec","7fe6f2"]},
	"SR":{"day":["fbf4ff","dbc3ff"],"night":["51349c","1c1650"],"hue":"9255ee","bits":["ffffff","b985ff","ff8fc4","7fd8ff"]},
	"UR":{"day":["fffdf0","ffd6c4"],"night":["8a4160","2c1848"],"hue":"ff8a3d","bits":["ffffff","ffd93b","ff7d5c","ff8fb0","53dcee"]}}
const BEATS={
	"royal":[.12,.96,1.56,1.80,1.88,2.52],
	"royal_dupe":[.0,.28,.50,.60,.64,.98],
	"grand":[.12,1.00,1.16,1.38,1.46,2.10],
	"acquire":[.08,.62,.76,.96,1.02,1.58],
	"relic":[.06,.50,.62,.80,.86,1.24],
	"dupe":[.0,.28,.36,.44,.48,.80]}
var banner
var relic=false
var table
var list_=[]
var spots=[]
var active=0
var best="C"
var score=-1
var fresh_count=0
var joker=false
var bonus=[]
var state="meteor"
var seconds=.0
var since=.0
var backdrop
var stage
var front
var controls
var rank=0
var hue=GOLD
var winner
var cast
var beat
var meteor
var intro
var actor
var actor_home:Vector2
var ghost
var ghost_home:Vector2
var sash
var sash_home:Vector2
var ground
var stars=[]
var nameplate
var name_home:Vector2
var quote_
var quote_home:Vector2
var words
var signet
var feet:Vector2
var grand=false
var unfold=[.0,.0]
var picture
var picture_cut:Rect2
var bands=[]
var floor_
var floor_y=.0
var stand:Vector2
var stand_k=1.
var veil
var cue_fired=false
var burst_fired=false
var can_continue=false
var deal_time=.0
var deck
var cards=[]
var row
var button_
var caption
var count_text
var count_box
var skip
var show_all

func build():
	banner=vm.get("banner","normal")
	relic=banner=="relic"
	table=P.R if relic else P.H
	list_=vm["items"]
	joker=vm.get("lucky_stage",false)
	bonus=vm.get("bonus",[])
	for item in list_:
		var h=table[item.id]
		var q=P.rarity(item.id,table)
		if q>score:
			score=q
			best=h.rarity
		if item.fresh:fresh_count+=1
		if item.fresh or h.rarity in ["UR","SR"]:spots.append(item)
	state=vm.get("state","meteor")
	seconds=vm.get("time",.0)
	since=vm.get("since",.0)
	active=vm.get("active",0)
	hue=Color(LOOK[best].hue)
	rank=score
	backdrop=skyfield(self,screen)
	stage=layer(self,screen)
	front=layer(self,screen)
	controls=layer(self,screen)
	var catch_=click(controls,screen,"advance",advance)
	catch_.sound=""
	catch_.no_zoom=true
	var bw=112. if wide else 98.
	skip=btn(controls,Rect2(W-margin-bw,20,bw,44),"skip","건너뛰기",skip_spots,"light",15,"skip")
	show_all=btn(controls,Rect2(W-margin-bw,H-70,bw,46),"show_all","모두 보기",immediate,"light",15,"list")
	captions()
	match state:
		"grid":start_grid(true)
		"deal":start_grid(reduced)
		"spot":start_spot(false)
		_:
			if reduced:
				if spots:start_spot()
				else:start_grid(true)
			else:opening()
	sync()

func tone_sky(grade):
	var pair=LOOK[grade]["day" if bright else "night"]
	backdrop.material.set_shader_parameter("high",Color(pair[0]))
	backdrop.material.set_shader_parameter("low",Color(pair[1]))
	backdrop.material.set_shader_parameter("facet",Color(1.,1.,1.,.72) if bright else Color(Color(LOOK[grade].hue),.26))
	backdrop.material.set_shader_parameter("unit",230. if wide else 180.)

func opening():
	state="meteor"
	skip.visible=false
	caption.visible=false
	count_box.visible=false
	intro=layer(stage,screen)
	cutout(intro,"title-wide" if wide else "title-tall",screen,0.,0.,Vector2(.5,.2),{"dusk":0. if bright else 1.})
	var tails=[Color(LOOK[best].hue)]
	if best=="UR":tails=[Color("ffcf2e"),Color("ff7d5c"),Color("ff8fb0")]
	elif best=="SR":tails=[Color("9255ee"),Color("ff8fc4")]
	var first=table[spots[0].id].rarity if spots else best
	meteor=place(stage,Starfall.new(),screen).arrange(Vector2(W*(.40 if wide else .5),H*.50),tails,Color(LOOK[first]["day" if bright else "night"][0]))
	if seconds<.01:app.cue("meteor")

func captions():
	caption=txt(controls,"",Rect2(W-margin-250,H-54,244,34),15,WHITE,760,RIGHT)
	count_text=pin_text("")

func pin_text(value):
	count_box=plate(controls,Rect2(margin,22,120,40),"light",{"corner":7.,"depth":3.,"soft":9.,"edge":0.})
	return txt(count_box,value,Rect2(0,0,120,40),16,WHITE,800,MID)

func set_count(value):
	count_text.text=value
	count_box.size.x=A.measure(value,16,800)+32.
	count_text.size.x=count_box.size.x
	count_box.visible=true

func _process(dt):
	if app.top()!=self or not is_visible_in_tree():return
	var delta=minf(dt,.104)
	if not reduced:since+=delta
	seconds+=delta
	match state:
		"meteor":animate_comet()
		"spot":animate_spot()
		"deal":deal_cards()
	sync()

func sync():
	vm.time=seconds
	vm.since=since
	vm.state=state
	vm.active=active

func reveal_(start,span):
	if reduced:return 1.
	return 1.-pow(1.-clampf((seconds-start)/span,.0,1.),3.)

func overshoot(start,span):
	if reduced:return 1.
	var t=clampf((seconds-start)/span,.0,1.)-1.
	return 1.+2.4*t*t*t+1.4*t*t

func animate_comet():
	meteor.trace(seconds)
	var push=smoothstep(.0,Starfall.HIT,seconds)
	intro.pivot_offset=size*.5
	intro.scale=Vector2.ONE*(1.+.06*push)
	if seconds>=Starfall.HIT and not burst_fired:
		burst_fired=true
		app.cue("gate")
	if seconds>=Starfall.END:
		if spots:start_spot()
		else:start_grid()

func discard(parent):
	for child in parent.get_children():
		child.hide()
		child.queue_free()

func start_spot(reset=true):
	if active>=spots.size():
		start_grid()
		return
	discard(stage)
	discard(front)
	cast=spots[active]
	winner=table[cast.id]
	rank=P.rarity(cast.id,table)
	hue=Color(LOOK[winner.rarity].hue)
	grand=rank==3 and not relic
	beat=BEATS[("royal" if cast.fresh else "royal_dupe") if grand else "dupe" if not cast.fresh else "relic" if relic else "grand" if rank==3 else "acquire"]
	if reset:seconds=.0
	state="spot"
	can_continue=false
	cue_fired=not reset and seconds>=beat[1]-.47
	burst_fired=not reset and seconds>=beat[1]
	if reduced:seconds=beat[5]
	tone_sky(winner.rarity)
	compose()
	set_count(("행운의 보너스   " if joker else "")+"%d / %d"%[active+1,spots.size()])
	skip.visible=true
	show_all.visible=false
	caption.visible=true
	caption.text=""
	animate_spot()
	sync()

# 화면 구성: 큰 등급 글자 → 사선 띠(눈매) → 동료 → 이름판과 대사.
func compose():
	var deep=Color("24407f") if bright else Color("131a44")
	feet=Vector2(W*.29,H*.875) if wide else Vector2(W*.5,H*(.665 if not small else .63))
	var n=minf(H*.80,W*.50) if wide else minf(W*.90,feet.y-H*.13)
	var gx=W*.735 if wide else W*.5
	var gp=H*.52 if wide else W*.68
	if winner.rarity=="SR":gp*=.92
	ghost=txt(stage,winner.rarity,Rect2(gx-W,H*(.205 if wide else .185)-gp*.7,W*2.,gp*1.4),roundi(gp),Color.WHITE,900,MID,"slant",0,0,false)
	ghost.add_theme_color_override("font_color",Color(1.,1.,1.,.80) if bright else Color(hue.lightened(.35),.22))
	ghost_home=ghost.position
	# 띠는 화면보다 넓은 층을 통째로 돌린다.
	var bh=H*(.30 if wide else .185)
	var bw=W*1.34
	sash=layer(stage,Rect2(W*.5-bw*.5,H*(.375 if wide else .355)-bh*.5,bw,bh))
	sash.pivot_offset=sash.size*.5
	sash.rotation=-.105 if wide else -.15
	plate(sash,Rect2(0,-7,bw,bh+14),"tag",{"fill":hue,"lean":0.,"corner":0.,"facet":0.})
	plate(sash,Rect2(0,0,bw,bh),"royal",{"fill":[deep.lightened(.06),deep],"lean":0.,"corner":0.,"facet":.10,"drop":Color.TRANSPARENT,"edge":0.})
	if grand:
		for i in 5:over(sash,winner.rarity,Rect2(bw*(.08+.20*i),0,bw*.2,bh),roundi(bh*.62),Color(1.,1.,1.,.10),Color.TRANSPARENT,900,MID,"slant",0)
	elif not relic:
		# The illustrated reveal belongs to UR. Other grades run a star parade behind the SD actor.
		for i in 6:
			var n_=bh*(.43 if i%2 else .61)
			var mark=art(sash,A.icon("star"),A.center(Vector2(bw*(.13+.15*i),bh*.50),n_),Vector2(.5,.5),Color(hue,.3))
			mark.pivot_offset=mark.size*.5
			mark.rotation=(i%3-1)*.32
	else:
		var tex=A.frame(winner.atlas,winner.icon)
		for i in 7:art(sash,tex,Rect2(bw*(.06+.135*i),bh*.16,bh*.68,bh*.68),Vector2(.5,.5),Color(1.,1.,1.,.16))
	sash_home=sash.position
	ground=place(stage,preload("res://ui/votive.gd").new(),Rect2(feet.x-n*.46,feet.y-n*.92*.81-n*.015,n*.92,n*.92)).adorn(Color(winner.color),hue,false,bright,true)
	var span=Vector2(n,n)
	if relic:span*=.66
	var tex=A.frame(winner.atlas,winner.icon) if relic else A.figure(cast.id)
	actor=art(stage,tex,Rect2(feet-Vector2(span.x*.5,span.y*(1.22 if relic else .985)),span),Vector2(.5,1.))
	actor.pivot_offset=Vector2(actor.size.x*.5,actor.size.y)
	actor.material=ShaderMaterial.new()
	actor.material.shader=Shade
	actor.material.set_shader_parameter("tone",hue.lerp(Color.WHITE,.08 if bright else .25))
	actor_home=actor.position
	if grand:open_picture()
	write_card(deep)

# UR: 상반신 원화. 넓은 화면은 왼쪽 판, 세로 화면은 위쪽을 채우고 아래에 비스듬한 이름판을 깐다.
func open_picture():
	bands=[]
	floor_=null
	var paper=Color.WHITE if bright else Color("202c62")
	var box=Rect2(0,0,W*.585,H) if wide else Rect2(0,0,W,H*.66)
	if wide:
		# 한 자리를 지나는 색이 밝기 순서로만 바뀌게 놓는다. 어둡고 밝은 띠를 번갈아 두면 넓은 화면에서 번쩍인다.
		for part in [[28.,hue],[15.,A.LEMON],[8.,paper]] if bright else [[28.,paper],[20.,hue],[8.,A.LEMON]]:
			var b=plate(stage,Rect2(box.end.x+part[0]-W*1.3,-8.,W*1.3,H+16.),"tag",{"fill":part[1],"lean":SLOPE*50.,"steep":true,"corner":0.,"facet":0.,"drop":Color.TRANSPARENT})
			bands.append([b,b.position.x])
	var tex=A.bust(cast.id,box.size,2.05 if wide else 1.86,Vector2(.44,.42) if wide else Vector2(.5,.46))
	picture_cut=tex.region
	picture=image(stage,tex,box)
	picture.material=ShaderMaterial.new()
	picture.material.shader=preload("res://ui/photo.gdshader")
	var given={"extent":box.size,"corner":0.,"slash":H*SLOPE if wide else 0.}
	for k in given:picture.material.set_shader_parameter(k,given[k])
	if not wide:
		# 아래 판: 등급 색 띠 두 줄과 종이 한 장
		floor_y=H*.600
		floor_=layer(stage,Rect2(-W*.15,floor_y,W*1.3,H))
		floor_.pivot_offset=Vector2(floor_.size.x*.5,0.)
		floor_.rotation=-.105
		plate(floor_,Rect2(0,-16,W*1.3,H),"tag",{"fill":hue,"lean":0.,"corner":0.,"facet":0.,"drop":Color("14204f38"),"depth":-3.,"soft":14.})
		plate(floor_,Rect2(0,-7,W*1.3,H),"tag",{"fill":A.LEMON,"lean":0.,"corner":0.,"facet":0.,"drop":Color.TRANSPARENT})
		plate(floor_,Rect2(0,0,W*1.3,H),"tag",{"fill":paper,"lean":0.,"corner":0.,"facet":0.,"drop":Color.TRANSPARENT})
	var n=H*.40 if wide else H*.235
	stand=Vector2(W*.468,H*.945) if wide else Vector2(W-margin-n*.46,H*.665)
	stand_k=n/actor.size.y
	stage.move_child(ground,-1)
	stage.move_child(actor,-1)
	veil=ColorRect.new()
	veil.mouse_filter=MOUSE_FILTER_IGNORE
	place(stage,veil,screen)
	veil.color=Color(1.,1.,1.,0.)
	unfold=[beat[1]+(.24 if cast.fresh else .07),.46 if cast.fresh else .26]

func write_card(deep):
	var x=(W*.612 if grand else W*.535) if wide else margin+6.
	var width=W-x-margin-(20. if wide else 0.)
	var px=54 if wide else 39
	if small:px=34
	var top=H*(.50 if grand else .575) if wide else H*.640 if grand else feet.y+(18. if not small else 10.)
	nameplate=layer(front,Rect2(x,top,width,190))
	name_home=nameplate.position
	var bn=74. if wide else 60.
	badge(nameplate,winner.rarity,0,0,bn)
	stars.clear()
	for i in rank+1:
		var s=image(nameplate,A.icon("star"),A.center(Vector2(bn+22.+i*(25. if wide else 21.),bn*.28),26. if wide else 22.),Color("ffc21f"))
		stars.append(s)
	var value="NEW" if cast.fresh else "보유 +1"
	var sx=bn+26.+(rank+1)*(25. if wide else 21.)
	signet=tag(nameplate,Rect2(sx,bn*.28-13.,A.measure(value,14,900)+24.,26),value,ROSE if cast.fresh else AQUA,14,true)
	signet.pivot_offset=signet.size*.5
	var y=bn*.56+(12. if wide else 8.)
	var shown=px
	while shown>24 and A.measure(winner.name,shown,900,"title")>width-8.:shown-=1
	var tw=A.measure(winner.name,shown,900,"title")
	marker(nameplate,-3.,y+shown*.92,tw+12.,shown*.34)
	txt(nameplate,winner.name,Rect2(0,y,width,shown*1.36),shown,WHITE,900,LEFT,"title")
	y+=shown*1.36+(6. if wide else 3.)
	var role="유물" if relic else winner.title+"   ·   "+winner.role
	txt(nameplate,role,Rect2(1,y,width,26),17 if wide else 15,CREAM,760,LEFT)
	y+=26.+(14. if wide else 9.)
	var quote=replace_tokens(winner.text,relic_tokens(cast.id,1)) if relic else P.lines.JOIN_LINES.get(cast.id,P.lines.PARTNER_LINES[cast.id].greet[0])
	var fp=20 if wide else 16
	var space_=H-(name_home.y+y)-(74. if wide else 62.)
	var clean=A.compose(quote,width-36.,fp,650)
	while (clean.count("\n")+1)*(fp*1.5)+26.>space_ and fp>13:
		fp-=1
		clean=A.compose(quote,width-36.,fp,650)
	var qh=(clean.count("\n")+1)*fp*1.5+(34. if wide else 26.)
	quote_=plate(front,Rect2(x-2.,name_home.y+y,width+4.,qh),"light",{"corner":9.,"lean":0.,"edge":0.,"depth":3.,"soft":9.})
	quote_home=quote_.position
	plate(quote_,Rect2(0,10,4,qh-20.),"tag",{"fill":hue,"lean":0.,"corner":2.})
	words=para(quote_,clean,18,(qh-(clean.count("\n")+1)*fp*1.5)*.5+1.,width-36.,fp,WHITE,650,LEFT,roundi(fp*.26))

func animate_spot():
	var time=seconds
	var strike=beat[1]
	var enter=reveal_(beat[0],.30)
	var hit=0. if reduced else maxf(.0,time-strike)
	var flash=.0 if reduced else .74*smoothstep(strike-.05,strike,time)*(1.-smoothstep(strike,strike+.22,time))
	var after=reveal_(strike,.34)
	sash.position=sash_home+Vector2(W*1.25*(1.-reveal_(0.,.34)),0.)
	# 눈매 그림은 띠가 거의 멈춘 뒤에 떠오른다.
	ghost.position=ghost_home+Vector2(-W*.9*(1.-reveal_(.04,.42))+sin(since*.5)*5.,0.)
	actor.modulate.a=clampf((time-beat[0])/.10,0.,1.) if not reduced else 1.
	actor.position=actor_home+Vector2(0.,H*.045*(1.-enter))
	var pop=0. if reduced else .085*exp(-9.*hit)*cos(hit*26.)*(1. if time>=strike else 0.)
	actor.scale=Vector2.ONE*(.90+.04*enter+.06*after)+Vector2(-pop,pop)
	actor.material.set_shader_parameter("show",1. if reduced or time>=strike else 0.)
	actor.material.set_shader_parameter("flash",flash)
	if time>beat[1] and not reduced and not relic:
		actor.scale.y*=1.+.006*sin(since*2.3)
	if relic and not reduced:actor.position.y+=5.*sin(since*2.1)
	ground.modulate.a=enter
	if grand:animate_picture(time)
	if not cue_fired and time>=strike-.46:
		if not reduced:app.cue("rise")
		cue_fired=true
	if not burst_fired and time>=strike:
		burst_fired=true
		app.cue("join_"+winner.rarity.to_lower())
		if not reduced and hit<.28:
			var tints=LOOK[winner.rarity].bits.map(func(c):return Color(c))
			var mid=Vector2(feet.x,feet.y-actor.size.y*.52)
			var pieces=place(stage,Confetti.new(),screen).burst(mid,tints,[16,26,40,64][rank],H*(1.15 if wide else .95),[.9,1.,1.15,1.35][rank])
			stage.move_child(pieces,actor.get_index())
			if rank==3:place(stage,Confetti.new(),screen).burst(mid+Vector2(0,-H*.08),tints,22,H*1.35,1.5)
	var settle=reveal_(beat[2],.30)
	nameplate.position=name_home+Vector2(-54.*(1.-settle),0.)
	nameplate.modulate.a=settle
	for j in stars.size():
		var s=clampf((time-beat[2]-.10-j*.06)/.16,0.,1.) if not reduced else 1.
		stars[j].scale=Vector2.ONE*(s+.5*sin(PI*s))
	var stamp=1. if reduced else clampf((time-beat[3])/.14,0.,1.)
	signet.modulate.a=stamp
	signet.scale=Vector2.ONE*(1.9-.9*stamp)
	var talk=reveal_(beat[4]-.06,.22)
	quote_.modulate.a=talk
	quote_.position=quote_home+Vector2(0.,14.*(1.-talk))
	words.visible_ratio=1. if reduced else clampf((time-beat[4])/maxf(.05,beat[5]-beat[4]),0.,1.)
	if time>=beat[5] and not can_continue:
		can_continue=true
		caption.text="다음   ▶" if active+1<spots.size() else "소환 결과   ▶"
		if not reduced:pulse_in(caption,.0,Vector2(-9,0),.21)

func animate_picture(time):
	var t=1. if reduced else clampf((time-unfold[0])/unfold[1],0.,1.)
	var k=1.-pow(1.-t,3.4)
	picture.visible=t>0.
	var peak=0. if reduced else smoothstep(unfold[0]-.05,unfold[0]+.03,time)*(1.-smoothstep(unfold[0]+.05,unfold[0]+.30,time))
	veil.color.a=0. if wide else .30*peak
	# 원화는 한 걸음 물러나며 자리를 잡는다.
	var near=1.-.05*(1.-k)-(0. if reduced else .012*(1.+sin(since*.55-1.2)))
	var cut=picture_cut.size*near
	picture.texture.region=Rect2(picture_cut.position+(picture_cut.size-cut)*Vector2(.46,.42),cut)
	if wide:
		# 그림째 밀어 넣으면 얼굴과 옷의 밝고 어두운 자리가 같은 곳을 여러 번 지나간다. 그림은 거의 제자리에 두고 끝선만 연다.
		picture.position.x=-picture.size.x*.05*(1.-k)
		picture.material.set_shader_parameter("held",picture.size.x*.99*(1.-k))
		for i in bands.size():
			var late=1. if reduced else 1.-pow(1.-clampf((time-unfold[0]+.012*(bands.size()-i))/unfold[1],0.,1.),3.4)
			bands[i][0].visible=late>0.
			bands[i][0].position.x=bands[i][1]-W*.80*(1.-late)
	else:
		picture.modulate.a=clampf(t*5.,0.,1.)
		floor_.visible=t>0.
		floor_.position.y=floor_y+H*.46*(1.-k)
	sash.visible=t<.35
	ghost.visible=wide or t<.2
	# 원화가 열리는 동안 전투 모습은 물러났다가, 다 열린 뒤 앞자리로 내려선다. 그림을 가로지르면 얼굴을 가리고 깜박인다.
	var back=smoothstep(.62,.88,t)
	actor.modulate.a*=1.-smoothstep(0.,.10,t)+back
	if t>.4:
		actor.scale*=stand_k
		actor.position=stand-actor.pivot_offset-Vector2(0.,(1.-back)*H*.05)
	var seated=t>.4
	var size_=stand_k if seated else 1.
	if t>0.:ground.modulate.a=back if seated else 1.-smoothstep(0.,.10,t)
	ground.scale=Vector2.ONE*size_
	ground.position=(stand if seated else feet)-Vector2(ground.size.x*.5,ground.size.y*.81+ground.size.x*.016)*size_

func advance():
	match state:
		"meteor":immediate()
		"spot":
			if not can_continue:
				seconds=beat[5]+.001
				cue_fired=true
				animate_spot()
			else:
				active+=1
				if active<spots.size():start_spot()
				else:start_grid()
		"deal":immediate()
	sync()

func skip_spots():
	if state=="spot":start_grid()
	else:immediate()

func immediate():
	start_grid(true)
	sync()

func hotkey(e):
	match e.keycode:
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:
			if state=="grid":
				if bonus:show_bonus()
				else:dismiss()
			else:advance()
			return true
		KEY_S:
			if state!="grid":
				immediate()
				return true
	return false

func back():
	if state!="grid":
		immediate()
		return true
	if bonus:
		show_bonus()
		return true
	return false

func dismiss():
	if not back():close_sheet()

func start_grid(instant=false):
	if not deck:
		if app.audio:app.audio.skip_reveal()
		if state!="deal":seconds=.0
		state="deal"
		discard(stage)
		discard(front)
		controls.visible=false
		tone_sky("R" if best=="C" else best)
		var full=layer(front,screen)
		var single=list_.size()==1
		var pad=margin+(26. if wide else 4.)
		var up=H*(.060 if wide else .052)
		var foot=H-(122 if small else 146)
		var title="행운의 보너스" if joker else "첫 만남" if vm.get("first",false) else "교환 완료" if vm.get("exchange",false) else "소환 결과"
		titled(full,title,pad,up+20.,W-2.*pad,34 if wide else 27,"신규 %d"%fresh_count if fresh_count and not single else "")
		var cap=up+(92. if wide else 76.)
		var rows=[1] if single else [5,5] if wide or W/H>.746 else [2,3,3,2]
		var gap=16. if wide else 9.
		var label=30. if wide else 25.
		var w=W-2.*pad
		var max_h=(foot-cap-10.-gap*(rows.size()-1))/rows.size()
		var cw=minf((w-gap*(rows.max()-1))/(rows.max()+.12),minf((max_h-label)*(.84 if single else .80),H*.44 if single else 216.))
		var ch=minf(cw*(1.12 if single else 1.20),max_h-label)
		var off=(cap+foot-(ch+label+gap)*rows.size()+gap)*.5
		deck=layer(full,screen)
		var k=0
		for r_ in rows.size():
			var line_=rows[r_]
			var x=(W-line_*cw-gap*(line_-1))*.5+(rows.size()-1-2*r_)*ch*.07
			for col in line_:
				if k>=list_.size():break
				pull_card(list_[k],k,Rect2(x+col*(cw+gap),off+r_*(ch+label+gap),cw,ch),label,single)
				k+=1
		deal_time=.55+.082*(list_.size()-1)+(.18 if single else 0.)
		grid_footer(full,foot)
		row.visible=false
		button_=click(front,screen,"flip",immediate)
		button_.sound=""
		button_.no_zoom=true
	if instant or reduced:seconds=deal_time+.1
	deal_cards()
	sync()

func pull_card(item,i,r,label,single):
	var data=table[item.id]
	var grade=data.rarity
	var col=Color(LOOK[grade].hue)
	var w=r.size.x
	var h=r.size.y
	var node=click(deck,Rect2(r.position,Vector2(w,h+label)),"view_"+str(i),show_sheet.bind("relic" if relic else "hero",{"id":item.id}))
	node.pivot_offset=Vector2(w*.5,h*.5)
	# Keep unrevealed detail actions out of the keyboard order.
	node.focus_mode=Control.FOCUS_NONE
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var lean=8.
	var box=Rect2(0,0,w,h)
	var face=layer(node,Rect2(Vector2.ZERO,node.size))
	var top_grade=grade in ["SR","UR"]
	if top_grade:plate(face,box.grow(4. if grade=="UR" else 3.),"tag",{"fill":GRADE_FILL[grade],"corner":9.,"lean":lean,"steep":true,"drop":Color(col,.55),"depth":3.,"soft":12.,"shine":1. if grade=="UR" and not app.low else 0.})
	var base_=plate(face,box,"plate",{"fill":A.tints(grade),"tone":bright,"corner":7.,"lean":lean,"steep":true,"trim":Color.WHITE if top_grade else A.GRADE[grade],"edge":2.,"drop":Color.TRANSPARENT if top_grade else Color("24407f30")})
	Day.mark(base_,bright)
	if relic:art(face,A.frame(data.atlas,data.icon),Rect2(w*.15,h*.12,w*.70,h*.76))
	elif grade=="UR" and single:
		cutout(face,A.bust(item.id,Vector2(w-5.,h-5.),1.8,Vector2(.5,.44)),Rect2(2.5,2.5,w-5.,h-5.),lean,5.,Vector2(.5,.4))
	else:
		art(face,A.figure(item.id) if single else A.thumb(item.id,"figures"),Rect2(w*.07,h*.06,w*.86,h*.88))
	badge(face,grade,h*.115,6.,clampf(w*.36,33.,58.))
	if item.fresh:
		pin(face,w-1.,h-(13. if single else 11.),"NEW",ROSE,12 if not wide else 14,true,21. if not wide else 25.,RIGHT)
	else:
		pin(face,w-1.,h-(13. if single else 11.),"+1",SKY,12 if not wide else 14,true,21. if not wide else 25.,RIGHT)
	if item.get("pity",false):pin(face,3.,h*.5,"천장 확정",GOLD,12,true)
	var px=(22 if single else 16) if wide else (21 if single else 14)
	while px>12 and A.measure(data.name,px,800)>w+(8. if not single else 60.):px-=1
	over(face,data.name,Rect2(-30.,h+(10. if single else 3.),w+60.-h*.10,label),px,Color("1b2a56") if bright else Color.WHITE,Color.WHITE if bright else Color("141d44"),800,MID,"body",5)
	var verso=plate(node,box,"royal",{"corner":7.,"lean":lean,"steep":true,"trim":Color("8fe6f5"),"edge":2.,"facet":.12})
	duo(verso,"summon",w*.5,h*.5,w*.44,Color.WHITE,A.LEMON,Color("24407f"))
	cards.append({"node":node,"face":face,"verso":verso,"color":col,"grade":grade,"special":top_grade,"rect":Rect2(r.position,node.size),"cue":false})

func grid_footer(full,foot):
	row=layer(full,Rect2(0,foot,W,H-foot))
	var desc=vm.get("label","")
	if desc=="":desc="행운의 소환 %d회"%list_.size() if joker else "교환권 사용" if vm.get("exchange",false) else "무료 소환" if not vm.get("cost",0) else "꿈의결정 %s 사용"%fmt(vm.cost)
	var raised=vm.get("tier_up",[])
	if raised:desc+="   ·   유물 단계 %d → %d"%raised
	txt(row,desc,Rect2(margin,0,W-margin*2,28),17 if wide else 15,WHITE,720)
	var w=minf(W-2*margin,600.)
	var y=36. if small else 46.
	var h=56. if small else 62.
	var x=(W-w)*.5
	if bonus:
		btn(row,Rect2(x,y,w,h),"bonus","행운의 보너스!   +10회",show_bonus,"gold",21,"summon")
	elif vm.has("label") or app.base.page_id!="summon":
		btn(row,Rect2(x,y,w,h),"confirm","확인",dismiss,"gold",21)
	else:
		var d=(w-6.)*.5
		var b=click(row,Rect2(x,y,d,h),"repeat",again,"button")
		var price=(P.T.relicDrawCost if relic else P.T.heroDrawCost)*list_.size()
		var free=list_.size()==1 and app.base.is_free(banner)
		txt(b,"%d회 더"%list_.size(),Rect2(3,h*.09,d-6,h*.40),18,WHITE,820)
		if free:txt(b,"무료",Rect2(3,h*.48,d-6,h*.36),15,AQUA,880)
		else:app.base.cost_icon(b,d,h*.68,price,false)
		btn(row,Rect2(x+d+6,y,d,h),"confirm","확인",dismiss,"gold",20)

func deal_cards():
	var done=seconds>=deal_time
	for i in cards.size():
		var card=cards[i]
		var age=seconds-i*.082
		var enter=clampf(age/.24,.0,1.)
		var t=clampf((age-.17)/.30,.0,1.)
		var rise=pow(1.-enter,3.)
		var opened=t>=.5
		card.node.visible=enter>.001
		card.node.position=card.rect.position+Vector2(W*.24*rise,-18.*rise)
		card.node.modulate.a=minf(1.,enter*2.)
		var pop=sin(clampf((t-.5)*2.,0.,1.)*PI)*(.09 if card.special else .04)
		card.node.scale=Vector2(maxf(.04,absf(cos(t*PI))),1.)*(1.+pop)
		card.verso.visible=not opened
		card.face.visible=opened
		if opened and not card.cue:
			card.cue=true
			if not done:
				var note_=[0,4,7,9,12,4,7,9,12,16][i%10]
				app.cue("foil" if card.special else "card",360.,.85 if card.special else .53 if i%5 else .76,pow(2.,(note_-6.)/12.))
				if card.special and not reduced:
					var tints=LOOK[card.grade].bits.map(func(c):return Color(c))
					var bits=place(stage,Confetti.new(),screen).burst(card.rect.get_center(),tints,22 if card.grade=="UR" else 12,H*.5,.8)
					bits.z_index=0
	row.visible=done
	if not done:return
	state="grid"
	for card in cards:
		card.node.mouse_filter=Control.MOUSE_FILTER_STOP
		card.node.focus_mode=Control.FOCUS_ALL
	button_.hide()
	if not vm.get("settled",false):
		vm.settled=true
		app.cue("lucky" if bonus else "result")
		if seconds<=deal_time+.052:pulse_in(row)

func again():
	if state=="grid":app.base.draw_items(list_.size(),true)

func show_bonus():
	if not bonus:return
	var next={"banner":banner,"items":bonus,"lucky_stage":true,"cost":0}
	bonus=[]
	app.open("reveal",next,true)
