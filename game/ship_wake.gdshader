shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Bow wave, the two diverging arms and the churned water behind the screws.
// hull.x is the half beam over the half width, hull.y the length over the plane.
uniform float strength = 1.;
uniform vec2 hull = vec2(.18, .4);
void fragment() {
	float t = UV.y;
	float x = abs(UV.x - .5) * 2.;
	float n = sin(t * 71. - TIME * 6.3 + sin(19. * x + TIME) * 1.7);
	float m = sin(143. * x + 38. * t - TIME * 9.) * sin(97. * t - 61. * x + TIME * 5.);
	float bow = hull.x * (.22 + 1.05 * smoothstep(0., hull.y * .42, t));
	float spread = bow + max(0., t - hull.y * .16) * .74;
	float arm = 1. - smoothstep(.012, .045 + .085 * t, abs(x - spread - .010 * n));
	float side = (1. - smoothstep(0., .05, abs(x - bow))) * (1. - smoothstep(hull.y * .3, hull.y, t));
	float aft = smoothstep(hull.y * .93, hull.y * 1.02, t) * (1. - smoothstep(hull.x * .7, hull.x * 1.35, x + .012 * n));
	float churn = aft * (.52 + .30 * m) * (1. - smoothstep(hull.y, 1., t));
	float foam = .50 + .22 * n + .24 * m;
	ALBEDO = vec3(.80, .95, .92);
	ALPHA = clamp(strength * max(max(arm, side * .9) * foam * (1. - smoothstep(.34, 1., t)), churn) * smoothstep(0., .02, t), 0., .92);
}
