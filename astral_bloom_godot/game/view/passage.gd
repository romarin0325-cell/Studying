extends Node2D
## Passing landmarks are separate from collidable actors. No simulation RNG is consumed.
var profile=JSON.parse_string(FileAccess.get_file_as_string("res://data/passage.json"))
var motif
var spec
var sun
var horizon=0.
@onready var view=get_parent()

func begin(zone):
	spec=profile.get(str(int(zone)),profile["0"])
	motif=view.lib.fetch(spec.art)
	sun=Color(spec.sun)
	horizon=0.
	queue_redraw()

func sail(dt,player):
	visible=view.quality
	if not visible:return
	var weight=1. if view.g.timeStop>0 else (0.5 if view.g.frostTime>0 else 0.)
	horizon=move_toward(horizon,(player.x-225.)/225.,dt*(1.-weight)*1.83)
	queue_redraw()

func shaft(a,b,w,z,col):
	draw_polygon(PackedVector2Array([a-Vector2(w,0),a+Vector2(w,0),b+Vector2(z,0),b-Vector2(z,0)]),PackedColorArray([col,col,Color(col,0.),Color(col,0.)]))

func _draw():
	var g=view.g
	if not g or not motif:return
	var h=view.H
	var open=clampf(1.-view.phase_light*1.28,0.,1.)
	if open<=.001:return
	var t=g.totalTime
	var cut=g.room
	var journey=g.time
	var king=g.stageIndex==6
	var mist=view.app.flare
	var fade=Color(sun,.027*open)
	var columns=5 if king or g.stageIndex==4 else 3
	for i in columns:
		var px=30.+i*(391./(columns-1))+36*sin(i*3.1+t*.29)-20*horizon
		var a=Vector2(px,-31.)
		var b=a+Vector2(spec.lean*h,h*.88)
		var half=10.+11.*(i%3)
		shaft(a,b,half,half*3.8,fade)
		shaft(a+Vector2(half+6,0),b+Vector2(half*4.+20.,0),4.,19.,Color(sun,.032*open))
	# Distance two and one cross at different times. The centre 60% stays unobstructed.
	for j in 2:
		var stride=1510. if j==1 else 1460.
		var pace=spec.pace*(1. if j==1 else .39)
		var travel=journey*pace+cut*367.+(842. if j==0 else 0.)
		for side in [0,1]:
			var along=travel+stride*(.52*side+.22)
			var index=floori(along/stride)
			var y=fposmod(along,stride)-236.
			if y>h+195:continue
			var width=(91. if j==1 else 73.)+(posmod(index*19+33*cut+side*7,21)-9.)
			var depth=(1. if j==1 else .84)
			var edge=1. if side==0 else -1.
			var x=225.-edge*(225.+width*.24)-horizon*(9.+j*9.)
			var dims=Vector2(width,width*320./122.)*depth
			var pos=Vector2(x,y)
			var strength=(.81 if j==1 else .46)*open
			var base=Color.WHITE if j==1 else Color("a8c2ee")
			var center=pos+Vector2(edge*dims.x*.57,0.)
			draw_texture_rect(mist,Rect2(center-Vector2(143,171),Vector2(286,342)),false,Color(sun,.15*strength))
			draw_set_transform(pos,0.,Vector2(edge,1.))
			draw_texture_rect(motif,Rect2(0.,-dims.y*.5,dims.x,dims.y),false,Color(base,strength))
			draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
			if j==1:
				var glint=center+Vector2(edge*dims.x*.18,-dims.y*.13)
				draw_texture_rect(mist,Rect2(glint-Vector2(47,8),Vector2(94,16)),false,Color(sun,.13*strength))
