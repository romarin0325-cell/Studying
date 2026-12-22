extends Node2D
## A stationary target for the art desk. Drives the same pose score and
## volley painter as the battle at a chosen sub-frame. No profile or RNG.
const D=preload("res://field/palette.gd")
const A=D.A
const Score=preload("res://field/stance.gd")
const Volley=preload("res://field/volley.gd")
const Library=preload("res://field/library.gd")
const AXES=[Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]
const WINDOW=.45
var field
var actors
var app
var atlas
var low=false
var reduced=false
var s={"shots":[],"finishers":[],"volleys":[],"jokerColor":"red"}
var gathering=[]
var traces=[]
var enemies={}
var alpha=.0
var volley
var stage_id=""
var form=""
var tex
var preset
var view=0
var aim=Vector2.DOWN
var outline=Color.WHITE
var at:Vector2
var target:Vector2
var width:float
var measured:Vector2
var direction=0.
var stretch=1.
var hand:Vector2
var source:Vector2
var time=.0
var duration=.2
var shape=""
var display:Vector2

func open(id):
	stage_id=id
	field=self
	actors=self
	app=self
	atlas=Library.new([id])
	shape=D.B.H[id].shape
	outline=atlas.color[id]
	volley=Volley.new()
	add_child(volley)
	# The parent paints the pose. Draw the volley immediately after it
	# in the same canvas band, beneath subsequent modal controls.
	volley.bind(self,0)

func prepare(image,variant,turn,score,box):
	tex=image
	form=variant
	preset=score
	view=turn
	aim=AXES[view]
	var data_key=form if form else stage_id
	var visible_height=float(A.region.figures[data_key][3])/A.region.side.get(data_key,512)
	width=minf(131.,93./maxf(.55,visible_height))
	var vertical=view<2
	var ratio=minf(box.x/237.,box.y/(190. if vertical else 156.))
	scale=Vector2.ONE*ratio
	display=box/scale
	var centre=display*.5
	var span=minf(111. if vertical else 157.,(display.y if vertical else display.x)*.56)
	var half=span*.5*aim
	at=centre-half+Vector2(0,12)
	target=centre+half-Vector2(0,7)
	if vertical:
		at.y=display.y*(.364 if view==0 else .78)
		target.y=display.y*(.85 if view==0 else .13)
	duration=.20
	if shape in ["pulse","cross"]:duration=.10
	if stage_id=="great_detective":duration=.10
	source=arm(-1./60.)
	present(time)

func arm(t:float)->Vector2:
	var beat=Score.sample(preset,t,aim)
	measured=at+Vector2(beat.x,beat.y+30.)
	direction=beat.z
	stretch=1.+beat.w
	return Score.anchor(preset,view,width,measured,direction,stretch)

func present(t:float):
	time=t
	hand=arm(t)
	s.shots.clear()
	traces.clear()
	gathering.clear()
	var pulse=Score.charge(t)
	if pulse>.01:gathering.append([hand,outline,pulse])
	if t>=0. and t<duration:
		s.shots.append({"uid":1,"source":1,"hero":stage_id,"rank":1,"target":2,"form":form if form else null,"from":{"x":at.x,"y":at.y+13.},"to":{"x":target.x,"y":target.y+21.}})
		enemies[2]={"mid":target}
	if t>=0. and t<.128:
		traces.append({"id":stage_id,"kind":"fire","pos":source,"angle":source.angle_to_point(target),"color":outline,"life":.128,"birth":0.})
	elif t>=duration and t<duration+.28:
		traces.append({"id":stage_id,"kind":"impact","pos":target,"angle":source.angle_to_point(target),"color":outline,"size":69.,"life":.28,"birth":duration,"form":form,"seed":17})
	volley.advance(t)
	queue_redraw()

func shot_phase(_shot,_fraction):
	return clampf(time/duration,0.,1.)

func launch_point(_shot,_fallback):
	return source

func _draw():
	if not tex:return
	var c=Color("7798b9",.24)
	draw_dashed_line(at,target,c,1.,4.)
	var poly=D.octagon(at,Vector2(43,43),7.)
	draw_colored_polygon(poly,Color("426286",.21))
	draw_polyline(D.outline(poly),Color("557691",.53),1.,true)
	draw_arc(target,12.,0.,TAU,36,Color("ffdaad",.83),1.3,true)
	draw_circle(target,2.8,Color("ffdead"),true,-1,true)
	for v in AXES:draw_line(target+v*10.,target+v*15.,Color("ffdaad",.81),1.3,true)
	D.glow(self,at+Vector2(0,26),Vector2(92,30),Color("02070fbd"),true)
	draw_set_transform(measured,direction,Vector2(1./stretch,stretch))
	draw_texture_rect(tex,Rect2(Vector2(-width*.5,-width*.9375),Vector2.ONE*width),false)
	draw_set_transform(Vector2.ZERO)

