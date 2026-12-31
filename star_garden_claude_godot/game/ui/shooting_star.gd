extends "res://ui/plate.gd"
## 파트너 발치에 떨어진 별사탕. 별똥별 항아리가 가득 차면 다섯 개가 놓이고, 하나만 눌러도 전부 받는다.
var phase=.0
var span=1.
var still=false
var spark
var disk
var home_point=Vector2.ZERO
var seat=Vector2.ZERO
var route
var loss=0.
var aim=Vector2.ZERO
var source=Vector2.ZERO
var elapsed=.0
var duration=.72
var dying=false
var host
var strand=PackedVector2Array()
var fade=PackedColorArray()

func setup(page,point,i):
	host=page
	home_point=point
	seat=point
	page.place(page.shard_layer,self,A.center(point,50.))
	configure("shard_"+str(i),"none",page.collect,page.app)
	sound=""
	still=app.reduced
	z_index=0
	phase=i*2.399
	span=1.-.11*(i%3)
	accessibility_name="별똥별 모으기"
	set_meta("mouse_hint",true)
	disk=page.image(self,page.A._light,page.A.center(Vector2(25,40),Vector2(26,6)),Color("1b2a5655"))
	spark=page.image(self,page.A.icon(["candy-lemon","candy-sky","candy-rose"][i%3]),page.A.center(Vector2(25,25),(36. if page.wide else 31.)*span))
	spark.rotation=[-.22,.16,.30,-.12,.2][i%5]
	if not still:
		modulate.a=0.
		var arriving=create_tween()
		arriving.tween_property(self,"modulate:a",1.,.2).set_delay(.025*i)
	else:set_process(false)
	return self

func shift(point,instant=false):
	if dying or seat==point:return
	seat=point
	if route and route.is_valid():route.kill()
	if instant or still:
		position=point-size*.5
		return
	route=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	route.tween_property(self,"position",point-size*.5,.19)

func launch(to,index):
	if route and route.is_valid():route.kill()
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	disabled=true
	if still:
		queue_free()
		return
	if anim and anim.is_valid():anim.kill()
	reparent(host.ui_layer,true)
	source=position
	aim=to-size*.5
	elapsed=-index*.045
	duration=.56+index*.013
	dying=true

func _process(dt):
	elapsed+=dt
	if not dying or elapsed<0.:
		var a=elapsed*2.33+phase
		# 가끔 한 번씩 톡 튀어 오른다. 떠다니지 않는다.
		var hop=maxf(0.,sin(a*.62))
		hop=pow(hop,14.)
		spark.position.y=25-hop*9.-spark.size.y*.5
		spark.scale=Vector2(1.-.05*hop,1.+.07*hop)
		disk.modulate.a=.36-.14*hop
		return
	if elapsed>=duration:
		if host and is_instance_valid(host) and not host.is_queued_for_deletion():
			if elapsed-duration<.12:host.twinkle(aim+size*.5)
		queue_free()
		return
	var u=clampf(elapsed/duration,0.,1.)
	var lead=smoothstep(.0,1.,u)
	var radial=signf(source.x-aim.x)
	var crown=source+Vector2(84*radial,-108)
	crown.x=clampf(crown.x,5.,host.W-55.)
	var far=aim+Vector2(69*radial,47)
	position=source.bezier_interpolate(crown,far,aim,lead)
	scale=Vector2.ONE*(1.+.31*sin(PI*u)-.45*u)
	disk.modulate.a=.34*(1.-smoothstep(.0,.21,u))
	spark.rotation=TAU*lead
	strand.append(position+Vector2(25,23))
	if strand.size()>9:strand.remove_at(0)
	queue_redraw()

func _draw():
	super._draw()
	if not dying or strand.size()<2:return
	var local=PackedVector2Array()
	fade.clear()
	for i in strand.size():
		local.append((strand[i]-position-size*.5)/scale+size*.5)
		fade.append(Color(1.4,1.12,.67,.68*pow((i+1.)/strand.size(),2)))
	draw_polyline_colors(local,fade,2.45,true)
