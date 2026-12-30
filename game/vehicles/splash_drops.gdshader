shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;
uniform sampler2D spray : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float lifetime;
uniform float drop_size;
varying vec2 seed;
varying float opacity;
varying float drip;
varying float soil;

void vertex() {
	float t = mod(clock-INSTANCE_CUSTOM.x+32.,32.);
	float size = INSTANCE_CUSTOM.y*drop_size;
	float phase = float(INSTANCE_ID)*52.379;
	vec3 speed = vec3(INSTANCE_CUSTOM.z,MODEL_MATRIX[1].y,INSTANCE_CUSTOM.w);
	drip = step(speed.y,0.);
	soil = MODEL_MATRIX[0].x-2.;
	// Quadratic fall with aerodynamic drift in the same direction as the rain.
	vec3 p = MODEL_MATRIX[3].xyz+speed*(t-.42*t*t)+vec3(2.41,-4.91,1.25)*t*t;
	vec3 view = (VIEW_MATRIX*vec4(p,1.)).xyz;
	vec2 dir = (mat3(VIEW_MATRIX)*(speed*(1.-.84*t)+vec3(4.82,-9.82,2.5)*t)).xy;
	dir /= max(length(dir),.01);
	// The central quarter contains the big beads. A whole tile on a
	// small mud card reduced most of the spray to single-pixel glints.
	seed = vec2(sin(phase),cos(phase))*(soil>=0. ? .26 : 1.);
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
	if (soil>=0.) {
		water*=1.-smoothstep(.115,.25,dot(q,q));
		ALBEDO=mix(vec3(.405,.418,.424),vec3(.231,.145,.083),soil)+water*.076;
	} else {
		water = max(water,drip*(1.-smoothstep(.019,.054,length(q*vec2(1.72,.52)))));
		// A little mist between the beads, so a cluster reads as spray and not as white grains.
		float mist = textureLod(spray,uv,4.5).g*(1.-smoothstep(.08,.25,dot(q,q)))*(1.-drip);
		ALBEDO = mix(vec3(.47,.50,.52),vec3(.84,.86,.86),water);
		water = water*.74+mist*.8;
	}
	ALPHA = opacity*water*.94;
}
