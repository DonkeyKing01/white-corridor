shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_position;
varying vec2 offset;

void vertex() {
	local_position = VERTEX;
	offset = fract(MODEL_MATRIX[3].xz * vec2(.1387,.1973));
}
void fragment() {
	// Every section shares this opaque surface, including the window panes.
	int family = int(round(COLOR.a * 10.0));
	vec4 texel = vec4(1.0);
	float relief = 0.012;
	float rough = 0.89;
	float falloff = 1.0 - smoothstep(12.0, 64.0, length(VERTEX));
	vec3 color = COLOR.rgb;
	vec2 uv = UV + offset;
	if (family == 0) {
		texel = texture(limestone, uv);
		texel.rgb = mix(texel.rgb, vec3(.153,.147,.139), .14);
		color *= mix(vec3(.60,.64,.68),vec3(.83,.82,.77),offset.y);
		relief = 0.038;
	} else if (family == 1) {
		texel = texture(timber, uv);
		texel.rgb = min(vec3(1.08),texel.rgb * vec3(2.19,2.86,3.18)+.116);
		relief = 0.018;
	} else if (family == 2) {
		texel = texture(slate, uv);
		float frost = texture(plaster, uv*.47).a;
		texel.rgb = mix(texel.rgb,vec3(.54,.6,.64),smoothstep(.47,.78,frost)*.62);
		texel.rgb *= vec3(.81,.83,.87);
		relief = 0.028;
	} else if (family == 3) {
		texel = texture(plaster, uv);
		color *= .7;
	} else if (family == 4) {
		texel = texture(plaster, uv);
		texel.rgb = .49 + texel.rgb*.52;
	} else if (family == 5) {
		// Weathered glass, reflecting a pale sky and a dark distant tree line.
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,NORMAL),0.)).xyz;
		float mist = texture(plaster, uv).a;
		float treeline = texture(plaster,r.xz*.82).a*.41;
		float sky = smoothstep(.13,.19,r.y+.32-treeline);
		float f = pow(max(.0,1.-max(.0,dot(NORMAL,VIEW))), 3.);
		color *= .36 + mist;
		color += vec3(.025,.041,.054) * (sky + 1.7*f) * (.14+mist*1.27);
		rough = .23 + mist*.19;
	} else if (family == 6) {
		float shade = texture(timber,uv*vec2(.36,.23)).g;
		EMISSION = color * (.25+shade*1.92);
		color *= .123;
		rough = 0.36;
	} else if (family == 7) {
		rough = 0.87;
		texel = texture(plaster, uv);
		texel.rgb = 0.61 + texel.rgb * 0.55;
	}
	// Damp walls are mottled by runoff near ground level.
	if (family == 0 || family == 3 || family == 1 || family == 4) {
		float moisture = texture(plaster,local_position.xz * vec2(.25,.27)+offset).g;
		float damp = smoothstep(0.26,1.97,local_position.y+0.47-moisture*1.35);
		color *= mix(vec3(.47,.42,.4),vec3(1.),damp);
		color *= mix(.79,1.08,smoothstep(.09,.61,moisture));
	}
	vec3 dp1 = dFdx(VERTEX);
	vec3 dp2 = dFdy(VERTEX);
	vec3 u = cross(dp2,NORMAL);
	vec3 v = cross(NORMAL,dp1);
	float det = dot(dp1,u);
	vec3 grad = (dFdx(texel.a)*u + dFdy(texel.a)*v) * relief * falloff;
	NORMAL = normalize(NORMAL - sign(det)*grad/max(abs(det),0.000003));
	ALBEDO = color * texel.rgb;
	ROUGHNESS = rough;
	SPECULAR = 0.29;
}
