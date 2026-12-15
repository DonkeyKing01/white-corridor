shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform int sails_from = -1;
varying vec3 local;
void vertex() {
    local = VERTEX;
    if (sails_from >= 0 && VERTEX_ID >= sails_from) {
        // Spin the four sails as a single rigid rotor about the shaft.
        float a = TIME * .131;
        mat2 r = mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a)));
        vec2 hub = vec2(0.,14.62);
        VERTEX.xy = hub + r * (VERTEX.xy - hub);
        NORMAL.xy = r * NORMAL.xy;
    }
}
void fragment() {
    if (!FRONT_FACING) NORMAL = -NORMAL;
    vec2 uv = vec2(local.x + local.z, local.y);
    float age = texture(grain,uv * vec2(.64,.15)).r;
    float grit = texture(grain,uv * 1.72).r;
    vec3 albedo = COLOR.rgb * (.38 + .66 * age + .56 * grit);
    float foot = 1. - smoothstep(.25,1.33,local.y+age*.52);
    float frost = smoothstep(.63,.83,age*.64+grit*.36);
    albedo = mix(albedo,vec3(.41,.49,.56),foot*(.28+frost*.66));
    ALBEDO = albedo;
    ROUGHNESS = .91;
    SPECULAR = .17;
}
