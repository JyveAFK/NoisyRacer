shader_type spatial;
render_mode cull_back;
// Everything beside the road (RoadSideMesh). COLOR.r is what a face is made of: the number in
// RoadSideMesh.Stuff over 32. UV is metres along the road and metres round the shape, except on
// grass blades, where UV.y runs from 0 at the ground to 1 at the tips.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"
#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"
#include "res://game/shaders/season.gdshaderinc"
#include "res://game/shaders/tunnel.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3);
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.6;
uniform float nearer : hint_range(0.0, 0.1) = 0.02; // As in road.gdshader.
uniform float moor_height = 190.0;
// Drawn whole up to the first distance, gone by the second (m).
uniform vec2 fade = vec2(720.0, 860.0);
// Nothing up to the first distance, whole from the second: for what takes over from something that fades.
uniform vec2 fade_in = vec2(0.0, 0.0);
uniform float lamps_lit : hint_range(0.0, 1.0) = 0.0;

// A big city (CityLook): the writing on its signs, and whether this draws its far blocks, a metre each way: they get their
// size from where they stand, and what they are made of from their own colour.
uniform sampler2D signs : filter_linear_mipmap_anisotropic, hint_default_black;
uniform bool unit_blocks = false;
uniform vec3 flat_top = vec3(0.42, 0.43, 0.43); // Their roofs.
uniform float block_foot = 0.0; // How far they go into the ground (m).

uniform float sea_level = 0.0;
uniform float flowers = 1.0; // How many there are in the long grass, against summer.

group_uniforms colours;
uniform vec3 grass_color : source_color = vec3(0.27, 0.37, 0.12);
uniform vec3 long_grass_color : source_color = vec3(0.46, 0.46, 0.21);
uniform vec3 moor_grass_color : source_color = vec3(0.55, 0.47, 0.25);
uniform vec3 kerb_color : source_color = vec3(0.47, 0.46, 0.44);
uniform vec3 gravel_color : source_color = vec3(0.47, 0.43, 0.37);
uniform vec3 path_color : source_color = vec3(0.27, 0.265, 0.26);
uniform vec3 leaf_color : source_color = vec3(0.11, 0.23, 0.06);
uniform vec3 leaf_light_color : source_color = vec3(0.24, 0.37, 0.10);
uniform vec3 stone_color : source_color = vec3(0.40, 0.39, 0.36);
uniform vec3 lichen_color : source_color = vec3(0.70, 0.71, 0.66);
uniform vec3 metal_color : source_color = vec3(0.30, 0.21, 0.17);
uniform vec3 wood_color : source_color = vec3(0.36, 0.31, 0.25);
uniform vec3 gorse_color : source_color = vec3(0.86, 0.62, 0.05);
uniform vec3 gorse_green_color : source_color = vec3(0.13, 0.21, 0.06);

varying vec3 world_pos;
varying float sun_shade;
varying float dark; // In a tunnel: how little of the daylight is left.
varying flat int stuff;
varying flat vec3 tint_raw; // The colour of its own that this face has (from RENDER on).
varying flat float storeys; // Of a British block far off: above so many are its slates.

// What a great screen shows (at from its upper left corner, 0 to 1): a made-up advert, another every few seconds.
vec3 moving_picture(vec2 at, float own) {
	float clock = TIME / 7.0 + own * 0.37;
	float scene = floor(clock) + own * 17.0;
	float gone = fract(clock);
	vec4 dice = fract(sin(vec4(scene, scene + 3.7, scene + 9.1, scene + 21.3) * 12.9898) * 43758.5453);
	vec3 one = 0.5 + 0.5 * cos(6.2832 * (dice.x + vec3(0.0, 0.33, 0.67)));
	vec3 two = 0.5 + 0.5 * cos(6.2832 * (dice.x + 0.3 + 0.3 * dice.y + vec3(0.0, 0.33, 0.67)));
	vec2 wide = (at - 0.5) * vec2(1.7, 1.0);
	float wave = dice.z < 0.35 ? sin((wide.x + wide.y * 0.6) * 14.0 - TIME * 2.0) : (dice.z < 0.7 ? sin(length(wide) * 22.0 - TIME * 3.0) : sin(wide.x * 5.0 + TIME) + sin(wide.y * 7.0 - TIME * 1.3));
	vec3 picture = mix(one, two, smoothstep(-0.4, 0.4, wave)) * 0.55;
	// Its name comes in from the side: one of the first twenty lying signs.
	float cell = floor(dice.w * 19.99);
	vec2 word = (at - vec2(0.5 + 0.8 * pow(max(1.0 - gone * 5.0, 0.0), 2.0), 0.55)) / vec2(0.84, 0.36) + 0.5;
	if (word.x > 0.0 && word.x < 1.0 && word.y > 0.0 && word.y < 1.0) {
		vec2 there = vec2((mod(cell, 4.0) + word.x) * 0.25, 0.5 + (floor(cell / 4.0) + word.y) / 16.0);
		picture = mix(picture, vec3(1.0), smoothstep(0.3, 0.6, textureLod(signs, there, 1.0).r));
	}
	return picture * smoothstep(0.0, 0.04, gone) * smoothstep(1.0, 0.96, gone);
}

void vertex() {
	stuff = int(COLOR.r * 32.0 + 0.5);
	tint_raw = COLOR.gba;
	storeys = 1000.0;
	if (stuff == 23 && UV.x >= 5.0) { // A flag waves, more the further it is from its pole. Both its faces go the same way.
		float along = UV.x - 5.0;
		VERTEX += NORMAL * sign(dot(NORMAL, vec3(0.31, 0.0, 0.95))) * sin(along * 7.0 - TIME * 4.5 + VERTEX.x + VERTEX.z * 0.7) * 0.3 * along;
	}
	if (unit_blocks) {
		vec3 big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		if (NORMAL.y > 0.5) {
			tint_raw = stuff == 25 ? tint_raw : flat_top;
			stuff = stuff == 25 ? 25 : 12;
			UV = VERTEX.xz * big.xz;
		} else { // As CityMesh._city_wall() has it.
			float side = NORMAL.z > 0.5 ? 0.0 : (NORMAL.x > 0.5 ? 1.0 : (NORMAL.z < -0.5 ? 2.0 : 3.0));
			float along = side == 0.0 ? VERTEX.x * big.x : (side == 1.0 ? -VERTEX.z * big.z : (side == 2.0 ? -VERTEX.x * big.x : VERTEX.z * big.z));
			UV = vec2(side * 256.0 + along, (VERTEX.y * big.y - block_foot) / 3.6);
			if (stuff == 21 && abs(NORMAL.x) > 0.5) {
				stuff = 22;
			} else if (stuff == 29) { // (Whole windows and storeys, as CityMesh.sashes() counts them.)
				float wide = mod(side, 2.0) < 0.5 ? big.x : big.z;
				float high = big.y - block_foot - (mod(round(tint_raw.g * 255.0), 2.0) > 0.5 ? 3.0 : 0.0);
				storeys = max(floor(high / 3.6 + 0.5), 1.0);
				UV.x = side * 256.0 + (along / wide + 0.5) * max(floor(wide / 2.8 + 0.5), 1.0);
				UV.y = (VERTEX.y * big.y - block_foot) / high * storeys;
			}
		}
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

float hash_at(vec2 cell) {
	uvec2 u = uvec2(ivec2(cell));
	uint h = u.x * 1597334677u ^ u.y * 3812015801u;
	h = (h ^ (h >> 15u)) * 2654435769u;
	return float((h ^ (h >> 13u)) & 0xFFFFu) / 65535.0;
}

// Stones laid in rows: how far into a gap between two this is, and a number for the stone in y.
vec2 stones(vec2 at, vec2 size) {
	at /= size;
	float row = floor(at.y);
	at.x += hash_at(vec2(row, 9.0));
	vec2 in_stone = abs(fract(at) - 0.5) * 2.0;
	float pixel = max(fwidth(at.x), fwidth(at.y)) * 2.0;
	float gap = max(smoothstep(0.80 - pixel, 1.0, in_stone.x), smoothstep(0.72 - pixel, 1.0, in_stone.y));
	return vec2(mix(gap, 0.3, smoothstep(0.4, 1.5, pixel)), hash_at(vec2(floor(at.x), row)));
}

// A wall with a window in the middle of every whole square of UV: x counts windows, y storeys. Lit
// windows (by the house's own numbers) are given back in lit_window.
vec3 house_front(vec2 at, vec3 wall, inout float rough, inout float lit_window) {
	if (at.y < 0.0) {
		return wall * 0.75;
	}
	vec2 number = floor(at);
	vec2 off = abs(fract(at) - vec2(0.5, 0.55));
	vec2 pixel = fwidth(at) + 0.0001;
	vec2 frame = smoothstep(vec2(0.23, 0.265) + pixel, vec2(0.23, 0.265) - pixel, off);
	vec2 glass = smoothstep(vec2(0.195, 0.235) + pixel, vec2(0.195, 0.235) - pixel, off);
	float is_frame = frame.x * frame.y;
	// One bar across and one down, which melt away in the distance.
	float bars = max(smoothstep(0.012 + pixel.x, 0.012, off.x), smoothstep(0.012 + pixel.y, 0.012, off.y));
	float is_glass = glass.x * glass.y * (1.0 - bars * smoothstep(0.08, 0.02, max(pixel.x, pixel.y)));
	float own = hash_at(number + vec2(3.0, 17.0));
	vec3 pane = mix(vec3(0.03, 0.04, 0.05), vec3(0.2, 0.25, 0.3), fract(at.y) * (0.4 + 0.6 * own));
	// Curtains at the sides of some.
	pane = mix(pane, vec3(0.55, 0.5, 0.45), step(0.5, own) * smoothstep(0.12, 0.17, off.x) * 0.7);
	lit_window = is_glass * step(0.42, hash_at(number + vec2(11.0, 5.0))) * (0.5 + 0.5 * own);
	rough = mix(rough, 0.25, is_glass);
	return mix(mix(wall, vec3(0.86, 0.86, 0.83), is_frame), pane, is_glass);
}

// 1 within this far of the middle of each whole number, and the right share of it where that is too small to see.
float rows(float at, float half_wide) {
	float pixel = fwidth(at) + 0.0001;
	float here = smoothstep(half_wide + pixel, half_wide - pixel, abs(fract(at) - 0.5));
	return mix(here, min(half_wide * 2.0, 1.0), smoothstep(0.35, 0.9, pixel));
}

// The wall of a British city's building: x counts windows of about 2.8 m, y storeys of about 3.6 m. front is CityLook.Front.
vec3 british_front(vec2 at, vec2 seed, vec3 wall, int front, inout float rough, inout float lit_window) {
	if (at.y < 0.0) {
		return wall * 0.7;
	}
	vec2 number = floor(at);
	vec2 in_cell = fract(at);
	vec2 pixel = fwidth(at) + 0.0001;
	float close = smoothstep(0.12, 0.03, max(pixel.x, pixel.y)); // What is too small further off.
	bool ground = number.y < 0.5;
	bool first = number.y > 0.5 && number.y < 1.5;
	vec3 trim = front == 2 ? vec3(0.62, 0.59, 0.5) : min(wall * 1.12, vec3(0.9));
	if (front == 2) { // Brick, with painted stucco or stone below in some.
		if (ground && hash_at(seed + 2.0) > 0.5) {
			wall = vec3(0.68, 0.65, 0.56);
		} else {
			vec2 brick = stones(at * vec2(2.8, 3.6), vec2(0.23, 0.077));
			wall = mix(wall * (0.82 + 0.32 * brick.y), vec3(0.4, 0.37, 0.32), 0.35 * brick.x * close);
		}
	}
	if (front != 2 && ground) { // Deep lines between the courses.
		wall *= 1.0 - 0.3 * (1.0 - rows(at.y * 7.0, 0.45)) * close;
	}
	// A band over the ground floor, and its shade.
	float band = smoothstep(pixel.y, 0.0, abs(at.y - 1.0) - 0.035);
	wall = mix(wall, trim, band);
	wall *= 1.0 - 0.3 * smoothstep(0.035 + pixel.y, 0.0, abs(at.y - 0.93));
	vec2 window = front == 0 ? vec2(0.2, 0.29) : (front == 1 ? vec2(0.19, first ? 0.36 : 0.27) : vec2(0.18, 0.27));
	vec2 off = in_cell - vec2(0.5, front == 1 && first ? 0.46 : 0.53);
	vec2 far_off = abs(off);
	// The stone round it, or over it in brick, and the sill below.
	vec2 round_it = window + vec2(0.055, 0.045);
	float surround = smoothstep(round_it.x + pixel.x, round_it.x - pixel.x, far_off.x) * smoothstep(round_it.y + pixel.y, round_it.y - pixel.y, far_off.y);
	float over = front == 2 ? step(window.y, off.y) : 1.0;
	float sill = smoothstep(window.x + 0.08 + pixel.x, window.x + 0.08 - pixel.x, far_off.x) * smoothstep(0.018 + pixel.y, 0.018 - pixel.y, abs(off.y + window.y + 0.03));
	vec3 colour = mix(wall, trim, max(surround * over, sill));
	colour *= 1.0 - 0.35 * close * smoothstep(window.x + 0.08 + pixel.x, window.x + 0.08 - pixel.x, far_off.x) * smoothstep(0.02 + pixel.y, 0.0, abs(off.y + window.y + 0.072));
	// White sashes: one bar down and two across, the one in the middle thicker.
	float opening = smoothstep(window.x + pixel.x, window.x - pixel.x, far_off.x) * smoothstep(window.y + pixel.y, window.y - pixel.y, far_off.y);
	vec2 frame = window - vec2(0.022, 0.017);
	float glass = smoothstep(frame.x + pixel.x, frame.x - pixel.x, far_off.x) * smoothstep(frame.y + pixel.y, frame.y - pixel.y, far_off.y);
	float bars = max(smoothstep(0.008 + pixel.x, 0.008, far_off.x), max(smoothstep(0.012 + pixel.y, 0.012, far_off.y), 0.8 * smoothstep(0.006 + pixel.y, 0.006, abs(far_off.y - window.y * 0.5))));
	glass *= 1.0 - bars * close;
	float own = hash_at(number + seed + vec2(3.0, 17.0));
	vec3 pane = mix(vec3(0.025, 0.03, 0.035), vec3(0.17, 0.21, 0.25), in_cell.y * (0.3 + 0.7 * own));
	pane = mix(pane, vec3(0.5, 0.46, 0.4), step(0.55, own) * smoothstep(0.1, 0.14, far_off.x) * 0.6 * close);
	pane *= 1.0 - 0.6 * smoothstep(window.y * 0.65, window.y, off.y); // The wall is thick.
	lit_window = glass * step(0.5, hash_at(number + seed + vec2(11.0, 5.0))) * (0.5 + 0.5 * own);
	colour = mix(colour, vec3(0.72, 0.72, 0.69), opening);
	colour = mix(colour, pane, glass);
	rough = mix(rough, 0.25, glass);
	if (front == 1 && first && hash_at(seed + 9.0) > 0.25) { // A balcony right along, with black iron railings.
		float iron = max(rows(at.x * 13.0, 0.14), smoothstep(0.012 + pixel.y, 0.012, abs(in_cell.y - 0.28)));
		float here = step(in_cell.y, 0.29);
		colour = mix(colour, vec3(0.02), iron * here * 0.9);
		lit_window *= 1.0 - iron * here;
	}
	return colour;
}

// One storey of a famous old building (FamousMesh): x counts its bays, the whole part of y is FamousMesh.Style and the rest
// of it goes from the storey's foot to its top.
vec3 old_front(vec2 at, vec3 wall, inout float rough, inout float lit_window) {
	int style = int(floor(at.y));
	vec2 pixel = fwidth(at) + 0.0001;
	vec2 in_cell = vec2(fract(at.x), at.y - float(style));
	float close = smoothstep(0.12, 0.03, max(pixel.x, pixel.y));
	float across = abs(in_cell.x - 0.5);
	vec3 trim = min(wall * 1.18, vec3(0.9));
	float own = hash_at(vec2(floor(at.x), float(style) + floor(world_pos.y / 3.0)) + floor((world_pos.xz + world_origin) / 40.0));
	// Half the width of the opening, its foot and where its head begins, and how high that is.
	vec4 hole = vec4(0.2, 0.2, 0.84, 0.0);
	if (style == 1) { // A round head.
		hole = vec4(0.2, 0.14, 0.66, 0.2);
	} else if (style == 2) { // A pointed one.
		hole = vec4(0.3, 0.08, 0.58, 0.36);
	} else if (style == 3) { // Wide, between carved panels.
		hole = vec4(0.36, 0.24, 0.8, 0.1);
	} else if (style == 4) { // Small and nearly square.
		hole = vec4(0.17, 0.26, 0.76, 0.0);
	} else if (style == 5) { // In deep courses of stone.
		hole = vec4(0.17, 0.26, 0.74, 0.0);
		wall *= 1.0 - 0.35 * (1.0 - rows(in_cell.y * 8.0, 0.44)) * close;
	} else if (style == 6) { // None: only panels.
		hole = vec4(0.0, 2.0, 2.0, 0.0);
	}
	float up = in_cell.y;
	float head = max(up - hole.z, 0.0) / max(hole.w, 0.0001);
	float wide = hole.x;
	float round_it = hole.x + 0.05;
	if (style == 1 || style == 3) {
		wide *= sqrt(max(1.0 - head * head, 0.0));
		round_it *= sqrt(max(1.0 - head * head * 0.8, 0.0));
	} else if (style == 2) {
		wide *= max(2.0 * sqrt(max(1.0 - 0.75 * head * head, 0.0)) - 1.0, 0.0);
		round_it *= max(2.0 * sqrt(max(1.0 - 0.75 * head * head * 0.86, 0.0)) - 1.0, 0.0);
	}
	float top = hole.z + hole.w;
	float opening = smoothstep(wide + pixel.x, wide - pixel.x, across) * smoothstep(hole.y - pixel.y, hole.y + pixel.y, up) * smoothstep(top + pixel.y, top - pixel.y, up);
	float surround = smoothstep(round_it + pixel.x, round_it - pixel.x, across) * smoothstep(hole.y - 0.05 - pixel.y, hole.y - 0.05 + pixel.y, up) * smoothstep(top + 0.05 + pixel.y, top + 0.05 - pixel.y, up);
	vec3 colour = mix(wall, trim, surround);
	if (style == 0) { // A ledge over it, and its shade.
		float ledge = smoothstep(0.31 + pixel.x, 0.31 - pixel.x, across);
		colour = mix(colour, trim, ledge * smoothstep(0.025 + pixel.y, 0.025 - pixel.y, abs(up - 0.93)));
		colour *= 1.0 - 0.4 * ledge * smoothstep(0.02 + pixel.y, 0.0, abs(up - 0.885));
	}
	if (style == 3 || style == 6) { // Rows of narrow panels in what is no window.
		float panel = rows(at.x * 6.0, 0.36) * rows(style == 3 ? up / 0.24 : up * 3.0, 0.4);
		colour *= mix(1.0, mix(1.06, 0.72, panel), 1.0 - surround);
	}
	// Bars: stone ones in the old windows, thin white ones in the rest.
	float lead = style == 2 || style == 3 ? (style == 2 ? 3.0 : 4.0) : 0.0;
	float bars;
	if (lead > 0.0) {
		float cell = (in_cell.x - 0.5) / hole.x * 0.5 * lead + (style == 2 ? 0.5 : 0.0);
		bars = 1.0 - rows(cell + 0.5 * (style == 2 ? 0.0 : 1.0), 0.41);
		bars = max(bars, 1.0 - rows((up - hole.y) / (hole.z - hole.y) * (style == 2 ? 1.5 : 2.0) + 0.0, 0.46));
	} else {
		bars = max(smoothstep(0.012 + pixel.x, 0.012, across), 1.0 - rows((up - hole.y) / (top - hole.y) * 4.0, 0.46)) * close;
	}
	vec3 pane = mix(vec3(0.03, 0.035, 0.04), vec3(0.15, 0.18, 0.21), up * (0.4 + 0.6 * own));
	pane *= 1.0 - 0.6 * smoothstep(top - 0.16, top, up);
	float glass = opening * (1.0 - bars);
	colour = mix(colour, lead > 0.0 ? wall * 0.72 : vec3(0.66, 0.66, 0.62), opening);
	colour = mix(colour, pane, glass);
	colour *= 1.0 - 0.3 * smoothstep(0.03, 0.0, up) * close;
	lit_window = glass * step(0.45, own) * (0.35 + 0.45 * own);
	rough = mix(rough, 0.3, glass);
	return colour;
}

// The walls of a city's towers. at is metres from the middle of the wall, and storeys. What a building's windows are like
// goes by its colour, of which each has a shade of its own.
vec3 city_front(vec2 at, vec3 wall, vec3 sky, inout float rough, inout vec3 glow) {
	if (at.y < 0.0) {
		return wall * 0.6;
	}
	vec3 number = round(tint_raw * 255.0);
	float own = hash_at(vec2(number.r + number.g * 7.0, number.b));
	float bay = 2.4;
	vec2 pane = vec2(0.47, 0.45); // All glass.
	float chance = hash_at(vec2(floor(at.y), own * 997.0)) > 0.72 ? 0.8 : 0.24; // Some floors work late.
	vec3 light = vec3(0.85, 0.93, 1.0);
	vec3 colour = wall;
	if (stuff == 20) {
		if (own > 0.7) { // Bands right round.
			pane = vec2(0.6, 0.27);
		} else if (own > 0.4) { // A window each.
			bay = 3.0;
			pane = vec2(0.32, 0.3);
		}
	} else if (stuff == 21) { // Balconies: a parapet, and the shade behind it with the windows.
		bay = 3.4;
		pane = vec2(0.36, 0.3);
		at.y += 0.18;
		chance = 0.4;
		light = vec3(1.0, 0.76, 0.45);
		colour = mix(wall, wall * 0.35, rows(at.y, 0.31) * rows(at.x / 6.8 + 0.5, 0.485));
	} else { // The end of a block of flats: hardly any windows.
		bay = 1000.0;
		pane = vec2(0.0006, 0.17);
		chance = 0.4;
		light = vec3(1.0, 0.76, 0.45);
		colour = wall * (1.0 - 0.18 * rows(at.y + 0.5, 0.02));
	}
	vec2 cell = vec2(at.x / bay + (stuff == 22 ? 0.5 : 0.0), at.y);
	if (stuff == 22) { // (Its middle is at a whole number of 256 metres.)
		cell.x = (at.x - 256.0 * floor(at.x / 256.0 + 0.5)) / bay + 0.5;
	}
	float glass = rows(cell.x, pane.x) * rows(cell.y, pane.y);
	vec2 window = floor(cell);
	float shade = hash_at(window + vec2(own * 311.0, 4.0));
	float far = smoothstep(0.35, 0.9, max(fwidth(cell.x), fwidth(cell.y)));
	float lit = mix(step(1.0 - chance, hash_at(window + vec2(floor(own * 511.0), 71.0))), chance, far);
	colour = mix(colour, sky * mix(0.7 + 0.6 * shade, 1.0, far), glass);
	rough = mix(rough, 0.2, glass);
	glow += light * lit * glass * (0.35 + 0.65 * mix(shade, 0.5, far)) * 0.6 * lamps_lit;
	return colour;
}

void fragment() {
	dark = 0.0;
	vec3 tint = pow(tint_raw, vec3(2.2));
	float lit_window = 0.0;
	vec3 glow = vec3(0.0);
	vec2 world_xz = world_pos.xz + world_origin;
	float fine = texture(detail_noise, UV / 2.2).r;
	float mid = texture(detail_noise, world_pos.xz / 9.0).r;
	float broad = texture(detail_noise, world_pos.xz / 90.0).r;
	float moor = smoothstep(moor_height - 30.0, moor_height + 40.0, world_pos.y);
	vec3 grass = mix(mix(source_light(grass_color), source_light(long_grass_color), clamp(mid * 0.6 + broad * 0.6 - 0.2, 0.0, 1.0)), source_light(moor_grass_color), moor * 0.8);
	vec3 colour = vec3(1.0, 0.0, 1.0);
	float rough = 0.95;
	if (stuff == 0) {
		colour = grass * (0.65 + 0.6 * fine);
	} else if (stuff == 1) {
		colour = source_light(kerb_color) * (0.8 + 0.35 * fine) * (1.0 - 0.45 * smoothstep(0.97, 1.0, abs(fract(UV.x / 0.9) - 0.5) * 2.0));
		if (tint_raw.r > 0.5) { // Painted: one stone white, the next black. Far off the two run together.
			float at = UV.x / 1.8;
			float pixel = fwidth(at);
			float block = clamp((0.25 - abs(fract(at) - 0.5)) / max(pixel, 0.0001) + 0.5, 0.0, 1.0);
			colour = mix(vec3(0.035), vec3(0.82, 0.82, 0.79), mix(block, 0.5, smoothstep(0.35, 0.9, pixel))) * (0.85 + 0.25 * fine);
			rough = 0.7;
		}
	} else if (stuff == 2) {
		colour = source_light(path_color) * (0.8 + 0.4 * fine) * (0.9 + 0.2 * broad);
	} else if (stuff == 3) {
		float leaves = texture(detail_noise, UV / 0.8).r * 0.6 + fine * 0.4;
		colour = mix(source_light(leaf_color), source_light(leaf_light_color), smoothstep(0.3, 0.7, leaves + (broad - 0.5) * 0.5)) * (0.75 + 0.8 * leaves);
	} else if (stuff == 4) {
		vec2 stone = stones(UV + vec2(0.0, fine * 0.05), vec2(0.44, 0.21));
		colour = source_light(stone_color) * (0.7 + 0.5 * stone.y) * (0.8 + 0.4 * fine);
		colour = mix(colour, source_light(lichen_color), smoothstep(0.62, 0.8, mid * 0.6 + fine * 0.4) * 0.5);
		colour *= 1.0 - 0.6 * stone.x;
	} else if (stuff == 5) {
		float spots = texture(detail_noise, UV / 1.3 + 0.37).r;
		colour = mix(source_light(stone_color) * 0.75, source_light(lichen_color), smoothstep(0.45, 0.62, spots * 0.7 + mid * 0.3)) * (0.7 + 0.5 * fine);
	} else if (stuff == 6) {
		colour = source_light(metal_color) * (0.7 + 0.6 * fine);
		rough = 0.7;
	} else if (stuff == 7) {
		colour = source_light(wood_color) * (0.75 + 0.5 * fine);
	} else if (stuff == 8 || stuff == 11) { // Blades: pointed, each its own height and lean.
		float across = UV.x * (stuff == 8 ? 26.0 : 9.0);
		float pixel = fwidth(across);
		float blade = floor(across);
		float tall = 0.45 + 0.55 * hash_at(vec2(blade, 3.0));
		float lean = (hash_at(vec2(blade, 5.0)) - 0.5) * 0.7 * UV.y;
		float half_wide = 0.5 * (1.0 - UV.y / tall);
		float cover = half_wide - abs(fract(across) - 0.5 + lean * 0.5);
		// Far off a blade is thinner than a pixel: a softer edge that keeps the same amount of grass.
		if (mix(cover, tall * 0.6 - UV.y, smoothstep(0.5, 1.2, pixel)) < 0.0) {
			discard;
		}
		colour = (stuff == 8 ? grass * (0.55 + 0.75 * UV.y) : mix(source_light(leaf_color), source_light(leaf_light_color), UV.y) * 1.2) * (0.8 + 0.4 * hash_at(vec2(blade, 7.0)));
		// A few flowers at the tips.
		float flower = stuff == 11 ? 0.0 : step(1.0 - 0.035 * flowers, hash_at(vec2(blade, 11.0))) * step(tall * 0.68, UV.y);
		colour = mix(colour, hash_at(vec2(blade, 13.0)) > 0.4 ? vec3(0.85, 0.72, 0.12) : vec3(0.88, 0.88, 0.84), flower * (1.0 - moor));
	} else if (stuff == 9) {
		float bloom = texture(detail_noise, world_xz / 2.7 + world_pos.y * 0.31).r * 0.4 + texture(detail_noise, world_xz / 0.35 + world_pos.y * 2.3).r * 0.6;
		colour = mix(source_light(gorse_green_color), source_light(gorse_color), smoothstep(0.34, 0.62, bloom)) * (0.7 + 0.5 * fine);
	} else if (stuff == 12) { // Plaster and paint.
		colour = tint * (0.88 + 0.2 * fine);
		rough = 0.8;
	} else if (stuff == 13) {
		colour = house_front(UV, tint * (0.88 + 0.2 * fine), rough, lit_window);
	} else if (stuff == 14) { // Rows of tiles or slates.
		vec2 tile = vec2(UV.x / 0.3, UV.y / 0.26);
		float row = floor(tile.y);
		float pixel = max(fwidth(tile.y), fwidth(tile.x));
		float each = mix(hash_at(vec2(floor(tile.x + 0.5 * mod(row, 2.0)), row)), 0.5, smoothstep(0.4, 1.2, pixel));
		float edge = mix(smoothstep(0.25, 0.0, fract(tile.y)), 0.12, smoothstep(0.3, 1.0, pixel));
		colour = tint * (0.8 + 0.35 * each) * (1.0 - 0.45 * edge) * (0.85 + 0.3 * mid);
		rough = 0.75;
	} else if (stuff == 15) { // Arrows that point along UV.x.
		float across = UV.x + abs(UV.y - 0.5);
		float pixel = fwidth(across);
		float stripe = abs(fract(across) - 0.5) * 2.0;
		colour = mix(vec3(0.03), vec3(0.88), smoothstep(0.5 - pixel, 0.5 + pixel, stripe));
		rough = 0.5;
	} else if (stuff == 16) { // Flowers: round heads on green, thicker towards the top.
		vec2 cell = vec2(UV.x * 7.0, UV.y * 4.0);
		cell.x += 0.5 * mod(floor(cell.y), 2.0);
		vec2 number = floor(cell);
		vec2 off = fract(cell) - 0.5 - (vec2(hash_at(number), hash_at(number + 31.0)) - 0.5) * 0.4;
		float head = length(off) - 0.3 - 0.12 * hash_at(number + 7.0);
		float top = 0.7 + 0.3 * hash_at(vec2(floor(UV.x * 7.0), 21.0));
		if (UV.y > top) {
			discard;
		}
		bool bloom = head < 0.0 && UV.y > 0.3 && hash_at(number + 3.0) > 0.3;
		if (!bloom && fract(UV.x * 23.0) > 1.15 - UV.y * 0.8 && fwidth(UV.x) < 0.03) {
			discard;
		}
		colour = bloom ? tint * (0.75 + 0.4 * hash_at(number + 5.0)) : mix(source_light(leaf_color), source_light(leaf_light_color), UV.y) * (0.6 + 0.8 * fine);
	} else if (stuff == 17) { // Gravel: small stones, scattered where UV.y nears 0.
		vec2 at = world_xz / 0.075;
		float pixel = max(length(dFdx(at)), length(dFdy(at)));
		float clumps = texture(detail_noise, world_xz / 1.7).r;
		float stone = 0.5;
		float gap = 0.0;
		if (pixel < 1.0) { // Round stones: the nearest of those in the squares about.
			float nearest = 9.0;
			for (int one = 0; one < 9; one++) {
				vec2 square = floor(at) + vec2(float(one % 3 - 1), float(one / 3 - 1));
				float number = hash_at(square);
				float far = length(at - square - 0.2 - 0.6 * vec2(number, hash_at(square + 17.0)));
				if (far < nearest) {
					nearest = far;
					stone = hash_at(square + 5.0);
				}
			}
			gap = smoothstep(0.35, 0.75, nearest);
		}
		float distant = smoothstep(0.3, 0.95, pixel);
		if (UV.y < 0.995 && UV.y < 0.15 + 0.85 * mix(mix(stone, clumps, 0.55), clumps, distant)) {
			discard;
		}
		colour = source_light(gravel_color) * mix((0.72 + 0.6 * stone) * (1.0 - 0.45 * gap), 0.92, distant) * (0.7 + 0.35 * mid + 0.3 * clumps);
	} else if (stuff == 18) { // Blocks of paving, laid in a ring.
		vec2 stone = stones(UV, vec2(0.62, 0.42));
		colour = mix(vec3(0.42, 0.25, 0.19), vec3(0.45, 0.40, 0.34), stone.y) * (0.75 + 0.45 * fine) * (1.0 - 0.45 * stone.x);
	} else if (stuff == 19) { // Courses of brick, darker and lighter in bands where it was weathered.
		vec2 brick = stones(UV, vec2(0.23, 0.077));
		float weather = texture(detail_noise, vec2(UV.x * 0.02 + world_pos.x * 0.004, world_pos.y * 0.035)).r;
		colour = tint * (0.78 + 0.35 * brick.y) * (0.7 + 0.6 * weather) * (0.88 + 0.24 * mid);
		colour = mix(colour, vec3(0.42, 0.38, 0.33), 0.45 * brick.x);
	} else if (stuff >= 20 && stuff <= 22) {
		// What the glass shows: the sky, brighter the higher it looks and the flatter it is looked at.
		float up = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y;
		vec3 sky = mix(vec3(0.05, 0.075, 0.095), vec3(0.24, 0.36, 0.48), smoothstep(-0.15, 0.75, up) * 0.7 + 0.3 * pow(1.0 - abs(dot(VIEW, NORMAL)), 3.0));
		colour = city_front(UV, tint, sky, rough, glow);
	} else if (stuff == 29) { // A British city's fronts: windows as a house has them, on all four sides. Far off they run together.
		vec3 number = round(tint_raw * 255.0);
		float far = smoothstep(0.3, 0.8, max(fwidth(UV.x), fwidth(UV.y)));
		vec3 wall = tint * (0.88 + 0.2 * fine);
		colour = mix(british_front(UV, vec2(number.r + number.g * 7.0, number.b), wall, int(number.b) & 3, rough, lit_window), mix(wall, vec3(0.19, 0.2, 0.21), 0.26), far);
		lit_window = mix(lit_window, 0.08, far);
		if (UV.y > storeys) { // Its roof, far off. Near by it has a real one.
			colour = pow(vec3(0.3, 0.32, 0.36), vec3(2.2)) * (0.85 + 0.3 * mid);
			lit_window = 0.0;
		}
	} else if (stuff == 23) { // Signs: CityLook.Sign is the whole part of UV.x.
		int mode = int(floor(UV.x));
		vec3 film = mode == 4 ? moving_picture(vec2(fract(UV.x), UV.y), tint_raw.r * 255.0) : vec3(0.0);
		float ink = texture(signs, vec2(fract(UV.x), UV.y)).r;
		if (mode == 5) { // The Union Flag, 60 wide and 30 high: at is from its middle.
			vec2 at = vec2((UV.x - 5.0) / 0.99 - 0.5, UV.y - 0.5) * vec2(60.0, 30.0);
			float down = (at.y + at.x * 0.5) * 0.8944; // From the diagonal that comes down from the pole, and from the other.
			float rise = (at.y - at.x * 0.5) * 0.8944;
			vec3 red = vec3(0.56, 0.008, 0.03);
			colour = vec3(0.0, 0.017, 0.14);
			colour = min(abs(down), abs(rise)) < 3.0 ? vec3(0.82) : colour;
			// (The red ones are not in the middle of the white: always the half further on, against the clock.)
			colour = (down * sign(at.x) > 0.0 && abs(down) < 2.0) || (rise * sign(at.x) > 0.0 && abs(rise) < 2.0) ? red : colour;
			float cross_off = min(abs(at.x), abs(at.y));
			colour = cross_off < 5.0 ? vec3(0.82) : colour;
			colour = cross_off < 3.0 ? red : colour;
			colour *= 0.88 + 0.12 * sin((UV.x - 5.0) * 7.0 - TIME * 4.5 + 1.2);
			glow = colour * 0.1 * lamps_lit;
		} else if (mode == 1) { // Neon.
			colour = mix(vec3(0.02, 0.02, 0.025), tint, ink);
			glow = tint * ink * mix(0.5, 3.4, lamps_lit) + tint * 0.05 * lamps_lit;
		} else if (mode == 4) { // A great screen: bright by day too.
			colour = film * 0.15;
			glow = film * mix(1.1, 2.6, lamps_lit);
		} else if (mode == 2) {
			colour = mix(vec3(0.85), tint * 0.7, ink);
			glow = colour * 0.9 * lamps_lit;
		} else {
			colour = mix(tint, vec3(0.92), ink);
			glow = colour * (mode == 3 ? 0.12 : 0.95) * lamps_lit;
		}
		rough = 0.45;
	} else if (stuff == 24) { // Shop windows: UV in metres. Each shop has its own light.
		float shop = floor(UV.x / 4.5);
		float kind = hash_at(vec2(shop, floor(tint_raw.r * 255.0 + tint_raw.b * 97.0)));
		float frame = max(1.0 - rows(UV.x / 1.5, 0.475), 1.0 - rows(UV.y / 3.4, 0.47));
		float goods = texture(detail_noise, vec2(UV.x, UV.y * 1.7) / 14.0 + kind).r;
		vec3 light = mix(vec3(1.0, 0.72, 0.42), vec3(0.85, 0.95, 1.0), step(0.45, kind)) * (0.35 + 1.1 * smoothstep(0.35, 0.65, goods));
		colour = mix(mix(vec3(0.06, 0.07, 0.08), light, 0.16), vec3(0.2), frame);
		glow = light * (1.0 - frame) * (kind > 0.87 ? 0.05 : 1.0) * mix(0.12, 1.1, lamps_lit);
		rough = 0.25;
	} else if (stuff == 25) { // Lamps. Pure red ones blink, for aircraft.
		bool red = tint_raw.r > 0.99 && tint_raw.g < 0.01;
		colour = tint * 0.6;
		glow = tint * lamps_lit * (red ? 5.0 * smoothstep(-0.2, 0.5, sin(TIME * 3.1)) : 2.2);
	} else if (stuff == 26) { // Ribbed sheets, with a row of windows near the top.
		float rib = rows(UV.x / 0.9, 0.42);
		colour = tint * (0.84 + 0.16 * rib) * (0.92 + 0.16 * mid);
		rough = 0.6;
	} else if (stuff == 27) { // Inside a tunnel: UV.x from its nearest mouth, UV.y from the tarmac out, up and in.
		float up = UV.y - 1.35;
		vec3 panel = vec3(0.74, 0.75, 0.70) * (1.0 - 0.25 * (1.0 - rows(UV.x / 2.0, 0.49))) * (1.0 - 0.2 * (1.0 - rows(up / 1.5, 0.485)));
		colour = up < 0.0 ? vec3(0.30, 0.30, 0.29) : (up < 3.0 ? panel : vec3(0.34, 0.33, 0.31));
		colour = mix(colour, vec3(0.12, 0.30, 0.42), step(abs(up - 1.05), 0.16));
		colour *= 0.85 + 0.3 * texture(detail_noise, vec2(UV.x, UV.y) / 7.0).r;
		dark = tunnel_dark(UV.x);
		glow = colour * tunnel_light(UV.x);
		rough = 0.5;
	} else if (stuff == 30) { // Famous old buildings.
		float grain = texture(detail_noise, vec2(world_pos.x + world_pos.z, world_pos.y) / 2.2).r;
		colour = old_front(UV, tint * (0.86 + 0.24 * grain), rough, lit_window);
	} else if (stuff == 31) { // Iron railings with gilded tips: UV.x in metres, UV.y from their foot to their top.
		float bar = max(rows(UV.x / 0.17, 0.13), max(step(abs(UV.y - 0.08), 0.02), step(abs(UV.y - 0.82), 0.02)));
		if (bar < 0.05 + 0.9 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) {
			discard;
		}
		colour = UV.y > 0.88 ? vec3(0.62, 0.42, 0.09) : vec3(0.02);
		rough = 0.5;
	} else if (stuff == 28) { // Always lit.
		colour = tint * 0.5;
		glow = tint * 1.9;
	} else {
		colour = vec3(0.8, 0.78, 0.7);
		glow = vec3(1.0, 0.8, 0.5) * 3.0 * lamps_lit;
	}
	EMISSION = scene_colour(glow + vec3(1.0, 0.72, 0.38) * 0.9 * lit_window * lamps_lit);
	bool hard = stuff == 1 || stuff == 2 || stuff == 17 || stuff == 18; // Kerbs, paths, gravel and paving.
	if (hard || stuff == 14) {
		colour *= mix(1.0, 0.7, road_wet);
		rough = mix(rough, 0.4, road_wet);
	}
	if (snow_lie.x > 0.0 && stuff != 1 && stuff != 10 && stuff != 15 && stuff < 27) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		if (stuff == 8 || stuff == 11 || stuff == 16) { // Upright blades and twigs: on their tips.
			up = 0.35 + 0.5 * UV.y;
		}
		// Paths are cleared, more or less. Leaves and stone let it through here and there.
		float snow = snow_here(world_pos.y - sea_level, up, mid * 0.4 + broad * 0.3 + fine * 0.3, hard ? -0.35 : 0.2);
		colour = mix(colour, SNOW_COLOUR * (0.88 + 0.24 * fine), snow * 0.94);
	}
	// Thins out in a pattern of dots instead of vanishing at once.
	float gone = smoothstep(fade.x, fade.y, length(VERTEX));
	float dots = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (gone > 0.0 && dots < gone) {
		discard;
	}
	if (fade_in.y > 0.0 && dots >= smoothstep(fade_in.x, fade_in.y, length(VERTEX))) {
		discard;
	}
	ALBEDO = scene_colour(colour) * (1.0 - 0.8 * dark);
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade * (1.0 - dark) : 1.0 + 4.0 * dark; // (A bike's headlight stays as it was.)
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
}
