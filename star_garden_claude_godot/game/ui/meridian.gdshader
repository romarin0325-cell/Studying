shader_type canvas_item;
render_mode unshaded;
uniform float age=0.0;
uniform bool victory;
uniform bool perfect;
uniform vec2 extent;
varying vec2 local;
void vertex(){local=VERTEX/extent;}
void fragment(){
	vec2 p=local-.5;
	p.y*=extent.y/extent.x;
	float r=length(p);
	float a=atan(p.y,p.x+.000001);
	float rays=pow(.5+.5*cos(a*16.+.66*age),7.)*.16+pow(.5+.5*cos(a*35.-1.41*age),3.)*.15;
	float streak=exp(-abs(p.y*.9+.19)*260.)+exp(-abs(p.y*.9-.19)*260.);
	float lens=smoothstep(.07,.3,age)*(1.-smoothstep(.27,.82,age));
	float burn=smoothstep(.01,.25,age);
	float ring=exp(-abs(r-.62*(1.-exp(-age*4.8)))*410.);
	vec3 ember=perfect ? vec3(1.,.637,.186):vec3(1.,.482,.168);
	vec3 teal=perfect ? vec3(.07,.31,.28):vec3(.04,.14,.31);
	vec3 color=vec3(.006,.012,.041)+.03*smoothstep(.18,.42,abs(p.y))*vec3(.19,.45,.93);
	if(victory){
		color+=teal*(.24+1.49*lens)*exp(-9.*r);
		color+=ember*((.32+3.65*lens)*rays*exp(-3.7*r)*smoothstep(.045,.18,r)+.28*streak*(1.-abs(2.*p.x))+.5*lens*ring);
	}else{
		color+=vec3(.24,.035,.093)*exp(-2.9*r)*.35;
		color+=vec3(.18,.067,.11)*streak*(1.-abs(2.*p.x));
	}
	float band=1.-smoothstep(.15,.34,abs(p.y));
	float opacity=burn*(.48+.42*band);
	COLOR=vec4(color,opacity);
}
