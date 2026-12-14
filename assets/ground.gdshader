shader_type spatial;
render_mode cull_disabled;
uniform bool street=false;
uniform float wet=0.;
varying vec3 world;
float grain(vec2 p) {
    vec3 u=fract(vec3(p.xyx)*.1031);
    u+=dot(u,u.zyx+33.33);
    return fract((u.x+u.y)*u.z);
}
void vertex() {world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec2 p=world.xz;
    float dust=grain(floor(p*96.))-.5;
    float patch=sin(p.x*1.6+cos(p.y*1.3))*sin(p.y*2.7+cos(p.x));
    float luma=.9+.07*patch+.21*dust;
    if(street){
        ALBEDO=vec3(.047,.046,.071)*luma;
        METALLIC=.31;
        SPECULAR=mix(.72,.34,smoothstep(.15,3.8,world.y));
        float puddle=wet*smoothstep(-.7,.6,patch);
        ROUGHNESS=mix(.235+.069*patch+.075*dust+smoothstep(.15,3.8,world.y)*.265,.051,puddle);
        METALLIC+=puddle*.36;
        ALBEDO*=1.-puddle*.3;
    }else{
        vec2 st=p*1.01;
        st.x+=floor(st.y)*.5;
        vec2 border=abs(fract(st)-.5);
        float edge=smoothstep(.486,.499,max(border.x,border.y));
        ALBEDO=COLOR.rgb*(luma-.35*edge+.137*(grain(floor(st))-.5));
        ROUGHNESS=.52+.09*patch;
        SPECULAR=.49;
    }
}
