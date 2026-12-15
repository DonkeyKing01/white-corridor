shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D sprig : repeat_disable, filter_linear_mipmap;
uniform sampler2D twig : repeat_disable, filter_linear_mipmap;
uniform sampler2D silhouette : repeat_disable, filter_linear_mipmap;
varying vec3 p;
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(abs(COLOR.a-.052)<.01) {
        float gust=.033*sin(p.z*.58+TIME*1.54)+.018*sin(p.x*.71+TIME*2.51);
        VERTEX.y+=gust*COLOR.x*COLOR.x;
    }
}
void fragment(){
    vec3 f=COLOR.rgb;
    if(!FRONT_FACING) NORMAL=-NORMAL;
    if(abs(COLOR.a-.052)<.01) {
        vec3 branch=texture(sprig,COLOR.xy,-.4).rgb;
        if(branch.r < .32) discard;
        float speckle=texture(grain,p.xz*.71+p.y*.34).r;
        float snow=smoothstep(.38,.68,branch.b*.82+speckle*.42+.42*COLOR.b-.265);
        float tone=.47+.95*COLOR.b;
        vec3 fir=vec3(.017,.049,.033)*(.38+branch.g);
        vec3 cap=vec3(.47,.555,.614)*(.53+.51*branch.g);
        f=mix(fir,cap,snow)*tone*(.62+speckle*.69);
        vec3 sky=VIEW_MATRIX[1].xyz;
        NORMAL=normalize(mix(NORMAL,sky,.22+.40*snow));
    } else if(abs(COLOR.a-.204)<.008) {
        vec3 mask=texture(silhouette,COLOR.xy,-.35).rgb;
        if(mask.r<.29) discard;
        f=mix(vec3(.018,.045,.037),vec3(.38,.46,.54),mask.b)*(.5+mask.g);
        NORMAL=normalize(mix(NORMAL,VIEW_MATRIX[1].xyz,.6));
    } else if(abs(COLOR.a-.088)<.008) {
        float a=texture(twig,COLOR.xy,-.6).r;
        if(a<.245) discard;
        f=vec3(.036,.029,.024);
    } else if(abs(COLOR.a-.136)<.008) {
        vec2 uv=vec2(.69*p.x+.7*p.z,p.y*.15);
        float rough=texture(grain,uv*2.3).r;
        float coarse=texture(grain,p.xz*.43+p.y*.2).r;
        float slope=dot(NORMAL,VIEW_MATRIX[1].xyz);
        float cap=smoothstep(.37,.74,slope+coarse*.5+rough*.35-.45);
        f=mix(f*(.36+rough+coarse*.36),vec3(.44,.50,.57)*(.36+coarse),cap);
    } else {
        float n=texture(grain,p.xz*.41+p.y*.2).r;
        f*=.56+.78*n;
    }
    ALBEDO=f;
    ROUGHNESS=.96;
    SPECULAR=.14;
}

