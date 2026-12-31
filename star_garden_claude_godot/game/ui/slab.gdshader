shader_type canvas_item;
render_mode unshaded;

// 모든 버튼, 판, 꼬리표의 바탕. 기울기와 모서리, 면 무늬, 그림자를 한 번에 그린다.
// 사각형은 화면 배치 단위(pt)로 계산하므로 창 크기가 달라도 선 굵기가 일정하다.
uniform vec2 extent=vec2(100.0,50.0);
uniform float bleed=0.0;
uniform vec4 high : source_color = vec4(1.0);
uniform vec4 low : source_color = vec4(1.0);
uniform vec4 trim : source_color = vec4(0.0);
uniform vec4 drop : source_color = vec4(0.0);
uniform vec4 glow : source_color = vec4(0.16,0.77,0.88,1.0);
uniform vec4 round=vec4(1.0);
uniform float corner=6.0;
uniform float edge=1.0;
uniform float lean=0.0;
uniform float lip=0.0;
uniform float facet=0.0;
uniform float depth=0.0;
uniform float soft=5.0;
uniform float grid=0.0;
uniform float fade=0.0;
uniform float lit=0.0;
uniform float pulse=0.0;
uniform float shine=0.0;

float body(vec2 p,vec2 b,vec4 r4){
	vec2 side=p.x>0.0 ? r4.yz : r4.xw;
	float r=min(p.y<0.0 ? side.x : side.y,min(b.x,b.y));
	vec2 q=abs(p)-b+r;
	return length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-r;
}

void fragment(){
	vec2 p=(UV-0.5)*(extent+vec2(2.0*bleed));
	float s=lean/max(extent.y,1.0);
	vec2 b=vec2((extent.x-abs(lean))*0.5,extent.y*0.5);
	vec2 u=vec2(p.x+s*p.y,p.y);
	vec4 r4=round*abs(corner);
	float d=body(u,b,r4);
	float aa=max(0.32,fwidth(d)*0.62);
	float mask=1.0-smoothstep(-aa,aa,d);
	float y=clamp(p.y/extent.y+0.5,0.0,1.0);
	vec4 fill=mix(high,low,y);

	// 오른쪽 끝에서 접히는 면. 버튼이 평평해 보이지 않게 하는 유일한 무늬.
	if(facet!=0.0){
		float w=b.x-u.x;
		float t=p.y+b.y;
		float n=extent.y;
		float a=step(w,n*1.02-t*0.62);
		float c=step(w,n*0.30+t*0.66);
		float e=step(b.x+u.x,n*0.46-t*0.40);
		fill.rgb+=vec3(facet)*(0.55*a+0.45*c+0.40*e);
	}
	if(grid>0.0){
		vec2 g=abs(fract((p+extent*0.5)/13.0-0.5)-0.5)*13.0;
		float cell=1.0-smoothstep(0.35,0.95,min(g.x,g.y));
		fill.rgb=mix(fill.rgb,trim.rgb,cell*grid);
	}
	if(lip>0.0){
		fill.rgb*=mix(1.0,0.80,smoothstep(b.y-lip-aa,b.y-lip+aa,p.y));
	}
	fill.rgb=mix(fill.rgb,mix(fill.rgb,glow.rgb,0.16),lit);
	fill.rgb+=vec3(0.10,0.12,0.14)*pulse;
	if(shine>0.0){
		float x=fract(TIME*0.27)*3.4-0.9;
		fill.rgb+=vec3(0.36)*shine*(1.0-smoothstep(0.0,0.075,abs((u.x/extent.x+0.5)-x)));
	}
	vec4 ring=mix(trim,vec4(glow.rgb,max(trim.a,lit)),lit);
	float w=edge+lit*0.7;
	float rim=w>0.01 ? smoothstep(-w-aa,-w+aa,d)*ring.a : 0.0;
	fill.rgb=mix(fill.rgb,ring.rgb,rim);
	fill.a=max(fill.a,rim);
	fill.a*=mask;

	vec4 result=fill;
	if(drop.a>0.0){
		float ds=body(vec2(u.x+s*(-depth),u.y-depth),b,r4);
		float sa=drop.a*(1.0-smoothstep(-soft,soft,ds));
		// 반투명한 판 아래로 그림자가 비치지 않게 바깥에만 둔다.
		sa*=1.0-mask;
		float oa=fill.a+sa*(1.0-fill.a);
		result=vec4((fill.rgb*fill.a+drop.rgb*sa*(1.0-fill.a))/max(oa,0.0001),oa);
	}
	result.a*=mix(1.0,1.0-smoothstep(0.45,1.0,abs(UV.x-0.5)*2.0),fade);
	COLOR*=result;
}
