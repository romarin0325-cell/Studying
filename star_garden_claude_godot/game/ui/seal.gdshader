shader_type canvas_item;
render_mode unshaded;
// 컷인 띠를 뚫고 나오는 상징물. 그림 둘레에 흰 테두리와 짧은 그림자를 붙여 오려 붙인 스티커처럼 보이게 한다.
uniform float room = 1.10;
uniform float rim = .014;
uniform vec4 rim_color : source_color = vec4(1.);
uniform vec4 shade : source_color = vec4(.07, .11, .28, .34);
uniform vec2 cast_ = vec2(.012, .020);
float cover(sampler2D t, vec2 p) {
	vec2 e = step(vec2(0.), p) * step(p, vec2(1.));
	return texture(t, clamp(p, vec2(0.), vec2(1.))).a * e.x * e.y;
}
void fragment() {
	vec2 p = (UV - .5) * room + .5;
	vec2 k = vec2(1., TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x);
	vec2 e = step(vec2(0.), p) * step(p, vec2(1.));
	vec4 c = texture(TEXTURE, clamp(p, vec2(0.), vec2(1.)));
	c.a *= e.x * e.y;
	float a = c.a;
	float s = 0.;
	for (int i = 0; i < 16; i++) {
		float th = float(i) * TAU / 16.;
		vec2 dir = vec2(cos(th), sin(th)) * rim * k;
		a = max(a, cover(TEXTURE, p + dir));
		s = max(s, cover(TEXTURE, p + dir - cast_ * k));
	}
	vec3 col = mix(rim_color.rgb, c.rgb, c.a);
	float under = s * shade.a * (1. - a);
	float all = a + under;
	COLOR = vec4(mix(shade.rgb, col, a / max(all, .0001)), all * COLOR.a);
}
