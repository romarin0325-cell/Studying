shader_type canvas_item;
render_mode unshaded;
// 전장 그림을 화면 끝까지 잇는 배경. 그림 가장자리에서 거울처럼 접히고, 멀리 있는 것처럼 흐리다.
// 조작부가 놓이는 쪽은 veil 색으로 덮어 글자와 단추가 또렷하게 선다.
uniform bool sdr = false;
uniform vec4 box = vec4(0., 0., 100., 100.);    // 이 판이 화면에서 차지하는 자리
uniform vec4 frame = vec4(0., 0., 100., 100.);  // 전장 그림이 화면에서 차지하는 자리
uniform vec3 wash = vec3(1.);
uniform float fade_ = .3;
uniform float lod = 4.2;
uniform float near = 4.2;   // 전장과 맞닿은 곳의 흐림. 가로 창에서는 또렷하게 이어지다 멀어질수록 흐려진다
uniform vec4 veil = vec4(1., 1., 1., .8);
uniform vec2 deck = vec2(0., 1.);   // 아래쪽 veil이 시작되고 다 차는 높이
uniform vec2 side = vec2(0., 0.);   // 오른쪽 veil이 시작되고 다 차는 가로 위치. 같으면 쓰지 않는다
uniform vec2 crown = vec2(0., 1.);  // 위쪽 veil이 다 찬 높이와 사라지는 높이
uniform float crown_a = 0.;
uniform float dim = 0.;
uniform bool lite = false;   // 화질 낮음: 표본 네 개만 쓴다
uniform vec3 mood = vec3(.1, .13, .3);
uniform vec4 hidden = vec4(0.);   // 전장이 완전히 덮는 자리(왼쪽, 위, 오른쪽, 아래). 보이지 않으므로 한 번만 읽는다
varying vec2 at;
void vertex() { at = UV; }
vec3 show(vec3 c) {
	c = max(c, vec3(0.));
	return sdr ? c : mix(c * 12.92, 1.055 * pow(c, vec3(1. / 2.4)) - .055, step(vec3(.0031308), c));
}
vec3 keep(vec3 c) {
	c = clamp(c, vec3(0.), vec3(1.));
	return sdr ? c : mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(vec3(.04045), c));
}
vec2 fold(vec2 q) { return 1. - abs(mod(q, 2.) - 1.); }
void fragment() {
	vec2 p = box.xy + at * box.zw;
	vec2 q = (p - frame.xy) / frame.zw;
	vec2 away = max(max(-q, q - 1.), vec2(0.));
	float soft = mix(near, lod, smoothstep(.0, .24, max(away.x, away.y)));
	vec2 px = TEXTURE_PIXEL_SIZE * exp2(soft) * .72;
	bool covered = p.x > hidden.x && p.y > hidden.y && p.x < hidden.z && p.y < hidden.w;
	vec3 c = covered ? textureLod(TEXTURE, fold(q), soft).rgb : lite ? vec3(0.) : textureLod(TEXTURE, fold(q), soft).rgb * .25;
	for (int i = 0; i < 4 && !covered; i++) {
		vec2 d = vec2(float(i % 2) * 2. - 1., float(i / 2) * 2. - 1.);
		if (lite) {
			c += textureLod(TEXTURE, fold(q + d * px * .6), soft).rgb * .25;
			continue;
		}
		c += textureLod(TEXTURE, fold(q + d * px), soft).rgb * .0625;
		c += textureLod(TEXTURE, fold(q + vec2(d.x * float(i / 2), d.y * float(1 - i / 2)) * px * 1.3), soft).rgb * .125;
	}
	c = show(c);
	float g = dot(c, vec3(.3, .59, .11));
	c = mix(c, vec3(g), fade_ * .35) * wash;
	if (dim > .001) c = mix(c, mix(c * mix(vec3(.52), mood * 1.9, .62), mood * .62, .56), dim);
	float a = smoothstep(deck.x, deck.y, p.y);
	if (side.y > side.x) a = max(a, smoothstep(side.x, side.y, p.x));
	a = max(a, crown_a * (1. - smoothstep(crown.x, crown.y, p.y)));
	c = mix(c, veil.rgb, a * veil.a);
	COLOR = vec4(keep(c), 1.);
}
