shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;
uniform bool tower = false;
uniform float daylight = 0.6;
uniform vec3 horizon : source_color;
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
    vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
    float graze = pow(1.-clamp(abs(dot(n, VIEW)), 0.0, 1.0),2.1);
    vec3 ray = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,n),0.)).xyz;
    float t = smoothstep(-0.2,0.42,ray.y);
    float band = smoothstep(0.74,0.92,sin((ray.y+ray.x*.28+ray.z*.09)*19.0));
    vec3 reflection = mix(vec3(.067,.098,.156),horizon,t)*(.28+.56*daylight);
    ALBEDO = COLOR.rgb*.69+vec3(.034,.06,.12);
    METALLIC=.28;
    ROUGHNESS = .18;
    EMISSION = reflection*(.33+.54*graze)+vec3(.06,.085,.12)*band*(.43+.4*daylight);
    ALPHA = .391 + graze*.31 + band*.049;
    if (tower) {
        ALBEDO=vec3(.014,.092,.203);
        EMISSION = vec3(.021,.071,.135)*(.68+.74*daylight)+reflection*.063+vec3(.01,.051,.09)*band;
        ALPHA=.61+graze*.27+band*.061;
        ROUGHNESS=.18;
    }
}
