shader_type canvas_item;
render_mode unshaded;
#include "res://ui/crisp_kit.gdshaderinc"

// 그림을 판과 같은 기울기로 자른다. 그림을 따로 자를 필요가 없다.
uniform vec2 extent=vec2(100.0,50.0);
uniform float corner=6.0;
uniform float lean=0.0;
uniform vec4 round=vec4(1.0);
uniform vec4 wash : source_color = vec4(0.0);
uniform float wash_from=0.0;
uniform float wash_to=1.0;
uniform vec2 wash_axis=vec2(1.0,0.0);
uniform vec2 melt=vec2(0.0);
uniform float gray=0.0;
uniform float dusk=0.0;
// 오른쪽(+)이나 왼쪽(-) 끝만 비스듬히 자른다. 값은 위아래 폭 차이(px)이고 단추와 같은 방향으로 기운다.
uniform float slash=0.0;
// 비스듬한 끝을 안쪽으로 물린 거리(px). 그림은 제자리에 두고 끝만 움직여 연다.
uniform float held=0.0;
// 강화처럼 축하할 순간에 그림 위를 한 번 지나가는 빛줄기. 0과 1 사이에서만 보인다.
uniform float glint=0.0;
// 0이면 크게 늘린 그림도 그대로 늘린다(저사양).
uniform float redraw=1.0;

// night.gdshader와 같은 밤 보정.
vec3 moon(vec3 c){
	float t=pow(clamp(dot(c,vec3(0.30,0.59,0.11)),0.0,1.0),2.1);
	vec3 n=mix(vec3(0.0040,0.0060,0.0331),vec3(0.0395,0.0685,0.3185),smoothstep(0.0,0.62,t));
	n=mix(n,vec3(0.5711,0.7084,1.0),smoothstep(0.66,1.05,t)*0.62);
	return mix(n,pow(max(c,vec3(0.0)),vec3(2.0))*vec3(0.62,0.70,1.0),0.30);
}

float body(vec2 p,vec2 b,vec4 r4){
	vec2 side=p.x>0.0 ? r4.yz : r4.xw;
	float r=min(p.y<0.0 ? side.x : side.y,min(b.x,b.y));
	vec2 q=abs(p)-b+r;
	return length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-r;
}
varying vec2 at;
varying vec4 tint;
void vertex(){at=VERTEX/max(extent,vec2(1.0));tint=COLOR;}
void fragment(){
	vec2 span=fwidth(UV)/TEXTURE_PIXEL_SIZE;
	float grown=max(span.x,span.y);
	if(redraw>0.5&&grown<0.86){
		#include "res://ui/crisp.gdshaderinc"
		COLOR=mix(crisp_out*tint,COLOR,smoothstep(0.70,0.86,grown));
	}
	vec2 p=(at-0.5)*extent;
	float s=lean/max(extent.y,1.0);
	vec2 b=vec2((extent.x-abs(lean))*0.5,extent.y*0.5);
	float d=body(vec2(p.x+s*p.y,p.y),b,round*corner);
	if(slash!=0.0){
		float run=abs(slash)/max(extent.y,1.0);
		float cutline=held+(slash>0.0 ? p.x-extent.x*0.5+slash*at.y : -p.x-extent.x*0.5-slash*(1.0-at.y));
		d=max(d,cutline/sqrt(1.0+run*run));
	}
	float aa=max(0.32,fwidth(d)*0.62);
	float l=dot(COLOR.rgb,vec3(0.3,0.59,0.11));
	COLOR.rgb=mix(COLOR.rgb,vec3(l)*vec3(0.92,0.97,1.08),gray);
	if(dusk>0.0){COLOR.rgb=mix(COLOR.rgb,moon(COLOR.rgb),dusk);}
	float t=dot(at-0.5,wash_axis)+0.5;
	float k=smoothstep(wash_from,wash_to,t)*wash.a;
	COLOR.rgb=mix(COLOR.rgb,wash.rgb,k);
	if(glint>0.0&&glint<1.0){
		float u=at.x*extent.x+(at.y-0.5)*extent.y*0.2126;
		float g=mix(-0.35,1.35,glint)*extent.x;
		float w=extent.x*0.115;
		float main_=1.0-smoothstep(w-1.2,w+1.2,abs(u-g));
		float thin=1.0-smoothstep(w*0.17-1.0,w*0.17+1.0,abs(u-g+w*1.62));
		COLOR.rgb=mix(COLOR.rgb,vec3(1.0),max(main_*0.62,thin*0.82));
	}
	COLOR.a*=1.0-smoothstep(-aa,aa,d);
	if(melt.x>0.0){COLOR.a*=smoothstep(0.0,melt.x,at.x);}
	if(melt.y>0.0){COLOR.a*=smoothstep(0.0,melt.y,1.0-at.y);}
}
