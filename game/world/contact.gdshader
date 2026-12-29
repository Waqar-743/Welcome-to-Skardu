shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D heights : filter_nearest, repeat_disable;
varying float occlusion;

void vertex() {
	// Sample the same 8 m triangles as World.height_at. The receiver
	// follows slopes even when the vehicle body pitches and rolls.
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	vec2 cell = clamp((p.xz + 8192.) * .125, vec2(0.), vec2(2047.999));
	ivec2 i = ivec2(cell);
	vec2 f = fract(cell);
	float east = texelFetch(heights, i + ivec2(1,0), 0).r;
	float south = texelFetch(heights, i + ivec2(0,1), 0).r;
	float a = 1. - f.x - f.y;
	float corner = texelFetch(heights, i + (a < 0. ? ivec2(1) : ivec2(0)), 0).r;
	float y = a >= 0. ? dot(f,vec2(east,south)) : dot(1.-f,vec2(south,east));
	float ground = y + abs(a) * corner;
	float lift = INSTANCE_CUSTOM.r;
	float gap = abs(p.y - ground);
	p.y = ground + lift;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.);
	occlusion = COLOR.r * INSTANCE_CUSTOM.g * (1. - smoothstep(.4,1.2,gap))
			* (1. - smoothstep(25.,40.,distance(CAMERA_POSITION_WORLD,p)));
}

void fragment() {
	ALBEDO = vec3(.012,.010,.009);
	ALPHA = occlusion;
}
