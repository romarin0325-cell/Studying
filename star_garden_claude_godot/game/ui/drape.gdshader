shader_type canvas_item;
render_mode unshaded;
#include "res://ui/crisp_kit.gdshaderinc"

// Local coordinates are the original front view in artwork pixels. Bones
// turn in depth before orthographic projection onto the character plane.
instance uniform vec3 projection;
uniform vec2 body;
uniform vec4 hinge;          // root.xy, free end.zw
uniform vec4 tuck;           // A second tie to the garment in body coordinates.
uniform vec4 turn;           // root, middle, tip, fore/aft swing
uniform vec2 surface;        // rigidity, highlight strength
uniform float rise = 0.;
uniform float glimmer = -4.;
varying float extent;
varying vec4 tint;

vec3 swivel(vec3 v, vec3 a, float angle) {
	float c=cos(angle);
	return v*c+cross(a,v)*sin(angle)+a*dot(a,v)*(1.-c);
}

void vertex() {
	tint=COLOR;
	vec2 along=hinge.zw-hinge.xy;
	float t=dot(VERTEX-hinge.xy,along)/max(1.,dot(along,along));
	extent=t;
	vec3 p=vec3(VERTEX-hinge.xy,0.);
	vec3 d=vec3(along,0.);
	vec3 pin=normalize(vec3(-d.y,d.x,0.));
	vec3 z=vec3(0.,0.,1.);
	float root=mix(smoothstep(0.,.26,t),1.,min(1.,surface.x));
	float middle=smoothstep(.16,.54,t);
	float tip=smoothstep(.53,.83,t);
	// The free edge follows the intermediate joint, which follows the root.
	p=swivel(p-.71*d,z,turn.z*tip)+.71*d;
	p=swivel(p-.38*d,z,turn.y*middle)+.38*d;
	p=swivel(p,pin,turn.w*root);
	p=swivel(p,z,turn.x*root);
	float weight=1.;
	if (tuck.z>0.) {
		float d2=length((VERTEX-tuck.xy)/tuck.zw);
		weight=smoothstep(.34,1.,d2);
	}
	VERTEX=mix(VERTEX,hinge.xy+p.xy,weight);
	VERTEX.y+=rise;
	// A snapped canvas rounds every vertex. Follow the same four corners
	// as the intact cel and offset each sample by the local rounding error.
	if (body.x>0.) {
		mat4 transform=CANVAS_MATRIX*MODEL_MATRIX;
		vec2 h=transform[0].xy;
		vec2 v=transform[1].xy;
		vec2 a=transform[3].xy+vec2(.5);
		vec2 f=VERTEX/body;
		vec2 b=a+h*body.x;
		vec2 c=a+v*body.y;
		vec2 d=b+v*body.y;
		vec2 on_paper=mix(mix(floor(a),floor(b),f.x),mix(floor(c),floor(d),f.x),f.y);
		if(projection.z>0.)on_paper=projection.xy+h*VERTEX.x+v*VERTEX.y;
		vec2 shift=floor(a+h*VERTEX.x+v*VERTEX.y)-on_paper;
		vec2 texels=vec2(dot(h,shift),dot(v,shift))/max(vec2(.0004),vec2(dot(h,h),dot(v,v)));
		UV+=texels*TEXTURE_PIXEL_SIZE;
	}
}

void fragment() {
	if(projection.z>0.) {
#include "res://ui/paper.gdshaderinc"
	}
	float f=abs(extent-glimmer);
	float light=(1.-smoothstep(.01,.23,f))*surface.y;
	if(surface.x>1.5){
		float rim=(1.-smoothstep(.01,.065,abs(extent-glimmer+.21)))*.31;
		COLOR.a*=min(1.,light*1.85+rim);
		COLOR.rgb+=vec3(.58,.68,.8)*(1.-.46*COLOR.rgb);
	} else {
		COLOR.rgb+=light*(.30+COLOR.rgb*.74);
	}
}

