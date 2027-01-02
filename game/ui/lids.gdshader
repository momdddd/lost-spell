shader_type canvas_item;
// Two heavy eyelids. Open they are not there at all.
uniform float shut : hint_range(0.,1.) = 0.;
void fragment() {
	vec2 p = UV*2.-1.;
	float gap = (1.-shut)*1.55-.12*shut;
	float rim = gap*sqrt(max(0.,1.-.42*p.x*p.x));
	float dark = smoothstep(rim-.5*(1.-shut)-.02,rim+.02,abs(p.y));
	COLOR = vec4(vec3(.012,.004,.01),max(dark,smoothstep(.75,1.,shut)));
}
