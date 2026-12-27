shader_type canvas_item;
render_mode unshaded, blend_add;

// The quad is the exact diameter of the counterattack. Reuse the hand-painted
// flame texture for both the rolling crest and the hot wake behind it.
varying float phase;
void vertex() {
	phase = COLOR.r;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 dir = p / max(r, .001);
	vec2 tangent = vec2(-dir.y, dir.x);
	float progress = min(1.0, phase * 2.15);
	float front = 1.0 - .91 * pow(1.0 - progress, 2.3);
	float behind = front - r;
	float width = mix(.06, .18, front);
	float fall = behind / width;
	vec2 uv = dir * (.27 - fall * .075);
	vec4 a = texture(TEXTURE, .5 + uv + tangent * (.04 * phase));
	vec4 b = texture(TEXTURE, .5 + vec2(-uv.y, uv.x) * 1.04 - tangent * (.09 * phase));
	float flicker = a.a * a.r * .57 + b.a * b.r * .43;
	float crest = (fall - .18) + (flicker - .45) * .34;
	float burn = exp(-crest * crest * 28.0);
	float trail = smoothstep(-.14, .3, fall) * (1.0 - smoothstep(.38, 1.72, fall));
	vec3 fire = mix(a.rgb * a.a, b.rgb * b.a, .36);
	vec3 light = vec3(1.0, .27, .025) * burn * (1.1 + flicker);
	light += vec3(1.0, .88, .38) * burn * burn * flicker;
	light += (fire * vec3(1.8, .96, .44) + vec3(.28, .042, .005)) * trail;
	light += vec3(.68, .16, .015) * exp(-crest * crest * 2.2);
	float cool = smoothstep(.38, 1.0, phase);
	light *= vec3(1.0, 1.0 - .8 * cool, 1.0 - cool) * (1.0 - cool);
	light *= 1.0 - smoothstep(.944 + .036 * flicker, 1.0, r);
	// One stationary gold rim marks the immediate hit radius, including hit stop.
	light += vec3(1.0, .56, .12) * smoothstep(.988, .998, r) * (1.0 - phase);
	COLOR = vec4(light, 1.0 - smoothstep(.998, 1.0, r));
}
