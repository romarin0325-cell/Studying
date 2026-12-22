extends Control
## A breach may be the last event even on a win. The health readout lands
## above the lane and always precedes the outcome stamp. No time is added
## to the simulation. Recreate it from the shared page state on a resize.
const D=preload("res://field/palette.gd")
const A=D.A
const LENGTH=.89
const REST=.59
var page
var event:
	get:return page.vm.get("breach")
var health=0

func bind(host):
	page=host
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	health=page.s.health
	set_process(event!=null)
	return self

func update():
	health=page.s.health

func hit(info):
	var value=maxi(0,info.health)
	var first=event.before if event and event.age<.25 else health
	page.vm.breach={"before":maxi(0,first),"after":value,"age":0.,"boss":info.get("boss","")}
	health=value
	set_process(true)
	queue_redraw()

func hold():
	if not event or page.reduced:return .0
	return maxf(.0,REST-event.age)

func _process(dt):
	if page.dormant or page.app.paused or page.app.suspended or page.app.stack:return
	var data=event
	if not data:
		set_process(false)
		return
	data.age+=minf(.1,dt)
	if data.age>LENGTH:
		page.vm.erase("breach")
		set_process(false)
	queue_redraw()

func _draw():
	if not event:return
	var hit_info=event
	var t=hit_info.age
	var cut=page.reduced
	var k=1. if cut else 1.-pow(1.-clampf(t/.19,0.,1.),3.)
	var a=1.-smoothstep(.55 if page.end_state else .68,LENGTH-.04,t)
	if a<.01:return
	var scale_=clampf(size.x/443.,.83,1.55)
	var loss=hit_info.before-hit_info.after
	var label="코어 피격" if not hit_info.boss else "보스 통과"
	var x=size.x*.5
	var y=scale_*(27.-(1.-k)*13.)
	var len_=218.
	var interval=22.
	var center=Vector2(roundf(x),roundf(y))
	draw_set_transform(center,0.,Vector2.ONE*scale_)
	var mat=D.octagon(Vector2.ZERO,Vector2(len_*.5,interval),10.)
	var red=Color("ff8493")
	draw_colored_polygon(mat,Color(Color("330e25"),a*.96))
	draw_polyline(D.outline(mat),Color(red,.93*a),1.5,true)
	A.ico(self,"heart",Vector2(-89,0),20.,Color(Color.WHITE,a))
	A.draw_label(self,label,Vector2(-73,0),16,Color(A.MILK,a),730,"body",0,0)
	A.draw_label(self,str(hit_info.before),Vector2(7,0),19,Color(A.ICE,a*.92),740)
	A.ico(self,"arrow",Vector2(31,0),17.,Color(red,a))
	var impulse=.0 if cut else 5.*sin(PI*clampf(t/.21,0.,1.))
	A.draw_label(self,str(hit_info.after),Vector2(55,0),22+roundi(impulse),Color(red,a),880)
	if loss>0:A.draw_label(self,"−"+str(loss),Vector2(87,0),15,Color(A.MILK,a*.95),745)
	draw_set_transform(Vector2.ZERO)

