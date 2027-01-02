shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

varying float center_distance;
void vertex() {
	center_distance = length(MODELVIEW_MATRIX[3].xyz);
	// Rotate a thin cloud to face the viewer around world Y only.
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z));
	vec3 p = MODEL_MATRIX[3].xyz + right*VERTEX.x + vec3(0,VERTEX.y,0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.0);
	// A sheet that would be fully clear is not drawn at all.
	if (center_distance<2.2 || center_distance>18.) POSITION = vec4(2.,2.,2.,1.);
}
void fragment() {
	vec2 p = UV - 0.5;
	p.y += 0.05*sin(p.x*8.0+TIME*0.21+MODEL_MATRIX[3].x);
	float edge = 1.-smoothstep(0.03,0.51,length(p));
	float breath = 0.85+0.15*sin(TIME*0.43+MODEL_MATRIX[3].z);
	ALBEDO = vec3(0.022,0.05,0.056);
	ALPHA = 0.15*edge*edge*breath*smoothstep(2.2,9.0,center_distance)*(1.0-smoothstep(11.,18.,center_distance));
}
