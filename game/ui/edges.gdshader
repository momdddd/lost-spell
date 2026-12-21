shader_type canvas_item;
uniform float fear = 0.0;
uniform float danger = 0.0;
void fragment() {
	vec2 v = (UV - 0.5)*vec2(1.33,1.48);
	float dark = smoothstep(0.33,1.08,length(v))*0.67;
	float bars = (1.0-smoothstep(0.,0.2,UV.y))*0.21 + smoothstep(0.82,1.,UV.y)*0.27;
	float sky = 1.0-smoothstep(0.05,0.23,abs(UV.x-0.54));
	dark *= 1.0 - sky * (1.0-smoothstep(0.0,0.38,UV.y));
	COLOR = vec4(0.004,0.016,0.033,clamp(dark+bars+fear*0.18,0.,0.9));
	COLOR.rgb += vec3(0.32,0.032,0.008)*danger*smoothstep(0.35,0.81,length(v));
}
