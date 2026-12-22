shader_type canvas_item;
render_mode unshaded;
uniform float lift = 0.0;
uniform vec2 extent;

varying vec2 local;
void vertex() {
	local = VERTEX/extent;
}
void fragment() {
	vec2 q=local-vec2(.5,.5);
	float warp=abs(q.y);
	float arch=.11*pow(warp*2.,2.0)+.28*warp;
	float d=abs(q.x)-lift*(.68+arch)+.013;
	vec2 axis=vec2(d,warp);
	float edge=1.-smoothstep(.0,.037,abs(d));
	float bright=1.-smoothstep(.0,.003,abs(d-.0035));
	float inner=1.-smoothstep(.0,.0016,abs(d-.021));
	float inset=1.-smoothstep(.0,.0018,abs(d-.033));
	float facet=pow(.5+.5*cos((d+.4)*51.+warp*6.),13.);
	float star=exp(-100.*abs(d-.019)-47.*abs(warp-.29));
	float flare=pow(.5+.5*cos(warp*15.+lift*8.),9.);
	vec3 ink=mix(vec3(.002,.009,.027),vec3(.026,.082,.151),.14+.56*(1.-warp)+.18*facet);
	vec3 metal=vec3(1.,.665,.211);
	ink+=metal*(.19*edge+.81*bright+.71*inner+.34*inset+.75*star);
	ink+=vec3(.5,.87,1.)*(1.72*edge*flare+.09*facet*star);
	COLOR=vec4(ink,smoothstep(-.08,0.,d)*(1.-smoothstep(.7,.99,lift)));
}
