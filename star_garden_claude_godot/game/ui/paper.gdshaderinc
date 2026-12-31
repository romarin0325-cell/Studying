// Include inside fragment() with UV, TEXTURE and tint in scope.
// Keep the built-in sampler at the call site for headless editor runs.
// The generated camera footprint is shared by the base cel and its mesh.
vec2 paper_dx=dFdx(UV);
vec2 paper_dy=dFdy(UV);
vec2 paper_size=1./TEXTURE_PIXEL_SIZE;
float paper_span=max(length(paper_dx*paper_size),length(paper_dy*paper_size));
if(paper_span<.86) {
	// 원본보다 크게 보이는 자리(휴대폰 로비 등). 그냥 늘리면 흐려지므로 선을 따라 다시 그린다.
	#include "res://ui/crisp.gdshaderinc"
	COLOR=mix(crisp_out,textureGrad(TEXTURE,UV,paper_dx,paper_dy),smoothstep(.70,.86,paper_span))*tint;
} else if(paper_span<=1.06) {
	COLOR=textureGrad(TEXTURE,UV,paper_dx,paper_dy)*tint;
} else {
	float weight=.232*smoothstep(1.04,1.94,paper_span);
	vec2 a=(paper_dx+paper_dy)*weight;
	vec2 b=(paper_dx-paper_dy)*weight;
	vec2 u=paper_dx*.515;
	vec2 v=paper_dy*.515;
	COLOR=.25*(textureGrad(TEXTURE,UV+a,u,v)+textureGrad(TEXTURE,UV-a,u,v)
		+textureGrad(TEXTURE,UV+b,u,v)+textureGrad(TEXTURE,UV-b,u,v))*tint;
}
