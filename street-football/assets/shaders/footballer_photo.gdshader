shader_type spatial;
// A footballer made from a photographed model (tools/players/photo_player.py), one material per player.
// His pictures: man_N_photo (skin and hair, going on under the clothes), man_N_kit (r shirt, g shorts,
// b socks, all three: boots; a: trims), man_N_relief (r, g slope, b folds: 0 hollow .. 1 high; in his own outfit
// how rough he is, tools/players/sharp_pictures.py).
// UV2: the kit laid flat, as in footballer.gdshader. COLOR: r region / 15 (tools/players/outfit.py:
// REGIONS), g back of the shirt, b ambient shade, a how far ahead of the middle (0.5 + 2 x meters).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Numbers: data/config/body.json (cloth_*), set by BodyDress.
// Where the loose cloth goes (meters, body axes, ClothSway) and how much it flutters (meters).
uniform vec3 sway = vec3(0.0);
uniform float flutter = 0.0;
// How dark the clothes are in the folds, light caught by the fibers at the outline.
uniform float fold_shade = 0.3;
uniform float sheen = 0.5;
// White cloth is not brighter than this, or it burns out in the sun.
uniform float cloth_white = 0.8;
// Where the sleeves are sewn, meters from the middle.
uniform float sleeve_seam = 0.205;

uniform vec3 skin_color : source_color = vec3(0.6, 0.4, 0.3);
uniform vec3 shirt_color : source_color = vec3(1.0);
uniform vec3 trim_color : source_color = vec3(0.1);
uniform vec3 shorts_color : source_color = vec3(0.1);
uniform vec3 socks_color : source_color = vec3(1.0);
uniform vec3 boots_color : source_color = vec3(0.1);
uniform vec3 glove_color : source_color = vec3(0.9);
uniform bool gloves = false;
// 0 plain, 1 stripes, 2 band, 3 hoops, 4 halves, 5 sash.
uniform int pattern = 0;
uniform int number = 0;
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
// Light that comes through the skin at the outline of the face and arms.
uniform float skin_glow = 0.35;
// The photographs are darkened by this much for the sun of the courts.
uniform float skin_light = 0.6;
// The clothes are darkened by this much, for the same reason.
uniform float cloth_light = 0.85;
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
uniform sampler2D kit_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_disable;
// The mean color of his skin on the photograph, how much of its contrast is kept, how light it is
// (body.json photo_*).
uniform vec3 photo_tone = vec3(0.356, 0.253, 0.186);
uniform float photo_contrast = 1.45;
uniform float photo_gain = 1.75;
// He plays in the clothes of his photograph, this light, instead of the kit of his team.
uniform bool own_outfit = false;
uniform float own_light = 1.0;
// His white clothes are not lighter than this: they keep their folds in the sun.
uniform float own_white = 0.72;
// His black clothes and hair are never darker than this, or they are one flat black shape: the film curve of the match
// (court_light.gd) crushes what is under it. (Of a team kit: what is added to black cloth.)
uniform float own_black = 0.1;
// How much light his skin, hair and clothes send back (0.5: as any object). Where he is smooth or rough: relief_map, b.
uniform float own_shine = 0.5;
// How much of the soft shade between his limbs falls on his colors.
uniform float own_shade = 0.25;
// How much rougher he is where many curls or folds share a pixel (far from the camera).
uniform float calm = 1.0;
// From afar the phone reads a small copy of his pictures: how much bigger a copy he gets (-1: twice as big).
uniform float sharp = -0.7;
// The light on his shaded side: without it dark clothes and skin are one black shape there.
uniform float shade_fill = 0.0;
// The same for black cloth (a brightness, not a share), which the film curve of the match would crush (court_light.gd).
uniform float black_fill = 0.0;
uniform float relief_depth = 1.1;
// The stripes stop this far from the middle: the sides of the shirt are plain (meters).
uniform float stripes_half = 0.128;

varying flat int region;
// The cloth on a thigh that is lifted looks up.
varying float lifted;

// The clothes are loose at the bottom of the shirt, of the shorts and of the sleeves (UV: meters
// from the middle and below the neck).
void vertex() {
	region = int(COLOR.r * 15.0 + 0.5);
	lifted = smoothstep(0.1, 0.8, NORMAL.y);
	float loose = 0.0;
	if (region == 3 || region == 4) {
		loose = 0.8 * smoothstep(0.22, 0.62, UV2.y);
	} else if (region == 5) {
		loose = 0.4 * smoothstep(0.24, 0.40, abs(UV2.x - 0.5));
	} else if (region == 6) {
		loose = 0.6 * smoothstep(0.62, 0.95, UV2.y);
	}
	if (region >= 3 && region <= 7) {
		// Nothing at the collar and at the ankles, where the skin shows.
		float share = region <= 5 ? smoothstep(0.03, 0.16, UV2.y) : region == 7 ? 0.4 : 1.0;
		VERTEX += NORMAL * build * share;
	} else if (gloves && abs(UV2.x - 0.5) > glove_from) {
		VERTEX += NORMAL * glove_thick;
	}
	if (loose > 0.0) {
		float wave = sin(TIME * 17.0 + UV2.y * 21.0 + UV2.x * 13.0) + 0.6 * sin(TIME * 27.0 - UV2.x * 31.0);
		// Cloth goes away from the body freely, but hardly into it.
		float out_of = dot(sway, NORMAL);
		vec3 away = sway - NORMAL * min(out_of, 0.0) * 0.85;
		VERTEX += loose * (away + NORMAL * flutter * wave);
	}
}

// A clean edge at any distance: `d` above 0 is inside.
float cut(float d) {
	float w = max(fwidth(d), 0.00001) * 0.7;
	return smoothstep(-w, w, d);
}

float digit(vec2 at, int value) {
	// `at`: 0..1 inside the digit's cell.
	if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) {
		return 0.0;
	}
	return textureLod(digits, vec2((float(value) + at.x) / 10.0, at.y), 0.0).r;
}

// The shirt number, `size` meters tall, centered at `center`.
float shirt_number(vec2 uv, vec2 center, float size) {
	float cell = size * 0.667;
	vec2 at = vec2((uv.x - center.x) / cell, (uv.y - center.y) / size + 0.5);
	if (number < 10) {
		return digit(vec2(at.x + 0.5, at.y), number);
	}
	return at.x < 0.0 ? digit(vec2(at.x + 0.97, at.y), number / 10) : digit(vec2(at.x + 0.03, at.y), number % 10);
}

float pattern_mask(vec2 uv) {
	float x = uv.x - 0.5;
	if (pattern == 1) {
		return cut(0.19 - abs(fract(x / 0.075) - 0.5)) * cut(stripes_half - abs(x));
	} else if (pattern == 2) {
		return cut(0.045 - abs(uv.y - 0.27));
	} else if (pattern == 3) {
		return cut(0.25 - abs(fract(uv.y / 0.13) - 0.5));
	} else if (pattern == 4) {
		return cut(x);
	} else if (pattern == 5) {
		return cut(0.05 - abs(x * 0.9 + uv.y - 0.27));
	}
	return 0.0;
}

vec3 shirt(vec2 at, bool back, float trim) {
	float seam = abs(at.x - 0.5) - sleeve_seam;
	float second = pattern_mask(at) * cut(-seam);
	if (seam < 0.0 && back) {
		second *= 1.0 - cut(0.15 - abs(at.x - 0.5)) * cut(0.14 - abs(at.y - 0.27));
		second = max(pattern >= 4 ? 0.0 : second, shirt_number(at, vec2(0.5, 0.27), 0.21));
	} else if (seam < 0.0) {
		second *= 1.0 - cut(0.048 - abs(at.x - 0.41)) * cut(0.045 - abs(at.y - 0.19)) * (pattern == 1 || pattern == 3 ? 1.0 : 0.0);
		second = mix(second, 1.0 - second, shirt_number(at, vec2(0.41, 0.19), 0.07));
	}
	vec3 white = vec3(cloth_white);
	vec3 cloth = min(mix(shirt_color, trim_color, max(second, trim)), white);
	if (!back) {
		// The badge of the club.
		vec2 b = vec2(at.x - 0.585, at.y - 0.19);
		float half_wide = 0.021 * sqrt(clamp((0.030 - b.y) / 0.040, 0.0, 1.0));
		float shield = min(half_wide - abs(b.x), b.y + 0.026);
		float here = 1.0 - smoothstep(0.0320, 0.0330, b.y);
		cloth = mix(cloth, shirt_color * 0.3, here * cut(min(shield, 0.030 - b.y) + 0.0025));
		cloth = mix(cloth, min(trim_color, white), here * cut(shield));
		vec3 inside = mix(shorts_color, shirt_color, cut(0.006 - abs(b.y + 0.004 + b.x * 0.5)));
		cloth = mix(cloth, min(inside, white), here * cut(shield - 0.004));
	}
	return cloth;
}

void fragment() {
	vec3 photo = texture(photo_map, UV, own_outfit ? sharp : 0.0).rgb;
	vec3 bumps = texture(relief_map, UV, own_outfit ? sharp : 0.0).rgb;
	vec3 color;
	float rough;
	float shine;
	float dark = 0.0;
	if (own_outfit) {
		// The colors of his model file, as they are.
		color = photo * own_light;
		float most = max(photo.r, max(photo.g, photo.b));
		// Black cloth and black hair are never darker than this: the light finds their folds and curls.
		float ink = 1.0 - smoothstep(0.09, 0.2, most);
		color = mix(color, color * 0.3 + own_black * (UV2.y < -0.05 ? vec3(1.0, 0.92, 0.86) : vec3(0.95, 0.97, 1.08)), ink);
		// White cloth and white shoes keep their folds in the sun.
		// (By its color, not only by region: at the top of a sock the triangles of the skin would stay white teeth.)
		float plain = smoothstep(0.35, 0.2, (most - min(photo.r, min(photo.g, photo.b))) / max(0.05, most));
		float white = region >= 3 && region <= 8 ? own_white : mix(1.0, own_white, plain * step(0.02, UV2.y));
		color *= min(1.0, white / max(0.001, max(color.r, max(color.g, color.b))));
		// How rough he is there, from his model file: the light on the folds, the curls, the skin, the chain.
		// From afar many curls and folds share a pixel: rougher there, or each one is a white spark that blinks as he runs.
		vec3 turn_x = dFdx(NORMAL) + vec3(dFdx(bumps.rg) * 2.0, 0.0);
		vec3 turn_y = dFdy(NORMAL) + vec3(dFdy(bumps.rg) * 2.0, 0.0);
		float turns = min(calm * (dot(turn_x, turn_x) + dot(turn_y, turn_y)), 0.7);
		rough = sqrt(sqrt(pow(bumps.b, 4.0) + turns));
		shine = own_shine * (1.0 - turns);
		bumps.b = 1.0;
	} else {
		vec4 kit = texture(kit_map, UV);
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		bool back = COLOR.g > 0.5;

		// Skin and hair. His hair is almost black on the photograph: a little light keeps its curls.
		float skin = smoothstep(0.1, 0.25, photo.r);
		color = pow(photo / photo_tone, vec3(photo_contrast)) * skin_color * skin_light * photo_gain;
		color += (1.0 - smoothstep(0.08, 0.2, photo.r)) * 0.022 * vec3(1.0, 0.92, 0.88);
		color *= 1.0 + skin_glow * vec3(1.0, 0.72, 0.6) * edge;
		rough = mix(0.7, 0.58, skin);
		shine = mix(0.3, 0.35, skin);

		// The kit.
		float boot = smoothstep(0.35, 0.65, min(kit.r, min(kit.g, kit.b)));
		float worn = smoothstep(0.35, 0.65, min(1.0, kit.r + kit.g + kit.b));
		// From afar the picture is blurred: the clothes must not leave spots in his hair.
		worn *= smoothstep(-0.08, -0.05, UV2.y);
		boot *= smoothstep(-0.08, -0.05, UV2.y);
		float trim = smoothstep(0.4, 0.6, kit.a);
		vec3 cloth;
		if (kit.g > max(kit.r, kit.b)) {
			cloth = shorts_color;
		} else if (region == 7 || region == 8 || kit.b > kit.r) {
			cloth = mix(socks_color, trim_color, trim);
			// Ribs.
			cloth *= 1.0 - 0.10 * (0.5 + 0.5 * sin(UV2.x * 900.0)) * (1.0 - smoothstep(1.0, 3.0, fwidth(UV2.x * 900.0)));
		} else {
			cloth = shirt(vec2(back ? 1.0 - UV2.x : UV2.x, UV2.y), back, trim);
		}
		cloth = min(cloth, vec3(cloth_white));
		cloth *= mix(1.0 - fold_shade, 1.02, smoothstep(0.15, 0.7, bumps.b)) * cloth_light * (1.0 + sheen * edge);
		color = mix(color, cloth, worn);
		rough = mix(rough, 0.88, worn);
		shine = mix(shine, 0.2, worn);

		// Boots on a pale sole.
		color = mix(color, mix(boots_color * mix(0.7, 1.0, bumps.b), vec3(0.6), cut(UV2.y - 1.592)), boot);
		rough = mix(rough, 0.42, boot);
		shine = mix(shine, 0.5, boot);

		if (!FRONT_FACING && abs(UV2.x - 0.5) < 0.25 && UV2.y > 0.1) {
			// The inside of the clothes, seen where a hand touched them or under the hem.
			color = min(UV2.y > 0.62 ? shorts_color : shirt_color, vec3(cloth_white)) * 0.5;
		}
		// Black cloth keeps a little light, more on the folds of the photograph than between them.
		dark = 1.0 - smoothstep(0.02, 0.14, max(color.r, max(color.g, color.b)));
		dark *= smoothstep(-0.05, 0.03, UV2.y) * worn * mix(0.5, 1.1, bumps.b);
		color += own_black * dark;
	}
	if (gloves) {
		float hand = abs(UV2.x - 0.5) - glove_from;
		vec3 glove = mix(glove_color, shirt_color * 0.3, cut(0.022 - hand)) * mix(0.75, 1.0, bumps.b);
		color = mix(color, glove, cut(hand));
		rough = mix(rough, 0.8, cut(hand));
		shine = mix(shine, 0.2, cut(hand));
	}
	if (region == 6) {
		// In the shade of the shirt that hangs over them, more when the thigh comes up under it.
		color *= 1.0 - mix(hem_shade, hem_shade_lifted, lifted) * (1.0 - smoothstep(0.0, hem_length * (1.0 + lifted), UV2.y - hem));
	}
	if (own_outfit) {
		// Which way his picture goes on him, taken here on the triangle (as sharp_pictures.py does) and not from TANGENT: the
		// Compatibility renderer gives one TANGENT for a whole body with bones, and his folds were turned inside out.
		vec2 across = dFdx(UV);
		vec2 down = dFdy(UV);
		vec3 along = (dFdx(VERTEX) * down.y - dFdy(VERTEX) * across.y) * sign(across.x * down.y - across.y * down.x);
		along -= NORMAL * dot(NORMAL, along);
		along /= max(length(along), 1e-12);
		vec2 slope = bumps.rg * 2.0 - 1.0;
		NORMAL = normalize(along * slope.x + cross(NORMAL, along) * slope.y + NORMAL * sqrt(max(0.0, 1.0 - dot(slope, slope))));
	}
	// The third number of the slope is found again from the two others.
	NORMAL_MAP = vec3(bumps.rg, 1.0);
	NORMAL_MAP_DEPTH = own_outfit ? 0.0 : relief_depth;
	ALBEDO = color * mix(own_outfit ? 1.0 - own_shade : 0.45, 1.0, COLOR.b);
	ROUGHNESS = rough;
	SPECULAR = shine;
	// The shaded side of him keeps his forms.
	float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = (ALBEDO * shade_fill + black_fill * dark * mix(0.3, 1.0, COLOR.b)) * mix(0.35, 1.4, up);
}
