shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.24, 1.0, 0.8);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float phase = 3.0*a - TIME*1.7 + 7.0*r;
	float wave = sin(phase)*0.017+sin(a*5.0+TIME*1.43)*0.029;
	float ribbon = 0.0035 / (0.003+abs(r-0.925-wave));
	float edge = pow(min(r,1.0),5.0);
	float star = 1.0 - smoothstep(0.47,0.51, sqrt(abs(p.x*1.65))+sqrt(abs(p.y)));
	float glow = 0.026/(0.035+r*r);
	float line = 1.0 - smoothstep(0.003,0.009,abs(abs(p.x)+abs(p.y)*0.63-0.205));
	float runes = star+line*0.46+glow;
	ALBEDO = tint * (ribbon+edge*0.45+0.11+runes*(1.3+0.4*sin(TIME*2.0)));
	ALPHA = 1.0-smoothstep(0.966,1.0,r);
}
