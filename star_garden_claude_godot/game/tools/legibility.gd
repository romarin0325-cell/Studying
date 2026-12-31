extends "res://tools/shots.gd"
## 글자 대비 점검.
## 같은 화면을 세 번 읽는다. 그대로, 글자색만 반대로, 글자만 투명하게.
## 색을 뒤집어 달라진 화소가 획이고, 투명하게 했을 때 그 자리에 남는 것이 바탕이다.
## 글자와 바탕의 차이로 획을 찾으면 밝은 그림에 묻힌 흰 획은 아예 세지 않게 되어 잘 보이는 쪽만 재고 통과시킨다.
## 색 이름이나 설정이 아니라 실제로 나온 화면을 재므로 그림 위에 얹은 글자와 겹친 막까지 함께 본다.
##
## 쓰는 법: tools/shots.gd와 같고 동작이 둘 늘었다.
##   ink:<이름>   기준(본문 4.5, 22px 이상 3.0)에 못 미치는 글자를 낮은 순서로 적는다.
##                그림에 걸친 글자는 일부만 묻히므로 글자 반 칸 크기로 나눠서도 잰다. 획의 15%가 넘게
##                기준에 못 미치면 INKPART로 적는다. 적는 값은 어두운 쪽에서 15% 자리의 대비다.
##   inksum       지금까지 잰 글자 수, 기준 미달 수, 3.0 미만 수를 적는다.
##   restore      기록 복원 확인 창을 연다.
##
## 같은 자리에서 글자끼리 닿거나(INKHIT) 놓인 단추·판 밖으로 나간 글자(INKEDGE)도 함께 찾는다.
## 글자 칸이 아니라 획이 놓이는 높이로 재고, 다른 판에 가려 보이지 않는 글자는 화면을 다시 읽어 뺀다.
const BODY=4.5
const LARGE=3.
const PART=.15
var sum=[0,0,0,0,0]
var hits=0
var probe=false
var art=load("res://ui/art.gd")

func perform(op):
	if op.begins_with("ink:"):
		await measure(op.substr(4))
		return
	if op.begins_with("probe:"):
		probe=op=="probe:on"
		return
	if op=="restore":
		# 복원 확인 창은 읽어 들인 기록이 있어야 열린다. 지금 기록을 백업 파일인 셈 친다.
		app.open("restore",{"text":"","label":"백업 파일","account":app.store.value,"restarted":true})
		await frames(45)
		return
	if op=="inksum":
		print("INKSUM 글자 %d개 · 기준 미달 %d개 · 3.0 미만 %d개 · 일부만 묻힌 글자 %d개 · 판에 덮인 글자 %d개"%sum)
		print("INKHITS ",hits)
		return
	await super.perform(op)

## probe:on 뒤에는 mark, ult처럼 순간을 찍던 동작이 그 순간의 글자를 잰다. 잠깐 떴다 사라지는 띠와 컷인을 이렇게 본다.
func snap(label):
	if not probe:
		await super.snap(label)
		return
	# 승패 띠와 길잡이가 뜨면 뒤 화면을 일부러 흐린다. 그때는 그 위에 적힌 글자만 본다.
	# 소환 연출은 글자가 다 나타난 뒤에 잰다.
	if label.ends_with("_reveal"):await frames(170)
	var only=null
	if label.get_slice("_",0) in ["win","perfect","lose"]:only=app.top().herald
	elif app.guide.active:only=app.guide.overlay
	await measure(label,only)

func gather(node,list,all):
	for child in node.get_children(true):
		if child is SubViewport or child is Window:continue
		if child is CanvasItem and not child.visible:continue
		if child is CanvasItem:all.append(child)
		if child is Label or child is RichTextLabel:
			var value=child.text if child is Label else child.get_parsed_text()
			if value.strip_edges()!="" and child.is_visible_in_tree():list.append(child)
		gather(child,list,all)

func grab():
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	var linear=im.get_format()>=Image.FORMAT_RF
	im.convert(Image.FORMAT_RGBAF)
	return {"w":im.get_width(),"h":im.get_height(),"px":im.get_data().to_float32_array(),"linear":linear}

## 화면에서의 진하기. 부모의 투명도까지 곱한다.
func strength_of(node):
	var a=1.
	var n=node
	while n is CanvasItem:
		a*=n.modulate.a
		if n==node:a*=n.self_modulate.a
		n=n.get_parent()
	return a

## 글자가 놓인 화면 자리와, 목록 창에 잘리고 남은 자리.
func window_of(node,box,fit):
	var full=fit*node.get_global_transform_with_canvas()*box
	var area=full
	var n=node if node is Control and node.clip_contents else node.get_parent()
	while n is Control:
		if n.clip_contents:area=area.intersection(fit*n.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,n.size))
		n=n.get_parent()
	return [area,full]

func locked(node):
	var n=node
	while n is Control:
		if n is BaseButton:return n.disabled
		n=n.get_parent()
	return false

static func curve(v):
	v=clampf(v,0.,1.)
	return v/12.92 if v<=.04045 else pow((v+.055)/1.055,2.4)

static func code(v):
	v=clampf(v,0.,1.)
	return v*12.92 if v<=.0031308 else 1.055*pow(v,1./2.4)-.055

## 이 네모 안의 획과 그 뒤 바탕. [글자색, 바탕 평균, 묻힌 쪽 바탕]을 돌려준다. 다른 판에 가려 보이지 않으면 null.
func read(a,b,c,r,other,px):
	var gap=PackedFloat32Array()
	gap.resize(r.size.x*r.size.y)
	var best=0.
	var g=0
	for y in range(r.position.y,r.end.y):
		var i=(y*a.w+r.position.x)*4
		for x in r.size.x:
			var d=0.
			for k in 3:
				var p=clampf(a.px[i+k],0.,1.)
				var q=clampf(c.px[i+k],0.,1.)
				d=maxf(d,absf(sqrt(p)-sqrt(q)) if a.linear else absf(p-q))
			if d>0.:
				for o in other:
					if o.has_point(Vector2i(r.position.x+x,y)):
						d=0.
						break
			gap[g]=d
			best=maxf(best,d)
			g+=1
			i+=4
	if best<.12:return null
	# 획의 한가운데가 글자색이다. 작은 글자는 그런 화소가 몇 개뿐이라 가장 진한 여섯은 늘 넣는다.
	var order=gap.duplicate()
	order.sort()
	var core=minf(best*.92,order[maxi(0,order.size()-6)])
	var step=clampi(roundi(px*.5),6,40)
	var nx=(r.size.x+step-1)/step
	var cells=[]
	cells.resize(nx*((r.size.y+step-1)/step))
	var ink=Vector3.ZERO
	var paper=Vector3.ZERO
	var inks=0
	var count=0
	var near=r.end
	var far=r.position
	g=0
	for y in range(r.position.y,r.end.y):
		var i=(y*a.w+r.position.x)*4
		for x in r.size.x:
			if gap[g]>=best*.5:
				var under=light_of(b,i)
				paper+=under
				count+=1
				near=Vector2i(mini(near.x,r.position.x+x),mini(near.y,y))
				far=Vector2i(maxi(far.x,r.position.x+x+1),maxi(far.y,y+1))
				var at=(y-r.position.y)/step*nx+x/step
				if cells[at]==null:cells[at]=[under,1]
				else:
					cells[at][0]+=under
					cells[at][1]+=1
			if gap[g]>=core:
				ink+=light_of(a,i)
				inks+=1
			g+=1
			i+=4
	if count<4:return []
	ink/=inks
	paper/=count
	var rows=[]
	for cell in cells:
		if cell:rows.append([ratio_of([ink,cell[0]/cell[1]]),cell[1],cell[0]/cell[1]])
	rows.sort_custom(func(p,q):return p[0]<q[0])
	var held=0
	var worst=paper
	for row in rows:
		held+=row[1]
		worst=row[2]
		if held>=count*PART:break
	return [ink,paper,worst,Rect2i(near,far-near)]

static func light_of(m,i):
	var v=Vector3(clampf(m.px[i],0.,1.),clampf(m.px[i+1],0.,1.),clampf(m.px[i+2],0.,1.))
	return v if m.linear else Vector3(curve(v.x),curve(v.y),curve(v.z))

static func ratio_of(pair):
	var x1=pair[0].dot(Vector3(.2126,.7152,.0722))+.05
	var x2=pair[1].dot(Vector3(.2126,.7152,.0722))+.05
	return maxf(x1,x2)/minf(x1,x2)

static func tall_text(value):
	for letter in value:
		var c=letter.unicode_at(0)
		if c>0x2e80 or letter in "0123456789" or (letter>="A" and letter<="Z"):return true
	return false

## 이 글자들의 획이 기준선 위아래로 놓이는 높이. 글자 크기의 배수다.
static func reach(text):
	var up=.72
	var down=.02
	for letter in text:
		var c=letter.unicode_at(0)
		if c>0x2e80:
			up=.80
			down=maxf(down,.12)
		elif letter in "gjpqy,;":down=maxf(down,.2)
	return [up,down]

## 한 줄씩, 획이 실제로 놓이는 네모. 한글은 글자 크기의 .80 위에서 .12 아래, 숫자와 대문자는 .72 위에서 밑줄까지다.
func strokes(node,fit):
	var got=[]
	if not node is Label:return got
	var font=node.get_theme_font("font")
	var px=node.get_theme_font_size("font_size")
	# 획의 한가운데는 줄 칸의 한가운데에 놓인다. 보조 글꼴까지 넣은 get_ascent로 기준선을 잡으면 실제보다 낮다.
	var own=font.base_font if font is FontVariation else font
	var rise=(own.get_ascent(1000)-own.get_height(1000)*.5)/1000.*px
	var move=fit*node.get_global_transform_with_canvas()
	var value=node.text
	var box=null
	var held=""
	var last=node.visible_characters if node.visible_characters>=0 else value.length()
	for i in value.length()+1:
		var here=node.get_character_bounds(i) if i<mini(last,value.length()) and value[i].strip_edges()!="" else Rect2()
		if box and (i==value.length() or (here.has_area() and absf(here.position.y-box.position.y)>2.)):
			var base=box.get_center().y+rise
			var span=reach(held)
			got.append({"node":node,"text":held,"px":px,"ink":move*Rect2(box.position.x,base-px*span[0],box.size.x,px*(span[0]+span[1])),"scale":move.get_scale().y})
			box=null
			held=""
		if here.has_area():
			box=box.merge(here) if box else here
			held+=value[i]
	return got

func changed(a,b,r):
	r=Rect2i(r).intersection(Rect2i(0,0,a.w,a.h))
	var n=0
	for y in range(r.position.y,r.end.y):
		var i=(y*a.w+r.position.x)*4
		for x in r.size.x:
			if absf(a.px[i]-b.px[i])+absf(a.px[i+1]-b.px[i+1])+absf(a.px[i+2]-b.px[i+2])>.06:n+=1
			i+=4
	return n

func crowding(label,list,fit,a):
	var rows=[]
	for n in list:
		if not is_instance_valid(n) or strength_of(n)<.3:continue
		var win=window_of(n,Rect2(Vector2.ZERO,n.size),fit)
		for e in strokes(n,fit):
			if e.px*e.scale<200. and (win[0].grow(1.).encloses(e.ink) or win[0]==win[1]):rows.append(e)
	var found=[]
	for i in rows.size():
		for j in range(i+1,rows.size()):
			var p=rows[i]
			var q=rows[j]
			if p.node==q.node or p.text==q.text:continue
			# 획 사이가 1.2px 안쪽이면 붙어 보인다.
			var over=p.ink.grow_individual(0.,.6*p.scale,0.,.6*p.scale).intersection(q.ink.grow_individual(0.,.6*q.scale,0.,.6*q.scale))
			if over.size.x>minf(p.px*p.scale,q.px*q.scale)*.12 and over.size.y>0.:found.append(["INKHIT",p,q,over])
	for e in rows:
		var box=e.node.get_parent()
		if not box is Control or box.size.y<12. or box.size.y>90. or box.size.x<24.:continue
		var room=fit*box.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,box.size)
		var out=maxf(room.position.y-e.ink.position.y,e.ink.end.y-room.end.y)
		var wide=maxf(room.position.x-e.ink.position.x,e.ink.end.x-room.end.x)
		if (out>-.8*e.scale and out<e.px*e.scale) or (wide>0. and wide<e.px*e.scale*3.):found.append(["INKEDGE",e,null,Rect2(e.ink.position,Vector2(maxf(0.,wide),out))])
	# 판에 가려진 글자를 뺀다.
	var shown={}
	for f in found:
		for e in [f[1],f[2]]:
			if e==null or shown.has(e.node):continue
			var keep=[e.node.visible_characters,e.node.visible_characters_behavior]
			e.node.visible_characters_behavior=TextServer.VC_CHARS_AFTER_SHAPING
			e.node.visible_characters=0
			var c=await grab()
			e.node.visible_characters=keep[0]
			e.node.visible_characters_behavior=keep[1]
			shown[e.node]=changed(a,c,e.ink)>=e.ink.get_area()*.04
	for f in found:
		if not shown[f[1].node] or (f[2] and not shown[f[2].node]):continue
		hits+=1
		print("  %s %s | '%s'%s | %.1f x %.1f | 자리 %d,%d"%[f[0],label,f[1].text.left(24)," × '%s'"%f[2].text.left(24) if f[2] else "",f[3].size.x,f[3].size.y,f[3].position.x,f[3].position.y])

func measure(label,only=null):
	var list=[]
	var all=[]
	# 창이 떠 있으면 그 창의 글자만 본다. 뒤 화면은 일부러 흐리게 둔다.
	var front=app.top()
	if front and front!=app.base:all.append(front)
	if only:all=[only]
	gather(only if only else front if front and front!=app.base else root,list,all)
	var kept=[]
	paused=true
	var a=await grab()
	for n in list:
		var slot="font_color" if n is Label else "default_color"
		kept.append([n,slot,n.get_theme_color(slot),n.has_theme_color_override(slot)])
	for k in kept:k[0].add_theme_color_override(k[1],Color(Color.BLACK if k[2].get_luminance()>.4 else Color.WHITE,k[2].a))
	art.set("flip",true)
	for n in all:n.queue_redraw()
	var c=await grab()
	art.set("flip",false)
	for k in kept:k[0].add_theme_color_override(k[1],Color(k[2],0.))
	art.set("census",[])
	for n in all:n.queue_redraw()
	var b=await grab()
	var drawn=art.get("census")
	art.set("census",null)
	for n in all:
		if is_instance_valid(n):n.queue_redraw()
	for k in kept:
		if not is_instance_valid(k[0]):continue
		if k[3]:k[0].add_theme_color_override(k[1],k[2])
		else:k[0].remove_theme_color_override(k[1])
	var fit=root.get_final_transform()
	await crowding(label,list,fit,a)
	paused=false
	var fades=[]
	for n in all:
		if is_instance_valid(n) and n.has_meta("fade") and n.is_visible_in_tree():fades.append(fit*n.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,n.size))
	var items=[]
	for n in list:
		var value=(n.text if n is Label else n.get_parsed_text()).replace("\n"," ").strip_edges()
		var px=(n.get_theme_font_size("font_size") if n is Label else n.get_theme_font_size("normal_font_size"))
		var win=window_of(n,Rect2(Vector2.ZERO,n.size),fit)
		# 칸 전체가 아니라 획이 놓이는 데만 본다. 칸을 다 보면 이웃한 글자의 획이 섞인다.
		var rows=strokes(n,fit)
		var spot=null
		for row in rows:spot=spot.merge(row.ink) if spot else row.ink
		items.append({"tight":3 if spot else 0,"spot":win[0].intersection(spot.grow(1.)) if spot else win[0],"node":n,"text":value,"px":px,"area":win[0],"full":win[1],"a":strength_of(n),"scale":(fit*n.get_global_transform_with_canvas()).get_scale().y})
	# 직접 그린 글자. 같은 글자를 두 번 적을 수 있으므로 자리로 거른다.
	var known={}
	for d in drawn if drawn else []:
		if not is_instance_valid(d[0]) or d[2].strip_edges()=="" or (d[0].has_method("sliding") and d[0].sliding()):continue
		var key_=str(d[0].get_instance_id())+str(d[1].position)+d[2]
		if known.has(key_):continue
		known[key_]=true
		var win=window_of(d[0],d[1],fit)
		var span=reach(d[2])
		var spot=fit*d[0].get_global_transform_with_canvas()*Rect2(d[1].position.x,d[5]-d[3]*span[0],d[1].size.x,d[3]*(span[0]+span[1]))
		# 띠와 경보는 자리를 옮겨 놓고 그리므로 적힌 자리가 실제와 조금 다르다.
		items.append({"tight":0 if d[0].has_method("sliding") else 1,"spot":win[0].intersection(spot.grow(1.)),"node":d[0],"text":d[2],"px":d[3],"area":win[0],"full":win[1],"a":strength_of(d[0])*d[4],"scale":(fit*d[0].get_global_transform_with_canvas()).get_scale().y})
	var low=[]
	var parts=[]
	var covered=[]
	var seen=0
	var screen=Rect2i(0,0,a.w,a.h)
	for index in items.size():
		var e=items[index]
		# 목록 끝에서 반쯤 잘렸거나 "더 있음" 흐림에 덮인 글자는 넘겨서 보는 것이므로 재지 않는다.
		# 소환 연출(200px 이상)과 드래프트 카드(ornament)의 뒤에 크게 깐 등급 글자는 읽는 글이 아니라 그림이다. 등급은 앞의 이름표에 따로 적혀 있다.
		if e.a<.45 or e.px*e.scale>=200. or e.node.has_meta("ornament") or e.area.get_area()<e.full.get_area()*.60:continue
		if fades.any(func(f):return f.intersection(e.area).get_area()>e.area.get_area()*.25):continue
		var r=Rect2i(e.spot).intersection(screen)
		if r.size.x<3 or r.size.y<3:continue
		# 이 자리에 걸친 다른 글자는 따로 재므로 여기서는 뺀다. 큰 글상자 안에 놓인 글자는 자기 획을 그대로 잰다.
		var other=[]
		for j in items.size():
			if j==index or items[j].a<=.05:continue
			var o=Rect2i(items[j].spot)
			if not o.intersects(r):continue
			if o.get_area()<r.get_area() or o.intersection(r).get_area()<r.get_area()*.35:other.append(o)
		var got=read(a,b,c,r,other,e.px*e.scale)
		if not got:continue
		seen+=1
		# 획이 있어야 할 자리에서 한쪽이 통째로 비었으면 다른 판이 글자를 덮은 것이다. 소문자와 기호는 원래 낮으므로 한글, 숫자, 대문자가 든 글자만 본다.
		# tight는 획 자리를 정확히 아는 정도다. 3은 네 방향, 1은 위아래만(직접 그린 글자는 칸 너비만 안다), 0은 모름(여러 줄 서식 글).
		if e.tight and other.is_empty() and tall_text(e.text):
			var want=Rect2(r)
			var have=Rect2(got[3])
			var em=e.px*e.scale
			var miss=[have.position.y-want.position.y,want.end.y-have.end.y,have.position.x-want.position.x,want.end.x-have.end.x]
			if maxf(miss[0],miss[1])>em*.30+1. or (e.tight>1 and maxf(miss[2],miss[3])>em*.75+1.):covered.append([miss,e.px,e.text.left(34),r])
		if locked(e.node):continue
		var limit=LARGE if e.px>=22 else BODY
		var ratio=ratio_of(got)
		var dim=ratio_of([got[0],got[2]])
		if ratio<limit:low.append([ratio,e.px,e.text.left(34),shade(got[0]),shade(got[1]),r.position])
		elif dim<limit:parts.append([dim,e.px,e.text.left(34),shade(got[0]),shade(got[2]),r.position])
	low.sort_custom(func(p,q):return p[0]<q[0])
	var weak=low.filter(func(e):return e[0]<3.).size()
	sum[0]+=seen
	sum[1]+=low.size()
	sum[2]+=weak
	sum[3]+=parts.size()
	parts.sort_custom(func(p,q):return p[0]<q[0])
	print("INK %s 글자 %d개 · 기준 미달 %d개 · 3.0 미만 %d개"%[label,seen,low.size(),weak])
	for e in low:print("  INKLOW %s | %.2f | %dpx | %s on %s | %s | 자리 %d,%d"%[label,e[0],e[1],e[3],e[4],e[2],e[5].x,e[5].y])
	sum[4]+=covered.size()
	for e in covered:print("  INKCOVER %s | 위 %.0f 아래 %.0f 왼쪽 %.0f 오른쪽 %.0f | %dpx | %s | 자리 %d,%d 크기 %dx%d"%[label,e[0][0],e[0][1],e[0][2],e[0][3],e[1],e[2],e[3].position.x,e[3].position.y,e[3].size.x,e[3].size.y])
	for e in parts:print("  INKPART %s | %.2f | %dpx | %s on %s | %s | 자리 %d,%d"%[label,e[0],e[1],e[3],e[4],e[2],e[5].x,e[5].y])
	await frames(2)

static func shade(v):
	return "#%02x%02x%02x"%[roundi(code(v.x)*255.),roundi(code(v.y)*255.),roundi(code(v.z)*255.)]
