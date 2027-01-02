extends RefCounted
## Test-only paint observers. Forward each command to the shipped renderer.
## Loaded only for the Claude dragon check, never by the three-edition probe.

class Red extends "res://field/royals.gd":
	var nozzle
	var drawn_at=-1.

	var intake_at=-1.
	var intake

	func form(id,p,n,c,op=1.,a=1.,b=0.,theta=0.,flip=false):
		super.form(id,p,n,c,op,a,b,theta,flip)
		if id==JET and op>.01:
			# The shader starts at local x=0. Reconstruct it from actual draw geometry.
			nozzle=p-Vector2.from_angle(theta)*n.x*.5
			drawn_at=clock

	func red_stream(mouth,to,c,age,arrival,hold):
		if age<arrival*RED_LAUNCH:
			intake=mouth
			intake_at=clock
		super.red_stream(mouth,to,c,age,arrival,hold)

class Gold extends "res://field/bursts.gd":
	var tip
	var drawn_leg=""
	var direction=0.
	var drawn_at=-1.
	var watching=false
	var stray=false

	func strike(r,k,age):
		watching=r.kind=="breathOut"
		super.strike(r,k,age)
		watching=false

	func form(id,p,n,c,op=1.,a=1.,b=0.,theta=0.,flip=false):
		if watching and id==JET and op>.01:stray=true
		super.form(id,p,n,c,op,a,b,theta,flip)

	func stamp(tex,p,n,theta=0.,alpha=1.,c=Color.WHITE,flip=false,mode=-1,gone=0.):
		super.stamp(tex,p,n,theta,alpha,c,flip,mode,gone)
		if not watching or not tex or alpha<=.01:return
		if tex!=atlas.part("gold-descent",1):
			if tex!=atlas.part("gold-descent",0) and tex!=atlas.part("gold-breath",4):stray=true
			return
		# Recover the actual tip from the atlas pivot, independent of the path calculation.
		var dir=Vector2.DOWN.rotated(theta)
		tip=p+dir*n.y*.46
		drawn_leg="rise" if dir.y<0. else "fall"
		if drawn_leg=="rise":direction=signf(dir.x)
		drawn_at=clock
