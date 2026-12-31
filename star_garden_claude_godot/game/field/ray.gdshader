shader_type canvas_item;
render_mode unshaded;

// Each fin has its own wave running from the pectoral disc to the tip.
// Mesh coordinates are anatomical, independent of the direction of view.
// u runs spanwise. v runs from the leading edge towards the flexible rear.
uniform float phase=0.;
uniform float distance_tint=0.;
uniform bool sdr=false;
varying vec2 wing;
varying float illumination;

void vertex(){
	float v=UV.y;
	float z=UV.x*2.-1.;
	float u=abs(z);
	float lead=35.-59.*pow(u,1.35);
	float trailing=-32.-7.*sin(u*3.14159)+8.*pow(u,3.);
	float x=mix(lead,trailing,v);
	// Integrate two spanwise tangents. The wing tip is one shared point,
	// so both edge delays vanish there. This preserves an unbroken contour.
	float wave=phase-.21*z-1.56*u-.83*v*(1.-u);
	float lean=sign(z)*(.23+.27*u);
	float bank=.66+.074*sin(phase*.57);
	float a=bank+lean*sin(wave+.92*u);
	float b=bank+lean*sin(wave-.14*u);
	float twist=.22*sin(wave+.25)*u;
	float depth=z*35.*(cos(a)+cos(b));
	float height=z*35.*(sin(a)+sin(b))+4.25*sin(v*3.14159)*(1.-u);
	vec2 screen=vec2(x-.19*depth,height);
	VERTEX=screen*(1.+depth*.00142);
	wing=vec2(u,v);
	illumination=.65+.31*(1.-u)+.15*cos(wave+.4)+twist;
}
void fragment(){
	float u=wing.x;
	float v=wing.y;
	float d=abs(v-.39-.11*u);
	vec3 indigo=vec3(.12,.21,.45);
	vec3 jade=vec3(.28,.73,.83);
	vec3 cerulean=vec3(.47,.43,.86);
	float shimmer=.35+.28*sin(phase-6.*u-12.*v);
	vec3 color=mix(indigo,mix(cerulean,jade,shimmer),smoothstep(.01,.54,1.-d-.51*u));
	color=mix(color,vec3(.89,.97,1.),(1.-smoothstep(.01,.36,u+.36*d))*.89);
	float stroke=1.-smoothstep(.008,.041,abs(v-(.10+.16*sin(u*2.1)+.27*u*u)));
	float rim=1.-smoothstep(.018,.07,min(v,1.-v));
	float keel=1.-smoothstep(.07,.11,u+.025*sin(v*3.));
	float saddle=smoothstep(.13,.16,u)*(1.-smoothstep(.21,.24,u))*smoothstep(.39,.44,v)*smoothstep(.71,.86,v);
	color=mix(color,vec3(.06,.28,.62),.44*keel+.64*saddle);
	vec2 lattice=vec2(u*11.,v*5.8-u*4.);
	float pearl=(1.-smoothstep(.055,.195,length(fract(lattice)-.5)))*(1.-smoothstep(.37,.82,fwidth(lattice.x)));
	float light=max(rim*.77,max(stroke*.67,pearl*smoothstep(.18,.48,u)));
	light*=.83+.16*sin(19.*u+phase*1.32);
	color=clamp(mix(color*illumination,vec3(.64,1.,.96),light),vec3(0.),vec3(1.));
	color=mix(color,vec3(.23,.61,.76),distance_tint*.46);
	float coverage=clamp(min(v,1.-v)/max(.0001,fwidth(v))+.36,0.,1.);
	COLOR=vec4(sdr?color:color*color,(1.-distance_tint*.6)*coverage);
}
