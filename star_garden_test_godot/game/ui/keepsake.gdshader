shader_type canvas_item;
render_mode unshaded;
// One pass for a full bleed portrait, the rosette beneath it, and the
// enamel tabs. 'window' maps this card into a tightly trimmed source image.
// The source is a cell in an atlas. Never read a neighbour at the rim.
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cell=vec4(0.,0.,1.,1.);
uniform vec4 window=vec4(0.,0.,1.,1.);
uniform vec2 extent=vec2(100.,163.);
uniform vec4 metal : source_color = vec4(1.,.79,.32,1.);
uniform vec4 ink : source_color = vec4(.05,.1,.19,1.);
uniform vec4 enamel : source_color = vec4(.27,.18,.55,1.);
uniform vec4 badge : source_color = vec4(1.,.48,.52,1.);
uniform float heat = .5;
uniform float flare = -1.;
uniform bool fresh = true;
uniform bool relic = false;
uniform float cap = 21.;
uniform float foot = 30.;
uniform vec2 stamp=vec2(35.,17.);
uniform bool sdr = false;
float border(float d,float aa){return 1.-smoothstep(-aa,aa,d);}
float thread(float d,float w,float aa){return border(abs(d)-w,aa);}
float soft_rect(vec2 p,vec2 half_size,float r){
	vec2 delta=abs(p)-(half_size-r);
	return min(max(delta.x,delta.y),0.)+length(max(delta,vec2(0.)))-r;
}
void fragment(){
	vec2 st=UV;
	vec2 p=extent*st;
	vec2 center=extent*.5;
	vec2 local=p-center;
	vec2 point=(p-vec2(center.x,extent.y*.421))/extent.x;
	float aa=clamp(fwidth(p.x)*.59,.28,3.);
	float hair=max(.63,extent.x*.0064);
	float r=length(point);
	float dist=soft_rect(local,center-.68,extent.x*.096);
	vec3 trim=metal.rgb;
	vec3 light=vec3(1.,.967,.87);
	vec3 deep=ink.rgb;
	float pool=1.-smoothstep(.24,.82,r);
	vec3 bg=mix(deep,enamel.rgb,pool*.96);
	// Light on the ends of the engraved rays, never on a face.
	float phi=atan(point.y,point.x+.0001);
	float petals=sin(phi*10.);
	float wave=cos(32.*phi+sin(6.*phi)*.53)*.5+.5;
	float a=(aa+.6*hair)/extent.x;
	float wheel=thread(r-.39,.0019,a)+.71*thread(r-.415-petals*.026,.0015,a);
	float shine=pow(max(0.,wave),4.)*smoothstep(.12,.42,r)*(1.-smoothstep(.45,.81,r));
	bg+=trim*((wheel*.129+shine*.072)*(.67+heat*.55)+(pool*pool)*.16);
	if(relic){
		float rr=length(point-vec2(0.,.037));
		bg+=trim*(thread(rr-.457,.004,a)*.36+thread(rr-.432,.002,a)*.25);
		bg+=light*.11*pow(max(0.,1.-rr*1.7),2.);
	}
	vec2 uv=st*window.zw+window.xy;
	vec2 tc=uv*cell.zw+cell.xy;
	vec2 edge=.6/vec2(textureSize(portrait,0));
	vec2 du=dFdx(tc),dv=dFdy(tc);
	vec4 unit=textureGrad(portrait,clamp(tc,cell.xy+edge,cell.xy+cell.zw-edge),du,dv);
	vec2 rect=min(uv,1.-uv);
	float alpha=unit.a*step(.0,min(rect.x,rect.y));
	vec3 col=mix(bg,unit.rgb,alpha);
	// The card dyes the periphery of a costume, keeping the face ungraded.
	float vignette=smoothstep(.30,.57,abs(st.x-.5))*.25;
	col=mix(col,deep,vignette*(sdr?.74:1.));
	float margin=extent.y-p.y;
	float shade=1.-smoothstep(foot*.35,foot*1.98,margin);
	col=mix(col,mix(deep,enamel.rgb,.13),shade*(sdr?.95:.995));
	float t=1.-smoothstep(.0,cap*1.69,p.y);
	col=mix(col,deep,t*.48);
	float foot_y=extent.y-5.1*hair;
	float dx=abs(local.x)/extent.x;
	float pin=thread(p.y-foot_y+dx*dx*7.*hair,.56*hair,aa);
	col=mix(col,trim,pin*smoothstep(.08,.35,dx)*.81);
	float d1=abs(abs(local.x)-extent.x*.38)+abs(p.y-foot_y+hair);
	col=mix(col,light,border(d1-2.*hair,aa)*.87);
	// Each grade is set in a little shield. A duplicate keeps the count.
	vec2 badge_p=vec2(cap*.77,cap*.54);
	vec2 delta=p-badge_p;
	float top=max(abs(delta.x)-cap*.59,delta.y+abs(delta.x)*.27-cap*.66);
	col=mix(col,trim,border(top,aa));
	col=mix(col,mix(deep,enamel.rgb,.21),border(top+1.42*hair,aa));
	vec2 tail=vec2(extent.x-p.x,p.y);
	float flag=max(tail.y-stamp.y,tail.x-stamp.x+(stamp.y-tail.y)*.27);
	col=mix(col,fresh?badge.rgb:deep,border(flag,aa));
	col=mix(col,fresh?light:trim,thread(flag,.67*hair,aa)*.81);
	float rim=1.-smoothstep(.0,3.1*hair,-dist);
	col=mix(col,deep,rim*.72);
	float metal_wave=cos(st.x*7.3-st.y*4.2-1.)*.5+.5;
	vec3 bronze=trim*mix(.52,1.16,metal_wave);
	col=mix(col,bronze,thread(dist+hair,1.19*hair,aa));
	col=mix(col,light,thread(dist+.85*hair,.49*hair,aa)*metal_wave*.89);
	float streak=st.x*.77+st.y*.34-flare;
	float gleam=max(0.,1.-abs(streak)*6.);
	float band=gleam*gleam*(1.-smoothstep(.0,.92,alpha)*.73);
	col+=band*(.38+heat*.26)*light;
	col+=(trim*.74+light*.56)*thread(streak,.0095,.008)*rim;
	COLOR*=vec4(col,border(dist,aa));
}
