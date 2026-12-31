shader_type canvas_item;
render_mode unshaded;
// 낮 그림 한 장을 밤 장면으로 바꾼다. 곱하기만 하면 뿌연 파랑이 되므로
// 밝은 하늘을 먼저 눌러 대비를 만들고 그 위에 달빛 색을 입힌다.
uniform vec4 deep : source_color = vec4(0.05,0.07,0.20,1.0);
uniform vec4 mid : source_color = vec4(0.22,0.29,0.60,1.0);
uniform vec4 lite : source_color = vec4(0.78,0.86,1.0,1.0);
uniform float keep=0.30;
uniform float gain=1.0;
void fragment(){
	vec3 c=COLOR.rgb;
	float l=dot(c,vec3(0.30,0.59,0.11));
	float t=pow(clamp(l,0.0,1.0),2.1);
	vec3 n=mix(deep.rgb,mid.rgb,smoothstep(0.0,0.62,t));
	n=mix(n,lite.rgb,smoothstep(0.66,1.05,t)*0.62);
	vec3 own=pow(max(c,vec3(0.0)),vec3(2.0))*vec3(0.62,0.70,1.0);
	COLOR.rgb=mix(n,own,keep)*gain;
}
