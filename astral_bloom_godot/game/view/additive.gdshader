shader_type canvas_item;
render_mode blend_add, unshaded;
instance uniform vec2 pilot;
instance uniform vec2 face;
varying vec2 in_field;
void vertex(){
	in_field = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment(){
	// Hold out faces from flares. Live bullet, laser and core layers are separate.
	float pilot_weight = smoothstep(18.0,49.0,length((in_field-pilot)*vec2(1.0,.94)));
	float enemy_weight = smoothstep(8.0,40.0,length((in_field-face)*vec2(.82,1.0)));
	COLOR.a *= mix(.045,1.,pilot_weight) * mix(.39,1.,enemy_weight);
}