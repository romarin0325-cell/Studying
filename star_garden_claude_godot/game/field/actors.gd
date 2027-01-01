extends Node2D
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const SHADER=preload("res://field/spirit.gdshader")
const Stance=preload("res://field/stance.gd")
const SPECS={"down":0,"up":1,"left":2,"right":3}
var arena
var atlas={}
var spirit=ShaderMaterial.new()
var busy={}
var pool=[]
var available=0
var shadow_pass
var poses={}
var enemies={}
var old_foes={}
var old_shots={}
var flights={}
var gathering=[]
var old_units={}
var recoil={}
var split={}
var sparks={}
var offsets={}
var focus_uid=-1
var colors={}
var ward={}
var deaths=[]
var shifts={}
var ghost={}
var hold_hp={}
var motion=true
var order=0
var old_forms={}
var moving={}
var entrances={}
var faces=PackedVector4Array()
var eyes={}
var royal=[]

func bind(field):
	arena=field
	# 같은 층에서는 아래쪽에 선 쪽이 앞에 보인다.
	y_sort_enabled=true
	faces.resize(B.CELLS)
	spirit.shader=SHADER
	motion=not field.app.reduced
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id in arena.s.deck:
		atlas["unit-"+id]=A.texture("unit-"+id)
		colors[id]=D.color(id)
		var pos=B.H[id].art.frame
		eyes[id]=Vector2(pos.x-256.,pos.y+27.-480.)/512.
	for id in ["creatures","bosses","bosses-expansion"]:
		atlas[id]=A.texture(id)
	if "miracle_larva" in arena.s.deck:
		for key in ["miracle_cocoon","miracle_wing","abyss_wing"]:atlas["unit-"+key]=A.texture("unit-"+key)
	if "time_magician" in arena.s.deck:atlas["unit-trauma"]=A.texture("unit-trauma")
	for i in 34:_new_sprite()

func _new_sprite():
	var node=Sprite2D.new()
	node.centered=false
	node.visible=false
	node.material=spirit
	node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(node)
	pool.append(node)
	return node

func before_tick():
	old_foes.clear()
	old_shots.clear()
	old_units.clear()
	for e in arena.s.enemies:
		old_foes[e.uid]=e.progress
	for v in arena.s.shots:
		old_shots[v.uid]=v.get("life",0.)
	for uid in flights.keys():
		if not old_shots.has(uid):flights.erase(uid)
	for i in B.CELLS:
		var a=arena.s.board[i]
		if a:
			old_units[a.uid]=i

func record_hit(uid,amount=1.):
	recoil[uid]=[arena.clock,amount]

func record_death(uid):
	if enemies.has(uid):deaths.append([arena.clock,enemies[uid].duplicate()])

func animate_move(u,from_,to):
	if u and motion:
		moving[u.uid]=[arena.clock,D.cell(from_)-D.cell(to)]

func land(u):
	if not u:return
	moving.erase(u.uid)
	entrances[u.uid]=arena.clock-.30

func show_foe(e,until,progress):
	ghost[e.uid]=[until,e.duplicate(true),progress]

func get_body(uid):
	return poses.get(uid)

func _sprite(uid,tex,frame,p,width,foot,angle,sc,flip,z,alpha=1.):
	var node:Sprite2D
	if busy.has(uid):node=busy[uid]
	else:
		node=pool.pop_back() if pool else _new_sprite_from_pool()
		busy[uid]=node
		node.visible=true
	var info=B.textures[tex]
	var dimensions=info.grid
	if node.texture!=atlas[tex]:
		node.texture=atlas[tex]
		node.hframes=dimensions[0]
		node.vframes=dimensions[1]
		node.set_instance_shader_parameter("frame_grid",Vector2(node.hframes,node.vframes))
	if frame!=node.frame or not node.has_meta("cell_key") or node.get_meta("cell_key")!=tex:
		node.frame=frame
		node.set_meta("cell_key",tex)
		node.set_instance_shader_parameter("cell_index",Vector2(node.frame_coords))
	var pixels=node.texture.get_width()/float(node.hframes)
	# A padded frame keeps its original centre and authored foot line.
	var span=float(info.get("span",pixels))
	node.offset=Vector2(-.5*pixels,-.5*pixels+(.5-foot)*span)
	node.position=p
	node.flip_h=flip
	node.scale=sc*(width/span)
	node.rotation=angle
	node.z_index=z
	node.modulate.a=alpha
	node.set_meta("pass",order)
	# 적은 밝은 테두리로 서로 떼어 놓고, 낮에는 동료에게 남색 테두리를 둘러 밝은 칸과 떼어 놓는다.
	var edge=(.92 if arena.app.bright else .58) if not tex.begins_with("unit-") else -.62 if arena.app.bright else 0.
	if node.get_meta("edge",0.)!=edge:
		node.set_meta("edge",edge)
		node.set_instance_shader_parameter("sticker",edge)
	return node

func _new_sprite_from_pool():
	_new_sprite()
	return pool.pop_back()

func _shine(node,color,state,heat=0.):
	if not node.has_meta("hue") or node.get_meta("hue")!=color:
		node.set_meta("hue",color)
		node.set_instance_shader_parameter("accent",color)
	var prior=node.get_meta("color_state",Vector4(-3,-3,-3,-3))
	if prior!=state:
		node.set_instance_shader_parameter("state",state)
		node.set_meta("color_state",state)
	if node.get_meta("heat",-1.)!=heat:
		node.set_instance_shader_parameter("mark",heat)
		node.set_meta("heat",heat)

# Hold the release point. Subsequent movement, merging or even removal
# of the original caster must not drag an in-flight projectile with it.
func release_from(uid,origin,fallback):
	if poses.has(uid):
		var item=poses[uid]
		if item.cell.distance_squared_to(origin)<2.:return item.hand
	return fallback

func launch_cue(e):
	var fallback=D.unit_point(e.from)-Vector2(0,18)
	if e.index<0 or e.index>=B.CELLS:return fallback
	var actor=arena.s.board[e.index]
	if not actor or actor.hero!=e.hero:return fallback
	return release_from(actor.uid,D.unit_point(e.origin),fallback)

func stage_flights():
	for shot in arena.s.shots:
		if flights.has(shot.uid):continue
		var at=D.unit_point(shot.from)-Vector2(0,20)
		var centre=D.unit_point(shot.origin)
		var from_actor=not shot.get("reflected",false)
		if from_actor and shot.total-shot.life<=B.STEP+.0001:
			at=release_from(shot.source,centre,at)
		flights[shot.uid]=Vector3(at.x,at.y,Stance.flight(shot.total))

func launch_point(shot,fallback):
	if not flights.has(shot.uid):return fallback
	var path:Vector3=flights[shot.uid]
	return Vector2(path.x,path.y)

func shot_phase(shot,alpha):
	var previous=old_shots.get(shot.uid,minf(shot.total,shot.life+B.STEP))
	var life=lerpf(previous,shot.life,alpha)
	var duration=flights[shot.uid].z if flights.has(shot.uid) else shot.total
	return clampf((shot.total-life)/maxf(.001,duration),0.,1.)

func advance(t,alpha):
	order+=1
	stage_flights()
	gathering.clear()
	poses.clear()
	faces.fill(Vector4.ZERO)
	enemies.clear()
	royal.clear()
	var s=arena.s
	var b=arena.b
	for i in B.CELLS:
		var u=s.board[i]
		if not u:continue
		var uid=u.uid
		var id=u.hero
		if arena.drag_uid==uid:continue
		var cell=D.cell(i)
		var foot=cell+Vector2(0,30)
		var p=foot
		var pressed=arena.press==i
		var offset=Vector2.ZERO
		var idle=sin(t*2.81+uid*.84) if motion else 0.
		# Entrance follows the visual clock during coach holds and hit stop.
		var age=maxf(0.,s.time-u.born-(1.-alpha)*.05)
		if age<.29:
			if not entrances.has(uid):entrances[uid]=t-age
			age=maxf(age,t-entrances[uid])
		elif entrances.has(uid):entrances.erase(uid)
		var appear=clampf(age/.29,0.,1.) if motion else 1.
		var ease=1.-pow(1.-appear,3.)
		var squash=1.+.012*idle
		var angle=0.
		var is_charge=b.charging(u)
		var stun=(u.disabled>0. or u.get("cursed",false)) and not is_charge
		var scale_factor=1.
		if moving.has(uid):
			var action=moving[uid]
			var k=clampf((t-action[0])/.12,0.,1.)
			if k>=1.:moving.erase(uid)
			else:
				offset=action[1]*(1.-smoothstep(0.,1.,k))
				offset.y-=sin(k*PI)*12.
				angle=sin(k*PI)*.105*signf(-action[1].x)
		var body=arena.pose(u,i)
		var facing=u.get("facing","down")
		var form=b.unit_form(u)
		var wind=.0
		if motion:
			if not body and not stun and not is_charge and s.phase=="combat" and (u.windup>0. or u.pose>0.):
				var beat=Stance.cursor(u,alpha)
				var aim=Vector2.from_angle(u.get("aim",-PI*.5))
				var side=1 if uid%2 else -1
				var gesture=Stance.act(form if form else id,beat,aim,side)
				wind=Stance.charge(beat)
				offset+=Vector2(gesture.x,gesture.y)
				angle+=gesture.z
				squash+=gesture.w
			offset.y+=idle*1.55-(1.-ease)*27.-sin(appear*PI)*6.
		if pressed:offset.y-=8.
		var opacity=.73 if stun else 1.
		if body:
			offset+=body.get("offset",Vector2.ZERO)
			angle+=body.get("angle",0.)
			scale_factor*=body.get("size",1.)
			squash*=body.get("stretch",1.)
			opacity*=body.get("alpha",1.)
			facing=body.get("facing",facing)
			form=body.get("form",form)
		var sprite_id=form if form else id
		if old_forms.has(uid) and sprite_id!=old_forms[uid]:
			arena.form_change(p-Vector2(0,36),id)
		old_forms[uid]=sprite_id
		var selected=i==arena.selected
		var power=clampf((u.rank-1.)/5.,0.,1.)
		# A fixed footprint for every row. Adjacent allies must not resize
		# when someone moves, sells, merges or loses a unit to a boss.
		var height=float(A.region.figures[sprite_id][3])/A.region.side.get(sprite_id,512)
		var cap=86.
		var width=minf(131.,cap/maxf(.55,height))*(.65+.35*ease)*(1.06 if pressed else 1.)*scale_factor
		var node=_sprite(uid,"unit-"+sprite_id,SPECS.get(facing,0),p+offset,width,.9375,angle,Vector2(1./squash,squash),false,6+i/5,opacity)
		var shade=A.GOLD if selected or is_charge else colors[id]
		_shine(node,shade,Vector4(.18*(1.-ease),appear*1.4 if appear<1. else 0.,1. if selected or is_charge else power*.36,1. if stun else 0.),.44 if is_charge else .0)
		# Avoid bleaching the eyes of another actor when a ray crosses
		# its cell. Let go when the actor jumps away or changes rows.
		var gaze:Vector2=eyes[id] if not form else Vector2(0,-.467)
		if node.frame!=0:gaze.x=[0.,0.,-.061,.061][node.frame]
		var eye=p+offset+(gaze*Vector2(width/squash,width*squash)).rotated(angle)
		var travel=eye-cell+Vector2(0,21)
		var dim=1.-smoothstep(13.,36.,maxf(absf(travel.x),absf(travel.y)))
		var focus=cell-Vector2(0,21)+travel.clamp(Vector2(-13,-13),Vector2(13,13))
		faces[i]=Vector4(focus.x,focus.y,1./clampf(width*.283,16.,31.),.895*dim*opacity)
		var hand=Stance.socket(sprite_id,node.frame,width,p+offset,angle,squash)
		if wind>.01 and not arena.app.low:gathering.append([hand,colors[id],wind])
		poses[uid]={"hand":hand,"foot":foot+offset,"cell":cell,"id":id,"hero":u,"stun":stun,"index":i,"charge":is_charge,"focus":selected,"opacity":opacity,"scale":ease,"color":shade}
		if id=="red_dragon":
			# Facing, recoil, squash and the mouth use exactly the same sprite transform.
			var socket=Vector2([0.,0.,-.1,.1][node.frame]*width/squash,-.426*width*squash)
			poses[uid].mouth=p+offset+socket.rotated(angle)
	for e in s.enemies:
		if e.hp>0:
			foe(e,lerpf(old_foes.get(e.uid,e.progress),e.progress,alpha),t)
	for uid in ghost.keys():
		var g=ghost[uid]
		if t>=g[0]:
			ghost.erase(uid)
		elif not enemies.has(uid):
			foe(g[1],g[2],t)
	for i in range(deaths.size()-1,-1,-1):
		var entry=deaths[i]
		var duration=.41 if entry[1].boss else .235
		var k=(t-entry[0])/duration
		if k>=1.:
			deaths.remove_at(i)
			continue
		var old=entry[1]
		var sc=Vector2(1.-k*k,.96+k*.07)
		var offset=Vector2(-7.*k,-22.*k)*(1. if motion else 0.)
		var n=_sprite(-old.uid,old.tex,old.frame,old.foot+offset,old.width,old.anchor,k*.17 if motion else 0.,sc,old.flip,13,1.-k)
		_shine(n,old.color,Vector4(.66-k*.55,1.4*k,0.,0.))
	for uid in busy.keys():
		var n=busy[uid]
		if n.get_meta("pass",0)==order:continue
		n.visible=false
		pool.append(n)
		busy.erase(uid)
		if uid>0 and not ghost.has(uid):
			recoil.erase(uid)
			old_forms.erase(uid)
			moving.erase(uid)
			entrances.erase(uid)
	queue_redraw()

func foe(e,travel,t):
	var uid=e.uid
	var progress=arena.progress(e,travel)
	var path=B.path_point(progress)
	var boss=e.boss!=null
	var p=D.lane_point(path)
	if not boss:p+=D.stray(uid,progress)
	var flip=not boss and absf(path.angle)>2.
	var width=D.foe_size(e)
	var anchor=(float(B.portraits.boss[e.boss].feet)/512.) if boss else .87
	var frame=D.enemy_frame(arena.s,e)
	var hit=0.
	if recoil.has(uid):
		var r=recoil[uid]
		hit=maxf(0.,1.-(t-r[0])/.124)*r[1]
		if hit<=0:recoil.erase(uid)
	var kick=Vector2.from_angle(path.angle)*(-hit*4. if motion else 0.)
	var stopped=e.stun>0 or e.freeze>0
	var bob=sin(t*(15. if e.kind=="runner" else 9.)+uid*1.6) if motion and not stopped else 0.
	var power=.018 if not boss else .014
	var scale_y=1.+power*bob
	var foot=p+Vector2(0,4.+bob*2.)
	var color=Color(B.C.BOSSES[e.boss].color) if boss else Color("bcf2df")
	# Sort the path inside its own layer. The same pooled Sprite2D can be
	# re-used for a wisp and a boss in the next frame.
	var band=clampi(int((p.y-142.)/135.),0,3)
	var depth=(14 if p.y>615. else band+1) if not boss else (15 if p.y>615. else 5)
	if boss:royal.append(Rect2(foot-Vector2(width*.25,width*.81),Vector2(width*.50,width*.79)))
	var n=_sprite(uid,frame[0],frame[1],foot+kick,width,anchor,bob*.023 if not boss else 0.,Vector2(1./scale_y,scale_y),flip,depth)
	_shine(n,color,Vector4(hit*(.28 if boss else .48),0.,.47 if boss else 0.,0.))
	var hp=arena.held_hp(e)
	enemies[uid]={"uid":uid,"mob":e,"point":p,"foot":foot+kick,"mid":p-Vector2(0,width*.33),"width":width,"color":color,"flash":hit,"hp":hp,"boss":boss,"tex":frame[0],"frame":frame[1],"anchor":anchor,"flip":flip}

func _draw():
	if not arena:return
	var day=arena.app.bright
	var shade=Color("1c3672",.50) if day else Color("030a1c",.78)
	for id in poses:
		var item=poses[id]
		var center=item.cell+Vector2(0,27)
		var size=item.scale*.45+.55
		# 낮의 밝은 칸에서는 등 뒤에 남빛 그늘을 깔아 흰 머리와 흰 옷이 칸에 묻히지 않게 한다.
		if day:D.glow(self,item.cell-Vector2(0,11),Vector2(124,132)*size,Color("2b4796",.66),true)
		D.glow(self,center,Vector2(84,27)*size,shade,true)
		D.glow(self,center,Vector2(58,17)*size,Color(shade,shade.a*.7),true)
		if item.focus or item.charge:
			D.ellipse(self,center,35.,.36,Color("ffffff",.95),4.6)
			D.ellipse(self,center,35.,.36,A.LEMON if item.charge else A.AQUA,2.4)
		elif item.hero.rank>=5:
			# 5성부터는 발밑에 제 색의 얇은 고리가 돈다.
			D.ellipse(self,center,34.,.36,Color(item.color,.85),2.4)
	for uid in enemies:
		var e=enemies[uid]
		D.glow(self,e.point+Vector2(0,4),Vector2(e.width*.90,e.width*.28),shade,true)
		D.glow(self,e.point+Vector2(0,4),Vector2(e.width*.60,e.width*.17),Color(shade,shade.a*.6),true)
		if e.boss:
			D.ellipse(self,e.point,e.width*.37,.33,Color("ffffff",.9),5.4)
			D.ellipse(self,e.point,e.width*.37,.33,A.CORAL,3.)
