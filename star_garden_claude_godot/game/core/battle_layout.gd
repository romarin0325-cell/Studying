extends RefCounted
## 전투 화면의 자리 배치. 화면 코드와 글자 준비 코드가 같은 값을 쓴다.
## head 위 정보, area 전장, pack 웨이브·보스 띠(선택한 동료 정보도 여기), cost 별빛 게이지, spells 필살기 카드, dock 소환·훈련·자동
static func plan(view:Vector2,wide:bool,tablet:bool):
	var W=view.x
	var H=view.y
	var area:Rect2
	var rail:Rect2
	var head:Rect2
	var pack:Rect2
	var cost:Rect2
	var dock:Rect2
	var spells:Rect2
	if tablet:
		# 정사각형에 가까운 화면. 위쪽 정보를 두 칸으로 나누고 전장을 가장 크게 둔다.
		wide=W/H>=.91
		var padding=18.
		var gap=16.
		var full_width=W-padding*2.
		var col=floorf((full_width-gap)*.5)
		head=Rect2(padding,14.,col,94.)
		pack=Rect2(W-padding-col,12.,col,112.)
		var bottom_h=68.
		dock=Rect2(padding,H-15.-bottom_h,full_width,bottom_h)
		var top=pack.end.y+10.
		if wide:
			var row_width=clampf(W*.333,321.,405.)
			var left=full_width-row_width-20.
			var spare=dock.position.y-14.-top
			var bw=floorf(minf(left,spare*720./780.))
			var bh=roundf(bw*780./720.)
			var y=roundf(top+(spare-bh)*.5)
			area=Rect2(roundf(padding+(left-bw)*.5),y,bw,bh)
			cost=Rect2(W-padding-row_width,y+2.,row_width,28.)
			spells=Rect2(W-padding-row_width,y+40.,row_width,bh-42.)
			rail=Rect2(cost.position,Vector2(row_width,bh))
		else:
			var sh=clampf(H*.102,95.,122.)
			spells=Rect2(padding,dock.position.y-sh-12.,full_width,sh)
			cost=Rect2(padding,spells.position.y-34.,full_width,26.)
			var spare=cost.position.y-top-10.
			var bw=floorf(minf(full_width,spare*720./780.))
			var bh=roundf(bw*780./720.)
			area=Rect2(roundf((W-bw)*.5),roundf(top+(spare-bh)*.5),bw,bh)
	elif wide:
		var height=minf(H-14.,(W-452.)*780./720.)
		var width=roundf(height*720./780.)
		var gap=clampf((W-1160.)*.10,16.,44.)
		var desk=clampf((W-12.-width-gap)*.92,401.,600.)
		desk=minf(desk,W-width-gap-30.)
		# 아주 넓은 창에서는 조작판 오른쪽이 비지 않도록 남는 폭을 전장 왼쪽 풍경에 준다. 전장은 창 한가운데를 넘어가지 않는다.
		var rest=W-width-gap-desk
		var x=roundf(minf(maxf(rest*.42,rest-66.),(W-width)*.5))
		area=Rect2(x,roundf((H-height)*.5),width,roundf(height))
		rail=Rect2(area.end.x+gap,maxf(16.,H*.026),desk,0.)
		rail.size.y=H-rail.position.y*2.
		head=Rect2(rail.position,Vector2(desk,98.))
		pack=Rect2(rail.position.x,head.end.y+10.,desk,clampf(rail.size.y*.158,112.,134.))
		cost=Rect2(rail.position.x,pack.end.y+12.,desk,28.)
		dock=Rect2(rail.position.x,rail.end.y-68.,desk,68.)
		spells=Rect2(rail.position.x,cost.end.y+9.,desk,dock.position.y-cost.end.y-21.)
	else:
		var high=clampf((H-758.)/172.,0.,1.)
		var side=roundf(8.+3.*high)
		var gap=roundf(4.+3.*high)
		var pad=roundf(6.+high*4.)
		var hh=roundf(76.+high*8.)
		var vh=roundf(102.+high*14.)
		var ch=roundf(20.+high*3.)
		var sh=roundf(76.+high*22.)
		var bh=roundf(50.+high*10.)
		var empty=H-2.*pad-hh-vh-ch-sh-bh-gap*4.-4.
		var bw=roundf(minf(minf(W,680.),empty*720./780.))
		if W-bw<16.:bw=W
		var bhd=roundf(bw*780./720.)
		var extra=maxf(0.,empty-bhd)
		var span=minf(W-side*2.,maxf(bw,414.))
		var left=roundf((W-span)*.5)
		head=Rect2(left,pad,span,hh)
		area=Rect2(roundf((W-bw)*.5),roundf(head.end.y+gap+.42*extra),bw,bhd)
		dock=Rect2(left,H-pad-bh,span,bh)
		spells=Rect2(left,dock.position.y-gap-4.-sh,span,sh)
		cost=Rect2(left,spells.position.y-gap-ch,span,ch)
		pack=Rect2(left,cost.position.y-gap-vh,span,vh)
	return {"head":head,"pack":pack,"cost":cost,"dock":dock,"spells":spells,"area":area,"rail":rail,"wide":wide}

static func heading(span:float):
	var scale=span/430.
	return {"overline":roundi(15.*scale),"name":roundi(33.*scale),"tracking":0}
