extends RefCounted
## Shared by the battle controls and the glyph cache. Work in logical points
## so a title uses exactly the same glyph sizes as the cut of the doors.
static func plan(view:Vector2,wide:bool,tablet:bool):
	var W=view.x
	var H=view.y
	var area:Rect2
	var rail:Rect2
	var head:Rect2
	var pack:Rect2
	var dock:Rect2
	var spells:Rect2
	if tablet:
		# Split the HUD across the short edge of a tablet. On a square
		# window give the ultimate cards their own rail alongside the lane.
		wide=W/H>=.91
		var padding=18.
		var gap=16.
		var full_width=W-padding*2.
		var col=floorf((full_width-gap)*.5)
		head=Rect2(padding,13.,col,124.)
		pack=Rect2(W-padding-col,9.,col,133.)
		var bottom_h=70.
		dock=Rect2(padding,H-15.-bottom_h,full_width,bottom_h)
		var top=pack.end.y+13.
		if wide:
			var row_width=clampf(W*.333,321.,405.)
			var left=full_width-row_width-20.
			var spare=dock.position.y-16.-top
			var bw=floorf(minf(left,spare*720./780.))
			var bh=roundf(bw*780./720.)
			var y=roundf(top+(spare-bh)*.5)
			area=Rect2(roundf(padding+(left-bw)*.5),y,bw,bh)
			spells=Rect2(W-padding-row_width,y,row_width,bh)
			rail=spells
		else:
			var sh=clampf(H*.102,95.,122.)
			spells=Rect2(padding,dock.position.y-sh-12.,full_width,sh)
			var spare=spells.position.y-top-15.
			var bw=floorf(minf(full_width,spare*720./780.))
			var bh=roundf(bw*780./720.)
			area=Rect2(roundf((W-bw)*.5),roundf(top+(spare-bh)*.5),bw,bh)
	elif wide:
		var height=minf(H-34.,(W-469.)*780./720.)
		var width=roundf(height*720./780.)
		var gap=clampf((W-1160.)*.09,14.,42.)
		var desk=clampf((W-12.-width-gap)*.90,401.,493.)
		desk=minf(desk,W-width-gap-38.)
		var x=roundf((W-width-gap-desk)*.5)
		area=Rect2(x,roundf((H-height)*.5),width,roundf(height))
		rail=Rect2(area.end.x+gap,area.position.y,desk,area.size.y)
		var corner=rail.position+Vector2(7,3)
		head=Rect2(corner,Vector2(desk-14,105))
		pack=Rect2(head.position.x,head.end.y+6,head.size.x,clampf(height*.174,139.,164.))
		dock=Rect2(head.position.x,rail.end.y-72,head.size.x,68)
		spells=Rect2(head.position.x,pack.end.y+9,head.size.x,dock.position.y-pack.end.y-23)
	else:
		var width=minf(W-12.,638.)
		var high=clampf((H-758.)/164.,0.,1.)
		var gap=roundf(5.+5.*high)
		var pad=roundf(6.+high*10.)
		var hh=roundf(85.+high*17.)
		var vh=roundf(119.+high*15.)
		var sh=roundf(71.+high*22.)
		var bh=roundf(52.+high*11.)
		var empty=H-2.*pad-hh-vh-sh-bh-gap*4.
		var bw=roundf(minf(W-8.,empty*720./780.))
		var bhd=roundf(bw*780./720.)
		var extra=(empty-bhd)
		var col_width=minf(W-15.,maxf(bw+17.,416.))
		var left=(W-col_width)*.5
		head=Rect2(left,pad*0.75,col_width,hh)
		area=Rect2(roundf((W-bw)*.5),roundf(head.end.y+gap+.49*extra),bw,bhd)
		dock=Rect2(left,H-pad-bh,col_width,bh)
		spells=Rect2(left,dock.position.y-gap-sh,col_width,sh)
		pack=Rect2(left,spells.position.y-gap-vh,col_width,vh)
	return {"head":head,"pack":pack,"dock":dock,"spells":spells,"area":area,"rail":rail,"wide":wide}

static func heading(span:float):
	var scale=span/430.
	return {"overline":roundi(15.*scale),"name":roundi(33.*scale),"tracking":roundi(scale)}

