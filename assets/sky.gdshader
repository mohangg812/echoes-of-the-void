shader_type sky;
uniform vec3 top : source_color;
uniform vec3 middle : source_color;
uniform vec3 horizon : source_color;
uniform vec3 sunpos;
uniform float daylight;
uniform float gold;
float hash(vec2 p){
    vec3 z=fract(p.xyx*.1031); z+=dot(z,z.zyx+33.33);
    return fract((z.x+z.y)*z.z);
}
void sky(){
    vec3 dir=normalize(EYEDIR);
    float a=max(dir.y,0.);
    vec3 c=mix(horizon,middle,smoothstep(-.095,.26,a));
    c=mix(c,top,smoothstep(.12,.79,a));
    float s=distance(dir,normalize(sunpos));
    c+=vec3(.91,.34,.12)*gold*exp(-s*4.);
    float disk=smoothstep(-.04,.04,sunpos.y)*(1.-smoothstep(.035+gold*.018,.039+gold*.018,s));
    c+=mix(vec3(2.4,2.1,1.8),vec3(2.5,1.45,.52),gold)*disk;
    c+=gold*vec3(.74,.16,.047)*exp(-s*9.);
    float m=distance(dir,normalize(vec3(.59,.31,-.72)));
    c+=vec3(.55,.65,.95)*(.24*exp(-m*12.)+1.6*smoothstep(.034,.032,m))*(1.-daylight);
    vec2 grid=vec2(atan(dir.x,dir.z)*110.,dir.y*216.);
    c+=smoothstep(.975,.998,hash(floor(grid)))*smoothstep(.185,.015,length(fract(grid)-.5))*smoothstep(.1,.4,a)*(1.-daylight);
    COLOR=c;
}
