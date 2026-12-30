shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D spray : filter_linear, repeat_enable;
uniform float clock;
uniform float lifetime;
uniform float fan_width;
uniform float fan_lift;
varying vec3 world;
varying vec3 outwards;
varying vec4 state;

void vertex() {
	// Each cross section is a later point on the launch arc. Continue the
	// entire fan ballistically for a moment when the contact patch dries.
	float release = INSTANCE_CUSTOM.x;
	float force = INSTANCE_CUSTOM.y;
	float rear = INSTANCE_CUSTOM.z;
	float phase = INSTANCE_CUSTOM.w;
	vec3 side = MODEL_MATRIX[0].xyz;
	vec3 forward = MODEL_MATRIX[2].xyz;
	float q = UV.x*2.-1.;
	float v = UV.y;
	float fade = (1.-smoothstep(.015,lifetime,release))*smoothstep(0.,.14,force);
	float t = v*.205+release;
	float crest = 1.-.43*q*q-.14*q+.098*sin(q*7.+phase+clock*23.);
	float distance_out = t*force*fan_width*(1.-.43*t)*mix(1.,.69,rear);
	// At the tyre the lower stream skims the ground. Faster outer
	// streamlines climb into the wind before the lip tears off.
	float loft = mix(.61,1.12,smoothstep(.12,.87,v));
	float height = t*((force*fan_lift+1.05)*crest*loft*(1.-rear*.19)-4.91*t);
	float sweep = mix(q*1.98+.13,q*1.75-2.22,rear);
	float ahead = q*.22+force*(sweep*v+release*(5.+q*5.-rear*4.));
	world = MODEL_MATRIX[3].xyz+side*(.06+distance_out*(1.-.17*q*q))
			+forward*ahead+vec3(0.,height+.018,0.)+vec3(1.8,0.,.94)*t*t;
	float visible = smoothstep(.39,1.19,distance(world,CAMERA_POSITION_WORLD));
	state = vec4(fade*visible,phase,release,force);
	outwards = side;
	if (fade<.002) world = MODEL_MATRIX[3].xyz;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}

void fragment() {
	float v = UV.y;
	vec2 sample_uv = vec2(UV.x*.62+state.y+.047*sin(clock*6.+v*3.+state.y),
		clamp(v+.029*sin(clock*24.+state.y+UV.x*21.)+state.z*.76,.01,.992));
	float tear = texture(spray,sample_uv*vec2(1.21,1.4)+vec2(state.y,-clock*.36)).b-.5;
	sample_uv.x += tear*v*.073;
	sample_uv.y = clamp(sample_uv.y+tear*v*.18,.01,.993);
	vec3 film = texture(spray,sample_uv).rgb;
	float beads = film.g*smoothstep(.47,.79,v);
	float rim = max(beads,smoothstep(.44,.97,film.r));
	float broken = smoothstep(.48,.79,film.b)*smoothstep(.22,.73,v);
	float border = smoothstep(0.,.17,min(UV.x,1.-UV.x))*(1.-smoothstep(.90,1.,v));
	vec3 eye = normalize(world-CAMERA_POSITION_WORLD);
	vec3 n = normalize(vec3(0.,1.,0.)-outwards*(.87-.61*v)+vec3(film.b-.5,0.,film.r-.36)*1.47);
	vec3 ray = reflect(eye,n);
	ray.y = abs(ray.y);
	vec3 reflected = panorama(ray,.14);
	vec3 body = mix(vec3(.46,.42,.345),reflected,.72);
	ALBEDO = mix(body,vec3(.935,.965,1.),max(.78*rim,broken*.68));
	ALPHA = state.x*border*min(.86,beads+film.r*(.56+.5*v+broken))*(1.-smoothstep(.27,.47,tear));
}
