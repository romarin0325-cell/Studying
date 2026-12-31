extends "res://tools/shots.gd"
## 화면에 실제로 뜬 글자를 읽어 표시 규칙을 지키는지 본다.
##   godot --path game --script res://tools/proof.gd -- profile=late size=390x844 bright figures words:이름
## figures: 동료 전원 × 1~5성 × 훈련 0·3·5단계 × 강화 0·7에서, 전투 정보 칸과 상세 창과 피해 숫자에 소수점이 붙는지
## words:이름  지금까지 본 화면의 글자를 out/이름.json에 남긴다
const LOOSE=["공격력","피해","초당","반경","전투력","골드","사거리","경로","장판"]
var heard={}
var numbers_read=0
var states=0
var bad={}
var fair={}
var share=[0,1]

func perform(op):
	match op.get_slice(":",0):
		"figures":
			var bits=op.split(":")
			if bits.size()>2:share=[int(bits[1]),int(bits[2])]
			await figures_()
		"heroes":await heroes_()
		"words":
			DirAccess.make_dir_recursive_absolute(out)
			var f=FileAccess.open(out.path_join(op.get_slice(":",1)+".json"),FileAccess.WRITE)
			f.store_string(JSON.stringify(heard))
			f.close()
		_:await super.perform(op)

func spoken(node,found=[]):
	for c in node.get_children():
		if c is CanvasItem and not c.visible:continue
		if c is Label and c.text:found.append(c.text)
		elif c is RichTextLabel and c.get_parsed_text():found.append(c.get_parsed_text())
		spoken(c,found)
	return found

## 소수점이 붙은 수 가운데 시간(초), 비율(%), 배수(배, ×)만 허용한다.
func read(where,lines):
	var decimal=RegEx.create_from_string("[\\d,]*\\d\\.\\d+")
	var whole=RegEx.create_from_string("\\d[\\d,]*")
	for line_ in lines:
		heard[line_]=heard.get(line_,0)+1
		numbers_read+=whole.search_all(line_).size()
		for m in decimal.search_all(line_):
			var after=line_.substr(m.get_end(),2).strip_edges()
			var before=line_.substr(maxi(0,m.get_start()-2),2).strip_edges().right(1)
			var ok=after.begins_with("초") or after.begins_with("%") or after.begins_with("배") or after.begins_with("만") or after.begins_with("억") or before in ["×","x","v"]
			var pot=fair if ok else bad
			var note=where+" | "+line_.replace("\n"," ")
			pot[note]=pot.get(note,0)+1

func floats():
	var fx=app.base.field.get("effects")
	if fx==null:return []
	return fx.floats.map(func(f):return str(f.text))

func figures_():
	# 몇 개로 나눠 동시에 돌릴 수 있다: figures:0:2 (둘 중 첫째 묶음)
	var heroes=app.P.H.keys()
	if share[1]>1:heroes=heroes.filter(func(id):return app.P.H.keys().find(id)%share[1]==share[0])
	app.close(true)
	for id in heroes:
		for enhance in [0,7]:
			app.close(true)
			app.store.value.active=null
			app.run=null
			for h in app.store.value.heroes:app.store.value.heroes[h].enhance=enhance
			var deck=[id]
			for other in ["zeke","rumi","jasmine","queen","flame_sage","star_boy"]:
				if deck.size()<5 and other not in deck:deck.append(other)
			app.store.value.deck=deck
			await perform("stage:12")
			# 쓰러지지 않는 적을 세워 웨이브가 끝나지 않게 한다.
			var b=app.run
			b.s.queue=[{"kind":"grunt","hp":60,"spawnIn":999.}]
			for at in [180,420,640,980,1330]:
				var foe=b.spawn_enemy({"kind":"grunt","hp":100000000})
				foe.progress=float(at)
				foe.speed*=.05
			for rank in range(1,6):
				for training in [0,3,5]:
					app.run.s.upgrades[id]=training
					await perform("board:%s*%d,%s*2,%s*3"%[id,rank,deck[1],deck[2]])
					await perform("pick:"+id)
					states+=1
					read("정보 칸 %s"%id,spoken(app))
					if training==3 and rank in [1,3,5]:
						app.open("unit_info",{"index":12,"id":id})
						await frames(6)
						read("전투 정보 창 %s"%id,spoken(app))
						app.back()
						await frames(3)
					read("피해 숫자 %s"%id,floats())
		print("HERO ",id," 상태 ",states," 숫자 ",numbers_read," 소수점 ",bad.size())
	for note in bad:print("DECIMAL ",bad[note]," ",note)
	print("FIGURES 동료 %d명, 전투 상태 %d가지, 읽은 숫자 %d개, 능력치 소수점 %d개"%[heroes.size(),states,numbers_read,bad.size()])
	var kinds={}
	for note in fair:
		var k=note.get_slice(" | ",1)
		kinds[k]=true
	print("ALLOWED 초·비율·배수 표기 %d가지, 예: %s"%[kinds.size()," / ".join(kinds.keys().slice(0,6))])
	if bad:failures+=1

## 동료 상세와 계산 창
func heroes_():
	app.close(true)
	app.store.value.active=null
	app.run=null
	for enhance in [0,3,7,10]:
		for h in app.store.value.heroes:app.store.value.heroes[h].enhance=enhance
		for id in app.P.H:
			await perform('+hero:{"id":"%s"}'%id)
			states+=1
			read("상세 창 %s"%id,spoken(app))
			if app.by_key("stats"):
				await tap("stats")
				read("계산 창 %s"%id,spoken(app))
			app.close(true)
			await frames(3)
	for note in bad:print("DECIMAL ",bad[note]," ",note)
	print("HEROES 창 %d개, 읽은 숫자 %d개, 능력치 소수점 %d개"%[states,numbers_read,bad.size()])
	if bad:failures+=1
