shader_type spatial;
// Fields, streets and river banks of the Sudzha map.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D route : repeat_disable, filter_linear_mipmap;
uniform sampler2D cover : repeat_disable, filter_linear;
uniform vec2 size;
varying vec3 wp;
varying vec3 gn;
void vertex(){
	wp=VERTEX;
	gn=NORMAL;
}
float n(vec2 p){return texture(grain,p).r;}
float band(float x,float k,float w){return 1.-smoothstep(k,k+w,abs(x));}
void fragment(){
	vec2 p=wp.xz;
	vec2 uv=p/size+.5;
	float inside=1.-smoothstep(.478,.499,max(abs(uv.x-.5),abs(uv.y-.5)));
	float broad=n(p*.0037);
	float bank=n(p*.0131);
	float clump=n(p*.071);
	float grit=n(p*.39);
	float fine=n(p*2.07);
	float s=clump*.43+grit*.38+fine*.19;
	float v=clamp(.5+(s-.5)*1.8+(broad-.5)*.6+(bank-.5)*1.1,0.,1.);
	vec4 way=texture(route,uv);
	vec4 land=texture(cover,uv);
	float water=mix(20.,(way.b-.5)*40.,inside);
	float d=mix(20.,way.r*20.,inside);
	// Long parcels at the bearing of the real strips. Recompute them here so
	// that field edges stay crisp at any distance.
	const vec2 AX=vec2(.9135,.4067);
	vec2 q=vec2(dot(p,AX),dot(p,vec2(-AX.y,AX.x)));
	float cx=floor(q.x/172.);
	float rowed=(q.y+cx*37.)/118.;
	float crop=fract(sin(dot(vec2(cx,floor(rowed)),vec2(19.34,7.12)))*427.17);
	float near=length(p-CAMERA_POSITION_WORLD.xz);
	float drill=(.5+.5*sin(q.y*4.1+(clump-.5)*2.))*(1.-smoothstep(40.,130.,near))+.5*smoothstep(40.,130.,near);
	float tram=band(abs(fract(q.y/17.)-.5)*17.-7.3,.22,.35);
	vec3 meadow=mix(vec3(.066,.094,.026),vec3(.268,.318,.096),v);
	vec3 stubble=mix(vec3(.330,.228,.086),vec3(.640,.492,.226),v*.72+drill*.28);
	vec3 wheat=mix(vec3(.420,.290,.088),vec3(.730,.545,.200),v*.68+drill*.32);
	vec3 black=mix(vec3(.040,.029,.021),vec3(.142,.104,.074),v*.55+drill*.45);
	vec3 maize=mix(vec3(.046,.078,.020),vec3(.180,.262,.070),v*.5+drill*.5);
	vec3 field=crop<.24?wheat:(crop<.46?stubble:(crop<.60?black:(crop<.80?maize:meadow)));
	field*=1.-.30*tram*step(crop,.60);
	float headland=min(min(fract(rowed),1.-fract(rowed))*118.,min(fract(q.x/172.),1.-fract(q.x/172.))*172.);
	field=mix(meadow*.92,field,smoothstep(1.1,2.6,headland+(s-.5)*1.4));
	vec3 yard=mix(vec3(.104,.110,.043),vec3(.300,.278,.140),v);
	yard=mix(yard,vec3(.196,.140,.088)*(.7+.6*s),smoothstep(.52,.66,clump*.6+grit*.4)*.7);
	vec3 slab=mix(vec3(.140,.133,.118),vec3(.318,.300,.262),v);
	vec3 fen=mix(vec3(.050,.071,.030),vec3(.235,.246,.105),v);
	vec3 litter=mix(vec3(.040,.050,.018),vec3(.168,.160,.066),v);
	vec3 col=mix(meadow,field,inside*smoothstep(7.,13.,water+(s-.5)*4.));
	col=mix(col,yard,land.r*inside);
	col=mix(col,slab,land.g*inside*.88);
	col=mix(col,fen,land.b*inside);
	col=mix(col,litter,way.a*inside);
	// Sandy silt at the waterline, darker below it.
	col=mix(mix(vec3(.130,.104,.066),vec3(.330,.268,.170),s),col,smoothstep(.6,3.6,water+(s-.5)*2.6));
	col*=mix(.42,1.,smoothstep(-2.,.8,water));
	// Asphalt with a worn edge on the main streets, wheel ruts elsewhere.
	float hard=smoothstep(.55,.9,way.g);
	float wide=mix(3.1,4.5,hard);
	float edge=d+(s-.5)*mix(2.6,.8,hard);
	float path=(1.-smoothstep(wide,wide+mix(1.9,.35,hard),edge))*inside;
	vec3 soil=mix(vec3(.196,.142,.088),vec3(.470,.372,.246),s);
	soil=mix(soil,mix(vec3(.170,.158,.138),vec3(.330,.310,.272),s),smoothstep(.2,.5,way.g));
	float rut=band(d-1.42,.40,.24)*(1.-hard);
	soil*=1.-.30*rut;
	vec3 tar=mix(vec3(.070,.071,.071),vec3(.168,.166,.158),s);
	tar=mix(tar,vec3(.245,.226,.190)*(.6+.7*s),smoothstep(.60,.72,bank*.55+clump*.45)*.7);
	tar=mix(tar,vec3(.60,.59,.54),band(d,.09,.07)*step(.42,fract((p.x+p.y)*.115))*(.35+.6*grit));
	col=mix(col,mix(soil,tar,hard),path);
	col*=1.-.16*smoothstep(wide,wide+1.5,edge)*(1.-smoothstep(wide+1.8,wide+5.,edge))*inside;
	col*=.74+.50*fine+.24*(grit-.5);
	float bump=(s*.25+grit*.095+fine*.037-.05*rut)*(1.-.55*path*hard)+.03*drill*step(crop,.8)*(1.-land.r)*(1.-path);
	vec3 a=dFdx(wp),b=dFdy(wp);
	vec3 x=cross(b,gn),y=cross(gn,a);
	float det=dot(a,x);
	vec3 offset=sign(det)*(dFdx(bump)*x+dFdy(bump)*y);
	NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(abs(det)*gn-offset*.40));
	ALBEDO=max(vec3(.003),col);
	float damp=1.-smoothstep(-.4,1.4,water+(s-.5)*1.4);
	ROUGHNESS=mix(mix(.92,.80,path*hard),.42,damp);
	SPECULAR=.22+.2*damp;
}
