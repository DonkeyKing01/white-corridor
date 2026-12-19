shader_type spatial;
render_mode unshaded, blend_add, skip_vertex_transform, cull_disabled, depth_draw_never;

// World-space displacement during the last short exposure, ending at the head.
instance uniform vec3 trail_delta = vec3(0.);
instance uniform float burst_tint = 0.;
uniform int tracer_mode = 0;
varying vec2 coord;
varying float streak;
varying float gain;

void vertex() {
	vec3 head = MODELVIEW_MATRIX[3].xyz;
	vec3 travel = mat3(VIEW_MATRIX) * trail_delta;
	// Clip the tail in front of the lens before the perspective divide.
	float span = min(1., max(0., -head.z - .3) / max(.001, -travel.z));
	vec4 a = PROJECTION_MATRIX * vec4(head, 1.);
	vec4 b = PROJECTION_MATRIX * vec4(head - travel * span, 1.);
	vec2 delta = .5 * VIEWPORT_SIZE * (b.xy / max(.1,b.w) - a.xy / max(.1,a.w));
	float pixels = length(delta);
	vec2 axis = pixels > .001 ? delta / pixels : vec2(1.,0.);
	float scale = max(.88, VIEWPORT_SIZE.y / 900.);
	float radius = scale * mix(1.82, 1.18, smoothstep(25.,210.,-head.z));
	float reach = tracer_mode == 0 ? min(pixels, 19. * scale) : 0.;
	streak = reach / radius;
	coord = vec2(mix(-2.2, streak+1.5, UV.y), (UV.x-.5)*4.4);
	vec2 offset = (axis*coord.x + vec2(-axis.y,axis.x)*coord.y)*radius;
	// Interpolate projected depth on the visible portion for ordinary scene occlusion.
	float t = clamp(coord.x*radius / max(.001,pixels), 0., 1.);
	a.xy += 2. * offset * a.w / VIEWPORT_SIZE;
	a.z = mix(a.z, b.z*a.w/max(.1,b.w),t);
	POSITION = a;
	gain = smoothstep(1.8, 6., -head.z) * (1. - smoothstep(275., 430., -head.z));
	if (tracer_mode == 1) gain *= .58;
	if (tracer_mode == 2) gain = 0.;
}

void fragment() {
	float r2 = dot(coord,coord);
	float tip = exp(-1.92*r2);
	float halo = exp(-.82*r2) * .22;
	float t = max(coord.x,0.) / max(.01,streak);
	float width = mix(.70,.24,clamp(t,0.,1.));
	float taper = smoothstep(0.,.74,coord.x) * (1.-smoothstep(0.,1.,t));
	float line = exp(-pow(abs(coord.y)/width,2.)) * taper;
	ALBEDO = vec3(2.35,1.61,.73) * tip + vec3(1.55,.53,.11) * (halo + .68*line);
	ALBEDO = mix(ALBEDO, vec3(2.63,.64,.15)*tip + vec3(1.95,.27,.038)*(halo+.94*line), burst_tint);
	ALPHA = gain;
}
