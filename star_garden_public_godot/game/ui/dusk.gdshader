shader_type canvas_item;
render_mode unshaded;
uniform sampler2D source : hint_screen_texture,repeat_disable,filter_linear_mipmap;
uniform float power=0.37;
void fragment(){
	vec2 v=UV*2.-1.;
	vec3 scene=textureLod(source,SCREEN_UV,1.74).rgb;
	COLOR.rgb=mix(vec3(.002,.005,.016),scene,power*clamp(.74-.12*dot(v,v),.24,.74));
	COLOR.a=1.;
}
