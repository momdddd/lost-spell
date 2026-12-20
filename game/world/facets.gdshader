shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

void vertex() {
	// Positions in world space keep wind continuous across cells.
	if (UV.y > 0.0) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
		VERTEX.x += UV.y * sin(p.z*0.48 + TIME*1.6 + p.x*0.78) * (0.6 + 0.4*sin(TIME*0.87 + p.x));
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb/12.92, pow((COLOR.rgb+0.055)/1.055, vec3(2.4)), step(vec3(0.04045),COLOR.rgb));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * UV.x;
	ROUGHNESS = 0.89;
	SPECULAR = 0.18;
}
