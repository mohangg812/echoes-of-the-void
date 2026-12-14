shader_type canvas_item;
void fragment() {
    vec4 c = texture(TEXTURE, UV);
    c.a *= smoothstep(0.0,0.22,UV.x) * (1.0-smoothstep(0.92,1.0,UV.x));
    COLOR = c;
}
