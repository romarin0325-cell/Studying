shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// 전투 이펙트 전부가 쓰는 한 장의 셰이더.
// 그림 조각: COLOR.a에 2씩 더한 값이 칠하는 법이다. 0 그대로, 1 검은 바탕 그림, 2 빛 조각, 3 물건 조각.
//            UV의 2배수 자리에 지워진 정도(0~255)를 싣는다.
// 모양:      1x1 텍스처로 그리면 UV의 2배수 자리가 (첫째 값, 모양 번호*256 + 둘째 값)이 된다.
// 색은 화면에서 보이는 값으로 섞고 마지막에 한 번만 선형으로 돌린다. 밝은 바닥에서는 어두운 테두리가, 어두운 바닥에서는 빛이 남는다.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.;
uniform float cover : hint_range(0., 1.) = 1.;
uniform bool sdr = false;
uniform bool guard = false;
uniform vec4 faces[25];
varying vec4 tint;
varying vec2 board;

void vertex() {
	tint = COLOR;
	board = (MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy;
}

vec3 show(vec3 c) {
	c = max(c, vec3(0.));
	return sdr ? c : mix(c * 12.92, 1.055 * pow(c, vec3(1. / 2.4)) - .055, step(vec3(.0031308), c));
}
vec3 keep(vec3 c) {
	c = max(c, vec3(0.));
	return sdr ? min(c, vec3(1.)) : mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(vec3(.04045), c));
}
float hash(float n) { return fract(sin(n * 78.233) * 43758.5453); }

// 한 색에서 뽑은 다섯 단 물감: 깊은 테두리, 진한 색, 제 색, 옅은 색, 흰 심.
vec3 vivid(vec3 h) {
	float g = dot(h, vec3(.3, .59, .11));
	return clamp(mix(vec3(g), h, 1.55), vec3(0.), vec3(1.25));
}
vec3 dye(vec3 h, float t) {
	vec3 s = vivid(h);
	vec3 deep = s * s * .30;
	vec3 rich = s * mix(vec3(.62), vec3(.84), s);
	vec3 pale = mix(s, vec3(1.), .60);
	vec3 c = mix(deep, rich, smoothstep(0., .30, t));
	c = mix(c, s, smoothstep(.26, .52, t));
	c = mix(c, pale, smoothstep(.52, .78, t));
	return mix(c, vec3(1.24), smoothstep(.78, 1., t));
}

vec4 shape(float id, vec2 uv, float a, float b, vec3 h) {
	vec2 p = uv * 2. - 1.;
	float r = length(p);
	float aa = fwidth(r) + 1e-5;
	float t = .5;
	float m = 0.;
	float glow = 0.;
	if (id < 1.5) {
		// 1 고리. a 굵기, b 안쪽 빛
		float R = .86;
		float w = max(a * .5, aa * .9);
		float d = abs(r - R) / w;
		m = 1. - smoothstep(1. - min(aa / w, .9), 1., d);
		t = mix(.96, .46, smoothstep(.10, .72, d));
		glow = (r < R ? exp(-(R - r) * 9.) * b : exp(-(r - R) * 24.)) * .55 * (1. - m);
		glow *= smoothstep(1., .93, r);
	} else if (id < 2.5) {
		// 2 범위 원. a 차오른 정도, b 번쩍임
		float R = .975;
		float edge = 1. - smoothstep(aa * .6, aa * 1.8, abs(r - R + aa * 1.2) - .010);
		float ang = atan(p.y, p.x) / TAU;
		float dash = step(.42, fract(ang * 28. + clock * .16)) * (1. - smoothstep(aa * .4, aa * 1.4, abs(r - .90) - .008));
		float body = 1. - smoothstep(R - aa, R, r);
		float full = body * (1. - smoothstep(R * a - .02, R * a, r)) * step(.004, a);
		m = body * (.10 + .10 * smoothstep(.3, 1., r)) + full * (.20 + .34 * smoothstep(.25, 1., r / max(R * a, .01)));
		m = max(m, max(edge, dash * .8));
		t = mix(.44, .88, max(edge, dash * .6));
		m = mix(m, body * .92, b);
		t = mix(t, 1., b * .85);
	} else if (id < 3.5) {
		// 3 빛줄기. 왼쪽에서 오른쪽으로 달린다. a 머리, b 꼬리
		float u = uv.x;
		float span = max(a - b, .001);
		float s = clamp((u - b) / span, 0., 1.);
		float nose = clamp((a - u) / .05, 0., 1.);
		float w = mix(.10, 1., sqrt(s)) * sqrt(nose * (2. - nose));
		float n = texture(grain, vec2(uv.y * .5, u * .55 - clock * 1.7)).b;
		float d = abs(p.y) / max(w, .001);
		m = step(b, u) * step(u, a) * (1. - smoothstep(.44, .60, d + (n - .5) * .22));
		t = mix(1., .42, smoothstep(.13, .50, d));
		glow = step(b, u) * step(u, a) * exp(-d * d * 3.2) * .5 * (1. - m);
	} else if (id < 4.5) {
		// 4 초승달 베기. a 그어진 정도, b 사라진 정도
		float s = atan(p.y, p.x) / 1.95;
		float head = mix(-1.05, 1.25, a);
		float tail = mix(-1.25, 1.05, b);
		float T = .40 * pow(max(1. - s * s, 0.), .72);
		float x = (.95 - r) / max(T, .001);
		float n = texture(grain, vec2(r * 1.6, s * .16 + .3)).b;
		float body = smoothstep(-.01 - aa / max(T, .001), .02, x) * (1. - smoothstep(.55, 1.06, x + (n - .5) * .7));
		m = body * smoothstep(tail - .02, tail + .24, s) * (1. - smoothstep(head - .12, head, s)) * step(.004, T);
		t = mix(.20, mix(1., .32, smoothstep(.12, .92, x)), smoothstep(.0, .055, x));
	} else if (id < 5.5) {
		// 5 만화식 터짐. a 진행, b 씨앗
		float seed = b * 255.;
		float k = atan(p.y, p.x) / TAU * 15. + seed * 1.7;
		float cell = floor(k);
		float f = abs(fract(k) - .5) * 2.;
		float len = mix(.52, 1., hash(mod(cell, 15.) + seed));
		float R = mix(.30, .97, len * pow(1. - f, 1.35)) * smoothstep(-.25, .30, a);
		float hole = R * smoothstep(.22, 1., a);
		m = (1. - smoothstep(R - aa * 1.6, R, r)) * smoothstep(hole - aa * 1.4, hole + aa, r);
		t = mix(1., .40, smoothstep(.34, .96, r / max(R, .001) + a * .32));
	} else if (id < 6.5) {
		// 6 뭉게구름. a 흩어짐, b 씨앗
		vec2 o = vec2(b * 37., b * 91.) + vec2(0., -clock * .04);
		float n = texture(grain, p * .23 + o).a;
		float n2 = texture(grain, p * .23 + o + vec2(.018, .032)).a;
		float cut = texture(grain, p * .11 + o * 1.7).r;
		float f = (1. - r) * 1.5 + (n - .62) * .85 - .20;
		f = min(f, (cut - a * 1.14 + .10) * 1.6);
		// 가장자리를 풀어 종이 뭉치가 아니라 연기로 보이게 한다.
		m = smoothstep(0., .17, f) * mix(.70, .90, smoothstep(.10, .40, f));
		float lit = smoothstep(-.02, .06, (n - n2) * 1.5 - p.y * .10 - p.x * .05);
		t = mix(.36, .76, lit);
		t = mix(t * .80, t, smoothstep(.03, .22, f));
	} else if (id < 7.5) {
		// 7 집중선. a 안쪽 반지름, b 씨앗
		float seed = b * 255.;
		float k = atan(p.y, p.x) / TAU * 96.;
		float cell = floor(k);
		float h1 = hash(cell + seed * 3.1);
		float h2 = hash(cell * 1.7 + seed);
		float f = abs(fract(k) - .5) * 2.;
		float from = a + h2 * .42;
		float w = smoothstep(from, from + .75, r) * step(.52, h1);
		m = (1. - smoothstep(w * .9 - .02, w * .9 + .10, f)) * smoothstep(0., .06, w);
		t = .92;
	} else if (id < 8.5) {
		// 8 빛기둥. a 굵기, b 씨앗
		float x = abs(p.x) / max(a, .001);
		float n = texture(grain, vec2(p.x * .55 + b * 7., uv.y * .22 + clock * .9)).b;
		float fall = smoothstep(0., .40, uv.y);
		float foot = smoothstep(.80, 1., uv.y);
		x *= 1. - foot * .34;
		float cap = 1. - smoothstep(.955, 1., uv.y + x * x * .10);
		float d = x + (n - .5) * .30;
		m = (1. - smoothstep(.50, .58, d)) * fall * cap;
		t = mix(1., .46, smoothstep(.10, .46, d));
		glow = exp(-x * x * 2.6) * .55 * fall * cap * (1. - m) * smoothstep(1., .8, abs(p.x));
	} else if (id < 9.5) {
		// 9 네 갈래 별빛
		vec2 q = abs(p);
		float k = pow(q.x, .5) + pow(q.y, .5);
		float w = fwidth(k) + 1e-4;
		m = 1. - smoothstep(1. - w * 1.2, 1., k);
		t = mix(1., .52, smoothstep(.50, .98, k));
		glow = pow(max(1. - r * 1.25, 0.), 2.) * .55 * (1. - m);
	} else if (id < 10.5) {
		// 10 번지는 빛
		float f = pow(max(1. - r, 0.), 1.9);
		return vec4(mix(vivid(h), vec3(1.), f * f * .55) * f, f * mix(.12, .74, cover));
	} else if (id > 25.5) {
		// 26 회전하는 불덩어리. 바깥으로 밀리며 말려 올라가고 식은 가장자리부터 흩어진다.
		float angle = atan(p.y, p.x) + b * TAU;
		float phase = angle * 4. + r * 4. - a * 7.;
		vec2 sample_ = p * (.4 - a * .16) + vec2(b, .31 * a);
		float n = textureLod(grain, sample_, 2.2).r;
		float curl = .11 * sin(phase) + .07 * sin(phase * 2. + r * 2.) + .12 * (n - .5);
		float shell = .68 + curl - r;
		float t2 = max(.0, shell + n * .23 - a * .66);
		float split = smoothstep(.0, .04, t2);
		float alpha = smoothstep(.0, .031 + aa, shell) * split;
		vec3 rim = mix(vec3(.55, .042, .022), vec3(.26, .13, .17), a);
		vec3 lobe = mix(rim, vec3(.98, .16, .013), smoothstep(.035, .061, t2));
		lobe = mix(lobe, vec3(1., .58, .04), smoothstep(.090, .136, t2));
		lobe = mix(lobe, vec3(1.13, .92, .54), smoothstep(.18, .26, t2));
		lobe = mix(lobe, vec3(1.18, 1.15, 1.06), smoothstep(.43, .58, t2));
		return vec4(lobe * alpha, alpha);
	} else if (id > 24.5) {
		// 25 금빛 소용돌이. 틈이 회전하며 열리고 잔광이 가장자리로 빠진다.
		float phase = atan(p.y, p.x) + b * TAU;
		float u = phase * 3. - r * 10. + a * 8.;
		float swirl = .47 * sin(u) + .20 * sin(phase * 7. - a * 10. - r * 15.);
		float rad = r - .068 * swirl;
		float front = .20 + .53 * (1. - pow(1. - a, 3.));
		float dist = abs(rad - front);
		float flick = .45 + .55 * smoothstep(-.52, .7, sin(u + .45));
		float wing = abs(rad - front * .78 + sin(u) * .13);
		float rim = 1. - smoothstep(.018, .038 + aa, dist);
		float spiral = 1. - smoothstep(.035, .081 + aa, wing);
		m = max(rim * flick, spiral * flick);
		m = max(m, .7 * (1. - smoothstep(.0, .25, dist)) * flick);
		m *= 1. - smoothstep(.88, 1., r);
		t = .40 + .58 * max(rim, spiral * .81);
		glow = (.32 + .56 * flick) * (1. - smoothstep(.0, .46, dist)) * (1. - smoothstep(.84, .99, r));
	} else if (id > 23.5) {
		// 24 폭발. 바깥쪽의 불꽃과 안쪽으로 말리는 불씨는 서로 다른 속도로 분리된다.
		float angle = atan(p.y, p.x);
		float flow = b * TAU - a * 3.4;
		float v = sin(7. * angle + flow - r * 4.) + .56 * sin(12. * angle - flow + r * 8.);
		float teeth = pow(.5 + .5 * sin(19. * angle - r * 8. + flow + v * 1.2), 3.);
		float n = textureLod(grain, p * .62 / (.56 + .48 * a) + vec2(b, .25 * a), 1.).r;
		float front = (.16 + .79 * (1. - pow(1. - a, 3.))) * (.81 + v * .091 + teeth * .13);
		float shell = r + .25 * (.50 - n) * a;
		float edge = front - shell;
		float void_r = smoothstep(.13, .93, a) * 1.03;
		float split = smoothstep(void_r - .23, void_r + .01, shell + .09 * v + .17 * teeth);
		float cover_ = smoothstep(-aa, .038, edge) * split;
		float heat = smoothstep(.0, .24, edge + .09 * v + teeth * .15);
		vec3 red = mix(vec3(.64, .063, .043), vec3(1., .25, .035), smoothstep(.01, .05, edge));
		vec3 yellow = mix(vec3(.88, .37, .045), vec3(1., .76, .15), smoothstep(.01, .05, edge));
		vec3 hue = mix(red, yellow, smoothstep(.46, .63, h.g));
		hue = mix(hue, vec3(1., .78, .18), smoothstep(.12, .29, heat));
		hue = mix(hue, vec3(1.25, 1.13, .82), smoothstep(.60, .81, heat) * (1. - a * .63));
		cover_ *= 1. - smoothstep(.91, 1., r);
		float fire = (1. - smoothstep(.0, .19, abs(edge))) * (1. - a) * (1. - smoothstep(.83, 1., r));
		return vec4(hue * cover_ + h * fire * .48, cover_ + fire * .1);
	} else if (id > 22.5) {
		// 23 용의 숨결. 길이가 고정된 공간 속에서 유체의 앞선만 움직인다.
		// a는 앞선, b는 흐름의 위상. 밝은 심, 휘말리는 두 가닥, 가장자리 불티를 따로 계산한다.
		float x = uv.x;
		float u = x / max(.001, a);
		float travel = x * 14. - b * TAU * 3.;
		float flick = sin(travel) + .48 * sin(x * 27. - b * TAU * 5. + 1.24);
		float envelope = sin(PI * clamp(u, 0., 1.));
		float cross_ = p.y - envelope * (.082 * flick + .13 * sin(6. * x - TAU * b * 2.));
		vec2 flow = vec2(x * 2.25 - b * 2., cross_ * .54 + .5);
		float n = textureLod(grain, flow, .5).r;
		float n2 = textureLod(grain, flow * vec2(2., .78) + vec2(b * 1., .16), .5).b;
		float crown = smoothstep(.62, 1., u) * .23;
		float tip = sqrt(smoothstep(.0, .118, a - x));
		float wind = sin(x * 9.94 - b * TAU * 2. + 1.4) * .21 * envelope;
		float w = (.17 + .044 * x + .07 * flick * envelope + crown + .21 * (n - .5)) * tip;
		float d = abs(cross_ + wind);
		float aa_ = fwidth(p.y) * .77 + .006;
		// Two waves of curved fire peel off the main current. A channel of negative
		// space separates the hot flowing curls from the white centre.
		float strands = -1.;
		for (int i = 0; i < 2; i++) {
			float side = i == 0 ? -1. : 1.;
			float arc = x * 9.4 - b * TAU * 2. + side * 1.9;
			float cork = .32 * sin(arc) + .07 * sin(arc * 2. + side * x * 3.);
			float sweep = (.32 + cork + .095 * flick) * (envelope + .29 * crown);
			float offset = cross_ * side - sweep;
			float thick = (.094 + .051 * cos(arc - 1.1) + .086 * (n2 - .46)) * tip;
			thick *= smoothstep(.0, .12, x);
			strands = max(strands, thick - abs(offset));
			float fringe = abs(offset - (.21 + .13 * sin(arc)) * envelope);
			strands = max(strands, thick * .57 + (n - .54) * .12 - fringe);
		}
		float edge = max(w - d, strands);
		float mask = smoothstep(.0, aa_, edge) * smoothstep(.0, .016, x) * step(x, a);
		mask *= 1. - smoothstep(.86, 1., abs(p.y));
		float vein = abs(.48 * w + .058 * flick - d);
		float hot = max((w - d) / max(.04, w), strands * 4.9);
		float gold = smoothstep(.49, .64, h.g);
		vec3 ink_ = mix(vec3(.60, .043, .013), vec3(.76, .27, .01), gold);
		ink_ = mix(ink_, h, smoothstep(.011, .044, edge));
		ink_ = mix(ink_, mix(vec3(1., .64, .07), vec3(1., .83, .24), gold), smoothstep(.16, .25, hot + (n - .5) * .58));
		ink_ = mix(ink_, vec3(1.38, 1.18, .90), smoothstep(.54, .68, hot + .14 * flick));
		ink_ = mix(ink_, h * .85, .62 * (1. - smoothstep(.0, .034, vein)) * smoothstep(.31, .55, n2));
		float light = (1. - smoothstep(.0, .31, max(-edge, .0))) * (1. - smoothstep(.74, 1., abs(p.y)));
		light *= smoothstep(.0, .05, x) * smoothstep(.0, .08, a - x) * (1. - mask);
		return vec4(ink_ * mask + h * light * .52, mask + light * .15);
	} else if (id > 21.5) {
		// 22 동료의 파문. a 외곽선 굵기, b 뒤따르는 고리의 반지름 비율.
		// 겹치는 지점에서는 밝은 쪽을 택해 밀집 전투에서 빛이 누적되지 않게 한다.
		float d = .89286 - r;
		float echo = abs(r - b * .89286);
		float w = max(a * .71, aa * .86);
		float front = 1. - smoothstep(max(0., w - aa), w + aa * .36, abs(d));
		float back = 1. - smoothstep(max(0., w * .66 - aa), w * .66 + aa * .45, echo);
		float edge = max(front, back * .64);
		float grain_ = textureLod(grain, p * 1.5 + vec2(b, .31), 1.).r;
		float band = exp(-abs(d) / max(.01, a * (2.9 + grain_ * 3.6)));
		band *= smoothstep(-aa, aa, d);
		m = max(.84 * edge, band * (.21 + .21 * grain_));
		t = mix(.49 + band * .16, .96, max(front, back * .86));
		glow = max(exp(-abs(d) * 22.), exp(-echo * 29.) * .48) * .42 * (1. - edge) * (1. - smoothstep(.92, 1., r));
	} else if (id > 20.5) {
		// 21 작은 불꽃. a 사그라짐, b 씨앗. 키가 다른 혀 셋이 따로 흔들리고 안쪽으로 갈수록 노랗다.
		// 작은 크기에서 11번처럼 결을 섞으면 부스러기로, 혀 하나만 그리면 촛불로 보인다.
		float y = 1. - uv.y;
		vec3 d = vec3(-1.);
		for (int i = 0; i < 3; i++) {
			float k = float(i) - 1.;
			float top = 1. - abs(k) * (.26 + .22 * hash(b * 90. + k));
			float v = y / top;
			float sway = sin(v * 3.2 - clock * (6.4 + k) + b * 41. + k * 2.3) * .13 * v + sin(v * 6.4 - clock * 10. + b * 17. + k) * .05 * v;
			float x = abs(p.x - k * (.42 - .13 * v) - sway);
			float w = (.47 - .09 * abs(k)) * sqrt(clamp(v * 4., 0., 1.)) * pow(max(1. - v, 0.), .72) * (1. - a);
			d = max(d, vec3(w - x, w * .64 - v * .07 - x, w * .34 - v * .10 - x));
		}
		float soft = fwidth(p.x) * 1.3 + .015;
		float out_ = smoothstep(0., soft, d.x);
		vec3 ink_ = mix(vivid(h), vec3(1., .76, .18), smoothstep(0., soft * 1.8, d.y));
		ink_ = mix(ink_, vec3(1., .97, .76), smoothstep(0., soft * 1.8, d.z));
		out_ *= smoothstep(.0, .16, y);
		return vec4(ink_ * out_, out_);
	} else if (id < 11.5) {
		// 11 불길. a 사그라짐, b 씨앗
		vec2 g = vec2(uv.x * .55 + b * 5.3, uv.y * .34 + clock * .85);
		float n = texture(grain, g).r * .62 + texture(grain, g * vec2(2.1, 1.7) + vec2(.3, clock * .5)).r * .38;
		float side = 1. - p.x * p.x;
		float f = uv.y * 1.25 * side + (n - .5) * .95 - .34 - a * 1.1;
		f *= smoothstep(1., .93, uv.y);
		m = smoothstep(0., .035, f);
		t = .16 + .26 * smoothstep(.05, .08, f) + .28 * smoothstep(.20, .24, f) + .34 * smoothstep(.42, .48, f);
	} else if (id < 12.5) {
		// 12 얼어붙는 바닥. a 번진 반지름, b 녹은 정도
		float c = texture(grain, p * .62 + .13).g;
		float n = texture(grain, p * .30).r;
		float R = a * 1.02 + (n - .5) * .10;
		float body = (1. - smoothstep(R - .015, R, r)) * step(.004, a);
		float rim = body * smoothstep(R - .13, R - .01, r);
		float crack = smoothstep(.70, .90, c);
		// 앞선은 몸통보다 조금만 밝다. 더 밝으면 같은 자리가 앞선, 몸통, 금 순서로 번쩍인다.
		m = body * (.26 + .34 * crack + .20 * rim) * (1. - smoothstep(n - .1, n + .1, b * 1.3 - .1));
		t = mix(mix(.62, .94, crack), .92, rim);
	} else if (id < 13.5) {
		// 13 도는 궤적. a 머리 위치, b 길이
		float ang = fract(atan(p.y, p.x) / TAU - a);
		float s = 1. - ang / max(b, .001);
		s = 1. - fract(1. - ang);
		s = clamp((ang - (1. - b)) / max(b, .001), 0., 1.);
		float w = .055 * sqrt(s) + aa * .6;
		float d = abs(r - .90) / w;
		m = (1. - smoothstep(.62, 1., d)) * smoothstep(0., .5, s) * step(1. - b, ang);
		t = mix(.80, .46, smoothstep(.12, .8, d));
		glow = exp(-d * d * .30) * .34 * s * step(1. - b, ang) * (1. - m);
	} else if (id > 16.5) {
		// 17~20 흐르는 길. 폭을 1로 보았을 때 a*16이 길이, b*32가 이 토막이 시작하는 자리다. 결은 x 방향으로 흘러간다.
		// 번호에서 17을 뺀 값에 1이 들면 앞이, 2가 들면 뒤가 모퉁이다. 모퉁이는 대각선으로 맞대고 끝은 풀어 준다.
		float joint = id - 17.;
		float bend0 = mod(joint, 2.);
		float bend1 = step(1.5, joint);
		float len = a * 16.;
		float x = uv.x * len;
		float y = uv.y - .5;
		float e0 = x - .5 - y;
		float e1 = len - x - .5 - y;
		float soft = fwidth(x) + 1e-4;
		// 결이 안쪽에서는 짧게, 바깥쪽에서는 길게 돌아 모퉁이에서도 끊기지 않는다.
		float s = x + b * 32. - clock * 6.4 - y * bend0 * (1. - smoothstep(0., 1.4, e0)) + y * bend1 * (1. - smoothstep(0., 1.4, e1));
		float sway = (textureLod(grain, vec2(s * .030, .27), 2.).r - .5) * .46;
		float thin = textureLod(grain, vec2(s * .052, (y + sway) * .78 + .5), 0.).r;
		float wide = textureLod(grain, vec2(s * .022 + .43, (y + sway) * .36 + .2), 1.).r;
		float mixed = thin * .56 + wide * .44;
		float wisp = smoothstep(.38, .68, mixed);
		float ends = mix(smoothstep(0., 1.2, x), smoothstep(-soft, soft, e0), bend0) * mix(smoothstep(0., 1.2, len - x), smoothstep(-soft, soft, e1), bend1);
		float side = 1. - smoothstep(.24 + .20 * wide, .40 + .10 * wide, abs(y + sway * .4));
		// 바깥 모서리는 길 모양대로 둥글다.
		float turn0 = 1. - smoothstep(.30, .42, length(max(vec2(.5 - x, -y) - .08, vec2(0.))));
		float turn1 = 1. - smoothstep(.30, .42, length(max(vec2(x - len + .5, -y) - .08, vec2(0.))));
		side *= mix(1., turn0, bend0) * mix(1., turn1, bend1);
		m = ends * side * (.30 + .52 * wisp);
		t = .30 + .24 * wisp + .18 * smoothstep(.60, .78, mixed);
	} else if (id > 15.5) {
		// 16 물결. 앞선이 한 번 지나가고 뒤는 서서히 옅어진다. a 앞선 뒤 띠의 폭, b 지나간 자리에 남는 색
		// 고리를 여러 겹 겹치면 같은 자리가 짧은 시간에 여러 번 번쩍인다. 이 모양은 한 자리를 한 번만 밝힌다.
		float R = .97;
		float d = (R - r) / R;
		float inside = smoothstep(0., aa * 1.6, d);
		float line = 1. - smoothstep(aa * .8, aa * 2.2, abs(d - aa * 1.4) - .006);
		// 뒤로 끌리는 결. 각도마다 길이가 달라 물보라처럼 풀린다.
		float ang = atan(p.y, p.x) / TAU;
		float thin = textureLod(grain, vec2(ang * 6., d * .30 + .13), 0.).r;
		float wide = textureLod(grain, vec2(ang * 2., d * .16 + .61), 1.).r;
		float wisp = smoothstep(.34, .72, thin * .62 + wide * .38);
		float band = exp(-d / max(a * (.42 + 1.55 * wisp), .008));
		float floor_ = b * .20 * (.62 + .76 * smoothstep(.30, .72, wide));
		m = inside * min(.94, band * (.52 + .36 * wisp) + floor_);
		t = mix(.40, .56 + .18 * wisp, band);
		t = mix(t, .97, line);
		m = max(m, line * .92);
		glow = (1. - inside) * exp(d * 26.) * .30 * smoothstep(1., .985, r);
	} else if (id > 14.5) {
		// 15 타격 섬광. 길이와 굵기가 제각각인 가시와 흰 심. a 진행, b 씨앗
		float seed = b * 255.;
		float k = atan(p.y, p.x) / TAU * 13. + hash(seed + 2.) * 3.;
		float cell = floor(k);
		float no = mod(cell, 13.);
		float h1 = hash(no + seed * 1.3 + 1.);
		float len = mix(.36, 1., h1 * h1);
		float turn = (cell + .5 + (hash(no * 1.9 + seed) - .5) * .56 - hash(seed + 2.) * 3.) / 13. * TAU;
		vec2 dir = vec2(cos(turn), sin(turn));
		float along = clamp(dot(p, dir) / len, 0., 1.);
		float off = abs(dot(p, vec2(-dir.y, dir.x)));
		float w = mix(.034, .092, hash(no * 3.1 + seed)) * pow(1. - along, .85) * (1. - a * .72) * step(0., dot(p, dir));
		m = 1. - smoothstep(max(w - aa, 0.), w + aa * .4, off);
		m *= step(.0015, w);
		float core = mix(.25, .13, a);
		m = max(m, 1. - smoothstep(core - aa, core, r));
		// 가운데부터 비어 가시만 남았다가 사라진다.
		float hole = .92 * smoothstep(.30, 1., a);
		m *= smoothstep(hole - .05, hole + aa, r + .05 * step(hole, .001));
		t = mix(1., .44, smoothstep(.12, .95, r / len + a * .25));
		glow = pow(max(1. - r * 1.1, 0.), 2.) * .55 * (1. - a) * (1. - m);
	} else {
		// 14 갈라진 땅. a 번진 정도, b 식은 정도
		float c = texture(grain, p * .46 + .37).g;
		float n = texture(grain, p * .7 + .2).r;
		float R = a * (.72 + .36 * n);
		float k = smoothstep(.70, .94, c + (1. - smoothstep(0., .34, r)) * .28);
		float body = k * (1. - smoothstep(R - .06, R, r)) * step(.004, a);
		m = body;
		t = mix(.94, .10, clamp(b * 1.1 + r * .30, 0., 1.));
		glow = (1. - smoothstep(0., R, r)) * .30 * (1. - b) * step(.004, a) * (1. - m);
	}
	vec3 body_ink = dye(h, t);
	vec3 halo = vivid(h) * glow;
	return vec4(body_ink * m + halo, m + glow * mix(.10, .62, cover));
}

void fragment() {
	float mode = floor(tint.a * .5);
	float op = tint.a - mode * 2.;
	// 네모 가장자리의 바깥 화소도 같은 번호를 읽어야 미분값이 튀지 않는다.
	vec2 n = floor((UV + .5) * .5);
	vec2 uv = UV - n * 2.;
	vec3 h = show(tint.rgb);
	vec4 c;
	if (TEXTURE_PIXEL_SIZE.x > .9) {
		float id = floor(n.y / 256.);
		if (id < .5) c = vec4(h, 1.);
		else c = shape(id, uv, n.x / 255., (n.y - id * 256.) / 255., h);
	} else {
		vec4 tx = texture(TEXTURE, uv);
		vec3 ink = show(tx.rgb);
		float gone = n.x / 255.;
		if (mode < .5) {
			c = vec4(ink * h, tx.a);
		} else if (mode < 1.5) {
			float v = max(ink.r, max(ink.g, ink.b));
			float cov = smoothstep(.03, .55, v);
			// 밝은 바닥에서는 흰 빛이 묻히므로 채도를 올리고 조금 눌러 그린다.
			ink = mix(ink, vivid(ink) * .90, cover);
			c = vec4(ink * h * 1.06, cov * mix(.32, .98, cover));
			// 이미 밝기가 곧 덮는 양이다.
			COLOR = vec4(keep(c.rgb) * op, c.a * op);
		} else if (mode < 2.5) {
			float L = tx.a;
			float m = smoothstep(.03, .40, L);
			c = vec4(dye(h, L * L * .92 + L * .08), m);
			float haze = L * (1. - m) * (1. - cover);
			c.rgb += vivid(h) * haze;
		} else {
			c = vec4(dye(h, clamp(tx.r * 1.12 - .04, 0., .97)), tx.a);
		}
		if (gone > .002) {
			vec2 at = uv / TEXTURE_PIXEL_SIZE / 210.;
			float g = texture(grain, at * .62).r * .90 + .10 * texture(grain, at * 2.4).r;
			float cut = gone * 1.20 - .10;
			float left = smoothstep(cut - .05, cut + .05, g) * (1. - smoothstep(.52, .96, gone));
			float burn = 1. - smoothstep(cut + .03, cut + .18, g);
			c.rgb = mix(c.rgb, c.rgb * 1.5 + .28, burn);
			c.a *= left;
			if (mode > .5 && mode < 1.5) c.rgb *= left;
		}
		if (mode > .5 && mode < 1.5) {
			COLOR = vec4(keep(c.rgb) * op, c.a * op);
		} else {
			COLOR = vec4(keep(c.rgb) * c.a * op, c.a * op);
		}
	}
	if (TEXTURE_PIXEL_SIZE.x > .9) {
		// 모양은 이미 덮는 양이 곱해진 색이다. 되돌려 선형으로 바꾼 뒤 다시 곱한다.
		float w = max(c.a, max(c.r, max(c.g, c.b)));
		vec3 base = w > .0005 ? c.rgb / w : vec3(0.);
		COLOR = vec4(keep(base) * w * op, c.a * op);
		if (floor(n.y / 256.) < .5) COLOR = vec4(keep(h) * op, op);
	}
	if (guard) {
		ivec2 cell = ivec2(clamp(floor((board - vec2(135., 178.)) / 90.), vec2(0.), vec2(4.)));
		vec4 shade = faces[cell.x + cell.y * 5];
		vec2 q = (board - shade.xy) * vec2(1., 1.15) * shade.z;
		COLOR *= 1. - shade.w * (1. - smoothstep(.38, 1., length(q)));
	}
}
