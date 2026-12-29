shader_type spatial;
render_mode blend_mix, depth_draw_never;
// The lines painted on a junction (RoadPaint). UV is the place from the middle of each line and UV2 half
// its size (m), so its edges can be softened; COLOR.r is 1 for white and 0 for yellow.
// Where COLOR.g is 0 it is writing instead, and UV a place in the picture of CityLook's signs.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"
#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"
#include "res://game/shaders/season.gdshaderinc"

uniform vec3 paint_color : source_color = vec3(0.86, 0.86, 0.83);
uniform vec3 yellow_color : source_color = vec3(0.86, 0.66, 0.10);
uniform sampler2D signs : filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3);
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.6;
uniform float nearer : hint_range(0.0, 0.1) = 0.02; // As in road.gdshader.

varying vec3 world_pos;
varying float sun_shade;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	seen *= 0.998; // Just in front of the tarmac it lies on.
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

// As in road.gdshader.
float line(float off, float half_line, float pixel) {
	return clamp((half_line - off) / pixel + 0.5, 0.0, 1.0) * min(1.0, half_line * 2.0 / pixel);
}

void fragment() {
	vec2 pixel = max(fwidth(UV), vec2(0.002));
	float grain = texture(detail_noise, world_pos.xz / 3.0).r;
	ALPHA = line(abs(UV.x), UV2.x, pixel.x) * line(abs(UV.y), UV2.y, pixel.y) * (0.75 + 0.25 * grain);
	if (COLOR.g < 0.5 && COLOR.r > 0.5) {
		ALPHA = smoothstep(0.35, 0.65, texture(signs, UV).r) * (0.75 + 0.25 * grain);
	}
	ALBEDO = scene_colour(mix(source_light(yellow_color), source_light(paint_color), COLOR.r) * mix(1.0, 0.75, road_wet));
	ROUGHNESS = mix(0.9, 0.3, road_wet);
	SPECULAR = mix(0.25, 0.5, road_wet);
	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
	SPECULAR_LIGHT += wet_glint(NORMAL, LIGHT, VIEW, ROUGHNESS) * ATTENUATION * LIGHT_COLOR * shade;
}
