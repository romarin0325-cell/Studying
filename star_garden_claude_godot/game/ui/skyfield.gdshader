shader_type canvas_item;
render_mode unshaded;

// 화면 바탕. 큰 마름모 면이 겹친 하늘. 천천히 흐르지만 글자보다 앞서지 않는다.
uniform vec2 extent=vec2(430.0,860.0);
uniform vec4 high : source_color = vec4(0.95,0.98,1.0,1.0);
uniform vec4 low : source_color = vec4(0.84,0.92,0.98,1.0);
uniform vec4 facet : source_color = vec4(1.0,1.0,1.0,0.5);
uniform float unit=150.0;
uniform float drift=1.0;
float rnd(vec2 c){return fract(sin(dot(c,vec2(41.7,289.3)))*43758.5453);}
vec2 cell(vec2 p){return vec2(p.x+p.y*0.36,p.x-p.y*0.36);}
void fragment(){
	vec2 p=UV*extent;
	float t=TIME*0.012*drift;
	vec4 c=mix(high,low,smoothstep(0.0,1.0,UV.y*0.86+UV.x*0.14));
	vec2 a=cell(p+vec2(t*160.0,-t*60.0))/unit;
	vec2 b=cell(p*1.0+vec2(-t*90.0,t*40.0)+37.0)/(unit*2.15);
	float v=(rnd(floor(a))-0.5)*0.55+(rnd(floor(b)+9.0)-0.5)*0.9;
	float tri=step(fract(a.x)+fract(a.y),1.0);
	v+=(rnd(floor(a)+tri*17.0)-0.5)*0.35;
	float rim=smoothstep(0.02,0.9,UV.y)*0.55+0.45;
	c.rgb=mix(c.rgb,facet.rgb,clamp(v,0.0,1.0)*facet.a*rim);
	c.rgb=mix(c.rgb,c.rgb*c.rgb,clamp(-v,0.0,1.0)*0.10*rim);
	COLOR=c*COLOR;
}
