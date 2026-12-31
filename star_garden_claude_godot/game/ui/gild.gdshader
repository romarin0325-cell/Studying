shader_type canvas_item;
render_mode unshaded;
uniform float t = 0.0;
uniform float flare = 0.0;
varying vec4 modulation;
void vertex(){modulation=COLOR;}
void fragment(){
	vec2 p=UV;
	// Use the next sharper mip level to retain small engraved counters.
	COLOR=texture(TEXTURE,p,-.36)*modulation;
	float tilt=p.x+.13*(p.y-.5);
	float sweep=1.-smoothstep(.015,.136,abs(tilt-t));
	float quick=1.-smoothstep(.003,.029,abs(tilt-t-.03));
	float edge=1.-smoothstep(0.,.18,abs(p.y-.25));
	vec3 beam=vec3(1.,.82,.55)*(.55*sweep+.74*quick)+vec3(.04,.053,.084)*edge;
	COLOR.rgb+=beam+vec3(1.,.86,.66)*flare;
}
