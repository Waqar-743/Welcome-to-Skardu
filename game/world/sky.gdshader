shader_type sky;
uniform vec3 zenith : source_color;
uniform vec3 horizon_col : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 cloud_col : source_color;
// Plain uniforms: the browser does not hand shader globals to a sky.
uniform float wetness;
uniform float snow_cover;
uniform bool alpine = false;
uniform sampler2D cloud_bank : source_color, filter_linear_mipmap, repeat_enable;
uniform float stars = 0.0;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

float cloud(vec2 p) {
	// Warp the billows before adding small-scale edge erosion. The channels
	// contain independent low and high frequency noise, shared with terrain.
	vec2 w = texture(detail_tex, p * 1.7).rg - .5;
	p += w * vec2(.056,.007);
	vec2 a = texture(detail_tex, p).rg;
	vec2 b = texture(detail_tex, vec2(p.y,-p.x) * 2.73 + .31).rg;
	return a.x * .57 + b.x * .25 + texture(detail_tex, p * 7.31 + .42).r * .13 + (a.y+b.y) * .025;
}

void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon_col, zenith, pow(y, 0.33));
	if (alpine && !AT_CUBEMAP_PASS) {
		// A continuous 360 degree bank. Avoid implicit derivatives across the azimuth seam.
		float azimuth = atan(EYEDIR.z,EYEDIR.x)/TAU+.5;
		float elevation = asin(clamp(y,0.,1.));
		float u = azimuth+.00044*TIME;
		vec3 tower = textureLod(cloud_bank,vec2(u,clamp(.995-elevation*1.16,.004,.995)),0.).rgb;
		vec3 high = vec3(.028,.126,.31);
		vec3 lower = mix(vec3(.45,.557,.672),high,smoothstep(.0,.46,y));
		float body = smoothstep(.056,.34,tower.r);
		vec3 sunlit = mix(vec3(.152,.234,.331),vec3(.86,.864,.878),tower.r);
		c = mix(lower,sunlit,body*smoothstep(.0,.073,y));
		float into = max(dot(EYEDIR,LIGHT0_DIRECTION),0.);
		c += sun_col*(.099*pow(into,7.)+.193*pow(into,68.)+2.*smoothstep(.99996,.99999,into))*(1.-body*.84);
	} else if (!AT_CUBEMAP_PASS) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		c += sun_col * (pow(s, 6.0) * 0.23 + pow(s, 60.0) * 0.31);
		c += sun_col * smoothstep(0.999965, 0.99999, s) * 3.0;
		if (y > 0.02) {
			vec2 p = EYEDIR.xz * (.145 / (y + .095)) + vec2(.37,.54) + TIME * vec2(.00036,.00011);
			float a = cloud(p);
			// Two optical depths along the sun ray. The foreground edge
			// receives direct sun while dense towers shade their bases.
			vec2 ray = LIGHT0_DIRECTION.xz * .052;
			float b = cloud(p + ray);
			float far_body = texture(detail_tex,p+ray*2.5).r;
			float cover = mix(.565, .625, smoothstep(.05,.50,y));
			float density = smoothstep(cover-.085,cover+.15,a);
			float shade = smoothstep(cover-.13,cover+.13,b*.74+far_body*.26);
			float sunward = smoothstep(-.055,.14,a-b+.035);
			float light = clamp(.26+.70*sunward-.43*shade+.12*density,0.,1.);
			vec3 base = cloud_col * vec3(.415,.454,.518);
			vec3 bank = mix(base,cloud_col*vec3(1.06,1.035,.998),light);
			float rim = smoothstep(.03,.44,density)*(1.-smoothstep(.45,.99,density));
			bank += sun_col*(rim*sunward*.165 + pow(s,24.)*.17);
			c = mix(c,bank,density*smoothstep(.035,.16,y));
			if (stars > 0.01) {
				vec2 g = EYEDIR.xz / (y + 0.5) * 130.0;
				float h = fract(sin(dot(floor(g), vec2(12.99, 78.23))) * 43758.5);
				c += stars * step(0.988, h) * smoothstep(0.35, 0.0, length(fract(g) - 0.5)) * fract(h * 91.0);
			}
		}
	}
	if (wetness + snow_cover > .0) {
		vec2 q = EYEDIR.xz * (.17 / (y + .12)) + TIME * vec2(.0016,.00037);
		float body = cloud(q);
		vec3 grey = mix(vec3(.49,.55,.62),vec3(.24,.28,.325),smoothstep(.26,.72,body));
		grey = mix(vec3(.49,.55,.61),grey,smoothstep(.0,.42,y));
		if (alpine) grey *= .77+.31*cloud(q*2.16+.31);
		c = mix(grey, vec3(.55,.6,.66) + .31 * (.55-body), snow_cover);
	}
	COLOR = c;
}
