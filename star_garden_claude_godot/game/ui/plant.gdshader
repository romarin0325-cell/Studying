shader_type canvas_item;
render_mode unshaded;
// 투명 배경으로 다시 그린 화분 시트(garden-beds*.webp)를 그린다.
// 화분은 가만히 서 있고 입구 위의 식물만 조금 흔들린다.
uniform float extent = 160.;
uniform float brim = .5;
uniform float phase = 0.;
uniform bool asleep = false;
uniform bool still = false;
uniform vec4 light : source_color = vec4(.5,.7,1.,1.);
uniform float wet = 0.;
const vec2 CELL = vec2(.25,1./3.);
varying vec2 pt;
varying vec4 tone;
void vertex(){
	pt=VERTEX/max(1.,extent);
	tone=COLOR;
}
void fragment(){
	float up=clamp((brim-pt.y)/max(.05,brim),0.,1.);
	float sway=(still||asleep)?0.:(sin(TIME*1.31+phase)+.38*sin(TIME*2.77+phase*1.9))*.0098*up*up;
	float x=fract(UV.x/CELL.x)+sway;
	vec4 s=texture(TEXTURE,UV+vec2(sway*CELL.x,0.));
	s.a*=step(.004,x)*step(x,.996);
	vec3 c=s.rgb;
	// 물을 준 순간 화단 색의 빛이 아래에서 위로 지나간다.
	c+=light.rgb*wet*(.30+.55*up);
	if(asleep){
		float luma=dot(c,vec3(.26,.62,.12));
		c=mix(c,vec3(luma)*vec3(.62,.74,.92)+vec3(.06,.09,.15),.9);
		s.a*=.82;
	}
	COLOR=vec4(c,s.a)*tone;
}
