shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Lit lamp: a hot core and a soft halo that turn off when seen from the side.
varying float power;
void vertex(){
	vec3 at = (MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	vec3 ray = CAMERA_POSITION_WORLD-at;
	float far = length(ray);
	vec3 ahead = normalize(mat3(MODEL_MATRIX)*vec3(0.,0.,-1.));
	float face = dot(ray/far,ahead);
	power = smoothstep(.02,.75,face);
	float size = length(MODEL_MATRIX[0].xyz)*(1.+smoothstep(12.,90.,far)*2.4);
	at += ray/far*.06;
	vec3 wp = at+(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y)*size;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(wp,1.);
}
void fragment(){
	float r = length(UV*2.-1.);
	float core = 1.-smoothstep(.038,.196,r);
	float halo = pow(max(0.,1.-r),3.1);
	// Added light: distance haze would add its own colour over the whole square.
	ALBEDO = (vec3(1.,.89,.69)*core*.79+vec3(1.,.69,.35)*halo*.54)*power;
}
