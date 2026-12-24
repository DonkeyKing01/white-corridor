shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform bool winter_coat;
uniform int region=0;
uniform int style;
uniform int paint_id = 0;
uniform float base_tone = .402;
uniform bool field_wash;
uniform bool charred;
uniform float variation;
uniform vec2 unit_digits;
uniform vec2 travel;
uniform vec2 lean;
uniform vec3 offset;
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
        float tip_height = style == 19 || style == 21 ? 3.44 : (style >= 28 ? (style < 32 ? 99. : 2.94) : 2.64);
        if (p.y > tip_height) {
            VERTEX.x += .79 * (p.y-tip_height);
            VERTEX.y -= .93 * (p.y-tip_height);
        }
    }
    // Remove the donor unit's fixed national marks, retaining its numbered stencils.
    if (style >= 22 && UV2.x >= -.5 && COLOR.a > .625 && COLOR.a < .79) {
        VERTEX = vec3(0.);
    }
    metal_normal = NORMAL;
}

vec4 grunge(vec3 p, vec3 n) {
    return texture(patina,p.zy)*n.x + texture(patina,p.xz)*n.y + texture(patina,p.xy)*n.z;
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
    bool ship = style >= 28 && style < 32;
    float mud = ship ? 0. : 1.0-smoothstep(.43,1.69,p.y+(.55-wipe)*1.68);
    float chips = smoothstep(.66,.77,.6*fine.g+.4*micro.a);
    float corrosion = smoothstep(.59,.78,broad.g*.33+fine.b*.46+micro.g*.21);
    float spill = smoothstep(.59,.68, .74*broad.b+.26*fine.b);

    // Pigments follow local surface grain, retaining the baked occlusion and
    // allowing all presets to share the normal wear and wreck passes below.
    if (paint_id > 0 || style >= 9) {
        float value = dot(COLOR.rgb, vec3(.3,.58,.12)) / base_tone;
        float islands = .65*broad.r + .32*broad.g + .03*fine.g;
        float field = smoothstep(.444, .488, islands);
        float fleck = smoothstep(.518, .562, .75*broad.b + .25*broad.r);
        float edge = 1.0 - smoothstep(.005,.016,abs(islands-.451));
        vec3 pigment = vec3(.32,.37,.235);
        if (paint_id == 0 && style >= 28) {
            if (style == 28 || style == 29) {
                pigment = mix(vec3(.522,.573,.576),vec3(.590,.634,.630),field);
            } else if (style == 30 || style == 31) {
                pigment = mix(vec3(.418,.470,.503),vec3(.486,.534,.560),field);
            } else if (style == 32) {
                // Ukrainian digital pattern, squares in three greens and sand.
                vec3 cell = floor(p * vec3(5.2, 6.6, 5.2));
                float grain2 = fract(sin(dot(cell, vec3(17.13, 39.27, 61.91))) * 3911.7);
                float mask = islands + .17 * (grain2 - .50);
                pigment = mix(vec3(.236,.285,.196),vec3(.404,.438,.302),step(.450,mask));
                pigment = mix(pigment,vec3(.585,.560,.420),step(.555,mask));
            } else if (style == 33) {
                // Three-tone NATO pattern.
                pigment = mix(vec3(.262,.330,.214),vec3(.292,.238,.186),smoothstep(.478,.496,broad.r*.72+broad.g*.28));
                pigment = mix(pigment,vec3(.128,.134,.126),smoothstep(.545,.560,broad.b*.80+broad.r*.20));
            } else if (style == 34) {
                pigment = mix(vec3(.330,.366,.248),vec3(.482,.452,.318),smoothstep(.470,.482,islands));
                pigment = mix(pigment,vec3(.196,.215,.158),smoothstep(.560,.572,.7*broad.b+.3*broad.g));
            } else {
                pigment = mix(vec3(.520,.470,.318),vec3(.312,.352,.216),smoothstep(.455,.468,islands));
                pigment = mix(pigment,vec3(.300,.206,.142),smoothstep(.548,.560,.66*broad.b+.34*broad.r));
            }
        } else if (paint_id == 5 || (paint_id == 0 && style >= 22 && style <= 24)) {
            // Salt-faded blue-grey, ochre and reed green in hard edged patches.
            vec3 cell = floor(p * vec3(3.4, 4.7, 3.4));
            float salt = fract(sin(dot(cell, vec3(12.93, 44.51, 78.23))) * 4178.21);
            float mask = islands + .14 * (salt - .50);
            pigment = mix(vec3(.166,.255,.226), vec3(.398,.474,.304), step(.46,mask));
            pigment = mix(pigment,vec3(.355,.483,.516), step(.545,mask));
            pigment = mix(pigment,vec3(.731,.677,.441), step(.615,mask));
        } else if (paint_id == 6 || (paint_id == 0 && style >= 25 && style < 28)) {
            // Broad curved leaf bands stay in model coordinates as the turret slews.
            float bands = .54*islands + .28*broad.b + .18*fine.b
                + .076*sin(3.8*p.z + 2.4*p.x - 4.9*p.y + broad.r*5.);
            pigment = mix(vec3(.175,.195,.149),vec3(.283,.348,.188),smoothstep(.394,.416,bands));
            pigment = mix(pigment,vec3(.484,.346,.210),smoothstep(.516,.54,bands));
            pigment = mix(pigment,vec3(.667,.594,.388),smoothstep(.596,.615,bands));
        } else if (paint_id == 1) {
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
        if (ship && paint_id > 0) { pigment = mix(vec3(.500,.545,.550), pigment, .62); }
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
    // Navy grey is brushed on evenly; keep only a trace of the enamel mottling.
    paint *= ship ? .93 + .10*broad.g + .05*fine.g + .06*micro.g : .595 + .43*broad.g + .19*fine.g + .25*micro.g;
    paint = mix(paint, vec3(.446,.396,.324), chips * (.9*enamel+lettering));
    paint = mix(paint, vec3(.32,.214,.147), corrosion * (enamel+.6*bare));
    paint *= 1.0-.22*spill;
    if (ship) {
        // Salt and rust run down the plating instead of road dirt.
        vec2 run = vec2(p.z*.92+p.x*.31, p.y*.085);
        float streak = smoothstep(.56,.77,texture(patina,run).g*.62+texture(patina,run*2.7).b*.38);
        paint = mix(paint, vec3(.345,.190,.112), streak*(1.-upward)*enamel*.52);
        paint = mix(paint, vec3(.70,.72,.70), smoothstep(.9,.05,p.y)*(1.-upward)*enamel*.24*wipe);
    }
    float dirt = ship ? 0. : smoothstep(.21,.71,mud*.44+noise*.59+.18*broad.r);
    paint = mix(paint, vec3(.298,.246,.21)*(.66+.65*dust), dirt*.53);
    float frost = smoothstep(.465,.562,upward*.46+wipe*.79+dust*.26-.47);
    frost *= smoothstep(.18,.91,p.y) * (.98-.75*lettering) * (1.-.40*distant);
    if(region>=4){
        vec3 soil = region==4 ? vec3(.674,.538,.379) : (region==5 ? vec3(.386,.236,.148) : vec3(.36,.29,.205));
        float grime=clamp((1.-smoothstep(.35,1.64,p.y))*(.05+.59*dust)+.21*frost,0.,.62);
        if (ship) { grime = 0.; }
        paint=mix(paint,soil*(.58+.69*fine.g),grime);
        frost=0.;
    }
    if (ship) { frost = 0.; }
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
}



