extends "res://dev/harness.gd"
var local
var seen={}
var response=[]
var tested=0
var pairs=0
var repaired=0
var filled=0

func check_one(q):
	tested+=1
	var pick=q.options.filter(func(x):return x!=q.answer)[0]
	var sheet=local.explain(q,pick)
	expect(not sheet.is_empty() and not sheet.cards.is_empty(),"linked "+q.id)
	if not sheet:return
	expect(not seen.has(q.id),"unique source "+q.id)
	seen[q.id]=true
	var old=q.duplicate()
	old.prompt+=" (older text)"
	expect(not local.explain(old,pick),"unmatched prompt "+q.id)
	old=q.duplicate()
	old.answer=pick
	expect(not local.explain(old,pick),"unmatched answer "+q.id)
	if q.kind=="vocab":
		expect(sheet.cards[0][1].contains(pick) and sheet.cards[0][0]=="고른 뜻과 연결되는 단어","choice lookup "+q.id)
		var partial=local.explain(q)
		expect(not partial.cards.any(func(r):return r[0]=="고른 뜻과 연결되는 단어"),"no invented pick")
	else:
		if sheet.correction:
			expect(sheet.correction!=q.answer and not sheet.completed,"bad sentence corrected")
			repaired+=1
		else:
			expect(sheet.completed.contains(q.answer) and not local.blank.search(sheet.completed),"filled "+q.id)
			filled+=1
		if q.kind=="grammar":expect(sheet.cards[-1][0]=="답을 고르는 단서","grammar "+q.id)
		else:
			expect(sheet.cards.size()==2 and sheet.cards[1][1]!=sheet.completed,"second cloze "+q.id)
			pairs+=1

func run(host):
	setup(host)
	ar.directory=""
	local=app.tutor.local
	for i in ar.books.vocab.size():check_one(ar.question("vocab",i))
	for i in ar.books.collocation.size():
		for j in ar.books.collocation[i].quizzes.size():check_one(ar.question("collocation",i,j))
	for q in ar.quizzes:check_one(q)
	expect(tested==local.subjects.size(),"all variants")
	expect(repaired==4 and pairs==520 and filled==866,"coverage")
	expect(not app.tutor.online,"local mode")
	app.tutor.set_secret("not-a-real-key")
	app.tutor.explain(ar.quizzes[0],func(status,body):response.append([status,body]))
	expect(app.tutor.secret=="" and response and response[0][1]=="" and app.tutor.get_http_client_status()==HTTPClient.STATUS_DISCONNECTED,"offline without credentials or connection")
	out.append({"reviewed":tested,"repaired":repaired,"matched_sentences":filled,"alternate_examples":pairs,"lectures":local.notes.clues.size()})
	await flush()
	await click("library","library",true)
	await click("shelf/3","library",true)
	var abnormal=ar.quizzes.filter(func(q):return local.notes.corrections.has(q.answer))
	for q in [ar.question("vocab",0),ar.question("collocation",0,0),ar.quizzes[26],abnormal[0]]:
		var pick=q.options.filter(func(v):return v!=q.answer)[0]
		ar.answer(q,pick)
		ui.shelf_refresh()
		await flush()
		await click("mistake/0","tutor",true)
		expect(not ui.lesson.is_empty() and ui.q.id==q.id,"selected note "+q.id)
		await shot("explain-"+("fix" if ui.lesson.get("correction") else q.kind))
		await click("retry_mistake","question")
		await pick(true)
		await click("continue","library")
		expect(not ar.p.learning.mistakes,"mastered")
	finish("lessons")
