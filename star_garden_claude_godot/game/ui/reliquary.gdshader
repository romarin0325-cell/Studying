shader_type canvas_item;
render_mode unshaded;
// A canopy round the full-size actor. Distances measured in card widths.
uniform vec4 rim : source_color = vec4(1.,.79,.35,1.);
uniform vec4 tint : source_color = vec4(.18,.19,.53,1.);
uniform vec4 blue : source_color = vec4(.04,.075,.2,1.);
uniform float time=0.;
uniform float ratio=1.39;
float line(float d,float w,float aa){
	float r=max(aa,w);
	return w/r*(1.-smoothstep(r-aa,r+aa,abs(d)));
}
float gem(vec2 p,float r,float aa){
	vec2 q=abs(p);
	float d=max(q.x,q.y)+min(q.x,q.y)*2.65;
	return 1.-smoothstep(r-aa,r+aa,d);
}
void fragment(){
	vec2 uv=UV;
	vec2 p=(uv-vec2(.5,.5))*vec2(1.,ratio);
	float a=length(vec2(dFdx(p.x),dFdy(p.x)));
	float px=clamp(a*.57,.0007,.006);
	float t=time*.7;
	// Arches, a scalloped transom and the long jambs beneath it.
	vec2 q=vec2(abs(p.x),p.y+ratio*.143);
	float arch=length(vec2(q.x,min(.0,q.y)));
	float d=arch-.441;
	float m=atan(max(.0,-q.y),q.x+.00001);
	float top=1.-smoothstep(.24,.79,uv.y);
	float angle=mod(16.*m,6.28319)-3.141593;
	float roll=.009*cos(angle)+.003*cos(2.*angle);
	float gate=1.-smoothstep(.67,.946,uv.y);
	float border=line(d,.0023,px)*.94+line(d+.012,.0012,px)*.74;
	border+=line(d+.035+roll,.0016,px)*.45;
	border+=line(d-.015,.0012,px)*.7*smoothstep(.05,.16,m);
	float crest=gem(vec2(q.x-.4405,q.y),.038,px);
	crest+=gem(vec2(q.x-.449,q.y-.096),.015,px);
	crest+=gem(vec2(arch-.447,angle*.022),.017,px)*top;
	float sweep=pow(max(0.,cos(4.*m-t*1.36)),8.);
	vec3 gold=mix(rim.rgb,vec3(1.,.95,.8),.13+.67*sweep);
	vec3 sky=mix(blue.rgb,tint.rgb,.49*top+.105);
	float fall=1.-smoothstep(.095,.554,length(p*vec2(1.,1.05)+vec2(.0,.086)));
	float feather=1.-smoothstep(-.026,.003,d);
	vec3 base=sky*mix(.79,1.32,fall);
	base+=rim.rgb*(fall*.12+.025*(1.-smoothstep(.05,.35,abs(d))));
	float rad=length(p-vec2(.0,-.135));
	float phi=atan(p.y+.135,p.x+.0001);
	float wheel=line(rad-.309,.0014,px)+line(rad-.326,.0018,px);
	wheel+=line(rad-.348-.018*cos(14.*phi+.18*t),.0014,px);
	float reeds=.5+.5*cos(66.*phi+.37*sin(7.*phi-t));
	float rays=pow(max(.0,reeds),4.)*smoothstep(.18,.25,rad)*(1.-smoothstep(.32,.49,rad));
	base+=gold*(wheel*.12+rays*.073);
	float field=max(gate*.8,.95*smoothstep(.68,.91,uv.y));
	float core=feather*field;
	float end=1.-smoothstep(.86,.999,uv.y);
	float shine=clamp(border*gate+crest,0.,1.);
	vec3 paint=mix(base,gold,shine);
	float glow=exp(-abs(d)*92.)*gate*.36;
	glow+=.61*exp(-length(vec2(q.x-.441,q.y))*44.);
	paint+=gold*(glow+crest*.74);
	float alpha=max(core*end,clamp(shine+glow,0.,1.));
	COLOR*=vec4(paint,alpha);
}
