shader_type spatial;
render_mode cull_disabled;
#include "res://world/lamps.gdshaderinc"
// Vehicles joined by join_mesh.gd: roughness and metal come from the vertices.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 surf;
void vertex() { surf = CUSTOM0.rg; }
void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * COLOR.rgb;
	ROUGHNESS = surf.x;
	METALLIC = surf.y;
	EMISSION += ALBEDO * headlights(VERTEX, NORMAL, VIEW_MATRIX);
}
