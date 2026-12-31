shader_type canvas_item;
render_mode unshaded;
// 필살기 컷인 띠. 가장자리와 색판만 기울고 얼굴은 바로 서 있다.
// 가운데 선이 오른쪽으로 갈수록 K만큼 올라간다. 길이 단위는 띠의 가로 폭이다.
uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 ink : source_color = vec4(1., .7, .4, 1.);
uniform vec4 paper_ : source_color = vec4(1.);
uniform vec4 line_ : source_color = vec4(1.);
uniform vec4 shade_ : source_color = vec4(.1, .16, .34, 1.);
uniform vec2 extent = vec2(430., 466.);
uniform float mid = .42;
uniform float thick = .36;
uniform float open = 1.;
uniform float split = .60;
uniform float slide = 0.;
uniform float wipe = 1.;
uniform float tint = 0.;
uniform float dim = 0.;
uniform float time = 0.;
uniform float seed = 0.;
uniform vec3 focus = vec3(.5, .5, 1.2);
// UR: reach만큼 칼금이 그어진 뒤 띠가 열리고, 끝에서 위아래가 part만큼 서로 다른 빠르기로 오른쪽으로 빠진다.
// SR: 왼쪽에서 오른쪽으로 reach만큼 펼쳐졌다가 같은 쪽으로 gone만큼 걷힌다.
// 한자리의 밝기가 여러 번 뒤집히지 않도록 흰 번쩍임을 쓰지 않고, 들고 나는 방향을 한쪽으로 모은다.
uniform float reach = 1.;
uniform float gone = 0.;
uniform vec2 part = vec2(0.);
uniform float near = 1.;
const float K = .115;
float rand(float x) { return fract(sin(x * 91.17 + seed * 3.7) * 4371.73); }
float span(float v, float a, float b, float aa) { return smoothstep(a - aa, a + aa, v) * (1. - smoothstep(b - aa, b + aa, v)); }
void fragment() {
	float w = extent.x;
	vec2 q = (UV * extent - vec2(w * .5, mid * extent.y)) / w;
	float aa = .7 / w;
	float d = q.y + q.x * K;
	float h = thick * .5 * open;
	float s = d < 0. ? part.x : part.y;
	// 빠져나갈 때 그림은 거의 제자리에 두고 가장자리만 지나가게 한다. 그림까지 밀면 한자리가 여러 번 깜박인다.
	vec2 at = q - vec2(s, -s * K) * .20;
	q -= vec2(s, -s * K);
	float lim = .5 + .62 * thick * .5 + .03;
	float tip = abs(q.x + d * .62);
	float run_ = q.x + d * .62;
	float front = mix(-.66, .66, reach);
	float back = mix(-.66, .66, gone);
	float whole = (1. - smoothstep(lim - aa, lim + aa, tip)) * (1. - smoothstep(front - aa, front + aa, run_)) * smoothstep(back - aa, back + aa, run_);
	float body = (1. - smoothstep(h - aa, h + aa, abs(d))) * whole;

	vec2 ts = vec2(textureSize(painting, 0));
	float r = ts.y / ts.x;
	float fx = split * .5 - .5;
	float zoom = focus.z * near;
	vec2 uv = vec2(focus.x + (at.x - fx - slide) / zoom, focus.y + (at.y + fx * K) / (zoom * r));
	vec3 art = texture(painting, clamp(uv, vec2(.002), vec2(.998))).rgb;
	// 얼굴 위를 스치는 속도선
	float lane = floor(d * 120.);
	float dash = fract(rand(lane) + time * (1.4 + rand(lane + 9.)) - q.x * .8);
	float streak = step(.80, rand(lane + 4.)) * smoothstep(.0, .5, dash) * (1. - smoothstep(.5, .58, dash));
	art = mix(art, vec3(1.), streak * .30 * smoothstep(.02, .16, abs(d)));
	art = mix(art, ink.rgb, tint);

	// 오른쪽 색판
	float e = at.x - (split - .5) + d * .62 - (1. - wipe) * .62;
	vec3 paper = paper_.rgb;
	vec2 g = mat2(vec2(.8, .6), vec2(-.6, .8)) * q * 44.;
	float grain = length(fract(g) - .5);
	float grow = clamp(e * 1.25 + d * 1.9 - .10, 0., .58);
	paper = mix(paper, ink.rgb, (1. - smoothstep(grow - .07, grow + .07, grain)) * step(.02, grow) * .62);
	float bars = step(.5, fract((q.x + d * .62) * 13. - time * .5));
	paper = mix(paper, ink.rgb, bars * .10);
	vec3 col = mix(art, paper, smoothstep(-aa, aa, e));
	col = mix(col, ink.rgb, span(e, -.030, -.012, aa));
	col = mix(col, line_.rgb, span(e, -.012, .004, aa));
	col = mix(col, ink.rgb, span(tip, lim - .034, lim - .010, aa));
	col = mix(col, line_.rgb, span(tip, lim - .010, lim + .02, aa));
	// 펼쳐지고 걷히는 앞 가장자리
	col = mix(col, ink.rgb, max(span(run_, front - .040, front - .014, aa), span(run_, back + .014, back + .040, aa)));
	col = mix(col, line_.rgb, max(span(run_, front - .014, front + .02, aa), span(run_, back - .02, back + .014, aa)));

	// 띠 밖을 따라가는 두 줄
	float sweep = clamp(open * 1.4 - .1, 0., 1.);
	float far = abs(d) - h;
	float top = step(d, 0.);
	float along = mix(.5 + q.x, .5 - q.x, top);
	float rail = span(far, .010, .021, aa) * step(along, sweep * 1.1);
	float slab_ = span(far, .028, .034, aa) * step(fract(along * 1.6 - time * .7), .36) * sweep;
	rail *= whole;
	slab_ *= whole;
	float edge = span(far, -.001, .005, aa) * whole;
	float a = max(body, max(rail, max(slab_, edge)));
	vec3 c = mix(ink.rgb, col, body);
	c = mix(c, line_.rgb, edge * (1. - body));
	c = mix(c, line_.rgb, slab_ * (1. - body));
	float veil = dim * (1. - a);
	COLOR = vec4(mix(shade_.rgb, c, a / max(a + veil, .0001)), a + veil);
}
