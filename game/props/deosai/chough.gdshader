shader_type spatial;
render_mode cull_disabled, unshaded;
void vertex() {
	float phi = INSTANCE_CUSTOM.x+TIME*.164;
	float beat = sin(TIME*8.+phi)*smoothstep(.44,.92,sin(phi*4.7));
	float bank = VERTEX.x*.18;
	VERTEX.y += abs(VERTEX.x)*(.23+.47*beat) + bank;
	vec2 ray = vec2(cos(phi),sin(phi));
	VERTEX.xz = ray*(VERTEX.x+45.)+vec2(-ray.y,ray.x)*VERTEX.z;
	VERTEX.y += 4.*sin(phi*1.7);
}
void fragment() { ALBEDO = vec3(.042,.052,.067); }
