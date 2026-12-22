shader_type canvas_item;
render_mode unshaded;

uniform vec4 display;
uniform vec4 gallery;
uniform float clean = 0.0;
uniform float light = 0.0;
uniform float drift = 0.0;

varying vec2 xy;
void vertex(){
	xy=VERTEX;
}
float fine(float d,float w){
	return 1.0-smoothstep(0.0,w,abs(d));
}
void fragment(){
	vec4 box=mix(display,gallery,clean);
	vec2 uv=(xy-box.xy)/box.zw;
	vec2 edge=min(uv,1.0-uv)*box.zw;
	float d=min(edge.x,edge.y);
	// Pick up the palette of the nearest painted edge. On a very wide
	// display only broad, out-of-focus colour masses extend into the sides.
	vec2 reflected=1.0-abs(fract(uv*0.5)*2.0-1.0);
	vec2 nearest=mix(clamp(uv,0.,1.),reflected,0.59);
	vec3 wash=textureLod(TEXTURE,nearest,6.15).rgb;
	vec3 sky=mix(vec3(.006,.015,.046),vec3(.51,.69,.91),light);
	vec3 hue=mix(wash,sky,.39+.38*smoothstep(0.,400.,-d));
	hue*=mix(.53,.97,light)*(.73+.27*sin(UV.y*3.14159));
	// Soft bloom of the original colours over the mount, with a narrow
	// double bevel on widescreen. The print itself is never colour-graded.
	float span=1.-smoothstep(0.,112.,-d);
	vec3 halo=textureLod(TEXTURE,nearest,4.4).rgb;
	hue=mix(hue,halo,(.15+.19*light)*span);
	hue*=1.-.43*exp(-abs(d)/14.);
	float ramp=1.-clean;
	float cut=smoothstep(-1.,1.,d);
	if(box.y>1.0){
		float fade=min(box.y*.75,52.);
		cut*=mix(1.,smoothstep(-1.,fade,uv.y*box.w),ramp);
	}
	vec3 base=mix(hue,texture(TEXTURE,clamp(uv,0.,1.)).rgb,cut);
	float phase=sin(drift*TIME*.71+uv.y*4.71);
	float metal=(fine(d+2.6,1.55)*.75+fine(d+7.2,1.)*.38)*smoothstep(0.,50.,box.x);
	base=mix(base,mix(vec3(.95,.7,.34),vec3(.34,.22,.135),light),metal*(1.-clean)*(.71+.24*phase));
	if(clean>.0 && d<.0){
		base=mix(base,sky*.16,.78*clean*smoothstep(0.,12.,-d));
	}
	COLOR=vec4(base,1.);
}
