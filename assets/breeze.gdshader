shader_type spatial;
render_mode cull_disabled;
uniform float wind=.25;
uniform int mode=0;
void vertex(){
    vec3 loc=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(mode==0){
        float sway=sin(TIME*1.59+loc.x*.92+.51*loc.z)+.49*cos(TIME*2.08+loc.z);
        VERTEX.x+=sway*wind*.112;
        VERTEX.z+=.021*wind*cos(TIME*1.708+loc.y*.65);
    }else if(mode==1 && loc.y>32.2 && distance(loc.xz,vec2(-103.,4.))<14.) {
        float a=smoothstep(32.,43.,loc.y);
        VERTEX.x+=a*3.1*sin(TIME*.42+VERTEX.y*.4);
        VERTEX.y+=a*2.7*sin(TIME*.74+VERTEX.x*.3);
    }else if(mode==2){
        VERTEX.y+=sin(TIME*1.6+loc.x*.89)*.19+cos(TIME+loc.z*.7)*.14;
    }
}
void fragment(){
    ALBEDO=COLOR.rgb;
    ROUGHNESS=.85;
    if(mode==2){
        ALBEDO=vec3(.93,.14,.012);
        EMISSION=COLOR.rgb*(2.+.82*sin(TIME*2.1+VERTEX.x));
    }
}
