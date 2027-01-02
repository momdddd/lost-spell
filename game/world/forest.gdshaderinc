render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Bark, needles, stone and soil. Vertex colours carry the base tone, the
// pattern comes from world space, so no two trees look alike.
// UV.x is glow and UV.y sway as in facets.gdshader. Soil keeps the distance
// to the edge of the trail in UV.x instead.
uniform int kind = 0;
uniform bool rich = true;
// The same kind of noise as noise3, ready made. Flora.grain() fills it once.
uniform sampler3D grain_box : filter_linear, repeat_enable, hint_default_white;
varying vec3 world;
varying vec3 facing;
varying float height;

float hash(vec3 p) {
	p = fract(p*.3183+.1);
	p *= 17.;
	return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}

// One look into the texture instead of eight hashes. Only for patterns that do
// not shape wide relief: a card blends texels too coarsely for that.
float quick(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	return textureLod(grain_box,(i+f*f*(3.-2.*f)+.5)/64.,0.).r;
}

void vertex() {
	height = VERTEX.y;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing = normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
#ifndef STILL
	if (kind!=3 && UV.y>0.) {
		float gust = .6+.4*sin(TIME*.47+world.x*.11);
		VERTEX.x += UV.y*gust*sin(TIME*1.6+world.x*.78+world.z*.48);
		VERTEX.y += UV.y*gust*.5*sin(TIME*2.3+world.z*1.1+world.x*.3);
	}
#endif
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb/12.92, pow((COLOR.rgb+0.055)/1.055, vec3(2.4)), step(vec3(0.04045),COLOR.rgb));
	}
}

vec3 bumped(vec3 n, vec3 view_pos, float h, float power) {
	vec3 dx = dFdx(view_pos);
	vec3 dy = dFdy(view_pos);
	vec3 r1 = cross(dy,n);
	vec3 r2 = cross(n,dx);
	float det = dot(dx,r1);
	vec3 grad = sign(det)*(dFdx(h)*r1+dFdy(h)*r2);
	return normalize(abs(det)*n-power*grad);
}

void fragment() {
	// Fine grain is gone before it could shimmer.
	float near = rich ? 1.-smoothstep(7.,19.,-VERTEX.z) : 0.;
	vec3 c = COLOR.rgb;
	float up = facing.y*(FRONT_FACING ? 1. : -1.);
	float glow = UV.x;
	float h = .5;
	if (kind==0) {
		float fibre = quick(world*vec3(17.,1.7,17.));
		float crack = noise3(world*vec3(8.,.9,8.)+11.);
		h = .6*fibre+.9*smoothstep(.28,.62,crack);
		c *= mix(1.,.42+.62*h,mix(.45,1.,near));
		// Moss climbs from the roots and sits on everything level.
		float patch = quick(world*2.3+4.);
		float moss = smoothstep(.5,.74,patch+.42*up+.34*(1.-smoothstep(.1,2.6,height)));
		c = mix(c,vec3(.085,.17,.1)*(.6+.9*quick(world*23.)),moss*.85*(1.-clamp(glow,0.,1.)));
	} else if (kind==1) {
		float speckle = quick(world*9.);
		c *= mix(1.,.68+.62*speckle,near);
		BACKLIGHT = c*.45;
	} else if (kind==2) {
		float big = noise3(world*2.1);
		float fine = quick(world*13.);
		h = .6*fine+.7*smoothstep(.3,.5,abs(big-.5)*3.);
		c *= .62+.5*big+.28*(fine-.5)*near;
		float lichen = smoothstep(.69,.75,quick(world*5.3+19.))*near;
		c = mix(c,vec3(.3,.35,.28),lichen*.6);
		float moss = smoothstep(.62,.86,up*.62+.55*quick(world*1.7+3.));
		moss *= 1.-clamp(glow,0.,1.);
		c = mix(c,vec3(.08,.17,.11)*(.6+.9*quick(world*21.)),moss*.9);
		h = mix(h,quick(world*24.)*.6,moss);
	} else if (kind==4) {
		// Worn wood, cloth and metal of the camp.
		float worn = quick(world*4.);
		float grain = quick(world*31.);
		float line = noise3(world*12.);
		c *= mix(1.,.76+.26*worn+.12*grain+.1*line,mix(.5,1.,near)*(1.-clamp(glow,0.,1.)));
		h = (.5*grain+.5*line)*(1.-clamp(glow,0.,1.));
	} else {
		float wide = quick(world*vec3(1.3,1.,1.3));
		float mid = noise3(world*vec3(5.,3.,5.)+9.);
		float fine = quick(world*31.);
		float green = smoothstep(-.5,.75,glow+1.5*(wide-.5)+.9*(mid-.5));
		vec3 dirt = vec3(.1,.078,.066)*(.55+.55*mid+.5*fine*near);
		vec3 moss = mix(vec3(.017,.05,.039),vec3(.047,.088,.045),mid)*(.6+.9*fine*near);
		c = mix(dirt,moss,green)*vec3(2.1,2.35,2.6);
		// Small stones pressed into the path and old needles around it.
		float stone = 0.;
		if (near>0.) {
		stone = smoothstep(.73,.79,quick(world*vec3(9.,5.,9.)+31.))*(1.-green)*near;
		c = mix(c,vec3(.19,.185,.18)*(.7+.6*fine),stone);
		float needle = smoothstep(.77,.83,quick(vec3(world.x*4.+world.z*3.,world.y,world.z*26.-world.x*22.)))*near;
		c = mix(c,vec3(.12,.064,.032),needle*.55);
		}
		h = .5*fine+.5*mid+1.1*stone;
		glow = 0.;
	}
	if (kind!=1 && near>0.) NORMAL = bumped(NORMAL,VERTEX,h,.022*near);
	ALBEDO = c;
	EMISSION = COLOR.rgb*glow;
	ROUGHNESS = kind==3 ? .86 : .9;
	SPECULAR = .2;
}
