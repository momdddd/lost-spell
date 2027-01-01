shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Moonlight between the crowns. The sheet turns around its own axis towards
// the camera. Y of the mesh follows the light.
uniform vec3 tint : source_color = vec3(.42,.85,.9);
varying float fade;
varying float seed;
void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(axis,CAMERA_POSITION_WORLD-at));
	vec3 p = at+MODEL_MATRIX[1].xyz*VERTEX.y+side*VERTEX.x*length(MODEL_MATRIX[0].xyz);
	float d = distance(CAMERA_POSITION_WORLD,at+axis*clamp(dot(CAMERA_POSITION_WORLD-at,axis),-4.,4.));
	fade = smoothstep(1.2,5.,d)*(1.-smoothstep(17.,27.,d));
	seed = at.x*3.7+at.z*1.9;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
	if (fade<=0.) POSITION = vec4(2.,2.,2.,1.);
}
void fragment() {
	float x = UV.x-.5;
	float beam = smoothstep(.5,.05,abs(x));
	float streak = .6+.4*sin(x*23.+seed+.3*sin(TIME*.31+seed));
	float ends = smoothstep(0.,.3,UV.y)*smoothstep(1.,.55,UV.y);
	// See motes.gdshader.
	ALPHA = 1.;
	ALBEDO = tint*.085*beam*streak*ends*fade*(.8+.2*sin(TIME*.5+seed));
}
