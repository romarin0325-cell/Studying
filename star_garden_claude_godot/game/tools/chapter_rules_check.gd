extends SceneTree
## Focused artificial-fixture tests, not a claim of unaided stage clears.
## godot --headless --path game --script res://tools/chapter_rules_check.gd
const B=preload("res://combat/battle.gd")
const P=preload("res://profile/journal.gd")
const AT=1798772400000
const SEED=20270101
var checks=0
var problems=0

func check(value,label):
	checks+=1
	if value:return true
	problems+=1
	printerr("FAIL ",label)
	return false

func near(a,b,label):
	return check(absf(a-b)<1e-7,label+" expected="+str(b)+" actual="+str(a))

func fixture(rule="",ids=["star_boy","siren","luna","cure_master","antropy"]):
	var b=B.new()
	b.start({"seed":SEED,"rule":rule,"deck":ids,"crit":null})
	b.s.board.fill(null)
	for i in ids.size():b.place(ids[i],1,i*5)
	b.s.enemies=[]
	b.s.queue=[]
	var e=b.spawn_enemy({"kind":"grunt","hp":1000000000})
	e.speed=0
	b.s.gauge=b.s.gaugeMax
	b.drain()
	return b

func advance(b,seconds):
	for i in roundi(seconds/.05):b.tick(false)

func last_event(b,kind):
	for i in range(b.s.events.size()-1,-1,-1):
		if b.s.events[i].type==kind:return b.s.events[i]
	return {}

func restores(b,label,ticks=20):
	var copy=B.new()
	if not check(copy.restore_run(b.serialize()),label+" restore"):return
	check(P.decode(b.serialize())==P.decode(copy.serialize()),label+" immediate equality")
	for i in ticks:
		b.tick(false)
		copy.tick(false)
	check(P.decode(b.serialize())==P.decode(copy.serialize()),label+" continuation equality")
	check(b.rule_status()==copy.rule_status(),label+" visible rule equality")

func chapter_mapping():
	check(B.C.MAIN_STAGES==36 and B.C.CHAPTER_STAGES==9,"36 stages / four nine-stage chapters")
	for i in 36:check(B.rule_of(i)==["empire","temple","ruins","canyon"][i/9],"chapter mapping "+str(i))
	for mode in ["weekly","monthly","oath","twin"]:
		var b=B.new(); b.start({"mode":mode,"rule":"canyon","seed":SEED})
		check(b.s.rule=="","main-only "+mode)
	var b=B.new();b.start({"legacyMainStage":54,"rule":"ruins","seed":SEED})
	check(b.s.rule=="","legacy 108-stage main has no new chapter hazard")
	for rule in ["shower","moonlit","mist","march"]:
		b=fixture(rule)
		restores(b,"legacy rule "+rule)
	for stage in [1,10,19,28]:
		var j=P.new(":memory:",AT)
		j.value.cleared=stage-1
		check(j.transact("begin",{"mode":"main","stage":stage},AT).ok,"journal begin "+str(stage))
		b=P.create_battle(j.value)
		check(b.s.rule==B.rule_of(stage-1),"journal rule selection "+str(stage))
		advance(b,1)
		check(j.save_run(b.serialize()),"journal save "+str(stage))
		var c=P.new(":memory:",AT)
		check(c.import_backup(j.backup_text(),AT).ok,"profile import "+str(stage))
		var resumed=P.resume_battle(c.value)
		check(resumed!=null,"profile resume "+str(stage))
		if resumed:check(P.decode(resumed.serialize())==P.decode(b.serialize()),"profile state parity "+str(stage))

func empire():
	var base=B.new();base.start({"seed":SEED})
	var b=B.new();b.start({"seed":SEED,"rule":"empire"})
	near(b.s.gauge,minf(base.s.gauge+20,b.s.gaugeMax),"empire opening +20")
	for id in b.s.deck:check(b.skill_cost(id)==base.skill_cost(id),"empire cost unchanged "+id)
	b.s.gauge=11;b.begin_wave(2);near(b.s.gauge,31,"empire next wave +20")
	b.s.gauge=b.s.gaugeMax-3;b.begin_wave(3);near(b.s.gauge,b.s.gaugeMax,"empire capped")
	check(last_event(b,"ruleStarlight").amount==3,"empire event actual capped amount")
	b.s.gauge=b.s.gaugeMax-.2;b.begin_wave(4)
	near(last_event(b,"ruleStarlight").amount,.2,"empire fractional cap event retains actual recovery")
	b.begin_wave(5);near(last_event(b,"ruleStarlight").amount,0,"empire full gauge reports zero recovery")
	restores(b,"empire no duplicate opening grant",1)
	print("OBS empire opening=",minf(base.s.gauge+20,b.s.gaugeMax)," requested=20 capped_event=3")

func temple():
	for id in ["siren","ancient_dragon","silver_rabbit","santa","jasmine","harmonious","rumi"]:
		var ids=[id,"star_boy","luna","guardian","antropy"]
		var base=fixture("",ids)
		var b=fixture("temple",ids)
		var key=B.F.ACTIVE_SKILLS[id]
		var original=b.combat_stats(b.best_unit("star_boy"))
		check(base.cast(id).ok and b.cast(id).ok,"temple cast "+id)
		near(b.buff(key),base.buff(key),"temple duration unchanged "+id)
		near(b.buff_scale(key),base.buff_scale(key)*2,"temple potency double "+id)
		var actual=b.combat_stats(b.best_unit("star_boy"))
		if B.F.ULT_BUFF[key].has("power"):near(actual.damage/original.damage,1+B.F.ULT_BUFF[key].power*2,"actual ally power "+id)
		if B.F.ULT_BUFF[key].has("speed"):near(original.cooldown/actual.cooldown,1+B.F.ULT_BUFF[key].speed*2,"actual ally speed "+id)
		var preview=" ".join(b.cast_preview(id).lines)
		check(preview.contains("130%" if key=="echo" else str(int(B.F.ULT_BUFF[key].get("power",B.F.ULT_BUFF[key].get("speed",0))*200))+"%"),"amplified live preview "+id)
		near(b.s.gauge,base.s.gauge,"temple gauge cost unchanged "+id)
		if id=="jasmine":near(b.s.stats.damage,base.s.stats.damage,"jasmine direct damage unchanged")
		if id=="santa":check(b.s.board.count(null)==base.s.board.count(null),"santa summon count unchanged")
		restores(b,"temple buff "+id,2)
		print("OBS temple ",id," scale=",b.buff_scale(key)," duration=",b.buff(key))
	# Actual echo shot, rather than merely the scale getter, carries 130%.
	var echo=fixture("temple",["rumi","star_boy","siren","guardian","antropy"])
	echo.cast("rumi");var shooter=echo.best_unit("star_boy")
	echo.s.enemies[0].progress=300
	check(echo.attack(shooter,echo.s.board.find(shooter)),"Rumi echo actual attack")
	check(echo.s.shots.size()==2,"Rumi still adds exactly one shot")
	if echo.s.shots.size()==2:near(echo.s.shots[1].damage/echo.s.shots[0].damage,1.3,"Rumi echo damage coefficient")
	# Attack/haste max-overlap does not become multiplicative when both double.
	var b=fixture("temple",["siren","silver_rabbit","jasmine","ancient_dragon","star_boy"])
	var u=b.best_unit("star_boy"); var naked=b.combat_stats(u)
	check(b.cast("siren").ok,"siren overlapping cast")
	var haste=b.combat_stats(u)
	b.s.gauge=b.s.gaugeMax;check(b.cast("silver_rabbit").ok,"march overlapping cast")
	near(b.combat_stats(u).cooldown,haste.cooldown,"haste max-overlap remains max")
	near(naked.cooldown/haste.cooldown,1.7,"haste +70 percent")
	b.s.gauge=b.s.gaugeMax;check(b.cast("jasmine").ok,"radiance overlapping cast")
	var radiance=b.combat_stats(u)
	b.s.gauge=b.s.gaugeMax;check(b.cast("ancient_dragon").ok,"awaken overlapping cast")
	near(b.combat_stats(u).damage,radiance.damage,"power max-overlap remains max")
	near(radiance.damage/naked.damage,2,"radiance +100 percent")
	# The march global on-hit status doubles, but a hero's native divine does not.
	b=fixture("temple",["silver_rabbit","star_boy","siren","guardian","luna"])
	b.cast("silver_rabbit");u=b.best_unit("star_boy")
	var e=b.s.enemies[0];e.progress=400
	b.fire(u,b.s.board.find(u),e,null,b.combat_stats(u),1,false,false)
	b.apply_hit(b.s.shots.back())
	check(e.divine==2,"march two divine stacks")
	near(e.divineTime,6,"march divine lifetime remains six")
	# Higher rank/training and Spotlight compose with the factor, not replace it.
	b=fixture("temple",["harmonious","star_boy","siren","guardian","luna"])
	b.s.artifacts=["spotlight"];b.s.upgrades.harmonious=3;b.s.meta.harmonious={"power":1,"special":1.2}
	b.best_unit("harmonious").rank=3
	check(b.cast("harmonious").ok,"harmony rank training relic cast")
	near(b.harmony_field().damage,(.25+.06)*1.2*1.2*2,"harmony training rank factor")
	restores(b,"temple spotlight snapshot",2)
	# Boolean global buff: duration doubles; cleanse is applied once.
	b=fixture("temple");b.s.meta.cure_master={"special":1.5,"power":1}
	u=b.best_unit("star_boy");u.cursed=true;u.disabled=2
	check(b.cast("cure_master").ok,"temple lemonade cast")
	for a in b.s.board:
		if a:
			near(a.invincible,12,"lemonade 4*1.5*2 seconds")
			check(not a.cursed and a.disabled==0,"lemonade cleanse")
	restores(b,"temple invincibility above former ten second limit",2)
	# Personal transformations, hostile debuffs and direct hits are unaffected.
	for id in ["time_magician","cinderella","frost_witch","luna"]:
		var ids=[id,"star_boy","siren","guardian","antropy"]
		var a=fixture("",ids);b=fixture("temple",ids)
		check(a.cast(id).ok and b.cast(id).ok,"temple excluded cast "+id)
		near(a.s.stats.damage,b.s.stats.damage,"temple excluded direct damage "+id)
		check(a.s.buffs==b.s.buffs,"temple excluded duration "+id)
		check(a.s.enemies[0].statusEffects==b.s.enemies[0].statusEffects,"temple excluded debuff "+id)
		near(a.chapter_ult_factor(B.F.ACTIVE_SKILLS.get(id,"")),b.chapter_ult_factor(B.F.ACTIVE_SKILLS.get(id,"")),"excluded potency "+id)
	b=fixture("temple",["rumi","star_boy","siren","guardian","antropy"])
	b.best_unit("rumi").rank=6;b.cast("rumi")
	check(b.buff("echo")==0 and b.s.volleys.size()==B.F.RUMI_DREAM.phases.size(),"rumi transformed dream stays damage skill")

func ruins():
	var b=fixture("ruins")
	for pair in [[0,"idle"],[7.999,"idle"],[8,"warning"],[9.999,"warning"],[10,"active"],[13.999,"active"],[14,"idle"],[26,"warning"],[28,"active"]]:
		check(b.rule_status(pair[0]).phase==pair[1],"ruins phase "+str(pair[0]))
	advance(b,8)
	check(last_event(b,"ruleWarning").get("rule")=="ruins","ruins advance warning")
	advance(b,2)
	check(b.rule_status().active and last_event(b,"ruleAwaken"),"ruins awakening at ten seconds")
	check(b.rule_cast_warning("star_boy")!="","ruins direct cast warning")
	check(b.rule_cast_warning("cure_master")=="","ruins protective cast remains allowed")
	var before=b.s.gauge
	check(b.cast("star_boy").ok,"ruins deliberate cast is allowed")
	check(b.s.gauge<before and b.s.stats.damage>0,"ruins cast paid and resolved")
	check(last_event(b,"ruleBacklash").victims==[0,5],"ruins immunity snapshot victims")
	for i in [0,5]:near(b.s.board[i].disabled,1.5,"ruins stun cell "+str(i))
	for i in [10,15,20]:near(b.s.board[i].disabled,0,"ruins cure and antropy protection")
	var stats=b.s.stats.skills; b.s.gauge=0
	check(not b.cast("luna").ok and b.s.stats.skills==stats,"failed cast never triggers another backlash")
	restores(b,"ruins active and stunned",10)
	b=fixture("ruins");b.s.waveTime=10;b.s.time=10
	b._ensure_memory();b._update_memory()
	var planned=b._pick_skill(1)
	b.s.rule="";var unguarded_plan=b._pick_skill(1);b.s.rule="ruins"
	check(unguarded_plan!="" and unguarded_plan!="cure_master","control Auto would have spent a harmful skill")
	check(planned in ["","cure_master"],"auto adviser does not spend harmful ult in awakening")
	check(b.cast("cure_master").ok,"protective manual cast")
	check(last_event(b,"ruleBacklash").victims.is_empty(),"invulnerability is applied before backlash")
	b=fixture("ruins");b.s.waveTime=13.95;b.s.time=13.95
	advance(b,.05)
	check(not b.rule_status().active,"ruins exact end boundary")
	check(b.cast("luna").ok and not last_event(b,"ruleBacklash"),"first safe end-boundary cast")
	b.begin_wave(2);check(b.rule_status().phase=="idle" and b.s.waveTime==0,"ruins per-wave reset")
	b=fixture("ruins",["santa","star_boy","siren","luna","guardian"])
	b.s.waveTime=10;b.s.time=10
	for a in b.s.board:
		if a:a.invincible=4
	var old_uids=b.s.board.filter(func(a):return a!=null).map(func(a):return a.uid)
	var warning=b.rule_cast_warning("santa")
	check(warning!="","ruins warns about an unprotected future Santa summon")
	check(b.cast("santa").ok,"ruins deliberate Santa cast remains available")
	var newcomers=b.s.board.filter(func(a):return a!=null and a.uid not in old_uids)
	check(newcomers.size()==1,"Santa still summons exactly one new ally")
	if newcomers:near(newcomers[0].disabled,1.5,"Santa newcomer receives normal backlash")
	print("OBS ruins Santa all-existing-protected warning=",warning," new_stun=",newcomers[0].disabled if newcomers else -1)
	b=fixture("ruins",["santa","star_boy","siren","luna","guardian"])
	b.s.waveTime=10;b.s.time=10
	while b.free_cell()>=0:b.place("star_boy")
	for a in b.s.board:a.invincible=4
	check(b.rule_cast_warning("santa")=="","full board Santa has no immediate new vulnerable summon")
	b.cast("santa")
	check(b.s.reserves.size()==1 and last_event(b,"ruleBacklash").victims.is_empty(),"full board Santa queues safely without changing its effect")
	print("OBS ruins warning=8 active=[10,14) repeat=18 stun=1.5 direct_resolves=true")

func canyon():
	var b=fixture("canyon")
	check(b.rule_status().cells==[7,11,12,13,17],"canyon exact centre cross")
	for pair in [[0,"idle"],[9.499,"idle"],[9.5,"warning"],[11.999,"warning"],[12,"idle"],[21.5,"warning"],[24,"idle"]]:
		check(b.rule_status(pair[0]).phase==pair[1],"canyon phase "+str(pair[0]))
	b.s.board.fill(null)
	for cell in [7,11,12,13,17,0]:b.place("star_boy",1,cell)
	b.s.waveTime=9.45;b.s.time=9.45
	advance(b,.05);check(last_event(b,"ruleWarning").cells==[7,11,12,13,17],"canyon independent warning")
	restores(b,"canyon warning resume",1)
	# Move out of the marked cell before impact through the player move command.
	check(b.move(7,6).ok,"canyon relocation counterplay")
	b.s.board[11].invincible=3
	b.s.board[17].hero="antropy"
	b.s.waveTime=11.95;b.s.time=11.95
	var hp=b.s.health
	advance(b,.05)
	var hit=last_event(b,"ruleThunder")
	check(hit.get("victims")==[12,13],"canyon only unprotected centre occupants")
	near(b.s.board[12].disabled,2,"canyon two seconds")
	near(b.s.board[6].disabled,0,"canyon moved ally safe")
	near(b.s.board[0].disabled,0,"canyon outside cross safe")
	near(b.s.board[11].disabled,0,"canyon invulnerability safe")
	near(b.s.board[17].disabled,0,"canyon antropy safe")
	near(b.s.health,hp,"canyon no core damage")
	# An intact boss warning is independent from a chapter thunder strike.
	var boss=b.spawn_enemy({"kind":"boss","hp":1000000000});boss.speed=0
	b.s.waveTime=23.95;b.s.time=23.95
	b._warn(boss,"seal","fixture boss warning",20)
	advance(b,.05)
	check(b.s.telegraph!=null and b.s.telegraph.text=="fixture boss warning","canyon does not overwrite boss tell")
	check(last_event(b,"ruleThunder").time>23.9,"second periodic strike")
	restores(b,"canyon post-strike resume",2)
	b.s.phase="reward";var t=b.s.waveTime;advance(b,2)
	near(b.s.waveTime,t,"reward screen freezes chapter clock")
	b.begin_wave(2);check(b.rule_status().phase=="idle","canyon per-wave reset")
	b=fixture("canyon");b.s.board.fill(null);b.place("star_boy",1,12)
	b.s.board[12].invincible=.05;b.s.time=11.95;b.s.waveTime=11.95
	advance(b,.05)
	near(b.s.board[12].disabled,2,"canyon immunity expired exactly at impact is not extended")
	print("OBS canyon cells=[7,11,12,13,17] warning=2.5 impact=12 repeat=12 stun=2")

func luna():
	for row in [[12,1000000,5,0],[12,1,10,10],[3,1,3,3]]:
		var b=fixture("",["luna","star_boy","siren","guardian","antropy"])
		b.s.enemies=[]
		for i in row[0]:b.spawn_enemy({"kind":"grunt","hp":row[1]})
		check(b.cast("luna").ok,"luna base and extension cast")
		var hit=last_event(b,"skill")
		check(hit.targets.size()==row[2],"luna target count "+str(row))
		check(b.s.stats.kills==row[3],"luna kill count "+str(row))
		print("OBS luna enemies=",row[0]," enemy_hp=",row[1]," hit=",hit.targets.size()," kills=",b.s.stats.kills)
	var b=fixture("",["luna","star_boy","siren","guardian","antropy"])
	b.s.enemies=[]
	var high=b.spawn_enemy({"kind":"grunt","hp":1000000})
	var low=b.spawn_enemy({"kind":"grunt","hp":1000000});low.hp=400000
	var boss=b.spawn_enemy({"kind":"boss","hp":100000})
	var base=b.combat_stats(b.best_unit("luna")).damage
	check(b.cast("luna").ok,"luna threshold cast")
	near(1000000-high.hp,base*16,"luna normal 16x")
	near(400000-low.hp,base*30,"luna inclusive forty-percent 30x")
	check(last_event(b,"skill").targets[0].uid==boss.uid,"luna boss priority")
	b=fixture("",["luna","star_boy","siren","guardian","antropy"])
	b.s.enemies=[]
	for i in 12:b.spawn_enemy({"kind":"grunt","hp":1000000 if i<5 else 1})
	b.cast("luna")
	check(last_event(b,"skill").targets.size()==5,"unreached weak enemies do not extend luna")
	# Luna's basic-attack doubling and the skill's 16/30 factors are separate.
	for row in [[false,1.0,1.0],[false,.4,2.0],[true,1.0,1.35],[true,.4,2.7]]:
		b=fixture("",["luna","star_boy","siren","guardian","antropy"])
		b.s.enemies=[]
		var foe=b.spawn_enemy({"kind":"boss" if row[0] else "grunt","hp":1000000})
		foe.hp=foe.maxHp*row[1]
		var initial=foe.hp
		var u=b.best_unit("luna")
		var power=b.combat_stats(u).damage
		var shot=b.fire(u,b.s.board.find(u),foe,null,b.combat_stats(u),1,false,false)
		b.apply_hit(shot)
		near(initial-foe.hp,power*row[2],"luna basic threshold/boss factor "+str(row))
	b=fixture("",["luna","star_boy","siren","guardian","antropy"])
	b.s.enemies=[]
	var low_boss=b.spawn_enemy({"kind":"boss","hp":1000000});low_boss.hp=400000
	var ultimate_base=b.combat_stats(b.best_unit("luna")).damage
	b.cast("luna")
	near(400000-low_boss.hp,ultimate_base*30*1.35,"luna low-health boss skill is 30x*1.35, not 60x")
	print("OBS luna basic_factors normal=1 low_hp=2 boss=1.35 low_boss=2.7 ultimate_low_boss=30*1.35")

func library_baseline():
	var total=0
	for constellation in P.G.CONSTELLATIONS:total+=constellation.stars.size()
	check(total==67,"library 67 total stars")
	var p=P.create_profile(AT)
	p.cleared=6
	var outcomes=[]
	for attempt in 3:
		var j=P.new(":memory:",AT)
		j.value=p
		check(j.transact("begin",{"mode":"main","stage":1},AT).ok,"library replay begin")
		var token=j.value.active.token
		var receipt=j.transact("settle",{"token":token,"won":true,"round":6,"perfect":attempt>0},AT)
		check(receipt.ok,"library replay settle")
		check(receipt.get("star")!=null,"ordinary and perfect replay grant one star")
		var after=j.backup_text()
		check(not j.transact("settle",{"token":token,"won":true,"round":6},AT).ok,"duplicate settlement rejected")
		check(j.backup_text()==after,"duplicate settlement preserves reward state")
		outcomes.append({"perfect":attempt>0,"star":receipt.get("star"),"firstPerfect":receipt.get("firstPerfect")})
		p=j.value
	check(outcomes[0].firstPerfect==false and outcomes[1].firstPerfect==true and outcomes[2].firstPerfect==false,"perfect reward only first time")
	print("OBS library total=",total," replay_receipts=",P.encode(outcomes))

func readout_purity():
	for rule in ["empire","temple","ruins","canyon","moonlit"]:
		var b=fixture(rule)
		b.s.waveTime=10;b.s.time=10
		var before=b.serialize()
		var events=b.s.events.duplicate(true)
		for i in 50:
			b.rule_status()
			b.rule_cast_warning("siren")
			b.cast_preview("siren")
		check(b.serialize()==before and b.s.events==events,"rule/skill previews do not mutate state or RNG "+rule)

func _initialize():
	print("RULE_TEST seed=",SEED," step=0.05 engine=",Engine.get_version_info().string)
	chapter_mapping()
	empire()
	temple()
	ruins()
	canyon()
	luna()
	library_baseline()
	readout_purity()
	print("CHAPTER_RULES checks=",checks," errors=",problems)
	quit(1 if problems else 0)
