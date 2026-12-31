shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// 장판. 시뮬레이션 좌표에서 같은 종류를 한 번에 그린다. 겹친 안쪽 선은 그리지 않는다.
// 아군이 깐 장판은 바닥에 번진 불, 물웅덩이, 소용돌이로 보여 준다. 꽉 찬 붉은 원은 보스의 위험 예고와 헷갈린다.
// 실제 반경은 가는 점선으로만 알리고, 효과가 닿는 길 위에만 진하게 칠한다.
uniform vec4 bounds=vec4(0.,0.,8.,8.);
uniform vec4 sites[75]; // 중심, 반지름, 번진 정도
uniform int count=0;
uniform vec4 ember : source_color = vec4(1.,.25,.03,1.);
uniform vec4 rim : source_color = vec4(1.,.93,.75,1.);
uniform vec4 ash : source_color = vec4(.18,.02,.05,1.);
uniform float phase=0.;
uniform float strike=0.;
uniform int kind=0;
uniform bool sparse=false;
uniform float dark=0.; // 밤 전장에서는 불빛을 더한다. 낮에는 밝은 바닥이 분홍으로 뜨지 않게 덮어 그린다.

float hash(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*43758.5453); }
float noise(vec2 p){
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
// 캔버스가 선형 색을 쓰므로 눈으로 고른 색을 옮겨 쓴다.
vec3 hue(float r,float g,float b){ return pow(vec3(r,g,b),vec3(2.2)); }
void fragment(){
	vec2 p=bounds.xy+UV*bounds.zw;
	float d=8192.;
	vec3 near=vec3(0.);
	float aa=clamp(fwidth(p.x)*.7,.44,1.6);
	for(int i=0;i<count;i++){
		vec4 z=sites[i];
		// 생길 때 가운데에서 번지고 꺼질 때 가운데로 사그라든다. 투명도로 지우면 겹친 이웃과의 경계가 직선으로 잘려 보인다.
		float dist=length(p-z.xy)-z.z*z.w*(2.-z.w);
		if(dist<d){ d=dist; near=z.xyz; }
	}
	if(d>(kind==0?18.:5.)) discard;
	// 길 가운데 선까지의 거리. 길은 (76,142)-(644,684) 사각형을 따라 돈다.
	vec2 q=abs(p-vec2(360.,413.))-vec2(284.,271.);
	float lane=abs(length(max(q,0.))+min(max(q.x,q.y),0.));
	float road=1.-smoothstep(32.,43.,lane);
	float t=phase;
	vec2 v=p-near.xy;
	float R=length(v);
	float turn=atan(v.y,v.x);

	// 가장자리가 고르지 않은 자국
	float wob=noise(p*.050+vec2(t*.20,-t*.28))-.5;
	float e=d+wob*17.+5.;
	float inside=1.-smoothstep(-4.,1.,e);
	float core=clamp(-e/34.,0.,1.);
	vec3 c=ember.rgb;
	float a=0.;
	if(sparse){
		a=inside*(.34+.16*core);
		c=mix(ember.rgb,rim.rgb,.18+.3*core);
		if(kind==0){
			a=smoothstep(-2.,24.,min(33.-lane,-d-3.))*.52;
			c=mix(hue(1.,.36,.05),hue(1.,.74,.28),core);
		}
	}else if(kind==0){
		// 불이 붙은 길. 판이나 테두리 선을 두르면 바닥에 붙인 단추처럼 보인다.
		// 돌은 그을려 어두워지고, 불꽃(ward.gd의 Embers)이 선 자리에서 불빛이 번지다가 실제 반경 끝에서 사라진다.
		float slow=noise(p*.034+vec2(t*.10,-t*.16));
		float quick=noise(p*.085+vec2(-t*.42,-t*1.25));
		float x=33.-lane+(noise(p*.11)-.5)*7.;
		float y=-d-3.+(noise(p*.055+7.)-.5)*20.;
		float k=max(18.-abs(x-y),0.)/18.;
		float s=min(x,y)-k*k*4.5;                        // 가장자리가 고르지 않은 안쪽 거리
		float soot=smoothstep(-5.,9.,s)*(.62+.38*slow);
		float heat=smoothstep(2.,27.,s)*(.72+.28*quick);
		// 갈라진 틈으로 비치는 불씨. 가장자리로 갈수록 드문드문하다.
		float seam=(1.-smoothstep(.0,.045,abs(noise(p*.060+vec2(3.,11.))-.5)))*smoothstep(4.,16.,s);
		vec3 coal=mix(hue(.36,.19,.19),hue(.13,.04,.07),dark);
		vec3 fire=mix(mix(hue(1.,.36,.05),hue(.93,.23,.04),dark),mix(hue(1.,.80,.30),hue(1.,.58,.14),dark),clamp(heat*1.15-.12,0.,1.));
		float char_=soot*mix(.42,.60,dark);
		float glow=clamp(heat*mix(.66,.62,dark)+seam*(.30+.30*quick)+strike*heat*.10,0.,1.);
		a=glow+char_*(1.-glow);
		c=(fire*glow+coal*char_*(1.-glow))/max(a,.001);
	}else if(kind==1){
		// 웅덩이: 가장자리에 밝은 선, 안에서 거품이 터진다
		vec2 g=p*.047; vec2 cell=floor(g); float r=hash(cell);
		float pop=fract(t*(.35+r*.4)+r*7.);
		float ring=length(fract(g)-vec2(.5+.22*sin(r*40.),.5+.22*cos(r*31.)))-pop*.27;
		float bubble=(1.-smoothstep(.02,.05,abs(ring)))*(1.-pop);
		float lip=1.-smoothstep(1.2,2.8,abs(e+3.4));
		float deep=smoothstep(.50,.56,noise(p*.045+vec2(t*.16,-t*.22)));
		c=mix(ember.rgb,ash.rgb,deep*.55);
		c=mix(c,rim.rgb,clamp(max(lip*.9,bubble*.85)+strike*.2,0.,1.));
		a=inside*(.46+.14*deep+max(lip,bubble)*.34);
	}else if(kind==3){
		// 시계 눈금
		float tick=(1.-smoothstep(.05,.09,abs(fract(turn/6.2831853*12.+.5)-.5)))*step(near.z*.74,R)*step(R,near.z*.90);
		float hand=turn-t*1.6;
		float needle=(1.-smoothstep(1.2,2.2,abs(R*sin(hand))))*step(0.,cos(hand))*step(R,near.z*.66);
		float mark=max(tick,needle);
		float ok=1.-smoothstep(-aa,aa,d+2.);
		c=mix(ember.rgb,rim.rgb,mark);
		a=ok*(.20+.12*core+mark*.62+strike*.12);
	}else if(kind==5||kind==6){
		// 가운데로 감겨 드는 소용돌이
		float arm=.5+.5*sin(turn*3.+log(max(R,3.))*4.6+t*2.4);
		float swirl=smoothstep(.56,.80,arm)*(1.-core*.25);
		float dust=noise(p*.09+vec2(t*.5,t*.3));
		c=mix(mix(ash.rgb,ember.rgb,.45+.4*dust),rim.rgb,swirl*.85+strike*.2);
		a=inside*(.34+.16*core+swirl*.36);
	}else{
		// 천천히 흩날리는 꽃잎 결
		float w=noise(p*.040+vec2(sin(t*.6),cos(t*.5))*.8);
		float vein=1.-smoothstep(.02,.07,abs(w-.5));
		float lip=1.-smoothstep(1.2,2.6,abs(e+3.));
		c=mix(mix(ember.rgb,ash.rgb,smoothstep(.55,.62,w)*.4),rim.rgb,clamp(max(vein*.7,lip*.8)+strike*.2,0.,1.));
		a=inside*(.34+.12*core+max(vein,lip)*.34);
	}
	if(kind!=0) a*=mix(.10,1.,road);
	// 실제 반경: 천천히 도는 점선
	float dash=smoothstep(.42,.50,abs(fract(turn*near.z/26.+t*.12)-.5)*2.);
	float line=(1.-smoothstep(.75,.75+aa,abs(d+1.2)))*dash*.85*road*float(kind!=0);
	c=mix(c,mix(ember.rgb,rim.rgb,.55),line*(1.-a*.5));
	a=max(a,line);
	a=min(.92,a);
	COLOR=vec4(c*a,a*(1.-dark*.12*float(kind==0)));
}
