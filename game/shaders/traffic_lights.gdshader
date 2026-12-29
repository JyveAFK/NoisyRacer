shader_type spatial;
render_mode cull_back;
// The lamps of traffic lights (RoadIslandMesh.lamps()). UV is the place on a lamp, -1 to 1, with 4 added to UV.x for
// amber and 8 for green. UV2 is when its red and amber begins and how long its green is, and COLOR.r how long it all
// takes over 255 (s). The times are RoadLights'.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"

uniform float clock = 0.0; // In seconds; RoadSideView moves it on.
uniform float red_amber = 2.0;
uniform float amber = 3.0;
uniform bool city = false; // No red and amber: green comes at once, as in Japan.
uniform float nearer : hint_range(0.0, 0.1) = 0.02; // As in road_side.gdshader.
uniform vec2 fade = vec2(720.0, 860.0);
uniform float glow = 2.6;

varying flat float lit;
varying flat int lamp;

void vertex() {
	lamp = int(floor((UV.x + 2.0) / 4.0));
	float passed = mod(clock - UV2.x, max(floor(COLOR.r * 255.0 + 0.5), 1.0));
	bool is_red = passed < red_amber || passed >= red_amber + UV2.y + amber;
	bool is_green = passed >= red_amber && passed < red_amber + UV2.y;
	bool is_amber = passed < red_amber || (!is_green && !is_red);
	if (city && passed < red_amber) {
		is_red = false;
		is_amber = false;
		is_green = true;
	}
	lit = float(lamp == 0 ? is_red : (lamp == 1 ? is_amber : is_green));
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	vec2 at = vec2(UV.x - 4.0 * float(lamp), UV.y);
	float gone = smoothstep(fade.x, fade.y, length(VERTEX));
	if (gone > 0.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) < gone) {
		discard;
	}
	vec3 colour = lamp == 0 ? vec3(1.0, 0.03, 0.015) : (lamp == 1 ? vec3(1.0, 0.36, 0.0) : vec3(0.0, 0.85, 0.2));
	ALBEDO = scene_colour(colour * 0.05 + 0.01);
	ROUGHNESS = 0.35;
	// Brightest in the middle, as behind a lens.
	EMISSION = scene_colour(colour * lit * glow * mix(1.0, 0.55, smoothstep(0.2, 1.0, length(at))));
}
