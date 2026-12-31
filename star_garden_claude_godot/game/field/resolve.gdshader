shader_type canvas_item;
render_mode unshaded;

// The arena is a linear HDR render target. Preserve hue at the shoulder
// before the main canvas glow samples it. Work on alpha edges in the source
// sheet at import time, never at screen resolution.
uniform float definition : hint_range(0., .25)=.14;
// 전장 가장자리를 배경에 녹이는 폭. 왼쪽, 위, 오른쪽, 아래 (0이면 끝까지 채운다)
uniform vec4 melt=vec4(0.);
void fragment(){
	vec3 center=COLOR.rgb;
	vec2 t=TEXTURE_PIXEL_SIZE*1.0;
	if(definition>.001) {
		vec3 n=texture(TEXTURE, UV-vec2(0.,t.y)).rgb;
		vec3 s=texture(TEXTURE, UV+vec2(0.,t.y)).rgb;
		vec3 w=texture(TEXTURE, UV-vec2(t.x,0.)).rgb;
		vec3 e=texture(TEXTURE, UV+vec2(t.x,0.)).rgb;
		vec3 low=min(center,min(min(n,s),min(w,e)));
		vec3 high=max(center,max(max(n,s),max(w,e)));
		vec3 amp=clamp(1.6*min(center-low,high-center),vec3(0.),vec3(.11));
		center+=clamp((4.*center-n-s-w-e)*definition, -amp, amp);
	}
	float peak=max(max(center.r,center.g),center.b);
	float d=max(0.,peak-.74);
	float roll=.74+d/(1.+d*2.5)+min(.6,d*.075);
	center*=min(1.,roll/max(.001,peak));
	vec4 far=vec4(UV,1.-UV);
	vec4 k=mix(vec4(1.),smoothstep(vec4(0.),max(melt,vec4(.0001)),far),step(vec4(.0001),melt));
	COLOR=vec4(center,COLOR.a*k.x*k.y*k.z*k.w);
}
