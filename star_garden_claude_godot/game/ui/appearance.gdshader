shader_type canvas_item;
render_mode unshaded;
uniform vec2 extent=vec2(300.,400.);
uniform vec4 tone : source_color = vec4(1.,.81,.58,1.);
uniform float progress=0.;
uniform float wash=0.;
uniform float glow=0.;
varying vec2 point;
varying vec4 tint;
void vertex(){
	point=VERTEX/max(extent,vec2(1.));
	tint=COLOR;
}
void fragment(){
	vec4 src=texture(TEXTURE,UV);
	float v=point.y+point.x*.14;
	float rim=v-progress*1.45+.14;
	float mask=1.-smoothstep(-.078,.07,rim);
	vec3 shadow=vec3(.009,.021,.069)+tone.rgb*(.085+.12*v);
	vec3 fill=mix(shadow,src.rgb,mask);
	fill+=tone.rgb*exp(-55.*abs(rim))*(.91+wash);
	float a=smoothstep(.02,.49,src.a)*(1.-smoothstep(.55,.99,src.a));
	fill+=tone.rgb*a*glow*1.6;
	fill=mix(fill,vec3(1.,.92,.7)*1.6,wash*.64);
	COLOR=vec4(fill,src.a)*tint;
}
