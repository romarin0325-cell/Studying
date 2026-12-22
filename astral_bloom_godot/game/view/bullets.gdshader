shader_type canvas_item;
render_mode unshaded;
varying vec4 jewel;
void vertex(){
 jewel=INSTANCE_CUSTOM;
}
void fragment(){
 vec2 p=(UV-0.5)*3.8;
 float shape=jewel.r;
 float r=length(p);
 float d=r;
 if(shape>.5 && shape<1.5) d=length(vec2(p.x,p.y*(1.25-.27*p.x)));
 else if(shape>1.5 && shape<2.5) d=abs(p.x)+abs(p.y)*.86;
 else if(shape>2.5 && shape<3.5) d=r*(1.09-.24*cos(5.*atan(p.y,p.x)));
 else if(shape>3.5 && shape<4.5) {
   vec2 h=vec2(abs(p.y),-p.x);
   d=length(vec2(h.x*.94,h.y-.27+.51*sqrt(h.x)));
 }
 else if(shape>4.5 && shape<5.5) d=abs(p.x)*.82+abs(p.y)*.86+.24*max(p.x,0.);
 else if(shape>5.5 && shape<6.5) d=length(vec2(p.x,p.y*(1.1+.48*p.x)));
 else if(shape>6.5) d=length(vec2(p.x,p.y));
 float aa=clamp(fwidth(d)*.62,.04,.26);
 vec3 hue=COLOR.rgb;
 vec3 vivid=clamp(hue*1.98-vec3(.9),vec3(.13),vec3(1.));
 vec3 c=mix(vivid,hue,smoothstep(.38,.8,d));
 c=mix(c,vec3(1.,.995,.98),1.-smoothstep(.22,.61,d));
 c+=.44*(1.-smoothstep(.0,.26,length(p-vec2(-.2,-.36))));
 if(shape>6.5)c=mix(c,vivid*.56,1.-smoothstep(.43,.65,d));
 c=mix(c,vec3(.065,.057,.17),smoothstep(.79-aa,.79+aa,d));
 c=mix(c,hue,smoothstep(.98-aa,.98+aa,d));
 float body=1.-smoothstep(1.13-aa,1.13+aa,d);
 float halo=.36*exp(-4.8*(r-1.)*(r-1.));
 if(jewel.g<.5){body*=.44;halo*=.18;}
 COLOR=vec4(mix(vivid,c,body),max(body,halo));
}