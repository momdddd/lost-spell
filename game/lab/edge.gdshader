shader_type canvas_item;
void fragment(){
	vec2 p = (UV - vec2(0.5)) * vec2(1.6,1.45);
	float shade = smoothstep(0.26,1.1,length(p));
	COLOR = vec4(0.006,0.014,0.038,0.76*shade);
}
