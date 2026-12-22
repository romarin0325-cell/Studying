extends Control
## One large heart beats with the line. Only an actual bond gain travels
## into the name plate. All paths avoid the eye line and ignore input.
const A=preload("res://ui/art.gd")
var time=.0
var finish=.86
var receipt=false
var favorite=false
var face:Vector2
var where:Vector2
var destination:Vector2
var wing=1.
var shade=Color("ffcda5")
var dot:Texture2D
var heart:Texture2D
var star:Texture2D
var hi:Texture2D
var top=0.

func play(home,credit:bool,special:bool,side:float):
	receipt=credit and not home.affection_icons.is_empty()
	favorite=special
	wing=side
	heart=A.icon("heart")
	star=A.icon("spark")
	hi=A.icon("love")
	dot=A._dot
	top=home.head_h+18
	var reach=home.portrait_width*.30
	face=Vector2(home.W*.5,home.feet_y-home.portrait_width*.59)
	if home.partner:
		var actor=home.partner
		var frame=home.hero.art.frame
		var rect=A.box(A.region.figures[home.hero.id])
		var ratio=actor.sprite.size/rect.size
		face=actor.position+actor.sprite_origin+(Vector2(frame.x,frame.y+26)*(A.region.side[home.hero.id]/512.)-rect.position)*ratio
		# Measure from the eyes, not the costume or a wide pair of wings.
		reach=maxf(72.,ratio.x*(A.region.side[home.hero.id]/512.)*91.+20.)
	elif home.print_mat:
		var box_=home.print_mat.get_shader_parameter("display")
		var spot=home.focus_map.get(home.hero.id,[.5,.21])
		face=Vector2(box_.x+box_.z*spot[0],box_.y+box_.w*spot[1])
		reach=minf(box_.z*.28,home.W*.28)
	if receipt:
		var rank=int(home.p.heroes[home.hero.id].bond)
		var mark=home.affection_icons[clampi(floori(rank*.5),0,4)]
		destination=mark.get_global_rect().get_center()-home.ui_layer.global_position
		wing=signf(destination.x-face.x) if not is_equal_approx(destination.x,face.x) else -1.
		finish=1.18
	# Prefer open air close to the temple over buttons and collectible stars.
	var best=INF
	for direction in [wing,-wing]:
		for displace in [4.,23.,-19.,41.,-36.]:
			for extra in [0.,16.,32.]:
				var pos=face+Vector2(direction*(reach+extra),displace)
				pos.y=clampf(pos.y,top+49.,home.base_y-38.)
				if pos.x<38. or pos.x>home.W-38.:continue
				var score=absf(displace)*.35+extra*.26+(.0 if direction==wing else 13.)
				if receipt and direction!=wing:score+=36.
				var region=A.center(pos-Vector2(0,9),Vector2(64.,75.))
				if is_instance_valid(home.caption) and region.intersects(home.caption.pane):score+=260.
				for s in home.idle_shards:
					if region.intersects(A.center(s.seat,36.)):score+=71.
				for b in home.ui_layer.get_children():
					if b is BaseButton and not b.is_queued_for_deletion() and region.intersects(b.get_rect()):score+=131.
				if score<best:
					where=pos
					best=score
	if best==INF:
		where=Vector2(clampf(face.x+wing*reach,27.,home.W-27.),clampf(face.y+22.,top+50.,home.base_y-40.))
	wing=signf(where.x-face.x)
	var hue=Color(home.hero.color)
	shade=Color("ffefae") if favorite else hue.lightened(.65)
	return self

func _process(delta):
	time+=delta
	if time>=finish:
		queue_free()
		set_process(false)
	else:queue_redraw()

func image(tex,at,extent,rotation_,tint):
	draw_set_transform(at,rotation_)
	draw_texture_rect(tex,A.center(Vector2.ZERO,extent),false,tint)
	draw_set_transform(Vector2.ZERO)

func path(u):
	# Finish below the chin before curving inward to the newly credited slot.
	var dir=1. if destination.x>where.x else -1.
	var bend=clampf(where.x+wing*52.,20.,size.x-20.)
	var c=Vector2(bend,maxf(where.y+20.,destination.y-103.))
	return (where+Vector2(wing*7.,-18.)).bezier_interpolate(Vector2(bend,where.y-66.),c-Vector2(dir*28.,0.),destination,u)

func _draw():
	var active=smoothstep(.38,.88,time) if receipt else .0
	var alpha=(1.-smoothstep(.86,.975,time)) if receipt else (1.-smoothstep(.415,.805,time))
	var age=clampf(time/.35,.0,1.)
	var y=28.*pow(1.-age,2.)-18.*age
	var pos=where+Vector2(wing*7.*age,y)
	if receipt and active>0.:
		pos=path(active)
		var trace=PackedVector2Array()
		var colors=PackedColorArray()
		for i in 14:
			var z=i/13.
			trace.append(path(maxf(.0,active-.205*(1.-z))))
			colors.append(Color(shade,.73*alpha*z*(1.-active*.58)))
		draw_polyline_colors(trace,colors,2.1,true)
	elif not receipt:
		pos+=Vector2(wing*9.,-51.)*smoothstep(.25,.87,time)
	var swell=smoothstep(.0,.105,time)+.26*exp(-pow((time-.13)/.056,2.))+.135*exp(-pow((time-.273)/.04,2.))
	var radius=(34. if favorite else 29. if receipt else 24.)*swell*(1.-.6*active)
	if radius>.2 and alpha>.0:
		draw_texture_rect(dot,A.center(pos,radius*2.6),false,Color("ffbb68" if favorite else "ff6081",.44*alpha))
		image(heart,pos,radius,wing*(.27-.22*age+.12*sin(12.*time)),Color(1.,1.,1.,alpha))
	for i in (7 if favorite else 5 if receipt else 3):
		var p=clampf((time-.07-float(i)*.027)/(.66 if i%2 else .45),0.,1.)
		if p<=.0 or p>=1.:continue
		var angle=-1.46+i*2.399
		var spark=where+Vector2(cos(angle)*wing,sin(angle))*(13.+(22.+float(i%3)*6.)*(1.-pow(1.-p,2.)))
		spark.y-=p*46.-p*p*25.
		var a=sin(p*PI)
		if i==1 or (favorite and i==4):
			image(hi,spark,a*14.,angle*.23,Color("ff94ad",a))
		else:
			image(star,spark,a*(17. if i%3 else 11.),angle*.33+p*.83,Color(shade,a))
	if receipt and time>.805:
		var k=clampf((time-.805)/.36,.0,1.)
		draw_arc(destination,8.+17.*k,0.,TAU,32,Color("ffddac",.96*sin(PI*sqrt(k))),2.2*(1.-k)+.1,true)
		image(star,destination,31.*sin(k*PI),k*.61,Color(shade,sin(k*PI)))

