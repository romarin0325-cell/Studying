shader_type canvas_item;
render_mode unshaded;
uniform float phase=0.;
uniform float padding=1.;
uniform float alert=0.;
uniform float broken=0.;
// Arch with the original gravel, leaves and masonry. Distort light only
// inside the amethyst. The frame is the final quarter of the creatures atlas.
void fragment(){
	vec2 p=((UV*4.-3.5)*padding+vec2(.01,-.018))*vec2(6.7,3.7);
	float d=length(p);
	float k=1.-smoothstep(.72,.96,d);
	float wave=sin(d*22.-phase*4.1);
	float a=atan(p.y,p.x+.0001);
	float bend=1.-.037*k*wave;
	vec2 q=mat2(vec2(0.,1.),vec2(-1.,0.))*p;
	vec2 sample_at=UV+(p*(bend-1.)+q*k*.066*sin(phase*2.-d*7.))/(vec2(26.8,14.8)*padding);
	vec4 stone=texture(TEXTURE,sample_at);
	float tail=pow(max(0.,sin(a*3.+d*15.-phase*4.)),6.);
	vec3 crystal=stone.rgb+vec3(.35,.13,.78)*k*(tail*.64+wave*.1+.19);
	crystal+=vec3(.69,.30,1.18)*k*smoothstep(.34,.96,sin(phase*2.-d*5.))*.30;
	crystal=mix(crystal,vec3(.42,.015,.067)+crystal*vec3(1.2,.53,.18),alert*k);
	vec3 ash=vec3(.11,.067,.18)*dot(crystal,vec3(.25,.72,.18));
	COLOR=vec4(mix(crystal,ash,broken),stone.a);
}
