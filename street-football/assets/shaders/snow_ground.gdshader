shader_type spatial;
// Snow in a low winter sun, with the real shadows of the players. Two pictures: one over the whole pitch
// (r: light on the footsteps, g: trodden snow) and one that repeats (r: light, g: grain, b: soft patches).
// The long shadows of the trees around are painted here: nothing that stands there throws a real one.
render_mode diffuse_lambert, specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D court_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D field_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 court_size = vec2(42.0, 25.0);
// The pitch has footsteps; what lies around it is fresh snow.
uniform bool trodden = false;
uniform bool is_line = false;
uniform vec3 fresh : source_color = vec3(0.7);
uniform vec3 packed : source_color = vec3(0.6, 0.65, 0.8);
uniform vec3 line_color : source_color = vec3(0.1, 0.3, 1.0);
uniform float relief = 0.6;
// Where the light of the sun goes on the ground (x, z), and how much the trees take of it.
uniform vec2 sun_way = vec2(1.0, 0.2);
uniform float trees = 0.8;
uniform vec3 shade_color : source_color = vec3(0.4, 0.5, 0.9);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 loose = texture(field_map, at.xz / 11.0).rgb;
	float grain = texture(field_map, at.zx / 1.7).g - 0.5;
	float shade = (loose.r - 0.5) * 1.1 + grain * 0.35;
	vec3 color = mix(fresh, packed, clamp((loose.b - 0.5) * 0.9, 0.0, 0.35));
	if (trodden) {
		vec2 marks = texture(court_map, at.xz / court_size + 0.5).rg;
		shade = shade * 0.6 + (marks.r - 0.5) * 1.5;
		color = mix(fresh, packed, clamp(marks.g * 1.15 + (loose.b - 0.5) * 0.5, 0.0, 1.0));
	}
	if (is_line) {
		// Loose snow blown over the paint here and there.
		float over = smoothstep(0.60, 0.80, loose.b + grain * 0.5);
		color = mix(line_color, color, over * 0.55);
		shade *= 0.5;
	}
	vec2 along = normalize(sun_way);
	float across = dot(at.xz, vec2(-along.y, along.x));
	float down = dot(at.xz, along);
	float hidden = texture(field_map, vec2(across / 26.0, down / 190.0)).b;
	float dark = smoothstep(0.42, 0.52, hidden + (texture(field_map, vec2(across / 5.0, down / 34.0)).b - 0.5) * 0.35) * trees;
	ALBEDO = color * tint.rgb * (1.0 + shade * relief) * mix(vec3(1.0), shade_color, dark);
	ROUGHNESS = 1.0;
}
