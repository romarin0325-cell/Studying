// 크게 늘려 보이는 그림의 선을 살리는 확대 방식. 셰이더 맨 위에서 포함한다.
// AMD FidelityFX Super Resolution 1.0(EASU)의 계산을 캔버스 그림에 맞게 옮겼다.
// Copyright (c) 2021 Advanced Micro Devices, Inc. MIT License. 전문은 게임 정보의 라이선스 화면에 있다.
vec4 crisp_in(vec4 c){return vec4(sqrt(max(c.rgb,vec3(0.)))*c.a,c.a);}
float crisp_luma(vec4 c){return dot(c,vec4(.5,1.,.5,.5));}
void crisp_edge(inout vec2 dir,inout float len,float w,vec4 a_b_c_d,float e){
	float dc=a_b_c_d.w-a_b_c_d.z;
	float cb=a_b_c_d.z-a_b_c_d.y;
	float x=a_b_c_d.w-a_b_c_d.y;
	float r=clamp(abs(x)/max(1e-5,max(abs(dc),abs(cb))),0.,1.);
	dir.x+=x*w;
	len+=r*r*w;
	float ec=e-a_b_c_d.z;
	float ca=a_b_c_d.z-a_b_c_d.x;
	float y=e-a_b_c_d.x;
	r=clamp(abs(y)/max(1e-5,max(abs(ec),abs(ca))),0.,1.);
	dir.y+=y*w;
	len+=r*r*w;
}
void crisp_tap(inout vec4 sum,inout float total,vec2 off,vec2 dir,vec2 len,float lob,vec4 c){
	vec2 v=vec2(dot(off,dir),off.y*dir.x-off.x*dir.y)*len;
	float d=min(dot(v,v),1./lob);
	float b=.4*d-1.;
	float a=lob*d-1.;
	float w=(1.5625*b*b-.5625)*a*a;
	sum+=c*w;
	total+=w;
}
