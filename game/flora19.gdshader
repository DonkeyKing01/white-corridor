shader_type spatial;
render_mode cull_disabled;

// UV2.x selects wood, broadleaf, pinnae, banana, earth, herb, palm bark.
// UV2.y is the flexibility of each vertex from rigid stem to new growth.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D leaves : repeat_disable, filter_linear_mipmap;
uniform sampler2D frond : repeat_disable, filter_linear_mipmap;
varying vec3 p;
varying float height;
varying flat float type_id;
varying flat vec3 tint;

void vertex() {
    type_id = UV2.x;
    height = VERTEX.y;
    p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    float v = fract(dot(MODEL_MATRIX[3].xz, vec2(.1927, .2479)));
    tint = mix(vec3(.71, .79, .9), vec3(1.37, 1.13, .81), v);
    if (UV2.y > 0.) {
        float breeze = sin(dot(p.xz, vec2(.24, .39)) + TIME * 1.24)
            + .46 * sin(p.x * .7 - p.y * .85 + TIME * 2.68);
        VERTEX += UV2.y * breeze * vec3(.021, .029, .011);
    }
}

void fragment() {
    vec3 col = COLOR.rgb;
    if (!FRONT_FACING && type_id != 1.) NORMAL = -NORMAL;
    vec3 up = VIEW_MATRIX[1].xyz;
    float leaf = 0.;
    if (type_id == 1. || type_id == 2.) {
        vec3 card;
        if (type_id == 1.) {
            card = texture(leaves, UV, -.43).rgb;
        } else {
            card = texture(frond, UV, -.47).rgb;
        }
        if (card.r < .30) discard;
        float ambient = texture(grain, p.xz * .087 + p.y * .062).r;
        col *= tint * (.38 + 1.03 * card.g) * (.64 + .75 * ambient);
        col = mix(col, vec3(.094, .061, .024) * tint, card.b);
        leaf = type_id == 1. ? .49 : .32;
    } else if (type_id == 3.) {
        // A split edge and alternating light and dark on a banana blade.
        float n = texture(grain, p.xz * .36 + p.y * .26).r;
        float ribs = UV.x - .057 * UV.y;
        float tear = fract(6. * ribs);
        if (tear < (.043 + .078 * n) * (UV.y - .14)) discard;
        col *= tint * (.52 + .85 * n + .115 * sin(ribs * 293.));
        col = mix(col, vec3(.29, .36, .045), 1. - smoothstep(.012, .061, UV.y));
        leaf = .23;
    } else if (type_id == 5.) {
        col *= tint;
        leaf = .43;
    } else if (type_id == 4.) {
        vec2 s = p.xz * vec2(.55, .63) + p.y * vec2(.28, .66);
        float n = texture(grain,s).r;
        float layer = texture(grain,vec2(s.x * .26, p.y * .57)).r;
        float strata = fract(.12 * p.x + .063 * p.z + 3.8 * p.y + .11 * n);
        col *= .69 + .37 * smoothstep(.0, .21, strata);
        col *= (.26 + n + layer * .62) * smoothstep(-.57, .34, height);
    } else {
        vec2 s = vec2(p.x + .83 * p.z, p.y);
        float n = texture(grain, s * vec2(1.43, .286)).r;
        float m = texture(grain, s * .61).r;
        if (type_id == 6.) {
            float ring = fract(p.y * 5.58 + .35 * m + s.x * .27);
            n *= .62 + .7 * smoothstep(.04,.22,ring);
        }
        col *= .18 + n * .96 + m * .64;
    }
    // Thin leaves self-shadow across both sides. Sample the light on the convex side of each crown.
    if (type_id == 1.) LIGHT_VERTEX += up * .135;
    NORMAL = normalize(mix(NORMAL, up, leaf));
    ALBEDO = col;
    ROUGHNESS = .92;
    SPECULAR = .13;
    BACKLIGHT = leaf * col * .52;
}
