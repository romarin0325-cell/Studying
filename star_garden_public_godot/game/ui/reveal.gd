extends "res://ui/page.gd"
## The transaction (including any bonus) has already committed before this
## page exists. Rotation, tapping quickly and skipping only change presentation.
const Air=preload("res://ui/ambience.gd")
const Night=preload("res://ui/firmament.gdshader")
const Etch=preload("res://ui/appearance.gdshader")
const Meteor=preload("res://ui/meteor.gd")
const Zodiac=preload("res://ui/zodiac.gdshader")
const Votive=preload("res://ui/votive.gd")
const COLORS={"C":Color("9ce7c7"),"R":Color("75cbff"),"SR":Color("d795ff"),"UR":Color("ffcb5c")}
const BEATS={
	"acquire":[.52,1.28,1.46,1.97,2.14,2.72],
	"relic":[.29,.79,.92,1.17,1.29,1.72],
	"dupe":[.0,.39,.46,.49,.68,1.04]}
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
var duration_=.0
var movie
var stage
var controls
var field_
var black
var surface
var gate
var portal
var hue=GOLD
var rank=0
var boom
var center
var rest
var n=.0
var radius=.0
var ray
var meteor
var front
var photo
var underlight
var glimpse
var plate_
var cast
var actor
var text
var nameplate
var words
var signet
var winner
var base_actor
var glints=[]
var stars=[]
var beat
var cue_fired=false
var burst_fired=false
var can_continue=false
var gold_time=.0
var fast=false
var copy_start
var corner
var button_
var caption
var skip
var show_all
var row
var count_text
var page_dots=[]
var deck
var cards=[]
var deal_time=.0
var subpage=false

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
	hue=COLORS[best]
	rank=score
	radius=minf(H*(.447 if wide else .242),W*.45 if not wide else W*.294)
	center=Vector2(W*(.342 if wide else .5),H*(.486 if wide else .372 if H<1.84*W else .383))
	rest=Vector2(W*.376 if wide else W*.5,H*.447)
	n=radius*1.88
	surface=block(self,screen,Color.WHITE)
	surface.material=ShaderMaterial.new()
	surface.material.shader=Night
	gate=surface.material
	gate.set_shader_parameter("aspect",size/radius)
	gate.set_shader_parameter("sdr",not get_viewport().use_hdr_2d)
	# Preserve the illustrated arch. A landscape frame uses the matching
	# panoramic painting with the stone stair on the actor's side.
	var panorama=wide and not bright
	portal=A.texture("event-oath" if panorama else "bright-summon-altar" if bright else "summon-altar")
	var ratio=float(portal.get_width())/portal.get_height()
	var uv_box=Vector2(minf(1.,W/(H*ratio)),minf(1.,H*ratio/W))
	gate.set_shader_parameter("paint",portal)
	gate.set_shader_parameter("span",uv_box)
	gate.set_shader_parameter("panorama",panorama)
	gate.set_shader_parameter("sun",bright)
	gate.set_shader_parameter("rich",0. if app.low else 1.)
	gate.set_shader_parameter("focus",rest/size)
	gate.set_shader_parameter("accent",GOLD)
	gate.set_shader_parameter("tone",hue)
	gate.set_shader_parameter("grade",float(score)/3.)
	stage=layer(self,screen)
	Air.stars(self,screen,59 if wide else 32,reduced)
	front=layer(self,screen)
	controls=layer(self,screen)
	var catch_=click(controls,screen,"advance",advance)
	catch_.sound=""
	catch_.no_zoom=true
	skip=btn(controls,Rect2(W-margin-128,22,128,47),"skip","건너뛰기",skip_spots,"veil",16,"skip")
	show_all=btn(controls,Rect2(W-margin-128,H-74,128,48),"show_all","모두 보기",immediate,"veil",16,"list")
	hint_line()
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

func opening():
	state="meteor"
	skip.visible=false
	caption.visible=false
	meteor=place(stage,Meteor.new(),screen).arrange(rest,hue,score)
	if not app.low:Air.dust(stage,screen,87,false,68)
	if seconds<.01:app.cue("meteor")

func hint_line():
	caption=txt(controls,"",Rect2(20,H-68,W-40,36),17,WHITE,675,MID,"body",2)
	var w=minf(380.,W-2*margin-150)
	count_text=txt(controls,"",Rect2(margin+4,24,w,44),17,CREAM,685,LEFT,"body",2)
	if joker:count_text.text="행운의 보너스  ·  10회"
	elif vm.get("first",false):count_text.text="첫 만남   ·   10회"
	else:count_text.text="별빛을 모으는 중"

func _process(dt):
	if app.top()!=self or not is_visible_in_tree():return
	var delta=minf(dt,.104)
	if not reduced:since+=delta
	seconds+=delta
	gate.set_shader_parameter("time",since)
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

func smooth_(t):return smoothstep(.0,1.,clampf(t,.0,1.))
func reveal_(start,span):
	if reduced:return 1.
	return 1.-pow(1.-clampf((seconds-start)/span,.0,1.),3.)

func animate_comet():
	var t=seconds
	meteor.trace(t)
	var pull=smoothstep(.19,.74,t)
	var impact=smoothstep(.63,.738,t)*(1.-smoothstep(.77,1.03,t))
	gate.set_shader_parameter("gate",pull*.8)
	gate.set_shader_parameter("approach",.05*pull+.95*smoothstep(.625,.946,t))
	gate.set_shader_parameter("painting",.92-.84*smoothstep(.61,.865,t))
	gate.set_shader_parameter("flare",impact)
	gate.set_shader_parameter("bloom",.43*pull)
	if t>.727 and not burst_fired:
		burst_fired=true
		app.cue("gate")
		sparkle(front,rest,hue,3.1)
	if t>=.972:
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
	hue=COLORS[winner.rarity]
	var kind="dupe" if not cast.fresh else "relic" if relic else "acquire"
	beat=BEATS[kind]
	if reset:seconds=.0
	state="spot"
	can_continue=false
	cue_fired=not reset and seconds>=beat[1]-.47
	burst_fired=not reset and seconds>=beat[1]
	if reduced:seconds=beat[5]
	glints.clear()
	stars.clear()
	gate.set_shader_parameter("focus",center/size)
	gate.set_shader_parameter("approach",1.)
	gate.set_shader_parameter("painting",.08)
	gate.set_shader_parameter("tone",hue)
	gate.set_shader_parameter("accent",Color(winner.color).lerp(hue,.46))
	gate.set_shader_parameter("grade",rank/3.)
	gate.set_shader_parameter("landing",.0)
	var tone=Color(winner.color)
	var field=layer(stage,A.center(center,n*1.19))
	gate_layers(field,tone)
	var rect=Rect2(field.position,field.size)
	photo=layer(stage,screen)
	underlight=layer(photo,screen)
	var span=n*Vector2(.91,.99)
	if not wide:span.y=minf(n*1.17,H*.446)
	if relic:span*=.79
	var tex=A.frame(winner.atlas,winner.icon) if relic else A.figure(cast.id)
	actor=art(photo,tex,A.center(center+Vector2(0,radius*.02),span))
	base_actor=actor.position
	actor.material=ShaderMaterial.new()
	actor.material.shader=Etch
	actor.material.set_shader_parameter("extent",actor.size)
	actor.material.set_shader_parameter("tone",hue)
	for j in range(16 if rank>=2 else 10):
		var gl=icon(underlight,"spark",0,0,n*(.046+.014*(j%3)),A.tint(hue,1.,1.7))
		gl.material=A._add
		glints.append(gl)
	if not reduced and not app.low:Air.dust(underlight,Rect2(rect.position,rect.size),59 if rank>=2 else 30,false,38)
	write_card()
	count_text.text=("행운   ·   " if joker else "")+("신규 획득" if cast.fresh else "중복 획득")+"   %d / %d"%[active+1,spots.size()]
	skip.visible=true
	show_all.visible=false
	caption.visible=true
	if wide:
		caption.position.x=W*.56
		caption.size.x=W*.426
	caption.text="눌러서 연출 마치기"
	animate_spot()
	sync()

func gate_layers(field,tone):
	field_=field
	field.pivot_offset=field.size*.5
	var mid=field.size*.5
	haze(field,mid.x,mid.y,n*1.43,n*1.16,Color(hue,.37),1.12,true)
	ray=block(field,A.center(mid,n*1.108),Color.WHITE)
	ray.material=ShaderMaterial.new()
	ray.material.shader=Zodiac
	ray.material.set_shader_parameter("tint",hue)
	ray.material.set_shader_parameter("jewel",tone.darkened(.69))
	ray.material.set_shader_parameter("grade",float(rank)/3.)
	var height=n*.83
	landing_plane(field,mid+Vector2(0,height*.48),height,tone)
	if rank==3:
		glow_stars(field,mid)

func landing_plane(field,feet,h,tone):
	var r=Rect2(feet-Vector2(h*.5,h*.81),Vector2(h,h))
	var circle=place(field,Votive.new(),r)
	circle.adorn(tone,hue,false,false,reduced or app.low)

func glow_stars(field,mid):
	for j in 8:
		var pt=mid+Vector2.from_angle(PI*.25*j+.39)*n*.51
		glint(field,pt.x,pt.y,n*.091,Color(A.MILK,.93),1.+j*.15)

func write_card():
	glimpse=null
	var pos_x=W*.773 if wide else W*.5
	var width=minf(W*.391,600.) if wide else minf(W-2*margin,621.)
	var start_y=H*.307 if wide else clampf(center.y+minf(n*.6,H*.232)+19,H*.526,H*.619)
	var text_h=minf(440.,H-start_y-65.)
	var area=Rect2(pos_x-width*.5,start_y,width,text_h)
	text=layer(front,area)
	copy_start=area.position
	if wide:
		var shade=layer(stage,Rect2(W*.52,0,W*.48,H),true)
		gradient(shade,Rect2(0,0,shade.size.x,H),[Color("04112600"),Color("031027c9"),Color("060d25e6")],true,[0.,.22,1.])
		if not relic and cast.fresh:
			var look=cover(shade,"eyes-"+cast.id,Rect2(0,-.042*H,shade.size.x,H*.497),Vector2(.4,.48),Color(.84,.89,.99,.51))
			glimpse=look
			var mat=ShaderMaterial.new()
			mat.shader=preload("res://ui/feather.gdshader")
			look.material=mat
			mat.set_shader_parameter("extent",look.size)
			mat.set_shader_parameter("top",.41)
			mat.set_shader_parameter("foot",.67)
	else:
		gradient(stage,Rect2(0,area.position.y-56,W,H-area.position.y+57),[Color("04112800"),Color("050f24c8"),Color("030b23f2")],false,[0.,.29,1.])
	var lineh=clampf(text_h/316.,.77,1.29)
	var amount=rank+1
	var step=36*lineh
	for j in amount:
		var star=icon(text,"star",width*.5+(j-rank*.5)*step,19*lineh,step*.86,hue)
		stars.append(star)
	var state_="NEW" if cast.fresh else "+1"
	signet=tag(text,Rect2(width*.5+step*(amount*.5)+12,4*lineh,64*lineh,27*lineh),state_,ROSE if cast.fresh else SKY,15*lineh,true)
	signet.pivot_offset=signet.size*.5
	nameplate=layer(text,Rect2(0,43*lineh,width,137*lineh))
	var code=winner.rarity
	var rarity_name=code if relic else code+"  ·  "+P.C.RARITY[code].name
	var rar_span=46.*lineh if relic else 88.*lineh
	txt(nameplate,rarity_name,Rect2(width*.5-rar_span,0,2.*rar_span,29*lineh),20*lineh,hue,725,MID,"body",2)
	rule(nameplate,9,15*lineh,width*.5-rar_span-14,Color(hue,.82))
	rule(nameplate,width*.5+rar_span+5,15*lineh,width*.5-rar_span-14,Color(hue,.82))
	txt(nameplate,winner.name,Rect2(9,31*lineh,width-18,56*lineh),42*lineh,CREAM,755,MID,"title",2)
	var role="유물   ·   "+P.C.RARITY[code].name if relic else winner.role
	txt(nameplate,role,Rect2(9,94*lineh,width-18,32*lineh),19*lineh,hue,695,MID,"body",1)
	var value=winner.text if relic else "“"+P.lines.JOIN_LINES.get(cast.id,P.lines.PARTNER_LINES[cast.id].greet[0])+"”"
	var font_px=clampi(roundi(20.*lineh),16,23)
	var remaining=text_h-185*lineh
	var text_span=width-26.
	var clean=A.compose(value,text_span,font_px,700,"title")
	while (clean.count("\n")+1)*(font_px*1.55+4)>remaining and font_px>14:
		font_px-=1
		clean=A.compose(value,text_span,font_px,700,"title")
	words=para(text,clean,13,182*lineh,text_span,font_px,CREAM,700,MID,4,"title")
	words.add_theme_constant_override("shadow_outline_size",2)
	words.add_theme_color_override("font_shadow_color",Color("02091ddd"))

func animate_spot():
	var time=seconds
	var turn=reveal_(.0,maxf(.16,beat[1]*.68))
	var reveal_actor=reveal_(beat[0],.30)
	var strike=beat[1]
	var impact=maxf(.0,time-strike)
	var after=reveal_(strike,.41)
	var flash=.0 if reduced else smoothstep(strike-.066,strike+.004,time)*(1.-smoothstep(strike+.013,strike+.28,time))
	var settle=reveal_(beat[2],.32)
	var pulse=0. if reduced else sin(impact*PI*5.4)*exp(-9.*impact)
	var stamp=reveal_(beat[3],.19)
	var speech=1. if reduced else smoothstep(beat[4],beat[5]-.031,time)
	if glimpse:
		glimpse.modulate.a=.7*after
		glimpse.position.y=H*(-.042+.041*(1.-after))
	gate.set_shader_parameter("gate",turn)
	gate.set_shader_parameter("bloom",flash*.94)
	gate.set_shader_parameter("flare",flash)
	gate.set_shader_parameter("landing",1. if reduced else clampf(impact/.69,.0,1.))
	gate.set_shader_parameter("glint",settle)
	field_.modulate.a=turn
	field_.scale=Vector2.ONE*(.43+.52*turn+.05*after+.095*pulse)
	ray.material.set_shader_parameter("phase",since+active*1.441)
	ray.material.set_shader_parameter("wind",.0 if reduced else -.57*(1.-turn)-time*.041)
	ray.material.set_shader_parameter("strike",flash)
	actor.material.set_shader_parameter("progress",1. if reduced else smoothstep(strike-.074,strike+.112,time))
	actor.material.set_shader_parameter("wash",flash)
	actor.material.set_shader_parameter("glow",reveal_actor*(1.-after))
	actor.modulate.a=reveal_actor
	actor.position=base_actor+Vector2(0,radius*(.12*(1.-reveal_actor)-.018*after+(.0 if reduced else .013*sin(time*2.6))))
	actor.scale=Vector2.ONE*(.72+.185*reveal_actor+.095*after+.19*pulse)
	if not cue_fired and time>=strike-.46:
		if not reduced:app.cue("rise")
		cue_fired=true
	if not burst_fired and time>=strike:
		burst_fired=true
		app.cue("join_"+winner.rarity.to_lower())
		if not reduced and impact<.28:
			sparkle(underlight,center,hue,(1.8+rank*.58)*radius/212.).behind(1.83-.223*rank)
			if rank==3:
				for side in [-1,1]:sparkle(underlight,center+Vector2(side*.56*radius,-radius*.12),GOLD,1.75).behind()
	for j in glints.size():
		var gl=glints[j]
		var angle=j*4.783+(.0 if reduced else .34*time)
		var d=radius*(1.03+.17*sin(j*5.1))
		var off=fposmod(impact*.55+j*.68,1.)
		gl.position=center+Vector2.from_angle(angle)*d*(.44+.48*after+.17*off)+Vector2(0,-off*51.)-gl.pivot_offset
		var safe=smoothstep(.05,.20,(text.position.y-gl.position.y)/radius) if not wide else smoothstep(.03,.23,(text.position.x-gl.position.x)/radius)
		var clearance=smoothstep(-.01,.071,(gl.position.y+gl.pivot_offset.y)/H)*smoothstep(-.018,.073,1.-(gl.position.y+gl.pivot_offset.y)/H)
		gl.modulate.a=after*sin(PI*off)*.82*safe*clearance
		gl.scale=Vector2.ONE*(.14+.78*sin(PI*off))
	nameplate.position.y=(43.*clampf(text.size.y/316.,.77,1.29))+(1.-settle)*17.
	nameplate.modulate.a=settle
	signet.modulate.a=stamp
	signet.scale=Vector2.ONE*(1.88-.88*stamp)
	for j in stars.size():
		var node=stars[j]
		var age=time-strike-.107-j*.057
		var s=1. if reduced else smoothstep(.0,.14,age)
		node.scale=Vector2.ONE*(s+.35*sin(PI*s))
		node.modulate.a=s
	words.visible_ratio=speech
	if time>=beat[5] and not can_continue:
		can_continue=true
		caption.text="다음 동료" if active+1<spots.size() and not relic else "다음 유물" if active+1<spots.size() else "소환 결과 보기"
		if not reduced:pulse_in(caption,.0,Vector2(0,9),.21)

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
		hue=COLORS[best]
		discard(stage)
		discard(front)
		controls.visible=false
		gate.set_shader_parameter("focus",Vector2(.5,.45))
		gate.set_shader_parameter("approach",.0)
		gate.set_shader_parameter("painting",.57)
		gate.set_shader_parameter("tone",hue)
		gate.set_shader_parameter("grade",float(score)/3.)
		gate.set_shader_parameter("landing",1.)
		gate.set_shader_parameter("bloom",.0)
		gate.set_shader_parameter("flare",.0)
		gate.set_shader_parameter("gate",.46)
		gate.set_shader_parameter("glint",.0)
		gradient(stage,screen,[Color("061021cd"),Color("0510255a"),Color("05102555"),Color("050a23ea")],false,[0.,.24,.64,1.])
		var full=layer(front,screen)
		var pad=margin*1.04
		var w=minf(W-2*pad,H*1.285 if wide else H*.705)
		var x=(W-w)*.5
		var up=H*(.045 if wide else .057)
		var foot=H-(125 if small else 151 if not wide else 153)
		var cap=up+minf(.135*H,130.)
		var title="행운의 보너스" if joker else "첫 만남" if vm.get("first",false) else "교환 완료" if vm.get("exchange",false) else "소환 결과"
		var small_print="최고 등급   "+best
		if list_.size()==1:
			small_print=best+"   ·   "+("천장 확정" if list_[0].get("pity",false) else P.C.RARITY[best].name)
		var length=clampf((w-189.)*.5,75.,160.)
		txt(full,small_print,Rect2(x,up-7,w,28),20 if wide else 17,hue,720,MID,"body",1)
		for sign_ in [-1,1]:
			rule(full,W*.5+sign_*(79+length*.5)-length*.5,up+8,length,hue)
		txt(full,title,Rect2(x,up+26,w,cap-up-33),45 if wide else 37,CREAM,750,MID,"title",2)
		var single=list_.size()==1
		var rows=[1] if single else [5,5] if wide or W/H>.746 else [3,4,3]
		var gap=12. if wide else 6.5
		var max_h=(foot-cap-20.-gap*(rows.size()-1))/rows.size()
		var cw=minf((w-gap*(rows.max()-1))/rows.max(),minf(max_h*(.755 if single else .688),H*.51 if single else 236.))
		var ch=minf(cw*(1.39 if single else 1.63),max_h)
		var off=(cap+foot-9.-(ch+gap)*rows.size()+gap)*.5
		deck=layer(full,screen)
		var k=0
		for line_ in rows:
			var pos=(W-line_*cw-gap*(line_-1))*.5
			if line_==3:
				var s=clampf(pos*.45,15.,34.)
				for side in [pos*.48,W-pos*.48]:
					glint(stage,side,off+ch*.53,s,hue,1.2)
					glint(stage,side,off+ch*.53-s*.83,s*.36,hue)
					glint(stage,side,off+ch*.53+s*.83,s*.36,hue)
			for col in line_:
				var item=list_[k]
				pull_card(item,k,Rect2(pos,off,cw,ch),single)
				k+=1
				pos+=cw+gap
			off+=ch+gap
		grid_footer(full,foot)
		deal_time=.61+.097*(list_.size()-1)
		button_=click(front,screen,"flip",immediate)
		button_.sound=""
		button_.no_zoom=true
		btn(button_,Rect2(W*.5-75,foot+40,150,48),"show_all","모두 보기",immediate,"veil",17,"list")
	if instant or reduced:seconds=deal_time+.1
	deal_cards()
	sync()

func pull_card(item,i,r,single):
	var data=table[item.id]
	var col=COLORS[data.rarity]
	var w=r.size.x
	var h=r.size.y
	var node=click(deck,r,"view_"+str(i),show_sheet.bind("relic" if relic else "hero",{"id":item.id}))
	# Keep unrevealed detail actions out of the keyboard order.
	node.focus_mode=Control.FOCUS_NONE
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var face
	if single:
		face=place(node,preload("res://ui/reliquary.gd").new(),Rect2(Vector2.ZERO,r.size)).arrange(self,data,item,col)
	else:
		face=preload("res://ui/keepsake.gd").compose(self,node,data,item,r.size,col)
		if not reduced and not app.low:
			node.mouse_entered.connect(gleam.bind(face))
			node.focus_entered.connect(gleam.bind(face))
	var verso=plate(node,Rect2(Vector2.ZERO,r.size),"velvet",{"corner":-w*.088,"trim":GOLD,"high":Color("20355e"),"low":Color("101e3f"),"inlay":4.})
	var symbol=icon(verso,"summon",w*.5,h*.5,w*.58)
	symbol.self_modulate=GOLD
	for v in [.13,.87]:rule(verso,w*.1,h*v,w*.8,GOLD)
	cards.append({"node":node,"face":face,"verso":verso,"color":col,"special":data.rarity in ["SR","UR"],"rect":r,"cue":false})

func gleam(card):
	if state!="grid" or app.top()!=self:return
	if card.has_meta("sweep") and card.get_meta("sweep").is_running():return
	var tween=card.create_tween()
	card.set_meta("sweep",tween)
	tween.tween_method(func(a):card.material.set_shader_parameter("flare",a),-.20,1.4,.446)

func grid_footer(full,foot):
	row=layer(full,Rect2(0,foot,W,H-foot))
	var desc=vm.get("label","")
	if desc=="":desc="신규 %d종   ·   "%fresh_count+("행운의 소환 %d회"%list_.size() if joker else "교환권 사용" if vm.get("exchange",false) else "무료 소환" if not vm.get("cost",0) else "꿈의결정 %s 사용"%fmt(vm.cost))
	var raised=vm.get("tier_up",[])
	if raised:desc+="   ·   유물 %d → %d단계"%raised
	txt(row,desc,Rect2(margin,0,W-margin*2,31),19 if wide else 16,WHITE,650,MID,"body",1)
	var w=minf(W-2*margin,634.)
	var y=42. if small else 52.
	var h=57. if small else 68.
	var x=(W-w)*.5
	if bonus:
		btn(row,Rect2(x,y,w,h),"bonus","행운이 찾아왔어요!   +10회",show_bonus,"gold",21,"summon")
	elif vm.has("label") or app.base.page_id!="summon":
		btn(row,Rect2(x,y,w,h),"confirm","확인",dismiss,"gold",22)
	else:
		var d=(w-12.)*.5
		var b=click(row,Rect2(x,y,d,h),"repeat",again,"button")
		var price=(P.T.relicDrawCost if relic else P.T.heroDrawCost)*list_.size()
		var free=list_.size()==1 and app.base.is_free(banner)
		txt(b,"%d회 더"%list_.size(),Rect2(3,4,d-6,h*.41),19,WHITE,735)
		if free:txt(b,"무료",Rect2(3,h*.46,d-6,h*.39),16,AQUA,680)
		else:app.base.cost_icon(b,d,h*.669,price,false)
		btn(row,Rect2(x+d+12,y,d,h),"confirm","확인",dismiss,"gold",21)

func deal_cards():
	var settle=smoothstep(.0,.74,seconds)
	gate.set_shader_parameter("approach",.38*(1.-settle))
	gate.set_shader_parameter("painting",.10+.47*settle)
	var done=seconds>=deal_time
	for i in cards.size():
		var card=cards[i]
		var age=seconds-i*.097
		var enter=clampf(age/.28,.0,1.)
		var t=clampf((age-.16)/.37,.0,1.)
		var rise=(1.-enter)*(1.-enter)
		var opened=t>=.5
		card.node.visible=enter>.001
		card.node.position=card.rect.position+Vector2(.0,card.rect.size.y*rise*.187)
		card.node.modulate.a=enter
		card.node.scale=Vector2(absf(cos(t*PI))*.953+.047,1.+.067*sin(t*PI))*(1.-rise*.13)
		card.verso.visible=not opened
		card.face.visible=opened
		if opened and card.special and card.face is ColorRect and not reduced:
			var shine=clampf((age-.364)/.239,0.,1.)
			card.face.material.set_shader_parameter("flare",lerpf(-.19,1.39,shine))
		if opened and not card.cue:
			card.cue=true
			if not done:
				var note=[0,4,7,9,12,4,7,9,12,16][i%10]
				app.cue("foil" if card.special else "card",360.,.85 if card.special else .53 if i%5 else .76,pow(2.,(note-6.)/12.))
				if card.special and not reduced:
					sparkle(stage,card.rect.get_center(),card.color,card.rect.size.x/145.).behind(1.73)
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
		if bonus and not reduced:
			for x_ in [.21,.79]:sparkle(stage,Vector2(W*x_,row.position.y+69),ROSE,1.5).behind(1.18)
		if seconds<=deal_time+.052:pulse_in(row)

func again():
	if state=="grid":app.base.draw_items(list_.size(),true)

func show_bonus():
	if not bonus:return
	var next={"banner":banner,"items":bonus,"lucky_stage":true,"cost":0}
	bonus=[]
	app.open("reveal",next,true)

