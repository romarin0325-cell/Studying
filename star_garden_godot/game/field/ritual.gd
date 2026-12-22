extends "res://field/brush.gd"
## Each item in the score contains the actor and the points actually hit.
## No target is guessed from screen location. Delayed strikes keep their
## serializable timing in the battle and play a separate contact on release.
func focus(entry):
	if entry.ally:
		var actor=field.actors.poses.get(entry.uid)
		return actor.cell if actor else entry.to
	var mob=field.actors.enemies.get(entry.uid)
	return mob.mid if mob else entry.to

func pose(item,u,i,t):
	var age=t/item.life
	var origin=D.cell(i)
	var caster=origin.distance_to(item.origin)<1.
	var peak=item.peak
	var charge=bell(t,0.,peak)
	var after=bell(t,peak,peak+.26)
	var weight=gate(t,0.,peak*.91,peak+.07,item.life*.91)
	if not caster and item.kind not in ["trauma","miracle_eclose","glassfall"]:return null
	var out={"size":1.+charge*.076,"stretch":1.-charge*.048+after*.064,"offset":Vector2(0.,-weight*11.)}
	match item.kind:
		"trauma":
			out.form=null if t<peak else "trauma"
			out.alpha=.47 if t>peak-.13 and t<peak+.08 else 1.
			out.offset=Vector2(0,-charge*32.-after*14.)
		"miracle_eclose":
			if t<peak and field.b.unit_form(u) in ["miracle_wing","abyss_wing"]:out.form="miracle_cocoon"
			out.offset=Vector2(0,-weight*32.)
			out.size=1.-charge*.19+after*.13
		"execute","flurry":
			if not item.targets:return out
			var dx=item.targets[0].to-item.origin
			out.facing="left" if dx.x<0 else "right"
			out.alpha=1.-gate(t,.12,peak,peak+.29,peak+.46)*.85
			out.offset=dx.normalized()*(charge*18.+after*11.)
			out.angle=-signf(dx.x)*.23*charge
		"glassfall","goddess","echo","dream","radiance":
			out.facing="down"
			out.offset=Vector2(0.,-weight*(38. if caster else 11.))
			out.size=1.+weight*(.37 if caster else .08)
			out.angle=sin(age*TAU)*.045
		"dragon","royal","mirror","armageddon","starfall":
			var dir=(item.main-item.origin).normalized()
			out.facing="left" if dir.x<0 else "right"
			out.offset=-dir*(charge*8.-after*15.)-Vector2(0,weight*14.)
			out.angle=(after-.32*charge)*.12*dir.x
		"inferno","crush","quake","bigshow":
			var jump=bell(t,0.,peak)
			out.facing="down"
			out.offset=Vector2(0,-jump*66.+after*8.)
			out.stretch=1.+.067*jump-.16*after
			out.angle=-.18*jump+.12*after
		"ultimate_breath":
			out.offset=Vector2(0,-weight*28.)
		_:
			out.facing="down"
	return out

func _draw():
	if not field or reduced:return
	for i in fx.skills.size():
		var item=fx.skills[i]
		var t=clock-item.birth
		var k=t/item.life
		if k<0 or k>1.:continue
		alpha_gain=item.amount*(.59 if i<fx.skills.size()-1 else 1.)*(.82 if additive else 1.)
		if additive:
			cast_ring(item,t)
			lights(item,t)
			if not item.cue.locked and item.kind not in ["dream","crush","ultimate_breath","applebomb"]:contacts(item,t)
		else:
			shapes(item,t)
	alpha_gain=1.

func lights(_item,_t):pass
func shapes(_item,_t):pass

func cast_ring(item,t):
	var p=item.origin
	var c=item.color
	var peak=item.peak
	var pos=p+Vector2(0,27)
	var ready=gate(t,0.,.115,peak,peak+.29)
	var spread=rise(t,0.,peak)
	var heat=bell(t,0.,peak)
	if ready<=.003:return
	glyph("circle",pos,Vector2(114,55)*(.42+spread*.73),c,0.,ready*.86)
	ring(pos,61.*spread,c,ready*.89,3.,.42)
	mist(p,169.,c,heat*.68)
	for i in (5 if low else 9):
		var theta=i*TAU/9.+spread*2.
		var seed_value=rand01(item.seed,i)
		var reach=74.+42.*seed_value
		var at=p+axis(theta)*reach*(1.-spread)
		spark(at,5.+6.*seed_value,c.lightened(.4),heat,theta,1.36)
	if not low and item.kind not in ["goddess","trauma","ultimate_breath","inferno","lemonade"]:glyph("pillar",p-Vector2(0,46.),Vector2(76,196)*spread,c,.0,ready*.50)
	if peak>t:
		for j in 2:arc_cut(p,66.,c,j*PI,PI*1.43,spread,heat,4.,.36,-.23)

func contacts(item,t):
	var c=item.color
	var n=item.targets.size()
	var skip=2 if n>18 or low and n>11 else 1
	for j in range(0,n,skip):
		var entry=item.targets[j]
		var age=t-entry.at
		if age<-.085 or age>.48:continue
		var pt=focus(entry)
		var k=ramp(age,0.,.46)
		var fade=gate(age,-.079,.013,.13,.46)
		var size=78. if not entry.ally else 94.
		var gain=clampf(1.38-n*.039,.46,1.)
		var a=gain*fade
		if entry.ally:
			if item.kind=="trauma":continue
			ring(pt+Vector2(0,24),33.*(.91+.25*k),c,a,3.,.42)
			for m in [-1,1]:
				var off=pt+Vector2(m*27,25.-79.*k)
				glyph("star",off,19.,c.lightened(.4),k*PI,a)
				stroke(off+Vector2(0,31),off,c,2.,a)
		else:
			mist(pt,size*1.52,c,a*.52)
			var glow_size=size*(.35+rise(k,0.,.61)*.73)
			if item.kind in ["execute","flurry","thunder","avalanche","freeze","ice_court","glassfall"]:continue
			if item.kind in ["inferno","dragon","combust","armageddon"]:glyph("flame",pt-Vector2(0,26.*k),glow_size*1.27,c,k*.36,a)
			elif item.kind in ["plague","venomplague"]:glyph("lily",pt,glow_size,c,-k*.63,a)
			elif item.kind in ["quake","bigshow"]:glyph("cracks",pt,glow_size,c,k,a)
			elif item.kind in ["nightmare","trauma"]:glyph("blade",pt,glow_size*1.2,c,k,a)
			elif item.kind in ["expose","fortune","dividend"]:glyph("coin",pt-Vector2(0,34.*k),glow_size*.66,AMBER,k*PI,a)
			else:spark(pt,22.,c.lightened(.5),a,k)
			if n<9:spray(pt,item.seed+j,k,6,size,c,2.,31.)

func petals(item,t,n,kind,c,fall=true):
	var drift=72.
	var k=t/item.life
	var end=gate(k,0.,.13,.66,1.)
	for j in (n if not low else ceili(n*.45)):
		var a=rand01(item.seed,j)
		var b=rand01(item.seed*3+5,j)
		var f=fposmod(t*(.4+b*.7)+a,1.)
		var x=f*868.-84. if not fall else a*720.+drift*sin(f*6.+a*7.)
		var y=f*891.-55. if fall else b*755.-42.+97.*cos(f*4.+a)
		var size=(17.+a*22.)*(.63+.37*f)
		var color=c.lerp(PEARL,b*.56)
		glyph(kind,Vector2(x,y),Vector2(size*(.32+.68*absf(sin(f*TAU))),size),color,f*9.+a*7.,end*bell(f)*.87)

func wreath(item,t,p,n,radius,tex,c,ellipse=.54):
	var k=gate(t,0.,item.peak*.8,item.peak+.24,item.life)
	var spread=rise(t,0.,item.peak)
	for j in n:
		var theta=TAU*j/n+t*1.68
		var dir=axis(theta)
		var r=radius*spread
		var loc=p+Vector2(dir.x,dir.y*ellipse)*r
		var size=(46.+(dir.y+1.)*13.)*spread
		glyph(tex,loc,size,c,theta+PI*.47,k*(.69+dir.y*.21))

func cloud(item,t,col):
	var p=item.main
	var k=t/item.life
	var strength=bell(k)
	var alpha=gate(t,0.,item.peak,item.peak+.1,item.life)
	for n in 4:
		var angle=t*1.32+n*PI*.5
		var point=p+Vector2(cos(angle)*106.,sin(angle)*58.)*strength
		glyph("mist",point,357.*(.31+strength),col,angle+clock,alpha*.42)
	spray(p,item.seed,k,21,268.,col,4.,27.,-PI*.5,PI*1.71)

func emblem(item,p,t,n=130.,duration=.8,opacity=.91,theta=0.):
	if not additive and atlas.specs[item.id].emblem[0] in Library.ADD_SHEETS:return
	var alpha=gate(t,0.,.14,duration*.57,duration)
	var size=n*(.33+.67*swell(t,0.,duration*.56))
	stamp(atlas.glyphs[item.id].emblem,p,size,theta,alpha*opacity)
