shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){
	p=VERTEX;
	VERTEX.y=.034*sin(p.x*.46+p.z*.24+TIME*1.83)+.017*cos(.96*p.z-TIME*1.46);
}
float n(vec2 q){return texture(grain,q).r;}
void fragment(){
	vec2 uv=p.xz;
	float a=n(uv*vec2(.072,.142)+TIME*vec2(.017,.013));
	float b=n(uv*vec2(.211,.098)-TIME*vec2(.036,.011));
	float shore=-UV.x;
	float v=sin(shore*1.18+TIME*1.7+3.6*a+b);
	float foam=(1.-smoothstep(1.,17.,shore))*smoothstep(.55,1.,v)*(.36+.59*b);
	float sheet=(1.-smoothstep(-.6,3.5,shore))*(a+.16);
	vec3 col=mix(vec3(.082,.384,.347),vec3(.016,.112,.171),smoothstep(-4.,65.,shore+8.*a));
	ALBEDO=mix(col*(.68+.27*a+.64*b),vec3(.72,.868,.818),clamp(foam+sheet,0.,1.));
	NORMAL=normalize(NORMAL+vec3((a-.5)*.39,(b-.5)*.14,(b-.5)*.31));
	ROUGHNESS=.35;
	SPECULAR=.49;
}
