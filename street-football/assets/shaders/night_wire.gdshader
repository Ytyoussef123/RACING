shader_type spatial;
// The fence and the goal nets at night: see-through, one plain light.
render_mode unshaded, shadows_disabled, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 light : source_color = vec3(0.6);

void fragment() {
	vec4 paint = texture(albedo_map, UV) * tint;
	ALBEDO = paint.rgb * light;
	ALPHA = paint.a;
}
