extends "res://ui/plate.gd"
## One star per ninth of the idle cap. Pickup commits once for the entire
## constellation. The glimmer never changes the hit area or the reward.
var phase=.0
var span=1.
var still=false
var spark
var dust
var disk
var spin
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
	disk=page.haze(self,25,39,32,7,Color("ffcb65ba"),1.,true)
	dust=page.haze(self,25,23,62,64,Color("ffa934ab"),1.42)
	spin=page.icon(self,"spark",25,23,(34 if page.bright else 30)*span,Color("6b421f") if page.bright else Color("a66d16"))
	if page.bright:
		dust.modulate=Color(.95,.23,.048,.7)
		dust.scale=Vector2(.67,.67)
	spark=page.icon(self,"spark",25,23,27*span,Color(1.39,1.21,.74))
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
		var h=sin(a)*3.
		var s=1.+.095*sin(a*1.7)
		for n in [spin,dust,spark]:
			n.position.y=23+h-n.size.y*.5
			n.scale=Vector2.ONE*s
		disk.modulate.a=.6+.13*sin(a)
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
	disk.modulate.a=1.-smoothstep(.0,.21,u)
	spark.rotation=PI*lead
	spin.rotation=PI*lead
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
