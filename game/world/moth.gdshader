shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Moths circle the lamp their instance stands at. CUSTOM: radius, speed, phase.
varying vec3 tone;
varying float fade;
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = TIME*own.y+own.z*6.28;
	float r = own.x*(.75+.25*sin(t*1.7+own.z*9.));
	vec3 path = vec3(cos(t)*r,.5*own.x*sin(t*2.3+own.z*4.),sin(t*1.13)*r);
	float flap = sin(TIME*23.+own.z*40.)*.9;
	vec3 v = VERTEX;
	v.y += abs(VERTEX.x)*flap;
	float c = cos(t*1.3);
	float s = sin(t*1.3);
	VERTEX = path+vec3(v.x*c-v.z*s,v.y,v.x*s+v.z*c);
	fade = 1.-smoothstep(11.,16.,length((MODELVIEW_MATRIX*vec4(path,1.)).xyz));
	tone = COLOR.rgb;
}
void fragment() {
	if (fade<.02) discard;
	ALBEDO = mix(vec3(.05,.16,.17),pow(tone,vec3(2.2)),fade);
}
