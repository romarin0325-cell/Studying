extends "res://ui/home.gd"
var hp=1.
var trail_hp=1.
var repeat_stage=-1
var combo_at=0.
var prev_combo=-1
var graze_stamp=-3.
var prev_graze=0

func brush_meter(g,x,y,compact=false):
	if prev_graze!=g.graze:
		prev_graze=g.graze
		graze_stamp=now
	var hit=maxf(0.,1.-(now-graze_stamp)*2.7) if g.graze and ar.prefs.effects else 0.
	var z=.84 if compact else 1.
	var ink=BLUE.lerp(MINT,hit)
	txt("스침   %d"%g.graze,x,y,13 if compact else 15,ink,750,112,L,compact)
	if hit>0:
		var pt=Vector2(x+z*95,y-4*(1.-hit))
		glint(pt,(12*hit+3)*z,alpha(MINT,hit))
		bar(pt-Vector2(19*z,0),pt+Vector2(18*z,0),alpha(MILK,hit*.68),1.)

# Select the band once as the cue enters. It stays fixed as the player dodges.
# A short look ahead avoids a drag landing behind the incoming text.
func banner_ratio(style,player_y,aim_y,height):
	var classic=.36 if style=="bloom" else (.46 if style=="enemy" else .428)
	var low=height*.702
	var high=maxf(197.,height*.266)
	# Leave both the portrait and a clear circle around the core. A short
	# viewport allows less prediction before the two protected bands overlap.
	var clearance=minf(157.,height*.2)
	var reach=clampf(low-high-2.*clearance,0.,132.)
	var direct_y=clampf(aim_y,player_y-reach,player_y+reach)
	var lo=minf(player_y,direct_y)
	var hi=maxf(player_y,direct_y)
	var preferred=height*classic
	if maxf(lo-preferred,preferred-hi)>=clearance:return classic
	if low-hi>=clearance:return low/height
	return high/height

func note(k,title,copy,duration,style):
	banner={"top":k,"title":title,"copy":copy,"start":now,"duration":duration,"style":style}
	var g=app.game
	if g:banner.rail=banner_ratio(style,g.player.y,g.player.targetY,g.height)
	if style=="spell":
		trail_hp=1.
		hp=1.
	if style=="stage":cues.clear()
	
func cue(s,c):
	cues.append([s,c,now])

func shot_label(g,x,y,w,compact=false):
	var h=app.bomb_info()
	var c=tint
	var meter=g.traitMeter(g)
	txt("P%d"%g.power,x,y,23,GOLD,900,45,L,true)
	var sw=minf(29,(w-54.)/5.)
	# The orange counterattack can pass directly under the five power segments.
	if compact and g.kit==2 and ar.prefs.effects:
		for ring in g.fx.rings:
			if ring.style!="counter":continue
			var p=Vector2(x+42,y-6)
			var edge=sw*5.
			var shade=alpha(DEEP,.86*smoothstep(0.,.12,ring.life))
			poly([p+Vector2(2,-2),p+Vector2(edge+3,-2),p+Vector2(edge-2,13),p+Vector2(-3,13)],shade)
			break
	for i in 5:
		var a=Vector2(x+42+i*sw,y-6)
		var color=c if g.power>i else Color("384663")
		poly([a+Vector2(4,0),a+Vector2(sw,0),a+Vector2(sw-4,11),a+Vector2(0,11)],color)
	if g.power<5:
		fill(Rect2(x+42,y+10,(sw*5-3),3),Color("2c3955"))
		fill(Rect2(x+42,y+10,(sw*5-3)*g.powerPoints/g.powerRequirement,3),GOLD)
	txt(g.hero.weapons[g.weaponIndex].name,x,y+29,15,MILK,700,w,L,true)
	if g.player.barrier:txt("보호막",x+w-70,y+29,13,MINT,700,70,R,true)
	if not compact:
		txt(g.hero.get("trait").name,x,y+63,14,BLUE,600)
		if meter:
			var dx=(w-10)/meter.max
			for i in meter.max:fill(Rect2(x+i*dx,y+80,dx-3,5),GOLD if meter.value>i else LINE)
	elif meter:
		for i in meter.max:gem(Vector2(x+5+i*11,y-21),4,4,GOLD if meter.value>i else SMOKE)

func health(g,at,w):
	var r=clampf((w-4.)/max(1,g.maxLife)*.37,5.,10.)
	for i in int(g.maxLife):
		symbol("heart",at+Vector2(i*r*2.48,0),r,ROSE if i<g.player.lives else LINE)

func boss_hud(g):
	var b=g.boss
	var idx=max(0,g.bossPattern)
	var spell=g.stageSpells[idx]
	var t=maxf(0,spell.get("time",40.)-(b.cardTime if b.get("started") else 0.))
	var left=field.position.x+14
	var w=field.size.x-28.
	var right=left+w
	var a=field.position.y
	if not wide:w-=86
	fill(Rect2(field.position.x,a,field.size.x,69),alpha(DEEP,.88))
	txt(g.stage.boss,left,a+17,17,MILK,800,w-98)
	for k in 3:
		gem(Vector2(left+w-95+k*15,a+17),5.6,7,GOLD if k>=idx else LINE)
	txt("%.1f"%t if t<10 else "%02d"%roundi(t),left+w-47,a+16,24,ROSE if t<=8 else GOLD,900,47,R)
	var hp_ratio=clampf(b.hp/maxf(1,b.maxHp),0,1)
	if not g.spell:hp_ratio=0
	trail_hp=move_toward(trail_hp,hp_ratio,.009)
	fill(Rect2(left,a+33,w,7),LINE)
	fill(Rect2(left,a+33,trail_hp*w,7),MILK)
	fill(Rect2(left,a+33,hp_ratio*w,7),ROSE)
	txt("페이즈 %d    %s"%[idx+1,spell.name],left,a+54,14,MILK,700,w*.65)
	if b.get("spellFailed") or t<=0:
		txt("퍼펙트 실패",left+w*.63,a+54,12,SMOKE,600,w*.37,R)
	else:
		txt("퍼펙트  +"+number(g.spellBonus(g.stageIndex,t)),left+w*.63,a+54,13,GOLD,700,w*.37,R)
	if not wide and g.challenge:roundkey("run_items",Vector2(right-19,a+83),"relic",17)
	
func rehearsal(g):
	var left=field.position.x
	var top=field.position.y
	var w=field.size.x
	var mid=field.get_center().x
	var step=g.drill
	var c=[MINT,GOLD,LILAC,MINT][step]
	var headline=["빛나는 원 안으로 이동하세요","적탄 사이를 빠져나가세요","필살기를 사용해 보세요","조작 연습 완료!"][step]
	var detail=["화면을 드래그해 움직여요." if OS.has_feature("mobile") else "방향키·WASD·드래그로 움직여요.","가운데 빨간 코어에 닿지 않으면 피격되지 않아요.","오른쪽 아래 필살기 버튼을 누르세요." if OS.has_feature("mobile") else "Space 키나 필살기 버튼을 누르세요.","더 연습하거나 준비되면 연습을 종료하세요."][step]
	if wide:
		stars_side(g)
		var edge=left*.12
		var side=left-edge*2
		logo(edge,48,minf(1.,side/214.))
		rule(edge,91,side,LINE)
		txt("조작 연습",edge,148,30,MILK,900,side)
		for i in 3:
			var y=224+74*i
			disk(Vector2(edge+15,y),15,MINT if i<step else INK,c if i==step else LINE)
			if i<step:symbol("check",Vector2(edge+15,y),10,INK)
			else:txt(str(i+1),edge,y,16,c if i==step else BLUE,800,30,C)
			txt(["이동","회피","필살기"][i],edge+53,y,18,MILK if i==step else BLUE,700,side-55)
		rule(edge,418,side,LINE)
		txt("피격    %d"%g.stats.deaths,edge,463,18,ROSE,700)
		txt("스침    %d"%g.graze,edge,506,18,MINT,700)
		body("WASD · 방향키로 이동, Shift를 누르면 정밀 이동해요.",edge,594,side,16,BLUE,500)
		roundkey("pause",Vector2(W-edge-21,48),"pause",20)
		roundkey("sound",Vector2(W-edge-73,48),"sound" if ar.prefs.sound else "mute",20)
		var x=field.end.x+edge
		rule(x,91,side,LINE)
		picture(lib.actor(g.heroIndex),Vector2(x+side*.5,227),219)
		txt(g.hero.name,x,369,23,MILK,900,side,C)
		txt(g.hero.weapons[g.weaponIndex].name,x,405,16,c,700,side,C)
		bloom_button(g,Vector2(x+side*.5,558),47)
		keycap("drill_out",Rect2(x,H-113,side,54),"연습 종료",1 if step==3 else 0)
	else:
		roundkey("pause",Vector2(field.end.x-29,top+29),"pause",19)
		keycap("drill_out",Rect2(left+14,top+11,98,38),"연습 종료",1 if step==3 else 0,14)
		txt("피격  %d    ·    스침  %d"%[g.stats.deaths,g.graze],left+15,field.end.y-48,15,MILK,700,210,L,true)
		bloom_button(g,Vector2(field.end.x-64,field.end.y-64),44)
	var start=top+(26. if wide else 66.)
	var box=Rect2(left+14,start,w-28,122)
	border(box,alpha(DEEP,.936),alpha(c,.65),9)
	txt("F L I G H T    S C H O O L     ·     %02d  /  03"%mini(3,step+1),left,start+23,13,c,-700,w,C)
	txt(headline,left+22,start+55,23,MILK,800,w-44,C)
	txt(detail,left+32,start+91,15,BLUE,500,w-64,C)
	for i in 3:fill(Rect2(mid-61+42*i,start+119,38,3),c if i<=step else LINE)
	if step<2:
		var scale2=w/450.
		var at=field.position+g.mark*scale2
		var here=field.position+Vector2(g.player.x,g.player.y)*scale2
		var v=here.direction_to(at)
		var r=(29.+sin(now*5)*2)*scale2
		halo(at,r*1.4,alpha(MINT,.29))
		for j in 4:
			var angle=PI*.5*j+now
			draw_arc(at,r,angle,angle+1.16,19,MINT,2.,true)
			glint(at+Vector2.from_angle(angle)*r,4,MILK)
		glint(at,8,MINT)
		if step==0 and here.distance_to(at)>80:
			var q=here+v*38
			draw_dashed_line(q,at-v*36,alpha(MINT,.64),2,7.)
			var spot=q.lerp(at-v*37,fposmod(now,1.))
			path([spot-v*7+v.orthogonal()*6,spot,spot-v*7-v.orthogonal()*6],MINT,2.4)
	elif step==2:
		var button=Vector2(field.end.x-64,field.end.y-64) if not wide else Vector2(field.end.x+left*.5,558)
		var k=fposmod(now*1.7,1.)
		disk(button,52+21*k,Color.TRANSPARENT,alpha(GOLD,(1.-k)*.9),2.6)
	if step==3 and g.elapsed>4. and not wide:txt("자유 연습",left,top+30,16,GOLD,800,w,C,true)
	direct()

func hud():
	var g=app.game
	if not g:return
	if app.rehearsing:
		rehearsal(g)
		return
	var right=field.end.x
	var left=field.position.x
	var top=field.position.y
	var floor_y=field.end.y
	var boss=g.boss and g.phase in ["warning","boss"]
	var mode=d.DIFFICULTIES[ar.MODES.find(g.mode)].name
	var stage=g.dungeon.name+"   ·   %d / 3"%(g.room+1)
	var cx=left+14
	var cy=top+(137 if not boss else 171)
	if prev_combo!=g.combo:prev_combo=g.combo;combo_at=now
	if wide:
		stars_side(g)
		var side=left
		var m=clampf(side*.115,22,70)
		var ww=side-2*m
		var x=right+m
		logo(m,52,minf(1.,ww/218.))
		rule(m,93,ww,LINE)
		txt("STAGE   %02d"%[g.stageIndex*3+g.room+1 if g.challenge else g.room+1],m,133,15,GOLD,-700)
		txt(g.stage.name,m,179,27,MILK,800,ww)
		txt(stage+"    /    "+mode,m,218,15,BLUE,600,ww)
		rule(m,256,ww,LINE)
		txt("Score",m,293,18,GOLD,-600)
		txt(number(g.score) if g.score>999999 else str(int(g.score)).pad_zeros(6),m,339,38,MILK,800,ww)
		health(g,Vector2(m+10,390),ww)
		brush_meter(g,m,431)
		rule(m,472,ww,LINE)
		cx=m;cy=522
		txt("최고 콤보    %d"%g.bestCombo,m,612,15,BLUE,600)
		txt("격파    %d"%g.kills,m,644,15,BLUE,600)
		if g.challenge:txt("챌린지    %d / 21"%(g.stageIndex*3+g.room+1),m,H-74,17,GOLD,700)
		else:txt("최고 기록    "+number(ar.raw.best.get(g.mode+"-"+str(app.start_id),0)),m,H-74,16,GOLD,600,ww)
		roundkey("pause",Vector2(W-m-21,51),"pause",20)
		roundkey("sound",Vector2(W-m-74,51),"sound" if ar.prefs.sound else "mute",20)
		roundkey("full",Vector2(W-m-127,51),"expand",20)
		rule(x,93,ww,LINE)
		var r=Rect2(x,124,ww,113)
		fill(r,alpha(INK,.76))
		crop(lib.flight_suit(g),Rect2(x,124,111,112),lib.flight_eyes(g),.50)
		txt(g.hero.name,x+124,168,22,MILK,800,ww-128)
		txt(g.hero.en,x+124,198,13,tint,-600,ww-128)
		shot_label(g,x,287,ww)
		rule(x,409,ww,LINE)
		txt("유물    %d"%g.artifacts.size(),x,441,16,BLUE,600)
		txt("자세히   〉",x,441,14,GOLD,600,ww,R)
		target("run_items",Rect2(x,413,ww,132))
		var st=min(47.,ww/5.)
		for i in g.artifacts.size():picture(lib.relic(g.artifacts[i]),Vector2(x+st*(.5+i%5),482+st*(i/5)),st*.9)
		rule(x,573,ww,LINE)
		txt("이동      왼쪽 스틱   /   방향 패드" if app.pad.active else "이동      WASD   /   방향키",x,H-87,14,BLUE,600,ww)
		txt("정밀      LB · RB      일시정지      Start" if app.pad.active else "정밀      Shift             일시정지      Esc",x,H-55,14,BLUE,600,ww)
		bloom_button(g,Vector2(x+ww*.5,634),43)
	else:
		var y=top+(91 if boss else 47)
		picture(app.flare,Vector2(left+44,y+24),287,alpha(DEEP,.78))
		if not boss:txt(stage,left+15,top+19,15,MILK,800,field.size.x-128,L,true)
		txt(number(g.score) if g.score>999999 else str(int(g.score)).pad_zeros(6),left+14,y,26,MILK,900,156,L,true)
		health(g,Vector2(left+23,y+28),154)
		brush_meter(g,left+14,y+52,true)
		shot_label(g,left+15,floor_y-55,194,true)
		bloom_button(g,Vector2(right-64,floor_y-64),44)
	if boss:boss_hud(g)
	if not wide:
		roundkey("pause",Vector2(right-29,top+27),"pause",19)
		roundkey("sound",Vector2(right-75,top+27),"sound" if ar.prefs.sound else "mute",18)
		if g.challenge and not boss:roundkey("run_items",Vector2(right-120,top+27),"relic",18)
	if g.combo>1:
		var a=clampf((now-combo_at)*6.,0,1)
		if not wide:picture(app.flare,Vector2(cx+44,cy+14),158,alpha(DEEP,.62))
		var w=144. if wide else 108.
		txt(str(int(g.combo))+" 콤보",cx,cy,(31 if wide else 21)+3*(1-a),GOLD,900,w,L,true)
		txt("점수  × %d"%g.multiplier,cx,cy+27,14,MILK,700,w,L,true)
		fill(Rect2(cx,cy+43,w,3),LINE)
		fill(Rect2(cx,cy+43,w*clampf(g.comboTime/g.comboDuration,0,1),3),GOLD)
	if g.phase=="wave" and g.scriptClock>=g.stage.duration and g.enemies.any(func(e):return e.get("elite") or e.get("miniboss")):
		txt("남은 엘리트를 격파하세요",left,top+94,14,LEMON,700,field.size.x,C,true)
	if boss and g.boss.card>=0:
		var x1=marker_x(g)
		var c=Color(g.stage.color)
		poly([Vector2(x1-11,floor_y-1),Vector2(x1+11,floor_y-1),Vector2(x1,floor_y-18)],DEEP)
		poly([Vector2(x1-8,floor_y-2),Vector2(x1+8,floor_y-2),Vector2(x1,floor_y-15)],c.lerp(MILK,.26))
		gem(Vector2(x1,floor_y-7),2.4,3.3,MILK)
	direct()
	
func marker_x(g):
	return field.position.x+(g.boss.x+225.-app.lens.position.x)*field.size.x/450.
	
func stars_side(g):
	for side in [field.position.x,field.end.x]:
		bar(Vector2(side,0),Vector2(side,H),alpha(GOLD,.72),1.4)
		var offset=-6. if side<W*.5 else 6.
		bar(Vector2(side+offset,0),Vector2(side+offset,H),alpha(GOLD,.17))
		for y in [38,H-38]:glint(Vector2(side,y),7,GOLD)
	
func bloom_button(g,at,r):
	var enabled=g.phase in ["wave","warning","boss"] and g.bombTime<=0 and (g.bombs>0 or ("mask" in g.artifacts and g.player.lives>1 and g.maskUses<3))
	var c=tint if enabled else SMOKE
	halo(at,r*1.42,alpha(c,.34+.1*sin(now*2.7)))
	disk(at,r+3,alpha(DEEP,.95),c,1.2)
	disk(at,r-2,alpha(c,.18 if enabled else .07),alpha(c,.9),2.)
	if enabled:
		for i in 6:
			var t=now*1.2+TAU*i/6.
			draw_arc(at,r-7,t,t+.83,10,alpha(c,.5),1.,true)
	elif g.bombTime>0:draw_arc(at,r-5,-PI/2,TAU*(1.-g.bombTime/g.bombDuration)-PI/2+.01,60,GOLD,3,true)
	var crest=active_seal()
	var impulse=1.0+(.025*sin(now*3.1) if enabled and ar.prefs.effects else 0.)
	picture(crest,at-Vector2(0,8),r*.91*impulse,c.lerp(MILK,.14 if enabled else .0))
	txt("A  /  X" if app.pad.active else "SPACE" if wide else "필살기",at.x-r,at.y+19,12,c,800,r*2,C)
	var b=at+Vector2(r*.72,r*.73)
	disk(b,14,GOLD,INK,1.6)
	txt(str(int(g.bombs)),b.x-12,b.y,17,INK,900,24,C)
	if wide:txt(app.bomb_info()[0],at.x-93,at.y+66,17,MILK,700,186,C)
	else:txt(app.bomb_info()[0],at.x-74,at.y-r-19,14,MILK,800,140,C,true)
	target("bomb",Rect2(at-Vector2.ONE*(r+8),Vector2.ONE*(r*2+16)))

## Stage directions are composed within the actual playfield, including ultrawide and notch layouts.
func facets(points,cols):
	draw_polygon(PackedVector2Array(points),PackedColorArray(cols))

func wipe(y,half,lean,base,rim,opacity):
	var l=field.position.x
	var w=field.size.x
	var a=Vector2(l,y-half+lean)
	var b=Vector2(l+w,y-half-lean)
	var c=Vector2(l+w,y+half-lean)
	var d0=Vector2(l,y+half+lean)
	facets([a,b,c,d0],[alpha(base,.9*opacity),alpha(DEEP,.985*opacity),alpha(base,.96*opacity),alpha(DEEP,.94*opacity)])
	bar(a,b,alpha(rim,opacity),1.7)
	bar(c,d0,alpha(rim,opacity),1.2)

func kinetic_portrait(b,y,s,t,a,u,off):
	var own=b.style=="bloom"
	var g=app.game
	var q=field.position.x
	var w=field.size.x
	var z=w/450.
	var accent=tint if own else Color(g.stage.color).lerp(MILK,.18)
	var rim=accent.lerp(Color.WHITE,.42)
	var center=Vector2(q+w*.5,y)
	var fast=ar.prefs.effects
	var exit_shift=pow(off,2.)
	var lean=(9. if own else -6.)*z
	var h=(60+6*(1.-u))*z
	var shade=DEEP.lerp(accent,.21)
	var tex=lib.flight_suit(g) if own else lib.get_tex("bosses",g.stageIndex)
	var eyes=lib.flight_eyes(g) if own else lib.eyes(g.stageIndex,true)
	var energy=1.-clampf(s*2.9,0.,1.) if fast else 0.
	if fast:halo(center,w*.86,alpha(accent,.31*a))
	wipe(y,h,lean,shade,rim,a)
	var pt=Vector2(q,y)
	var mid=pt+Vector2(102*z,lean*.5)
	if fast:
		for i in 20:
			var k=fposmod(i*.306+s*(.55+.078*(i%9)),1.)
			var x=q+k*w
			var pos=Vector2(x,y+sin(i*31.141)*h*.9+lean*(1.-2.*k))
			var len=maxf(0.,minf(k*w,19.+float(i%5)*13.))
			bar(pos-Vector2(len,-len*2.*lean/w),pos,alpha(accent,a*(.085+.14*(i%4)/3.)),1.+float(i%2))
	var bl=pt+Vector2(0,h+lean)
	var tl=pt+Vector2(0,-h+lean)
	var tr=pt+Vector2(222*z,-h+lean*.013)
	var br=pt+Vector2(177*z,h+lean*.215)
	facets([tl,tr,br,bl],[alpha(accent,.33*a),alpha(accent,.9*a),alpha(accent,.19*a),alpha(rim,.57*a)])
	var pts=PackedVector2Array([tl,tr,br,bl])
	var uv=PackedVector2Array()
	var move=(42*(1.-u)-8.*t+22.*off if fast else 0.)*z
	var width=(454 if not own else (352 if g.heroIndex==7 else 379))*z*(1.+.094*energy-.047*t)
	# Move the framing window, never scale X and Y independently.
	var anchor=eyes-Vector2((1 if own else -1)*move,0)/width
	var min_v=Vector2.ONE
	var max_v=-Vector2.ONE
	for p2 in pts:
		var v=(p2-mid)/width
		min_v=min_v.min(v);max_v=max_v.max(v)
	anchor=anchor.clamp(-min_v,Vector2.ONE-max_v)
	for p2 in pts:uv.append(anchor+(p2-mid)/width)
	# Keep original paint values on the face. Carry the accent on the moving edge.
	draw_polygon(pts,PackedColorArray([Color(1.,1.,1.,a)]),uv,tex)
	if energy>0.:
		var pulse=energy*energy
		var gild=Color("ffda8a").lerp(rim,1.-pulse)
		var offset=Vector2(z*(7.+16.*pulse),0.)
		facets([tr,br,br+offset,tr+offset],[alpha(gild,a*.77*energy),alpha(gild,a*.16*energy),alpha(gild,0.),alpha(gild,0.)])
		bar(tl,tr,alpha(gild,a*energy),2.3*z)
		bar(bl,br,alpha(gild,a*energy),1.75*z)
	bar(tr,br,alpha(MILK,a),2.7)
	bar(tr+Vector2(4,0),br+Vector2(4,0),alpha(accent,a*.72))
	if fast:
		var flare=tr.lerp(br,fposmod(s*1.8,1.))
		halo(flare,38+14*energy,alpha(rim,a*.96))
		glint(flare,11+6*energy,alpha(MILK,a))
	var x=q+(210+26*(1.-u)+34*exit_shift)*z
	var span=225*z
	var base_y=y-.32*lean
	var head=("필살기" if own else b.top)
	for side in [-1,1]:
		var corner=Vector2(x+span*.5+side*78*z,base_y-32*z)
		if own:
			picture(active_seal(),corner,18*z,alpha(accent,a))
		else:gem(corner,3*z,4*z,alpha(accent,a))
		bar(corner+Vector2(side*(11 if own else 5),0),corner+Vector2(side*21,0),alpha(accent,.68*a))
	txt(head,x,base_y-32*z,13*z,alpha(rim,a),800 if own else -700,span,C)
	txt(b.title,x,base_y-2*z,30*z,alpha(MILK,a),900,span,C)
	txt(b.copy,x,base_y+31*z,(16 if own else 14)*z,alpha(rim if own else BLUE.lerp(MILK,.58),a),700 if own else 600,span,C)
	for j in [-1,1]:
		var k=u if j<0 else minf(1.,s*4.)
		var start=Vector2(q+w*(1.-k if j>0 else 0.),y+j*(h+5.)+lean*(2.*k-1. if j>0 else 1.))
		var end=start+Vector2(k*w,-2.*lean*k)
		bar(start,end,alpha(accent,.73*a),1.2)
		if fast:glint(end if j<0 else start,7.7,alpha(MILK,a))

func warning_banner(b,y,s,t,a,u,off):
	var x=field.position.x
	var w=field.size.x
	var z=w/450.
	var mid=Vector2(x+w*.5,y)
	var alert=b.top=="WARNING"
	var pat=Color("ff7c61") if alert else Color("ffb15e")
	var ink=Color("471d32") if alert else Color("3c2431")
	var half=(59 if alert else 52)*z
	var velocity=s if ar.prefs.effects else 0.
	halo(mid,240*z,alpha(pat,.28*a))
	wipe(y,half,0.,ink,pat,a)
	for side in [-1,1]:
		var baseline=y+side*(half+5)
		fill(Rect2(x,baseline-2,w,4),alpha(DEEP,a*.76))
		for i in 24:
			var k=fposmod(float(i)/24.+velocity*side*.098,1.)
			var px=x+k*(w-13)
			var p2=Vector2(px,baseline)
			poly([p2+Vector2(0,2.4),p2+Vector2(5,-2.4),p2+Vector2(13,-2.4),p2+Vector2(8,2.4)],alpha(pat,a*.88))
		for j in 3:
			var amount=.26+.65*posmod(j+int(velocity*7.),3)/2.
			var tip=mid+Vector2(side*(w*.5-(26.+j*10.)*z),0)
			path([tip+Vector2(side*8*z,-12*z),tip,tip+Vector2(side*8*z,12*z)],alpha(pat,a*amount),2.7*z)
	var sx=x+(1.-u)*27*z
	txt("W A R N I N G" if alert else "S E N T I N E L",sx,y-31*z,15*z,alpha(pat.lerp(MILK,.52),a),-800,w,C)
	txt(b.title,x+off*37,y+.5*z,28*z,alpha(MILK,a),900,w,C)
	txt(b.copy,x+51*z,y+32*z,15*z,alpha(Color("ffe2d1"),a),500,w-102*z,C)

func title_banner(b,y,s,t,a,u,off):
	var x=field.position.x
	var w=field.size.x
	var z=w/450.
	var at=Vector2(x+w*.5,y)
	var intro=b.style=="stage"
	var has_line=not str(b.copy).is_empty()
	var color=Color(app.game.stage.color).lerp(LEMON,.5) if intro else GOLD
	var k=clampf((1.-t)*5.,0.,1.)
	var h=(67 if has_line else 49)*z
	var velocity=s if ar.prefs.effects else 0.
	halo(at,280*z,alpha(DEEP,.94*a))
	var pt=at-Vector2(0,h)
	var ends=at+Vector2(0,h)
	var dx=Vector2(.5*w,0)
	facets([pt-dx,pt+dx,ends+dx,ends-dx],[alpha(DEEP,a*.45),alpha(INK,a*.79),alpha(DEEP,a*.53),alpha(INK,a*.79)])
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			var line=at+Vector2(0,h*sign_y)
			var dist=dx*sign_x*u*(.65+.35*k)
			bar(line,line+dist,alpha(color,a*.78),1.25)
			bar(line+dist*.22+Vector2(0,4*sign_y),line+dist*.75+Vector2(0,4*sign_y),alpha(color,a*.41))
		var edge=at+Vector2(sign_x*(w*.38-12*t),0)
		var n=9*z
		glint(edge,n,alpha(color,a))
		for i in [1,2]:gem(edge+Vector2(sign_x*(13+8*i),0),1.5*z,3*z,alpha(color,a*.82))
	if intro:
		for i in 4:
			var rot=velocity*.32+i*PI*.5
			var r=(90+14*(1.-u))*z
			draw_arc(at,r,rot-.54,rot+.54,29,alpha(color,.27*a),1.,true)
			gem(at+Vector2.from_angle(rot)*r,2.6,4.4,alpha(color,.53*a))
		for j in [-1,1]:
			var center=at+Vector2(0,h*j)
			gem(center,17*z,8*z,alpha(INK,a))
			glint(center,10*z,alpha(color,a))
	var sw=w*.716
	var center_x=at.x-sw*.5
	txt(b.top,center_x,y-(37 if has_line else 22)*z,16*z,alpha(color,a),-700,sw,C)
	txt(b.title,center_x,y+((0 if has_line else 11)+14*(1.-u)-11*off)*z,33*z,alpha(MILK,a),900,sw,C)
	if has_line:txt(b.copy,center_x,y+(38+18*(1.-u))*z,16*z,alpha(Color("e0ecff"),a),600,sw,C)

func phase_clear(b,y,t):
	var k=1.-pow(1.-clampf(t*10.,0.,1.),3.)
	var scale2=zoom*field.size.x/450.*(1.+.7*(1.-k))
	var base=Vector2(field.get_center().x,y-16.*(1.-pow(1.-t,3.)))
	var a=minf(1.,minf(t*14.,(1.-t)*3.))
	draw_set_transform_matrix(Transform2D(Vector2(scale2,0.),Vector2(-.14*scale2,scale2),safe.position+base*zoom))
	var rows=[[b.top,0.,22 if b.title else 28,MILK]]
	if b.title:rows+=[[b.title,44.,44,Color("ffdc3d")],[b.copy,74.,24,MILK]]
	for r in rows:
		draw_string_outline(face(900),Vector2(-225.,r[1]),r[0],C,450.,r[2],int(r[2]*.28),alpha(Color("17307f"),a))
	for r in rows:
		draw_string(face(900),Vector2(-225.,r[1]),r[0],C,450.,r[2],alpha(r[3],a))
	canvas()

func direct():
	while cues and now-cues[0][2]>1.5:cues.pop_front()
	for i in mini(3,cues.size()):
		var a=now-cues[-1-i][2]
		if banner and now-banner.start<banner.duration*.67 and cues[-1-i][0]!="피격":continue
		txt(cues[-1-i][0],field.position.x,field.position.y+221-i*23-15*a,17,alpha(cues[-1-i][1],min(1.,(1.5-a)*2.)),800,field.size.x,C,true)
	if not banner:return
	var b=banner
	var s=maxf(0.,now-b.start)
	if s>b.duration:banner={};return
	var t=s/b.duration
	var u=1.-pow(1-clamp(s/.228,0,1),3)
	var off=pow(max((t-.75)*4,0),3)
	var opacity=clampf(minf(s*9,(b.duration-s)*5.8),0.,1.)
	var y=field.position.y+field.size.y*b.get("rail",.428)
	if b.style in ["bloom","spell"]:
		kinetic_portrait(b,y,s,t,opacity,u,off)
	elif b.style=="phase_clear":phase_clear(b,y,t)
	elif b.style=="enemy":warning_banner(b,y,s,t,opacity,u,off)
	else:title_banner(b,y,s,t,opacity,u,off)
