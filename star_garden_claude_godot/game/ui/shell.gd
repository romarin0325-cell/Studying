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
	get:return 72. if wide else 60.
var foot_h:float:
	get:return 76. if wide else 72.
var bottom:float:
	get:return H-foot_h
var edge:float:
	get:return margin if wide else 14.
var inside:Rect2:
	get:return Rect2(edge,head_h,W-edge*2,bottom-head_h)

func sky(_key="event-twin",_strength=.23):
	skyfield()
	return self

func shell():
	header()
	footer()
	update_alerts()

func header():
	bar=layer(self,Rect2(0,0,W,head_h))
	if page_id=="home":home_header()
	else:page_header()

# 재화는 테두리 없이 숫자를 먼저 읽게 두고, 얇은 사선으로만 나눈다.
func purse(right:float,y:float,on_art=false):
	var px=18 if wide else 16
	var n=26. if wide else 23.
	var x=right
	for key in ["dust","dreams"]:
		var value=fmt(p[key])
		var tw=maxf(A.measure(value,px,800,"num")+4.,px*2.4)
		var w=n+7.+tw+14.
		x-=w
		var touch=click(bar,Rect2(x,y-23.,w,46.),"wallet_"+key,show_sheet.bind("balances",{"key":key}),"none")
		if on_art:
			plate(touch,Rect2(0,7,w-6,32),"light",{"corner":6.,"lean":10.})
			icon(touch,"dust" if key=="dust" else "dream",n*.5+8.,23,n)
			wallet[key]=txt(touch,value,Rect2(n+12.,0,tw,46),px,WHITE,800,LEFT,"num")
		else:
			icon(touch,"dust" if key=="dust" else "dream",n*.5+4.,23,n)
			wallet[key]=txt(touch,value,Rect2(n+9.,0,tw,46),px,WHITE,800,LEFT,"num")
			if key=="dreams":
				plate(touch,Rect2(w-6.,14,2.,18),"tag",{"fill":Color("c3d2e6") if bright else Color("5b6fb5"),"lean":20.,"corner":0.})
		x-=2. if on_art else 0.
	return x

func page_header():
	var hh=head_h-7.
	var strip=plate(bar,Rect2(-20,-20,W+40,hh+20),"plate",{"corner":0.,"depth":3.,"soft":7.,"edge":0.,"fill":Color("ffffff") if bright else Color("202c62")})
	Day.mark(strip,bright)
	Day.mark(bar,bright)
	var bw=78. if wide else 58.
	var back_=click(bar,Rect2(0,0,bw,hh),"header",func():app.go("home"),"none")
	var slab_=plate(back_,Rect2(-24,-14,bw+24,hh+14),"royal",{"corner":3.,"lean":12.,"depth":2.,"soft":4.})
	icon(slab_,"back",bw*.43+24,hh*.5+14,24 if wide else 21,Color.WHITE)
	var px=26 if wide else 22
	var title=TITLES[page_id]
	var tw=A.measure(title,px,800,"title")
	marker(bar,bw+13,hh*.5+px*.26,tw+9,px*.36)
	txt(bar,title,Rect2(bw+16,0,W*.4,hh),px,WHITE,800,LEFT,"title")
	var right=W-(edge if wide else 8.)
	if wide:
		var n=44.
		right-=n
		icbtn(bar,Rect2(right,hh*.5-n*.5,n,n),"settings","settings",show_sheet.bind("settings"),"none",24,WHITE)
		if not OS.has_feature("mobile"):
			right-=n+2
			icbtn(bar,Rect2(right,hh*.5-n*.5,n,n),"fullscreen","shrink" if app.is_fullscreen() else "full",app.fullscreen,"none",22,WHITE)
		right-=14
	purse(right,hh*.5)

func home_header():
	var y=40. if wide else 34.
	var n=48. if wide else 42.
	var x=W-edge-n
	icbtn(bar,Rect2(x,y-n*.5,n,n),"settings","settings",show_sheet.bind("settings"),"float",23 if wide else 21)
	if not OS.has_feature("mobile") and wide:
		x-=n+8
		icbtn(bar,Rect2(x,y-n*.5,n,n),"fullscreen","shrink" if app.is_fullscreen() else "full",app.fullscreen,"float",20)
	var left=purse(x-6.,y,true)
	var logo=click(bar,Rect2(edge-4,y-28,minf(214. if wide else 138.,left-edge-12.),56),"header",func():app.go("home"))
	logo_mark(logo,Rect2(0,0,logo.size.x,56))

# 로고는 글자와 별 하나로만 만든다. 그림 배경 위에서도 읽히게 흰 외곽선을 두른다.
func logo_mark(parent,box):
	if P.textures.has("logo"):
		art(parent,A.texture("logo"),box.grow_individual(0,1,0,1),Vector2(0.,.5))
		return
	var px=minf(30. if wide else 25.,box.size.x/5.05)
	var navy=Color("24407f") if bright else Color.WHITE
	var rim=Color.WHITE if bright else Color("141d44")
	over(parent,"별빛 정원",Rect2(box.position+Vector2(px*.95,box.size.y*.5-px*.72),Vector2(box.size.x,px*1.44)),px,navy,rim,900,LEFT,"slant",9 if wide else 7,-1)
	var mark=duo(parent,"summon",box.position.x+px*.44,box.size.y*.5-1.,px*1.06,Color("27c3de"),Color("ff5f83"),Color.WHITE)
	mark.z_index=0

func footer():
	dock=layer(self,Rect2(0,bottom,W,foot_h))
	var strip=plate(dock,Rect2(-20,0,W+40,foot_h+40),"plate",{"corner":0.,"depth":-3.,"soft":8.,"edge":0.,"fill":Color("ffffff") if bright else Color("202c62")})
	Day.mark(strip,bright)
	Day.mark(dock,bright)
	var width=minf(1080.,W*.86) if wide else minf(W-8.,645.)
	var sw=width/5
	var x=(W-width)*.5
	# 솟아 있는 것도 색을 채운 것도 지금 있는 곳 하나뿐이다.
	var lift=9.
	for i in NAV.size():
		var k=NAV.keys()[i]
		var on=(page_id if page_id!="library" else "home")==k
		var b=click(dock,Rect2(x+i*sw,-lift,sw,foot_h+lift),"nav_"+k,app.go.bind(k))
		b.sound="nav"
		var open_=k!="garden" or feature("garden")
		var bw=sw-(14. if wide else 5.)
		var holder=layer(b,Rect2((sw-bw)*.5,lift,bw,foot_h-(8. if wide else 5.)))
		var y=0.
		if on:
			holder=plate(b,Rect2((sw-bw)*.5,0.,bw,foot_h+lift-(7. if wide else 4.)),"active",{"corner":9.,"lean":9.,"depth":3.,"soft":6.})
			y=lift*.5
		# 밤에는 고른 자리가 하늘색 면이 되므로 표식을 남색으로 뒤집는다.
		var lit=on and not bright
		var ink=Color("1b2c6a") if lit else Color.WHITE if on else Color("24407f") if bright else Color("c6d3fb")
		var accent=Color.WHITE if lit else A.LEMON if on and k=="adventure" else A.AQUA if bright else Color("5fe3f4")
		var gap=Color("6fe2f1") if lit else Color("24407f") if on or not bright else Color.WHITE
		var icon_
		if wide:
			var mid=(foot_h-8.)*.5+y
			icon_=duo(holder,k,bw*.5-31,mid,31,ink,accent,gap)
			txt(holder,NAV[k],Rect2(bw*.5-8,mid-(foot_h-8.)*.5,70,foot_h-8.),18,WHITE,820 if on else 700,LEFT)
		else:
			icon_=duo(holder,k,bw*.5,24+y,30 if on else 29,ink,accent,gap)
			txt(holder,NAV[k],Rect2(0,40+y,bw,22),14 if on else 13,WHITE if on else MUTE,820 if on else 700)
		icon_.modulate.a=1. if open_ else .45
		if not open_:
			var c=Vector2(sw*.5+(-8 if wide else 13),lift+17.)
			plate(b,A.center(c,20),"dark",{"corner":10.,"tone":bright})
			icon(b,"lock",c.x,c.y,11,MUTE)
		elif k in ["home","summon","garden"]:
			alerts[k]=dot(b,sw*.5+(-14 if wide else 17),(lift*.5 if on else lift)+(18 if wide else 13),11)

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
			var px=18 if wide else 16
			while px>13 and A.measure(value,px,800,"num")>wallet[key].size.x-1:px-=1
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
