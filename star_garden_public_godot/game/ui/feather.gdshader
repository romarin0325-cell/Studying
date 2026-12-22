shader_type canvas_item;
render_mode unshaded;
uniform float side = 0.18;
uniform float top = 0.0;
uniform float foot = 0.14;
uniform vec2 extent = vec2(0.);
varying vec2 local;
void vertex(){
	local = extent.x>0. ? VERTEX/max(vec2(1.),extent) : UV;
}
void fragment() {
	vec4 c = COLOR;
	c.a *= smoothstep(0.0, max(0.0001, side), min(local.x, 1.0-local.x));
	c.a *= smoothstep(0.0, max(0.0001, top), local.y);
	c.a *= smoothstep(0.0, max(0.0001, foot), 1.0-local.y);
	COLOR = c;
}
