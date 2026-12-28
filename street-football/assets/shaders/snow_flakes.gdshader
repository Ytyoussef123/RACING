shader_type spatial;
// All the flakes in one draw call; each falls, sways and starts again by itself.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 color : source_color = vec3(0.95, 0.97, 1.0);
uniform float alpha = 0.8;
uniform float tall = 14.0;
uniform float speed = 1.5;
varying float shown;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float own = INSTANCE_CUSTOM.y * 6.283;
	at.y = mod(at.y - TIME * speed * (0.7 + 0.6 * INSTANCE_CUSTOM.x), tall);
	at.x += sin(TIME * 0.9 + own) * 0.35 + at.y * 0.16;
	at.z += cos(TIME * 0.7 + own * 2.0) * 0.3;
	float far = distance(CAMERA_POSITION_WORLD, at);
	// Flakes close to the camera would be white balls over the play.
	shown = smoothstep(5.0, 15.0, far) * (0.45 + 0.55 * INSTANCE_CUSTOM.x) * smoothstep(0.0, 0.5, at.y);
	float size = INSTANCE_CUSTOM.z;
	vec3 place = at + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = color;
	ALPHA = smoothstep(1.0, 0.35, r) * alpha * shown;
}
