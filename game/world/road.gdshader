shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "res://world/lamps.gdshaderinc"
#include "res://world/scan.gdshaderinc"
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
varying vec4 info;
varying vec3 wp;
void vertex() {
	info = CUSTOM0;
	wp = VERTEX;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += min(0.000012 * POSITION.w, .001);
}

float band(float x, float radius, float aa) {
	return 1.0 - smoothstep(radius-aa, radius+aa, abs(x));
}

vec3 pavers(vec2 p, float aa) {
	vec2 row = p / vec2(.235, .125);
	row.x += mod(floor(row.y), 2.0) * .5;
	vec2 seam = abs(fract(row)-.5) * vec2(.235, .125);
	float joint = min(.1175-seam.x,.0625-seam.y);
	float course = mod(floor(row.y), 9.0);
	float brick = fract(dot(floor(row), vec2(.38197, .72361)));
	vec3 tint = mix(vec3(.327,.295,.254), vec3(.299,.207,.154), 1.0-step(2.0,course));
	return mix(vec3(.309,.266,.222), tint * (.86+.23*brick) *
			mix(.67,1.0,smoothstep(.001,.008+aa,joint)),1.0-smoothstep(.006,.052,aa));
}
void fragment() {
	float kind = floor(info.r * 255.0 / 60.0 + 0.5);
	float hw = info.g * 255.0 / 8.0;
	float style = round(info.a*255.0);
	float across = abs(UV.x);
	float inset = hw-across;
	float aa = clamp(fwidth(UV.x)*.55,.001,.18);
	float along = UV.y;
	vec4 coarse = texture(detail_tex,wp.xz/47.0);
	vec4 grit = texture(detail_tex,wp.xz/3.6);
	vec3 b;
	vec3 c;
	if (style < 140.0 || style == 190.0 || kind > 3.5) {
		b = bump(wp.xz/2.4,7);
		b.xy *= .23;
		c = vec3(.335,.318,.279);
		if (style == 90.0 || style == 190.0) {
			c = pavers(UV + .009*(grit.rg-.5), aa);
			if (style == 90.) {
				float margin = min(across-.02,1.095-across);
				float soil = 1.-smoothstep(-.04,.21,margin+(grit.r-.5)*.30);
				c = mix(c,vec3(.286,.235,.176)*ratio(wp.xz/1.7,5),.66*soil);
			}
		} else if (style == 115.0) {
			float turn = mod(floor(along/1.2),2.0);
			c = mix(vec3(.086,.085,.079),vec3(.49,.33,.089),turn);
			float wear = smoothstep(.54,.82,grit.g+.19*coarse.r);
			c = mix(c,vec3(.281,.242,.196),.14+.72*wear);
			c *= (.64+.36*smoothstep(.02,.16,across)) * (1.-.33*band(fract(along/.6)-.5,.014,aa));
		} else if (style == 130.) {
			// A shallow dirt-filled channel against the raised lip.
			float silt = smoothstep(.08,.30,across+.12*(grit.r-.5));
			c = mix(vec3(.195,.174,.147),vec3(.24,.20,.146)*ratio(wp.xz/1.6,5),silt);
			c *= 1.-.43*smoothstep(.22,.33,across);
			float cover = band(mod(along,13.)-6.,.39,aa)*band(across-.177,.122,aa);
			float slot = band(fract(along*16.)-.5,.20,min(.24,aa*16.))*band(across-.177,.095,aa);
			c = mix(c,vec3(.13,.119,.099)*(1.-.78*slot),cover);
		}
		c *= mix(vec3(.97),ratio(wp.xz/2.4,7),.34);
	} else if (kind == 1.0 || style == 150.0) {
		b = bump(wp.xz/2.3,5);
		float rut = band(across-min(.83,hw*.56)+(coarse.r-.5)*.19,.15,.095);
		c = vec3(.315,.26,.194) * ratio(wp.xz/2.3,5) * (.82+.35*coarse.r);
		c *= 1.0-.235*rut;
		if (style == 150.0) c *= vec3(.85,.87,.92);
	} else {
		// Keep just the aggregate from the scan, sampling two different
		// bearings. Fade its normal and AO before cracks read as a grid.
		vec2 uv = wp.xz / 2.15;
		vec2 turn = mat2(vec2(.8,.6),vec2(-.6,.8))*uv*.79;
		float close = 1. - smoothstep(3.,13.,length(VERTEX));
		float stones = 1.;
		b = vec3(0.,0.,1.);
		if (close > .001) {
			float grain = dot(ratio(uv,12)+ratio(turn,12),vec3(1./6.));
			stones += close * clamp(grain - 1.,-.16,.22) * .57;
			b.xy = bump(turn,12).xy * .095 * close;
		}
		float wander = (coarse.r-.5)*.53 + (coarse.g-.5)*.19;
		float wheel = 1.-smoothstep(.06,.48,abs(abs(across-hw*.50+wander)-.765));
		float dust = smoothstep(.45,.84,coarse.r+.12*grit.g);
		float verge = 1.-smoothstep(.0,.42+.66*coarse.b,inset+.23*(grit.g-.5));
		c = vec3(.188,.195,.202)*stones*(.85+.13*grit.g+.115*coarse.g+.083*coarse.b);
		c *= 1. - .068*wheel - .032*band(UV.x,.018,aa);
		// Repairs follow a single wheel line, broken up by torn edges.
		float section = floor(along/39.);
		float pick = fract(section*.618+hw*.837);
		vec2 cut = vec2(UV.x - (pick-.5)*hw*1.32, mod(along,39.)-8.-pick*23.);
		vec2 half_size = vec2(.38+.36*pick, .68+pick*1.18);
		vec2 excess = abs(cut)-half_size;
		float seam = max(excess.x,excess.y) + (grit.g-.5)*.18 + (grit.r-.5)*.08;
		c *= 1.-.16*(1.-smoothstep(-aa,aa,seam))-.12*band(seam,.012,aa);
		c = mix(c,vec3(.316,.273,.216)*stones, (.16*dust+.59*verge)*(1.-.57*wheel));
		if (kind == 2.0 && style == 255.0) {
			float dash = band(mod(along,8.0)-4.0,1.43,.06)*band(across,.068,aa);
			float edge = band(inset-.32,.058,aa);
			float paint = smoothstep(.27,.60,grit.g+.15*coarse.g);
			c = mix(c,vec3(.55,.525,.454),max(dash,edge)*paint*(.69-.30*verge));
		}
		if (kind == 0.0) c = mix(c, vec3(.55),step(across,.45)*step(fract(along/60.0),.5)*step(20.,hw));
		if (kind == 2.0 && info.b < .5) {
			// Access covers in the gutter lane, recessed grate and cast rim.
			vec2 p = vec2(UV.x+hw-.84,mod(along+12.,64.)-32.);
			float d = length(p);
			float steel = .107+.062*step(.53,fract((p.x+p.y)*21.))+.11*band(d-.282,.014,aa);
			c = mix(c,vec3(steel),1.0-smoothstep(.308-aa,.308+aa,d));
		}
	}
	ALBEDO = clamp(c, .015, .74);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(b.x*.65,1.,-b.y*.65)),0.)).xyz);
	AO = b.z;
	EMISSION += ALBEDO * headlights(VERTEX, NORMAL, VIEW_MATRIX);
}
