extends "res://field/brush.gd"
func _draw():
	if not field:return
	for e in fx.rings:
		if e.below!=(z_index==1):continue
		var k=clampf((clock-e.birth)/e.life,0.,1.)
		var c=e.hue
		var p=e.pos
		var up=rise(k,0.,.91)
		var fade=1.-k*k
		var a=bell(k)
		var contact=bell(k,0.,.36)
		var n=e.sz
		if reduced:
			if e.kind in ["column","sigil"]:
				var end=Vector2(0,218) if e.kind=="column" else Vector2(218,0)
				stroke(p-end,p+end,c,3.,fade*.7)
			mist(p,n,c,fade*.45)
			ring(p,n*.4,c,fade*.74,2.)
			continue
		match e.kind:
			"base":
				var pos=p+Vector2(0,26)
				var size=n*(.15+up*.89)
				stamp(atlas.symbols.circle,pos,Vector2(size,size*.43),0.,fade,c)
				ring(pos,size*.5,c,fade*.9,4.,.46)
				flash(pos,Vector2(n*1.33,n*.55),c,fade*.56)
			"summon","merge","change":
				var rank_up=e.kind=="merge"
				var changed=e.kind=="change"
				var angle=clock*2.9+e.seed
				var tier=int(e.meta.rank) if rank_up else 1
				var count=4+tier if rank_up else 4
				var q=rise(k,0.,.75)
				var z=Vector2(0,-65)
				var t=p+Vector2(0,34)
				mist(p,n*1.38,c,contact*(.48 if rank_up else .65))
				glyph("pillar",p-Vector2(0,n*.39),Vector2(n*.56,n*(.74+up*.88)),c,.0,fade*(.28 if rank_up else .47))
				ring(t,n*.36*q,c,fade*.84,4.*fade,.35)
				for j in count:
					var dir=angle+j*TAU/count
					var v=Vector2(cos(dir),sin(dir)*.32)*n*.35
					var pos=t+z*q+v
					spark(pos,(8. if rank_up else 6.)*(1.+a),PEARL if j%2 else c,fade,dir*.33)
					if rank_up:stroke(pos,pos+Vector2(0,36.*a),AMBER,2.,fade)
				if rank_up:
					var source=D.cell(e.meta.from)
					var now=source.lerp(p,ramp(k,0.,.22))
					ray(source,now,AMBER,17.,contact)
					# The wing roots stay under the character. Each pair opens
					# from the base as the character arrives.
					var reach=clampf(swell(k,0.,.29),0.,1.13)
					var span=(39.+10.*tier)*(.61+.39*reach)
					var feather=PEARL if tier==2 else AMBER.lerp(PEARL,.15*(tier-3))
					var bend=.2+.57*bell(k,0.,.74)
					var height=14.+29.*up
					var out=span*.53
					for sign_ in [-1,1]:
						glyph("wing",p+Vector2(sign_*out,-height),span,feather,bend*sign_,fade*.84,sign_>0)
						if tier>=4:
							glyph("wing",p+Vector2(sign_*(out+8.),-height+19.),span*.68,c,bend*.57*sign_,fade*.74,sign_>0)
					if tier>=5:
						var orbit=n*(.265+.12*reach)
						arc_cut(p,orbit,feather,angle*.7,PI*1.8,.95,a*.83,2.9,.81)
						for j in tier:
							var phi=angle*.62+TAU*j/tier
							spark(p+Vector2(cos(phi),sin(phi)*.81)*orbit,7.8,PEARL,fade,phi)
					if tier==6:
						glyph("crown",p+Vector2(0,-49.-12.*up),81.*reach,PEARL,.0,gate(k,.04,.18,.39,.81))
						ring(t,n*.49*rise(k,.15,.8),A.SKY,gate(k,.15,.23,.33,.75),2.3,.42)
					spray(p,e.seed,k,tier*4,n*.76,AMBER,3.6,32.)
				elif changed:
					glyph("ring",p,117*up,c,-clock,fade)
					spray(p,e.seed,k,11,n*.71,c,2.,36.)
			"level","support","ribbon","set":
				var pos=p+Vector2(0,26)
				mist(pos,n,c,a*.63)
				ring(pos,n*.37*up,c,fade,3.,.43)
				if e.kind=="level":
					for i in 2:
						var at=pos-Vector2(0,i*16.+k*84.)
						stroke(at-Vector2(23,-13),at,c,5.,a)
						stroke(at+Vector2(23,13),at,c,5.,a)
				elif e.kind=="ribbon":
					stamp(A.icon("heart"),p-Vector2(0,46+24*up),38.,.17,a)
				else:spark(pos-Vector2(0,53.*k),19.*up,c,a)
			"kill","crit","sell":
				flash(p,n,c,.37*contact)
				ring(p,n*.71*up,c,fade*.43,4.*(1.-k))
				if e.kind=="crit":
					ray(p+Vector2(-48,41)*up,p+Vector2(44,-38)*up,PEARL,5.,fade)
					glyph("flare",p,86.,PEARL,.4,fade)
				else:
					spray(p,e.seed,k,11 if n>110 else 7,n*.90,A.GOLD if e.kind=="sell" else c,3.6,n*.68)
					glyph("shatter",p,n*up,c,clock*.4,fade*.43)
			"bomb":
				part("effects-applebomb",1,p,n*(.29+.92*up),fade,.3*k)
				spray(p,e.seed,k,21,n,EMBER,6.,133.)
				mist(p,n*2.,EMBER,contact)
			"finish","whiff":
				if e.meta.kind=="echo":
					spark(p,21.*fade,c,fade)
					ring(p,n*.42*up,c,fade*.72)
					continue
				var row={"royal":0,"starfall":1,"mirror":2}.get(e.meta.kind,0)
				part("finishers",row*4+2,p,n*(.35+.79*up),fade,.3*k)
				part("finishers",row*4+3,p,n*1.5*up,fade,-.7*k)
				if e.kind=="finish":
					spray(p,e.seed,k,28,n*.85,c,5.,112.)
					spark(p,62.*up,BRIGHT,contact,.65)
					if row==2:glyph("shatter",p,n*up,VIOLET,0.,fade)
			"bell":
				glyph("bell",p-Vector2(0,n*.34),n*.7,AMBER,sin(k*9.)*.55*fade,fade)
				for j in 3:
					var f=ramp(k,j*.14,.66+.15*j)
					ring(p,f*99.,AMBER,1.-f,5.*(1.-f),.56)
				spray(p,e.seed,k,15,n*.87,BLUSH,3.,116.)
			"leak":
				glyph("cracks",p,n*up,c,0.,fade)
				spray(p,e.seed,k,17,n,c,5.,93.)
			"ward","curse","reduce","judgement":
				if e.kind=="ward":
					ring(p,44.+k*17.,c,fade,5.*fade)
					glyph("circle",p,n*.71,c,k*PI,fade*.84)
				elif e.kind=="judgement":
					var punch=1. if e.meta.get("hit",false) else .53
					var shaft=1.-rise(k,.1,.59)
					ray(Vector2(p.x,0),p,c,22.*shaft*punch,.63*shaft)
					glyph("cracks",p,98.*up,c,0.,fade*.87)
					spark(p,51.*punch,PEARL,contact,.1)
					spray(p,e.seed,k,12,72.,c,3.,36.)
				else:
					glyph("mist",p,n*(1.-k),c,clock*3.,fade)
					glyph("pillar",p-Vector2(0,48),Vector2(83,231),c,.0,a)
			"goldBreathImpact":
				part("gold-breath",2,p-Vector2(0,105),Vector2(n,n*1.68),fade)
				part("gold-breath",3,p,n*up,fade)
				part("gold-breath",4,p,n*1.28*up,fade,.72*k)
				spray(p,e.seed,k,36,n*.84,AMBER,5.,159.)
			"crushPhase":
				part("effects-behemoth",e.meta.phase%2,p,n*(.42+up*.58),fade)
				glyph("cracks",p,n*up,PEARL,.3*k,fade)
				ring(p,n*.64*up,AMBER,fade,8.*fade,.76)
				spray(p,e.seed,k,15,n*.53,AMBER,4.,132.)
			"dreamPhase":
				var mass=e.meta.phase==3
				var hue=[SEA,BLUSH,VIOLET,AMBER][e.meta.phase]
				glyph("circle",p,670.*up,hue,clock*.52,fade*.78)
				ring(p,429.*up,hue,fade,13.*fade)
				for point in e.meta.targets:
					var dest=D.lane_point(point)-Vector2(0,28)
					glyph("star",dest,(161. if mass else 91.)*up,hue,k*PI,fade)
					spark(dest,23.,PEARL,fade)
				if mass:
					glyph("star",p,294.*up,PEARL,k*.4,fade*.88)
					spray(p,e.seed,k,38,420.,AMBER,6.,12.)
			"column":
				var fall=rise(k,.0,.20)
				var top=p-Vector2(0,223)
				var foot=p+Vector2(0,224)
				var tail=rise(k,.17,.73)
				var start=top.lerp(foot,tail)
				var end=top.lerp(foot,fall)
				mist(p,Vector2(135.,588.),c,.4*fade)
				if k<.68:
					ray(start,end,c,23.*(1.-tail),fade*.57,.13)
					bolt(start,end,e.seed,k,c,5.*fade,fade)
				for j in 5:
					var at=p+Vector2(0,(j-2)*90.)
					var f=rise(k,j*.021,.6+j*.04)
					ring(at,41.*f,c,fade*.76,3.4*fade,.42)
					if not low:spark(at,14.*f,PEARL,fade,.23)
				if not low:spray(foot,e.seed,k,11,91.,c,2.8,136.,-PI*.86,PI*.7)
			"thunderbolt":
				var strike=p-Vector2(0,12)
				var sky=Vector2(p.x+78.*(rand01(e.seed,0)-.5),24.)
				if k<.63:
					bolt(sky.lerp(strike,ramp(k,.28,.71)),strike,e.seed,k,c,4.6*fade,.95*fade)
				ring(p,48.*up,c,fade,5.*fade,.6)
				flash(strike,116.,c,contact*.72)
				spray(p,e.seed,k,8,64.,c,3.5,85.)
			"sigil":
				var start=p-Vector2(223,0)
				var end=p+Vector2(223,0)
				var lead=rise(k,.0,.33)
				ray(start.lerp(end,ramp(k,.29,.85)),start.lerp(end,lead),c,9.*fade,fade)
				for j in 5:
					var loc=p+Vector2((j-2)*90.,0)
					var seal=rise(k,j*.027,.37+j*.027)
					var angle=PI*.25+.6*(1.-seal)
					glyph("circle",loc,n*seal,c,angle,fade*.75)
					if not low:spark(loc,27.*seal,c,contact,.18)
			"pollen","geyser":
				ring(p,57.*up,c,fade,4.*fade,.64)
				mist(p-Vector2(0,12),n*up,c,fade*.52)
				var wind=e.kind=="geyser"
				if wind:glyph("pillar",p-Vector2(0,48.*up),Vector2(68,216.*up),c,.0,fade*.72)
				for j in (5 if low else 9):
					var angle=TAU*(j/9.+.27*up)
					var loc=p+axis(angle)*up*61.-Vector2(0,rise(k,0.,1.)*(68. if wind else 29.))
					glyph("shard" if wind else "petal",loc,Vector2(18.,37. if wind else 26.),c,angle*.84,fade)
				spark(p,21.,c,contact*.77)
			"heart":
				glyph("rose",p,n*up,c,.6*k,fade)
				spray(p,e.seed,k,13,n*.69,c,2.8,-35.)

