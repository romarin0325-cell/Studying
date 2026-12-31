shader_type canvas_item;
render_mode blend_add,unshaded;

// A single lookup covers the company. Positions are in the board before
// the Camera2D shake and output scaling. Each registered iris plane moves
// with the pose. An empty cell has zero gain reduction.
uniform vec4 faces[25];
varying vec2 board;

void vertex(){
	board=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}

void fragment(){
	ivec2 tile=ivec2(clamp(floor((board-vec2(135.,178.))/90.),vec2(0.),vec2(4.)));
	vec4 shade=faces[tile.x+tile.y*5];
	vec2 p=(board-shade.xy)*vec2(1.,1.15)*shade.z;
	float edge=smoothstep(.38,1.,length(p));
	COLOR.a*=1.-shade.w*(1.-edge);
}

