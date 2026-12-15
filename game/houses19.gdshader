shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stucco : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

varying vec3 p;
varying vec2 tile;
varying vec2 offset;

void vertex() {
	p = VERTEX;
	offset = fract(MODEL_MATRIX[3].xz * vec2(.1365,.1837));
	// Vertical grain on walls and material running up the pitch on roofs.
	vec3 n=abs(NORMAL);
	tile= n.y>.999 ? p.xz : vec2(n.x>n.z ? p.z:p.x,p.y/max(.14,length(n.xz)));
	if(UV2.x>.5){
		float a=TIME*.246+.06*sin(TIME*.74);
		mat2 spin=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		vec2 center=vec2(0.,11.86);
		VERTEX.xy=spin*(p.xy-center)+center;
		NORMAL.xy=spin*NORMAL.xy;
	}
}

void fragment() {
	int kind=int(round(COLOR.a*10.0));
	vec2 uv=tile*.25+offset;
	vec4 t=texture(stucco,uv);
	vec3 tint=COLOR.rgb;
	vec3 col=vec3(.55)+t.rgb*1.17;
	float relief=.016;
	float gloss=.89;
	float noise=texture(grain,uv*.24).r;
	float near_factor=1.-smoothstep(18.,82.,length(VERTEX));
	if(kind==1) {
		vec4 stones=texture(stone,uv*.81);
		col=.095+stones.rgb*vec3(3.25,3.45,3.75);
		relief=.049;
		t.a=stones.a;
	} else if (kind==2) {
		vec4 planks=texture(timber,uv*1.32);
		col=.067+planks.rgb*vec3(3.65,4.3,5.35);
		relief=.022;
		t.a=planks.a;
	} else if (kind==3) {
		// Staggered courses. Fade geometric tile seams below two pixels.
		vec2 q=tile*vec2(4.2,3.5)+offset*.91;
		float aa=smoothstep(.06,.68,max(fwidth(q.x),fwidth(q.y)));
		q.x+=floor(q.y)*.5;
		vec2 f=fract(q);
		float course=smoothstep(.012,.09,f.y)*smoothstep(0.,.09,f.x);
		float hue=texture(grain,floor(q)*.021).r;
		float shingle=(.53+.78*hue)*(.48+.61*course);
		col*=mix(shingle,.89,aa);
		relief=.021;
		t.a=mix(course*.45+.37*f.y,t.a,aa);
	} else if (kind==4) {
		// Palm thatch: fibres layered into horizontal bundles.
		float fibre=texture(grain,uv*vec2(14.,.65)).r;
		float reed=smoothstep(.03,.27,fract(tile.y*2.5+noise*.6+t.a*.27));
		col*=(.19+fibre*1.61)*(.71+.31*reed);
		t.a=.74*fibre+.26*reed;
		relief=.026;
	} else if (kind==5) {
		vec3 ray=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
		tint+=vec3(.067,.086,.104)*smoothstep(.08,.36,ray.y-.22*noise);
		gloss=.31;
		relief=.001;
	} else if(kind==6) {
		float wave=cos(tile.x*52.0)*.5+.5;
		float rust=smoothstep(.53,.69,noise*.46+t.r*.46+t.a*.11);
		tint=mix(tint,vec3(.29,.11,.05),rust);
		col*=mix(.69+wave*.52,.98,smoothstep(.008,.12,fwidth(tile.x)));
		t.a=wave*.64+t.a*.36;
		relief=.027;
		gloss=.62;
	}
	float weather=smoothstep(.05,1.42,p.y+t.a-.93*noise);
	float variation=.84+.29*offset.x;
	// Sun-faded paint and weathering break up silhouettes within a village.
	if(kind==2 && tint.b > tint.r*1.2) {
		tint=mix(tint,vec3(.085,.119,.071),smoothstep(.19,.74,offset.x));
	}
	if(kind==0 && tint.r>.52 && tint.b<.46) {
		tint*=mix(vec3(.87,.75,.63),vec3(1.07,1.13,1.29),offset.y);
	}
	if(kind==3 && tint.r>.2) {
		tint=mix(tint,vec3(.16,.105,.075),offset.y);
	}
	if(kind==4) {
		tint*=mix(vec3(.61,.52,.46),vec3(1.,.96,.91),offset.x);
	}
	col*=mix(vec3(.53,.45,.39),vec3(1.),weather)*variation*(.68+.6*noise);
	vec3 x=dFdx(VERTEX), y=dFdy(VERTEX);
	vec3 u=cross(y,NORMAL), v=cross(NORMAL,x);
	float det=dot(x,u);
	vec3 grad=(dFdx(t.a)*u+dFdy(t.a)*v)*relief*near_factor;
	NORMAL=normalize(NORMAL-sign(det)*grad/max(abs(det),.000003));
	ALBEDO=col*tint;
	ROUGHNESS=gloss;
	SPECULAR=.31;
}

