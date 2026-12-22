extends "res://ui/sheet.gd"
const Legal=preload("res://core/acknowledgements.gd")
const INDEX={"engine":"Godot Engine","credits":"엔진 구성 요소","terms":"오픈소스 라이선스","fonts":"글꼴"}
const ICONS={"engine":"crest","credits":"people","terms":"library","fonts":"quill"}
var pages=[]
var page_no=0
var section_id=""

func build():
	section_id=vm.get("section","")
	page_no=vm.get("number",0)
	if not INDEX.has(section_id):
		summary()
		return
	match section_id:
		"engine":pages=[[["Godot Engine",Engine.get_license_text()]]]
		"credits":pages=group(Legal.credits())
		"terms":pages=group(Legal.terms())
		"fonts":
			for id in Legal.FONTS:pages.append([[Legal.FONTS[id],Legal.font_text(id)]])
	page_no=clampi(page_no,0,maxi(pages.size()-1,0))
	frame(INDEX[section_id],"게임 정보    ·    %d / %d"%[page_no+1,pages.size()],696,856,{"fit":false})
	for record in pages[page_no]:
		y+=para(body,record[0],1,y,bw-6,18,GOLD,750).size.y+6
		y+=para(body,record[1],1,y,bw-6,15,WHITE,490).size.y+9
		divider()
	if pages.size()==1:primary("돌아가기")
	else:
		var h=fh-26.
		icbtn(foot,Rect2(0,9,h,h),"prev_notice","prev",turn.bind(-1),"button",22)
		btn(foot,Rect2(h+10,9,bw-(h+10)*2,h),"back_notice","돌아가기",dismiss,"gold")
		icbtn(foot,Rect2(bw-h,9,h,h),"next_notice","next",turn.bind(1),"button",22)
	end()

func summary():
	var version=ProjectSettings.get_setting("application/config/version","1.0")
	frame("게임 정보","드림위버   ·   v"+str(version),558,786)
	var w=minf(305.,bw*.80)
	var h=roundf(w*828./2100.)
	var loc=Vector2(bw*.5,y+h*.5)
	haze(body,loc.x,loc.y,w*1.06,h*1.3,Color("5093ee63"))
	image(body,A.icon("title"),A.center(loc,Vector2(w,h)))
	glint(body,loc.x,loc.y-3.,19,Color("b5eaff"),.82)
	y+=h+8.
	prose("하나의 정원에 모인 마흔두 동료와 함께해 주셔서 고맙습니다.",CREAM,17,MID,650,12)
	var status="다음 전투에서 측정" if app.pace.armed else ("결과 보기" if app.pace.report else "30초 동안 이 기기에서 측정")
	choice_row("pace","전투 성능",status,show_sheet.bind("pace"),false,"time")
	divider()
	var notes={
		"engine":"Godot "+Engine.get_version_info().string+"    ·    MIT",
		"credits":"프로젝트별 출처와 저작권 표시",
		"terms":"엔진이 사용하는 라이브러리",
		"fonts":"Pretendard · 고운바탕 · Cinzel · 주아"}
	for id in INDEX:
		choice_row("notice_"+id,INDEX[id],notes[id],show_sheet.bind("credits",{"section":id}),false,ICONS[id])
	primary("돌아가기")
	end()

## Splitting only at component boundaries keeps long texts grouped by
## name without laying out every copyright and license at once.
func group(entries):
	var slices=[]
	var part=[]
	var count=0
	for row in entries:
		var n=row[1].length()+row[0].length()+100
		if count>0 and count+n>5400:
			slices.append(part)
			part=[]
			count=0
		part.append(row)
		count+=n
	if part:slices.append(part)
	return slices

func turn(step):
	scroll_host.scroll_vertical=0
	vm.number=posmod(page_no+step,pages.size())
	refresh()

func uncovered():
	if not section_id:refresh()

