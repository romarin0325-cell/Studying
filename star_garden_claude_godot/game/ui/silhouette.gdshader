shader_type canvas_item;
render_mode unshaded;
// 정체를 숨긴 한 색 그림자에서 원래 그림으로 바뀐다.
uniform vec4 tone : source_color = vec4(0.2,0.3,0.6,1.0);
uniform float show=0.0;
uniform float flash=0.0;
varying vec4 tint;
void vertex(){tint=COLOR;}
void fragment(){
	vec4 s=texture(TEXTURE,UV);
	vec3 c=mix(tone.rgb,s.rgb,show);
	c=mix(c,vec3(1.0),flash);
	COLOR=vec4(c,s.a)*tint;
}
