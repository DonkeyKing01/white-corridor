shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    float n=texture(grain,p.xz*.41+p.y*.2).r;
    ALBEDO=COLOR.rgb*(.56+.78*n);
    ROUGHNESS=.96;
    SPECULAR=.14;
    if(!FRONT_FACING) NORMAL=-NORMAL;
}
