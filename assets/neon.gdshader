shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float gain=3.0;
void fragment() {
    ALBEDO=COLOR.rgb*gain;
}
