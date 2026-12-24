extends Control
## The strip never covers a spell. In challenge modes the royal pips give
## way to a continuous bar as soon as the total no longer fits in one row.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Tactics=preload("res://ui/counterplay.gd")
var focus_uid=-1
var vitality=0.
var guard=0.
var echo=0.
var hang=0.
var glance={"line":"","safe":false}
var call_px=0
var call_text=""
var call_width=0.
var heading_px=0
var fight
var b
var s:
	get:return b.s
var total=6
var main=""
var foe
var tex
var cols=[]
var caption=""
var state=""
var left=0
var imminent=false
var next_boss=0
var done=false
const Day=preload("res://ui/porcelain.gd")
var sunrise=false
var wide=false
var draw_hint=false
var hue=A.ROSE
var last=[]
var live=false

func bind(page):
	fight=page
	sunrise=page.bright
	wide=page.wide
	b=page.b
	total=B.last_wave(s.mode)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	draw_hint=page.p.cleared<3
	refresh()
	return self

func refresh():
	foe=null
	left=s.queue.size()
	for e in s.enemies:
		if e.hp<=0:continue
		left+=1
		if not foe and e.boss:foe=e
	if s.telegraph:
		var caster=b.find_enemy(s.telegraph.uid)
		if caster and caster.boss and caster.hp>0:foe=caster
	live=foe!=null
	done=s.phase in ["reward","intermission","victory"]
	var queued=s.queue.any(func(q):return q.kind=="boss")
	next_boss=s.wave if live or queued else (3 if s.wave<3 else 6 if s.wave<6 else 0) if s.mode=="main" else 0
	if s.phase in ["defeat","victory"]:
		foe=null
		live=false
		next_boss=0
	var id=foe.boss if foe else B.coming_boss(s,next_boss) if s.mode=="main" and next_boss else ""
	if main!=id:
		main=id
		tex=A.boss(main) if main else null
	state="남은 적   %d"%left
	match s.phase:
		"reward":state="축복 선택"
		"intermission":state="다음 웨이브  %.1f초"%maxf(0.,s.breakTime)
		"defeat":state="코어 소멸"
		"victory":state="방어 성공"
	if fight.end_state and not fight.reduced and not fight.app.end_sounded:
		state="남은 체력   %d"%maxi(0,s.health)
	if main:
		caption="%s%%"%str(ceili(float(foe.hp)/foe.maxHp*100.)) if live else "곧 등장" if next_boss==s.wave else "%d웨이브 등장"%next_boss
		hue=Color(B.C.BOSSES[main].color)
	else:
		caption=""
		hue=A.SKY
	track_vitals()
	glance=Tactics.forecast(b,s.telegraph if live else null)
	var current=[s.wave,s.phase,state,caption,main,focus_uid,floori(600.*vitality),roundi(600.*guard),glance.line,glance.safe,s.blessings.size(),s.stats.damage if not main else 0]
	if current!=last:
		last=current
		queue_redraw()

func text(value,x,y,px,c,weight=660,align=0,max_w=-1):
	if max_w>0:
		while px>11 and A.measure(value,px,weight)>max_w:px-=1
	var ink=sunrise and value!="!"
	A.draw_label(self,value,Vector2(x,y),px,Day.text(c) if ink else c,weight,"body",align,0 if ink else 1,max_w)

func _draw():
	if not fight or not b:return
	var w=size.x
	var h=size.y
	var small=h<127.
	var y=18. if small else 22.
	var x=10.
	var monthly=s.mode=="monthly"
	A.draw_label(self,"BOSS" if monthly else "WAVE",Vector2(x,y),13,Day.BRONZE if sunrise else A.WHEAT,740,"roman",0)
	x+=54
	if total<=9:
		var gap=minf(32.,(w-203.)/total)
		for j in total:
			var n=j+1
			var complete=n<s.wave or (n==s.wave and done)
			var current=n==s.wave and not complete
			var col=A.MINT if complete else A.GOLD if current else Color("425875")
			var q=Vector2(x+gap*.5+j*gap,y)
			if n%3==0:
				draw_circle(q,10.,Color("59263b") if not complete else Color("17404b"),true,-1,true)
				draw_arc(q,10.,.0,TAU,22,col if current or complete else Color("c56a87"),1.,true)
				A.ico(self,"crown",q,13.5,col if current or complete else A.ROSE)
			else:
				if sunrise:col=Color("147e79") if complete else Color("b16016") if current else Color("9aaec4")
				if current:D.glow(self,q,43.,Color(col,.40))
				var shape=D.octagon(q,Vector2(gap*.38,4.2),3.)
				draw_colored_polygon(shape,col)
				if current:D.star(self,q,7.,Color("fffce3"),.32)
	else:
		var amount="%d / %d"%[mini(int(s.wave),total),total]
		text(amount,x,y,16,A.ICE,810)
		x+=A.measure(amount,16,810)+8
		var bar=w-x-143
		if bar>20:
			draw_rect(Rect2(x,y-2,bar,4),Color("354760"))
			draw_rect(Rect2(x,y-2,bar*minf(1.,maxf(0.,s.wave-1.+int(done))/total),4),Color("2eadba") if sunrise else A.MINT)
	text(state,w-10,y,15,A.MILK,750,2,140)
	var top=y*2.
	var reserve=24 if draw_hint and not live and h>=106 and s.phase not in ["defeat","victory"] else 0
	var hh=h-top-reserve-3
	var rect=Rect2(2,top,w-4,hh)
	var mid=rect.get_center().y
	var outline=D.octagon(rect.get_center(),rect.size*.5,8.)
	var edge=Color("f37e89") if live else Color("889cbd")
	var c1=Color("49263eef") if live else Color("1b314eef")
	var c2=Color("23182fee") if live else Color("0c1a32ef")
	if sunrise:
		edge=Color("bd385a") if live else Color("758fac")
		c1=Color("ffe7e9") if live else Color("fffefd")
		c2=Color("f9eeee") if live else Color("eef5ff")
	draw_polygon(outline,PackedColorArray([c1,c1,c1,c2,c2,c2,c2,c1]))
	draw_polyline(D.outline(outline),Color(edge,.55),1.,true)
	if main:
		draw_royal(rect)
	else:
		var label={"weekly":"유성 드래프트","monthly":"만월 토벌전","oath":"별빛 서약","twin":"쌍성 원정","main":"메인 원정"}[s.mode]
		A.ico(self,"adventure",Vector2(36,mid),minf(hh,49.))
		text(label,70,mid-11,18,A.MILK,810)
		text("누적 피해   %s"%fight.fmt(s.stats.damage),70,mid+12,15,A.SKY,660)
		text("축복   %d"%s.blessings.size(),w-18.,mid,16,A.GOLD,700,2)
	if reserve>0:
		var hint="드래그로 이동·합성    탭으로 정보    길게 눌러 기술 확인"
		if wide:hint="이동·합성  드래그     소환  S     훈련  T     기술  1–5"
		text(hint,w*.5,h-12,14,A.QUIET,545,1,w-10)

## Delayed damage fills in the gap behind instantaneous HP. Reset between
## enemies, including consecutive spawns of the same boss in endless mode.
func track_vitals():
	var uid=foe.uid if live else -1
	var hp=clampf(float(foe.hp)/foe.maxHp,0.,1.) if live else 0.
	guard=clampf(float(foe.shield)/foe.maxHp,0.,1.) if live else 0.
	if fight.reduced or uid!=focus_uid or hp>=echo:
		echo=hp
		hang=0.
	elif hp<vitality and is_equal_approx(echo,vitality):
		hang=.105
	focus_uid=uid
	vitality=hp
	set_process(echo>vitality)

func _process(dt):
	if not fight or not live:
		set_process(false)
		return
	if fight.dormant or fight.app.paused or fight.app.suspended or fight.app.stack:return
	if hang>0.:
		hang-=dt
		return
	echo=move_toward(echo,vitality,maxf(.21,(echo-vitality)*8.)*dt)
	if echo<=vitality:set_process(false)
	queue_redraw()

func life_bar(x,y,w):
	var stripe=Rect2(x,y-4,w,8.)
	draw_rect(stripe.grow(1.5),Color("110d1fde"))
	var l=w*vitality
	var top=stripe.position.y
	if echo>vitality:draw_rect(Rect2(x+l,top,(echo-vitality)*w,8),Color("ffe8af"))
	var color=Color("f9576a") if vitality<=.25 else Color("ee688b")
	draw_rect(Rect2(x,top,l,8.),color)
	draw_rect(Rect2(x,top,l,2.),color.lerp(Color("ffdde0"),.57))
	for k in [1.,2.,3.]:
		var notch=x+roundf(k*w*.25)
		draw_line(Vector2(notch,top),Vector2(notch,top+8.),Color("260e27bd"),1.6)
	if guard>0.:
		draw_rect(Rect2(x,top-3,w*guard,3.),Color("94e7ff"))
	if l>=3. and vitality<.997:
		draw_rect(Rect2(x+l-2.,top,2.,8.),Color("fff1df"))
		if not fight.reduced and echo-vitality>.008:
			D.glow(self,Vector2(x+l,y),Vector2(30.,24.),Color("ffb3988f"))

func draw_royal(rect):
	var hh=rect.size.y
	var w=size.x
	var mid=rect.get_center().y
	var sz=minf(clampf(hh*1.06,46.,94.),w*.22)
	var loc=Vector2(sz*.5+5,mid)
	if sunrise:
		draw_circle(loc,sz*.435,Color("18345a"),true,-1.,true)
		draw_arc(loc,sz*.429,0,TAU,48,Color("bd975e"),1.45,true)
	D.glow(self,loc,sz*1.24,Color(hue,.35))
	draw_texture_rect(tex,A.center(loc,sz),false)
	var left_x=sz+9.
	var right_x=w-34.
	var info=B.C.BOSSES[main]
	var dy=minf(hh*.22,19.) if not live else minf(hh*.26,23.)
	var ty=mid-dy
	var by=mid+dy
	var name_max=right_x-left_x-A.measure(caption,16,800)-9.
	heading_px=20 if hh>66 else 18
	while heading_px>12 and A.measure(info.name,heading_px,825)>name_max:heading_px-=1
	text(info.name,left_x,ty,heading_px,A.MILK,825,0,name_max)
	text(caption,right_x,ty,16,A.ROSE if live else A.GOLD,800,2)
	A.ico(self,"info",Vector2(w-18,ty),17.,Day.BLUE if sunrise else Color(A.ICE,.83))
	if live:life_bar(left_x,mid+1.,w-left_x-16.)
	var sigil=glance.line!=""
	call_text=glance.line if sigil else info.get("trait",info.get("warning",""))
	var col=A.ICE
	if sigil:
		col=A.MINT if glance.safe else Color("ffe19c")
		var badge=Vector2(left_x+8.,by)
		if glance.safe:A.ico(self,"check",badge,17.,Day.GREEN if sunrise else col)
		else:
			draw_circle(badge,9.,Color("a9374b"),true,-1,true)
			text("!",badge.x,by,15,Color.WHITE,900,1)
		left_x+=22.
	call_width=w-left_x-13
	call_px=16 if hh>=68 else 15
	var weight=710 if sigil else 575
	while call_px>12 and A.measure(call_text,call_px,weight)>call_width-1:call_px-=1
	text(call_text,left_x,by,call_px,col,weight,0,call_width)
