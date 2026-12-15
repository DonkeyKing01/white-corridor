shader_type spatial;
uniform int region = 0;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D zbuffer : hint_depth_texture, filter_nearest, repeat_disable;
varying flat vec4 data;
varying flat float diameter;

void vertex(){
	data = INSTANCE_CUSTOM;
	diameter = MODEL_MATRIX[0].x;
	float h = MODEL_MATRIX[1].y;
	float angle = MODEL_MATRIX[0].y;
	float c = cos(angle);
	float s = sin(angle);
	MODELVIEW_MATRIX = mat4(vec4(c*diameter,s*diameter,0.,0.),
		vec4(-s*h,c*h,0.,0.), vec4(0.,0.,1.,0.), MODELVIEW_MATRIX[3]);
}

void fragment(){
	int kind = int(data.x + 0.5);
	float age = data.y;
	float seed = data.z;
	vec2 q = (UV - .5) * 2.;
	float rr = dot(q,q);
	if(rr > 1.) discard;
	vec3 rgb;
	float opacity;
	bool spark = kind==2 || kind==9;
	bool chip = kind>=20;
	if(spark){
		// Bright leading point, cool and taper along the tail.
		float head = 1.-smoothstep(-.55,.92,q.y);
		float body = 1.-q.x*q.x/(.16+.84*head)-q.y*q.y;
		float heat = head*(1.-age*.68);
		rgb = kind==9
			? mix(vec3(.72,.93,1.37),vec3(9.,11.,13.),heat)
			: mix(vec3(1.93,.22,.016),vec3(14.,6.3,1.02),heat);
		opacity = smoothstep(.0,.47,body)*(.32+.68*head)*(1.-age*age);
	} else if(chip){
		// Separate angular fragments and soft snow clumps. Cheap facets catch
		// the light as each shard turns, with a much narrower glint on ice.
		float cut = q.x+.38*q.y-seed*.48;
		float edge = max(abs(q.x+(seed-.5)*q.y)+.17*q.y,
			abs(q.y+.27*q.x)+(.58-seed)*q.x);
		float side = smoothstep(.0,.13,cut);
		float value = .53+.31*seed+.23*side-.32*q.y;
		float flicker = sin(age*(24.+seed*12.)+31.*seed);
		if(kind==20){
			rgb = mix(vec3(.14,.17,.21),vec3(1.,1.18,1.32),clamp(value-.28*rr,0.,1.));
			edge = .5*edge+.5*rr;
		} else if(kind==21){
			rgb = mix(vec3(.035,.021,.013),vec3(.26,.138,.067),seed)*value;
		} else if(kind==22){
			rgb = mix(vec3(.28,.098,.049),vec3(.71,.59,.44),step(.55,seed))*value;
		} else if(kind==23){
			edge = max(abs(q.x+.26*q.y)+.47*q.y,abs(q.y-.31*q.x));
			float gleam = smoothstep(.61,.99,flicker)*(.12+.88*side);
			rgb = mix(vec3(.081,.171,.264),vec3(.61,.94,1.23),value-.24);
			rgb += vec3(1.8,2.39,2.94)*(gleam+1.-smoothstep(.0,.14,abs(cut)));
		} else {
			rgb = vec3(.087,.078,.07)*value+vec3(.32,.103,.021)*max(.0,flicker);
		}
		opacity = (1.-smoothstep(.51,.74,edge))*(1.-smoothstep(.72,1.,age));
	} else if(kind==3){
		float edge = max(abs(q.x+(seed-.5)*q.y)+.31*q.y,
			abs(q.y+.29*q.x)+(.53-seed)*q.x);
		float glint = smoothstep(.73,.9,sin(age*(23.+seed*12.)+seed*6.));
		rgb = vec3(.074,.048,.033)*(seed+.22)+vec3(.21,.155,.108)*glint;
		opacity = (1.-smoothstep(.54,.69,edge))*(1.-age*age);
	} else if(kind==8 || kind==10){
		rgb = kind==10 ? vec3(7.2,9.11,12.) : vec3(11.,5.3,1.66);
		float falloff = 1.-sqrt(rr);
		opacity = falloff*falloff*(1.-age);
	} else {
		vec2 flow = vec2(seed,seed*.347) * 5.7;
		bool flame = kind==1 || kind==11;
		float speed = kind==11 ? .48 : (flame ? .86 : .187);
		vec2 uv = q*vec2(.173,flame?.24:.173)+flow+vec2(.073,speed)*age;
		float coarse = texture(grain,uv).r;
		float fine = texture(grain,uv*2.43+flow-age*.26).r;
		float f = .67*coarse+.33*fine;
		if(kind==11){
			// Velocity-aligned tongues of flame. A bright interior briefly cools to red.
			float body = (f-.46)*1.97 + .77-rr + q.y*.16 - age*.51;
			float heat = smoothstep(.02,.91,body+.44-age*.69);
			rgb = mix(vec3(1.33,.068,.003),vec3(5.8,1.25,.044),heat);
			rgb = mix(rgb,vec3(10.4,6.6,2.4),heat*heat*heat);
			opacity = smoothstep(.0,.39,body) * (1.-smoothstep(.34,1.,age));
		} else if(flame){
			float body = (f-.48)*1.75 + .72-rr + q.y*.14 - age*.43;
			float heat = smoothstep(.05,.84,body+.18-age*.44);
			rgb = mix(vec3(.93,.041,.002),vec3(4.3,.61,.014),heat);
			rgb = mix(rgb,vec3(6.9,3.7,.74),heat*heat*heat);
			opacity = smoothstep(.075,.55,body) * (1.-smoothstep(.36,1.,age)) * smoothstep(0.,.095,age);
		} else {
			float billow = .67 - rr + (f-.46)*1.37;
			float shade = .75-.26*q.y+.15*q.x+(coarse-.5)*1.23+fine*.19;
			float density = 1.;
			if(kind>=15){
				// Material tints in the same order as Surface in effects.gd.
				float light = max(.18,shade+.29*(f-.56));
				if(kind==15){
					rgb = vec3(.67,.76,.89)*light;
					density = .81;
				} else if(kind==16){
					rgb = mix(vec3(.089,.054,.032),vec3(.39,.284,.19),age)*light;
					density = .87;
				} else if(kind==17){
					rgb = mix(vec3(.28,.162,.096),vec3(.67,.56,.43),seed)*light;
					density = .84;
				} else if(kind==18){
					rgb = vec3(.43,.621,.756)*(.33+.78*light);
					density = .69;
				} else {
					rgb = vec3(.071,.078,.083)*light+vec3(.29,.067,.012)*(1.-smoothstep(.0,.17,age));
					density = .72;
				}
			} else if(kind==14){
				float heat = (1.-smoothstep(.0,.23,age))*smoothstep(.52,.83,f);
				rgb = vec3(.058,.051,.047)*max(.16,shade)+vec3(1.03,.19,.026)*heat;
			} else if(kind==12){
				// Churning smoke with internal light that dies out from the top down.
				float heat = smoothstep(.15,.87,.72+q.y*.39+(f-.49)*2.2-age*3.78);
				rgb = mix(vec3(.022,.017,.016),vec3(.155,.141,.132),age)*max(.16,shade);
				rgb += vec3(3.41,.51,.023)*heat*heat;
			} else if(kind==13){
				rgb = vec3(.39,.412,.437)*(.36+.76*shade);
				rgb += vec3(.81,.29,.054)*(1.-smoothstep(.0,.16,age));
				density = .51;
			} else if(kind==0){
				rgb = mix(vec3(.018,.013,.011),vec3(.099,.093,.091),age) * max(.2,shade);
				rgb += vec3(.38,.061,.006)*pow(1.-age,17.);
			} else if(kind==4){
				rgb = vec3(.59,.61,.61)*(.53+.49*shade);
			} else if(kind==5){
				rgb = vec3(.31,.271,.228)*(.48+.63*shade);
				density = .58;
			} else if(kind==6){
				rgb = vec3(.115,.124,.128)*(.63+.5*shade);
				density = .47;
			} else {
				rgb = vec3(.74,.8,.84)*(.64+.47*shade);
				density = .59;
			}
			opacity = smoothstep(-.14,.48,billow)*density;
			opacity *= (1.-smoothstep(kind==4?.76:.29,1.,age))*smoothstep(0.,kind==4 || kind>=15?.024:.084,age);
		}
		opacity *= 1.-smoothstep(.69,1.,rr);
	}
	if(opacity < .00006) discard;
	float fade = 1.;
	if(!spark && kind!=3 && !chip){
		float z = textureLod(zbuffer,SCREEN_UV,0.).r;
		float scene = PROJECTION_MATRIX[3][2]/max(.000001,z+PROJECTION_MATRIX[2][2]);
		fade = smoothstep(0.,min(.88,diameter*.18),scene+VERTEX.z);
	}
	if(region>=4 && (kind==7 || kind==16 || kind==21)){
		vec3 earth=region==4?vec3(.765,.519,.26):(region==5?vec3(.32,.153,.082):vec3(.266,.194,.128));
		if(kind==7){
			rgb*=earth;
			opacity*=region==4?.95:.53;
		}else if(region==4){
			rgb*=vec3(2.,2.21,2.43);
		}
	}
	ALBEDO = rgb;
	ALPHA = clamp(opacity * data.w * fade,0.,1.);
}
