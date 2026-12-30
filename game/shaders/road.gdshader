shader_type spatial;
// The tarmac and its paint. UV.x is metres across from the middle, UV.y metres along the road;
// COLOR says what is there: r how worn it is, g the middle line (RoadPaint.Middle over 4), b 1 where people
// live (0.25 and 0.75 instead of 0 and 1 on a red road), a 1 where it is painted at all (junctions have their lines on top: road_marks.gdshader).

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"
#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"
#include "res://game/shaders/season.gdshaderinc"
#include "res://game/shaders/tunnel.gdshaderinc"

// UV2.x is how much wider than usual it is on each side (m): the middle is then painted on top as well. UV2.y
// counts up over the last metres of a road that ends by itself, to "ending" at its end.
// Below 0 it is in a tunnel: so many metres in from the nearest mouth.

uniform vec3 tarmac_color : source_color = vec3(0.20, 0.20, 0.21);
uniform vec3 worn_color : source_color = vec3(0.29, 0.285, 0.28);
uniform vec3 red_color : source_color = vec3(0.44, 0.17, 0.145);
uniform vec3 red_worn_color : source_color = vec3(0.5, 0.25, 0.22);
uniform vec3 paint_color : source_color = vec3(0.86, 0.86, 0.83);
uniform vec3 yellow_color : source_color = vec3(0.86, 0.66, 0.10);
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3);
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.6;
uniform float half_width = 3.75;
uniform float ending = 8.0;
uniform bool city = false; // Lines as in Japan (CityLook): white along the edges, and a yellow one in the middle that nobody crosses.
// The grass in the middle of a dual carriageway: its colour from afar, where its kerbs and blades are not drawn.
uniform vec3 grass_color : source_color = vec3(0.27, 0.37, 0.12);
// Drawn this share nearer than it is once it is far off, so that the coarser ground there does not
// hide it. It stays at the same spot on the screen.
uniform float nearer : hint_range(0.0, 0.1) = 0.02;

varying vec3 world_pos;
varying float sun_shade;
varying float dark; // In a tunnel: how little of the daylight is left.

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

// A painted line's cover, softened to a pixel, and thinner than one when far away.
float line(float off, float half_line, float pixel) {
	return clamp((half_line - off) / pixel + 0.5, 0.0, 1.0) * min(1.0, half_line * 2.0 / pixel);
}

void fragment() {
	dark = UV2.y < 0.0 ? tunnel_dark(-UV2.y) : 0.0;
	float across = UV.x;
	float pixel = max(fwidth(UV.x), 0.002);
	float grain = texture(detail_noise, world_pos.xz / 3.0).r;
	float patches = texture(detail_noise, vec2(UV.x / 40.0, UV.y / 260.0)).r;
	// Two worn wheel tracks in each lane.
	float track = smoothstep(0.55, 0.15, abs(abs(abs(across) - UV2.x - half_width * 0.5) - 0.75));
	bool dual = COLOR.g > 0.625 && COLOR.g < 0.875;
	bool taper = COLOR.g >= 0.875;
	float from_grass = abs(across) - (UV2.x - half_width); // Each side of a dual carriageway is two half_widths wide.
	if (dual) {
		track = smoothstep(0.55, 0.15, abs(abs(abs(from_grass - half_width) - half_width * 0.5) - 0.75));
	}
	bool red = abs(COLOR.b - 0.5) < 0.35;
	vec3 colour = mix(source_light(red ? red_color : tarmac_color), source_light(red ? red_worn_color : worn_color), clamp(0.15 + (track * 0.45 + (patches - 0.5) * 1.3) * COLOR.r, 0.0, 1.0));
	colour *= 0.82 + 0.36 * grain;
	float to_end = UV2.y > 0.0 ? ending - UV2.y : 1000.0;
	float from_edge = min(half_width + UV2.x - abs(across), to_end); // So the lines go round its end.
	from_edge = dual ? min(from_edge, max(from_grass, 0.0)) : from_edge;
	float built_up = step(0.5, COLOR.b);
	// White along the edges, or two yellow lines where people live. The sizes are RoadPaint's.
	pixel = max(pixel, UV2.y > 0.0 ? fwidth(UV2.y) : 0.0);
	// A dual carriageway has white ones everywhere, a little thicker.
	bool sides = dual || taper;
	float yellows = sides || city ? 0.0 : built_up;
	float white = line(abs(from_edge - 0.28), sides ? 0.075 : 0.06, pixel) * (1.0 - yellows);
	float yellow = max(line(abs(from_edge - 0.2), 0.04, pixel), line(abs(from_edge - 0.37), 0.04, pixel)) * yellows;
	// The middle: 3 m dashes and 6 m gaps, the other way round before a hazard, both shorter where
	// people live; or two whole lines.
	float middle = 0.0;
	if (sides) {
		// Between the two lanes of each side: 2 m dashes and 7 m gaps, or 1 m and 5 m where people live
		// (RoadPaint.VC2_LANE_DASH).
		float share = mix(2.0 / 9.0, 1.0 / 6.0, built_up);
		float dash = mix(step(fract(UV.y / mix(9.0, 6.0, built_up)), share), share, smoothstep(2.0, 6.0, fwidth(UV.y)));
		float lane = dual ? from_grass - half_width : abs(across) - (half_width + UV2.x) * 0.5;
		middle = line(abs(lane), 0.055, pixel) * dash * smoothstep(1.4, 1.6, UV2.x);
		middle = taper ? max(middle, line(abs(abs(across) - 0.1475), 0.06, pixel)) : middle;
	} else if (COLOR.g > 0.375) {
		middle = line(abs(abs(across) - 0.1475), 0.06, pixel);
	} else {
		float share = COLOR.g > 0.125 ? 2.0 / 3.0 : 1.0 / 3.0;
		float dash = step(fract(UV.y / mix(9.0, 6.0, built_up)), share);
		dash = mix(dash, share, smoothstep(2.0, 6.0, fwidth(UV.y)));
		middle = line(abs(across), 0.055, pixel) * dash;
	}
	if (city && !sides) {
		// 5 m dashes and gaps; a whole white line before a hazard, and a yellow one instead of two.
		float dash = mix(step(fract(UV.y / 10.0), 0.5), 0.5, smoothstep(2.0, 6.0, fwidth(UV.y)));
		middle = line(abs(across), 0.075, pixel) * (COLOR.g > 0.125 ? 1.0 : dash);
		if (COLOR.g > 0.375) {
			yellow = middle * step(UV2.x, 0.02) * step(1.5, to_end);
			middle = 0.0;
		}
	}
	middle *= (sides ? 1.0 : step(UV2.x, 0.02)) * step(1.5, to_end);
	float shown = COLOR.a * (0.75 + 0.25 * grain);
	colour = mix(colour, source_light(paint_color), max(white, middle) * shown);
	colour = mix(colour, source_light(yellow_color), yellow * shown);
	if (dual) {
		colour = mix(colour, source_light(grass_color) * (0.65 + 0.6 * grain), step(from_grass, 0.0) * smoothstep(250.0, 400.0, length(VERTEX)));
	}
	float rough = 0.9;
	float shine = 0.25;
	EMISSION = UV2.y < 0.0 ? scene_colour(colour * tunnel_light(-UV2.y)) : vec3(0.0);
	if (road_wet > 0.0 && dark < 0.5) {
		vec2 at = world_pos.xz + world_origin;
		float puddle = wet_look(texture(detail_noise, at / 23.0).r * 0.7 + patches * 0.3, colour, rough, shine);
		// Drops make the water uneven, close by.
		vec2 rings = vec2(texture(detail_noise, at / 1.3 + vec2(TIME * 0.9, 0.0)).r, texture(detail_noise, at / 1.3 - vec2(0.0, TIME * 1.1)).r) - 0.5;
		rings *= puddle * raining * 0.12 * smoothstep(40.0, 5.0, length(VERTEX));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(rings.x, 0.0, rings.y, 0.0)).xyz);
	}
	ALBEDO = scene_colour(colour) * (1.0 - 0.8 * dark);
	ROUGHNESS = rough;
	SPECULAR = shine;
	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade * (1.0 - dark) : 1.0 + 4.0 * dark; // (A bike's headlight stays as it was.)
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
	SPECULAR_LIGHT += wet_glint(NORMAL, LIGHT, VIEW, ROUGHNESS) * ATTENUATION * LIGHT_COLOR * shade;
}
