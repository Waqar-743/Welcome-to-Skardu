shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D ground : filter_linear, repeat_disable;
varying float strength;
varying float splash;
void vertex(){
	vec3 seed = MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD;
	vec3 velocity = mix(vec3(2.2,-2.85,.86),vec3(7.5,-20.,3.9),wetness);
	vec3 p = seed + velocity * TIME;
	p.x += snow_cover * .64 * sin(TIME*1.8+seed.y);
	p = mod(p-CAMERA_POSITION_WORLD+13.,26.)-13.;
	vec3 wp = CAMERA_POSITION_WORLD + p;
	float h = textureLod(ground, ((wp.xz-vec2(2816.,-5120.))*.5+.5)/1537.,0.).r;
	splash = wetness * step(7400.,float(INSTANCE_ID));
	if (splash>.5) {
		float age = fract(TIME*4.+seed.x);
		wp.y = h + .035 + .095*sin(age*PI);
		strength = .63 * (1.-age);
	} else {
		strength = (.31*wetness+.86*snow_cover)*smoothstep(.0,.16,wp.y-h);
	}
	strength *= (1.-smoothstep(8.,13.,length(p.xz)))*smoothstep(.5,1.5,length(p));
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 axis = mix(up, -normalize(velocity), wetness*(1.-splash));
	float size = mix(.012,.066,pow(fract(seed.x*32.),1.7));
	vec2 scale = mix(vec2(size),vec2(.009,.36),wetness);
	scale = mix(scale,vec2(.046,.082),splash);
	wp += side*VERTEX.x*scale.x + axis*VERTEX.y*scale.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp,1.);
}
void fragment(){
	vec2 q = UV*2.-1.;
	float r = length(q);
	float alpha = 1.-smoothstep(.26,1.,r);
	if (splash>.5) alpha *= .68;
	ALBEDO = mix(vec3(1.),vec3(.67,.74,.79),wetness);
	ALPHA = alpha*strength;
}
