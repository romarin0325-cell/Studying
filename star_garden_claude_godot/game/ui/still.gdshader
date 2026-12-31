shader_type canvas_item;
render_mode unshaded;
#include "res://ui/crisp_kit.gdshaderinc"
varying vec4 tint;
void vertex(){
	tint=COLOR;
}
void fragment(){
#include "res://ui/paper.gdshaderinc"
}

