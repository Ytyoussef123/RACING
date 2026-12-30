shader_type spatial;
// A footballer made from a photographed model (tools/players/photo_player.py, real_player/), in the clothes of his model file,
// one material per player. His pictures: man_N_photo (his colors; a: what is cloth), man_N_relief (r, g slope; b: on cloth how
// high the folds are, 0.5 flat, elsewhere how rough he is), made by tools/players/sharp_pictures.py and cloth_look.py.
// UV2 (cloth_look.py): on cloth how far round him and how far down; elsewhere the body laid flat, y meters below the neck.
// COLOR: r region / 15 (tools/players/outfit.py: REGIONS), g how freely the cloth moves there (0 held .. 1 its free edge),
// b ambient shade, a how far ahead of the middle (0.5 + 2 x meters).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/cloth.gdshaderinc"

// Numbers: data/config/body.json, set by BodyDress.
uniform vec3 shirt_color : source_color = vec3(1.0);
uniform vec3 glove_color : source_color = vec3(0.9);
uniform bool gloves = false;
// Where the shirt ends over the shorts (UV2: meters below the neck), how dark the shorts are under its edge when he
// stands and when he lifts his thigh into it, and how long that shade is (meters).
uniform float hem = 0.70;
uniform float hem_shade = 0.2;
uniform float hem_shade_lifted = 0.5;
uniform float hem_length = 0.09;
// How strong he is: the clothes stand this far out (meters). Gloves are this thick.
uniform float build = 0.0;
uniform float glove_thick = 0.005;
// The gloves begin here on the arm laid flat (UV2, meters from the middle).
uniform float glove_from = 0.68;
// Not source_color: the Compatibility renderer gives the same colors with and without it.
uniform sampler2D photo_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_disable;
// How light his colors are next to his file.
uniform float own_light = 1.0;
// His white clothes are not lighter than this: they keep their folds in the sun.
uniform float own_white = 0.72;
// His black clothes and hair are never darker than this, or they are one flat black shape: the film curve of the match
// (court_light.gd) crushes what is under it.
uniform float own_black = 0.1;
// How much light his skin and hair send back (0.5: as any object), and the share of it that is left on his hair. Where he is
// smooth or rough: relief_map, b.
uniform float own_shine = 0.5;
uniform float hair_shine = 0.35;
// How much of the soft shade between his limbs falls on his colors.
uniform float own_shade = 0.25;
// How much rougher he is where many curls or folds share a pixel (far from the camera).
uniform float calm = 1.0;
// From afar the phone reads a small copy of his pictures: how much bigger a copy he gets (-1: twice as big).
uniform float sharp = -0.7;
// The light on his shaded side: without it dark clothes and skin are one black shape there.
uniform float shade_fill = 0.0;

// Which way his hips look (body axes).
uniform vec3 cloth_ahead = vec3(0.0, 0.0, 1.0);

varying flat int region;
// The cloth on a thigh that is lifted looks up.
varying float lifted;

void vertex() {
	region = int(COLOR.r * 15.0 + 0.5);
	lifted = smoothstep(0.1, 0.8, NORMAL.y);
	// The cords and loops of his shorts are thin and round: they go where the cloth under them goes, not each side its own way.
	bool cord = region == 10;
	bool dressed = region >= 3 && region <= 7 || cord;
	if (dressed) {
		// Nothing at the collar and at the ankles, where the skin shows.
		float share = region <= 4 ? smoothstep(0.03, 0.16, UV2.y) : region == 5 ? smoothstep(0.0, 0.1, UV2.y) : region == 7 ? 0.4 : 1.0;
		VERTEX += NORMAL * build * share;
	} else if (gloves && abs(UV2.x - 0.5) > glove_from) {
		VERTEX += NORMAL * glove_thick;
	}
	int part = region == 5 ? PART_SLEEVE : region == 6 || cord ? PART_SHORTS : region == 7 ? PART_SOCK : PART_SHIRT;
	vec3 at;
	vec4 live;
	float turn = (UV2.x - 0.5) * TAU;
	vec3 out_there = cloth_ahead * sin(turn) + cross(vec3(0.0, 1.0, 0.0), cloth_ahead) * cos(turn) * (UV2.x > 1.5 ? -1.0 : 1.0);
	cloth_moves(VERTEX, cord ? out_there : NORMAL, part, UV2.x, UV2.y, dressed ? COLOR.g : 0.0, at, live);
	cloth_at = at;
	cloth_live = cord ? vec4(0.0) : live;
}

// A clean edge at any distance: `d` above 0 is inside.
float cut(float d) {
	float w = max(fwidth(d), 0.00001) * 0.7;
	return smoothstep(-w, w, d);
}

void fragment() {
	vec4 photo = texture(photo_map, UV, sharp);
	vec3 bumps = texture(relief_map, UV, sharp).rgb;
	float worn = photo.a;
	// The colors of his model file, as they are.
	vec3 color = photo.rgb * own_light;
	float most = max(photo.r, max(photo.g, photo.b));
	// Black cloth and black hair are never darker than this: the light finds their folds and curls.
	float ink = 1.0 - smoothstep(0.09, 0.2, most);
	color = mix(color, color * 0.3 + own_black * (UV2.y < -0.05 ? vec3(1.0, 0.92, 0.86) : vec3(0.95, 0.97, 1.08)), ink);
	// White cloth and white shoes keep their folds in the sun.
	color *= min(1.0, mix(1.0, own_white, max(worn, float(region == 8))) / max(0.001, max(color.r, max(color.g, color.b))));
	// How rough he is there, from his model file: the light on the curls, the skin, the chain.
	// From afar many curls and folds share a pixel: rougher there, or each one is a white spark that blinks as he runs.
	vec3 turn_x = dFdx(NORMAL) + vec3(dFdx(bumps.rg) * 2.0, 0.0);
	vec3 turn_y = dFdy(NORMAL) + vec3(dFdy(bumps.rg) * 2.0, 0.0);
	float turns = min(calm * (dot(turn_x, turn_x) + dot(turn_y, turn_y)), 0.7);
	float rough = mix(sqrt(sqrt(pow(bumps.b, 4.0) + turns)), 0.95, worn);
	// His hair: soft, its curls have no wet points of light.
	float shine = own_shine * (1.0 - turns) * (1.0 - worn) * mix(1.0, hair_shine, ink * step(UV2.y, -0.02));

	// Which way his picture goes on him, taken here on the triangle (as sharp_pictures.py does) and not from TANGENT: the
	// Compatibility renderer gives one TANGENT for a whole body with bones, and his folds were turned inside out.
	vec2 across = dFdx(UV);
	vec2 down = dFdy(UV);
	vec3 along = (dFdx(VERTEX) * down.y - dFdy(VERTEX) * across.y) * sign(across.x * down.y - across.y * down.x);
	along -= NORMAL * dot(NORMAL, along);
	along /= max(length(along), 1e-12);
	vec2 slope = bumps.rg * 2.0 - 1.0;
	NORMAL = normalize(along * slope.x + cross(NORMAL, along) * slope.y + NORMAL * sqrt(max(0.0, 1.0 - dot(slope, slope))));

	// The folds of his own clothes, and those that come and go: their tops are paler, the hollows between them dark.
	float high = bumps.b;
	NORMAL = cloth_folded(NORMAL, VERTEX, worn, high);
	color *= mix(1.0, fold_light(high, smoothstep(0.1, 0.7, most)), worn);

	if (gloves) {
		float hand = abs(UV2.x - 0.5) - glove_from;
		float on = cut(hand) * (1.0 - worn) * float(region <= 1);
		color = mix(color, mix(glove_color, shirt_color * 0.3, cut(0.022 - hand)), on);
		rough = mix(rough, 0.8, on);
		shine = mix(shine, 0.2, on);
	}
	if (region == 6) {
		// In the shade of the shirt that hangs over them, more when the thigh comes up under it.
		color *= 1.0 - mix(hem_shade, hem_shade_lifted, lifted) * (1.0 - smoothstep(0.0, hem_length * (1.0 + lifted), UV2.y - hem));
	}
	ALBEDO = color * mix(1.0 - own_shade, 1.0, COLOR.b);
	ROUGHNESS = rough;
	SPECULAR = shine;
	cloth_seen = vec2(worn, shine);
	// The shaded side of him keeps his forms.
	float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float dark = 1.0 - 0.7 * smoothstep(0.2, 0.7, most);
	EMISSION = ALBEDO * mix(shade_fill, cloth_fill * dark, max(worn, 0.6 * ink)) * mix(0.35, 1.4, up);
}

void light() {
	cloth_light_on(NORMAL, LIGHT, VIEW, LIGHT_COLOR * ATTENUATION, ROUGHNESS, SPECULAR_AMOUNT, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
