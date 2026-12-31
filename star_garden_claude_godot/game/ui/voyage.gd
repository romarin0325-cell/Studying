extends RefCounted
## Snapshot for the lobby and the resume sheet. The current encounter owns
## its deck, crit rate, boss pool and stage even as the account changes.
const P=preload("res://profile/journal.gd")

static func read(p):
	var a=p.active
	var stage=a.stage if a else P.goal_stage(p)
	var goal="다음 모험  ·  %02d"%stage if p.cleared<P.C.MAIN_STAGES else "퍼펙트 도전  ·  %02d"%stage if not stage in p.perfect else "모든 스테이지 퍼펙트"
	var theme=P.chapters[stage-1]
	var note={"mode":"main","stage":stage,"theme":theme,"deck":p.deck,"wave":1,"total":P.Battle.last_wave("main"),
		"boss":theme.bosses[0],"at":3,"pending":false,"live":false,"relics":p.equipped,"progress":goal}
	if not a:return note
	note.mode=a.mode
	note.total=P.Battle.last_wave(a.mode)
	note.relics=a.snapshot.artifacts if a.get("snapshot") else p.equipped
	if P.pending_draft(a):
		note.boss=""
		note.pending=true
		note.deck=a.draft
		note.progress="동료 선택  ·  %d / %d"%[a.draft.size(),P.TEAM]
		return note
	note.deck=a.deck
	var encounter=P.resume_battle(p) if a.get("run") else P.create_battle(p)
	if not encounter:
		note.progress="저장 확인 필요"
		note.boss=""
		return note
	var s=encounter.s
	note.theme=P.chapter_for(s)
	note.wave=s.wave
	var units="보스" if s.mode=="monthly" else "웨이브"
	note.progress="진행 중  ·  %s %d / %d"%[units,s.wave,note.total]
	for enemy in s.enemies:
		if enemy.boss and enemy.hp>0:
			note.at=s.wave
			note.boss=enemy.boss
			note.live=true
			return note
	var now=s.queue.any(func(e):return e.kind=="boss")
	var next=s.wave if now else s.wave+1 if s.mode=="monthly" else (s.wave/3+1)*3
	note.at=next
	note.boss=P.Battle.coming_boss(s,next) if next<=note.total else ""
	return note
