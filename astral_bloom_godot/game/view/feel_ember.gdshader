shader_type canvas_item;
render_mode blend_add, unshaded;
varying vec4 hue;
void vertex(){hue=COLOR;}
void fragment(){
	// Effect art in one colour: its brightness carries the colour, and its hot centre stays hot.
	vec4 t=texture(TEXTURE,UV);
	float l=dot(t.rgb,vec3(.3,.59,.11));
	COLOR=vec4(l*(hue.rgb+.32),t.a*hue.a);
}
