shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform int kind;
varying float fade;
varying vec3 dye;

void vertex(){
    vec3 root = MODEL_MATRIX[3].xyz;
    float d = distance(root, CAMERA_POSITION_WORLD);
    float far_edge = kind == 2 ? 30.0 : 45.0;
    fade = 1.0 - smoothstep(far_edge*.67, far_edge, d);
    if (fade <= .001) {
        VERTEX = vec3(0.);
    }
    float seed = fract(root.x*3.751 + root.z*11.427);
    vec2 offset = vec2(0.);
    if (kind == 1) offset = seed < .48 ? vec2(.5,0.) : vec2(0.,.5);
    if (kind == 2) offset = vec2(.5);
    UV = offset + .008 + UV * .484;
    dye = mix(vec3(.37,.86,.32), vec3(.93,1.12,.59),seed);
    if (kind == 1) dye *= vec3(.97,1.21,1.02);
    if (kind == 2) dye *= vec3(.72,.63,.67);
    if (kind < 2) {
        dye *= mix(.36,1.0,smoothstep(0.,.27,VERTEX.y));
        VERTEX.y *= mix(.72,1.15,seed);
        VERTEX.x += sin(root.z + TIME*1.8 + root.x*.37) * VERTEX.y * .043;
    }
}

void fragment(){
    vec4 tex = texture(atlas, UV);
    vec3 leaf = tex.rgb*mix(dye,vec3(1.),smoothstep(.12,.40,tex.r-tex.g));
    ALBEDO = mix(leaf,vec3(dot(leaf,vec3(.3,.55,.15)))*vec3(1.,.93,.76),.36);
    // Ordered coverage loss keeps individual blades opaque as they disappear.
    float threshold = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(.06711,.00584))));
    ALPHA = tex.a * step(threshold,fade);
    ALPHA_SCISSOR_THRESHOLD = .34;
    SPECULAR = .06;
    ROUGHNESS = .95;
}
