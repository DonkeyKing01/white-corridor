shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float n(vec2 q){return texture(grain,q).r;}
void fragment(){
	float z=p.z;
	float offshore=clamp(z*.4-237.,-416.,-40.)+9.*sin(z*.018)+4.*cos(z*.046)-p.x;
	vec2 uv=p.xz;
	float foam=n(uv*.059+vec2(-TIME*.018,.08));
	float detail=n(uv*vec2(.22,.089)+vec2(TIME*.026,.159));
	float wave=sin(offshore*1.1+TIME*1.71+foam*3.+detail);
	float sheet=1.-smoothstep(0.,4.,offshore);
	float breaking=smoothstep(.63,1.05,wave)*(.41+.59*foam)*(1.-smoothstep(1.,20.,offshore));
	vec3 sea=mix(vec3(.048,.517,.489),vec3(.015,.173,.262),smoothstep(0.,99.,offshore));
	sea*=.76+.32*detail+.15*wave;
	sea+=smoothstep(.715,.84,detail)*.56;
	sea=mix(sea,vec3(.79,.96,.94),clamp(breaking+.74*sheet*detail,0.,1.));
	ALBEDO=sea;
}
