shader_type canvas_item;
render_mode unshaded;

// Signed distance in the layout's coordinate system. Clipped corners and
// rounded enamel share the same inset, bezel and moving light pass.
uniform vec2 extent=vec2(100.0,50.0);
uniform vec4 high : source_color = vec4(0.1,0.24,0.35,1.);
uniform vec4 low : source_color = vec4(0.05,0.09,0.18,1.);
uniform vec4 trim : source_color = vec4(0.91,0.72,0.38,1.);
uniform float corner=8.;
uniform float edge=1.;
uniform float gloss=0.0;
uniform float inlay=0.;
uniform float surge=0.;
uniform float lit=0.;
uniform float pulse=0.;
uniform float lean=0.;
uniform float fade=0.;
uniform float lip=0.;

float sdf(vec2 p, vec2 s,float r) {
	vec2 q=abs(p)-s;
	float c=min(abs(r),min(s.x,s.y));
	vec2 z=q+vec2(c);
	float round_end=length(max(z,vec2(0.0)))+min(max(z.x,z.y),0.)-c;
	return r<0. ? max(max(q.x,q.y),(q.x+q.y+c)*0.7071068) : round_end;
}
float line(float dist,float center,float width,float aa){
	return 1.0-smoothstep(width-aa,width+aa,abs(dist-center));
}
void fragment(){
	vec2 v=UV-vec2(.5);
	vec2 area=extent*0.5;
	vec2 p=v*extent;
	p.x+=v.y*lean;
	area.x-=abs(lean)*.5;
	float d=-sdf(p,area,corner);
	float aa=max(0.35,fwidth(d)*.55);
	float mask=smoothstep(-aa,aa,d);
	float inner=smoothstep(edge-aa,edge+aa,d);
	float t=clamp(UV.y-.115*(1.-4.*v.x*v.x),0.,1.);
	vec4 surface=mix(high,low,smoothstep(0.05,.98,t));
	surface.rgb+=gloss*(
		(0.34*(1.0-smoothstep(0.0,.18,UV.y)))+
		(.07*(1.0-smoothstep(.40,.415,UV.y+.16*v.x*v.x)))+
		(.14*(1.0-smoothstep(.0,.13,abs(UV.y-.925))))
	);
	surface.rgb=mix(surface.rgb,surface.rgb*.5,smoothstep(extent.y-lip-1.,extent.y-lip,UV.y*extent.y)*step(.1,lip));
	vec4 ring=trim;
	ring.rgb*=0.68+0.33*pow(abs(cos(UV.x*4.3-UV.y*0.81)),2.)+.34*(1.-UV.y);
	if(inlay>0.) {
		surface.rgb=mix(surface.rgb,trim.rgb,line(d,inlay,.36,aa)*.55*trim.a);
	}
	float gleam=0.;
	if(surge>0.) {
		float x=fract(0.32*TIME)*4.3-1.;
		gleam=surge*(1.-smoothstep(.01,.21,abs(UV.x+.24*v.y-x)));
	}
	surface.rgb+=high.rgb*(.18*lit+.13*pulse)+vec3(.08,.13,.15)*lit;
	surface.rgb+=vec3(1.0,.89,.66)*gleam;
	ring.rgb+=vec3(1.0,.87,.58)*gleam*2.;
	vec4 result=mix(ring,surface,edge<.05 ? 1. : inner);
	float ramp=1.-smoothstep(.45,1.,abs(v.x)*2.);
	result.a*=mask*mix(1.,ramp,fade);
	COLOR*=result;
}
