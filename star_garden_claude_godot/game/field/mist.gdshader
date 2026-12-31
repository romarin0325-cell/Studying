shader_type canvas_item;
render_mode unshaded;
// 새벽안개. 길 위를 천천히 흐르는 뭉게구름을 원의 합으로 그린다. 윗면은 밝고 아랫면은 한 톤 어둡다.
uniform bool sdr = false;
uniform vec4 frame = vec4(0., 80., 720., 130.); // 전장 좌표에서 차지하는 자리
uniform vec3 body = vec3(1.);
uniform vec3 under = vec3(.74, .86, .97);
uniform float cover = .6;
uniform float phase = 0.;
uniform float amount = 1.;
uniform float seed = 0.;
uniform float speed = 9.;
uniform float puff = 27.;
uniform vec2 ends = vec2(606., 684.);           // 안개가 걷히는 구간
varying vec2 at;

void vertex() { at = UV; }

vec3 keep(vec3 c) {
	c = max(c, vec3(0.));
	return sdr ? min(c, vec3(1.)) : mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(vec3(.04045), c));
}
float melt(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.) / k;
	return min(a, b) - h * h * k * .25;
}
// 구름은 58칸마다 하나씩 줄지어 흐른다. 보이는 윤곽에는 가장 가까운 셋만 영향을 준다.
float cloud(vec2 p) {
	float d = 1e3;
	float run = mod(seed * 31. + phase * speed, 754.);
	float near = floor((p.x + 10. - run) / 58. + .5);
	for (int i = -1; i < 2; i++) {
		float g = near + float(i);
		float f = mod(g, 13.);
		float x = g * 58. + run - 10.;
		float y = 142. + sin(f * 2.399 + seed) * 15.;
		float r = puff + 8. * sin(f * 1.7 + seed * 2. + phase * .5);
		d = melt(d, length((p - vec2(x, y)) * vec2(.80, 1.)) - r, 16.);
	}
	return d;
}

void fragment() {
	vec2 p = frame.xy + at * frame.zw;
	float w = max(fwidth(p.x), .4);
	float d = cloud(p);
	float low = cloud(p + vec2(5., 11.));
	float a = 1. - smoothstep(-w * 1.5, w * 1.5, d);
	float shade_ = smoothstep(-w, w * 3., low);
	vec3 c = mix(body, under, shade_);
	// 가장자리는 얇은 흰 선으로 또렷하게
	c = mix(c, vec3(1.), (1. - smoothstep(0., 2.2, abs(d + 1.6))) * .75);
	float run = smoothstep(14., 66., p.x) * (1. - smoothstep(ends.x, ends.y, p.x));
	COLOR = vec4(keep(c), a * cover * amount * run);
}
