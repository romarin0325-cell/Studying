extends SceneTree
## Compare host / driver pacing against an otherwise empty moving canvas.
var dot=ColorRect.new()
var phase=0
var test=""
func _initialize():
	test="vsync" if OS.get_cmdline_user_args().has("default_video") else "cap"
	dot.size=Vector2(13,13)
	dot.position=Vector2(70,380)
	dot.color=Color("e6ce83")
	root.add_child(dot)
	root.title="프레임 간격 확인   /   단색 화면"
	if test=="vsync":AudioServer.set_bus_mute(0,true)
	call_deferred("measure")

func fmt(f):return snappedf(f,.01)
func measure():
	for i in 24:await RenderingServer.frame_post_draw
	var rows=[]
	for k in 6:
		var start=Time.get_ticks_usec()
		var values=[]
		var marked=[]
		var last=start
		var t=0.
		while t<7.25:
			dot.position.x=root.size.x*(.5+.43*sin(t*1.5))
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			if t>=1.25:
				var ms=(now-last)/1000.
				values.append(ms)
				if ms>28.:marked.append([fmt(t-1.25),fmt(ms)])
			last=now
			t=(now-start)/1e6
		values.sort()
		var n=values.size()
		var average=values.reduce(func(a,b):return a+b,0.)/n
		var row={"case":"control-"+str(k),"frames":n,"seconds":fmt(average*n*.001),"fps":fmt(1000./average),"p95_ms":fmt(values[ceili(n*.95)-1]),"p99_ms":fmt(values[ceili(n*.99)-1]),"worst_ms":fmt(values[-1]),"over34ms":values.filter(func(v):return v>34.).size(),"over50ms":values.filter(func(v):return v>50.).size(),"over28_at_sec_and_ms":marked}
		print("CONTROL ",row.case," ",row.fps," ",row.worst_ms)
		rows.append(row)
	var data={"size":str(root.size),"refresh_reported":DisplayServer.screen_get_refresh_rate(),"vsync":DisplayServer.window_get_vsync_mode(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"audio":AudioServer.get_driver_name(),"limit":Engine.max_fps,"master_muted":AudioServer.is_bus_mute(0),"screen_time_utc":Time.get_datetime_string_from_system(true),"results":rows}
	var f=FileAccess.open("res://../proof/control-frame-"+test+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"  "))
	f.close()
	print("CONTROL FINISH ",test)
	quit()
