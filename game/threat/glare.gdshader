shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Dust in the beam of the gazer. Bright near the eye, gone at the far end, and
// soft where the cone is seen edge on.
uniform vec3 tint : source_color = vec3(1.,.9,.6);
uniform float power = 1.;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
varying float along;
varying vec3 world;
void vertex() {
	along = .5+VERTEX.y/15.;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	float face = abs(dot(normalize(NORMAL),normalize(VIEW)));
	float d = texture(depth,SCREEN_UV).r;
	vec4 p = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,d,1.);
	float behind = smoothstep(0.,1.4,VERTEX.z-p.z/p.w);
	float near = smoothstep(.6,3.,-VERTEX.z);
	float dust = .75+.25*sin(world.x*2.1+TIME*.5)*sin(world.y*3.3-TIME*.3)*sin(world.z*1.7+TIME*.4);
	ALPHA = 1.;
	// At the far rim interpolation goes a hair past one. A root of a negative
	// number is no number, and the glow made white rings of it.
	float rest = clamp(1.-along,0.,1.);
	float thin = rest*sqrt(rest)*smoothstep(0.,.45,rest);
	ALBEDO = max(vec3(0.),tint*power*.16*pow(clamp(face,0.,1.),1.6)*thin*behind*near*dust);
}
