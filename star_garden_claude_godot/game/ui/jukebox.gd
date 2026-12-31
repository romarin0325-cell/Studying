extends "res://ui/sheet.gd"
## 음악 감상. 게임에서 쓸 음악 묶음(새 음악·원작 음악)을 고르고 곡을 하나씩 들어 볼 수 있다.
const SETS={"renewal":"새 음악","original":"원작 음악"}
const NOTES={"renewal":"장소와 상황에 따라 10곡이 흐릅니다.","original":"웹 원작에서 사용한 3곡이 흐릅니다."}
var rows={}

## 재생 중인 곡의 실제 소리 크기를 다섯 막대로 보여 준다.
class Bars extends Control:
	var band=[0.,0.,0.,0.,0.]
	var sound
	var still=false
	var color=Color.WHITE
	const EDGES=[50.,140.,380.,1100.,3200.,9000.]
	func _process(dt):
		if still or not sound:return
		for i in 5:
			var v=clampf((linear_to_db(maxf(.00001,sound.loudness(EDGES[i],EDGES[i+1])))+62.+i*4.)/44.,.0,1.)
			band[i]=lerpf(band[i],v,1.-exp(-dt*(26. if v>band[i] else 9.)))
		queue_redraw()
	func _draw():
		var w=size.x/5.
		for i in 5:
			var h=maxf(3.,size.y*(.35+.13*((i*2)%5) if still else band[i]))
			draw_rect(Rect2(i*w+w*.16,size.y-h,w*.62,h),color)

class Track extends Control:
	var sound
	var id=""
	var color=Color.WHITE
	var back_color=Color.BLACK
	func _process(_dt):queue_redraw()
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,size),back_color)
		var at=sound.progress(id) if sound else 0.
		draw_rect(Rect2(0,0,size.x*at,size.y),color)

func build():
	var sound=app.audio
	frame("음악 감상","별빛 정원 배경음악",560,840,{"icon":"sound"})
	section("게임에서 사용할 음악")
	tabs(body,Rect2(0,y,bw,46),SETS,sound.score,pick,16,"score_")
	y+=55.
	prose(NOTES[sound.score],MUTE,15,LEFT,540,8)
	if silent():prose(silent()+" 설정에서 켜면 바로 들을 수 있습니다.",ROSE,15,LEFT,620,8)
	section("수록곡","%d곡"%sound.SCORES[sound.score].size())
	var number=0
	for key in sound.SCORES[sound.score]:
		number+=1
		song(number,key,sound.SCORES[sound.score][key])
	primary("닫기",dismiss)
	end()

func song(number,key,data):
	var sound=app.audio
	var on=sound.preview==key
	var h=60.
	var b=click(body,Rect2(0,y,bw,h),"song_"+key,play.bind(key),"active" if on else "plate",{"lean":0.,"corner":8.})
	b.sound=""
	if on:
		var bars=Bars.new()
		bars.sound=sound
		bars.still=reduced
		bars.color=Day.ink(b,A.AQUA)
		place(b,bars,Rect2(17,17,30,26))
	else:txt(b,"%02d"%number,Rect2(10,0,44,h),20,MUTE,800,MID,"num")
	txt(b,data.name,Rect2(62,9,bw-122,25),17,CREAM,780,LEFT)
	txt(b,data.place,Rect2(62,33,bw-122,20),14,MUTE,560,LEFT)
	var disc=plate(b,Rect2(bw-50,(h-34)*.5,34,34),"teal" if on else "button",{"corner":17.,"lean":0.,"facet":0.})
	icon(disc,"pause" if on else "play",17.5 if on else 18.5,17,15,WHITE if on else SKY)
	if on:
		var line_=Track.new()
		line_.sound=sound
		line_.id=key
		line_.color=A.AQUA
		line_.back_color=Color(Day.ink(b,MUTE),.22)
		place(b,line_,Rect2(62,h-5,bw-124,2.5))
	y+=h+7.

# 소리가 나지 않는 까닭. 나는 상태면 빈 글자
func silent():
	if not p.settings.sound:return "사운드가 꺼져 있습니다."
	if float(app.prefs.get_value("audio","music",60))<=0.:return "배경음 크기가 0입니다."
	return ""

func play(key):
	if silent():
		app.toast(silent()+" 설정에서 켜 주세요.")
		return
	app.audio.listen("" if app.audio.preview==key else key)
	refresh()

func pick(id):
	if app.audio.score==id:return
	app.prefs.set_value("audio","score",id)
	app.save_prefs()
	app.audio.choose_score(id)
	refresh()
