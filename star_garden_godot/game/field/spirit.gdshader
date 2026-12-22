shader_type canvas_item;
render_mode unshaded;
instance uniform vec4 accent : source_color=vec4(1.,.93,.72,1.);
instance uniform vec4 state=vec4(0.);
instance uniform vec2 cell_index=vec2(0.);
instance uniform vec2 frame_grid=vec2(2.);
instance uniform float mark=0.;

// At native phone resolution a mip step can be wider than an eye.
// Use a fractional offset for the actor sheet only. These sprites share
// one material and keep their original UVs, alpha and light response.
uniform float detail=0.;
varying vec4 tint;
void vertex(){
	tint=COLOR;
}
void fragment(){
	vec2 uv=UV*frame_grid-cell_index;
	vec2 e=TEXTURE_PIXEL_SIZE*frame_grid*2.;
	vec4 ink=texture(TEXTURE,UV,-detail)*tint;
	float a=ink.a;
	vec3 col=ink.rgb;
	// Raised rim on the chosen actor, brief white exposure on a hit. Clamp
	// samples to the same cell of the source sheet even at low mip levels.
	if(state.z>.01) {
		vec2 left=(cell_index+e)/frame_grid;
		vec2 right=(cell_index+1.-e)/frame_grid;
		vec2 dx=TEXTURE_PIXEL_SIZE*max(1.6,state.z*6.);
		float rim=texture(TEXTURE,clamp(UV+vec2(dx.x,0.),left,right)).a;
		rim+=texture(TEXTURE,clamp(UV+vec2(-dx.x,0.),left,right)).a;
		rim+=texture(TEXTURE,clamp(UV+vec2(0.,dx.y),left,right)).a;
		rim+=texture(TEXTURE,clamp(UV+vec2(0.,-dx.y),left,right)).a;
		float m=clamp(rim*.9,0.,1.)*(1.-a)*state.z;
		col=mix(col,accent.rgb*1.8,m);
		a=max(a,m*.98);
	}
	if(state.w>.01){
		float lum=dot(col,vec3(.22,.68,.1));
		col=mix(col,lum*vec3(.36,.24,.63)+vec3(.036,.014,.074),state.w*.85);
	}
	col=mix(col,vec3(1.18,1.16,1.08),state.x);
	// A small sweep follows the silhouette during summon, rank-up and thaw.
	float light=1.-smoothstep(.0,.19,abs(uv.y+uv.x*.11-state.y));
	col+=accent.rgb*(light*.37*step(.002,state.y)+.19*mark);
	COLOR=vec4(col,a);
}
