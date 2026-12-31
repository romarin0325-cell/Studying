shader_type canvas_item;
render_mode unshaded;

// The dais occupies only the projected rectangle below the character.
// Signed radial distances let each arc keep its stroke through the tilt.
uniform vec4 gold : source_color=vec4(1.,.85,.48,1.);
uniform vec4 enamel : source_color=vec4(.33,.68,1.,1.);
uniform vec4 night : source_color=vec4(.07,.12,.28,1.);
uniform float phase=0.;
uniform bool front=false;

float line(float d,float width,float footprint){
	float a=max(footprint*.52,.0002);
	float m=max(a,width);
	return (width/m)*(1.-smoothstep(m-a,m+a,abs(d)));
}

void fragment(){
	vec2 p=(UV-.5)*vec2(2.22,2.50);
	float radius=length(p)+.00001;
	float a=atan(p.y,p.x+.00001);
	float dr=max(.00005,fwidth(radius));
	float px=abs(dFdx(p.x));
	float side=front?1.:-1.;
	// The rim and its incised dark line. The nearer half crosses the boots.
	float near=smoothstep(.03,.45,p.y);
	float trim=front?near:1.;
	float outer=line(radius-1.,.006,dr);
	float thin=line(radius-.973,.0038,dr);
	float inner=line(radius-.877,.0062,dr);
	float br=sin(16.*a-2.4*phase);
	float seam=smoothstep(-.67,-.33,cos(16.*a-2.4*phase));
	float scallop=line(radius-.925,.009,dr)*seam;
	float rim=(outer+.78*thin+.84*inner+scallop)*trim;
	float bed=line(radius-.941,.073,dr)*trim;
	float falloff=(.38+.41*pow(abs(cos(3.*a-phase*.22)),4.));
	vec3 shine=mix(enamel.rgb,gold.rgb,.56+.23*br);
	vec3 ink=mix(night.rgb,enamel.rgb,.13+.08*br);
	// Fold the projected disc into sixteen open buds with one tapered vein.
	float split=abs(mod(a-.15*phase+.19634954,.39269908)-.19634954);
	float x=cos(split)*radius;
	float y=sin(split)*radius;
	float blade=y-.081*max(.0,1.-abs((x-.757)/(.146-.026*sign(x-.757))));
	float seal=smoothstep(.561,.642,x)*(1.-smoothstep(.85,.924,x))*smoothstep(-.004,.139,p.y*side);
	float annulus=.75*line(blade,.0049,max(.54*px,fwidth(blade)));
	float fill=1.-smoothstep(-.009,.012,blade);
	float vein=line(y,.0038,max(.54*px,fwidth(y)))*smoothstep(.62,.8,x);
	float facet=(annulus+vein+.18*fill)*seal;
	float glow=exp2(-21.*abs(radius-.94))*trim*falloff;
	float pin=line(length(vec2(x-.925,y)),.019,max(.73*px,fwidth(y)))*smoothstep(.0,.22,p.y*side);
	float moving=pow(max(0.,cos(3.*a+phase*.6)),22.);
	vec3 gild=mix(shine,gold.rgb,.52)*(.9+.34*falloff+.36*moving)+vec3(.24,.19,.08)*pin;
	float k=clamp(rim+facet+pin,0.,1.);
	vec3 col=mix(ink,gild,k)+glow*shine*.37;
	float opacity=clamp(k+.62*bed+.40*glow,0.,1.);
	COLOR=vec4(col,opacity)*COLOR;
}
