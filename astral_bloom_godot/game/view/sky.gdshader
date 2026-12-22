shader_type canvas_item;
render_mode unshaded, blend_disabled;
instance uniform float aspect=1.6;
instance uniform float art_aspect=.375;
instance uniform float flight=0.;
instance uniform vec4 accent : source_color=vec4(.35,.89,1.,1.);
instance uniform float focus=.29;
instance uniform float shift=0.;
instance uniform float time=0.;
float hash(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
void fragment(){
 vec2 uv=UV;
 vec2 p=vec2((uv.x-focus)*aspect,uv.y-.41);
 float far=length(p*vec2(1.,.82));
 vec2 q=vec2(p.x/(max(.55,aspect*.53))+.5+shift*.02,uv.y*min(.9,art_aspect/.60)+.017*sin(.15*time)+.035);
 vec3 bg=texture(TEXTURE,clamp(q,vec2(.001),vec2(.998))).rgb;
 float plate=smoothstep(0.,.22,min(q.x,1.-q.x))*(1.-smoothstep(.42,.92,uv.y));
 vec3 space=mix(vec3(.063,.098,.196),vec3(.022,.042,.108),smoothstep(.14,.94,uv.y));
 space+=vec3(.062,.095,.152)*exp(-far*3.);
 float l=dot(bg,vec3(.26,.61,.13));
 bg=mix(bg,l*vec3(.54,.8,1.07),.47);
 vec3 col=mix(space,bg,plate*.68);
 col+=accent.rgb*.12*exp(-far*4.);
 col+=vec3(.65,.76,.98)*exp(-far*far*17.)*.12;
 col=mix(col,vec3(.027,.041,.097),smoothstep(.50,.86,uv.y)*.79);
 col*=.72+.28*smoothstep(0.,.26,uv.y);
 if(flight>.5){
    vec2 s=vec2(abs(uv.x-.5)*.97,uv.y*.55+.2);
    vec3 sides=texture(TEXTURE,s).rgb;
    col=mix(vec3(.025,.04,.09),sides,.17)+accent.rgb*.034;
    col*=.55+.4*sin(uv.y*3.14);
 }
 col+=(hash(FRAGCOORD.xy)-.5)*.014;
 COLOR=vec4(col,1.);
}