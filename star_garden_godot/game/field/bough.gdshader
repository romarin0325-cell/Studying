shader_type canvas_item;
render_mode unshaded;
// Top layer of the stage atlas. Keep the hinge fixed at the tree line.
// Both wind and colour track the field, including pauses and low motion.
uniform float clock=0.;
uniform vec2 amplitude=vec2(1.);
uniform vec3 dawn=vec3(1.);
uniform float strength=1.;
uniform bool sdr=false;
varying vec2 xy;

void vertex() {
	xy=UV*vec2(720.,256.);
}
void fragment(){
	vec2 at=xy;
	float breath=.56*sin(at.x*.023+clock*1.15)+.44*sin(.058*at.x-.8*clock);
	at.x+=smoothstep(-2.,72.,at.y)*amplitude.x*breath;
	at.y+=smoothstep(0.,53.,at.y)*amplitude.y*sin(.03*at.x+.69*clock);
	vec4 sample_color=texture(TEXTURE,clamp(at,vec2(.8),vec2(719.2,119.))/vec2(720.,256.));
	sample_color.rgb*=sdr?sqrt(dawn):dawn;
	COLOR=vec4(sample_color.rgb,sample_color.a*(1.-smoothstep(95.,116.,xy.y))*strength);
}
