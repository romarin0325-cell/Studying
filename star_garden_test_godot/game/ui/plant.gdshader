shader_type canvas_item;
render_mode unshaded;
// The source contains twelve medals with midnight backdrops. Keep the ink,
// silver and the dark pots, dismiss the rim with a device-independent matte.
// The orig. coordinates, atlas and four growth states are untouched.
uniform float extent = 160.;
uniform int row = 0;
uniform int stage = 0;
uniform bool dawn = false;
uniform bool asleep = false;
uniform bool still = false;
uniform bool daytime = false;
uniform vec4 light : source_color = vec4(.5,.7,1.,1.);
uniform float wet=0.;
varying vec2 pt;
void vertex(){
	pt=VERTEX/max(1.,extent);
}
void fragment(){
	vec4 sample_ = COLOR;
	vec2 q = pt-vec2(.5,.5);
	float y = pt.y;
	float d = length(q);
	float x = abs(q.x);
	float rim = 1.-smoothstep(.475,.541,d);
	if(row==1 && !dawn) rim = 1.-smoothstep(.481,.521,d);
	float dom = max(sample_.r,max(sample_.g,sample_.b));
	float chroma = max(sample_.r,sample_.g);
	float key = smoothstep(dawn ? .028 : .014,.096, chroma+.17*sample_.b);
	float line = 0.;
	if(row==0){
		float pot = .207+.051*(1.-smoothstep(.55,.87,y))-.17*smoothstep(.776,.897,y);
		float shift = stage>=2 ? .081 : .008;
		line = (1.-smoothstep(pot,pot+.019,x))*smoothstep(.432+shift,.5+shift,y)*(1.-smoothstep(.88+shift,.924+shift,y));
		if(dawn)line=max(line,smoothstep(.299,.474,y)*(1.-smoothstep(.051,.214,x)));
	}else if(row==1 && !dawn){
		line=(1.-smoothstep(.428,.446,length(vec2(x,(y-.607)*1.48))));
	}else{
		float start = (row==1 && dawn) ? .52 : .504;
		float w = dawn ? .31 : .251;
		float pot = w-(dawn?.123:.079)*smoothstep(.592,.878,y);
		line=(1.-smoothstep(pot,pot+.024,x))*smoothstep(start-.081,start+.042,y)*(1.-smoothstep(dawn?.799:.892,dawn?.846:.941,y));
		if(row==1 && dawn)line=max(line,(1.-smoothstep(.131,.18,x))*smoothstep(.28,.54,y)*(1.-smoothstep(.823,.891,y)));
	}
	// The archived bloom is premultiplied against midnight blue. Recover
	// emissive colours first. Keep the porcelain opaque through the toe.
	float head = 1.-smoothstep(.39,.61,y);
	float radius = smoothstep(.069,.218,x);
	float core = 1.-smoothstep(.0,.097,x);
	if(stage>0 && row==0)core=1.-smoothstep(.112+.033*float(stage),.196+.027*float(stage),x);
	if(stage==3 && !dawn && row==2)core=1.-smoothstep(.238,.314,x);
	float anchor_start = stage==0 ? .33 : row==0 && stage==1 ? .17 : .085;
	float bud = core*smoothstep(anchor_start,anchor_start+.103,y)*head;
	if(row==1 && !dawn && stage==0)bud=.0;
	if(row==2 && stage==0)bud=.0;
	float matte = max(line,bud*smoothstep(.028,.078,dom));
	float fire = max(dom-.037,.0);
	float soft = smoothstep(.018,.661,fire);
	float a = max(matte,key*(.92*soft+.066));
	float alpha=mix(key,a,daytime? .995 : .69)*rim;
	alpha=max(rim*line,alpha);
	vec3 c = sample_.rgb;
	float glow = (1.-matte)*smoothstep(.016,.22,fire);
	c = mix(c,max(vec3(0.),c-vec3(.017,.009,.044))/max(.084,a),glow*.936);
	if(daytime && alpha<.53) c += light.rgb*max(.0,.61-alpha)*glow;
	// Contact ovals sit behind the plant, never over its central artwork.
	float cycle = (still ? .1 : .5+.5*sin(TIME*2.7+float(row)*1.94));
	float top = 1.-smoothstep(.27,.643,y);
	c += light.rgb*top*cycle*.118*key;
	c += light.rgb*wet*(.36+top*.81)*max(key,line);
	if (asleep) {
		float luma = dot(c,vec3(.26,.62,.12));
		c = mix(c,luma*vec3(.41,.61,.79),.92);
	}
	COLOR=vec4(c,sample_.a*alpha);
}
