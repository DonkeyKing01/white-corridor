shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D route : repeat_disable, filter_linear;
uniform vec2 route_size;
varying vec3 pos;
varying float bank;
varying vec3 geom_normal;
void vertex(){
    pos=VERTEX;
    float x=VERTEX.x-38.;
    bank=VERTEX.z+27.-15.*sin(x*.013)-4.*sin(x*.035);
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
    vec2 uv=p/route_size+.5;
    vec4 data=texture(route,uv);
    float border=max(abs(uv.x-.5),abs(uv.y-.5));
    float d=data.r*20.+.19*(clump-.5)+smoothstep(.472,.50,border)*7.;
    float edge=d+(ridge-.5)*3.85;
    float path=1.-smoothstep(3.25,5.4,edge-data.a*1.3);
    float wheel=band(d-1.41,.425,.26)+.52*band(d-2.79,.29,.22);
    vec2 orientation=data.gb*2.-1.;
    float phase=dot(p,orientation)*3.15+grit*.39;
    float tracks=band(d-1.41,.35,.13)*smoothstep(.33,.66,fract(phase));
    float churn=1.-data.a*(.86+.13*clump);
    wheel*=churn;
    tracks*=churn;
    float rough=clamp((ridge-.48)*1.9+(broad-.48)*.75,0.,1.);
    float mud=clamp(path*(.56+.18*data.a+wheel*.52+rough)-(ridge-.42)*1.2,0.,1.);
    float worn=smoothstep(.57,.72,broad*.57+clump*.29+grit*.14);
    vec3 snow=mix(vec3(.47,.57,.68),vec3(.85,.88,.87),clamp(ridge*.84+broad*.25,0.,1.));
    vec3 dirt=mix(vec3(.053,.039,.033),vec3(.24,.18,.124),ridge);
    vec3 col=mix(snow,dirt,worn*.77);
    col=mix(col,dirt*(1.-.47*wheel),smoothstep(.14,.93,mud)*max(path,worn));
    col=mix(col,col*.55,tracks);
    col*=.84+.26*fine+.10*(grit-.5);
    float water=(1.-smoothstep(13.,20.,abs(bank)+(clump-.48)*8.))*(1.-smoothstep(-2.37,-1.37,pos.y));
    float deck=(1.-smoothstep(9.65,9.8,abs(p.x-38.)))*(1.-smoothstep(24.,24.12,abs(p.y+27.)));
    float ice=water*(1.-deck)*(1.-.85*smoothstep(.48,.67,ridge*.72+broad*.28));
    vec3 frozen=mix(vec3(.055,.139,.21),vec3(.23,.367,.458),ridge);
    col=mix(col,frozen,ice);
    // Thin parallel edges at joints in the planked road crossing.
    float planks=abs(fract((p.y+27.)*2.5)-.5);
    float joints=smoothstep(.417,.49,planks)*(1.-smoothstep(32.,95.,-VERTEX.z));
    vec3 timber=mix(vec3(.132,.086,.057),vec3(.41,.39,.35),ridge);
    timber*=1.-.52*joints-.38*wheel;
    col=mix(col,mix(timber,snow,smoothstep(.44,.65,clump)*(1.-.78*path)),deck);
    float bump=(ridge*.28+grit*.09+fine*.035-.094*tracks-.06*wheel)*(.6+path);
    vec3 a=dFdx(pos), b=dFdy(pos);
    vec3 x=cross(b,geom_normal), y=cross(geom_normal,a);
    float det=dot(a,x);
    vec3 offset=sign(det)*(dFdx(bump)*x+dFdy(bump)*y);
    vec3 nn=normalize(abs(det)*geom_normal-offset*mix(.39,.057,max(ice,deck)));
    NORMAL=normalize(mat3(VIEW_MATRIX)*nn);
    ALBEDO=col;
    ROUGHNESS=mix(mix(.84,.53,mud),.25,ice);
    SPECULAR=.32;
}

