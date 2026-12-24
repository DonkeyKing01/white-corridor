shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float strength=1.;
void fragment(){
	// A broken V of foam behind the two pontoons. UV.y grows aft.
	float t=UV.y;
	float x=abs(UV.x-.5)*2.;
	float n=sin(t*52.-TIME*9.+sin(27.*x+TIME*1.3)*1.8);
	float line=abs(x-.32-.56*t-.023*n);
	float wake=1.-smoothstep(.023,.10+.09*t,line);
	float foam=.51+.29*n+.17*sin(36.*x+61.*t-TIME*8.);
	ALBEDO=vec3(.76,.96,.91);
	ALPHA=strength*wake*foam*smoothstep(.0,.08,t)*(1.-smoothstep(.23,1.,t));
}
