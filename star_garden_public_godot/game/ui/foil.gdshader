shader_type canvas_item;
render_mode unshaded;
// Guilloche engraving on the inside of a keepsake.
uniform vec4 metal : source_color = vec4(1.,.8,.4,1.);
uniform float ratio = 1.;
uniform float opacity = 1.;
float stroke(float dist,float s){
	float aa = max(.0012, fwidth(dist)*.54);
	return 1.-smoothstep(s-aa,s+aa,abs(dist));
}
void fragment(){
	vec2 p = (UV-vec2(.5,.46))*vec2(1.,ratio);
	float a = atan(p.y,p.x+.0001);
	float r = length(p);
	float r1 = r-.33+.059*cos(8.*a);
	float outer = stroke(r-.44,.00165)+.72*stroke(r-.42,.0017);
	float rose = stroke(r1,.0019)+.71*stroke(r-.353+.06*cos(8.*a-.65),.00205);
	float pin = stroke(r-.46+.043*cos(16.*a+.56),.00202);
	float lines = abs(sin(52.*a+.31*sin(6.*a)));
	float spec = smoothstep(.57,.996,lines)*smoothstep(.28,.68,r);
	float cover = smoothstep(.0,.06,min(UV.x,1.-UV.x))*smoothstep(.0,.13,min(UV.y,1.-UV.y));
	float glow = max(0.,1.-r*1.87);
	float frame = outer*.21+rose*.156+pin*.16+spec*.066;
	COLOR = vec4(mix(metal.rgb,vec3(1.,.94,.85),.34*glow),clamp(cover*(frame+.28*glow)*opacity,0.,1.));
}
