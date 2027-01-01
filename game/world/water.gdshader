shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Still black water. COLOR.r is the depth under each vertex, 0 at the brink.
uniform vec3 deep : source_color = vec3(0.028,0.052,0.040);
uniform vec3 brink : source_color = vec3(0.10,0.13,0.075);
uniform vec3 weed : source_color = vec3(0.17,0.27,0.085);
uniform float fury = 0.0;
varying vec3 place;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { place = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 p = place.xz;
	float depth = COLOR.r;
	float t = TIME*0.35;
	vec2 slope = vec2(noise(p*1.7+vec2(t,0.0))-noise(p*1.7+vec2(t+0.3,0.0)),noise(p*1.9-vec2(0.0,t))-noise(p*1.9-vec2(0.0,t+0.3)));
	slope += 0.35*vec2(noise(p*5.3+t*2.0)-0.5,noise(p*5.1-t*1.7)-0.5)*0.3;
	// Duckweed drifts in islands, thick near the bank.
	float patch = noise(p*0.42+vec2(0.0,t*0.06))*0.65+noise(p*1.3)*0.35;
	float grain = noise(p*19.0)*0.6+noise(p*41.0)*0.4;
	float green = smoothstep(0.55,0.66,patch+0.16*(1.0-smoothstep(0.0,0.6,depth))+0.12*(grain-0.5));
	green *= smoothstep(0.30,0.44,grain);
	vec3 water = mix(brink,deep,smoothstep(0.0,0.45,depth));
	ALBEDO = mix(water,weed*(0.65+0.7*grain),green);
	ROUGHNESS = mix(0.10,0.92,green);
	SPECULAR = mix(0.6,0.15,green);
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(slope.x*0.55*(1.0-green),0.0,slope.y*0.55*(1.0-green),0.0)).xyz);
	// A faint light from below, green at first and red towards dawn.
	float vein = smoothstep(0.62,0.9,noise(p*0.8-t*0.3))*(1.0-green);
	EMISSION = mix(vec3(0.010,0.055,0.038),vec3(0.085,0.018,0.014),fury)*vein*smoothstep(0.1,0.5,depth);
	ALPHA = mix(mix(0.72,0.95,smoothstep(0.0,0.4,depth)),1.0,green);
}
