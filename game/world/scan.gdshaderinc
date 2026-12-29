// Scanned CC0 materials, 8 layers. Colour array plus normal.xy + occlusion array. Texture v runs down, so v = -height.
uniform sampler2DArray scan_color : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray scan_normal : filter_linear_mipmap_anisotropic, repeat_enable;
const vec3 MEAN[16] = vec3[16](vec3(.272,.231,.180), vec3(.296,.253,.120), vec3(.285,.240,.197), vec3(.235,.145,.080), vec3(.199,.175,.137), vec3(.318,.185,.083), vec3(.499,.495,.458), vec3(.260,.228,.158),
	vec3(.279,.236,.181), vec3(.284,.247,.210), vec3(.249,.207,.141), vec3(.200,.168,.112), vec3(.110,.108,.096), vec3(.281,.232,.153), vec3(.119,.071,.040), vec3(.194,.189,.182));
// arrays are not converted from sRGB by the Compatibility renderer, so it is done here
vec3 scan(vec2 uv, int l) { vec3 c = texture(scan_color, vec3(uv, float(l == 12 ? 7 : min(l,6)))).rgb; c = c * (c * (c * 0.305306 + 0.682171) + 0.012523); c = mix(MEAN[l], c, 0.72); return mix(vec3(dot(c, vec3(0.33, 0.5, 0.17))), c, 0.72); } // scans carry their own shading, so ease the contrast
vec3 ratio(vec2 uv, int l) { vec3 m = MEAN[l]; vec3 c = scan(uv, l) / mix(vec3(dot(m, vec3(0.33, 0.5, 0.17))), m, 0.72); return mix(vec3(dot(c, vec3(.3333))), c, 0.6); }
vec3 bump(vec2 uv, int l) { vec3 n = texture(scan_normal, vec3(uv, float(l == 12 ? 7 : min(l,6)))).rgb; return vec3(n.rg * 2.0 - 1.0, n.b); }
