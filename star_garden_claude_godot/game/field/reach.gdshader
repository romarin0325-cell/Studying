shader_type canvas_item;
render_mode unshaded;
// 고른 동료의 사거리가 닿는 길. 길 모양 그대로 밝히고 테두리를 둘러 밝은 바닥에서도 바로 보인다.
uniform vec2 center=vec2(360.,424.);
uniform float radius=200.;
uniform float clock=0.;
uniform vec4 tint : source_color=vec4(.08,.74,.87,1.);
void fragment(){
	vec2 p=UV*vec2(720.,780.);
	vec2 q=abs(p-vec2(360.,424.))-vec2(284.,282.);
	float lane=abs(length(max(q,0.))+min(max(q.x,q.y),0.));
	float aa=max(fwidth(p.x),.5);
	float d=length(p-center)-radius;
	float inside=1.-smoothstep(-aa,aa,d);
	float road=1.-smoothstep(31.-aa,31.+aa,lane);
	// 비스듬한 결이 천천히 흘러 움직이지 않는 바닥 무늬와 구별된다.
	float band=smoothstep(.46,.54,abs(fract((p.x+p.y)*.021-clock*.35)-.5)*2.);
	float curb=1.-smoothstep(1.5,1.5+aa,abs(lane-30.));
	float cut=(1.-smoothstep(1.5,1.5+aa,abs(d+1.6)))*road;
	float line=max(curb*inside,cut);
	float halo=max((1.-smoothstep(3.4,3.4+aa,abs(lane-30.)))*inside,(1.-smoothstep(3.4,3.4+aa,abs(d+1.6)))*road);
	float a=road*inside*(.30+.13*band);
	vec3 c=mix(tint.rgb,vec3(1.),line);
	COLOR=vec4(c,max(max(a,halo*.80),line*.96)*tint.a);
}
