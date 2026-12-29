shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D fine : filter_nearest, repeat_disable;
varying float occlusion;

void vertex() {
	// Sample the same 2 m and 8 m triangles as World.height_at. The receiver
	// follows slopes even when the vehicle body pitches and rolls.
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	vec2 cell = clamp((p.xz + 8192.) * .125, vec2(0.), vec2(2047.999));
	vec2 local = (p.xz-vec2(2816.,-5120.))*.5;
	bool race = min(local.x,local.y)>=0. && max(local.x,local.y)<1536.;
	if (race) cell = local;
	ivec2 i = ivec2(cell);
	vec2 f = fract(cell);
	float east = race ? texelFetch(fine, i + ivec2(1,0), 0).r : texelFetch(heights, i + ivec2(1,0), 0).r;
	float south = race ? texelFetch(fine, i + ivec2(0,1), 0).r : texelFetch(heights, i + ivec2(0,1), 0).r;
	float a = 1. - f.x - f.y;
	float corner = race ? texelFetch(fine, i + (a < 0. ? ivec2(1) : ivec2(0)), 0).r : texelFetch(heights, i + (a < 0. ? ivec2(1) : ivec2(0)), 0).r;
	float y = a >= 0. ? dot(f,vec2(east,south)) : dot(1.-f,vec2(south,east));
	float ground = y + abs(a) * corner;
	float lift = INSTANCE_CUSTOM.r;
	float gap = abs(MODEL_MATRIX[3].y - ground);
	p.y = ground + lift;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.);
	occlusion = INSTANCE_CUSTOM.g * (1. - smoothstep(.4,1.2,gap))
			* (1. - smoothstep(25.,40.,distance(CAMERA_POSITION_WORLD,p)));
}

void fragment() {
	ALBEDO = vec3(.012,.010,.009);
	ALPHA = occlusion * (1. - smoothstep(.1,1.,length(UV*2.-1.)));
}
