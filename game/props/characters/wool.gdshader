shader_type spatial;
render_mode cull_disabled;
#include "res://world/lamps.gdshaderinc"
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;
uniform sampler2D folds : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D shade : filter_linear_mipmap, repeat_disable;
uniform sampler2D portrait : filter_linear_mipmap, repeat_disable;
uniform sampler2D complexion : filter_linear_mipmap, repeat_disable;
uniform vec2 look = vec2(0.);
uniform float grip = 0.;
uniform float wrist_turn = 0.;
uniform float eye_height = 1.604;
uniform float blink = 0.;
uniform vec3 dye = vec3(.85,.8,.7);
uniform vec4 joints[45];       // three rows per bone, with LHand and RHand last
uniform float mouth = 0.;
uniform vec2 toes = vec2(0.);    // bend at the ball of each shoe, left and right
uniform vec3 sway = vec3(0.);     // hem swing: sideways, back, flutter
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	ivec4 j = ivec4(CUSTOM0 * 255. + .5) * 3;
	// During a rolling upgrade, an absent wrist inherits its forearm.
	if (j.y >= 39 && dot(joints[j.y].xyz, joints[j.y].xyz) < .5) {
		j.y = j.x;
	}
	vec4 w = CUSTOM1 / max(dot(CUSTOM1, vec4(1.)), .001);
	vec4 a = joints[j.x] * w.x + joints[j.y] * w.y + joints[j.z] * w.z + joints[j.w] * w.w;
	vec4 b = joints[j.x + 1] * w.x + joints[j.y + 1] * w.y + joints[j.z + 1] * w.z + joints[j.w + 1] * w.w;
	vec4 c = joints[j.x + 2] * w.x + joints[j.y + 2] * w.y + joints[j.z + 2] * w.z + joints[j.w + 2] * w.w;
	vec4 p = vec4(VERTEX + CUSTOM2.xyz * mouth, 1.);
	if (UV.x < -1.5) {
		float f = clamp((.736-p.y)/.069, 0., 1.);
		p.x -= sign(p.x) * grip * (.036*f - .038*f*f*f);
		p.y += grip * f*f * .062;
		p.z -= grip * f * .006;
		float side = sign(p.x);
		float a_hand = side * wrist_turn * (1. - smoothstep(.738,.797,p.y));
		vec2 pivot = vec2(side*.28,-.051);
		vec2 hand = p.xz - pivot;
		p.xz = pivot + mat2(vec2(cos(a_hand),-sin(a_hand)),vec2(sin(a_hand),cos(a_hand))) * hand;
	}
	if (UV.x < 0. && UV.x > -1.5 && VERTEX.y < .12 && VERTEX.z < -.09) {
		// The sole hinges behind the toes while the heel lifts.
		float bend = (VERTEX.x < 0. ? toes.x : toes.y) * smoothstep(.10, .17, -VERTEX.z);
		vec2 from = VERTEX.yz - vec2(.012, -.13);
		p.yz = vec2(.012, -.13) + mat2(vec2(cos(bend), sin(bend)), vec2(-sin(bend), cos(bend))) * from;
	}
	// Contract the cornea surface and lash strip between the lids.
	if (p.z < -.088 && abs(p.y - eye_height) < .013 && abs(abs(p.x)-.033) < .022) {
		float mask = 1. - smoothstep(.006, .013, abs(p.y - eye_height));
		p.y = mix(p.y, eye_height - .002, mask * blink);
		p.z += .001 * blink * mask;
	}
	VERTEX = vec3(dot(a, p), dot(b, p), dot(c, p));
	if (UV.x >= 0. && UV.x < .3333 && UV.y < .5 && rest.y < .9) {
		// The kameez hangs free below the hip. The front lies on the thighs, the back panel trails.
		float hang = (.9 - rest.y) / .4;
		hang *= hang;
		float back = smoothstep(-.05, .12, rest.z);
		float wave = sway.z * sin(TIME * 9. + rest.x * 11. + rest.y * 14.);
		VERTEX += hang * vec3(sway.x + wave * .4, abs(sway.y) * .16 * back, max(sway.y, 0.) * back - .006 * (1. - back) + min(sway.y, 0.) * mix(1., .12, back) + wave * back);
	}
	NORMAL = normalize(vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL)));
	TANGENT = normalize(vec3(dot(a.xyz, TANGENT), dot(b.xyz, TANGENT), dot(c.xyz, TANGENT)));
	BINORMAL = normalize(vec3(dot(a.xyz, BINORMAL), dot(b.xyz, BINORMAL), dot(c.xyz, BINORMAL)));
}

void fragment() {
	// Vertex colours store sRGB cloth and skin swatches. UV bands separate
	// untextured trim, woven fabric and the head on the same skinned surface.
	bool dyed = COLOR.r > .98;
	vec3 swatch = COLOR.rgb * .64;
	vec3 base = dyed ? dye * .485 : swatch;
	ROUGHNESS = .74;
	SPECULAR = .08;
	if (UV.x < -1.5) {
		base = COLOR.rgb * .545;
	} else if (UV.x < 0. && rest.y > 1.414 && abs(rest.x) < .078 && COLOR.r > .49 && COLOR.r < .9 && COLOR.g < .66 && rest.y < 1.515) {
		// Collar and jaw cast short soft shadows on the neck.
		float height = smoothstep(1.441,1.487,rest.y);
		base = COLOR.rgb * mix(.28,.46,height);
		ROUGHNESS = .65;
	} else if (UV.x > 3.5) {
		vec2 cornea = (UV - vec2(4.5,.5) - look) / .161;
		float r = length(cornea);
		float glint = 1. - smoothstep(.09,.20,length(cornea-vec2(-.32,-.34)));
		float meniscus = 1. - smoothstep(.013,.042,abs(UV.y-.607+.94*(UV.x-4.5)*(UV.x-4.5)));
		vec3 brown = mix(vec3(.081,.052,.044),vec3(.17,.109,.068),smoothstep(.41,.72,r));
		brown *= (.93+.07*sin(atan(cornea.y,cornea.x)*47.)) * (1. - .49*smoothstep(.76,1.,r));
		brown = mix(vec3(.018,.013,.012),brown,smoothstep(.32,.41,r));
		base = mix(brown,vec3(.39,.341,.308),smoothstep(.955,1.067,r));
		base *= (.45 + .55 * smoothstep(.421,.598,UV.y)) * (1. - .53 * smoothstep(1.16,2.2,r));
		ROUGHNESS = .18;
		SPECULAR = .33;
		EMISSION += vec3(.72,.68,.66)*glint + vec3(.062,.057,.051)*meniscus;
	} else if (UV.x > 1.5) {
		vec3 tint = COLOR.rgb / vec3(.718,.518,.404);
		vec2 face = UV - vec2(2.,0.);
		vec3 detail = texture(complexion, face).rgb;
		base = texture(portrait, face).rgb * tint * .59;
		float h = rest.y-eye_height;
		float x = abs(rest.x);
		float ear = smoothstep(.072,.087,x) * (1.-smoothstep(.031,.054,abs(h)));
		float nose = (1.-smoothstep(.009,.021,x)) * (1.-smoothstep(.008,.024,abs(h+.035))) * step(rest.z,-.109);
		float lips = (1.-smoothstep(.014,.029,x)) * (1.-smoothstep(.002,.008,abs(h+.074))) * step(rest.z,-.085);
		float skin = smoothstep(.13,.34,base.r);
		vec2 cheek = vec2((x-.044)/.025,(h+.024)/.017);
		float flush = exp(-dot(cheek,cheek)) * smoothstep(.046,.086,-rest.z);
		// The sky is broad in open shade. Preserve the shallow shadows
		// beside the bridge and in the fold below each lower lid.
		vec2 crease = vec2((x-.014)/.005,(h+.025)/.018);
		vec2 lid = vec2((x-.034)/.017,(h+.009)/.004);
		float front = smoothstep(.06,.095,-rest.z);
		base *= 1. - front*(.12*exp(-dot(crease,crease))+.085*exp(-dot(lid,lid)));
		base += vec3(.024,.016,.012)*nose*skin*(1.-smoothstep(.001,.012,x));
		float neck = (1.-smoothstep(1.47,1.508,rest.y))*smoothstep(-.09,-.043,rest.z);
		base = mix(base,COLOR.rgb*.46,neck);
		base *= vec3(1.+.064*flush,1.-.027*flush,1.-.021*flush);
		float scatter = (.9*ear+.5*nose) * (.35+.65*(1.-abs(dot(VIEW,NORMAL))));
		EMISSION += vec3(.085,.025,.013)*scatter + vec3(.018,.008,.005)*skin;
		vec3 pores = texture(weave,face*vec2(9.,8.)).rgb-.5;
		base *= mix(vec3(1.),vec3(1.015,.915,.935),lips);
		base *= 1. + .058*pores.b*skin;
		ROUGHNESS = clamp(detail.b-.07*nose-.14*lips-.045*flush,.37,.91);
		SPECULAR = .16 + .085*skin;
		NORMAL_MAP = vec3(mix(vec2(.5),detail.rg,.72)+.13*pores.xy*skin,1.);
	} else if (UV.x >= 0.) {
		vec3 yarn = texture(weave, UV * vec2(5.,4.)).xyz - .5;
		vec2 wrinkle = texture(folds, UV).rg - .5;
		float cavity = texture(shade, UV).r;
		float wool = step(.5, UV.y);
		if (UV.y < .5) {
			wrinkle *= UV.x < .66667 ? .59 : .76;
		}
		// Felt has a fine, even nap along the rolled brim.
		if (UV.x > .33333 && UV.x < .66667 && UV.y > .5) {
			vec3 felt = texture(weave, UV * vec2(5.,.65)).xyz - .5;
			base *= 1. + felt.b * .18;
			wrinkle *= .48;
			yarn = felt * .64;
		}
		if (UV.x < .33333 && UV.y > .5) {
			// Fine broken twill in the waistcoat, following the warp.
			vec2 grain = texture(weave,UV*vec2(4.,1.5)).rg-.5;
			base *= .95+.25*grain.r+.11*grain.g;
			// A narrow yoke and stitched seam across the back.
			float yoke = smoothstep(1.335,1.339,rest.y-.026*cos(6.283*(UV.x*3.-.035)/.93));
			base *= 1.+.068*yoke*smoothstep(0.,.075,rest.z);
			base *= 1.-.15*(1.-smoothstep(.0,.013,rest.y-.964));
			wrinkle *= 1.19;
		}
		// A woven selvedge and scattered lozenges on the shawl.
		if (UV.x > .66667 && UV.y > .5) {
			float dist = min(UV.x - .67833, .98833 - UV.x);
			float edge = 1. - smoothstep(.0006,.0016,abs(dist-.0075));
			vec2 cell = abs(fract(UV * vec2(92.,51.)) - .5);
			float stitch = 1.-smoothstep(.04,.1,abs(cell.x + cell.y - .31));
			base = mix(base,vec3(.73,.55,.32),.62*edge+.38*stitch*(1.-smoothstep(.017,.022,dist)));
		}
		base *= (.37 + .63 * cavity) * (1. + yarn.b * (.19 + .29 * wool));
		NORMAL_MAP = vec3(.5 + wrinkle * mix(.37,.52,wool) + yarn.xy * (.21 + .16 * wool), 1.);
		ROUGHNESS = .91;
	}
	ALBEDO = base;
	EMISSION += ALBEDO * headlights(VERTEX, NORMAL, VIEW_MATRIX);
}
