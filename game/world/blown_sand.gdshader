shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D river : filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec2 wind;
uniform float speed;
uniform float reach;
uniform vec3 stream;
uniform vec3 opacity;
uniform float crest_gain;
uniform float gust_rate;
uniform vec3 grains;
uniform float clearance;
varying vec2 field_uv;
varying float strength;
varying float grain;

void vertex() {
	// Wrap the centre in wind coordinates, never the ends of a ribbon.
	vec2 lateral=vec2(-wind.y,wind.x);
	vec2 eye=CAMERA_POSITION_WORLD.xz;
	vec2 frame=vec2(dot(eye,wind),dot(eye,lateral));
	float seed=INSTANCE_CUSTOM.z;
	grain=INSTANCE_CUSTOM.w;
	float radius=mix(reach,grains.y,grain);
	float flow=TIME*speed*(.74+.42*seed);
	vec2 relative=mod(INSTANCE_CUSTOM.xy*(radius*2.)+vec2(flow,0.)-frame+radius,radius*2.)-radius;
	float fade=1.-smoothstep(radius*.71,radius,length(relative));
	float phase=seed*41.;
	float wave=TIME*gust_rate;
	float gust=.18+.82*smoothstep(-.81,1.15,sin(wave)+.65*sin(wave*1.71+phase));
	float along=(UV.x-.5)*stream.x*(.71+.58*seed);
	float bend=stream.z*sin(along*.56+phase-wave);
	vec2 line=relative+vec2(along,bend);
	float near_fade=smoothstep(clearance,clearance+2.,length(line));
	float v=1.-UV.y;
	if (grain>.5) {
		line=relative;
		near_fade=smoothstep(.9,2.6,length(line));
	} else {
		// Slope the upper edge across the wind so a snake is visible from above.
		line.y+=v*stream.y*(.65+seed)*near_fade;
	}
	vec2 xz=eye+wind*line.x+lateral*line.y;
	vec2 cell=((xz-vec2(2816.,-5120.))*.5+.5)/1537.;
	float floor_y=textureLod(ground,cell,0.).r;
	float water=textureLod(river,cell,0.).g;
	fade*=smoothstep(.02,.35,floor_y-water)*(1.-wetness);
	fade*=step(.002,min(cell.x,cell.y))*step(max(cell.x,cell.y),.998);
	vec3 wp=vec3(xz.x,floor_y,xz.y);
	field_uv=vec2(UV.x*.64+seed-flow*.032,UV.y*.29+seed);
	if (grain>.5) {
		wp.y+=.09+seed*grains.z+.14*sin(phase+wave*3.);
		float size=grains.x*(.58+seed)*(1.+snow_cover);
		wp+=size*(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y);
		strength=opacity.z;
	} else {
		// A convex profile along the wind lifts a little sand over the lip.
		vec2 step_uv=wind*(2./1537.);
		float upwind=textureLod(ground,cell-step_uv,0.).r;
		float lee=textureLod(ground,cell+step_uv,0.).r;
		float crest=smoothstep(.045,.54,2.*floor_y-upwind-lee)*crest_gain;
		float height=stream.y*(.61+.53*seed+.37*gust+crest);
		wp.y+=.026+near_fade*(v*height+.06*crest);
		strength=opacity.x*(1.+.4*crest);
	}
	strength*=fade*gust*near_fade*mix(1.,opacity.y,snow_cover);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(wp,1.);
}

void fragment() {
	vec2 q=abs(UV*2.-1.);
	float mask;
	if (grain>.5) {
		mask=1.-smoothstep(.03,1.,dot(q,q));
	} else {
		vec2 noise=texture(detail,field_uv).rg;
		float strand=smoothstep(.18,.89,.68*noise.g+.32*noise.r);
		mask=strand*(1.-smoothstep(.38,1.,q.x))*(1.-smoothstep(.04,1.,q.y));
	}
	ALBEDO=mix(vec3(.785,.663,.495),vec3(.88,.912,.953),snow_cover);
	ALPHA=strength*mask;
}
