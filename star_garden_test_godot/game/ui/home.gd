extends "res://ui/shell.gd"
const Voyage=preload("res://ui/voyage.gd")
var agenda
var hero:Dictionary
var partner
var face_note
var caption
var nameplate
var rapport_hint
var affection_icons=[]
var flourish
var affinity_fill
var tray
var jar
var idle_total
var idle_bar
const Star=preload("res://ui/shooting_star.gd")
var idle_shards=[]
var shard_layer
var haze_collect=0
var season_clock
var visited
var _talk=0
var moon:bool
const Mount=preload("res://ui/matting.gdshader")
static var focus_map={}
var print_mat
var veil
var glide
var art_layer
var ui_layer
var base_y
var feet_y
var portrait_width
var quiet=false
var gift_on=false
var current_period
var current_day
var season_holder
var _last_arrival=-1

func build():
	hero=P.H[p.partner]
	agenda=Voyage.read(p)
	current_period=P.calendar(now)
	current_day=current_period.day
	moon=p.lobby!=null and p.lobby==p.partner and p.heroes[p.partner].bond>=P.G.BOND_MAX
	base_y=bottom-(104 if wide else 170)
	feet_y=base_y-(35 if wide else 13)
	portrait_width=minf(W*(.42 if wide else .85),H*.47)
	_arrivals()
	backdrop()
	ui_layer=layer(self,screen)
	shard_layer=layer(ui_layer,screen)
	shortcuts()
	if feature("season"):season_banner()
	request_badge()
	name_plate()
	greeting()
	idle_stars()
	if wide:chapter()
	else:departure(Rect2(edge,bottom-91,W-edge*2-121,73))
	build_jar()
	shell()
	if vm.get("view",false):set_view(true)
	if vm.get("gift",false) and not quiet:gift_tray(true)
	if vm.has("line"):
		say(vm.line)
		vm.erase("line")

func backdrop():
	art_layer=layer(self,screen,true)
	block(art_layer,screen,Color("07172d"))
	if moon:painting()
	else:platform()
	var touch_box=Rect2(W*.245,head_h,W*.51,base_y-head_h) if wide else Rect2(0,head_h,W,base_y-head_h)
	var tap=click(self,touch_box,"talk",talk)
	tap.sound=""
	var catch_all=click(self,screen,"view_exit",set_view.bind(false))
	catch_all.visible=false
	catch_all.sound=""
	catch_all.name="FullscreenExit"

func painting():
	if focus_map.is_empty():focus_map=P.read_table("compositions")
	var t=A.texture("memory-"+hero.id)
	var bg=image(art_layer,t,screen)
	var size_in=t.get_size()
	var gallery=A.fit(screen,t)
	var anchor=focus_map.get(hero.id,[.5,.21])
	var framed=A.mounted(screen.size,size_in,wide,head_h,anchor)
	var x=framed.x
	var w=framed.z
	print_mat=ShaderMaterial.new()
	print_mat.shader=Mount
	print_mat.set_shader_parameter("clean",0.)
	print_mat.set_shader_parameter("display",framed)
	print_mat.set_shader_parameter("gallery",Vector4(gallery.position.x,gallery.position.y,gallery.size.x,gallery.size.y))
	print_mat.set_shader_parameter("light",1. if bright else 0.)
	print_mat.set_shader_parameter("drift",0. if reduced else 1.)
	bg.material=print_mat
	veil=layer(art_layer,screen)
	if not app.low and not reduced:
		for r in [Rect2(0,head_h,maxf(0.,x),H-head_h),Rect2(x+w,head_h,maxf(0.,W-(x+w)),H-head_h)]:
			if r.size.x>30.:Air.dust(veil,r,20,bright,13)
	gradient(veil,Rect2(0,base_y-86,W,H-base_y+86),[Color("08152a00"),Color("0a172f9f") if not bright else Color("eaf5ff93"),Color("061533f7") if not bright else Color("e7f3fcb0")],false,[0.,.62,1.])

func platform():
	var key="bright-lobby" if bright else "event-twin" if wide else "summon-altar"
	var bg=A.texture(key)
	var focus=Vector2(.5,.55)
	if wide and not bright:
		var r=bg.get_width()*H/bg.get_height()
		var f=clampf((r*.724-W*.5)/maxf(1.,r-W),0.,1.)
		focus=Vector2(f,.7)
	if not wide:
		var height=maxf(H,W*bg.get_height()/bg.get_width())
		var width=bg.get_width()*height/bg.get_height()
		var py=feet_y-height*(.804 if bright else .683)+12
		var frame=Rect2((W-width)*.5,py,width,height)
		image(art_layer,bg,frame)
		if py+height<H:
			gradient(art_layer,Rect2(0,H-235,W,235),[Color("03122400"),Color("09172d"),Color("081326")],false,[0.,.71,1.])
	else:
		cover(art_layer,bg,screen,focus)
	var base=Color("0c1b35") if not bright else Color("a3b8df")
	if wide:
		gradient(art_layer,screen,[Color(base,.76),Color(base,0.),Color(base,0.),Color(base,.55)],true,[0.,.28,.67,1.])
	if not app.low and not reduced:
		Air.dust(art_layer,screen,70 if wide else 36,bright)
	Air.stars(art_layer,Rect2(0,head_h,W,feet_y-head_h),71 if wide else 34,reduced,bright)
	gradient(art_layer,Rect2(0,feet_y-H*.105,W,H-feet_y+H*.105),[Color("08152a00"),Color("0a172fcf") if not bright else Color("eaf5fff0"),Color("061533") if not bright else Color("e7f3fc")],false,[0.,.55,1.])
	var hh=minf(H*(.54 if wide else .40),feet_y-head_h-(106 if wide else 84))
	hh=maxf(200.,hh)
	var box=Rect2((W-portrait_width)*.5,feet_y-hh,portrait_width,hh)
	haze(art_layer,W*.5,feet_y,hh*1.22,hh*.20,Color("ffdd9966"),1.,true)
	if not app.low:
		Air.light_pool(art_layer,Vector2(W*.49,feet_y-hh*.56),hh*.7,Color(hero.color),.14)
	partner=Doll.new().configure(art_layer,hero.id,box,reduced)

func shortcuts():
	var n=76. if wide else 59.
	var y=head_h+14 if wide else head_h+(66 if feature("season") else 7)
	var start=edge
	var beginner=P.beginner_state(p)
	for id in ["sprout","daily","library"]:
		if id=="sprout" and not beginner.active:continue
		if id=="library" and not feature("library"):continue
		var cb=show_sheet.bind(id) if id!="library" else app.go.bind(id)
		var button=click(ui_layer,Rect2(start,y,n,n+4),id,cb,"light" if bright else "veil",{"corner":-9.,"trim":Color("ffe5ae9b") if not bright else Color("87bad9")})
		icon(button,id,n*.5,n*.355,n*.57)
		txt(button,{"sprout":"초보자","daily":"임무","library":"서재"}[id],Rect2(0,n*.63,n,n*.37),17 if wide else 14,A.AZURE if bright else CREAM,700)
		alerts[id]=dot(button,n-5,6,13)
		if id=="sprout":
			var count=beginner.days.filter(func(d):return d.claimed).size()
			tag(button,Rect2(n-20,n*.36,31,19),"%d/7"%count,AQUA,12,true)
		if wide:start+=n+14
		else:y+=n+14
	var lab=click(ui_layer,Rect2(start,y,n,n+4),"home_tools",show_sheet.bind("laboratory"),"light" if bright else "velvet",{"corner":-9.,"trim":Color("ffd86a")})
	icon(lab,"settings",n*.5,n*.35,n*.505,A.AZURE if bright else GOLD)
	txt(lab,"테스트",Rect2(0,n*.61,n,n*.37),17 if wide else 14,A.AZURE if bright else GOLD,750)
	var rect=Rect2(W-edge-46,head_h+(12 if wide else 2),46,46)
	icbtn(ui_layer,rect,"view","eye",set_view.bind(true),"float" if not bright else "light",24,A.AZURE if bright else WHITE)

func season_banner():
	var area=Rect2(edge,bottom-352,324,188) if wide else Rect2(edge,head_h+1,202,55)
	var id=current_period.guardian
	var button=click(ui_layer,area,"season",app.go.bind("summon",{"banner":"season"}),"panel" if wide else "plate" if bright else "velvet",{"corner":-9.})
	var w=area.size.x
	if wide:
		Day.mark(button,false)
		cover(button,"event-oath",Rect2(7,7,w-14,174))
		gradient(button,Rect2(7,7,w-14,174),[Color("071329fb"),Color("081632ce"),Color("0c163900")],true,[0.,.31,.86])
		haze(button,w*.74,77,238,226,Color("d1a2f491"))
		art(button,A.figure(id),Rect2(149,-22,w-147,188),Vector2(.5,1.))
		txt(button,"수호자 소환",Rect2(23,29,144,25),17,GOLD,700,LEFT)
		txt(button,P.H[id].name,Rect2(22,59,134,42),29,CREAM,700,LEFT,"title",2)
		icon(button,"time",31,134,17,WHITE)
		season_clock=txt(button,"",Rect2(46,119,137,30),15,WHITE,650,LEFT)
		icon(button,"next",w-23,161,16,CREAM)
	else:
		portrait(button,id,28,27.5,46)
		txt(button,"수호자 소환",Rect2(61,5,73,20),12,GOLD,750,LEFT)
		txt(button,P.H[id].name,Rect2(60,25,131,24),17,CREAM,750,LEFT)
		season_clock=txt(button,"",Rect2(134,5,59,20),12,SKY,600,RIGHT)
	timer_tick()

func timer_tick():
	if season_clock:
		var remaining=maxi(0,current_period.periods.guardian.end-now)
		if wide:season_clock.text=duration(remaining)+" 후 교대"
		elif remaining>=P.DAY:season_clock.text="%d일 남음"%ceili(remaining/float(P.DAY))
		elif remaining>=P.HOUR:season_clock.text="%d시간 남음"%ceili(remaining/float(P.HOUR))
		else:season_clock.text="%d분 남음"%ceili(remaining/60000.)

func _arrivals():
	if not feature("request") or p.active or now<_last_arrival:return
	var state=P.request_state(p,now)
	if state.active.size()>=P.E.REQUEST_MAX or now<state.next:return
	_last_arrival=now+60000
	act("requestArrive",{},false)

func request_badge():
	if is_instance_valid(visited):visited.queue_free()
	visited=null
	if not feature("request"):return
	var state=P.request_state(p,now)
	var task=null
	for item in state.active:
		if item.done or (task==null and not item.seen):
			task=item
			if item.done:break
	if task==null:return
	var id=P.Q[task.id].hero
	var w=220 if wide else 140
	var box=Rect2(W-edge-w,head_h+(77 if wide else 59),w,74 if wide else 55)
	visited=click(ui_layer,box,"visitor",show_sheet.bind("request",{"id":task.id}),"velvet",{"corner":-8.})
	var n=60 if wide else 43
	portrait(visited,id,n*.5+7,box.size.y*.5,n)
	var x=n+15
	txt(visited,"감사 인사" if task.done else "부탁이 있어요",Rect2(x,8 if wide else 6,w-x-8,23 if wide else 18),15 if wide else 12,GOLD,600,LEFT)
	txt(visited,P.H[id].name,Rect2(x,32 if wide else 24,w-x-8,30 if wide else 24),21 if wide else 16,CREAM,750,LEFT)
	icon(visited,"heart" if task.done else "letter",n+2,n+1,24 if wide else 20)

func chapter():
	var width=338.
	var x=W-edge-width
	var y=bottom-341
	var info=agenda.theme
	var boss=agenda.boss
	var label=info.name if agenda.mode=="main" else mode_name(agenda.mode,p.active.get("side",""))
	var box=plate(ui_layer,Rect2(x,y,width,305),"panel",{"high":Color("12284bdf"),"low":Color("09182bf5")})
	var landscape="bright-garden" if bright else "garden"
	if agenda.mode=="oath":landscape="event-oath"
	if agenda.mode=="twin":landscape="event-twin"
	if info.part==2 and agenda.mode=="main":landscape="greenhouse-dawn"
	cover(box,landscape,Rect2(9,9,width-18,122),Vector2(.6,.04),Color(.87,.85,.9,.85))
	gradient(box,Rect2(9,9,width-18,123),[Color("0d213dff"),Color("091832b3"),Color("0919370e")],true,[.0,.51,1.])
	gradient(box,Rect2(9,45,width-18,88),[Color("0c213d00"),Color("0d2039")])
	if boss:
		var royal=P.C.BOSSES[boss]
		haze(box,width-76,70,146,153,Color(royal.color,.46))
		art(box,A.boss(boss),Rect2(width-144,-16,142,143))
		icon(box,"boss",34,101,22)
		txt(box,royal.name,Rect2(52,87,143,29),16,WHITE,700,LEFT,"body",1)
	else:
		icon(box,"collection" if agenda.pending else "adventure",width-72,66,98)
		txt(box,"동료를 더 고르세요" if agenda.pending else "남은 적을 막아 주세요",Rect2(24,87,179,29),16,WHITE,650,LEFT)
	txt(box,agenda.progress,Rect2(24,22,171,21),15,GOLD,750,LEFT,"body",1)
	txt(box,label,Rect2(22,44,173,41),27,CREAM,700,LEFT,"title",1)
	var squad=click(box,Rect2(17,131,width-34,69),"deck",show_sheet.bind("active" if p.active else "formation",{}))
	for i in P.TEAM:
		var cx=32+i*60
		if i<agenda.deck.size():
			portrait(squad,agenda.deck[i],cx,35,51)
		else:
			plate(squad,A.center(Vector2(cx,35),51),"dark",{"corner":-7.})
			icon(squad,"plus",cx,35,23,MUTE)
	departure(Rect2(x+16,y+213,width-32,75))

func departure(rect):
	var stage=mini(p.cleared+1,P.C.MAIN_STAGES)
	var cap="다시 도전" if p.cleared>=P.C.MAIN_STAGES else "출격"
	var desc=("" if wide else boss_of(stage).name+" · ")+"전투력 "+fmt(P.team_power(p))
	if p.active:
		cap="이어하기"
		desc="스테이지 %02d"%p.active.stage if p.active.mode=="main" else mode_name(p.active.mode,p.active.get("side",""))
	var b=click(ui_layer,rect,"depart",depart,"gold",{"corner":-11.})
	var w=rect.size.x
	b.sound="select"
	var cy=rect.size.y*.5-1
	var orb=plate(b,Rect2(12,cy-25,50,50),"ring",{"high":Color("754124"),"low":Color("ba7127"),"inlay":0.})
	if p.active:icon(orb,"play",25,25,22,CREAM)
	else:txt(orb,"%02d"%stage,Rect2(0,0,50,50),24,CREAM,850)
	txt(b,cap,Rect2(75,cy-28,w-104,32),25,INK,850,LEFT)
	txt(b,desc,Rect2(76,cy+3,w-107,24),15 if wide else 14,Color("492808"),650,LEFT)
	icon(b,"next",w-24,cy,20,INK)
	glint(b,w-39,4,17,Color(1.4,1.24,.95),1.65)

func depart():
	if p.active:app.resume()
	else:show_sheet("prepare",{"stage":mini(p.cleared+1,P.C.MAIN_STAGES),"mode":"main"})

func build_jar():
	var rect=Rect2(edge,bottom-133,208,89) if wide else Rect2(W-edge-111,bottom-91,111,73)
	jar=click(ui_layer,rect,"idle",collect,"jade",{"trim":Color("a1cfe399")})
	jar.sound=""
	var x=78 if wide else 44
	var dim=65 if wide else 41
	haze(jar,x*.5+2,rect.size.y*.46,dim*1.55,dim*1.55,Color("72defd86"))
	icon(jar,"idle",x*.5+2,rect.size.y*.46,dim)
	txt(jar,"별똥별",Rect2(x,12 if wide else 10,rect.size.x-x-9,23),17 if wide else 13,WHITE,600)
	idle_total=txt(jar,"0",Rect2(x,36 if wide else 31,rect.size.x-x-9,29 if wide else 24),25 if wide else 18,GOLD,800)
	idle_bar=meter(jar,Rect2(13,rect.size.y-11,rect.size.x-26,3),0.,AQUA)
	update_idle()

func update_idle():
	var reward=P.idle_reward(p,now)
	idle_total.text=fmt(reward)
	idle_bar.size.x=idle_bar.get_parent().size.x*clampf((now-p.idleAt)/float(P.T.idleHours*P.HOUR),0.,1.)
	jar.disabled=reward<1

func idle_stars():
	if moon:return
	var elapsed=clampf(now-p.idleAt,0.,P.T.idleHours*P.HOUR)
	var count=clampi(ceili(elapsed/(P.T.idleHours*P.HOUR)*9.),1,9) if P.idle_reward(p,now)>0 else 0
	if idle_shards.size()==count:return
	while idle_shards.size()>count:idle_shards.pop_back().queue_free()
	var span=minf(W*.5-34.,maxf(166.,portrait_width*.55))
	var tallness=minf(405.,feet_y-head_h-135.)
	var spots=[[.51,.083],[-.53,.082],[-.91,.144],[.95,.354],[.89,.14],[-.86,.384],[.81,.564],[-.97,.608],[-.81,.826]]
	var forbidden=[]
	for node in ui_layer.get_children():
		if node is BaseButton or node==face_note:
			forbidden.append(node.get_rect().grow(27.))
	for n in idle_shards:forbidden.append(A.center(n.home_point,98.))
	for i in range(idle_shards.size(),count):
		var rel=spots[i]
		var target=Vector2(W*.5+span*rel[0],feet_y-maxf(29.,tallness*rel[1]))
		var point=target
		var cost=INF
		# Side buttons and the first greeting heart remain fully tappable on
		# short displays, even when the seventh-day shortcut is still present.
		for side in [signf(rel[0]),-signf(rel[0])]:
			for dx in [absf(rel[0]),.94,.81,.70,.54,1.]:
				for j in 21:
					var h=maxf(29.,tallness*rel[1])+(j%2*2-1)*ceili(j*.5)*16.
					if h<26 or h>tallness:continue
					var pt=Vector2(W*.5+side*span*dx,feet_y-h)
					var rating=pt.distance_to(target)
					if rating>=cost or pt.x<26 or pt.x>W-26:continue
					if forbidden.any(func(box):return box.has_point(pt)):continue
					var r=partner.sprite.get_global_rect()
					var local=pt+position-r.position
					if local.y>0. and local.y<r.size.y and absf(local.x-r.size.x*.5)<r.size.x*(.51 if local.y<r.size.y*.56 else .35)+16:rating+=120.
					if rating<cost:
						point=pt
						cost=rating
					if cost==0.:break
				if cost==0.:break
			if cost==0.:break
		forbidden.append(A.center(point,97.))
		idle_shards.append(Star.new().setup(self,point,i))
	if is_instance_valid(caption) and not caption.is_queued_for_deletion():avoid_caption(caption.pane)

func twinkle(at):
	haze_collect+=1
	if haze_collect==1 or haze_collect%4==0:sparkle(ui_layer,at,GOLD,.49)

func collect():
	var r=act("idle")
	if not r.ok:return
	app.cue("collect")
	var to=wallet.dust.get_global_rect().get_center()-position
	haze_collect=0
	if not idle_shards and jar:
		idle_shards.append(Star.new().setup(self,jar.get_global_rect().get_center()-position,0))
	for i in idle_shards.size():idle_shards[i].launch(to,i)
	idle_shards.clear()
	update_idle()
	update_alerts()
	credit("dust",r.reward,.0 if reduced else .43)

func greeting():
	if is_instance_valid(face_note):face_note.queue_free()
	face_note=null
	if p.petDay==current_day:return
	var spot=partner.position+partner.head if partner else Vector2(W*.5,feet_y*.43)
	spot+=Vector2(minf(portrait_width*.35,142),-40)
	face_note=layer(ui_layer,A.center(spot,50.))
	haze(face_note,25,25,85,85,Color("ff629865"))
	icon(face_note,"heart",25,25,37)
	if not reduced:
		var tw=face_note.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(face_note,"position:y",spot.y-34,1.2)
		tw.tween_property(face_note,"position:y",spot.y-25,1.2)

func name_plate():
	if is_instance_valid(nameplate):nameplate.queue_free()
	var e=p.heroes[hero.id]
	var width=minf(W-2*edge,443 if wide else 474)
	var rect=Rect2((W-width)*.5,base_y,width,73 if wide else 64)
	affection_icons.clear()
	nameplate=layer(ui_layer,rect)
	var gap=75 if feature("garden") else 0
	var n=rect.size.x-gap
	var b=click(nameplate,Rect2(0,0,n,rect.size.y),"bond",show_sheet.bind("bond",{"id":hero.id}),"caption")
	var sy=rect.size.y*.5
	badge(b,hero.rarity,17,sy-11,38)
	var reserve=95. if n<355. else 123.
	txt(b,hero.name,Rect2(68,sy-25,n-104-reserve,31),23 if wide else 20,CREAM,750,LEFT)
	rapport_hint=txt(b,"",Rect2(n-37-reserve,sy-24,reserve,27),16 if wide else 14,ROSE,815,RIGHT)
	for i in 5:
		var a=i*2<e.bond
		affection_icons.append(icon(b,"love",76+i*21,sy+13,16,ROSE if a else Color("46556c")))
		if e.bond==i*2+1:
			var half=layer(b,Rect2(76+i*21,sy+5,8,16),true)
			icon(half,"love",0,8,16,Color("46556c"))
	var xx=190
	if n>238:
		affinity_fill=meter(b,Rect2(xx,sy+11,n-xx-42,4),1. if e.bond>=10 else e.get("bondXp",0)/float(P.bond_need(e.bond)),ROSE,Color("3c4760"))
	icon(b,"next",n-21,sy,16,MUTE)
	if gap:
		var g=click(nameplate,Rect2(n+9,0,66,rect.size.y),"gift_tray",func():gift_tray(not gift_on),"velvet")
		var total=0
		for id in P.G.GIFT_IDS:total+=p.gifts[id]
		# Three shelves, up to 999 each. Keep the complete stock and its
		# thousands separator inside the touch target at a fixed text size.
		var h=rect.size.y
		var art_height=minf(54.,h-21.)
		var center=(h-17.)*.5
		if total:haze(g,33,center,58,art_height,Color("ffe0b62c"))
		art(g,A.frame("gifts",2),A.center(Vector2(33,center),art_height),Vector2(.5,.5),Color.WHITE if total else Color(.82,.81,.92,.82))
		txt(g,fmt(total),Rect2(3,h-22,60,20),15,CREAM if total else MUTE,790,MID,"body",1)

func set_view(value):
	quiet=value
	if quiet:
		if gift_on:gift_tray(false)
		if is_instance_valid(caption):caption.queue_free()
	vm.view=value
	for n in [ui_layer,bar,dock]:n.visible=not value
	$FullscreenExit.visible=value
	if print_mat:
		if glide and glide.is_valid():glide.kill()
		var target=1. if value else 0.
		if not is_node_ready() or reduced:
			clean_painting(target)
		else:
			glide=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			glide.tween_method(clean_painting,print_mat.get_shader_parameter("clean"),target,.42)

func clean_painting(progress:float):
	print_mat.set_shader_parameter("clean",progress)
	veil.modulate.a=1.-progress
	veil.visible=progress<.9999

func back():
	if quiet:set_view(false)
	elif gift_on:gift_tray(false)
	else:return false
	return true


func talk():
	if quiet:return set_view(false)
	if gift_on:gift_tray(false)
	var lines=P.lines.PARTNER_LINES[hero.id]
	var earned=p.petDay!=current_day and p.heroes[hero.id].bond<P.G.BOND_MAX
	if p.petDay!=current_day:
		var before=p.heroes[hero.id].bond
		var xp=p.heroes[hero.id].bondXp
		var previous=p.dreams
		var r=act("pet")
		if not r.ok:return
		var g=lines.greet
		var n=0
		for c in current_day:n+=c.unicode_at(0)
		say(g[n%g.size()])
		update_alerts()
		credit("dreams",p.dreams-previous)
		name_plate()
		greeting()
		bond_up(before,xp,P.G.GREETING_POINTS)
		app.cue("greet")
	else:
		_talk+=1
		var msgs=lines.talk.duplicate()
		var bond=p.heroes[hero.id].bond
		if bond>=P.lines.CLOSE_BOND:msgs.append(lines.close)
		say(msgs[(bond+_talk)%msgs.size()])
		app.cue("tap")
	hearts(earned)

func bond_up(before,xp,points,favorite=false):
	if before>=P.G.BOND_MAX:return
	var lv=p.heroes[hero.id].bond
	var label=rapport_hint
	var seq=label.create_tween()
	var advanced=lv>before
	label.text="호감 +%d"%points
	label.add_theme_color_override("font_color",GOLD if favorite else ROSE)
	if not reduced:
		label.modulate.a=.0
		var y=label.position.y
		label.position.y+=5.
		seq.tween_property(label,"modulate:a",1.,.1)
		seq.parallel().tween_property(label,"position:y",y,.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if affinity_fill:
			var bar=affinity_fill
			var finish=bar.size.x
			bar.size.x=bar.get_parent().size.x*xp/float(P.bond_need(before))
			var glide=bar.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			glide.tween_property(bar,"size:x",bar.get_parent().size.x if advanced else finish,.26)
			if advanced and lv<P.G.BOND_MAX:
				glide.tween_property(bar,"size:x",0.,.075)
				glide.tween_property(bar,"size:x",finish,.22)
	if advanced:
		seq.tween_interval(.37 if not reduced else .52)
		seq.tween_callback(func():
			label.text="기억 개방" if lv>=P.G.BOND_MAX else "호감도 %d ↑"%lv
			label.add_theme_color_override("font_color",GOLD if lv>=P.G.BOND_MAX else ROSE)
		)
		if not reduced:
			for n in range(int(before/2),ceili(lv/2.)):
				var heart=affection_icons[n]
				heart.pivot_offset=heart.size*.5
				seq.parallel().tween_property(heart,"scale",Vector2(1.28,1.28),.13).set_delay((n-int(before/2))*.047)
				seq.tween_property(heart,"scale",Vector2.ONE,.22).set_trans(Tween.TRANS_SINE)
	seq.tween_interval(1.16)
	seq.tween_property(label,"modulate:a",0.,.23)
	if lv>=P.G.BOND_MAX:
		# Keep the receipt beside the bond meter, away from the visitor,
		# the favourite line, and the character's eyes on a compact phone.
		var tw=create_tween()
		tw.tween_interval(.95)
		tw.tween_callback(func():
			if app.top()==self:show_sheet("memory",{"id":hero.id})
		)

func hearts(earned=false,special=false):
	if reduced:return
	if partner:partner.hop()
	if is_instance_valid(flourish):
		flourish.visible=false
		flourish.queue_free()
	flourish=place(ui_layer,preload("res://ui/affection.gd").new(),screen)
	flourish.play(self,earned,special,1. if _talk%2 else -1.)

func say(value):
	if is_instance_valid(caption):
		caption.on_leave=Callable()
		caption.queue_free()
	caption=preload("res://ui/whisper.gd").new()
	place(ui_layer,caption,Rect2())
	caption.prepare(self,value)

func gift_tray(value):
	gift_on=value
	vm.gift=value
	if is_instance_valid(tray):tray.queue_free()
	if not value:return
	if is_instance_valid(caption):caption.queue_free()
	var w=minf(375.,W-edge*2)
	tray=plate(ui_layer,Rect2((W-w)*.5,base_y-108,w,99),"panel")
	var sw=(w-28)/4.
	for i in 3:
		var gift=P.G.GIFT_IDS[i]
		var n=p.gifts[gift]
		var b=click(tray,Rect2(11+sw*i,6,sw,85),"give_"+gift,give.bind(gift))
		art(b,A.frame("gifts",i),Rect2(sw*.5-27,3,54,53))
		txt(b,"%s   %d"%[P.G.GIFTS[gift].name,n],Rect2(0,55,sw,27),14,CREAM,700)
		if P.G.FAVORITE[hero.id]==gift:icon(b,"heart",sw-17,12,19)
		if not n or p.heroes[hero.id].bond>=P.G.BOND_MAX:
			b.modulate.a=.53
			b.disabled=true
		line(tray,11+sw*(i+1),21,1,Color("829dba73"),53)
	var go_btn=click(tray,Rect2(11+sw*3,6,sw,85),"more_gifts",app.go.bind("garden",{"tab":"basket"}))
	icon(go_btn,"garden",sw*.5,31,41)
	txt(go_btn,"바구니",Rect2(0,55,sw,27),14,GOLD)
	pulse_in(tray)
	if P.G.GIFT_IDS.all(func(k):return p.gifts[k]==0):
		note("선물은 정원 바구니에 %d분마다 하나씩 생겨요."%roundi(P.T.basketHours*60))

func give(gift):
	var before=p.heroes[hero.id].bond
	var xp=p.heroes[hero.id].bondXp
	var r=act("gift",{"id":hero.id,"gift":gift})
	if not r.ok:return
	app.cue("greet")
	gift_tray(false)
	say(r.line if r.line else "고마워요.")
	name_plate()
	hearts(r.points>0 and before<P.G.BOND_MAX,r.favorite)
	bond_up(before,xp,r.points,r.favorite)
	update_alerts()

func second():
	super.second()
	var c=P.calendar(now)
	if (c.day!=current_day or c.guardian!=current_period.guardian) and self==app.top():
		refresh()
		return
	timer_tick()
	update_idle()
	idle_stars()
	if app.top()==self:
		var ct=P.request_state(p,now).active.size()
		_arrivals()
		if P.request_state(p,now).active.size()!=ct:request_badge()

func uncovered():
	if hero.id!=p.partner or moon!=(p.lobby==p.partner) or (wide and not p.active and agenda.deck!=p.deck):
		refresh()
		return
	request_badge()
	update_idle()
	name_plate()
	update_alerts()


func credit(key,amount,delay=0.):
	# Reserve the number's own aperture, including on a phone in landscape.
	# The live wallet remains updated below the short-lived gain.
	var number=wallet[key]
	var slot=number.get_parent()
	var pos=number.position
	var val=number.size
	var root=layer(slot,Rect2(pos,val))
	var hue=SKY if key=="dreams" else GOLD
	if bright:hue=A.AZURE if key=="dreams" else Color("90471d")
	var delta=txt(root,"+%s"%fmt(amount),Rect2(Vector2.ZERO,val),19 if wide else 16,hue,845)
	var sparkle_=glint(root,val.x*.88,3,14,GOLD)
	root.modulate.a=0.
	sparkle_.visible=not reduced
	var tw=root.create_tween()
	if delay:tw.tween_interval(delay)
	tw.tween_property(number,"modulate:a",0.,.06)
	if not reduced:
		delta.position.y+=5.
		tw.parallel().tween_property(delta,"position:y",delta.position.y-5.,.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sparkle_,"rotation",TAU*.37,.42)
	tw.parallel().tween_property(root,"modulate:a",1.,.11)
	tw.tween_interval(.47 if not reduced else .97)
	tw.tween_property(root,"modulate:a",0.,.09)
	tw.tween_property(number,"modulate:a",1.,.08)
	tw.tween_callback(root.queue_free)

func avoid_caption(area:Rect2):
	if not idle_shards:return
	if not area.has_area():
		for star in idle_shards:star.shift(star.home_point)
		return
	var blockers=[area.grow(29.)]
	var moving=[]
	for n in ui_layer.get_children():
		if n.is_queued_for_deletion():continue
		if n is BaseButton or n==face_note:
			blockers.append(n.get_rect().grow(27.))
	for star in idle_shards:
		if blockers[0].has_point(star.home_point):
			moving.append(star)
		else:
			star.shift(star.home_point)
			blockers.append(A.center(star.home_point,99.))
	if not moving:return
	var area_actor=Rect2(partner.position+partner.sprite_origin,partner.sprite.size)
	var mid=area_actor.get_center()
	var face=Rect2(area_actor.position+area_actor.size*Vector2(.135,.22),area_actor.size*Vector2(.73,.32)).grow(14.)
	# Short screens need a second row, near the arch above the head.
	var left=maxf(28.,W*.5-310.)
	var right=minf(W-28.,W*.5+310.)
	var points=[]
	for y in range(roundi(feet_y-19.),int(head_h)+24,-27):
		for side in [-1,1]:
			for j in range(0,ceili((right-left)*.5),27):
				var q=Vector2((right-j if side==1 else left+j),y).round()
				if face.has_point(q):continue
				var collides=false
				for r in blockers:
					if r.has_point(q):
						collides=true
						break
				if not collides:points.append(q)
	var reserved=[]
	for star in moving:
		var best=INF
		var spot=star.home_point
		for q in points:
			var cost=q.distance_to(star.home_point)
			if cost>best:continue
			if area_actor.grow(13.).has_point(q):cost+=380.
			if signf(q.x-mid.x)!=signf(star.home_point.x-mid.x):cost+=34.
			for r in reserved:
				if r.has_point(q):
					cost+=10000.
					break
			if cost<best:
				spot=q
				best=cost
		reserved.append(A.center(spot,100.))
		star.shift(spot)


# Receipts on this screen share the available space with three rails.
# Test both edges of each obstacle. Prefer open space near the moon.
func place_notice(extent:Vector2):
	var danger=[]
	var soft=[]
	var start=Vector2(edge,head_h+6.)
	var finish=Vector2(W-edge,base_y-8.)-extent
	var desired=Vector2((W-extent.x)*.5,head_h+(9. if wide else 62.))
	for child in ui_layer.get_children():
		if child.is_queued_for_deletion() or not child.visible:continue
		if child is BaseButton or child==face_note or child==tray:
			danger.append(child.get_rect().grow(7.))
	if is_instance_valid(caption) and not caption.is_queued_for_deletion():danger.append(caption.pane.grow(6.))
	if partner:
		var front=Rect2(partner.position+partner.sprite_origin,partner.sprite.size)
		var relative=Vector2(hero.art.frame.x,hero.art.frame.y+26)*(A.region.side[hero.id]/512.)
		var cell=A.box(A.region.figures[hero.id])
		var pupil=front.position+(relative-cell.position)*front.size/cell.size
		danger.append(A.center(pupil,Vector2(188.,137.)*(front.size.x/cell.size.x)*(A.region.side[hero.id]/512.)))
		soft.append(front.grow(12.))
	if print_mat:
		var mount=print_mat.get_shader_parameter("display")
		var anchor=focus_map.get(hero.id,[.5,.21])
		var focus=Vector2(mount.x+mount.z*anchor[0],mount.y+mount.w*anchor[1])
		danger.append(A.center(focus,Vector2(mount.z*.39,mount.w*.16)))
	for s in idle_shards:soft.append(A.center(s.seat,48.))
	var columns=[desired.x,start.x,finish.x]
	var rows=[desired.y,start.y,finish.y]
	for r in danger:
		columns.append(r.position.x-extent.x-1.)
		columns.append(r.end.x+1.)
		rows.append(r.position.y-extent.y-1.)
		rows.append(r.end.y+1.)
	var best=INF
	var point=desired
	for x in columns:
		for y in rows:
			var pos=Vector2(x,y).round()
			if pos.x<start.x or pos.x>finish.x or pos.y<start.y or pos.y>finish.y:continue
			var cost=pos.distance_to(desired)
			if cost>=best:continue
			var rect=Rect2(pos,extent)
			for r in danger:
				if rect.intersects(r):cost+=1500.+rect.intersection(r).get_area()
			for r in soft:
				if rect.intersects(r):cost+=86.
			if cost<best:
				point=pos
				best=cost
	return point
