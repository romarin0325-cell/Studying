shader_type canvas_item;
render_mode blend_add, unshaded;
varying vec4 hue;
void vertex(){hue=COLOR;}
void fragment(){
	COLOR=vec4(hue.rgb,texture(TEXTURE,UV).a*hue.a);
}
