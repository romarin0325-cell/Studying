shader_type canvas_item;
render_mode unshaded, blend_disabled;
instance uniform float travel=0.;
instance uniform float aspect=.5;
instance uniform float source_aspect=.4;
instance uniform vec4 ink : source_color=vec4(.6,.8,1.,1.);
instance uniform float tension=0.;
instance uniform float freeze=0.;
instance uniform float hero_x=0.;
instance uniform float pulse=0.;
instance uniform float relief=0.;
void fragment(){
 vec2 q=UV-.5;
 float span=clamp(.941*source_aspect/aspect,.47,.947);
 float t=.986-.967*travel*(1.+.135*(1.-travel));
 vec2 uv=vec2(.5+q.x*.941-hero_x*.015,.5+q.y*span+(t-.5)*(1.-span));
 vec3 b=texture(TEXTURE,uv).rgb;
 float y=dot(b,vec3(.3,.57,.13));
 float rim=smoothstep(.15,.56,abs(q.x));
 vec3 col=mix(b,vec3(.75,.85,1.)*y,.27);
 col=mix(vec3(.02,.04,.11),col,(.61+rim*.11)*(1.-tension*.35));
 col=mix(col,vec3(.071,.13,.25),.095+.24*(1.-rim));
 col+=ink.rgb*max(0.,.052*(1.-rim)+pulse*.037);
 col=mix(col,vec3(.034,.04,.094),smoothstep(.30,.52,abs(q.y))*.8);
 col*=1.-smoothstep(.37,.52,abs(q.x))*.34;
 col=mix(col,mix(b,vec3(.02,.04,.1),.24)*(1.-smoothstep(.30,.52,abs(q.y))*.5),relief);
 col=mix(col,mix(vec3(.06,.015,.12),vec3(.39,.25,.55),y),freeze*.82);
 COLOR=vec4(col,1.);
}