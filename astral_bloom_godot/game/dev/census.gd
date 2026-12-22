extends SceneTree
## Regenerate the tuning table for every current character with no web inputs.
const Bench=preload("res://dev/bench.gd")
const Nav=preload("res://dev/navigator.gd")
const Content=preload("res://state/content.gd")
const DT=1./60.
const SEEDS=[41,97,203,311,523]
const ARENAS=[0,5,7]
var bench=Bench.new()
var fights=0
var errors=[]
var traces=[]
var extra_ticks=0

static func signature():
	var parts=[]
	for dir in ["res://sim/","res://state/","res://dev/","res://data/"]:
		var files=DirAccess.get_files_at(dir)
		files.sort()
		for file in files:
			if (dir=="res://sim/" and file.ends_with(".gd")) or file in ["catalog.json","content.gd","range.gd","bench.gd","navigator.gd","census.gd"]:
				parts.append(file+":"+FileAccess.get_sha256(dir+file))
	return "\n".join(parts).sha256_text()

func _initialize():
	var stamp=signature()
	var start=Time.get_ticks_msec()
	var d=Content.read()
	var rows=[]
	var limited=OS.get_cmdline_user_args().has("sample")
	var total=d.HEROES.size()*2
	for id in d.HEROES.size():
		if limited and id>0:break
		var hero=d.HEROES[id]
		var u={"name":hero.name,"weapons":[],"ultimate":{"single":bench.ultimate(id,"mid"),"crowd":bench.ultimate(id,"crowd")}}
		for w in 2:
			var v={"name":hero.weapons[w].name,"power":[]}
			for tier in range(1,6):
				var shot=bench.station(id,w,tier,"mid",260.)
				v.power.append(shot[0])
				if tier==3:v.firstHit=shot[1]
			v.mid=v.power[2]
			for kind in ["near","boss","moving","crowd"]:v[kind]=bench.station(id,w,3,kind,100 if kind=="near" else 450 if kind=="boss" else 260)[0]
			v.battle=fight(id,w)
			u.weapons.append(v)
			print("LAB [",id*2+w+1,"/",total,"] ",hero.name,"  ",v.name,"  ",v.battle,"  elapsed ",(Time.get_ticks_msec()-start)/1000.," s")
		rows.append(u)
	if stamp!=signature():errors.append("Source changed while measuring")
	if errors:
		print("MEASURE FAILED ",errors)
		quit(1)
		return
	var root=ProjectSettings.globalize_path("res://../work/measurements").simplify_path()
	DirAccess.make_dir_recursive_absolute(root)
	var target=root+("/sample.json" if limited else "/latest.json")
	var payload={"units":rows,"signature":stamp,"timestamp":Time.get_datetime_string_from_system(),"trials":fights+bench.trials,"ticks":bench.ticks+extra_ticks,"seconds":(Time.get_ticks_msec()-start)/1000.,"seeds":SEEDS,"arenas":ARENAS,"battles":traces,"driver":"GDScript, live native bot, no external traces"}
	var file=FileAccess.open(target+".tmp",FileAccess.WRITE)
	if not file:quit(2);return
	file.store_string(JSON.stringify(payload,"  ",false,true))
	file.flush()
	file.close()
	var j=JSON.new()
	if j.parse(FileAccess.get_file_as_string(target+".tmp"))!=OK or j.data.units.size()!=rows.size():
		quit(3)
		return
	if FileAccess.file_exists(target):
		var old=target+"-%d.json"%int(Time.get_unix_time_from_system()*1000)
		if DirAccess.copy_absolute(target,old)!=OK:quit(4);return
	if DirAccess.rename_absolute(target+".tmp",target)!=OK:quit(5);return
	print("MEASURED ",payload.trials," trials  ",payload.ticks," ticks  ",target)
	quit(0)

func fight(hero,w):
	var total=[0.,0.,0.,0.]
	var seconds=0.
	for s in SEEDS:
		for zone in ARENAS:
			var g=Bench.setup_boss(hero,w,zone,1,s)
			var pilot=Nav.new()
			if g.weapon in ["melee","orbit"]:pilot.prefer_y=.4
			while g.bossElapsed<2. and pilot.ticks<320:
				g.power=3
				pilot.move(g)
				g.player.invincible=1.
				g.update(DT)
			if g.bossElapsed<2.:errors.append([hero,w,zone,s,"boss never began"])
			var start=[g.stats.damage,g.stats.deaths,g.graze,g.stats.cancelled]
			g.player.invincible=0.
			var barrier=g.player.barrier
			var broken=0
			for i in 1800:
				g.power=3
				g.player.lives=3
				pilot.move(g)
				g.update(DT)
				if barrier and not g.player.barrier:broken+=1
				barrier=g.player.barrier
			if g.finished:errors.append([hero,w,zone,s,"premature end"])
			var stats=[g.stats.damage,g.stats.deaths+broken,g.graze,g.stats.cancelled]
			for i in 4:
				stats[i]-=start[i]
				total[i]+=stats[i]
			traces.append([hero,w,zone,s,stats])
			extra_ticks+=pilot.ticks
			seconds+=30.
			fights+=1
			g.release()
	return {"dps":Bench.trim(total[0]/seconds),"hits":Bench.trim(total[1]/seconds*60.,100),"graze":Bench.trim(total[2]/seconds*60.),"cancelled":Bench.trim(total[3]/seconds*60.)}
