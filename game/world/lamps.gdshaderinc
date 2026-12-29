// Headlights computed by the surfaces themselves (set from lamps.gd). Real lamp nodes make the engine build a second
// version of every shader, which froze the browser build for twenty seconds at nightfall.
global uniform vec4 lamp_at_0;        // world position, reach (0 = off)
global uniform vec4 lamp_at_1;
global uniform vec4 lamp_at_2;
global uniform vec4 lamp_dir_0;       // direction, cosine of the cone
global uniform vec4 lamp_dir_1;
global uniform vec4 lamp_dir_2;

vec3 one_lamp(vec4 at, vec4 dir, vec3 v, vec3 n, mat4 view) {
	if (at.w <= 0.0) return vec3(0.0);
	vec3 to = (view * vec4(at.xyz, 1.0)).xyz - v;
	float r = length(to);
	if (r >= at.w) return vec3(0.0);
	to /= r;
	float cone = 1.0 - min(1.0, (1.0 - dot(-to, (view * vec4(dir.xyz, 0.0)).xyz)) / (1.0 - dir.w));
	float fall = 1.0 - pow(r / at.w, 4.0);
	return vec3(1.0, 0.89, 0.70) * (75.0 * cone * fall * fall / (r + 6.0) * (max(dot(n, to), 0.0) * 0.65 + 0.35));
}

vec3 headlights(vec3 v, vec3 n, mat4 view) {
	return one_lamp(lamp_at_0, lamp_dir_0, v, n, view) + one_lamp(lamp_at_1, lamp_dir_1, v, n, view) + one_lamp(lamp_at_2, lamp_dir_2, v, n, view);
}
