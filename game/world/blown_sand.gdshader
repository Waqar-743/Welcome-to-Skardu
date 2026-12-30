shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D river : filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec2 wind;
uniform float reach;
uniform vec4 stream; // length, width, height, crosswind tilt
uniform float curl;
uniform float drift;
uniform vec3 opacity;
uniform float crest_gain;
uniform vec4 gust; // travelled metres, phase, shared wave, high camera scale
uniform vec3 sun_dir;
uniform float backlight;
uniform vec3 grains;
uniform vec3 limits; // clear radius, full size distance, minimum pixel span
varying vec3 field_uv;
varying float strength;
varying float grain;
varying vec3 tint;

void vertex() {
	// Wrap the centre in wind coordinates so a whole patch recycles together.
	vec2 lateral=vec2(-wind.y,wind.x);
	vec2 eye=CAMERA_POSITION_WORLD.xz;
	vec2 frame=vec2(dot(eye,wind),dot(eye,lateral));
	float seed=INSTANCE_CUSTOM.z;
	grain=1.-step(.5,INSTANCE_CUSTOM.w);
	float radius=mix(reach,grains.y,grain);
	float flow=gust.x*(grain>.5 ? .86+.23*seed : INSTANCE_CUSTOM.w);
	vec2 relative=mod(INSTANCE_CUSTOM.xy*(radius*2.)+vec2(flow,0.)-frame+radius,radius*2.)-radius;
	float range_m=length(relative);
	float fade=1.-smoothstep(radius*.76,radius,range_m);
	float phase=seed*41.;
	float wave=gust.y;
	float pulse=.14+.86*smoothstep(-.72,.93,gust.z+.38*sin(wave*1.71+phase));
	float sun=smoothstep(.42,.96,dot(-INV_VIEW_MATRIX[2].xz,sun_dir.xz))*(1.-snow_cover);
	tint=mix(vec3(.80,.655,.485)+sun*vec3(.20,.135,.085),vec3(.88,.912,.953),snow_cover);
	// One footprint for both edges. A near veil shrinks in both axes,
	// never down to a single bright seam running along the ground.
	vec2 patch_offset=vec2(0.);
	field_uv=vec3(0.);
	float rise=0.;
	if (grain>.5) {
		fade*=smoothstep(.9,2.6,range_m);
	} else {
		float near_fade=smoothstep(limits.x,2.*limits.x,range_m);
		float extent=gust.w*min(1.,range_m/limits.y)*near_fade;
		if (range_m>=radius) extent=0.;
		fade*=near_fade*near_fade;
		vec2 dimensions=stream.xy*vec2(.85+.30*seed,1.10-.20*seed);
		patch_offset=(UV-.5)*dimensions*extent;
		// Lift the farther side a little in profile. Both sides stay
		// above ground, including when the wind points towards the eye.
		float profile=relative.y/max(range_m,.1);
		rise=stream.z*(.75+.27*seed+.18*pulse)+(UV.y-.5)*stream.w*profile*extent;
		field_uv.xy=(patch_offset-vec2(flow*drift,0.))*vec2(.010,.034)+seed;
		field_uv.z=curl*sin(phase-wave);
	}
	vec2 line=relative+patch_offset;
	vec2 xz=eye+wind*line.x+lateral*line.y;
	vec2 cell=((xz-vec2(2816.,-5120.))*.5+.5)/1537.;
	float floor_y=textureLod(ground,cell,0.).r;
	vec2 surface=textureLod(river,cell,0.).rg;
	fade*=smoothstep(.02,.35,floor_y-surface.y)*(1.-wetness);
	fade*=step(.002,min(cell.x,cell.y))*step(max(cell.x,cell.y),.998);
	vec3 wp=vec3(xz.x,floor_y,xz.y);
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
		float shoulder=smoothstep(4.,7.,abs(surface.x));
		float convex=2.*floor_y-upwind-lee;
		float crest=smoothstep(.072,.42,convex)*shoulder;
		// Smooth the cross sections with the same height taps. Limit
		// the correction so a convex dune cannot swallow the veil.
		wp.y+=rise-clamp(convex*.135,-.065,.05)+stream.z*crest*crest_gain;
		strength=opacity.x*(1.+backlight*sun+.48*crest);
	}
	strength*=fade*pulse*mix(1.,opacity.y,snow_cover);
	vec3 view=mat3(VIEW_MATRIX)*(wp-CAMERA_POSITION_WORLD);
	POSITION=PROJECTION_MATRIX*vec4(view,1.);
}

void fragment() {
	vec2 q=UV*2.-1.;
	float mask;
	if (grain>.5) {
		mask=1.-smoothstep(.03,1.,dot(q,q));
	} else {
		// Curve only the density. Leave all four borders at zero and
		// feather them before both the texture and the silhouette fade.
		vec3 noise=texture(detail,field_uv.xy).rgb;
		float bend=field_uv.z*(q.x*q.x-.33)+.28*(noise.b-.72);
		q.y+=bend*(1.-q.y*q.y);
		vec2 edge=max(vec2(0.),vec2(1.)-q*q);
		float weight=edge.x*edge.y;
		float haze=clamp(.55+dot(noise-vec3(.58,.5,.72),vec3(.22,.80,1.15)),.15,1.);
		// Screen-space guard for a grazing view or the lee of a dune.
		vec2 footprint=fwidth(UV)*limits.z;
		float visible=1.-smoothstep(.45,1.,max(footprint.x,footprint.y));
		mask=weight*weight*haze*visible;
	}
	ALBEDO=tint;
	ALPHA=strength*mask;
}
