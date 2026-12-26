shader_type spatial;
// The faint shadows a player has under several floodlights, all players in one draw call.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
varying float dark;
void vertex() { dark = INSTANCE_CUSTOM.x; }
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0, 0.01, 0.03);
	ALPHA = dark * pow(max(0.0, 1.0 - dot(d, d)), 1.3) * mix(1.0, 0.35, UV.y);
}
