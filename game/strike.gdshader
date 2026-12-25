shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
// Ground marker for an incoming strike. The inner ring closes as rounds fly in.
uniform vec4 tint : source_color = vec4(1.0, 0.4, 0.2, 1.0);
uniform float progress = 0.0;

void fragment() {
	vec2 q = (UV - 0.5) * 2.5;
	float r = length(q);
	float aa = fwidth(r) * 1.4 + 0.004;
	float rim = 1.0 - smoothstep(0.018, 0.018 + aa, abs(r - 1.0));
	float shrink = mix(0.98, 0.10, progress);
	float inner = 1.0 - smoothstep(0.012, 0.012 + aa, abs(r - shrink));
	float a = atan(q.y, q.x);
	float ticks = smoothstep(0.80, 0.84, r) * (1.0 - smoothstep(0.96, 0.98, r));
	ticks *= step(0.86, cos(a * 4.0));
	float fill = (1.0 - smoothstep(0.96, 1.0, r)) * 0.13;
	float pulse = 0.80 + 0.20 * sin(TIME * 9.0);
	ALBEDO = tint.rgb * 1.25;
	ALPHA = clamp((max(max(rim, inner * 0.8), ticks) + fill) * pulse, 0.0, 1.0);
}
