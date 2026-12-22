extends SceneTree
func _initialize():
	call_deferred("render")
func render():
	var vp=SubViewport.new()
	vp.disable_3d=true
	vp.size=Vector2i(2048,2048)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(preload("res://dev/frontispiece.gd").new())
	for i in 14:await RenderingServer.frame_post_draw
	var img=vp.get_texture().get_image()
	img.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	print("BOOT COVER ",img.save_png("res://compass.png"))
	var svg=FileAccess.get_file_as_string("res://mark.svg")
	var n=svg.find("<rect")
	var foreground=svg.left(n)+svg.substr(svg.find("/>",n)+2)
	var layer=Image.create_empty(432,432,false,Image.FORMAT_RGBA8)
	layer.fill(Color("102444"))
	layer.save_png("res://launch_sky.png")
	layer.fill(Color.TRANSPARENT)
	var icon=Image.new()
	icon.load_svg_from_string(foreground,2.)
	icon.resize(282,282,Image.INTERPOLATE_LANCZOS)
	layer.blit_rect(icon,Rect2i(Vector2i.ZERO,icon.get_size()),Vector2i(75,75))
	layer.save_png("res://launch_star.png")
	quit()
