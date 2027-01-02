shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

varying float brightness;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float phase = at.x * 9.1 + at.z * 1.6;
	float cycle = TIME * 0.72 + phase;
	at += vec3(0.42*sin(cycle),0.38*sin(0.64*cycle + phase),0.16*cos(cycle));
	float d = distance(CAMERA_POSITION_WORLD, at);
	float flicker = smoothstep(-0.53,0.97,sin(cycle*1.53));
	brightness = flicker*smoothstep(0.48,1.3,d)*(1.-smoothstep(6.,13.,d));
	vec3 p = at + INV_VIEW_MATRIX[0].xyz*VERTEX.x + INV_VIEW_MATRIX[1].xyz*VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.);
	if (brightness<=0.) POSITION = vec4(2.,2.,2.,1.);
}
void fragment() {
	float r = 2.0*length(UV-0.5);
	// The light is added, so the falloff belongs in the colour: with a constant
	// alpha no driver can turn a firefly into a bright square.
	ALPHA = 1.;
	ALBEDO = vec3(0.3,0.62,0.5)*clamp(brightness,0.,1.)*(1.0-smoothstep(0.075,0.155,r)+0.195*pow(max(0.,1.-r),3.));
}
