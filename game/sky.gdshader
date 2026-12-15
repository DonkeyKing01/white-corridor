shader_type sky;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 sun=vec3(-.42,.32,-.85);
uniform float dusk=0.;
float n(vec2 p){return texture(grain,p).r;}
void sky(){
    vec3 dir=EYEDIR;
    float elev=clamp(dir.y,0.,1.);
    float angle=clamp(dot(dir,sun),0.,1.);
    vec3 color=mix(vec3(.74,.81,.86),vec3(.095,.187,.30),pow(elev,.65));
    vec2 v=dir.xz/(.04+abs(dir.y))*.048+vec2(.08,.35);
    float clouds=n(v)*.62+n(v*2.7)*.26+n(v*6.)*.12;
    float c=smoothstep(.39,.63,clouds)*smoothstep(.015,.2,elev);
    vec3 bank=mix(vec3(.69,.705,.73),vec3(.205,.255,.31),smoothstep(.37,.70,clouds));
    color=mix(color,bank,c*.82);
    color+=vec3(.63,.30,.093)*pow(angle,6.);
    color+=vec3(1.37,.68,.24)*pow(angle,60.)*(1.-c*.46);
    color+=vec3(4.9,2.6,1.2)*pow(angle,680.);
    color+=vec3(11.,8.,5.)*smoothstep(.99978,.99991,angle);
    vec3 twilight=mix(vec3(.96,.51,.34),vec3(.083,.156,.366),smoothstep(.0,.23,elev));
    twilight=mix(twilight,bank*vec3(.37,.48,.72),c*.81);
    COLOR=mix(color,twilight,dusk);
}
