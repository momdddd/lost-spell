shader_type spatial;
render_mode diffuse_burley;
uniform vec2 lag;
uniform float smile = 0.;
uniform vec3 dye = vec3(1.0);
uniform float fabric = 0.;
varying vec3 point;
void vertex(){
	point = VERTEX;
	VERTEX.y += smile*(400.*VERTEX.x*VERTEX.x-.36);
	VERTEX += UV.x * vec3(lag.x,lag.y,0.);
}
void fragment(){
	vec3 albedo = COLOR.rgb;
	float thread = sin(point.y*770.0 + sin(point.x*456.0)) * sin((point.x+point.z)*789.0);
	// Fine threads are gone before they turn into stripes.
	thread *= 1.-smoothstep(.5,1.6,max(fwidth(point.y*770.),fwidth((point.x+point.z)*789.)));
	float wear = sin(23.*point.x+sin(point.y*45.))*sin(34.*point.z+point.y*17.);
	albedo *= 1.+fabric*(.04*wear+.055*thread);
	if (fabric>0. && albedo.b > albedo.r*.93 && albedo.g < albedo.b*1.48) {
		albedo *= dye;
	}
	if (OUTPUT_IS_SRGB) albedo = pow(albedo,vec3(1./2.2));
	ALBEDO = albedo;
	ROUGHNESS = .86;
	SPECULAR = .19;
	RIM = fabric*.15;
	RIM_TINT = .52;
}
