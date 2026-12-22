extends "res://ui/page.gd"
const Air=preload("res://ui/ambience.gd")
const Doll=preload("res://ui/figure.gd")
const NAV={"home":"홈","collection":"동료","adventure":"모험","summon":"소환","garden":"정원"}
const TITLES={"home":"별빛 정원","library":"별의 서재","collection":"동료","adventure":"모험","summon":"소환","garden":"정원"}
var bar:Control
var dock:Control
var wallet={}
var alerts={}
var head_h:float:
	get:return 87. if wide else 69.
var foot_h:float:
	get:return 92. if wide else 76.
var bottom:float:
	get:return H-foot_h
var edge:float:
	get:return margin if wide else 14.
var inside:Rect2:
	get:return Rect2(edge,head_h,W-edge*2,bottom-head_h)

func sky(key="event-twin",strength=.23):
	block(self,screen,Color("08172c"))
	cover(self,"bright-lobby" if bright else key,screen,Vector2(.88,.54),Color(1.,1.,1.,strength if not bright else .55))
	if bright:
		gradient(self,screen,[Color("fff9ecd4"),Color("e8f7ffe1"),Color("c5def9db")])
	else:
		gradient(self,screen,[Color("14274548"),Color("060f24a1"),Color("0b122885")])
		if not app.low:Air.stars(self,screen,68,reduced)
	return self

func shell():
	header()
	footer()
	update_alerts()

func header():
	bar=layer(self,Rect2(0,0,W,head_h))
	var home=page_id=="home"
	var bg=Color("041027f6") if not bright else Color("f9fefff8")
	gradient(bar,Rect2(0,0,W,head_h*(1.36 if home else 1.015)),[bg,Color(bg,.81),Color(bg,0)],false,[0,.51 if home else .75,1])
	var y=42. if wide else 33.
	var label_width=242. if wide else minf(179,W*.310)
	var left=edge
	var logo=click(bar,Rect2(left-4,0,label_width,head_h),"header",func():
		if home:show_sheet("laboratory")
		else:app.go("home")
	)
	if home:
		logo.set_meta("action","home_lab")
	var side=61. if wide else 45.
	var tc=A.AZURE if bright else CREAM
	var hc=Color("755123") if bright else GOLD
	var dy=y-1
	if home:
		haze(logo,side*.5,dy,side*1.3,side*1.3,Color("ffd26a45"))
		icon(logo,"crest",side*.5,dy,side)
		var px=31 if wide else 23
		txt(logo,"TEST  LAB",Rect2(side+6,dy-(27 if wide else 20),label_width-side-3,14),12 if wide else 9,hc,700,LEFT,"roman",0,2 if wide else 1)
		txt(logo,TITLES[page_id],Rect2(side+5,dy-(15 if wide else 10),label_width-side,42 if wide else 32),px,tc,700,LEFT,"title",0,1 if wide else 0)
	else:
		icon(logo,"back",side*.45,dy,25 if wide else 23,tc)
		txt(logo,TITLES[page_id],Rect2(side-5,dy-24,label_width-side+9,48),29 if wide else 24,tc,700,LEFT,"title")
	var n=46. if wide else 44.
	var gap=10 if wide else 5
	var x=W-edge-n
	icbtn(bar,Rect2(x,y-n*.5,n,n),"settings","settings",show_sheet.bind("settings"),"light" if bright else "float",22,A.AZURE if bright else WHITE)
	if not OS.has_feature("mobile"):
		x-=n+gap
		icbtn(bar,Rect2(x,y-n*.5,n,n),"fullscreen","shrink" if app.is_fullscreen() else "full",app.fullscreen,"light" if bright else "float",19,A.AZURE if bright else WHITE)
	var pill_w=minf(130. if wide else 100.,floorf((x-left-label_width-2*gap-2)*.5))
	var pill_h=36. if wide else 32.
	for key in ["dust","dreams"]:
		x-=pill_w+gap
		var touch=click(bar,Rect2(x,y-24,pill_w,48),"wallet_"+key,show_sheet.bind("balances",{"key":key}))
		var plate_node=plate(touch,Rect2(0,24-pill_h*.5,pill_w,pill_h),"light" if bright else "dark",{"corner":30.,"trim":Color("83a5c5") if bright else Color("dabe8480")})
		icon(plate_node,"dust" if key=="dust" else "dream",18 if wide else 15,pill_h*.5,26 if wide else 21)
		var tw=34 if wide else 25
		wallet[key]=txt(plate_node,fmt(p[key]),Rect2(tw,-.5,pill_w-tw-4,pill_h),18 if wide else 15,tc,750)
	if not home:
		gradient(bar,Rect2(edge,head_h-3,W-edge*2,1),[Color(hc,0.),Color(hc,.5),Color(hc,.16),Color(hc,0.)],true,[0.,.2,.7,1.])

func footer():
	dock=layer(self,Rect2(0,bottom,W,foot_h))
	var tint=Color("071325") if not bright else Color("d6ecff")
	var edge_c=Color("6474a0") if bright else WHEAT
	var feather=9. if page_id=="adventure" else 26.
	gradient(dock,Rect2(0,-feather,W,feather+1.),[Color(tint,0.),Color(tint,.31 if bright or page_id=="adventure" else .56)])
	gradient(dock,Rect2(0,0,W,foot_h),[Color("142e48"),Color("091932"),Color("050f23")] if not bright else [Color("f9feff"),Color("ebf6ff"),Color("fafdff")])
	gradient(dock,Rect2(0,0,W,1.5),[Color(edge_c,.25),edge_c,Color(edge_c,.25)],true)
	var width=minf(998.,W*.80) if wide else minf(W,645)
	var sw=width/5
	var x=(W-width)*.5
	for i in NAV.size():
		var k=NAV.keys()[i]
		var selected=(page_id if page_id!="library" else "home")==k
		var mid=i==2
		var btn_node=click(dock,Rect2(x+i*sw,-10 if mid else 0,sw,foot_h+(10 if mid else 0)),"nav_"+k,app.go.bind(k))
		btn_node.sound="nav"
		var cx=sw*.5
		var y=10 if mid else 0
		var main_ink=Color("164274") if bright else GOLD
		var secondary=Color("466080") if bright else Color("c6d9ee")
		if selected:
			gradient(btn_node,Rect2(2,y,sw-4,foot_h),[Color("61c9ff54") if bright else Color("f9cb773e"),Color("ffd07900")])
			gradient(btn_node,Rect2(4,y,sw-8,3),[Color(main_ink,.1),main_ink,Color(main_ink,.1)],true)
			haze(btn_node,cx,y,sw,36,Color(main_ink,.65))
		if i>0:
			gradient(btn_node,Rect2(0,y+9,1,foot_h-18),[Color(edge_c,0.),Color(edge_c,.4),Color(edge_c,0.)])
		if mid:
			var dim=74 if wide else 64
			var cy=32 if wide else 29
			haze(btn_node,cx,cy,dim*1.47,dim*1.25,Color("ffca754b"))
			plate(btn_node,A.center(Vector2(cx,cy),dim),"ring",{"high":Color("345a78"),"low":Color("0e2345"),"edge":1.8})
			icon(btn_node,k,cx,cy,dim*.83)
			if selected:glint(btn_node,cx+dim*.37,cy-dim*.33,18,A.tint(GOLD,1.,1.7),1.3)
		else:
			var dim=44 if wide else 36
			var cy=y+(32 if wide else 27)
			var fade=1. if selected or bright else .79
			icon(btn_node,k,cx,cy,dim,Color(fade,fade,fade,1.))
		var label_y=y+foot_h-(33 if wide else 30)
		txt(btn_node,NAV[k],Rect2(0,label_y,sw,24),17 if wide else 14,main_ink if selected else secondary,800 if selected else 650)
		if k=="garden" and not feature("garden"):
			var lock=plate(btn_node,Rect2(cx+11,y+6,20,20),"dark",{"corner":10.})
			icon(lock,"lock",10,10,13,MUTE)
		elif k in ["home","summon","garden"]:
			alerts[k]=dot(btn_node,cx+(23 if wide else 18),y+(16 if wide else 12),12)
	if wide:
		for side in [0,1]:
			var u=(W-width)*.5
			rule(dock,side*(W-u)+u*.21,foot_h*.48,u*.58,Color(edge_c,.76))

func today():
	return p.daily if p.daily.day==P.calendar(now).day else P.fresh_daily(now)

func library_dot():
	for id in p.study.library.unlocked:
		if not id in app.seen:return true
	return false

func request_dot():
	for e in P.request_state(p,now).active:
		if e.done or not e.seen:return true
	return false

func update_alerts():
	var d=today()
	var daily_dot=false
	for m in P.G.DAILY_MISSIONS:
		if P.mission_done(d,m.id) and not m.id in d.claimed:daily_dot=true
	if alerts.has("home"):alerts.home.visible=daily_dot or p.petDay!=d.day or library_dot()
	if alerts.has("garden"):alerts.garden.visible=P.basket_state(p,now).ready>0 or p.dispatches.any(func(item):return item.end<=now)
	if alerts.has("summon"):alerts.summon.visible=not d.free or (feature("relic") and not d.relicFree) or p.pity.normal>=P.T.pity.normal or p.pity.season>=P.T.pity.season
	if alerts.has("daily"):alerts.daily.visible=daily_dot or request_dot()
	if alerts.has("library"):alerts.library.visible=library_dot()
	if alerts.has("sprout"):alerts.sprout.visible=P.beginner_state(p).days.any(func(item):return item.claimable)
	for key in wallet:
		var value=fmt(p[key])
		if wallet[key].text!=value:
			wallet[key].text=value
			var px=18 if wide else 15
			while px>10 and A.measure(value,px,750)>wallet[key].size.x-1:px-=1
			wallet[key].add_theme_font_size_override("font_size",px)
			if not reduced:
				var tw=wallet[key].create_tween()
				wallet[key].pivot_offset=wallet[key].size*.5
				tw.tween_property(wallet[key],"scale",Vector2.ONE*1.14,.1)
				tw.tween_property(wallet[key],"scale",Vector2.ONE,.23)

func second():
	update_alerts()

func uncovered():
	update_alerts()
