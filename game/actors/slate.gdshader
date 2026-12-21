shader_type spatial;
render_mode diffuse_lambert;
varying vec3 p;
void vertex(){ p = VERTEX; }
void fragment(){
	vec2 v = p.xz;
	float r = length(v);
	float halo = exp(-dot(v,v)*.265);
	float rear = exp(-abs(v.y+4.)*.82);
	ALBEDO = vec3(.007,.017,.025) + vec3(.014,.035,.032)*halo;
	EMISSION = vec3(.004,.011,.016) + vec3(.01,.059,.06)*rear;
	ROUGHNESS = 1.;
	SPECULAR = 0.;
}
