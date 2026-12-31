extends RefCounted
## 필살기 42종의 박자와 무대.
## at 타격 시각, life 전체 길이, scope 범위, hue 대표색, mood 무대 색, dim 바닥이 가라앉는 정도, from 파도가 시작하는 곳(0 전장 한가운데, 1 시전자)
## scope: all 모든 적 / team 아군 전체 / zone 실제 반경 / one 한 명 / pick 골라 벤다 / pull 한 점으로 끌어온다 / self 시전자
const ACT={
	"inferno":{"at":.62,"life":1.95,"scope":"all","hue":Color("ff5418"),"mood":Color("3c0a08"),"dim":.64,"from":0},
	"execute":{"at":.42,"life":1.80,"scope":"pick","hue":Color("8f4dff"),"mood":Color("12082e"),"dim":.74},
	"goddess":{"at":.60,"life":2.05,"scope":"all","team":true,"hue":Color("ffc531"),"mood":Color("2c2450"),"dim":.48,"from":1},
	"dividend":{"at":.56,"life":1.85,"scope":"all","hue":Color("f0285a"),"mood":Color("32061a"),"dim":.58,"from":0},
	"echo":{"at":.50,"life":1.85,"scope":"team","hue":Color("22aef2"),"mood":Color("06204a"),"dim":.54},
	"dream":{"at":.45,"life":2.75,"scope":"phases","hue":Color("22aef2"),"mood":Color("1a0d44"),"dim":.68},
	"royal":{"at":.30,"life":1.35,"scope":"one","hue":Color("ff5c9a"),"mood":Color("3a0d2a"),"dim":.48},
	"venomplague":{"at":.60,"life":1.95,"scope":"all","hue":Color("68cf34"),"mood":Color("0a2412"),"dim":.60,"from":0},
	"crush":{"at":.25,"life":1.95,"scope":"phases","hue":Color("9ccb3c"),"mood":Color("22200a"),"dim":.44},
	"ultimate_breath":{"at":.40,"life":1.35,"scope":"self","hue":Color("ffb41f"),"mood":Color("3a2406"),"dim":.42},
	"rewind":{"at":.62,"life":1.95,"scope":"all","hue":Color("7466ff"),"mood":Color("141040"),"dim":.66,"from":0},
	"singularity":{"at":.92,"life":2.15,"scope":"pull","hue":Color("4d7dff"),"mood":Color("050a2c"),"dim":.76},
	"fortune":{"at":.62,"life":1.90,"scope":"all","hue":Color("d42a4c"),"mood":Color("1c0726"),"dim":.62,"from":0},
	"glassfall":{"at":.66,"life":2.05,"scope":"all","hue":Color("ff74c4"),"mood":Color("1a1048"),"dim":.60,"from":0},
	"harmony":{"at":.46,"life":1.90,"scope":"team","hue":Color("ff86ba"),"mood":Color("4a2446"),"dim":.32},
	"ice_court":{"at":.58,"life":2.05,"scope":"all","hue":Color("58c4ff"),"mood":Color("08255c"),"dim":.56,"from":0},
	"vortex":{"at":.42,"life":1.35,"scope":"pull","hue":Color("38c9a0"),"mood":Color("0a2e2a"),"dim":.34},
	"combust":{"at":.44,"life":1.30,"scope":"all","hue":Color("ff8a24"),"mood":Color("3a1406"),"dim":.36,"from":1},
	"thunder":{"at":.34,"life":1.35,"scope":"all","hue":Color("ffd23a"),"mood":Color("1a1a44"),"dim":.44,"from":1},
	"trauma":{"at":.54,"life":1.55,"scope":"all","hue":Color("c04cf0"),"mood":Color("220a3c"),"dim":.44,"from":0},
	"awaken":{"at":.46,"life":1.50,"scope":"team","hue":Color("ffb22e"),"mood":Color("3a2408"),"dim":.30},
	"nightmare":{"at":.50,"life":1.40,"scope":"all","hue":Color("8d3df0"),"mood":Color("160630"),"dim":.50,"from":0},
	"lemonade":{"at":.36,"life":1.40,"scope":"team","hue":Color("ffd21f"),"mood":Color("4a3c08"),"dim":.18},
	"armageddon":{"at":.56,"life":1.45,"scope":"zone","hue":Color("ff5a26"),"mood":Color("34100a"),"dim":.38},
	"miracle_eclose":{"at":.52,"life":1.55,"scope":"self","hue":Color("6fd66a"),"mood":Color("143a1c"),"dim":.26},
	"expose":{"at":.34,"life":1.10,"scope":"all","hue":Color("ffc23d"),"mood":Color("2a2010"),"dim":.18,"from":1},
	"quake":{"at":.32,"life":1.15,"scope":"all","hue":Color("e29a3c"),"mood":Color("2e1c08"),"dim":.20,"from":1},
	"avalanche":{"at":.14,"life":1.30,"scope":"lap","hue":Color("7cc6ff"),"mood":Color("12305c"),"dim":.22},
	"gift":{"at":.58,"life":1.70,"scope":"team","hue":Color("34b873"),"mood":Color("0c2f2a"),"dim":.24},
	"dragon":{"at":.40,"life":1.25,"scope":"zone","hue":Color("ff5a22"),"mood":Color("36100a"),"dim":.24},
	"mirror":{"at":.30,"life":1.30,"scope":"one","hue":Color("9d86ff"),"mood":Color("1c1440"),"dim":.20},
	"applebomb":{"at":.30,"life":1.0,"scope":"self","hue":Color("ff4f4a"),"mood":Color("3a0e10"),"dim":.12},
	"requiem":{"at":.46,"life":1.25,"scope":"all","hue":Color("8f7bff"),"mood":Color("18123c"),"dim":.28,"from":0},
	"deathhand":{"at":.50,"life":1.35,"scope":"zone","hue":Color("a04cff"),"mood":Color("1c0834"),"dim":.32},
	"starfall":{"at":.30,"life":1.05,"scope":"one","hue":Color("ffcf3f"),"mood":Color("1c2450"),"dim":.12},
	"freeze":{"at":.34,"life":1.10,"scope":"all","hue":Color("7fd4ff"),"mood":Color("12305c"),"dim":.12,"from":1},
	"march":{"at":.36,"life":1.30,"scope":"team","hue":Color("7fa8ff"),"mood":Color("1a2450"),"dim":.10},
	"flurry":{"at":.18,"life":1.05,"scope":"pick","hue":Color("9a5cff"),"mood":Color("170a34"),"dim":.18},
	"haste":{"at":.38,"life":1.30,"scope":"team","hue":Color("3fb4ff"),"mood":Color("0c2a52"),"dim":.12},
	"plague":{"at":.34,"life":1.15,"scope":"all","hue":Color("a6c83a"),"mood":Color("20280a"),"dim":.12,"from":1},
	"bigshow":{"at":.42,"life":1.25,"scope":"all","hue":Color("ffb35c"),"mood":Color("2c1808"),"dim":.18,"from":0},
	"roulette":{"at":.44,"life":1.25,"scope":"all","hue":Color("ff62b0"),"mood":Color("2a0e34"),"dim":.14,"from":0},
	"solarflare":{"at":.44,"life":1.30,"scope":"all","hue":Color("ffb81f"),"mood":Color("3a2606"),"dim":.18,"from":0}
}
# 아군 전체에 이어지는 강화. 칸 묶음을 두르는 띠의 색
const BLESS={
	"radiance":Color("ffcf3a"),"awaken":Color("ff9a2e"),"echo":Color("22c2f5"),"harmony":Color("ff7fb6"),
	"haste":Color("4d9dff"),"march":Color("a9c4ff"),"festive":Color("34b873")
}
# 적에게 이어지는 상태. 길 가장자리를 두르는 띠의 색
const HEX={"winter":Color("7fdcff"),"venom":Color("86dd3f")}
# 한 동료에게만 이어지는 강화. 그 동료의 발밑에만 보인다
const OWN={"midnight":["cinderella",Color("ff74c4")],"trauma":["time_magician",Color("c04cf0")]}
const HUES={"echo":Color("22c2f5"),"radiance":Color("ffcf3a"),"awaken":Color("ff9a2e"),"harmony":Color("ff7fb6"),"haste":Color("4d9dff"),"march":Color("a9c4ff"),"festive":Color("34b873"),"winter":Color("7fdcff"),"venom":Color("86dd3f"),"midnight":Color("ff74c4"),"trauma":Color("c04cf0")}

# 필살기가 누구에게 닿는지 화면 어디서나 같은 말과 같은 색으로 알린다.
const REACH={
	"all":["전체 공격",Color("c8264e"),false],"team":["아군 강화",Color("27c3de"),true],"zone":["범위 공격",Color("ffab3d"),true],
	"one":["단일 공격",Color("7c46e4"),false],"pick":["연속 공격",Color("7c46e4"),false]
}
const KIN={"pull":"all","lap":"all","phases":"all","self":"team"}
const SPECIAL={"crush":["zone","범위 3연타"],"ultimate_breath":["zone","범위 공격"],"applebomb":["zone","폭탄 설치","폭탄"],"miracle_eclose":["team","변신","변신"],"lemonade":["team","아군 보호","보호"],"goddess":["all","전체·강화","전체·강화"],"dream":["all","전체 4연타"]}
# 세로 화면의 좁은 카드에 쓰는 두 글자
const SHORT={"all":"전체","team":"강화","zone":"범위","one":"단일","pick":"연속"}
static func reach_of(kind) -> Array:
	var word=""
	var key=ACT[kind].scope if ACT.has(kind) else "all"
	if SPECIAL.has(kind):
		key=SPECIAL[kind][0]
		word=SPECIAL[kind][1]
	key=KIN.get(key,key)
	var row=REACH[key]
	var brief=SPECIAL[kind][2] if SPECIAL.has(kind) and SPECIAL[kind].size()>2 else SHORT[key]
	return [word if word else row[0],row[1],row[2],key,brief]

const GRADE={"C":0,"R":1,"SR":2,"UR":3}
