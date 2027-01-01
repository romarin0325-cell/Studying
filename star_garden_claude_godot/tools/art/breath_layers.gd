extends RefCounted
## Test-only paint observers. Forward each command to the shipped renderer.
## Loaded only for the Claude dragon check, never by the three-edition probe.

class Red extends "res://field/royals.gd":
	var nozzle
	var drawn_at=-1.

	func stamp(tex,p,n,theta=0.,alpha=1.,c=Color.WHITE,flip=false,mode=-1,gone=0.):
		super.stamp(tex,p,n,theta,alpha,c,flip,mode,gone)
		if tex and tex==atlas.prop("fire_breath") and alpha>.01:
			# Reconstruct the centre of the painted inlet in field space.
			nozzle=p+(Vector2(-.496,.02)*n).rotated(theta)
			drawn_at=clock

class Gold extends "res://field/bursts.gd":
	var nozzle
	var jaw
	var inlet
	var leg=""
	var drawn_leg=""
	var flipped
	var head_at=-1.
	var drawn_at=-1.

	func dragon_stream(mouth,to,c,age,arrival,hold,gold,power=1.,head_progress=-1.):
		inlet=mouth
		leg="rise" if to.y<mouth.y else "fall"
		super.dragon_stream(mouth,to,c,age,arrival,hold,gold,power,head_progress)

	func stamp(tex,p,n,theta=0.,alpha=1.,c=Color.WHITE,flip=false,mode=-1,gone=0.):
		super.stamp(tex,p,n,theta,alpha,c,flip,mode,gone)
		if not tex or alpha<=.01:return
		if tex==atlas.prop("gold_dragon"):
			var pixel=Vector2(633,250)/Vector2(760,532)-Vector2(.5,.5)
			if flip:pixel.x=-pixel.x
			jaw=p+(pixel*n).rotated(theta)
			flipped=flip
			head_at=clock
		elif tex==atlas.prop("gold_breath"):
			nozzle=p+(Vector2(-.496,0.)*n).rotated(theta)
			drawn_leg=leg
			drawn_at=clock
