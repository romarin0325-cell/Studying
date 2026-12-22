shader_type canvas_item;
render_mode unshaded;

// A jewelled ecliptic. One set of four engraved bearings in the opening
// scene. At rest only the hour hand and the light in the inlay move.
uniform vec4 tint : source_color = vec4(1.,.72,.21,1.);
uniform vec4 jewel : source_color = vec4(.15,.03,.07,1.);
uniform float phase = 0.;
uniform float wind = 0.;
uniform float strike = 0.;
uniform float grade = 0.;

float line(float d,float w,float pix){
	float a=max(.6*pix,.54*fwidth(d));
	float s=max(w,a);
	return w/s*(1.-smoothstep(s-a,s+a,abs(d)));
}

float gem(vec2 q,float span,float px){
	vec2 v=abs(q);
	float plane=max(v.x,v.y)+min(v.x,v.y)*2.74-span;
	return 1.-smoothstep(-1.22*px,1.22*px,plane);
}
void fragment() {
	vec2 p=2.22*(UV-.5);
	float px=max(.0001,length(vec2(dFdx(p.x),dFdx(p.y))));
	float r=length(p)+.000001;
	float a=atan(p.y,p.x+.000002)+wind;
	float a4=abs(mod(a+.785398,1.570796)-.785398);
	float ca=cos(a4);
	vec2 stone=vec2(ca,sin(a4))*r-vec2(.963,0.);
	float dist=length(stone);
	float gap=smoothstep(.043,.12,a4);
	float cap=1.-smoothstep(.557,.566,a4);
	float disc=line(r-1.,.0038,px)*.78+line(r-.975,.0022,px)*.58;
	disc+=line(r-1.034,.0036,px)*smoothstep(.24,.255,a4)*cap;
	disc+=line(r-.892,.0027,px)*.77*cap;
	float etched=disc*gap+line(r-.824,.0029,px)*.66;
	// The long and short scale divisions are cut in the same coordinate space.
	float hand=a+.068*phase;
	float tick=abs(mod(hand+.05236,.10472)-.05236)*r;
	float big=1.-smoothstep(.023,.033,abs(mod(hand+.261799,.523599)-.261799));
	float end=smoothstep(.78-.046*big,.793-.046*big,r)*(1.-smoothstep(.812,.824,r));
	etched+=line(tick,.0025+.002*big,px)*end*(.48+.38*big);
	float gleam=pow(max(.0,cos(3.*a-.68*phase)),6.);
	float quality=.5+grade*.5;
	float leaf=line(dist-.085,.004,px);
	float border=line(dist-.071,.0024,px);
	float core=1.-smoothstep(.074,.074+px*1.3,dist);
	float facets=gem(stone,.070,px);
	vec2 diagonal=r*vec2(cos(a4-.785398),sin(a4-.785398))-vec2(.975,0.);
	float noon=gem(diagonal,.050+grade*.014,px);
	float trail=mod(.32*phase-a,2.094395);
	float runner=1.-smoothstep(0.,.65,trail);
	float comet=length(p)*sin(trail*.5)*2.;
	float pin=1.-smoothstep(.016,.016+px,length(vec2(comet,r-.863)));
	float arc=line(r-.863,.0044,px)*runner;
	float spark=pin+arc*.8;
	float flash=quality*exp2(-17.*dist)*(.58+strike*.79+.28*sin(1.3*phase));
	vec3 metal=mix(tint.rgb,vec3(1.,.94,.78),.18+gleam*.52);
	vec3 gold=mix(tint.rgb,vec3(1.,.93,.68),.32);
	vec3 glass=mix(jewel.rgb,tint.rgb,.052+.36*(1.-smoothstep(.0,.079,dist)));
	vec3 base=mix(metal,glass,.96*core);
	vec3 col=mix(base,gold,clamp(facets+leaf+.25*border,0.,1.));
	col+=metal*(flash+.34*strike)+vec3(.9,.83,.68)*spark;
	col+=vec3(.52,.42,.28)*(noon+facets)*(.74+.4*gleam);
	float opacity=clamp(.82*etched+.86*leaf+.67*border+.72*core+facets+noon+.54*flash+spark,0.,1.);
	COLOR=vec4(col,opacity)*COLOR;
}
