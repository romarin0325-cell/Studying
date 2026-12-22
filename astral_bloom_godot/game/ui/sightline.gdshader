shader_type canvas_item;
render_mode unshaded;
instance uniform vec2 pilot_px;
instance uniform float feather_px = 52.0;
void fragment(){
	float d = distance(FRAGCOORD.xy,pilot_px)/max(1.0,feather_px);
	COLOR.a *= smoothstep(0.225,1.07,d);
}