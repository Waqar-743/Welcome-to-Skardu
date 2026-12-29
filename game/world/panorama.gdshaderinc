// Weather.bind_panorama(material) binds the current river capture.
uniform sampler2D panorama_tex : source_color, filter_linear_mipmap, repeat_enable;
vec3 panorama(vec3 world_dir, float roughness) {
	vec3 d = normalize(world_dir);
	vec2 uv = vec2(atan(d.z, d.x) / TAU, -asin(clamp(d.y,-1.,1.)) / PI) + .5;
	uv.y = clamp(uv.y, .015, .985);
	return textureLod(panorama_tex, uv, clamp(roughness,0.,1.) * 6.).rgb;
}
