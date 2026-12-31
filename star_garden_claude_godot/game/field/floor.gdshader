shader_type canvas_item;
render_mode unshaded;
// 장소 그림 한 장 위에 길과 칸을 얹는다. 길과 칸은 수식으로 그려 어떤 해상도에서도 선이 또렷하다.
// 필살기의 범위도 바닥이 직접 말한다: 길 전체 = 모든 적, 칸 전체와 테두리 = 아군 전체.
uniform bool sdr = false;
uniform vec4 frame = vec4(-45., -22., 810., 810.); // 그림이 전장 좌표에서 차지하는 자리
uniform vec3 wash = vec3(1.);      // 그림에 곱하는 색 (밤, 새벽)
uniform float fade_ = 0.;          // 그림을 밋밋하게 누르는 정도
uniform vec3 road = vec3(.55, .80, .93);
uniform vec3 road_line = vec3(1.);
uniform float road_a = .78;
uniform vec3 tile = vec3(1.);
uniform vec3 tile_low = vec3(.78, .89, .98);
uniform vec3 tile_line = vec3(1.);
uniform float tile_a = .62;
uniform vec3 shade = vec3(.13, .23, .46);
uniform float shade_a = .22;
uniform sampler2D stone : filter_linear_mipmap, repeat_enable;   // 빨강=대리석 결, 초록=돌 표면, 파랑=나뭇잎 그늘
uniform sampler2D inlay : filter_linear_mipmap, repeat_disable;  // 칸에 새긴 무늬. 빨강=테두리와 잎, 초록=가운데 꽃
uniform vec2 motif = vec2(0.);     // 무늬 네 벌 가운데 이 장이 쓰는 자리
uniform int plain = 0;             // 달빛 칸처럼 다른 표시가 올라가는 칸은 가운데 꽃을 비운다
uniform vec3 groove = vec3(.42, .52, .78);
uniform float carve = .5;          // 새긴 깊이
uniform float worn = 1.;           // 돌결의 세기
uniform vec3 leaf = vec3(.74, .82, .98); // 나뭇잎 그늘이 곱하는 색
uniform vec3 sunlit = vec3(1.03, 1.02, .99);
uniform float leaf_a = .6;
uniform vec4 moons[6];             // 달빛 자리: 칸의 열과 행, 차오른 정도, 초승달이 보이는 정도
uniform int moon_n = 0;
uniform vec3 moon_stone = vec3(.72, .80, 1.);
uniform vec3 moon_line = vec3(.40, .52, 1.);
uniform vec3 moon_glow = vec3(.30, .40, .80);
uniform float phase = 0.;
uniform float danger = 0.;
uniform float dim = 0.;            // 필살기 동안 바닥이 가라앉는 정도
uniform vec3 mood = vec3(.10, .13, .30);
uniform vec4 road_fx = vec4(1., 1., 1., 0.);  // 색, 세기
uniform vec4 road_at = vec4(360., 424., 0., 140.); // 퍼지는 중심, 앞선, 꼬리 길이
uniform vec4 tile_fx = vec4(1., 1., 1., 0.);
uniform vec4 tile_at = vec4(360., 424., 0., 140.);
uniform vec4 bless[5];             // 이어지는 아군 강화의 색과 세기
uniform int blessings = 0;
uniform vec4 hex[2];               // 적에게 이어지는 상태. 길 바깥 가장자리를 두른다
uniform int hexes = 0;
varying vec2 at;

void vertex() { at = UV; }

vec3 show(vec3 c) {
	c = max(c, vec3(0.));
	return sdr ? c : mix(c * 12.92, 1.055 * pow(c, vec3(1. / 2.4)) - .055, step(vec3(.0031308), c));
}
vec3 keep(vec3 c) {
	c = max(c, vec3(0.));
	return sdr ? min(c, vec3(1.)) : mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(vec3(.04045), c));
}
float box(vec2 q, vec2 h, float r) {
	vec2 d = abs(q) - h + r;
	return length(max(d, vec2(0.))) + min(max(d.x, d.y), 0.) - r;
}
float fill(float d, float w) { return 1. - smoothstep(-w, w, d); }
float line(float d, float half_, float w) { return 1. - smoothstep(half_ - w, half_ + w, abs(d)); }
const vec2 SUNWARD = vec2(-.6, -.8);         // 빛은 늘 왼쪽 위에서 든다
// 둥근 네모의 바깥을 향한 방향. 돌 턱과 칸의 모서리에 빛을 준다.
vec2 facing(vec2 q, vec2 h, float r) {
	vec2 d = abs(q) - h + r;
	vec2 n = min(d.x, d.y) > 0. ? normalize(d) : (d.x > d.y ? vec2(1., 0.) : vec2(0., 1.));
	return n * sign(q);
}

void fragment() {
	vec2 p = frame.xy + at * frame.zw;
	float w = max(fwidth(p.x), .4) * .75;
	vec3 c = show(texture(TEXTURE, UV).rgb);
	float g = dot(c, vec3(.3, .59, .11));
	c = mix(c, vec3(g), fade_ * .35);
	c *= wash;

	vec2 q = p - vec2(360., 424.);
	float outer = box(q, vec2(320., 318.), 46.);
	float inner = box(q, vec2(249., 247.), 20.);
	float on_road = fill(outer, w) * (1. - fill(inner, w));

	// 길. 바닥에 놓인 납작한 띠라서 바깥으로 짧은 그림자만 진다.
	float drop = exp(-max(outer, 0.) * max(outer, 0.) / 190.) * (1. - fill(outer, w));
	float well = exp(-min(inner, 0.) * min(inner, 0.) / 120.) * fill(inner, w);
	c = mix(c, c * mix(vec3(1.), shade, .72), (drop * .62 + well * .42) * shade_a * 2.);
	float mid = min(-outer, inner) / 36.;      // 길 안에서 가장자리 0, 한가운데 1
	vec3 way = road * mix(.955, 1.03, smoothstep(0., .9, mid));

	// 길을 따라가는 좌표. 왼쪽 위에서 출발해 시계 방향으로 돈다.
	float side; float u; float v;
	if (abs(q.x) * .994 > abs(q.y)) {
		if (q.x > 0.) { side = 1.; u = q.y; v = 284. - q.x; } else { side = 3.; u = -q.y; v = q.x + 284.; }
	} else {
		if (q.y < 0.) { side = 0.; u = q.x; v = q.y + 282.; } else { side = 2.; u = -q.x; v = 282. - q.y; }
	}
	// 두 줄로 엇갈려 놓은 판석. 돌마다 밝기가 조금씩 다르고, 모서리에서는 비스듬히 맞물린다.
	float row_ = step(0., v);
	float su = u / 47.333 + row_ * .5;
	float sk = floor(su);
	float sf = (su - sk - .5) * 47.333;
	float mitre = abs(abs(q.x) * .994 - abs(q.y)) * .709;
	float seam = min(23.67 - abs(sf), abs(v));
	seam = mix(seam, min(seam, mitre), step(246., min(abs(q.x), abs(q.y))));
	float one = fract(sin(dot(vec3(side + 1., row_, sk), vec3(12.99, 78.23, 37.72))) * 437.58);
	float rough_ = 0.;
	if (worn > .001) rough_ = texture(stone, (p + one * vec2(211., 347.)) / 330.).g - .5;
	way *= 1. + ((one - .5) * .085 + rough_ * .17) * worn;
	float joint = fill(seam - .9, w * 1.2);
	way = mix(way, way * mix(vec3(1.), shade, .62), joint * .46);
	way += vec3(.055) * worn * (1. - joint) * fill(seam - 2.5, w * 1.4);
	c = mix(c, way, on_road * road_a);

	// 방향 화살표
	float step_ = 62.;
	float k = floor(u / step_ + .5);
	float local = u - k * step_;
	float along = (side * 568. + k * step_ + 284.) / 2272.;
	float beat = fract(along * 5. - phase * .42);
	float glow = .26 + .74 * pow(max(1. - beat, 0.), 5.);
	float chev = line(local + abs(v) * .86 - 6., 3.1, w) * (1. - smoothstep(13. - w, 13. + w, abs(v))) * step(abs(k), 3.5);
	c = mix(c, road_line, chev * glow * .92 * on_road);
	// 길 양쪽의 둥근 돌 턱. 빛을 받는 쪽은 밝고 반대쪽은 어두우며, 안쪽 길에 짧은 그림자를 드리운다.
	float edge_out = outer + 4.4;              // 턱의 한가운데가 0
	float edge_in = inner - 4.4;
	bool rim_out = abs(edge_out) < abs(edge_in);
	float across = clamp((rim_out ? edge_out : edge_in) / 4.2, -1., 1.);
	vec2 n = rim_out ? facing(q, vec2(320., 318.), 46.) : facing(q, vec2(249., 247.), 20.);
	float lit_ = dot(n, SUNWARD) * across;
	float curb = line(rim_out ? edge_out : edge_in, 4.2, w);
	float cast = rim_out ? smoothstep(-13., -8., outer) * max(dot(n, SUNWARD), 0.) : smoothstep(13., 8., inner) * max(-dot(n, SUNWARD), 0.);
	c = mix(c, c * mix(vec3(1.), shade, .8), cast * on_road * (1. - curb) * .42 * worn);
	vec3 kerb = mix(road_line, road, .10 + .10 * across * across) * (1. + lit_ * .20 * worn);
	c = mix(c, kerb, curb * .97);
	c = mix(c, road * mix(vec3(.62), shade, .3), (line(outer + 9., .75, w) + line(inner - 9., .75, w)) * .50);

	// 칸
	vec2 cell = (p - vec2(180., 244.)) / 90.;
	vec2 id = floor(cell + .5);
	vec2 o = (cell - id) * 90.;
	float valid = step(max(abs(id.x - 2.), abs(id.y - 2.)), 2.1);
	float chip = box(o, vec2(41.5), 11.);
	float under_ = box(o - vec2(0., 3.4), vec2(41.5), 11.);
	c = mix(c, c * mix(vec3(1.), shade, .80), valid * (exp(-max(under_, 0.) * max(under_, 0.) / 34.) * (1. - fill(chip, w))) * shade_a * 1.9);
	float odd = mod(id.x + id.y, 2.);
	vec3 glass = mix(tile, tile_low, clamp((o.y + 42.) / 84., 0., 1.) * .8 + odd * .16);
	float lip = fill(chip, w) * (1. - fill(box(o + vec2(0., 3.2), vec2(41.5), 11.), w));
	float on_tile = valid * fill(chip, w);
	// 대리석 결은 칸마다 다른 자리에서 떼어 오고, 무늬는 왼쪽 위에서 드는 빛을 기준으로 새긴다.
	if (worn > .001) {
		glass *= 1. + (texture(stone, (o + id * vec2(137., 211.)) / 360.).r - .59) * .62 * worn;
		vec2 cut = clamp(o / 83. + .5, vec2(.006), vec2(.994)) * .5 + motif;
		vec2 lean = vec2(.0052, .0062);
		float bloom = odd * float(1 - ((plain >> int(id.y * 5. + id.x)) & 1));
		vec2 most = vec2(1., bloom);
		float deep = dot(texture(inlay, cut).rg, most);
		float wall = dot(texture(inlay, cut - lean).rg - texture(inlay, cut + lean).rg, most);
		glass = mix(glass, groove, clamp(deep, 0., 1.) * carve * .42);
		glass *= 1. + wall * carve * .20;
	}
	c = mix(c, glass, on_tile * tile_a);
	c = mix(c, mix(tile_low, shade, .34), valid * lip * .52);
	// 칸의 깎인 모서리. 위와 왼쪽은 빛나고 아래와 오른쪽은 가라앉는다.
	float slant = dot(facing(o, vec2(41.5), 11.), SUNWARD);
	c *= 1. + valid * line(chip + 2.6, 2.1, w * 1.6) * slant * .16 * worn;
	c = mix(c, tile_line, valid * line(chip + 1.1, .8, w) * (.50 + .40 * max(slant, 0.)));
	// 네 칸이 만나는 자리에 박은 마름모 조각
	vec2 x = (fract((p - vec2(225., 289.)) / 90. + .5) - .5) * 90.;
	float in_grid = step(max(abs(p.x - 360.), abs(p.y - 424.)), 150.);
	float gem = (abs(x.x) + abs(x.y) - 7.6) * .707;
	vec3 stud = mix(road, tile_line, .42) * (1. + .22 * dot(sign(x) * .707, SUNWARD) * worn);
	c = mix(c, c * mix(vec3(1.), shade, .7), in_grid * fill(gem - 1.6, 1.4) * .35);
	c = mix(c, stud, in_grid * fill(gem, w) * .95);

	// 달빛 자리. 돌이 달빛을 머금어 푸르게 밝아지고 가운데에는 자개 초승달이 박혀 있다. 돌결은 그대로 비친다.
	for (int i = 0; i < moon_n; i++) {
		vec4 m = moons[i];
		if (valid < .5 || abs(id.x - m.x) + abs(id.y - m.y) > .1) continue;
		float vein = dot(glass, vec3(.3, .59, .11)) / max(dot(mix(tile, tile_low, .5), vec3(.3, .59, .11)), .01) - 1.;
		vec3 wet = moon_stone * (1. + clamp(vein, -.4, .4) * .9) + moon_glow * exp(-dot(o, o) / 760.) * .20;
		c = mix(c, wet, on_tile * m.z * .84);
		c += moon_glow * exp(min(chip, 0.) / 5.) * on_tile * m.z * .16;
		c = mix(c, moon_line, line(chip + 1.7, 1.6, w) * m.z);
		vec2 r = vec2(.969 * o.x - .247 * o.y, .247 * o.x + .969 * o.y);
		vec2 hollow = r - vec2(9.6, -4.4);
		float disc = length(r) - 20.;
		float bite = 17.2 - length(hollow);
		float moon = max(disc, bite);
		vec2 nrm = disc > bite ? r / max(length(r), .01) : -hollow / max(length(hollow), .01);
		float sun = dot(nrm, vec2(-.384, -.923));
		float shown = m.z * m.w;
		vec3 pearl = mix(vec3(.90, .94, 1.), vec3(1., .985, .94), .5 + .5 * sin(dot(r, vec2(.24, .15)) + vein * 9.));
		pearl *= 1. - sun * line(moon + 2., 1.9, w * 1.8) * .20;          // 파낸 자리라서 빛을 받는 쪽 턱이 그늘진다
		c += moon_glow * exp(-max(moon, 0.) / 5.5) * shown * (.30 + .06 * sin(phase * 2.1 + m.x * 1.7 + m.y));
		c = mix(c, moon_line * .72, line(moon - .5, 1., w) * shown * .55);
		c = mix(c, pearl, fill(moon, w) * shown);
	}

	// 머리 위 나무에서 떨어지는 그늘. 왼쪽 위가 짙고 오른쪽 아래로 갈수록 트인다. 바람에 천천히 흔들린다.
	if (leaf_a > .001) {
		vec2 sway = vec2(sin(phase * .42), sin(phase * .31 + 1.3)) * 4.5;
		float low = texture(stone, (p + sway) / 560.).b;
		float tall = texture(stone, (p.yx + sway * .5 + vec2(190., 70.)) / 830.).b;
		float cover = smoothstep(-330., 330., dot(q, vec2(-.72, -.69)));
		float s = clamp(low * .74 + tall * .42 - .10, 0., 1.) * mix(.30, 1., cover);
		float ground = fill(outer - 6., 10.);
		c = mix(c, c * leaf, s * leaf_a * ground);
		c *= mix(vec3(1.), sunlit, (1. - s) * ground);
	}

	// 필살기가 길을 훑는 빛. 중심에서 퍼지는 앞선이 지나간 자리가 물든다.
	if (road_fx.a > .001) {
		float d = distance(p, road_at.xy);
		float lead = smoothstep(road_at.z + 4., road_at.z - 8., d);
		float tail = smoothstep(road_at.z - road_at.w, road_at.z - 6., d);
		float lit = on_road * lead * (.46 + .54 * tail) * road_fx.a;
		c = mix(c, road_fx.rgb * mix(.86, 1.12, smoothstep(.0, .8, mid)), lit * .86);
		c += road_fx.rgb * on_road * lead * tail * road_fx.a * .35;
		c = mix(c, vec3(1.), on_road * road_fx.a * line(d - road_at.z + 5., 5., 4.) * .85);
	}

	if (tile_fx.a > .001) {
		float d = distance(p, tile_at.xy);
		float lead = smoothstep(tile_at.z + 4., tile_at.z - 14., d);
		float tail = smoothstep(tile_at.z - tile_at.w, tile_at.z - 6., d);
		c = mix(c, tile_fx.rgb, on_tile * lead * (.22 + .60 * tail) * tile_fx.a);
		c = mix(c, vec3(1.), valid * line(chip + 1.6, 1.8, w) * lead * tile_fx.a * .9);
	}

	// 필살기 동안 바닥이 가라앉는다. 그림과 길, 칸이 함께 어두워져 이펙트가 앞으로 나온다.
	if (dim > .001) {
		float far = smoothstep(120., 470., length(q * vec2(1., .94)));
		vec3 low_ = mix(c * mix(vec3(.52), mood * 1.9, .62), mood * .62, .30 + .26 * far);
		c = mix(c, low_, dim);
	}

	// 이어지는 아군 강화. 칸 묶음을 두르는 띠가 강화마다 한 줄씩 늘어난다.
	for (int i = 0; i < blessings; i++) {
		float n = float(i);
		float r = box(q, vec2(236. - n * 5.6), 20. - n * 1.5);
		float turn = atan(q.y, q.x) / TAU + .5;
		float run = pow(max(sin((turn * 2. - phase * .30 + n * .37) * TAU) * .5 + .5, 0.), 6.);
		float strip = line(r, 2.0, w);
		float haze = exp(-r * r / 90.);
		vec3 hue = bless[i].rgb;
		c = mix(c, hue * .42, haze * bless[i].a * .34);
		c = mix(c, mix(hue, vec3(1.15), run * .85), strip * bless[i].a);
		c += hue * haze * run * bless[i].a * .40;
	}

	for (int i = 0; i < hexes; i++) {
		float n = float(i);
		float r = outer + 12. + n * 7.;
		float turn = atan(q.y, q.x) / TAU + .5;
		float run = pow(max(sin((turn * 3. + phase * .34 + n * .3) * TAU) * .5 + .5, 0.), 5.);
		vec3 hue = hex[i].rgb;
		c = mix(c, hue * .5, exp(-r * r / 220.) * on_road * hex[i].a * .42);
		c = mix(c, mix(hue, vec3(1.15), run * .8), line(r, 1.9, w) * hex[i].a);
	}

	float edge = max(abs(p.x - 360.) / 360., abs(p.y - 390.) / 390.);
	c = mix(c, vec3(.96, .16, .30), smoothstep(.62, 1.02, edge) * danger * .52);
	COLOR = vec4(keep(c), 1.);
}
