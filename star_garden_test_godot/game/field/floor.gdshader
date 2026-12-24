shader_type canvas_item;
// One original painted backdrop and an authored three-channel relief map.
// All light donors are masked to the stone, so a character's face cannot
// acquire a second cast shadow. The track has the same 720x780 coordinates.
uniform sampler2D carving: filter_linear_mipmap, repeat_disable;
uniform vec3 slate : source_color=vec3(.24,.35,.43);
uniform vec3 brass : source_color=vec3(.93,.79,.47);
uniform vec3 sun : source_color=vec3(1.,.71,.38);
uniform vec2 bearing=vec2(0.,-1.);
uniform float phase=0.;
uniform float morning=0.;
uniform float daylight=0.;
uniform float danger=0.;
uniform bool sdr=false;
uniform bool quiet=false;
varying vec2 relative;
varying float foil;
void vertex(){
	relative=UV;
}
float flare(vec2 v){
	float d=clamp(1.-dot(v,v),0.,1.);
	return d*d;
}
vec3 display_to_linear(vec3 x){return x*x;}
vec3 linear_to_display(vec3 x){return sqrt(max(x,vec3(0.)));}
void fragment(){
	vec2 p=relative*vec2(720.,780.);
	vec2 q=p-vec2(360.,424.);
	vec2 limits=TEXTURE_PIXEL_SIZE*1.45;
	vec3 raw=texture(TEXTURE,clamp(UV,limits,vec2(1.)-limits)).rgb;
	vec3 map=texture(carving,relative).rgb;
	float height=map.g;
	float coverage=map.r;
	foil=map.b;
	vec3 stone=sdr?display_to_linear(slate):slate;
	vec3 metal=sdr?display_to_linear(brass):brass;
	vec3 rgb=sdr?display_to_linear(raw):raw;
	vec3 radiance=mix(vec3(.37,.68,1.),sdr?display_to_linear(sun):sun,morning);
	float edge=max(abs(relative.x-.5),abs(relative.y-.5));
	float vignette=smoothstep(.31,.53,edge);
	float high=1.-smoothstep(-100.,620.,p.y);
	vec2 window=(p-vec2(mix(207.,507.,morning),33.))/vec2(390.,360.);
	float sky=flare(window);
	float shine=.24;
	float rays=.17;
	if(!quiet){
		float aim=dot(q,bearing)*inversesqrt(dot(q,q)+1.);
		shine=smoothstep(.82,1.,abs(aim));
		float x=window.x/(window.y+1.23);
		rays=smoothstep(.29,1.36,sin(x*18.+phase*.18)+.34*sin(x*61.-phase*.1));
	}
	rgb*=mix(vec3(.81,.94,1.05),vec3(1.21,.86,.86),morning);
	rgb*=mix(.84,1.,high);
	rgb+=morning*vec3(.18,.049,.036)*sky*(.75+high);
	rgb*=1.-.38*vignette;
	rgb+=radiance*sky*(.065+.105*rays);
	// Sample the paving beneath the inlay. Highlights follow the upper bevel.
	float path=smoothstep(231.,253.,max(abs(q.x),abs(q.y)));
	float relief=.102+2.62*height*height;
	vec3 grain=mix(rgb/(.26+rgb),rgb,.18);
	vec3 stone_vein=clamp((grain-vec3(.24))*.79,vec3(-.13),vec3(.18));
	vec3 albedo=stone*mix(.95,1.04,path)+grain*mix(.016,.117,path);
	albedo=mix(albedo,albedo.gbr,.028*path);
	albedo*=1.+stone_vein;
	vec3 cut=albedo*relief;
	vec3 bronze=mix(metal*.38,metal*(.88+.45*shine),height);
	cut=mix(cut,bronze,min(foil*mix(.49,.84,path),1.));
	cut+=foil*shine*vec3(.49,.53,.56)*(.098+.51*path);
	rgb=mix(rgb,cut,coverage);
	rgb+=vec3(.53,.066,.028)*vignette*danger*danger*.74;
	NORMAL=normalize(vec3(-dFdx(height),-dFdy(height),.37));
	COLOR=vec4(sdr?linear_to_display(rgb):rgb,1.);
}
void light(){
	float edge=clamp(dot(NORMAL,LIGHT_DIRECTION),0.,1.);
	float polish=foil*edge*edge*edge;
	vec3 reflection=COLOR.rgb*(.52+.27*edge)+vec3(.022+.24*polish);
	LIGHT=vec4(reflection*LIGHT_COLOR.rgb*LIGHT_ENERGY*(sdr?.68:1.),LIGHT_COLOR.a);
}
