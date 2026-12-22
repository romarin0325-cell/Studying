shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent = vec2(430.,860.);
uniform vec2 center = vec2(.5);
uniform vec2 radius = vec2(50.);
uniform float amount = 1.;
uniform float clock = 0.;
uniform float hush = .796;
uniform float nudge = 0.;
uniform vec4 tint : source_color = vec4(1.,.84,.53,1.);

float sdf(vec2 pt, vec2 halfsize, float r) {
	vec2 d = abs(pt)-halfsize+r;
	return length(max(d,0.))+min(max(d.x,d.y),0.)-r;
}
void fragment(){
	vec2 pt=UV*extent-center;
	float r = min(17.,min(radius.x,radius.y)*.55);
	float gap = 2.2+(.5+.5*sin(clock*4.91))*1.7 + nudge*3.;
	float d = sdf(pt,radius,r);
	float aa = max(.68,fwidth(d));
	float ring = 1.-smoothstep(.42,.34+aa,abs(d-gap));
	float border=1.-smoothstep(.0,.71*aa,abs(d-gap-3.3));
	vec3 midnight = vec3(.003,.009,.029);
	vec2 q = radius-abs(pt);
	float corner = 1.-smoothstep(12.,37.,max(q.x,q.y));
	float light=clamp(.65+.26*sin((pt.x+pt.y)*.035+clock*2.46)+corner*.57,.4,1.35);
	float fog = hush*smoothstep(-4.,2.,d);
	float shine = exp(-.182*abs(d-gap))*(.092+.23*corner);
	vec3 c = mix(midnight,tint.rgb,clamp(shine+ring*light+border*.32,.0,1.));
	float a = clamp(fog+ring*.8+border*.45+shine*.62,.0,1.);
	COLOR=vec4(c,amount*a);
}
