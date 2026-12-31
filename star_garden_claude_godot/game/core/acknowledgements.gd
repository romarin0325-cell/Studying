extends RefCounted
## Pull notices from the binary being run. These work equally in an APK, an
## exported desktop game and the editor. Font notices accompany the fonts.
const FONTS={"Pretendard":"Pretendard","GowunBatang":"고운바탕","Cinzel":"Cinzel","Jua":"주아","GardenStudy":"Garden Study · Noto Sans JP 글자 모음"}

static func font_text(id):
	return FileAccess.get_file_as_string("res://fonts/"+id+"-OFL.txt")

static func credits():
	var entries=[]
	for component in Engine.get_copyright_info():
		var blocks=PackedStringArray()
		for part in component.parts:
			blocks.append("  •  ".join(part.files)+"\n"+"\n".join(part.copyright)+"\n"+part.license)
		entries.append([component.name,"\n\n".join(blocks)])
	return entries

## 큰 그림을 또렷하게 늘리는 셰이더(ui/crisp.gdshaderinc)가 AMD의 공개 방식을 옮겨 쓴다.
const FSR="""큰 그림을 또렷하게 확대하는 데 사용합니다.

Copyright (c) 2021 Advanced Micro Devices, Inc. All rights reserved.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."""

static func terms():
	var entries=[["AMD FidelityFX Super Resolution 1.0",FSR]]
	var licenses=Engine.get_license_info()
	var names=licenses.keys()
	names.sort()
	for n in names:entries.append([n,licenses[n]])
	return entries

## 배경음악은 생성형 AI로 만들었다. 출처를 숨기지 않고 화면에 그대로 적는다.
static func music(scores):
	var names=PackedStringArray()
	for key in scores.renewal:names.append(scores.renewal[key].name)
	return [["새 배경음악","Google의 음악 생성 모델 Lyria 4와 Lyria 3 Clip으로 만들고, 반복 구간과 음량을 편집했습니다. 음원에는 AI 생성물임을 나타내는 SynthID 워터마크가 들어 있습니다.\n\n"+" · ".join(names)],
		["원작 배경음악","웹 버전에서 사용하던 3곡입니다. Google Lyria로 생성했습니다."],
		["효과음","게임을 위해 직접 합성했습니다. \"두 번째 무리\" 신호의 뿔나팔과 UR 필살기를 맺는 관현악 소리는 Lyria 3 Clip으로 생성했습니다."]]

static func full_text():
	var items=PackedStringArray()
	items.append("Godot Engine "+Engine.get_version_info().string+"\n\n"+Engine.get_license_text())
	for label in ["Godot Engine third-party components","Godot Engine third-party licenses"]:
		items.append(label)
		for row in credits() if label.ends_with("components") else terms():
			items.append(row[0]+"\n\n"+row[1])
	for id in FONTS:items.append(FONTS[id]+"\n\n"+font_text(id))
	return "\n\n─────────────────────────────────────\n\n".join(items)
