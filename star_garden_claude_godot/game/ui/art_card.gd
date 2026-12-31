extends "res://ui/plate.gd"
## 필살기 카드. 얼굴이 아래에서부터 밝아지고, 다 차면 비용판이 별빛 색으로 켜진다.
## 노란색은 소환 단추 하나에만 쓴다. 카드 다섯 장까지 노라면 무엇을 눌러야 할지 흐려진다.
## 세로 화면은 얼굴과 비용만, 가로 화면은 이름과 닿는 범위까지 보여 준다.
const B=preload("res://core/almanac.gd")
const Score=preload("res://field/score.gd")
const NAVY=Color("1b2a56")
const AQUA=Color("27c3de")
const READY=Color("4fdcf2")
var fight
var id=""
var hero
var index=0
var tone
var title
var cost
var need=0
var rank=0
var ready_now=false
var owed=false
var charged=false
var foes_at=-9.
var timer=""
var ratio=0.
var active=0.
var spent=false
var pulse_time=0.
var flash_good=false
var queued=false
var live=true
var signature
var photo
var over
var reach
var tilt=.14
var day=true

func bind(host,i):
	fight=host
	index=i
	id=fight.s.deck[index]
	hero=B.H[id]
	day=fight.bright
	tone=Color(hero.color)
	title=hero.skill.name
	reach=Score.reach_of(hero.skill.type)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	configure("skill_"+id,"none",fight.release_skill.bind(id),fight.app)
	button_down.connect(fight.hold_start.bind(id))
	button_up.connect(fight.hold_cancel.bind(id))
	mouse_exited.connect(fight.hold_cancel.bind(id))
	focus_mode=Control.FOCUS_ALL
	sound=""
	var h=size.y
	tilt=.20 if fight.wide else .14
	var span=face_w()
	# 세로 카드는 비용판 위까지만 그림을 채운다. 카드 전체에 채우면 눈이 범위 이름표 뒤로 들어간다.
	var rh=h-5. if fight.wide else h-foot_h()-3.5
	var shift=rh*tilt
	var rect=Rect2(-shift*.5+2.5+tilt*(h*.5-2.5-rh*.5),2.5,span+shift-5.,rh)
	photo=fight.cutout(self,A.thumb(id),rect,tilt*50.,3.5,Vector2(.5,.46 if fight.wide else .90),{} if fight.wide else {"round":Vector4(1,1,0,0)})
	over=Control.new()
	over.mouse_filter=MOUSE_FILTER_IGNORE
	over.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	over.size=size
	add_child(over)
	over.draw.connect(_ink)
	refresh()
	return self

## 얼굴 칸의 폭. 정사각형에 가까운 창에서는 이름이 들어갈 자리를 먼저 남긴다.
func face_w():
	if not fight.wide:return size.x
	return clampf(size.y*1.36+maxf(0.,size.x-484.)*.42,96.,200.) if size.x>430. else clampf(size.y*.92,70.,96.)

## 세로 카드 아래쪽 비용판의 높이
func foot_h():return 0. if fight.wide else roundf(clampf(size.y*.225,18.,23.))

func refresh():
	var b=fight.b
	var s=b.s
	var u=b.best_unit(id)
	var lock=b.cast_lock(id)
	var wait=lock if lock and lock.kind not in ["spent","evolution"] else b.active_skill(id)
	var before=charged
	need=b.skill_cost(id)
	var dream=b.rumi_dream(u)
	title=B.F.RUMI_DREAM.name if dream else b.skill_name(id)
	reach=Score.reach_of("dream" if dream else hero.skill.type)
	ratio=clampf(s.gauge/float(need),0.,1.)
	cost=fight.skill_price(id).replace("  ·  ","+")
	rank=0
	for ally in s.board:
		if ally and ally.hero==id:rank=maxi(rank,ally.rank)
	live=not app.paused and s.phase=="combat" and not fight.end_state
	spent=lock and lock.kind=="spent"
	active=clampf(wait.remaining/float(wait.total),0.,1.) if wait else 0.
	timer=("%.1f"%wait.remaining if wait.remaining<10. else str(ceili(wait.remaining))) if wait else "완료" if spent else ""
	var full=hero.skill.type=="applebomb" and s.bombs.size()>=B.F.APPLEBOMB.max
	charged=ratio>=1. and s.gold>=hero.skill.get("goldCost",0) and u!=null and not lock and not full and live
	# 적이 하나도 없으면 필살기를 쓸 수 없다. 무리 사이의 짧은 틈에 깜빡이지 않게 반 초는 기다린다.
	if s.enemies.any(func(e):return e.hp>0):foes_at=s.time
	ready_now=charged and (s.time-foes_at<.5 or foes_at>s.time)
	# 별빛이 찬 뒤 처음으로 쓸 수 있게 된 때 한 번만 번쩍인다.
	if not charged:owed=false
	elif not before and signature!=null:owed=true
	if owed and ready_now:
		owed=false
		pulse(true)
	var sig=[floori(ratio*80.),cost,title,rank,ready_now,timer,spent,live]
	if sig!=signature:
		signature=sig
		photo.material.set_shader_parameter("gray",0. if rank>0 else 1.)
		photo.modulate=Color.WHITE if rank>0 else Color(1,1,1,.62)
		queue_redraw()
		over.queue_redraw()

## 컷인이 끝나면 이어서 쓸 카드
func reserve(value):
	if queued==value:return
	queued=value
	over.queue_redraw()

func pulse(positive=true):
	pulse_time=.42 if positive else .26
	flash_good=positive
	over.queue_redraw()

func _process(delta):
	if not is_instance_valid(fight) or fight.dormant or not is_visible_in_tree():return
	if pulse_time>0.:
		pulse_time=maxf(0.,pulse_time-delta)
		over.queue_redraw()
	if button_pressed or ready_now and not app.reduced:over.queue_redraw()

# 기운 판 안에서 높이 y0~y1만큼의 띠. 띠가 달라도 옆선이 한 줄로 맞는다.
func strip(y0,y1,x0=0.,x1=-1.):
	var w=(size.x if x1<0. else x1)-x0
	return Rect2(x0+tilt*(size.y*.5-(y0+y1)*.5),y0,w,y1-y0)

func _draw():
	if not fight or not is_inside_tree():return
	var h=size.y
	var paper=Color.WHITE if day else Color("26346e")
	var line_=Color("bfd0e6") if day else Color("4d61ab")
	A.slab(self,strip(2.5,h+3.).grow_individual(0,0,0,0),Color(.08,.14,.32,.20 if day else .45),5.,tilt)
	A.slab(self,strip(0,h),paper,5.,tilt,line_,1)
	# 얼굴 뒤 색면. 동료마다 다른 색이라 얼굴을 보기 전에도 구분된다.
	var span=face_w()
	var back=tone.lerp(Color.WHITE,.42) if day else tone.darkened(.48).lerp(Color("24407f"),.35)
	if rank<=0:back=Color("d3ddea") if day else Color("33406f")
	A.slab(self,strip(2.5,h-2.5,2.5,span-2.5),back,3.5,tilt)

func _ink():
	if not fight:return
	var c=over
	var w=size.x
	var h=size.y
	var wide=fight.wide
	var span=face_w()
	var loaded=rank>0
	var power=pulse_time/(.42 if flash_good else .26)
	var t=fight.field.clock if not app.reduced else 0.
	var foot=foot_h()
	# 모자란 만큼 위쪽이 가려져 있다.
	if loaded and ratio<1. and not timer:
		var cut=2.5+(h-5.-foot)*(1.-ratio)
		A.slab(c,strip(2.5,cut,2.5,span-2.5),Color(NAVY,.60),3.5,tilt,Color.TRANSPARENT,0,Vector4(1,1,0,0))
		A.slab(c,strip(cut-1.,cut+1.,2.5,span-2.5),Color(1,1,1,.85),0.,tilt)
	elif timer:
		A.slab(c,strip(2.5,h-2.5-foot,2.5,span-2.5),Color(NAVY,.52),3.5,tilt,Color.TRANSPARENT,0,Vector4(1,1,0,0))
	# 준비된 순간의 흰빛은 얼굴에만, 그 위의 글자보다 먼저 그린다. 이름, 범위, 비용, 남은 시간은 이때도 읽혀야 한다.
	if power>0. and flash_good:A.slab(c,strip(2.5,h-2.5 if wide else h-foot-15.,2.5,span-2.5),Color(1,1,1,snappedf(power*.40,.02)),3.5,tilt)
	if wide:_row(c,w,h,span,loaded,t)
	else:
		var gold=ready_now
		A.slab(c,strip(h-foot-2.,h-2.,2.,w-2.),READY if gold else Color("24356f") if loaded else Color("60739a") if day else Color("1a2654"),3.5,tilt,Color.TRANSPARENT,0,Vector4(0,0,1,1))
		# 별 표시와 숫자를 한 묶음으로 가운데 둔다. 골드까지 드는 필살기는 글자를 줄여 판 안에 넣는다.
		var px=roundi(foot*.80)
		var mark=foot*.66
		var room=w-14.
		while px>13 and mark+3.+A.measure(cost,px,880,"num")>room:
			px-=1
			mark=maxf(10.,mark-.6)
		var cw=A.measure(cost,px,880,"num")
		# 범위 이름표가 비용판 위쪽을 1px 덮으므로 남은 자리의 가운데는 반 칸 아래다.
		var y=h-.5-foot*.5
		var left=w*.5+tilt*(h*.5-y)-(mark+3.+cw)*.5
		var col=NAVY if gold else Color.WHITE
		A.ico(c,"ray",Vector2(left+mark*.5,y),mark*1.24,NAVY if gold else READY if loaded else Color("dbe4f3"))
		A.draw_label(c,cost,Vector2(left+mark+3.+cw*.5,y+1.),px,col,880,"num")
	if not loaded:
		# 아직 판에 없는 동료. 얼굴을 가리면 누구를 기다리는지 알 수 없으므로 아래 모서리에 붙인다.
		var top=h-foot-16. if not wide else h-20.5
		var r=strip(top,top+(15. if not wide else 18.),2. if not wide else 2.5,36. if not wide else 45.)
		A.slab(c,r,Color("60739a") if day else Color("4a5b93"),3.,tilt,Color.TRANSPARENT,0,Vector4(0,1,0,0))
		A.draw_label(c,"대기",r.get_center(),12 if not wide else 13,Color.WHITE,800)
	if timer:
		var y=(h-foot)*.52
		var at=Vector2((span if wide else w)*.5+tilt*(h*.5-y),y)
		var n=clampf(h*.24,18.,26.)
		A.slab(c,A.center(at,Vector2(n*2.35,n*1.15)),AQUA if not spent else Color("6a7ba1"),3.,tilt)
		A.draw_label(c,timer,at,roundi(n*.86),NAVY if not spent else Color.WHITE,900,"num" if not spent else "body")
		if active>0.:
			var y1=h-foot-6.
			A.slab(c,strip(y1,y1+4.,2.5,2.5+(span-5.)*active),AQUA,1.,tilt)
	# 테두리: 준비되면 별빛 색 한 줄, 지속 중이면 진한 하늘, 실패하면 분홍
	var rim=null
	var thick=3
	if power>0. and not flash_good:rim=A.CORAL
	elif ready_now or queued:
		rim=READY
		thick=2
	elif active>0.:rim=AQUA
	if rim!=null:A.slab(c,strip(0,h),Color(rim,0.),5.,tilt,rim,thick)
	if ready_now and t>0.:
		# 쓸 수 있는 카드는 테두리가 천천히 한 겹씩 번진다. 얼굴과 글자 위로는 아무것도 지나가지 않는다.
		var k=fposmod(t*.62-index*.09,1.)/.72
		if k<1.:
			A.slab(c,strip(0,h).grow(1.+3.6*(1.-pow(1.-k,2.))),Color(READY,0.),6.,tilt,Color(READY,snappedf(.80*(1.-k),.05)),2)
	if power>0. and flash_good:
		var g=1.-power
		A.slab(c,strip(0,h).grow(7.*g),Color(READY,0.),6.,tilt,Color(READY,snappedf(power,.05)),2)
	# 지나가는 빛이 성급 숫자와 범위 이름표를 씻어 내지 않도록 맨 나중에 얹는다.
	if loaded:
		_rank(c)
		if not wide and not timer:_reach(c,w,h,foot)
	if queued:
		var y=(h-foot)*.52
		var at=Vector2((span if wide else w)*.5+tilt*(h*.5-y),y)
		A.slab(c,A.center(at,Vector2(54,21)),AQUA,3.,tilt)
		A.draw_label(c,"다음",at,13,NAVY,860)
	if button_pressed and fight.held==id:
		var d=clampf(1.-fight.preview_delay/.38,0.,1.)
		var at=Vector2((span if wide else w)*.5,(h-foot)*.5)
		c.draw_arc(at,minf(h-foot,span)*.36,-PI*.5,-PI*.5+TAU*d,38,Color.WHITE,5.,true)
		c.draw_arc(at,minf(h-foot,span)*.36,-PI*.5,-PI*.5+TAU*d,38,AQUA,3.,true)

# 좁은 카드에서도 누구에게 닿는 필살기인지 알린다. 다 들어가지 않으면 두 글자로 줄인다.
func _reach(c,w,h,foot):
	var word=reach[0] if A.measure(reach[0],12,840)+11.<w-tilt*h*.5 else reach[4]
	var chip=A.measure(word,12,840)+10.
	# 비용판에 살짝 걸쳐 턱이 이름표 뒤로 숨지 않게 한다.
	var top=h-foot-14.
	A.slab(c,strip(top-1.,top+15.,2.,3.+chip),Color.WHITE if day else NAVY,3.5,tilt,Color.TRANSPARENT,0,Vector4(0,1,0,0))
	A.slab(c,strip(top,top+15.,2.,2.+chip),reach[1],3.,tilt,Color.TRANSPARENT,0,Vector4(0,1,0,0))
	A.draw_label(c,word,strip(top,top+15.,2.,2.+chip).get_center(),12,NAVY if reach[2] else Color.WHITE,840)

func _rank(c):
	var n=17. if not fight.wide else 19.
	var r=strip(0,n,0.,n*2.1)
	A.slab(c,r,NAVY,4.,tilt,Color.TRANSPARENT,0,Vector4(1,0,1,0))
	var at=r.get_center()
	A.ico(c,"star",at-Vector2(n*.40,0),n*.74,A.LEMON)
	A.draw_label(c,rank,at+Vector2(n*.38,0),roundi(n*.82),Color.WHITE,900,"num")

func _row(c,w,h,span,loaded,_t):
	var ink=NAVY if day else Color.WHITE
	var soft=Color("34436c") if day else Color("c4d0ef")
	if not loaded:ink=Color("56678d") if day else Color("a9b7e0")
	var x=span+h*tilt*.5+9.
	var cost_w=clampf(h*.98,78.,96.) if w>430. else 60.
	var right=w-cost_w-h*tilt*.5-10.
	var y1=h*.27
	var y2=h*.62
	A.draw_label(c,hero.name,Vector2(x+tilt*(h*.5-y1),y1),14,soft,760,"body",0)
	# 닿는 범위
	var nw=A.measure(hero.name,14,760)
	var chip_w=A.measure(reach[0],12,820)+15.
	var cx=x+tilt*(h*.5-y1)+nw+9.
	if cx+chip_w<right+cost_w*.2:
		A.slab(c,Rect2(cx,y1-9.,chip_w,18.),reach[1] if loaded else Color("60739a") if day else Color("4a5b93"),2.5,tilt)
		A.draw_label(c,reach[0],Vector2(cx+chip_w*.5,y1),12,NAVY if reach[2] and loaded else Color.WHITE,820)
	var px=21
	while px>13 and A.measure(title,px,850,"title")>right-x:px-=1
	A.draw_label(c,title,Vector2(x+tilt*(h*.5-y2),y2),px,ink,850,"title",0)
	# 비용판
	var gold=ready_now
	A.slab(c,strip(4.,h-4.,w-cost_w,w-4.),READY if gold else Color("24356f") if loaded else Color("60739a") if day else Color("1a2654"),4.,tilt)
	var mid=w-cost_w*.5-2.
	A.ico(c,"ray",Vector2(mid+tilt*h*.18,h*.29),20.,NAVY if gold else READY)
	A.draw_label(c,cost,Vector2(mid-tilt*h*.12,h*.64),26 if cost.length()<4 else 20 if cost.length()<6 else 16,NAVY if gold else Color.WHITE,900,"num")
	# 단축키. 소환, 훈련, 자동 단추의 글쇠 표시와 같은 모양이다.
	if not app.budget.mobile:
		var cap=A.center(Vector2(w-cost_w-14.-tilt*h*.36,h-14.),Vector2(20,17))
		A.slab(c,cap,Color(NAVY,.13) if day else Color(0.,0.,0.,.32),3.,0.)
		A.draw_label(c,index+1,cap.get_center(),14,NAVY if day else Color.WHITE,820)
	if loaded and not gold:
		var bar=right-x
		A.slab(c,Rect2(x-h*tilt*.36,h-9.,bar,4.),Color("dfe8f3") if day else Color("17204a"),1.5,tilt)
		A.slab(c,Rect2(x-h*tilt*.36,h-9.,maxf(3.,bar*ratio),4.),AQUA,1.5,tilt)
