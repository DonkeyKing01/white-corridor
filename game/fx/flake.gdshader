shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never;
varying float exposure;
void vertex() {
	vec3 center=MODELVIEW_MATRIX[3].xyz;
	float size=length(MODEL_MATRIX[0].xyz);
	float apparent_distance=-center.z/max(PROJECTION_MATRIX[1][1],.1);
	exposure=.82*smoothstep(.7,3.5,apparent_distance);
	VERTEX=center+vec3(VERTEX.xy*size,0.);
}
void fragment() {
	vec2 d=UV*2.-1.;
	ALBEDO=vec3(.86,.92,.95);
	ALPHA=exposure*(1.-smoothstep(.04,1.,dot(d,d)));
}
