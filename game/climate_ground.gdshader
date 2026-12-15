shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D route : repeat_disable, filter_linear;
uniform vec2 route_size;
uniform int zone;
varying vec3 wp;
varying vec3 gn;
void vertex(){
	wp=VERTEX;
	gn=NORMAL;
}
float n(vec2 p){return texture(grain,p).r;}
float band(float x,float k,float w){return 1.-smoothstep(k,k+w,abs(x));}
float shore(float z){return clamp(z*.4-237.,-416.,-40.)+9.*sin(z*.018)+4.*cos(z*.046);}
void fragment(){
	vec2 p=wp.xz;
	float broad=n(p*.0039);
	float bank=n(p*.0133);
	float clump=n(p*.069);
	float grit=n(p*.38);
	float fine=n(p*2.03);
	float s=clump*.43+grit*.38+fine*.19;
	vec2 uv=p/route_size+.5;
	vec4 data=texture(route,uv);
	float d=data.r*20.+.23*(clump-.5)+smoothstep(.47,.5,max(abs(uv.x-.5),abs(uv.y-.5)))*8.;
	float edge=d+(s-.5)*4.-data.a*1.6;
	float path=1.-smoothstep(3.,5.6,edge);
	float wheel=(band(d-1.35,.37,.22)+.54*band(d-2.52,.25,.23))*(1.-data.a);
	float tread=wheel*smoothstep(.28,.65,fract(dot(p,data.gb*2.-1.)*3.36+grit*.4));
	float wetness=0.;
	float relief=0.;
	float v=clamp(.5+(s-.5)*1.89+(broad-.5)*.65+(bank-.5)*1.25,0.,1.);
	vec3 soil, ground;
	if(zone==4){
		float wave=sin(dot(p,vec2(5.76,16.))+(clump-.5)*7.+grit*1.58)*band(length(p-CAMERA_POSITION_WORLD.xz),11.,26.);
		float gravel=smoothstep(.54,.78,s*.45+bank*.29+broad*.26);
		ground=mix(vec3(.33,.183,.085),vec3(.77,.57,.316),v);
		ground=mix(ground,vec3(.285,.177,.11)*(.86+grit*.36),gravel*.68);
		ground+=wave*.016;
		vec2 wind=vec2(p.x*.009-TIME*.043,p.y*.049+TIME*.009);
		float drift=smoothstep(.58,.76,n(wind)*.7+n(wind*2.4)*.3);
		ground=mix(ground,vec3(.92,.723,.423),.16*drift);
		soil=mix(vec3(.25,.147,.071),vec3(.62,.409,.225),s);
		relief=wave*.004;
		float ballast=band(p.y+86.-p.x*.102+(s-.5)*1.6,1.71,.71);
		ground=mix(ground,vec3(.18,.134,.106)*(.44+grit*1.26),ballast);
		path*=1.-ballast*.8;
	} else if(zone==5){
		float beach=1.-smoothstep(34.,63.,p.x-shore(p.y)+(bank-.5)*18.+(clump-.5)*10.);
		ground=mix(vec3(.022,.046,.014),vec3(.214,.278,.068),v);
		soil=mix(vec3(.074,.034,.02),vec3(.36,.172,.088),v);
		ground=mix(ground,soil,smoothstep(.54,.72,broad*.39+bank*.35+s*.26)*.75);
		vec3 sand=mix(vec3(.4,.298,.19),vec3(.865,.752,.506),s);
		ground=mix(ground,sand,beach);
		soil=mix(soil,sand*.74,beach);
		wetness=max(1.-smoothstep(.15,.55,wp.y+clump*.22),path*smoothstep(.58,.69,s*.23+bank*.77)*(1.-beach));
	} else {
		vec2 field=floor((p+vec2(29.,31.))/vec2(119.,96.));
		float crop=fract(sin(dot(field,vec2(19.34,7.12)))*427.17);
		float lines=sin(p.x*.9+p.y*.19)*.5+.5;
		ground=mix(vec3(.042,.065,.015),vec3(.215,.32,.08),v);
		vec3 straw=mix(vec3(.172,.121,.031),vec3(.51,.376,.118),v);
		ground=mix(ground,straw,smoothstep(.50,.68,crop)*(.76+.2*lines));
		ground*=.94+.12*lines;
		soil=mix(vec3(.083,.046,.027),vec3(.395,.265,.154),v);
		wetness=wheel*smoothstep(.47,.65,bank)*.74;
	}
	float margin=smoothstep(3.4,7.3,edge)*(1.-smoothstep(7.4,11.,edge));
	vec3 col=mix(ground,soil*(1.-.34*wheel-.14*tread),path);
	col*=1.-.135*margin-.42*wetness;
	col*=.72+.55*fine+.27*(grit-.5);
	float bump=relief+(s*.25+grit*.095+fine*.037-.058*wheel-.047*tread)*(.73+path*.53);
	vec3 a=dFdx(wp),b=dFdy(wp);
	vec3 x=cross(b,gn),y=cross(gn,a);
	float det=dot(a,x);
	vec3 offset=sign(det)*(dFdx(bump)*x+dFdy(bump)*y);
	vec3 nn=normalize(abs(det)*gn-offset*.43);
	NORMAL=normalize(mat3(VIEW_MATRIX)*nn);
	ALBEDO=max(vec3(.003),col);
	ROUGHNESS=mix(.89,.33,wetness);
	SPECULAR=.24+.38*wetness;
}
