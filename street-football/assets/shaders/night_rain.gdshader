shader_type spatial;
// All the drops in one draw call; each falls and starts again by itself.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 color : source_color = vec3(0.8, 0.9, 1.0);
uniform float alpha = 0.2;
uniform float tall = 14.0;
varying float shown;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	at.y = mod(at.y - TIME * 11.0, tall);
	at.x += at.y * 0.10;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	vec3 fall = normalize(vec3(0.10, 1.0, 0.0));
	vec3 side = normalize(cross(fall, to_eye));
	vec3 place = at + side * VERTEX.x + fall * VERTEX.y;
	// Drops close to the camera would be thick white bars over the play.
	shown = INSTANCE_CUSTOM.x * smoothstep(5.0, 16.0, distance(CAMERA_POSITION_WORLD, at));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float a = (1.0 - abs(UV.x - 0.5) * 2.0) * smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.8, UV.y);
	ALBEDO = color * a * alpha * shown;
}
