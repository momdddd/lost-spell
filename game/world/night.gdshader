shader_type sky;
uniform float fury = 0.0;

float noise2(vec2 xy) {
	return fract(sin(dot(xy, vec2(12.9898,78.233)))*43758.5453);
}
void sky() {
	vec3 ray = normalize(EYEDIR);
	vec3 moon = normalize(vec3(0.088,0.442,-1.0));
	float d = length(ray-moon);
	vec3 horizon = vec3(0.033,0.225,0.227);
	vec3 zenith = vec3(0.003,0.011,0.026);
	vec3 c = mix(horizon,zenith,smoothstep(0.02,0.74,ray.y));
	vec2 stars = ray.xz / max(0.1,ray.y + 0.31)*91.;
	float dust = smoothstep(0.99,1.,noise2(floor(stars))) * (1.-smoothstep(0.,0.125,length(fract(stars)-0.5)));
	c += vec3(0.7,0.95,1.) * dust * smoothstep(0.03,0.5,ray.y);
	c += vec3(0.21,0.87,0.84)* (0.008 / (d*d + 0.009));
	c += vec3(1.25,2.,1.85) * (1.-smoothstep(0.061,0.064,d));
	c = mix(c, vec3(1.15,0.36,0.24)*dot(c,vec3(0.3,0.55,0.35)), fury*0.85);
	COLOR = c;
}
