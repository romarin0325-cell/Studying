shader_type canvas_item;
render_mode unshaded;

// 두 톤 아이콘. 빨강=본체, 초록=강조, 파랑=빈틈.
uniform vec4 ink : source_color = vec4(0.11,0.17,0.34,1.0);
uniform vec4 accent : source_color = vec4(0.15,0.76,0.87,1.0);
uniform vec4 gap : source_color = vec4(1.0);
void fragment(){
	vec4 t=texture(TEXTURE,UV);
	vec3 k=t.rgb/max(t.r+t.g+t.b,0.0001);
	vec4 c=ink*k.r+accent*k.g+gap*k.b;
	COLOR=vec4(c.rgb,c.a*t.a)*vec4(1.0,1.0,1.0,COLOR.a);
}
