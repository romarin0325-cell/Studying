extends SceneTree
## Authoring only. godot --headless --path . --script res://tools/rebuild_art.gd
## Read original pixels directly. Generate small atlases without baking a
## theme or any lettering into them. The master files are never overwritten.
const Scan=preload("res://tools/catalog_scan.gd")
const Batch=preload("res://tools/atlas_batch.gd")
var P
var batch=Batch.new()
var scan=Scan.new()
const OUT="res://art/catalog/"
var report={"sheets":{},"figures":{},"face_source":{},"side":{},"single":{}}
var problems=[]

func _load_image(key,required=true):
	if not P.textures.has(key):
		if required: problems.append("Missing key "+key)
		return null
	var file=P.textures[key].file
	if not file.begins_with("res://art/") or file.contains(".."):
		problems.append("Invalid asset path for "+key)
		return null
	var image=Image.load_from_file(ProjectSettings.globalize_path(file))
	if not image or image.is_empty():
		problems.append("Cannot open "+file)
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image

func _sheet(key,items,cell,cols,margin=8):
	var unit=cell+Vector2i.ONE*margin*2
	var img=Image.create(unit.x*cols,unit.y*ceili(float(items.size())/cols),false,Image.FORMAT_RGBA8)
	if img.get_width()>4096 or img.get_height()>4096: problems.append("Split "+key+" into smaller pages.")
	var atlas={"file":OUT+key+".png","frames":{}}
	for i in items.size():
		var id=items.keys()[i]
		var source=items[id]
		var at=unit*Vector2i(i%cols,i/cols)+Vector2i.ONE*margin
		var scale_factor=minf(float(cell.x)/source.get_width(),float(cell.y)/source.get_height())
		var size=Vector2i(maxi(1,roundi(source.get_width()*scale_factor)),maxi(1,roundi(source.get_height()*scale_factor)))
		at+=(cell-size)/2
		if source.detect_alpha()!=Image.ALPHA_NONE: source.fix_alpha_edges()
		source.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		img.blit_rect(source,Rect2i(Vector2i.ZERO,size),at)
		# Extrude the outside texels behind the frame for clean mip sampling.
		for dx in [-1,0,1]:
			for dy in [-1,0,1]:
				if dx==0 and dy==0: continue
				var edge=Vector2i(size.x-1 if dx>0 else 0,size.y-1 if dy>0 else 0)
				var copy=Vector2i(1 if dx else size.x,1 if dy else size.y)
				var tile=Vector2i(margin if dx else size.x,margin if dy else size.y)
				var padding=source.get_region(Rect2i(edge,copy))
				padding.resize(tile.x,tile.y,Image.INTERPOLATE_NEAREST)
				var offset=Vector2i(-margin if dx<0 else (size.x if dx>0 else 0),-margin if dy<0 else (size.y if dy>0 else 0))
				img.blit_rect(padding,Rect2i(Vector2i.ZERO,tile),at+offset)
		atlas.frames[id]=[at.x,at.y,size.x,size.y]
	if not batch.image(atlas.file,img): problems.append("Cannot write "+atlas.file)
	report.sheets[key]=atlas
	print(key,"  ",img.get_size(),"   ",items.size()," frames")

func _cast():
	var faces={}
	var figures={}
	var expressions=scan.tables.lids
	for key in P.textures:
		if not key.begins_with("unit-"): continue
		var id=key.trim_prefix("unit-")
		var image=_load_image(key)
		if not image: continue
		var side=image.get_width()/2
		if side<512 or side*2!=image.get_height() or side*2!=image.get_width() or P.textures[key].grid!=[2,2]:
			problems.append(key+" must be a 2x2 square sheet at least 1024 px wide")
			continue
		report.side[id]=side
		report.face_source[id]=FileAccess.get_sha256(P.textures[key].file)
		var data=expressions.get(id)
		if data and (data.size()<6 or data[5]!=report.face_source[id]):
			print("[artwork changed] ",id," · eyelids will stay off until realigned and rebuilt")
		var box=Rect2i(0,0,side,side)
		var front=image.get_region(box)
		var used=front.get_used_rect()
		for i in 4:
			var crop=image.get_region(Rect2i(Vector2i(i%2,i/2)*side,box.size))
			if crop.get_used_rect().get_area()<side*side*.02: problems.append("Empty direction %d in %s"%[i,key])
		if used.get_area()==0: continue
		report.figures[id]=[used.position.x,used.position.y,used.size.x,used.size.y]
		if not P.H.has(id): continue
		figures[id]=front.get_region(used)
		var f=P.H[id].art.frame
		var config=P.H[id].art.get("catalog",{})
		var k=side/512.0
		var diameter=mini(side,roundi(f.size*config.get("zoom",1.19)*k))
		var x=roundi((f.x+config.get("x",0))*k-diameter*.5)
		var y=roundi((f.y+config.get("y",-3))*k-diameter*.5)
		var rect=Rect2i(clampi(x,0,side-diameter),clampi(y,0,side-diameter),diameter,diameter)
		faces[id]=front.get_region(rect)
	for id in P.H:
		if not faces.has(id): problems.append("Missing facing for "+id)
	if not problems.is_empty(): return
	_sheet("faces",faces,Vector2i(240,240),7)
	# Full-figure cards and the album share a single sheet. With the 8px
	# extrusion this stays within 2048 x 2048 for the official cast.
	_sheet("figures",figures,Vector2i(272,320),7)

func _album():
	var memories={}
	for id in P.H:
		var image=_load_image("memory-"+id,P.stories.has(id))
		if not image: continue
		var r=scan.tables.portrait_crops.memory.get(id)
		if not r is Array or r.size()!=4:
			problems.append("Set a memory card crop in portrait_crops.json for "+id)
			continue
		var rect=Rect2i(r[0],r[1],r[2],r[3])
		if rect.size.x*3!=rect.size.y*2 or rect.size.x<16 or not Rect2i(Vector2i.ZERO,image.get_size()).encloses(rect):
			problems.append("Memory crop out of bounds or not 2:3 for "+id)
			continue
		memories[id]=image.get_region(rect)
	if not problems and memories:_sheet("album",memories,Vector2i(208,312),7)

# The boss medallions use a common eye line and aperture. The complete,
# unchanged directional source remains available for the battlefield.
func _royal():
	var sigils={}
	var sheets={}
	for id in scan.tables.journey.BOSSES:
		var info=scan.tables.journey.BOSSES[id]
		var rules=scan.tables.portrait_crops.boss.get(id)
		if not rules:
			problems.append("Set boss framing for "+id)
			continue
		var key=info.get("atlas","bosses")
		if not sheets.has(key):sheets[key]=_load_image(key)
		var sheet=sheets[key]
		var grid=P.textures[key].grid
		var size=sheet.get_size()/Vector2i(grid[0],grid[1])
		var k=info.frame
		var cell=sheet.get_region(Rect2i(Vector2i(k%grid[0],k/grid[0])*size,size))
		var width=rules.window
		var pos=Vector2i(rules.eye[0]-width/2,rules.eye[1]-roundi(width*.54))
		var tile=Image.create(width,width,false,Image.FORMAT_RGBA8)
		tile.blit_rect(cell,Rect2i(Vector2i.ZERO,size),-pos)
		tile.fix_alpha_edges()
		tile.resize(256,256,Image.INTERPOLATE_LANCZOS)
		var color=Color(info.color)
		# A thin double bevel remains legible when the round is only 36px.
		for y in 256:
			for x in 256:
				var delta=Vector2(x-127.5,y-127.5)
				var r=delta.length()
				if r>127.:
					tile.set_pixel(x,y,Color.TRANSPARENT)
					continue
				var base=Color("101c37").lerp(color,.12+.34*r/127.)
				var ink=base.blend(tile.get_pixel(x,y))
				var shine=clampf(.47-(delta.y*.76+delta.x*.3)/235.,.09,1.)
				var brass=Color("a86c38").lerp(Color("ffedbd"),shine)
				ink=ink.lerp(Color("0b1428"),smoothstep(117.,119.,r))
				ink=ink.lerp(brass,smoothstep(119.,121.,r))
				ink=ink.lerp(Color("fff6d3"),smoothstep(124.,125.,r)*.69)
				ink.a=1.-smoothstep(125.6,127.,r)
				tile.set_pixel(x,y,ink)
		sigils[id]=tile
	if not problems:_sheet("royal",sigils,Vector2i(256,256),3)

func _items():
	var sources={}
	var items={}
	for id in P.R:
		var a=P.R[id]
		if not sources.has(a.atlas): sources[a.atlas]=_load_image(a.atlas)
		var image=sources[a.atlas]
		if not image: continue
		var grid=P.textures[a.atlas].grid
		if a.icon<0 or a.icon>=grid[0]*grid[1]:
			problems.append("Bad relic frame "+id)
			continue
		var size=image.get_size()/Vector2i(grid[0],grid[1])
		if size*Vector2i(grid[0],grid[1])!=image.get_size():
			problems.append("Non-integer item grid "+a.atlas)
			continue
		items[id]=image.get_region(Rect2i(Vector2i(a.icon%grid[0],a.icon/grid[0])*size,size))
		# Full-size, isolated pages for a single item view. Never rewrite
		# the canonical sheet or trim translucent pixels off its frame.
		if not str(a.atlas).is_valid_filename() or a.atlas==".." or a.atlas==".":
			problems.append("Invalid item atlas key "+id)
			continue
		var one=OUT+"objects/"+a.atlas+"-"+str(a.icon)+".png"
		if not one in batch.pending and not batch.image(one,items[id]):problems.append("Cannot write "+one)
		if not report.single.has(a.atlas):report.single[a.atlas]={}
		report.single[a.atlas][str(a.icon)]=one
	if not problems: _sheet("relics",items,Vector2i(176,176),6)

func _panoramas():
	# Keep the editable grid, and upload one independent tile at play time.
	# The same decoded pixels feed the terrain shader and the route card.
	var key="realms-expansion"
	var master=_load_image(key)
	if not master:return
	var grid=P.textures[key].grid
	var shape=Vector2i(grid[0],grid[1])
	var cell=master.get_size()/shape
	report.single[key]={}
	for i in shape.x*shape.y:
		var loc=Vector2i(i%shape.x,i/shape.x)*cell
		var path=OUT+"objects/"+key+"-"+str(i)+".png"
		var item=master.get_region(Rect2i(loc,cell))
		if not batch.image(path,item):problems.append("Cannot write "+path)
		report.single[key][str(i)]=path

func _init():
	quit(run())

func run():
	var args=OS.get_cmdline_user_args()
	var trial="--dry-run" in args or "--check" in args
	if not scan.scan(false):
		scan.print_summary()
		return 1
	scan.print_summary()
	P={"textures":scan.tables.textures,"H":scan.ids.companions,"R":scan.ids.relics,"Q":scan.ids.requests,"stories":scan.tables.memories}
	if not batch.begin():
		printerr(batch.issues)
		return 1
	_cast()
	if not problems:_album()
	if not problems:_royal()
	if not problems:_items()
	if not problems:_panoramas()
	var ok=false
	if not problems and not batch.issues:
		report.inputs=scan.source_token()
		report.outputs=batch.result.duplicate()
		if batch.index(report):ok=batch.install(scan,trial)
	batch.finish()
	if not ok or problems or batch.issues:
		for issue in problems+batch.issues:printerr("INVALID  ",issue)
		return 1
	print("CHECKED  ",batch.pending.size()," outputs, ",batch.changed.size()," to update", " (preview)" if trial else " · finished")
	return 2 if "--check" in args and batch.changed else 0
