shader_type spatial;
render_mode cull_disabled;
#include "res://world/lamps.gdshaderinc"
uniform sampler2D albedo : source_color;
uniform sampler2D detail : hint_normal;
uniform bool rock;
uniform float gain;
void vertex(){
 if(!rock) VERTEX.xz*=gain>1.02 ? 1.37 : 1.12;
}
void fragment(){
 ALBEDO=texture(albedo,UV).rgb*gain*(rock?mix(vec3(1.),COLOR.rgb,.42):vec3(1.));
 NORMAL_MAP=texture(detail,UV).rgb;
 NORMAL_MAP_DEPTH=.68;
	EMISSION += ALBEDO * headlights(VERTEX, NORMAL, VIEW_MATRIX);
}
