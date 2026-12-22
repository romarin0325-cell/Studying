shader_type canvas_item;
render_mode unshaded, blend_mix;

// Unprojected simulation coordinates. One pass over the contour of a
// neighbourhood, including its intersections. Interior seams stay unlit.
uniform vec4 bounds=vec4(0.,0.,8.,8.);
uniform vec4 sites[75]; // logical centre, radius, remaining exposure
uniform int count=0;
uniform vec4 ember : source_color = vec4(1.,.25,.03,1.);
uniform vec4 rim : source_color = vec4(1.,.93,.75,1.);
uniform vec4 ash : source_color = vec4(.18,.02,.05,1.);
uniform float phase=0.;
uniform float strike=0.;
uniform int kind=0;
uniform bool sparse=false;

void fragment(){
	vec2 p=bounds.xy+UV*bounds.zw;
	float d=8192.;
	float fade=0.;
	float cover=0.;
	float aa=clamp(fwidth(p.x)*.66,.44,1.55);
	for(int i=0;i<count;i++){
		vec4 z=sites[i];
		float dist=length(p-z.xy)-z.z;
		if(dist<d){
			d=dist;
			fade=z.w;
		}
		cover=max(cover,z.w*(1.-smoothstep(-aa,aa,dist)));
	}
	if(d>7.) discard;

	float hot=1.-smoothstep(.5,1.+aa,abs(d));
	float glow=1.-smoothstep(.2,7.,abs(d));
	float tick=1.-smoothstep(.15,.95+aa,abs(d+6.));
	float u=p.x*.102+p.y*.052;
	float t=phase;
	float fire=0.;
	float gleam=.5+.5*cos(u*1.27-phase*2.);
	float teeth=smoothstep(.62,.83,gleam);
	if(!sparse){
		if(kind==0){
			// A short lower lip, then wind-blown tongues reaching inwards.
			// World anchored, so a new impact doesn't restart its neighbours.
			float a=sin(p.x*.186+p.y*.075+sin(u+t*2.45)*1.23+t*2.04);
			float b=sin(p.x*.091+p.y*.131-t*3.63);
			float c=sin(p.y*.19+t*5.7+p.x*.26);
			float height=(.48+.32*a+.17*b+.09*c);
			float dist=-d-3.;
			fire=smoothstep(.0,3.,dist)*(1.-smoothstep(height*height*21.,height*height*21.+4.,dist));
			teeth=height;
		}else if(kind==2 || kind==5){
			// Two interlaced ripples follow the same contour.
			float wave=sin(u*.72+phase*2.13)*3.;
			fire=.6*(1.-smoothstep(.4,1.1+aa,abs(d+10.+wave)));
			teeth=.4+.6*gleam;
		}else if(kind==3){
			teeth=smoothstep(.49,.74,cos(u*2.28));
		}else {
			float edge=abs(d+10.+2.8*sin(u*1.8-t));
			fire=(1.-smoothstep(.25,2.15+aa,edge))*teeth;
		}
	}
	float base=.155*cover;
	float core=hot*(.61+.16*strike)*fade;
	float accent=(glow*.26+fire*.32+tick*(.21+.41*teeth))*fade;
	float total=base+core+accent;
	vec3 ink=(ash.rgb*base+mix(ember.rgb,rim.rgb,.2*fire)*accent+rim.rgb*(core*(.78+gleam*.38)))/max(total,.004);
	COLOR=vec4(ink, min(.93,total));
}

