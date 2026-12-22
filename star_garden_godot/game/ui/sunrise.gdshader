shader_type canvas_item;
render_mode unshaded;
uniform float time=0.;
uniform float ratio=1.;
uniform float settle=0.;
uniform float rise=0.;
uniform vec2 extent = vec2(400.,300.);
varying vec2 local;
void vertex(){local=VERTEX/extent;}
void fragment(){
	vec2 p=local-vec2(.5,.73-.48*rise);
	p.x*=ratio;
	float angle=atan(p.y,p.x+.000001);
	float r=length(p);
	float corona=.65+.56*pow(abs(cos(angle*11.+.138*time)),25.);
	float vane=pow(abs(cos(angle*24.-.137*time)),5.)*.31+.27*pow(abs(cos(angle*53.+.17*time)),4.);
	vec3 dawn=vec3(1.,.523,.146);
	float sun=smoothstep(.0,.69,rise)*(1.-smoothstep(.088,.111,r));
	float horizon=exp(-58.*abs(p.y));
	float ring=exp(-410.*abs(r-(.111+.373*settle)))*(1.-settle);
	vec3 halo=dawn*((corona+vane)*exp(-6.9*r)+.16*exp(-3.1*r)+.33*horizon);
	halo+=vec3(1.,.91,.63)*(sun*1.12+ring*.93);
	float reveal=1.-smoothstep(.53,.78,r);
	vec4 art=COLOR;
	art.rgb=mix(art.rgb*vec3(.12,.21,.48),art.rgb,rise);
	art.rgb+=halo*reveal*rise;
	art.rgb*=1.-.63*smoothstep(.17,.67,local.y);
	COLOR=art;
}
