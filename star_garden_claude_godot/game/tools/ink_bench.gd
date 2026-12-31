extends SceneTree
## 이펙트 셰이더의 모양을 낮·밤 바닥 위에 한 장으로 늘어놓는다.
##   godot --path game --script res://tools/ink_bench.gd -- out=dir
class Bench extends Node2D:
	const A=preload("res://ui/art.gd")
	var brush
	func _draw():
		var hues=[Color("ff7a3c"),Color("7ccfff"),Color("b489ff"),Color("ff7fb0"),Color("ffd25e"),Color("9be86a")]
		for half in 2:
			var ox=half*900.
			draw_texture_rect_region(brush,Rect2(ox,0,900,1150),Rect2(0,0,1,1),Color("cfdcf0") if half==0 else Color("1a2547"))
			for id in range(1,15):
				var row=(id-1)
				var y=20.+floorf(row/3.)*225.
				var x=ox+20.+fmod(row,3.)*295.
				for step in 2:
					var a=[.12,.8,1.,1.,.35,.15,.30,.9,0.,0.,.05,.8,.2,.8][id-1] if step==0 else [.12,1.,1.,1.,.75,.55,.45,.5,0.,0.,.3,1.,.6,1.][id-1]
					var b=[.6,0.,0.,0.,.2,.3,.4,.3,0.,0.,.2,0.,.7,.0][id-1] if step==0 else [.6,.5,.4,.5,.2,.3,.4,.3,0.,0.,.2,.5,.4,.6][id-1]
					var rect=Rect2(x+step*140.,y,135,200)
					if id in [1,2,4,5,6,7,9,10,12,13,14]:rect=Rect2(x+step*140.,y+30.,135,135)
					if id==3:rect=Rect2(x,y+20.+step*80.,270,60)
					var na=roundi(a*255.)
					var nb=roundi(b*255.)+256*id
					draw_texture_rect_region(brush,rect,Rect2(2*na,2*nb,1,1),hues[(id-1)%6],false,false)
func _initialize():
	var out="user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):out=a.substr(4)
	root.size=Vector2i(1800,1150)
	root.position=Vector2i(-5600,-4400)
	root.use_hdr_2d=true
	var b=Bench.new()
	var im=Image.create(1,1,false,Image.FORMAT_RGBA8)
	im.fill(Color.WHITE)
	b.brush=ImageTexture.create_from_image(im)
	b.material=ShaderMaterial.new()
	b.material.shader=load("res://field/ink.gdshader")
	b.material.set_shader_parameter("grain",load("res://art/vfx/grain.png"))
	b.material.set_shader_parameter("clock",1.3)
	b.material.set_shader_parameter("sdr",false)
	root.add_child(b)
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	var shot=root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out)
	shot.convert(Image.FORMAT_RGBAH)
	var f=FileAccess.open(out.path_join("ink.half"),FileAccess.WRITE)
	f.store_32(shot.get_width());f.store_32(shot.get_height());f.store_buffer(shot.get_data());f.close()
	quit()
