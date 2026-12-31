extends "res://tools/shots.gd"
## 글자 높이와 누르는 영역의 실제 크기를 잰다. shots.gd와 같은 동작에 둘이 늘었다.
##   sizes:<이름>  지금 화면의 글자(창 픽셀로 본 획 높이)와 누를 수 있는 칸(창 픽셀)을 모은다
##   sizesum      모은 값을 적는다. 창을 390x844로 열면 1픽셀이 휴대폰의 1dp다.
##   rects:<이름>  지금 누를 수 있는 칸의 이름과 자리를 out/이름.json에 남긴다
var texts=[]
var spots=[]
var tall={}
var cuts={}
var art=load("res://ui/art.gd")

func perform(op):
	if op.begins_with("sizes:"):
		await frames(4)
		gather(app,op.substr(6))
		# 직접 그리는 글자도 센다.
		art.census=[]
		redraw(app)
		await frames(3)
		var seen={}
		for row in art.census:
			var canvas=row[0]
			if not is_instance_valid(canvas) or not canvas is CanvasItem or not canvas.is_visible_in_tree() or row[4]<.1 or not str(row[2]).strip_edges():continue
			if canvas.get_viewport()!=root:continue
			var key=[canvas.get_instance_id(),row[2],row[1].position]
			if key in seen:continue
			seen[key]=true
			var k=canvas.get_global_transform_with_canvas().get_scale().x*root.get_final_transform().get_scale().x
			texts.append([row[3]*k*(.88 if RegEx.create_from_string("[가-힣]").search(row[2]) else .74),row[3],op.substr(6)+"*",str(row[2]).left(24)])
		art.census=null
		return
	if op=="sizesum":
		total()
		return
	if op.begins_with("rects:"):
		await frames(2)
		spots=[]
		gather(app,"")
		DirAccess.make_dir_recursive_absolute(out)
		var f=FileAccess.open(out.path_join(op.substr(6)+".json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(spots.map(func(v):return [v[3],v[6].position.x,v[6].position.y,v[6].size.x,v[6].size.y])))
		f.close()
		return
	if op.begins_with("sizelist:"):
		listing(float(op.substr(9)))
		return
	await super.perform(op)

## 글꼴마다 한글과 숫자의 획 높이가 글자 크기의 몇 배인지 실제로 그려서 잰다.
func stroke(font,korean):
	var key=[font.get_rid(),korean]
	if key in tall:return tall[key]
	var ts=TextServerManager.get_primary_interface()
	var rid=font.get_rids()[0]
	var best=0.
	for ch in ("가뷁" if korean else "08"):
		var glyph=ts.font_get_glyph_index(rid,100,ch.unicode_at(0),0)
		ts.font_render_glyph(rid,Vector2i(100,0),glyph)
		var im=ts.font_get_texture_image(rid,Vector2i(100,0),ts.font_get_glyph_texture_idx(rid,Vector2i(100,0),glyph))
		var uv=ts.font_get_glyph_uv_rect(rid,Vector2i(100,0),glyph)
		var top=1e9
		var low=-1.
		for y in range(int(uv.position.y),int(uv.end.y)):
			for x in range(int(uv.position.x),int(uv.end.x)):
				if im.get_pixel(x,y).a>.5:
					top=minf(top,y)
					low=maxf(low,y)
		if low>=0.:best=maxf(best,(low-top+1.)/100.)
	tall[key]=best if best>0. else (.88 if korean else .72)
	return tall[key]

func redraw(node):
	for c in node.get_children():
		if c is Window:continue
		if c is CanvasItem and c.is_visible_in_tree():c.queue_redraw()
		redraw(c)

func listing(under):
	var said={}
	for v in texts:
		if v[0]>=under:continue
		var kind=RegEx.create_from_string("[0-9]+").sub(v[3],"9",true)
		var id="%s|%s"%[v[2],kind]
		if id in said:said[id][4]+=1
		else:said[id]=[v[0],v[1],v[2],v[3],1]
	var rows=said.values()
	rows.sort_custom(func(a,b):return a[2]<b[2] if a[2]!=b[2] else a[0]<b[0])
	for r in rows:print("SMALL %.1fpx (크기 %s) %s '%s' x%d"%r)

func gather(node,where):
	for c in node.get_children():
		if c is SubViewport or c is Window:continue
		if c is CanvasItem and not c.is_visible_in_tree():continue
		if c is Control:
			var at=c.get_global_transform_with_canvas()
			var k=at.get_scale().x*root.get_final_transform().get_scale().x
			var seen=root.get_visible_rect().intersects(c.get_global_rect())
			if seen and c is Label and c.text.strip_edges():
				var font=c.get_theme_font("font")
				var size_=c.get_theme_font_size("font_size")
				if c.label_settings:
					font=c.label_settings.font if c.label_settings.font else font
					size_=c.label_settings.font_size
				var korean=RegEx.create_from_string("[가-힣]").search(c.text)!=null
				if c.autowrap_mode==TextServer.AUTOWRAP_OFF:
					for line in c.text.split("\n"):
						var wide_=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x
						if wide_>c.size.x+.6:cuts["%s '%s' 크기 %d, 칸 %.0f, 글자 %.0f"%[where,line,size_,c.size.x,wide_]]=true
				texts.append([size_*k*stroke(font,korean),size_,where,c.text.replace("\n"," ").left(24)])
			elif seen and c is RichTextLabel and c.get_parsed_text().strip_edges():
				var font=c.get_theme_font("normal_font")
				var size_=c.get_theme_font_size("normal_font_size")
				texts.append([size_*k*stroke(font,true),size_,where,c.get_parsed_text().replace("\n"," ").left(24)])
			if seen and c.has_meta("action") and str(c.get_meta("action"))!="" and c.mouse_filter!=Control.MOUSE_FILTER_IGNORE and not c.get("disabled") and app.allows(c):
				var r=c.get_global_rect()
				var m=root.get_final_transform().get_scale().x
				var got=grab(c)*r.size/c.size.max(Vector2.ONE)*m
				spots.append([minf(r.size.x,r.size.y)*m,r.size*m,where,str(c.get_meta("action")),minf(got.x,got.y),got,root.get_final_transform()*r])
		gather(c,where)

# 실제로 눌리는 크기. 가운데를 지나는 가로줄과 세로줄에서 이웃 버튼에 빼앗기지 않고 눌리는 데까지 잰다.
func grab(c):
	if not c.has_method("_has_point") or not c.get_script():return c.size
	var mid=c.size*.5
	var out=c.size
	for way in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var edge=mid+way*mid
		for d in range(1,15):
			if not c._has_point(edge+way*(d-.5)):break
			if way.x:out.x+=1.
			else:out.y+=1.
	return out

func total():
	for line in cuts:print("CUT ",line)
	print("CUTS ",cuts.size())
	texts.sort_custom(func(a,b):return a[0]<b[0])
	spots.sort_custom(func(a,b):return a[0]<b[0])
	var n=float(texts.size())
	print("TEXT %d개  가장 작은 획 %.1fpx  9px 미만 %d개  12px 미만 %d개(%.0f%%)  가운데값 %.1fpx"%[texts.size(),texts[0][0],texts.filter(func(v):return v[0]<9.).size(),texts.filter(func(v):return v[0]<12.).size(),100.*texts.filter(func(v):return v[0]<12.).size()/n,texts[texts.size()/2][0]])
	var said={}
	for v in texts:
		var id="%d %s"%[v[1],v[2]]
		if id in said or said.size()>=16:continue
		said[id]=true
		print("  작은 글자 %.1fpx (크기 %d) %s '%s'"%v)
	var m=float(spots.size())
	print("TARGET %d개  가장 작은 변 %.0f  24 미만 %d개  36 미만 %d개  44 미만 %d개(%.0f%%)  48 미만 %d개(%.0f%%)"%[spots.size(),spots[0][0],spots.filter(func(v):return v[0]<24.).size(),spots.filter(func(v):return v[0]<36.).size(),spots.filter(func(v):return v[0]<44.).size(),100.*spots.filter(func(v):return v[0]<44.).size()/m,spots.filter(func(v):return v[0]<48.).size(),100.*spots.filter(func(v):return v[0]<48.).size()/m])
	var easy=spots.map(func(v):return v[4])
	easy.sort()
	print("TARGET 여백까지 받는 크기  가장 작은 변 %.0f  24 미만 %d개  44 미만 %d개(%.0f%%)  48 미만 %d개(%.0f%%)"%[easy[0],easy.filter(func(v):return v<24.).size(),easy.filter(func(v):return v<43.5).size(),easy.filter(func(v):return v<43.5).size()/m*100.,easy.filter(func(v):return v<47.5).size(),easy.filter(func(v):return v<47.5).size()/m*100.])
	said={}
	spots.sort_custom(func(a,b):return a[4]<b[4])
	for v in spots:
		var key=v[3].rstrip("0123456789")+v[2]
		if key in said or said.size()>=24:continue
		said[key]=true
		print("  작은 칸 %.0f (%.0fx%.0f, 여백까지 %.0fx%.0f) %s %s"%[v[0],v[1].x,v[1].y,v[5].x,v[5].y,v[2],v[3]])
