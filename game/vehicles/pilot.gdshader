shader_type spatial;
render_mode cull_disabled;

uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
global uniform float wetness;
uniform vec2 breath = vec2(.003,.23);
varying vec3 strand;
varying float skin;
varying float hair;

void vertex() {
	// Alpha is an integer material ID packed in two bits.
	float kind = round(COLOR.a * 3.);
	skin = float(kind == 1.);
	hair = float(kind == 2.);
	vec3 fibre = TANGENT;
	// Only animated MultiMesh instances have the half-alpha marker.
	bool seated = abs(INSTANCE_CUSTOM.w-.5)<.1;
	float chest = smoothstep(1.06,1.35,VERTEX.y);
	float lift = breath.x*sin(TIME*TAU*breath.y)*chest;
	VERTEX.y += lift;
	VERTEX.z -= lift*.53;
	if(seated && VERTEX.y>1.416){
		float weight = smoothstep(1.416,1.475,VERTEX.y);
		vec3 a = (INSTANCE_CUSTOM.xyz-.5)*weight;
		vec3 c = cos(a);
		vec3 s = sin(a);
		mat3 yaw = mat3(vec3(c.x,0.,s.x),vec3(0.,1.,0.),vec3(-s.x,0.,c.x));
		mat3 roll = mat3(vec3(c.y,s.y,0.),vec3(-s.y,c.y,0.),vec3(0.,0.,1.));
		mat3 pitch = mat3(vec3(1.,0.,0.),vec3(0.,c.z,s.z),vec3(0.,-s.z,c.z));
		mat3 turn = roll*pitch*yaw;
		vec3 pivot = vec3(.39,1.453,.268);
		VERTEX = pivot+turn*(VERTEX-pivot);
		NORMAL = turn*NORMAL;
		fibre = turn*fibre;
	}
	strand = MODELVIEW_NORMAL_MATRIX * fibre;
}

void fragment() {
	vec3 tint = texture(fabric, UV).rgb * COLOR.rgb;
	float name = step(.95, COLOR.a);
	float rim = 1. - max(dot(normalize(NORMAL), VIEW), 0.);
	// Ambient occlusion on downward-facing folds and on the underside of the chin.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y;
	tint *= mix(.68, 1.03, smoothstep(-.9, .6, up));
	ALBEDO = tint * (1. - (.23 - .14 * skin) * wetness);
	ROUGHNESS = .86 - (.12+.19*tint.r)*skin - .29*hair - .18*wetness;
	EMISSION = tint * (.055 + .28 * name + .08 * skin);
	EMISSION += skin * tint * vec3(.21, .065, .035) * rim * rim;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = .23 * skin;
	vec3 energy = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += energy * max(0., (nl + wrap) / (1. + wrap));
	vec3 half_dir = normalize(VIEW + LIGHT);
	float gloss = pow(max(0., dot(NORMAL, half_dir)), mix(12., 43., wetness));
	if (hair > .5) {
		float tilt = dot(normalize(strand + .07 * NORMAL), half_dir);
		gloss = pow(max(0., 1. - tilt * tilt), 26.) * .012;
	} else {
		gloss *= .014 + .032 * skin * smoothstep(.16,.65,ALBEDO.r);
	}
	SPECULAR_LIGHT += energy * max(nl, 0.) * gloss * (1. + wetness * 1.25);
}
