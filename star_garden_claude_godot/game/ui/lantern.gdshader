shader_type canvas_item;
render_mode unshaded;

// Only the two paper lights in the foreground use this material. The z
// component gives the changing elevation of the viewer below the frame.
uniform vec4 pose = vec4(0.0, 0.0, 0.12, 1.0);
uniform bool sdr = false;
varying float opacity;
void vertex() { opacity = COLOR.a; }

float fill_at(float d, float aa) {
	return 1.0 - smoothstep(-aa,aa,d);
}
float stripe(float d, float width, float aa) {
	return fill_at(abs(d)-width,aa);
}
float cut_star(vec2 p) {
	// A four point aperture in the middle face of the paper.
	vec2 q = abs(p*vec2(1.13,0.89));
	return (q.x+q.y+1.84*min(q.x,q.y)-0.324)*0.55;
}
void fragment() {
	vec2 p=UV*vec2(3.0,4.0)-vec2(1.5,1.6);
	float aa=clamp(fwidth(p.x)*0.66,0.012,0.085);
	float spin=pose.x;
	float drift=pose.y;
	float tilt=pose.z;
	float glow=pose.w;
	vec3 brass=vec3(0.94,0.63,0.25);
	vec3 seal=vec3(0.61,0.24,0.13);
	vec3 gold=vec3(1.12,0.91,0.53);
	vec3 hot=vec3(1.29,1.16,0.78);
	// Two bent hoops, with a slightly convex shoulder between them.
	float x=abs(p.x);
	float top=-1.11+0.155*pow(x,1.4);
	float r=0.914-0.281*smoothstep(-0.67,1.1,p.y)
		-0.236*smoothstep(0.46,1.09,-p.y);
	float u=clamp(p.x/r,-1.0,1.0);
	float z=sqrt(max(0.0,1.0-u*u));
	float h=p.y+tilt*z;
	float lo=0.907-tilt*z;
	float hi=0.907+tilt*z*0.88;
	float edge=max(x-r,max(top-p.y,p.y-hi));
	float body=fill_at(edge,aa);
	float cap=fill_at(p.y-top-0.074,aa);
	float side=asin(u)-spin;
	float arch=(1.0-cos(6.0*side))*0.5;
	float rim=abs(h-0.905);
	float distance_to_fold=abs(0.5-fract(0.5+side*0.95493))*-1.0+0.5;
	float fold=1.0-smoothstep(0.012,0.018+aa,distance_to_fold);
	float shadow=0.28*(1.0-z)+0.088*arch+0.19*fold;
	float hearth=exp(-1.17*u*u-1.85*(h-0.24)*(h-0.24));
	vec3 paper=mix(vec3(0.86,0.34,0.085),vec3(1.14,0.79,0.27),smoothstep(-1.06,-0.18,h));
	paper=mix(paper,vec3(1.14,1.035,0.65),hearth*glow);
	paper-=vec3(0.41,0.71,0.54)*shadow;
	paper+=vec3(0.022,0.036,0.025)*sin(44.0*h+0.59*cos(2.0*side));
	paper=mix(paper,seal,0.48*stripe(h+0.574,0.018,aa));
	paper=mix(paper,gold,0.81*stripe(h+0.618,0.015,aa));
	paper=mix(paper,brass,stripe(h+0.76-0.074*arch,0.032,aa));
	paper=mix(paper,seal,0.59*stripe(rim-0.144,0.016,aa));
	// The opening and the little glints share the rotating face.
	vec2 emblem=vec2(side*0.81,(h-0.08)*0.94);
	float star=cut_star(emblem);
	paper=mix(paper,vec3(0.88,0.47,0.20),0.79*fill_at(star-0.045,aa));
	paper=mix(paper,hot*glow,fill_at(star-0.004,aa));
	paper+=vec3(0.22,0.19,0.12)*exp(-7.3*length(emblem));
	paper=mix(paper,gold,fill_at(length(vec2(abs(side)-0.802,h-0.045))-0.052,aa));
	paper=mix(paper,brass,cap);
	paper=mix(paper,gold,stripe(p.y-top-0.025,0.015,aa));
	paper=mix(paper,seal,0.55*stripe(p.y-top-0.091,0.023,aa));
	paper=mix(paper,vec3(0.64,0.235,0.105)+hearth*0.29,fill_at(lo-p.y,aa));
	paper=mix(paper,brass,stripe(h-0.924,0.045,aa));
	paper=mix(paper,gold,stripe(h-0.869,0.018,aa));
	paper=mix(paper,hot,0.92*fill_at(length((p-vec2(0.0,0.942))*vec2(0.58,1.46))-0.085,aa));
	paper=mix(paper,seal,0.58*stripe(hi-p.y,0.038,aa));
	// Two silk streamers fixed to a weighted knot. A phase lag keeps
	// the bottom from moving like a rigid copy of the top.
	float tail=clamp(p.y-0.94,0.0,1.23);
	float cord=p.x+tail*(0.09+drift*0.28)+0.048*sin(5.0*tail+drift)*tail;
	float split=max(tail-0.55,0.0);
	float braid=abs(cord)-0.028;
	float left=abs(cord-0.175*split)-0.037-0.080*split;
	float right=abs(cord+0.257*split)-0.041-0.049*split;
	float tie=min(max(tail-0.57,braid),max(0.49-tail,min(max(tail-1.08,left),max(tail-0.911,right))));
	float knot=abs(cord)+0.69*abs(p.y-1.433)-0.128;
	float thread=fill_at(max(0.99-p.y,min(knot,tie)),aa);
	vec3 silk=mix(brass,vec3(0.87,0.26,0.16),smoothstep(0.5,0.67,tail));
	silk=mix(silk,gold,fill_at(knot,aa));
	silk=mix(silk,seal,fill_at(knot+0.055,aa));
	vec3 paint=mix(silk,paper,body);
	if (!sdr) { paint=pow(max(vec3(0.0),paint),vec3(2.2)); }
	COLOR=vec4(paint,max(thread,body)*opacity);
}
