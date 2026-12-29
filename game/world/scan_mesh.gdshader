shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "res://world/lamps.gdshaderinc"
// Meshes that use the shared scans. UV = metres; COLOR.r occlusion, .g layer / 16, .b brightness.
#include "res://world/scan.gdshaderinc"
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	int l = clamp(int(COLOR.g * 16.0), 0, 15);
	bool white = COLOR.b > .9;
	vec2 uv = vec2(UV.x, UV.y) / (l == 13 ? 2.3 : l == 14 ? 1.6 : 3.0);
	vec3 c = scan(uv, l);
	float g = texture(detail_tex, vec2(wp.x + wp.z, wp.y) / 15.0).r;
	if (l == 13) c = mix(vec3(dot(c, vec3(.333))) * vec3(.98, .94, .90), c * vec3(1.0, 1.0, 1.06), smoothstep(.30, .75, g)) * 1.12;
	if (l == 5) c = vec3(.34, .285, .22) * ratio(uv, 5);
	if (l == 8) c *= vec3(1.45, 1.26, .98);
	if (white) c = vec3(.74);
	c *= .72 + g * .5;
	vec3 n = normalize(NORMAL);
	if (!white) {
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 T = normalize((dx * dFdy(UV.y) - dy * dFdx(UV.y)) * sign(dFdx(UV.x) * dFdy(UV.y) - dFdy(UV.x) * dFdx(UV.y) + 1e-12) + 1e-7);
		vec3 b = bump(uv, l);
		n = normalize(n + (T * b.x + normalize(cross(n, T)) * b.y) * .35);
		c *= mix(1.0, b.z, .5);
	}
	NORMAL = n;
	ALBEDO = c * mix(.35, 1.0, COLOR.r);
	AO = COLOR.r;
	EMISSION += ALBEDO * headlights(VERTEX, NORMAL, VIEW_MATRIX);
}
