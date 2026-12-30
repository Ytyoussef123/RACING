// Cloth, for both shaders of the footballers (footballer.gdshader, footballer_photo.gdshader): how it hangs and swings, the
// folds that come and go with his movements, and how it takes the light. Numbers: data/config/body.json (cloth_*), set by
// BodyDress. What his body does: ClothSway and ClothFolds.

const int PART_SHIRT = 0;
const int PART_SLEEVE = 1;
const int PART_SHORTS = 2;
const int PART_SOCK = 3;
// Pixels of cloth_folds.png, and how many meters of cloth it covers from top to bottom.
const float FOLDS_SIZE_LIVE = 512.0;
const float FOLDS_TALL = 0.55;

// Where the loose cloth goes (meters, body axes): the shirt, and the shorts on each thigh; how much it ripples (meters).
uniform vec3 sway = vec3(0.0);
uniform vec3 hang_left = vec3(0.0);
uniform vec3 hang_right = vec3(0.0);
uniform float flutter = 0.0;
// How his hips and his two thighs are turned (body axes): x to his left, for a thigh outside; y up along it; z ahead.
uniform mat3 cloth_trunk = mat3(1.0);
uniform mat3 cloth_thigh_left = mat3(1.0);
uniform mat3 cloth_thigh_right = mat3(1.0);
// 0..1: left arm up, right arm up; how far he leans to his left and ahead (-1..1).
uniform vec4 cloth_arms = vec4(0.0);
// How far his chest is turned from his hips (-1..1), left and right thigh lifted, how fast he runs (0..1).
uniform vec4 cloth_legs = vec4(0.0);
// tools/players/cloth_folds.py: slope and height of long pulled folds (r, g) and of short pressed ones (b, a).
uniform sampler2D cloth_folds : filter_linear_mipmap, repeat_enable;
// How steep these folds are, how much light and shade they bring, and the same for the grain of the cloth itself.
uniform float live_slope = 0.5;
uniform float live_shade = 0.6;
uniform float cloth_grain = 0.12;
// How far the light goes round a fold, and the soft bright edge of the fibers.
uniform float cloth_soft = 0.35;
uniform float cloth_fuzz = 0.5;
// The light on its shaded side: without it dark cloth is one black shape there. By night less (night.json).
uniform float cloth_fill = 0.6;
// How dark the hollows between the folds are, how much paler their tops.
uniform float cloth_hollow = 0.6;
uniform float cloth_top = 0.7;

// Where he is on cloth_folds.png: how far round him, counted from two places (once round, one of them jumps), and down.
// w: how much the cloth looks up. (In one: a phone carries few numbers from the points to the pixels.)
varying vec4 cloth_at;
// How much there is of the pulled and the pressed folds, and the slope of the ripples.
varying vec4 cloth_live;
// What is seen here, for light(): x how much of it is cloth, y how much light the rest sends back like a mirror.
varying vec2 cloth_seen;

// The loose cloth of one point. `round`: how far round his trunk, or his limb (0..1, 0.5 in front or outside; 2 more on the
// right limb); `down`: meters along it (shirt, shorts: below the neck); `loose`: how freely it moves (0..1). For cloth_at and
// cloth_live: `at`, `live`.
void cloth_moves(inout vec3 vertex, vec3 normal, int part, float round, float down, float loose, out vec3 at, out vec4 live) {
	bool right = round > 1.5;
	float turn = right ? round - 2.0 : round;
	// Shirt: 1 on his left, 1 in front. Limbs: 1 in front, 1 outside.
	float beside = sin((turn - 0.5) * TAU);
	float ahead = cos((turn - 0.5) * TAU);
	float pulled = 0.0;
	float pressed = 0.0;
	float shear = 0.0;
	vec3 goes = sway;
	// Which way is off the body here. Not from the normal: at a hem it turns inside, and the edge would go into waves.
	vec3 off = normal;
	if (part == PART_SHIRT) {
		off = cloth_trunk * vec3(beside, 0.0, ahead);
		float arm = mix(cloth_arms.y, cloth_arms.x, smoothstep(-0.6, 0.6, beside));
		float waist = smoothstep(0.12, 0.34, down) * (1.0 - smoothstep(0.56, 0.72, down));
		pulled = 0.4 + 0.2 * cloth_legs.w + 0.8 * arm * (1.0 - smoothstep(0.2, 0.7, down)) * (0.4 + 0.6 * abs(beside)) + 0.5 * abs(cloth_legs.x);
		pressed = 0.3 * smoothstep(0.15, 0.5, down) + waist * 1.1 * (max(0.0, cloth_arms.z * beside) + max(0.0, cloth_arms.w * ahead));
		shear = down * (0.7 * (cloth_arms.x - cloth_arms.y) + 0.9 * cloth_legs.x);
	} else if (part == PART_SLEEVE) {
		float arm = right ? cloth_arms.y : cloth_arms.x;
		pulled = 0.35 + 0.3 * arm;
		pressed = 0.25 + 0.7 * arm * smoothstep(-0.4, 0.6, ahead) * (1.0 - smoothstep(0.06, 0.2, down));
	} else if (part == PART_SHORTS) {
		float thigh = right ? cloth_legs.z : cloth_legs.y;
		goes = right ? hang_right : hang_left;
		off = (right ? cloth_thigh_right : cloth_thigh_left) * vec3(ahead, 0.0, beside);
		pulled = 0.4 + 0.5 * abs(thigh);
		pressed = 0.15 + 0.9 * max(0.0, thigh) * smoothstep(-0.3, 0.7, beside) * (1.0 - smoothstep(0.7, 0.85, down));
		shear = down * thigh * 0.5;
	}
	float tiles = part == PART_SHIRT ? 2.0 : 1.0;
	at = vec3(turn * tiles + shear, (turn < 0.5 ? turn + 1.0 : turn) * tiles + shear, down / FOLDS_TALL);
	at += right ? vec3(0.37, 0.37, 0.21) : vec3(0.0);
	live = vec4(pulled, pressed, 0.0, 0.0) * (part == PART_SOCK ? 0.0 : 1.0);
	if (loose > 0.0) {
		// Ripples run down the cloth as he runs.
		float first = turn * TAU * 3.0 + down * 9.0 - TIME * 11.0;
		float second = turn * TAU * 2.0 - down * 14.0 + TIME * 7.0;
		float high = loose * flutter;
		live.zw = high * (cos(first) * vec2(17.0, 9.0) + 0.6 * cos(second) * vec2(11.0, -14.0));
		// Cloth goes away from the body freely, but hardly into it.
		vec3 away = goes - off * min(dot(goes, off), 0.0) * 0.85;
		vertex += loose * away + off * high * (1.0 + sin(first) + 0.6 * sin(second));
	}
}

// The normal on cloth that goes up by `slope` along two axes (meters), without stored tangents: a step of one pixel to
// the right goes `at_x` in space and `ux` along the axes, a step down `at_y` and `uy`.
vec3 relief(vec3 normal, vec3 at_x, vec3 at_y, vec2 ux, vec2 uy, vec2 slope) {
	vec3 across = cross(at_y, normal);
	vec3 along = cross(normal, at_x);
	vec3 right = across * ux.x + along * uy.x;
	vec3 down = across * ux.y + along * uy.y;
	float size = sqrt(max(max(dot(right, right), dot(down, down)), 1e-20)) * sign(dot(at_x, across));
	return normalize(normal - (right * slope.x + down * slope.y) / size);
}

// The folds that are there now: the normal on them; `high` (0..1, 0.5 flat) goes up and down with them.
vec3 cloth_folded(vec3 normal, vec3 at, float worn, inout float high) {
	vec3 step_x = dFdx(cloth_at.xyz);
	vec3 step_y = dFdy(cloth_at.xyz);
	vec3 at_x = dFdx(at);
	vec3 at_y = dFdy(at);
	// Skin, hair and shoes: nothing to read.
	if (worn < 0.02) {
		return normal;
	}
	bool one = abs(step_x.x) + abs(step_y.x) <= abs(step_x.y) + abs(step_y.y);
	vec2 ux = vec2(one ? step_x.x : step_x.y, step_x.z);
	vec2 uy = vec2(one ? step_y.x : step_y.y, step_y.z);
	vec2 here = vec2(one ? cloth_at.x : cloth_at.y, cloth_at.z);
	float small = 0.5 * log2(max(max(dot(ux, ux), dot(uy, uy)), 1e-12) * FOLDS_SIZE_LIVE * FOLDS_SIZE_LIVE);
	vec4 fold = textureLod(cloth_folds, here, small) * 2.0 - 1.0;
	// The same picture, much smaller: the grain of the cloth, seen from near only.
	vec4 grain = vec4(0.0);
	if (small < 2.0) {
		grain = (textureLod(cloth_folds, here * 13.0, small + 3.7) * 2.0 - 1.0) * min(1.0, 2.0 - small);
	}
	high += 0.5 * live_shade * worn * (fold.g * cloth_live.x + fold.a * cloth_live.y) + cloth_grain * worn * (grain.g + grain.a);
	vec2 slope = live_slope * vec2(fold.r * cloth_live.x, fold.b * cloth_live.y) + cloth_grain * grain.rb + cloth_live.zw;
	return relief(normal, at_x, at_y, ux, uy, slope * worn);
}

// How light the cloth is there. `high`: 0 deep between two folds, 0.5 flat, 1 on top of one. `pale` (0..1): pale cloth sends
// light from fold to fold, its hollows are never as dark as those of black cloth.
float fold_light(float high, float pale) {
	float more = clamp(2.0 * high - 1.0, -1.0, 1.0);
	return 1.0 + more * (more < 0.0 ? cloth_hollow : cloth_top) * (1.0 - 0.65 * pale);
}

// One light, the same on a phone and on a computer. Cloth has no point of light like plastic: it is lit softly round its
// folds, and its fibers catch a little light where it turns away. Skin, hair and shoes: a matte color and a point of light.
void cloth_light_on(vec3 normal, vec3 light, vec3 view, vec3 much, float roughness, float amount, inout vec3 diffuse, inout vec3 mirror) {
	float worn = cloth_seen.x;
	float facing = dot(normal, light);
	float soft = cloth_soft * worn;
	float lit = clamp((facing + soft) / (1.0 + soft), 0.0, 1.0);
	float away = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	diffuse += much / PI * lit * (1.0 + worn * cloth_fuzz * away * away * away);
	vec3 between = normalize(light + view);
	float a = max(roughness * roughness, 0.02);
	float at = clamp(dot(normal, between), 0.0, 1.0);
	float d = (at * a * a - at) * at + 1.0;
	float turned = dot(light, between);
	float point = a * a / (PI * d * d) * 0.25 / max(0.1, turned * turned * (roughness + 0.5));
	mirror += much * clamp(facing, 0.0, 1.0) * point * 0.16 * cloth_seen.y * cloth_seen.y * amount;
}
