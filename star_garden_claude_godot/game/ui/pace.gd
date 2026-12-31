extends "res://ui/sheet.gd"
## Local display for the last requested sample, including short battles.
const QUALITY={"standard":"기본","low":"절전","high":"고화질"}
var sample
var graph

func build():
	var meter=app.pace
	sample=meter.report
	frame("전투 성능","이 기기에서만 확인",582,814,{"icon":"time"})
	if sample:
		stats()
		actions(["clear_result","지우기",discard,"button"],["arm","다시 측정 예약",arm])
	elif meter.armed or meter.active:
		var ready="다음 전투에서 측정합니다." if meter.armed else "전투 성능을 측정하고 있습니다."
		prose(ready,AQUA,19,LEFT,710,13)
		explanation()
		actions(["clear_result","측정 취소",discard,"button"],["confirm","확인",dismiss])
	else:
		section("전투 중 프레임을 측정합니다.")
		prose("다음 전투의 첫 30초 동안 프레임 간격을 한 번 측정합니다.",CREAM)
		explanation()
		primary("다음 전투 측정 예약",arm,"arm","gold","play",17)
	end()

func explanation():
	prose("결과는 설정의 게임 정보에서 확인할 수 있습니다. 30초 전에 전투가 끝나면 그때까지의 기록을 사용하며, 일시 정지와 메뉴 시간은 제외됩니다.",WHITE)
	divider()
	section("기록 범위")
	prose("프레임 간격, 해상도, 전투 설정만 기기에 임시로 보관하며 게임을 종료하면 삭제됩니다.",MUTE,15)

func arm():
	app.pace.arm()
	refresh()

func discard():
	app.pace.clear()
	refresh()

func resolution(v):
	return "%d × %d"%[v.x,v.y]

func data_row(k,v,col=WHITE):
	txt(body,k,Rect2(3,y,bw*.49,29),15,MUTE,585,LEFT)
	txt(body,v,Rect2(bw*.42,y,bw*.58-3,29),16,col,715,RIGHT)
	y+=30.

func stats():
	var stat=sample
	var where="스테이지 %02d"%stat.stage if stat.mode=="main" else mode_name(stat.mode)
	section(where,"%.1f초   ·   %s 프레임"%[stat.seconds,P.fmt(stat.frames)])
	if stat.frames>0:
		graph=plate(body,Rect2(0,y,bw,178),"dark")
		txt(graph,"평균 %.1f FPS"%stat.fps,Rect2(14,8,bw*.58,29),21,AQUA,795,LEFT)
		txt(graph,"한도 %d FPS"%stat.limit,Rect2(bw*.55,10,bw*.45-14,23),15,WHITE,600,RIGHT)
		var plot=layer(graph,Rect2(12,49,bw-24,113))
		plot.draw.connect(draw_chart.bind(plot))
		y+=190.
		data_row("중간 프레임 간격","%.2f ms"%stat.median)
		data_row("95%가 이 간격 이내","%.2f ms"%stat.p95)
		data_row("가장 긴 간격","%.2f ms"%stat.high)
		data_row("50 ms 초과","%d회"%stat.over_50,ROSE if stat.over_50 else AQUA)
	else:prose("전투 시간이 짧아 측정하지 못했습니다.",MUTE,16)
	divider()
	data_row("첫 전장 그리기","%.1f ms"%stat.first_ms if stat.first_ms else "—")
	data_row("화면 크기",resolution(stat.canvas))
	if stat.initial!=stat.last:data_row("처음 전장 크기",resolution(stat.initial))
	data_row("전장 그리기 크기",resolution(stat.last))
	data_row("화질과 배속",QUALITY[stat.quality]+("  ·  연출 줄임" if stat.reduced else "")+"  ·  %d배"%stat.simulation)
	if stat.changed:prose("측정 도중 화면 크기나 배속, 프레임 한도가 변경되었습니다. 표시된 값은 측정을 시작할 때의 설정입니다.",GOLD,15)
	space(7)
	prose("게임의 프레임 처리 간격을 기준으로 계산합니다. 실제 화면에 표시되는 시점과는 다를 수 있습니다.",MUTE,14)

func draw_chart(plot):
	var x=35.
	var w=plot.size.x-x
	var floor_y=plot.size.y-21.
	var bars=sample.bins
	if bars.is_empty() or sample.limit<1:return
	var maximum=maxf(sample.limit*1.11,bars.max()+1.)
	for v in [0.,30. if sample.limit<=60 else 60.,float(sample.limit)]:
		var y0=roundf(floor_y*(1.-v/maximum))
		A.draw_label(plot,str(roundi(v)),Vector2(x-8,y0),13,MUTE,630,"body",2)
		plot.draw_line(Vector2(x,y0),Vector2(x+w,y0),Color(SKY,.26),1.)
	var step=w/bars.size()
	for j in bars.size():
		var value=bars[j]
		var h=clampf(floor_y*value/maximum,1.,floor_y)
		var r=Rect2(x+step*j+minf(2.,step*.18),floor_y-h,maxf(step-3.,step*.77),h)
		var col=AQUA if value>=sample.limit*.87 else GOLD if value>=sample.limit*.66 else ROSE
		plot.draw_rect(r,Color(col,.5))
		plot.draw_rect(Rect2(r.position,Vector2(r.size.x,minf(3.,h))),col)
	A.draw_label(plot,"시작",Vector2(x,floor_y+14),13,MUTE,580,"body",0)
	A.draw_label(plot,"%.1f초"%sample.seconds,Vector2(x+w,floor_y+14),13,MUTE,580,"body",2)

