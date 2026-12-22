extends RefCounted
## Local explanations reference only verified questions from the current books.
## Imported or older mistakes stay reviewable even when their source text changed.
const PATH="res://data/lessons.json"
var notes=JSON.parse_string(FileAccess.get_file_as_string(PATH))
var subjects={}
var dictionary={}
var blank=RegEx.create_from_string("_{2,}|\\[\\s*\\]|\\(\\s*\\)")

func bind(archive):
	for i in archive.books.vocab.size():
		var row=archive.books.vocab[i]
		var uid="vocab:"+str(i)
		subjects[uid]={"kind":"vocab","original":row.w,"answer":row.m,"pair":row}
		add_word(row.m,row.w)
		if row.get("tw") and row.get("tm"):add_word(row.tm,row.tw)
	for coll in archive.books.collocation:
		var list=coll.get("quizzes",[coll])
		for j in list.size():
			var q=list[j]
			var uid="collocation:%d"%coll.id+(":"+str(j) if j else "")
			var pair=list[(j+1)%list.size()] if list.size()>1 else {}
			subjects[uid]={"kind":"collocation","original":q.question,"answer":q.answer,"pair":pair}
	for q in archive.quizzes:
		subjects[q.id]={"kind":"grammar","original":q.prompt,"answer":q.answer,"lesson":str(int(q.lectureId))}

func add_word(meaning,word):
	if not dictionary.has(meaning):dictionary[meaning]=[]
	if not word in dictionary[meaning]:dictionary[meaning].append(word)

func explain(q,pick=null):
	var key=q.get("id","")
	var source=subjects.get(key)
	if not source or q.get("kind")!=source.kind or source.original!=q.get("prompt") or source.answer!=q.get("answer"):return {}
	if pick==null:pick=q.get("selectedAnswer")
	var cards=[]
	var completed=""
	var repair=notes.corrections.get(q.answer,"")
	if q.kind=="vocab":
		var pair=source.pair
		if pick is String and pick!=q.answer and dictionary.has(pick):
			var terms=" / ".join(dictionary[pick].slice(0,3))
			cards.append(["고른 뜻과 연결되는 단어",terms+"   ·   "+pick])
		if pair.get("tw") and pick!=pair.get("tm"):
			cards.append(["혼동하기 쉬운 단어",pair.tw+"   ·   "+pair.tm])
	else:
		if repair:
			cards.append(["어색한 문장을 고쳐 쓰면",repair])
		elif blank.search(q.prompt):
			completed=blank.sub(q.prompt,q.answer,false)
			cards.append(["빈칸을 채운 문장",completed])
		elif q.kind=="grammar" and source.lesson=="2":
			completed=q.answer
			cards.append(["영어 어순으로 읽기",q.answer])
		if q.kind=="collocation":
			var pair=source.pair
			if pair and blank.search(pair.question):
				var line=blank.sub(pair.question,pair.answer,false)
				if pair.get("translation"):line+="\n"+pair.translation
				cards.append(["같은 표현이 쓰인 다른 예문",line])
		elif notes.clues.has(source.lesson):
			cards.append(["답을 고르는 단서",notes.clues[source.lesson]])
	return {"cards":cards,"completed":completed,"correction":repair}
