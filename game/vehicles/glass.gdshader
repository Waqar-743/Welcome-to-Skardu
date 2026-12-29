shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D grain : source_color;
void fragment(){
	float dust=smoothstep(.4,.85,1.-texture(grain,UV).r);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	ALBEDO=vec3(.065,.098,.11)+dust*.21;
	ROUGHNESS=.19;
	EMISSION=.48*panorama(r,.17);
	ALPHA=mix(.43,.13,abs(NORMAL.z))+.10*dust;
}
