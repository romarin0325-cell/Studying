shader_type canvas_item;
render_mode unshaded;
uniform vec4 metal : source_color = vec4(.4,.7,1.,1.);
uniform float warmth = 0.;
uniform float day = 0.;
uniform float active = 0.;
uniform bool still = false;
float stroke(float d, float w) {
	float aa = max(.0015, fwidth(d)*.65);
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}
void fragment() {
	vec2 p=UV*2.-1.;
	p*=vec2(1.08,1.72);
	p.y+=.34;
	float r=length(p);
	float aa=max(.0015,fwidth(r)*.65);
	float lower=length(vec2(p.x*1.032,max(0.,p.y-.472)));
	float rim=1.-smoothstep(.985-aa,.985+aa,r);
	float foot=(1.-smoothstep(.988-aa,.988+aa,lower))*smoothstep(-.1,.0,p.y);
	float curve=asin(clamp(p.x,-1.,1.));
	float phase=.55+.45*cos(curve*22.);
	vec3 gold = mix(vec3(.74,.52,.18),metal.rgb,.39);
	vec3 slate = mix(vec3(.019,.06,.085),vec3(.083,.032,.026),warmth);
	vec3 side = slate*(.31+.49*phase);
	float inset=max(.0,p.y-sqrt(max(.0,.91-p.x*p.x)));
	side += gold*.46*stroke(inset-.365,.033);
	side += gold*.33*stroke(inset-.225,.09)*pow(phase,4.);
	vec3 top = mix(slate*.5,slate*2.8,smoothstep(.29,.987,r));
	float a=atan(p.y,p.x+.0001);
	float t=still?.0:TIME;
	float reflection = .5+.5*sin(4.*a+.58*t);
	float glow = (1.-smoothstep(.52,.94,r))*(.19+.19*reflection);
	top+=metal.rgb*glow*(.47+active);
	top+=gold*stroke(r-.945,.027)*(.69+.31*reflection+.44*active);
	top+=gold*stroke(r-.795,.018)*(.39+.5*active);
	top+=gold*stroke(r-.878,.065)*pow(abs(cos(a*20.)),15.)*.22;
	top*=.96-.68*(1.-smoothstep(.08,.6,r));
	// 낮에는 흰 돌 받침. 테두리와 빛깔만 화단 색을 따른다.
	vec3 stone=mix(vec3(.72,.80,.92),vec3(.95,.975,1.),smoothstep(-.9,.9,-p.y));
	stone=mix(stone,metal.rgb,(1.-smoothstep(.1,.86,r))*(.20+.34*active));
	stone=mix(stone,metal.rgb*.82,stroke(r-.86,.022)*(.55+.45*active));
	vec3 wall=mix(vec3(.52,.62,.79),vec3(.70,.79,.92),phase);
	side=mix(side,wall,day);
	top=mix(top,stone,day);
	vec3 result=mix(side,top,rim);
	COLOR=vec4(result,max(rim,foot));
}
