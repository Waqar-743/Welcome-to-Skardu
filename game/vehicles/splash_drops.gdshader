shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;
uniform sampler2D spray : filter_linear, repeat_enable;
uniform float clock;
uniform float lifetime;
uniform float drop_size;
varying vec2 seed;
varying float opacity;
varying float drip;

void vertex() {
	float t = mod(clock-INSTANCE_CUSTOM.x+32.,32.);
	float size = INSTANCE_CUSTOM.y*drop_size;
	float phase = float(INSTANCE_ID)*52.379;
	vec3 speed = vec3(INSTANCE_CUSTOM.z,MODEL_MATRIX[1].y,INSTANCE_CUSTOM.w);
	drip = step(speed.y,0.);
	// Quadratic fall with aerodynamic drift in the same direction as the rain.
	vec3 p = MODEL_MATRIX[3].xyz+speed*(t-.42*t*t)+vec3(2.41,-4.91,1.25)*t*t;
	vec3 view = (VIEW_MATRIX*vec4(p,1.)).xyz;
	vec2 dir = (mat3(VIEW_MATRIX)*(speed*(1.-.84*t)+vec3(4.82,-9.82,2.5)*t)).xy;
	dir /= max(length(dir),.01);
	seed = vec2(sin(phase),cos(phase));
	opacity = smoothstep(.77,2.18,-view.z)*(1.-smoothstep(.42*lifetime,lifetime,t))*smoothstep(.0,.035,t);
	// Runoff starts at the sill. Let it fall the full distance to the sand.
	opacity *= smoothstep(-.042,.042,p.y-MODEL_MATRIX[3].y+mix(.055,.58,drip));
	float span = min(size*(.38+2.23*t),max(0.,-view.z*.205));
	span *= mix(1.,.67,drip);
	if (opacity<.003) span = 0.;
	view.xy += span*(dir*VERTEX.y*1.54+vec2(dir.y,-dir.x)*VERTEX.x);
	POSITION = PROJECTION_MATRIX*vec4(view,1.);
}

void fragment() {
	vec2 q = UV-.5;
	vec2 uv = vec2(dot(q,seed),dot(q,vec2(seed.y,-seed.x)))+.5;
	float water = texture(spray,uv).g;
	water = max(water,drip*(1.-smoothstep(.019,.054,length(q*vec2(1.72,.52)))));
	ALBEDO = mix(vec3(.58,.59,.57),vec3(1.,.99,.94),water);
	ALPHA = opacity*water*.94;
}
