shader_type canvas_item;
render_mode unshaded, blend_disabled;
instance uniform float enabled_fx=1.;
instance uniform float impulse=0.;
instance uniform float damage=0.;
instance uniform vec2 focus=vec2(.5,.74);
instance uniform vec4 hue : source_color=vec4(.5,.78,1.,1.);
vec3 glow_sample(vec3 c){
 float mx=max(max(c.r,c.g),c.b);
 float power=smoothstep(.54,.987,mx);
 return c*c*power;
}
void fragment(){
 vec2 uv=UV;
 vec3 col=texture(TEXTURE,uv).rgb;
 if(enabled_fx>.5){
   vec2 step2=TEXTURE_PIXEL_SIZE*max(1.,.0026/TEXTURE_PIXEL_SIZE.x);
   vec2 a=vec2(step2.x,0.);
   vec2 b=vec2(0.,step2.y);
   vec3 bloom=glow_sample(texture(TEXTURE,uv+a).rgb)+glow_sample(texture(TEXTURE,uv-a).rgb)
             +glow_sample(texture(TEXTURE,uv+b).rgb)+glow_sample(texture(TEXTURE,uv-b).rgb);
   vec2 c=(a+b)*2.73, d=(a-b)*2.73;
   bloom+=.56*(glow_sample(texture(TEXTURE,uv+c).rgb)+glow_sample(texture(TEXTURE,uv-c).rgb)
             +glow_sample(texture(TEXTURE,uv+d).rgb)+glow_sample(texture(TEXTURE,uv-d).rgb));
   col+=bloom*(.028+.026*impulse)*(1.-col*.75);
   if(impulse>0.){
      vec2 p=(uv-focus)*vec2(1.,TEXTURE_PIXEL_SIZE.x/TEXTURE_PIXEL_SIZE.y);
      float ring=length(p)-.76*(1.-impulse);
      col+=hue.rgb*exp(-ring*ring*410.)*.14*impulse;
   }
 }
 float border=smoothstep(.37,.508,abs(uv.x-.5));
 col=mix(col,vec3(.85,.067,.135),damage*border*.46);
 COLOR=vec4(col,1.);
}