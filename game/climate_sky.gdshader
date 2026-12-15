shader_type sky;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 sun;
uniform vec3 zenith;
uniform vec3 horizon;
uniform float cover;
float n(vec2 p){return texture(grain,p).r;}
void sky(){
	vec3 dir=EYEDIR;
	float elev=clamp(dir.y,0.,1.);
	float theta=max(0.,dot(dir,sun));
	vec3 color=mix(horizon,zenith,1.-exp(-elev*4.2));
	vec2 uv=dir.xz/(.076+elev)*.041+vec2(.217,.143);
	float cloud=n(uv)*.57+n(uv*2.75)*.24+n(uv*6.6)*.128+n(uv*15.)*.062;
	float c=smoothstep(.467,.613,cloud+(cover-.5)*.24)*smoothstep(.012,.157,elev);
	vec3 shade=mix(vec3(1.51,1.48,1.37),vec3(.395,.467,.542),smoothstep(.47,.73,cloud));
	color=mix(color,shade,c*.96);
	color+=vec3(.52,.365,.181)*pow(theta,7.);
	color+=vec3(1.97,1.46,.87)*pow(theta,64.)*(1.-c*.52)+vec3(8.,6.,3.)*pow(theta,771.);
	color+=vec3(13.,11.,7.)*smoothstep(.99973,.99994,theta);
	COLOR=color;
}
