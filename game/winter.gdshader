shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 pos;
varying vec3 geom_normal;
void vertex(){
    pos=VERTEX;
    geom_normal=NORMAL;
}
float n(vec2 p){return texture(grain,p).r;}
float band(float p,float s,float w){return 1.-smoothstep(s,s+w,abs(p));}
void fragment(){
    vec2 p=pos.xz;
    float broad=n(p*.011);
    float clump=n(p*.074);
    float grit=n(p*.39);
    float fine=n(p*2.4);
    float ridge=clump*.52+grit*.3+fine*.18;
    float meander=3.8*sin(pos.z*.024)-2.1*cos(pos.z*.044);
    float lane=abs(pos.x-meander+.18*(clump-.5));
    float side=abs(pos.z+47.-pos.x*.074);
    float fork=abs(pos.z-55.+pos.x*.24);
    float d=min(lane,min(side*1.22,fork*1.35));
    float edge=d+(ridge-.5)*3.6;
    float path=1.-smoothstep(2.6,4.4,edge);
    float wheel=band(abs(d-1.42)-.08,.34,.22)+.63*band(d-2.45,.22,.16);
    float tracks=band(d-1.42,.36,.1)*smoothstep(.3,.63,fract((lane<min(side*1.22,fork*1.35)?pos.z:pos.x)*3.1+grit*.4));
    float rough=clamp((ridge-.48)*1.9+(broad-.48)*.75,0.,1.);
    float mud=clamp(path*(.56+wheel*.52+rough)-(ridge-.42)*1.2,0.,1.);
    float worn=smoothstep(.57,.72,broad*.57+clump*.29+grit*.14);
    vec3 snow=mix(vec3(.47,.57,.68),vec3(.85,.88,.87),clamp(ridge*.84+broad*.25,0.,1.));
    vec3 dirt=mix(vec3(.053,.039,.033),vec3(.24,.18,.124),ridge);
    vec3 col=mix(snow,dirt,worn*.77);
    col=mix(col,dirt*(1.-.47*wheel),smoothstep(.14,.93,mud)*max(path,worn));
    col=mix(col,col*.55,tracks);
    col*=.84+.26*fine+.10*(grit-.5);
    float bump=(ridge*.28+grit*.09+fine*.035-.094*tracks-.06*wheel)*(.6+path);
    vec3 a=dFdx(pos), b=dFdy(pos);
    vec3 x=cross(b,geom_normal), y=cross(geom_normal,a);
    float det=dot(a,x);
    vec3 offset=sign(det)*(dFdx(bump)*x+dFdy(bump)*y);
    vec3 nn=normalize(abs(det)*geom_normal-offset*.43);
    NORMAL=normalize(mat3(VIEW_MATRIX)*nn);
    ALBEDO=col;
    ROUGHNESS=mix(.84,.53,mud);
    SPECULAR=.32;
}
