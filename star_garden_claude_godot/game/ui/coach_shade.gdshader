shader_type canvas_item;
render_mode unshaded;
// 안내 중인 버튼만 남기고 화면을 남색으로 가라앉힌다. 테두리는 납작한 선과
// 네 모서리 꺾쇠, 바깥으로 퍼지는 얇은 선 하나로만 알린다.

uniform vec2 extent = vec2(430.,860.);
uniform vec2 center = vec2(.5);
uniform vec2 radius = vec2(50.);
uniform float amount = 1.;
uniform float clock = 0.;
uniform float hush = .796;
uniform float nudge = 0.;
uniform vec4 tint : source_color = vec4(1.,.878,.29,1.);
uniform vec4 night : source_color = vec4(.047,.078,.215,1.);

float sdf(vec2 pt, vec2 halfsize, float r) {
	vec2 d = abs(pt)-halfsize+r;
	return length(max(d,0.))+min(max(d.x,d.y),0.)-r;
}
void fragment(){
	vec2 pt=UV*extent-center;
	float r = min(9.,min(radius.x,radius.y)*.5);
	float gap = 3.5+(.5+.5*sin(clock*4.6))*1.8+nudge*4.;
	float d = sdf(pt,radius,r);
	float aa = max(.7,fwidth(d));
	float edge = 1.-smoothstep(.9,.9+aa,abs(d-gap));
	vec2 q = radius-abs(pt);
	float arm = clamp(min(radius.x,radius.y)*.42,9.,17.);
	float bracket = (1.-smoothstep(2.3,2.3+aa,abs(d-gap)))*(1.-smoothstep(arm,arm+1.2,max(q.x,q.y)));
	float phase = fract(clock*.62);
	float ping = (1.-smoothstep(1.,1.+aa,abs(d-gap-phase*17.)))*(1.-phase)*(1.-phase)*.75;
	float fog = hush*.80*smoothstep(-.7,.7,d);
	float mark = clamp(edge*.9+bracket+ping,.0,1.);
	COLOR=vec4(mix(night.rgb,tint.rgb,mark),amount*max(fog,mark));
}
