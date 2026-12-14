shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 sky : source_color;
uniform vec2 solar=vec2(-.76,.64);
uniform float day=1.0;
uniform float gold=0.0;
uniform float wind=.15;
uniform bool foam=false;
varying vec3 w;
float hash(vec2 p) {
    vec3 v = fract(vec3(p.xyx)*.1031);
    v += dot(v,v.yzx+33.33);
    return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void vertex() {
    w=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;
    float wave=sin(w.x*.28+w.z*.355+TIME*1.35)*.073+sin(w.z*.61-w.x*.143+TIME*1.81)*.042;
    VERTEX.y+=wave*(1.+wind);
    if(foam) VERTEX.y+=.078;
    w.y=VERTEX.y;
}
void fragment(){
    vec3 v=normalize(CAMERA_POSITION_WORLD-w);
    vec2 p=w.xz;
    float t=TIME;
    float w0=noise2(p*vec2(.33,1.9)+vec2(t*.17,-t*.44));
    float w1=noise2(p*vec2(.66,3.8)+vec2(-t*.23,t*.77)+vec2(w0,.0));
    float q=mix(.34*w0+.66*w1,.62*w0+.19*w1+.095,smoothstep(36.,175.,distance(w,CAMERA_POSITION_WORLD)));
    float glint=smoothstep(.71,.91,q);
    float shore=clamp(sin(p.x*.081)*cos(p.y*.144),0.,1.);
    float sun=pow(max(0.,dot(normalize(v.xz), normalize(solar))),48.);
    vec3 water=mix(vec3(.009,.058,.17),vec3(.017,.31,.4),shore*.62+q*.5)*(.24+.78*day);
    water+=vec3(.17,.33,.41)*glint*(.32+.54*day);
    water+=vec3(1.,.51,.21)*gold*sun*(.04+glint*3.1+q*.28);
    float d=distance(w,CAMERA_POSITION_WORLD);
    water=mix(water,sky*vec3(.75,.82,1.),smoothstep(220.,640.,d));
    if(foam){
        float f=noise2(p*vec2(1.7,1.3)+TIME*.45);
        if(f<.51+sin(TIME*1.62+p.y+p.x*.57)*.117) discard;
        water=mix(water,vec3(.69,.94,1.)*(.44+.56*day),.7);
    }
    ALBEDO=water;
}
