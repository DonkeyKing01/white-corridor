shader_type spatial;
// Slow lowland rivers: brown-green depth, reflected sky and a reedy margin.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D route : repeat_disable, filter_linear;
uniform vec2 size;
varying vec3 p;
void vertex(){p=VERTEX;}
float n(vec2 q){return texture(grain,q).r;}
void fragment(){
	float shore=(.5-texture(route,p.xz/size+.5).b)*40.;
	float a=n(p.xz*vec2(.061,.097)+TIME*vec2(.006,.011));
	float b=n(p.xz*vec2(.23,.31)-TIME*vec2(.013,.021));
	vec3 col=mix(vec3(.150,.160,.088),vec3(.030,.066,.062),smoothstep(-.5,5.,shore+2.*(a-.5)));
	col=mix(col,vec3(.13,.19,.20),.18+.30*smoothstep(.45,.75,a*.6+b*.4));
	float film=(1.-smoothstep(.1,1.5,shore+(b-.5)*1.6));
	ALBEDO=mix(col,vec3(.22,.21,.14),film*.45);
	NORMAL=normalize(NORMAL+vec3((a-.5)*.16,(b-.5)*.05,(b-.5)*.14));
	ROUGHNESS=.24+.2*film;
	SPECULAR=.34;
}
