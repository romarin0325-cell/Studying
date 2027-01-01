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

	func dragon_stream(mouth,to,c,age,arrival,hold,gold,power=1.,head_progress=-1.):
		if age<arrival*RED_LAUNCH:
			intake=mouth
			intake_at=clock
		super.dragon_stream(mouth,to,c,age,arrival,hold,gold,power,head_progress)

class Gold extends "res://field/bursts.gd":
	var nozzle
	var in_stream=false
	var leg=""
	var drawn_leg=""
	var used_bitmap=false
	var watching=false
	var direction=0.
	var drawn_at=-1.

	func dragon_stream(mouth,to,c,age,arrival,hold,gold,power=1.,head_progress=-1.):
		in_stream=true
		leg="rise" if to.y<mouth.y else "fall"
		if leg=="rise":direction=signf(to.x-mouth.x)
		super.dragon_stream(mouth,to,c,age,arrival,hold,gold,power,head_progress)

		in_stream=false

	func form(id,p,n,c,op=1.,a=1.,b=0.,theta=0.,flip=false):
		super.form(id,p,n,c,op,a,b,theta,flip)
		if in_stream and id==JET and op>.01:
			# Only the main jet is rooted. Subsequent wisps and the sky bridge are free.
			nozzle=p-Vector2.from_angle(theta)*n.x*.5
			drawn_leg=leg
			drawn_at=clock
			in_stream=false

	func strike(r,k,age):
		watching=r.kind=="breathOut"
		super.strike(r,k,age)
		watching=false

	func stamp(tex,p,n,theta=0.,alpha=1.,c=Color.WHITE,flip=false,mode=-1,gone=0.):
		super.stamp(tex,p,n,theta,alpha,c,flip,mode,gone)
		if watching and tex and alpha>.01:used_bitmap=true
