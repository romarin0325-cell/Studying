shader_type canvas_item;
render_mode unshaded;

// A chart and its chapter seal share the same open plate. Keep the
// gradations in the colour space of the canvas. Masks stay linear.
uniform sampler2D etching : filter_linear_mipmap, repeat_disable;
uniform vec2 cell = vec2(0.);
uniform vec2 extent = vec2(420.,510.);
uniform vec4 field : source_color;
uniform vec4 shore : source_color;
uniform vec4 metal : source_color;
uniform vec4 tracer : source_color;
uniform vec4 patina : source_color;
uniform bool day;
uniform bool pin;
uniform bool still;
uniform float entrance = 1.;

float grain(vec2 v) {
	vec3 w=fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
	w+=dot(w,w.yzx+33.33);
	return fract((w.x+w.y)*w.z);
}
float rule(float x,float center,float half_width,float aa){
	return 1.-smoothstep(half_width-aa,half_width+aa,abs(x-center));
}
void fragment() {
	vec2 d=(UV-.5)*extent;
	float span=min(extent.x,extent.y);
	vec2 uv=d/span;
	float rr=length(uv);
	float clock=still?0.:TIME;
	vec2 mark=clamp(uv*(.83+.17*entrance)+.5,vec2(.006),vec2(.994));
	vec3 mask=texture(etching,(cell+mark)/vec2(5.,2.)).rgb;
	mask*=1.-smoothstep(.493,.50,rr);
	float slant=uv.x-.38*uv.y;
	float flash=clamp(1.-abs(fract(clock*.081+.34+cell.x*.12)*2.4-1.2-slant)*5.0,0.,1.);
	float aa=clamp(fwidth(rr)*span*.56,.32,2.6);
	if(pin){
		float seam=1.-smoothstep(.424-aa/span,.424+aa/span,rr);
		vec3 paper=mix(shore.rgb,field.rgb,1.-smoothstep(.04,.46,rr));
		paper=mix(paper,patina.rgb,mask.g*.89);
		paper=mix(paper,metal.rgb,mask.b*.96);
		paper=mix(paper,metal.rgb*(1.04+.56*flash),mask.r);
		COLOR*=vec4(paper,max(seam,max(mask.b,mask.r)));
	} else {
		vec2 u=extent*.5-abs(d);
		float margin=min(min(u.x,u.y),(u.x+u.y-16.)*.70710678);
		float opacity=smoothstep(-aa,aa,margin);
		float rim=rule(margin,1.15,.68,aa);
		float fine=rule(margin,5.2,.42,aa);
		float tooth=1.-smoothstep(.0,.115,abs(fract((d.x+d.y)*.104)-.5));
		float border=rule(margin,4.8,2.1,.9);
		float raking=.5+.5*cos(11.8*slant-1.);
		float dust=(grain(floor(UV*extent*.82))-.5);
		float veil=smoothstep(.04,.83,rr+.048*cos(uv.x*9.+uv.y*4.)+.085*uv.y);
		vec3 surface=mix(field.rgb,shore.rgb,veil);
		surface*=1.+dust*(day?.035:.097);
		float wash=mask.g*(day?.18:.21);
		float foil=mask.r*(day?.29:.25)*(.79+.23*raking+.64*flash);
		surface=mix(surface,patina.rgb,wash);
		surface=mix(surface,tracer.rgb,mask.b*(day?.30:.21));
		float touch=(1.-smoothstep(.012,.095,abs(rr-entrance*.71)))*(1.-entrance);
		surface=mix(surface,metal.rgb,clamp(foil+touch*(mask.r*.87+mask.b*.72+.04),0.,1.));
		surface=mix(surface,metal.rgb,clamp(.83*rim+fine*.42+tooth*border*.21,0.,1.));
		// Leave just a trace of the lobby illustration in the distant field.
		float alpha=day?.963:.885;
		COLOR*=vec4(surface,opacity*max(alpha,rim));
	}
}
