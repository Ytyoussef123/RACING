shader_type spatial;
// The fence and the goal nets with snow caught in the lower holes: see-through, one plain light.
render_mode unshaded, shadows_disabled, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D field_map : filter_linear_mipmap, repeat_enable;
uniform vec3 light : source_color = vec3(0.6);
uniform vec3 snow_light : source_color = vec3(0.7, 0.8, 1.0);
// Height of the snow caught in it (0: none, the nets).
uniform float caught = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 paint = texture(albedo_map, UV) * tint;
	float along = at.x + at.z;
	float bumps = texture(field_map, vec2(along / 6.0, at.y / 9.0)).r - 0.5 + (texture(field_map, vec2(along, at.y) / 1.1).g - 0.5) * 0.9;
	float snowy = caught > 0.0 ? smoothstep(caught + 0.12, caught - 0.12, at.y + bumps * 0.9) : 0.0;
	ALBEDO = mix(paint.rgb * light, snow_light, snowy);
	ALPHA = max(paint.a, snowy * 0.92);
}
