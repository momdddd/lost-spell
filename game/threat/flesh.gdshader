shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Creatures only. Same vertex layout as world/facets.gdshader, plus grain in
// the surface and a cold rim, so limbs stay readable against a dark forest.
uniform vec3 rim : source_color = vec3(.32,.66,.68);
uniform float rim_power = .34;
varying vec3 raw;

float hash(vec3 p) {
	p = fract(p*.3183+.1);
	p *= 17.;
	return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}

float speck(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}

void vertex() {
	raw = VERTEX;
	if (UV.y > 0.0) VERTEX.x += UV.y * sin(TIME*2.1 + VERTEX.z*3.1 + VERTEX.y*4.7);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb/12.92, pow((COLOR.rgb+0.055)/1.055, vec3(2.4)), step(vec3(0.04045),COLOR.rgb));
	}
}

void fragment() {
	// Long uneven fibres, fading out with distance before they can shimmer.
	float line = mix(speck(raw*vec3(46.,6.,46.)),speck(raw*vec3(21.,3.,21.)+7.),.45);
	float close = 1.-smoothstep(2.,6.,-VERTEX.z);
	float grain = mix(1., .76+.42*smoothstep(.25,.75,line), close);
	float edge = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.6);
	ALBEDO = COLOR.rgb*mix(grain,1.,clamp(UV.x,0.,1.));
	EMISSION = COLOR.rgb*UV.x + rim*edge*rim_power*(.35+.65*clamp(NORMAL.y+.4,0.,1.));
	ROUGHNESS = .78;
	SPECULAR = .26;
}
