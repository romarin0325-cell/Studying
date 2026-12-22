shader_type canvas_item;
render_mode unshaded;

// A rotating rose window. Composite the hand, the rings and the cold light
// in linear space even when the device has fallen back to an SDR canvas.
uniform vec4 tone : source_color = vec4(1.,.64,.13,1.);
uniform vec4 accent : source_color = vec4(1.,.83,.46,1.);
uniform vec2 aspect = vec2(1.);
uniform vec2 focus = vec2(.5,.4);
uniform float time=0.;
uniform float gate=0.;
uniform float flare=0.;
uniform float bloom=0.;
uniform float grade=1.;
uniform float rich=1.;
uniform float glint=0.;
uniform float landing=0.;
uniform bool sdr=false;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 span=vec2(1.);
uniform bool panorama=false;
uniform bool sun=false;
uniform float approach=0.;
uniform float painting=.9;

vec3 lin(vec3 v){
	return mix(pow((v+.055)/1.055,vec3(2.4)),v/12.92,lessThan(v,vec3(.04045)));
}
vec3 display(vec3 v){
	return mix(1.055*pow(v,vec3(1./2.4))-.055,12.92*v,lessThan(v,vec3(.0031308)));
}
float band(float d,float w,float px) {
	// Pixel footprint projected onto the normal of each individual line.
	// Slightly broaden a subpixel stroke, conserving its energy.
	float a=max(px*.60,fwidth(d)*.53);
	float s=max(w,a);
	return (w/s)*(1.-smoothstep(s-a,s+a,abs(d)));
}
float hash(vec2 p){
	p=fract(p*vec2(113.723,281.61));
	p+=dot(p,p+32.432);
	return fract(p.x*p.y);
}
float speck(vec2 p,float t,float px,float frequency,float sparsity) {
	vec2 field=p*frequency;
	vec2 cell=floor(field);
	vec2 f=fract(field)-.5;
	float key=hash(cell);
	float weight=hash(cell.yx+26.);
	float seed=hash(cell-7.);
	vec2 offset=f+.57*vec2(.5-key,.5-weight);
	float dist2=dot(offset,offset);
	float width=frequency*px;
	float size=frequency*.0037*(.77+.68*weight);
	float footprint=size*size+.34*width*width;
	float energy=size*size/footprint;
	float core=exp2(-1.65*dist2/footprint)*energy;
	float haze=.095*exp2(-.16*dist2/footprint)*energy;
	float twinkle=.58+.38*sin(t*(.93+weight)+key*57.);
	return (core+haze)*twinkle*smoothstep(sparsity,sparsity+.014,seed);
}
void fragment(){
	vec2 p=(UV-focus)*aspect;
	float px=max(.0003,max(abs(dFdx(p.x)),abs(dFdy(p.y))));
	float r=length(p)+.00001;
	float a=atan(p.y,p.x+.000004);
	float halo=1.-smoothstep(.0,1.59,r);
	vec3 tint=sdr?lin(tone.rgb):tone.rgb;
	vec3 rim=sdr?lin(accent.rgb):accent.rgb;
	vec3 blue=vec3(.005,.014,.061);
	vec3 aqua=mix(vec3(.05,.16,.29),tint,.51);
	vec3 warm=mix(rim,vec3(1.,.93,.72),.34);
	vec3 dusk=mix(blue,tint*.086+.004,.47);
	vec3 c=dusk+vec3(.01,.019,.048)*halo;
	// The meteor passes through the arch. Ease into the portal, preserving
	// its natural perspective. At the deal it opens back onto the garden.
	vec2 extent=span/(1.01+approach*.29);
	vec2 anchor=panorama?vec2(.227,.44):vec2(.5,.412);
	vec2 base=clamp(anchor-focus*extent,vec2(.0),1.-extent);
	vec2 q=base+UV*extent;
	if(panorama)q.x=1.-q.x;
	vec3 ink=texture(paint,q).rgb;
	if(sdr)ink=lin(ink);
	float corners=smoothstep(.0,.2,UV.y)*(1.-smoothstep(.7,1.,UV.y));
	if(sun)ink=ink*vec3(.56,.65,.77)*(.44+.42*corners);
	vec3 garden=ink*mix(vec3(.9,.92,1.),vec3(1.,.96,.89),gate);
	float amount=painting*(.31+.65*corners);
	c=mix(c,garden+.11*c,amount);
	float sp=sin(a*42.+time*.41)*sin(a*61.-time*.28)*smoothstep(13.*px,44.*px,r);
	float spoke=pow(abs(cos(a*7.+time*.09)),12.)+pow(abs(cos(a*17.-time*.21)),21.)*.53;
	float wide=pow(abs(sin(a*5.-time*.038)),5.);
	float body=halo*halo;
	c+=aqua*body*(.15+.12*wide+.061*sp)*(1.-.67*painting);
	float strength=clamp(gate,0.,1.);
	float petal_center=.61+.16*gate;
	float spine=cos(a*8.+time*.25);
	float petals=r-petal_center+.119*spine;
	float ogive=r-petal_center+.19*cos(a*8.+time*.25+1.28);
	float star=r-.901+.072*cos(a*16.-.44*time);
	float light=(.15+.12*sin(a*3.+time*.51)+.037*sp);
	c+=aqua*body*gate*(.26+grade*.34+spoke*.68);
	c+=tint*(.038*exp(-8.*abs(petals))+.082*spoke+.039*wide)*halo*(strength+.3);
	float frame=band(petals,.0021,px)+.49*band(petals-.021,.0013,px)+.56*band(ogive,.0018,px);
	frame+=.64*band(star,.00135,px)*grade;
	frame*=smoothstep(.07,.6,gate);
	float wheel=r-.972;
	frame+=band(wheel,.0028,px)*smoothstep(-.58,-.42,cos(22.*a+.68*time));
	frame+=.64*band(wheel-.023,.00175,px);
	c+=warm*frame*(light+.041)*(.45+gate);
	if(rich>0.){
		float close=speck(p+vec2(.009*time,.022*time),time,px,8.7,.834);
		float far=speck(p+vec2(.005*time,.009*time)+1.73,time+.42,px,16.8,.953);
		c+=(mix(warm,vec3(.68,.86,1.),.44)*close+vec3(.39,.69,1.)*far*.43)*(.68+strength*.72);
	}
	float arc=r-.91*sqrt(max(0.,landing));
	float wave=(band(arc,.007,px)+exp(-32.*abs(arc)))*(1.-landing);
	c+=warm*gate*wave;
	float stream=fract(12.*r-time*3.7+sin(a*12.));
	c+=aqua*spoke*halo*stream*flare*.9;
	float blade=exp(-abs(p.y+p.x*.058)*78.)*(1.-smoothstep(.2,1.64,abs(p.x)));
	c+=warm*(bloom*body*1.96+flare*(body+blade*1.5));
	c+=rim*glint*.053*wide*strength;
	c+=flare*warm*.25;
	c*=1.-.21*smoothstep(.3,.76,length(UV-vec2(.5,.45)));
	COLOR=vec4(sdr?display(c):c,1.);
}
