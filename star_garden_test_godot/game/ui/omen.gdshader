shader_type canvas_item;
render_mode unshaded;
uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 ink : source_color=vec4(1.,.7,.4,1.);
uniform float time=0.;
uniform float edge=0.;
uniform float intensity=1.;
uniform float still=0.;
uniform float seed=0.;
uniform vec3 portrait=vec3(.5,.5,.693);
uniform float height_scale=1.;
uniform bool sdr=false;
varying vec4 tint;
void vertex(){
	tint=COLOR;
}
float rand(float x){return fract(sin(x*87.17+seed)*4127.73);}
float streak(vec2 p,float density,float t){
	float band=floor(p.y*density);
	float key=rand(band);
	float a=(p.x*.7+key*2.)-t*(.67+key*.81);
	float r=smoothstep(.12,.32,fract(a))*(1.-smoothstep(.32,.38,fract(a)));
	return step(.52,key)*r*key;
}
void fragment(){
	vec2 uv=UV;
	float slope=uv.x-.5;
	float y=(uv.y-.5)*.34+slope*.073;
	float x=uv.x+y*.34;
	float d=abs(y);
	float speed=time*(1.-still);
	vec3 gold=vec3(1.,.74,.32);
	vec3 edge_col=mix(ink.rgb,gold,.46);
	float open=clamp(edge,0.,1.);
	float slant=smoothstep(-.16,.06,open*1.28-x);
	float mid_y=(.097+.016*x)*(.56+.44*slant);
	float band=mid_y-d;
	float mask=smoothstep(.0,.0018,band);
	float radius=1.-smoothstep(-.022,.003,band);
	float drift=(1.-exp(-speed*12.))*.038+.011*speed;
	// The band is shorter for automatic or low-motion casts. Rotate and
	// crop real pixel coordinates so no portrait ever stretches with it.
	vec2 source=vec2(textureSize(painting,0));
	float ratio=source.y/source.x;
	vec2 physical=vec2(slope,(uv.y-.5)*.34*height_scale);
	vec2 axis=normalize(vec2(1.,-.073*height_scale));
	vec2 point=vec2(.5+dot(physical,axis),dot(physical,vec2(-axis.y,axis.x)));
	float span=max(max(.61,.238*height_scale/ratio),portrait.z*(.985+.044*speed));
	vec2 extent=vec2(span,span*ratio);
	vec2 origin=portrait.xy*extent-vec2(.226+drift,0.);
	origin=clamp(origin,vec2(.013,.115*height_scale),extent-vec2(.589,.118*height_scale));
	vec2 q=(point+origin)/extent;
	vec3 art=texture(painting,clamp(q,vec2(.001),vec2(.999)),-.53).rgb;
	vec3 deep=vec3(.003,.008,.029);
	float falloff=smoothstep(.08,.62,abs(y)*5.);
	float glow=(1.-smoothstep(.0,.99,abs(x-.53)))*intensity;
	float wipe=abs((x-y*.74)-speed*2.52+.17);
	float launch=1.-smoothstep(.001,.063,wipe);
	// End the portrait before the first syllable. A glint may run along
	// the edges, but it never washes across the reading surface.
	float hinge=x-y*.31;
	float off=smoothstep(.445,.544,hinge);
	float trim=smoothstep(.055,.099,d);
	vec3 pigment=sdr?ink.rgb*ink.rgb:ink.rgb;
	vec3 paper=deep+pigment*(.017+.026*glow+.046*trim);
	float v=streak(vec2(x,y),109.,speed*1.66)*.21+streak(vec2(x,y),287.,speed*1.52)*.12;
	paper+=pigment*v*(.045+.46*trim);
	if(sdr)paper=sqrt(paper);
	float blade=1.-smoothstep(.0007,.0029,abs(hinge-.506));
	vec3 color=mix(art*(1.-.24*falloff),paper,off);
	color+=edge_col*(.24*blade+.13*v*falloff*trim);
	float sheen=mix(.105+.65*trim,.28*trim*trim,off);
	color+=(ink.rgb*launch*.4+vec3(.79,.72,.52)*launch*launch)*sheen;
	color*=1.-smoothstep(.086,.148,d)*.35;
	float outer=1.-smoothstep(.0006,.0029,abs(band));
	float fine=1.-smoothstep(.00034,.00132,abs(band+.009));
	float secondary=1.-smoothstep(.0003,.0012,abs(band-.007));
	float ring=outer+fine*(.23+.77*streak(vec2(x,0.),1.,speed*.4))+.48*secondary;
	float beam=exp(-186.*abs(band))*intensity;
	color+=edge_col*(beam*(1.24+.8*launch)+ring*.47);
	color+=vec3(1.2,1.1,.86)*(ring*ring)*.76;
	float a=max(mask,max(ring,beam*.79));
	a*=smoothstep(-.04,.04,open*1.26-x);
	COLOR=vec4(color,a)*tint;
}
