shader_type canvas_item;
render_mode unshaded;
#include "res://ui/crisp_kit.gdshaderinc"
uniform sampler2D cels : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pivots;
uniform int pose=-1;
uniform int side=0; // 1이면 한쪽 눈에만 그린다(윙크)
// Pixel snapping serves the labels on the same canvas. Retain the exact
// projected origin and correct the sampled position rather than disturbing
// text or quantizing fractional breathing to a one-pixel step.
instance uniform vec3 projection; // physical origin, source pixels per unit
varying vec4 tint;

void vertex(){
	tint=COLOR;
	if(projection.z>0.) {
		mat4 m=CANVAS_MATRIX*MODEL_MATRIX;
		vec2 u=m[0].xy;
		vec2 v=m[1].xy;
		vec2 p=u*VERTEX.x+v*VERTEX.y;
		vec2 shift=floor(m[3].xy+p+vec2(.5))-(projection.xy+p);
		vec2 local=vec2(dot(u,shift),dot(v,shift))/max(vec2(.0004),vec2(dot(u,u),dot(v,v)));
		UV+=local*TEXTURE_PIXEL_SIZE*projection.z;
	}
}

// A uniform sampler and Godot's built-in TEXTURE cannot share a sampler
// argument in the same program. Match the contour's reconstruction here.
vec4 ink_sample(vec2 point, vec2 dx, vec2 dy, vec2 pixels){
	float span=max(length(dx*pixels),length(dy*pixels));
	if(span<=1.06)return textureGrad(cels,point,dx,dy);
	float weight=.232*smoothstep(1.04,1.94,span);
	vec2 a=(dx+dy)*weight;
	vec2 b=(dx-dy)*weight;
	vec2 u=dx*.515;
	vec2 v=dy*.515;
	return .25*(textureGrad(cels,point+a,u,v)+textureGrad(cels,point-a,u,v)
		+textureGrad(cels,point+b,u,v)+textureGrad(cels,point-b,u,v));
}
void fragment(){
	vec2 p=UV*1024.-pivots.xy;
	vec2 at=p+pivots.zw+vec2(0.,float(pose)*100.);
	vec2 wh=vec2(textureSize(cels,0));
	// Use exactly the same derivatives as the body. In particular a small
	// tablet portrait must not round the eyelashes to a separate pixel grid.
	vec2 ddx=dFdx(at/wh);
	vec2 ddy=dFdy(at/wh);
	if(projection.z>0.) {
#include "res://ui/paper.gdshaderinc"
	}
	if(pose>=0 && p.x>(side==1 ? 88. : 0.) && p.x<176. && p.y>0. && p.y<92.){
		vec4 ink=ink_sample(at/wh,ddx,ddy,wh);
		COLOR.rgb=mix(COLOR.rgb,ink.rgb*tint.rgb,ink.a);
	}
}
