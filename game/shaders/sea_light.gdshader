shader_type spatial;
render_mode cull_back;
// The sea for phones (GameSettings.INT_TREES_PHONE). The addon's water reads how deep it is from the
// depth of what is already drawn, which makes a phone's graphics chip copy the whole picture first.
// This is solid instead, and only its colour changes, with how flat you look at it.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"

uniform vec2 origin_wrap = vec2(0.0); // Set by NoiseTerrain.
uniform vec3 near_color : source_color = vec3(0.05, 0.30, 0.34);
uniform vec3 deep_color : source_color = vec3(0.02, 0.11, 0.24);

varying vec2 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + origin_wrap;
}

void fragment() {
	// Two crossing swells, gone before they would flicker. Their lengths repeat every 1024 m, as origin_wrap does.
	float close = smoothstep(260.0, 20.0, length(VERTEX));
	vec2 phase = world_at * TAU / 1024.0;
	float swell = sin(dot(phase, vec2(61.0, 23.0)) + TIME * 0.9) + sin(dot(phase, vec2(-37.0, 83.0)) + TIME * 1.3);
	vec3 up = normalize(vec3(swell * 0.03 * close, 1.0, swell * 0.02 * close));
	float facing = clamp(dot(VIEW, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0);
	ALBEDO = scene_colour(mix(source_light(deep_color), source_light(near_color), smoothstep(0.0, 0.6, facing)) * (1.0 + 0.05 * swell * close));
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
}
