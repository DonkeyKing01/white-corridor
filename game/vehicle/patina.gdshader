shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform bool winter_coat;
uniform int region=0;
uniform int style;
uniform int section=0;
uniform vec2 insignia;
uniform int paint_id = 0;
uniform float base_tone = .402;
uniform bool field_wash;
uniform bool charred;
uniform float variation;
uniform vec2 unit_digits;
uniform vec2 travel;
uniform vec2 lean;
uniform vec3 offset;
// Scope overlay is mixed into the opaque, depth-tested material. This keeps
// the original grain and silhouettes and cannot draw through other objects.
uniform vec4 scope_scores = vec4(0.0);
uniform vec3 scope_local = vec3(0.0);
uniform int scar_count = 0;
uniform vec4 scar_centers[4]; // local point and inverse radius
uniform vec4 scar_axes[4]; // local outward axis and visual grade

varying vec3 metal_position;
varying vec3 metal_normal;
varying vec3 panel_position;

// UV2.x is a wheel radius or 1 for a link. The latter carries the vector
// to its successor, so all links slide together with no per-frame remeshing.
void vertex() {
    metal_position = VERTEX + offset;
    if (UV2.x > 0.0) {
        float distance_m = VERTEX.x < 0.0 ? travel.x : travel.y;
        if (UV2.x > 0.8) {
            VERTEX.yz += UV * fract(distance_m * UV2.y);
        } else {
            float spin = -distance_m / UV2.x;
            mat2 r = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
            VERTEX.yz = r * (VERTEX.yz - UV) + UV;
            NORMAL.yz = r * NORMAL.yz;
        }
    }
    float selected_digit = UV2.x < -1.5 ? unit_digits.x : unit_digits.y;
    if (UV2.x < -.5 && abs(selected_digit - UV2.y) > .5) {
        VERTEX = vec3(0.0);
    }
    // Project onto moving wheel geometry while keeping the aged base paint
    // in the baked mesh's rest coordinates.
    panel_position = VERTEX;
    // Flexible whip on the turret. Its tip responds to turns and acceleration.
    if (metal_position.y > 2.64 && (style <= 1 || style == 18)) {
        float q = max(0.0, metal_position.y - 2.64);
        vec2 wind = vec2(.013*sin(TIME*3.8), .015*sin(TIME*2.1));
        VERTEX.xz += q*q*(lean + wind);
    }
    if (charred) {
        vec3 p = metal_position;
        float bend = max(abs(p.x)-1.08,0.0) * smoothstep(.5,1.17,p.y);
        VERTEX.y += .136 * bend * sin(6.887*p.z+p.x);
        VERTEX.x += .069 * bend * sin(3.287*p.z+1.33);
        VERTEX.y -= .063 * smoothstep(1.85,2.28,p.y);
        float tip_height = style == 19 || style == 21 ? 3.44 : 2.64;
        if (p.y > tip_height) {
            VERTEX.x += .79 * (p.y-tip_height);
            VERTEX.y -= .93 * (p.y-tip_height);
        }
    }
    metal_normal = NORMAL;
}

vec4 grunge(vec3 p, vec3 n) {
    return texture(patina,p.zy)*n.x + texture(patina,p.xz)*n.y + texture(patina,p.xy)*n.z;
}

float painted_digit(vec2 q,int k) {
    const int digits[10] = int[10](63,6,91,79,102,109,125,7,127,111);
    float d=2.0;
    for(int i=0;i<7;i++){
        vec2 anchor=vec2(i==1||i==2?.29:(i==4||i==5?-.29:0.),
                         i==0?.5:(i==3?-.5:(i==6?0.:(i==1||i==5?.25:-.25))));
        vec2 size0=(i==0||i==3||i==6)?vec2(.29,.001):vec2(.001,.23);
        if((digits[k] & (1<<i))!=0)d=min(d,length(max(vec2(0.),abs(q-anchor)-size0)));
    }
    return 1.-smoothstep(.045,.075,d);
}
void fragment() {
    // Size of a screen pixel on this surface. A change in FOV restores texture
    // detail at the same time the engine restores the finer mesh.
    float footprint = -2.0*VERTEX.z/(PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y);
    float distant = smoothstep(.028,.147,footprint);
    vec3 p = metal_position + vec3(variation, 0., variation * .6);
    vec3 n = normalize(metal_normal);
    vec3 weight = n*n;
    weight *= weight;
    weight /= max(.001, dot(weight,vec3(1.0)));
    vec4 broad = grunge(p * .34, weight);
    vec4 fine = grunge(p * 1.44, weight);
    vec4 micro = grunge(p * 4.3, weight);
    float tag = COLOR.a;
    vec3 paint = COLOR.rgb;
    float upward = max(0.0,n.y);
    float enamel = smoothstep(.78,.87,tag);
    float lettering = smoothstep(.63,.65,tag) * (1.0-enamel);
    float bare = 1.0-smoothstep(.35,.43,tag);
    float noise = dot(fine.rgb, vec3(.27,.49,.24));
    float wipe = broad.r*.59 + fine.g*.26 + fine.b*.15;
    float dust = dot(micro.rgb,vec3(.39,.33,.28));
    float mud = 1.0-smoothstep(.43,1.69,p.y+(.55-wipe)*1.68);
    float chips = smoothstep(.66,.77,.6*fine.g+.4*micro.a);
    float corrosion = smoothstep(.59,.78,broad.g*.33+fine.b*.46+micro.g*.21);
    float spill = smoothstep(.59,.68, .74*broad.b+.26*fine.b);

    // Pigments follow local surface grain, retaining the baked occlusion and
    // allowing all presets to share the normal wear and wreck passes below.
    if (paint_id > 0 || (style >= 9 && style < 22)) {
        float value = dot(COLOR.rgb, vec3(.3,.58,.12)) / base_tone;
        float islands = .65*broad.r + .32*broad.g + .03*fine.g;
        float field = smoothstep(.444, .488, islands);
        float fleck = smoothstep(.518, .562, .75*broad.b + .25*broad.r);
        float edge = 1.0 - smoothstep(.005,.016,abs(islands-.451));
        vec3 pigment = vec3(.32,.37,.235);
        if (paint_id == 1) {
            pigment = mix(vec3(.179,.232,.178), vec3(.35,.411,.214),field);
            pigment = mix(pigment,vec3(.255,.302,.214),fleck);
        } else if (paint_id == 2) {
            pigment = mix(vec3(.552,.385,.232),vec3(.723,.594,.372),field);
            pigment = mix(pigment,vec3(.588,.474,.303),fleck*.73);
        } else if (paint_id == 3) {
            float snow = smoothstep(.32,.467, .68*islands+.32*fine.g);
            pigment = mix(vec3(.282,.309,.314),vec3(.825,.839,.842),snow);
        } else if (paint_id == 4 || style == 17) {
            pigment = mix(vec3(.674,.554,.359),vec3(.278,.331,.198),field);
            pigment = mix(pigment,vec3(.414,.245,.162),fleck);
        } else if (style == 9 || style == 12) {
            pigment = mix(vec3(.617,.502,.294),vec3(.319,.361,.171),field);
            pigment = mix(pigment,vec3(.358,.223,.139),fleck);
            if (style == 9) {
                pigment = mix(pigment,vec3(.855,.648,.261),edge*.83);
            } else {
                pigment = mix(pigment,vec3(.169,.267,.185),.46);
            }
        } else if (style == 10 || style == 13) {
            pigment = mix(vec3(.687,.558,.358),vec3(.428,.419,.252),fleck*.72);
            if (style == 13) {
                pigment = mix(pigment,vec3(.432,.303,.167),field*.68);
            }
        } else if (style == 11 || style == 14) {
            vec3 base = style == 11 ? vec3(.307,.391,.414) : vec3(.511,.346,.183);
            pigment = mix(base,vec3(.259,.313,.209),field);
            pigment = mix(pigment,vec3(.627,.493,.291),fleck*.84);
            pigment *= 1.0-.45*edge;
        } else if (style == 15) {
            pigment = mix(vec3(.215,.274,.17),vec3(.349,.394,.265),field);
        } else if (style == 16) {
            pigment = mix(vec3(.207,.24,.182),vec3(.334,.361,.246),field);
        } else if (style == 18) {
            pigment = mix(vec3(.242,.311,.24),vec3(.434,.471,.335),field);
        } else if (style == 19) {
            pigment = mix(vec3(.374,.411,.402),vec3(.194,.224,.217),field);
            pigment = mix(pigment,vec3(.481,.318,.219),fleck*.78);
        } else if (style == 20) {
            pigment = mix(vec3(.491,.425,.267),vec3(.277,.321,.214),field);
            pigment = mix(pigment,vec3(.351,.247,.167),fleck*.66);
        } else if (style == 21) {
            pigment = mix(vec3(.248,.298,.201),vec3(.344,.393,.267),field);
            pigment = mix(pigment,vec3(.214,.259,.169),fleck*.43);
        }
        paint = mix(paint, pigment*value, enamel);
    } else if (field_wash && region<4) {
        float patch = smoothstep(.43,.59,broad.r*.54+fine.g*.18+wipe*.28);
        float layer = patch * smoothstep(.72,1.46,p.y) * enamel;
        paint = mix(paint,vec3(.71,.735,.68)*(.78+.3*micro.g),.67*layer);
    }
    if (region<4 && paint_id == 0 && (style == 5 || style == 3)) {
        float patch = smoothstep(.484, .553, .68*broad.r+.32*broad.g);
        float density = style == 3 ? .39 : .52;
        paint = mix(paint, vec3(.65,.67,.623), patch * density * enamel * smoothstep(.91,1.53,p.y));
    }
    if (region<4 && paint_id == 0 && style == 6) {
        // Worn, diagonal winter brushwork. Reuse sampled grain and gradually
        // average the strokes as the whole cabin shrinks to a few pixels.
        float stroke = sin(7.5*p.z + 5.6*p.x + 6.8*p.y + 5.0*broad.g + .93*fine.g);
        float wash = smoothstep(.42,.65, wipe + .17*stroke + .08*(noise-.5));
        float layer = mix(wash,.38,distant) * enamel * smoothstep(.56,1.49,p.y);
        paint = mix(paint,vec3(.722,.744,.737)*(.78+.31*micro.g),.73*layer);
    }
    if (region<4 && winter_coat && paint_id == 0) {
        float whitewash = smoothstep(.378,.526,wipe*.75+broad.b*.11+micro.g*.14);
        // Keep the original warm enamel in the silhouette as small texels average.
        vec3 wash = style == 2 ? vec3(1.43,1.72,2.41) : vec3(1.18,1.25,1.36);
        paint *= mix(vec3(1.0),wash,whitewash*enamel*(1.0-.68*distant));
    }
    if(style>=22) {
        if(paint_id==0 && (style==36 || style==35 || style==50 || style==52)){
            vec2 coord=metal_position.zy+metal_position.x*vec2(.52,-.23);
            float cloud=sin(coord.x*4.2-coord.y*5.7+sin(3.*coord.y))+1.25*sin(5.*coord.y+1.9*coord.x);
            cloud+=3.5*(broad.b-.5)+1.25*(fine.b-.5);
            paint*=mix(vec3(1.14,1.08,1.),vec3(.52,.70,.53),enamel*smoothstep(.12,.42,cloud));
            paint*=mix(vec3(1.),vec3(.71,.49,.47),enamel*smoothstep(.61,1.05,-cloud));
        }
        if(section==1 && abs(n.x)>.44 && abs(panel_position.x)>.61*insignia.y && (style!=43 || n.x*panel_position.x>.45)) {
            vec2 st=vec2(-panel_position.z*sign(panel_position.x),panel_position.y-insignia.x*.54);
            if (style==36) st.x-=.48*sign(panel_position.x);
            if (style==43) st.x+=.13*sign(panel_position.x);
            st/=clamp(.34*insignia.x,.23,.39);
            float stencil=max(painted_digit(st+vec2(.42,0.),int(unit_digits.x)),painted_digit(st-vec2(.42,0.),int(unit_digits.y)));
            paint = mix(paint,vec3(.92,.906,.793),stencil*(.87-.24*noise)*enamel);
        }
        if(section==0) {
            float ao=smoothstep(.40,1.20,length(panel_position.xz)*.70);
            paint*=mix(.73,1.,ao);
            paint*=1.-.26*smoothstep(.30,.94,metal_position.y)*(1.-smoothstep(.98,1.38,metal_position.y));
        }
    }
    paint *= .595 + .43*broad.g + .19*fine.g + .25*micro.g;
    paint = mix(paint, vec3(.446,.396,.324), chips * (.9*enamel+lettering));
    paint = mix(paint, vec3(.32,.214,.147), corrosion * (enamel+.6*bare));
    paint *= 1.0-.22*spill;
    float dirt = smoothstep(.21,.71,mud*.44+noise*.59+.18*broad.r);
    paint = mix(paint, vec3(.298,.246,.21)*(.66+.65*dust), dirt*.53);
    float frost = smoothstep(.465,.562,upward*.46+wipe*.79+dust*.26-.47);
    frost *= smoothstep(.18,.91,p.y) * (.98-.75*lettering) * (1.-.40*distant);
    if(region>=4){
        vec3 soil = region==4 ? vec3(.674,.538,.379) : (region==5 ? vec3(.386,.236,.148) : vec3(.36,.29,.205));
        float grime=clamp((1.-smoothstep(.35,1.64,p.y))*(.05+.59*dust)+.21*frost,0.,.62);
        paint=mix(paint,soil*(.58+.69*fine.g),grime);
        frost=0.;
    }
    if (style==29 || style==36 || style==43) {
        frost *= (style==43 && section==1 && (abs(panel_position.x)<.94 || n.x*panel_position.x<-.56))?.095:.67;
        // Darker running gear recesses, keep a sliver of polished edge.
        if (section==0 && abs(panel_position.x)>1.1 && panel_position.y<1.1) {
            float cavity=1.-smoothstep(1.17,style==36?1.81:1.61,abs(panel_position.x));
            paint *= 1.-.33*cavity;
        }
    }
    paint = mix(paint, vec3(.836,.87,.885)*(.74+micro.g*.41),frost*.87);
    float ash = smoothstep(.05,.75,broad.r*.51+fine.r*.27+dust*.22);
    if (charred) {
        paint = mix(vec3(.079,.074,.071),paint*vec3(.53,.398,.293),ash);
        frost = 0.0;
    }
    // Project a broken-edged stain through the cosmetic detail layers of
    // one mesh. At long range it fades, returning automatically under zoom.
    vec3 wear = vec3(0.0); // soot, exposed highlight, dent
    if (scar_count > 0 && footprint < .065) {
        for (int i = 0; i < scar_count; i++) {
            vec4 mark = scar_centers[i];
            vec3 axis = scar_axes[i].xyz;
            float level = scar_axes[i].w;
            vec3 rel = panel_position - mark.xyz;
            float depth = dot(axis, rel);
            vec3 plane = (rel - depth * axis) * mark.w;
            float extent2 = dot(plane, plane);
            if (extent2 > 1.5 || abs(depth) > .58) { continue; }
            // A grazing contact leaves a narrower, streaked scrape.
            if (level < .5) {
                float stretch = dot(plane, vec3(.21, 1.0, -.35));
                extent2 += 9.0*stretch*stretch;
            }
            float r = sqrt(extent2) * (.70 + .46*micro.g + .19*fine.r);
            float edge = smoothstep(-.07,.44,dot(axis,n))
                    * (1.0-smoothstep(.34,.58,abs(depth)))
                    * (1.0-smoothstep(.07,.17,footprint*mark.w));
            float smudge = (1.0-smoothstep(.15,1.0,r)) * (.39+.21*level);
            float rim = 1.0-smoothstep(.027,.16,abs(r-.31));
            float core = 1.0-smoothstep(.13,.29,r);
            float glint = rim * smoothstep(.29,.66,micro.b);
            if (level < 1.5) {
                glint = max(glint, core*.74);
            }
            wear = max(wear, edge*vec3(smudge,glint,core*level*.333));
        }
        frost *= 1.0-wear.r;
        paint = mix(paint, vec3(.067,.054,.048)*(.61+dust), wear.r);
        paint = mix(paint, vec3(.72,.68,.59), wear.g*.92);
        paint *= 1.0-.94*wear.b;
    }
    // Scratches and pebbled cast surfaces share a tiny, view-stable bump.
    float h = (.7*micro.g+.3*fine.g)*.00069 + frost*.0016 + corrosion*.0008;
    h += .004*wear.g - .026*wear.b;
    vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
    vec3 rx = cross(dy,NORMAL), ry = cross(NORMAL,dx);
    float det = dot(dx,rx);
    vec3 grad = sign(det)*(dFdx(h)*rx+dFdy(h)*ry);
    NORMAL = normalize(NORMAL - (1.-distant)*grad/max(1e-6,abs(det)));
    paint *= 1.-distant*(.09+.07*enamel);
    ALBEDO = pow(max(vec3(.001),paint),vec3(2.16));
    ROUGHNESS = clamp(.74 + .35*(micro.r-.5) + .14*frost - .22*bare - .12*spill, .28, .98);
    METALLIC = (.22*enamel + .5*bare)*(1.0-.83*frost);
    ROUGHNESS = mix(ROUGHNESS, .36, wear.g);
    METALLIC = mix(METALLIC, .76, wear.g);
    if (charred && p.y > .6) {
        float ember = smoothstep(.705,.886, broad.g*.55 + fine.g*.28 + micro.g*.17);
        EMISSION = vec3(1.8,.23,.017) * ember * (.69+.29*sin(4.0*TIME+13.*broad.r));
    }
    if (tag > .14 && tag < .16 && !charred) {
        EMISSION = vec3(.52,.021,.004);
        ROUGHNESS = .19;
    }
    if (scope_scores.w > 0.0 && !charred && section < 2) {
        // Screen-space derivatives recover the actual triangle, independent
        // of smoothing and paint. Use this part's own axes, including yaw.
        vec3 lx = dFdx(panel_position);
        vec3 ly = dFdy(panel_position);
        vec3 rel = panel_position - scope_local;
        vec3 face = normalize(cross(lx,ly));
        if(dot(face,rel)>0.0) face = -face;
        vec2 planar = abs(face.xz);
        bool diagonal = abs(planar.x-planar.y) < 0.00001;
        bool flank = diagonal ? abs(rel.x)>abs(rel.z)+0.00001*max(abs(rel.x),abs(rel.z)) : planar.x>planar.y;
        float base = (flank || max(planar.x, planar.y)<0.00001) ? scope_scores.y : (face.z<0.0 ? scope_scores.x : scope_scores.z);
        mat3 frame = mat3(MODEL_MATRIX);
        vec3 surface_n = normalize(cross(frame*lx, frame*ly));
        float tilt = acos(clamp(abs(dot(normalize(frame*rel),surface_n)),0.0,1.0)) / (PI*.5);
        float chance = clamp(round(base*(1.0-scope_scores.w*tilt*tilt)),2.0,98.0)*.01;
        float opacity = .82 * pow(smoothstep(.10,.93,1.0-chance),1.38);
        float value = dot(ALBEDO,vec3(.3,.59,.11));
        vec3 red = vec3(.27+value*.79, .0025, .006);
        ALBEDO = mix(ALBEDO,red,opacity);
        EMISSION += vec3(.33,.001,.0025)*opacity;
    }
}
