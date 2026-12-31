extends "res://field/ritual.gd"
## The opaque pass keeps the brushwork, petals and props of the original
## illustrations intact under additive lightning. The background is never frozen.
func shapes(item,t):
	var id=item.id
	var kind=item.kind
	var p=item.main
	var foot=item.origin
	var c=item.color
	var at=item.peak
	var k=t/item.life
	var pulse=bell(t,0.,at)
	var ring=gate(t,0.,.18,at,at+.34)
	var a=gate(k,0.,.18,.58,1.)
	var land=rise(t,at,item.life)
	var fade=1.-land
	var aim=foot-Vector2(0,104)
	var back=Vector2(360,424)
	var dark=.22 if item.manual else .10
	if kind in ["execute","armageddon","deathhand","rewind","nightmare","fortune","inferno","singularity"]:
		draw_rect(Rect2(0,0,720,780),Color("111636",ring*(dark+.13)*alpha_gain))
	if kind not in ["inferno","armageddon","bigshow","roulette","solarflare","deathhand","lemonade","crush","dream","ultimate_breath","harmony","execute","singularity"]:
		emblem(item,aim,t,135.,minf(item.life,at+.56),.92)
	match kind:
		"inferno":
			var d=pow(ramp(t,.12,at),3.)
			var tip=foot+Vector2(0,-438.+436.*d+32.*bell(t,at,at+.19))
			var angle=(1.-d)*-.17
			var alpha=gate(t,0.,.18,at+.18,at+.46)
			var blade_size=494.*(.72+.28*swell(t,0.,at*.85))
			var h=Vector2.from_angle(angle-PI*.5)
			part("zeke-ragnarok",0,tip+h*blade_size*.43,blade_size,alpha,angle)
			if t>=at:
				var u=ramp(t,at,at+.74)
				var n=272.+221.*rise(u,0.,.82)
				part("zeke-ragnarok",1,p-Vector2(0,58.*u),n,1.-u,u*.17)
				part("zeke-ragnarok",2,p,Vector2(799,554)*land,fade*.80,t*.34)
		"armageddon":
			var travel=pow(ramp(t,.04,at),2.68)
			var pos=p+Vector2(259,-574)*(1.-travel)
			var size=322.*swell(t,0.,.31)
			part("ash-armageddon",0,pos,size,gate(t,0.,.17,at-.02,at+.08),-.24)
			if t>=at:
				part("ash-armageddon",1,p-Vector2(0,52.*land),482.*(.42+.62*land),gate(t,at,at+.08,at+.28,item.life))
		"deathhand":
			var circle=gate(t,0.,.22,at+.21,item.life)
			var grow=swell(t,0.,.38)
			part("effects-deathhand",2,p,Vector2(339.,239.)*grow,circle,k*.27)
			if t<at:
				var claw=p-Vector2(0,86.*pulse)
				part("effects-deathhand",0,claw,(1.-ramp(t,.32,at)*.18)*352.*grow,circle,-.21*fade)
			else:
				part("effects-deathhand",1,p,287.+66.*land,fade)
				part("effects-deathhand",3,p-Vector2(0,39.*land),369.*land,a)
		"bigshow":
			var weight=pow(ramp(t,.04,at),2.37)
			var pos=p-Vector2(0,394.*(1.-weight)-18.*bell(t,at,at+.12))
			if t>=at:part("effects-bigshow",1,p,386.*land,1.-ramp(t,at+.19,item.life))
			part("effects-bigshow",0,pos-Vector2(0,56),273.*swell(t,0.,.36),ring,-.21+.21*weight)
		"roulette":
			var ready=item.cue.get("chaos",false)
			var spin=PI*3.*rise(t,0.,at+.12)
			var alpha=gate(t,0.,.16,at+.17,item.life)
			var size=245.*swell(t,0.,at)
			part("effects-joker-sun",0,p,size,alpha,-.21*cos(spin))
			for j in 5:
				var dir=axis(j*TAU/5.-PI*.5+spin)
				var spot=p+dir*(135.+land*111.)*rise(t,0.,.36)
				part("effects-chaos-sun",2,spot,89.,alpha,spin+j*.72)
			var col=Library.JOKER.get(field.s.jokerColor,A.GOLD)
			part("effects-chaos-sun",4 if ready else 0,p,310.*swell(t,0.,.47),a,spin,col)
		"solarflare":
			var size=256.+item.cue.get("sunlight",0)*16.
			var center=back-Vector2(0,82.*pulse)
			part("effects-joker-sun",1,center,size*swell(t,0.,.4),a,PI*.23*k)
			part("effects-chaos-sun",6,center,size*1.27*rise(t,0.,.34),a,PI*.38*k)
		"crush":
			emblem(item,aim,t,129.,.86)
			for j in 3:
				var shift=.04+j*.14
				var dir=axis(-PI*.5+(j-1)*1.21)
				var pos=p+dir*(74.+109.*rise(t,shift,shift+.48))
				part("effects-behemoth",1,pos,138.*swell(t,shift,shift+.39),gate(t,shift,shift+.11,shift+.22,shift+.76),dir.angle()+PI*.5)
		"miracle_eclose":
			for entry in item.targets:
				var ally=field.actors.poses.get(entry.uid)
				if not ally or ally.id!="miracle_larva":continue
				var dark_form=ally.hero.get("form")=="abyss_wing"
				part("effects-eclose",3,ally.cell,171.*rise(t,0.,at),a,clock*1.6)
				part("effects-eclose",1 if dark_form else 0,ally.cell-Vector2(0,36.+48.*land),182.*land,a)
		"lemonade":
			for j in 4:
				var dir=axis(k*TAU+j*PI*.5)
				var pos=p+Vector2(dir.x*171.,dir.y*61.)-Vector2(0,104.)
				part("effects-companion-twilight",4,pos,77.*swell(t,.0,at),a)
			emblem(item,p-Vector2(0,68),t,242.,1.1)
		"ultimate_breath":
			part("gold-breath",0,aim,131.*swell(t,0.,.48),a,k*PI*.62)
			part("gold-breath",4,foot,Vector2(191,105)*rise(t,0.,.36),a)
		"harmony":dessert(item,t)
		"echo","dream":
			if kind=="dream":
				var pos=back-Vector2(0,61)
				var n=263.*swell(t,0.,.41)
				stamp(atlas.sheet_cache[id],pos-Vector2(0,10*sin(t*7.)),n,.0,gate(t,0.,.21,1.35,item.life)*.88)
				emblem(item,pos-Vector2(0,154),t,121.,1.38)
		"singularity":
			var focus_point=p
			var q=rise(t,.1,at)
			var pos=back.lerp(focus_point,q)
			var width=413.*gate(t,0.,.4,at-.05,at+.29)+96.
			part("orbit-sea",0,pos,Vector2(width,width*.84),ring*.72,t*.90)
			part("orbit-sea",1,pos,Vector2(width*1.52,width*.80),a,-.24)
		"execute","flurry":
			var number=0
			for entry in item.targets:
				if number>=8:break
				var pos=focus(entry)
				var ty=entry.at
				var arrived=bell(t,ty-.095,ty+.30)
				if arrived>.015:
					var val=(-1. if number%2 else 1.)
					if kind=="execute":
						part("luna-blade",1 if number%2 else 2,pos,199.,arrived,val*.28)
					var n=pos+Vector2(-68.*val,0)
					stamp(atlas.sheet_cache[id],n,129.,val*.11,arrived*.60,Color(c.lightened(.45),1.))
				number+=1
		"dividend":
			var tax=item.cue.get("tax",0)
			if tax and t>=.79 and t<1.26:
				A.draw_label(self,"+%d G"%tax,back-Vector2(0,43.+rise(t,.78,1.22)*49.),36,A.GOLD,820,"body",1,5)

func dessert(item,t):
	var p=Vector2(360,399)
	var k=t/item.life
	var display=gate(t,0.,.32,.93,item.life)
	var anchor=p+Vector2(0,51.)
	stamp(atlas.symbols.stand,anchor,237.*swell(t,0.,.4),0.,display)
	var pts=[Vector2(0,-73),Vector2(-31,-30),Vector2(31,-30),Vector2(-56,30),Vector2(0,30),Vector2(56,30)]
	for i in pts.size():
		var start=.12+i*.06
		var q=rise(t,start,start+.34)
		var spot=anchor+pts[i]
		var from=Vector2(360+sin(i*7)*215.,112.-11.*i)
		spot=from.lerp(spot,q)-Vector2(0,bell(q)*49.)
		var r=56.*swell(t,start,start+.18)
		stamp(atlas.symbols[Library.SWEETS[i]],spot,r,(1.-q)*TAU,display)
	for i in item.targets.size():
		var target=item.targets[i]
		var q=ramp(t,.64+.09*(i%3),1.24+.075*(i%3))
		if q<=0 or q>=1:continue
		var pos=p.lerp(target.to,q)-Vector2(0,130.*bell(q))
		stamp(atlas.symbols[Library.SWEETS[(i+1)%6]],pos,57.*(.65+.42*bell(q)),q*TAU,bell(q))
	if k>.51:
		for i in range(6):
			var q=(t-.8)/.87
			stamp(atlas.symbols["stardust"],p+axis(i*TAU/6.)*q*278.,134.,i*PI*.61,bell(q))
