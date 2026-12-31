shader_type canvas_item;
render_mode unshaded;
// 창 뒤 화면을 흐리고 남색으로 눌러 창만 또렷하게 남긴다.
uniform sampler2D source : hint_screen_texture,repeat_disable,filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.06,0.11,0.27,0.62);
void fragment(){
	vec3 scene=textureLod(source,SCREEN_UV,2.2).rgb*0.5+textureLod(source,SCREEN_UV,3.2).rgb*0.5;
	COLOR.rgb=mix(scene,tint.rgb,tint.a);
	COLOR.a=1.;
}
