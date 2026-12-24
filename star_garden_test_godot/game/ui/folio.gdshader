shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Local height is one. Integrate the rotating tangent along each horizontal
// strip so the curved sheet keeps its length from binding to fore-edge.
uniform float ratio=0.666667;
uniform float angle=0.;
uniform float flexibility=0.;
uniform float layer=0.;
uniform float shine=-1.;
uniform float prior=3.141593;
uniform sampler2D emblem : source_color, filter_linear, repeat_disable;
uniform vec3 silk : source_color = vec3(.25,.61,.66);
uniform sampler2D metal : filter_linear_mipmap, repeat_disable;
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cell=vec4(0.,0.,1.,1.);
varying float incidence;
varying float sweep;

void vertex(){
	float s=UV.x;
	float lift=sin(angle);
	float bend=flexibility*lift;
	float root=angle-bend*(.49+.28*(.5-UV.y));
	float theta=root+s*bend;
	float along=s*cos(root),high=s*sin(root);
	if(abs(bend)>.001){
		along=(sin(theta)-sin(root))/bend;
		high=(cos(root)-cos(theta))/bend;
	}
	float stacks=(2.-layer)*.0043;
	VERTEX=vec3((along-.5)*ratio-stacks*sin(theta),
		.5-UV.y,high*ratio+stacks*cos(theta));
	incidence=cos(theta);
	sweep=sin(theta);
}

void fragment(){
	vec3 masks=texture(metal,UV).rgb;
	float m=masks.r;
	float gust=incidence;
	vec2 folio=UV*vec2(768.,1152.);
	vec2 spot=folio-vec2(411.,576.);
	float r=length(spot);
	float flash=abs(shine-UV.x-.64*UV.y);
	float flare=1.-smoothstep(.007,.17,flash);
	float fold=1.-smoothstep(.0,.125,UV.x);
	vec3 ret;
	if(layer<.5 && FRONT_FACING){
		// Leather, warm foil and enamel are lit by the same passing light.
		vec3 base=mix(vec3(.004,.009,.046),vec3(.013,.045,.103),1.-smoothstep(150.,610.,r));
		base+=silk*.012;
		vec3 woven=vec3(.013,.024,.067)+silk*.215;
		float piping=abs(UV.x-.055);
		base=mix(base,woven,masks.g);
		base*=1.-.50*fold+.52*(1.-smoothstep(.0,.025,piping));
		base+=.026*flare+.012*(1.-smoothstep(.0,.045,flash));
		float gold_reflect=.47+.30*sin(UV.y*19.+1.-UV.x*4.+sweep*3.)+.20*sin(UV.y*46.+UV.x*6.);
		vec3 gold=mix(vec3(.47,.174,.046),vec3(1.,.821,.421),gold_reflect);
		gold+=vec3(.51,.48,.38)*(.31*max(.0,gust)+1.3*flare+.36*sweep);
		vec3 jewel=mix(silk,vec3(.96,.96,1.),.13+.7*flare);
		ret=mix(base,gold,m);
		ret=mix(ret,jewel,masks.b);
		// Inset cameo is an original frame from the companion catalogue.
		vec2 q=spot/326.+.5;
		vec2 tc=cell.xy+cell.zw*clamp(q,.002,.998);
		vec4 cameo=textureGrad(portrait,tc,dFdx(q)*cell.zw,dFdy(q)*cell.zw);
		vec3 linear_print=OUTPUT_IS_SRGB ? pow(cameo.rgb,vec3(2.2)) : cameo.rgb;
		vec3 warm=linear_print*vec3(1.04,.986,.89)+vec3(.005,.002,.0);
		vec3 print_color=mix(woven*2.,warm,cameo.a);
		print_color*=1.-.49*smoothstep(127.,164.,r);
		print_color+=vec3(.051,.038,.018)*flare;
		ret=mix(ret,print_color,1.-smoothstep(161.,163.,r));
		ret*=.612+.388*abs(gust);
	}else{
		// The binding has a satin lining. The two separate leaves flex later.
		vec3 paper=mix(vec3(.835,.705,.477),vec3(1.,.917,.743),UV.x);
		vec3 print_color=mix(vec3(.562,.282,.077),vec3(.87,.601,.283),.57+.38*gust);
		vec3 backing=vec3(.012,.032,.073)+silk*.095;
		float relief=clamp(m+masks.b*.8,.0,1.);
		if(layer<.5) {
			paper=backing;
			paper=mix(paper,print_color,.73*relief);
		}else {
			paper*=1.-.34*relief-.075*masks.g;
			paper*=.86+.051*layer;
			float relief_shadow=1.-smoothstep(-.34,.26,UV.x-max(.0,cos(prior))-.22*sin(prior));
			paper*=1.-.39*relief_shadow*(1.-smoothstep(1.24,2.86,prior));
			vec2 st=spot/239.+.5;
			float wax=texture(emblem,st).a*(1.-smoothstep(117.,119.,r));
			paper=mix(paper,print_color*vec3(.75,.65,.65),wax*.64);
		}
		float shade=.46+.54*abs(gust)-.26*fold;
		ret=paper*shade+pow(max(.0,1.-abs(gust)),3.)*.10;
	}
	// Keep linear ink on the mobile renderer and gamma-correct only for GL.
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(ret,vec3(.0)),vec3(.4545)) : ret;
}
