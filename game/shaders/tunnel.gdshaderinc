// The light inside a road tunnel (TunnelMesh), for its walls and the tarmac: the sun doesn't reach it, its lamps do.
// far_in is how far in from the nearest mouth this is (m).

const float TUNNEL_LAMPS = 10.0; // As TunnelMesh.FLT_LAMPS.
const vec3 TUNNEL_LIGHT = vec3(1.0, 0.80, 0.52);

// How little of the daylight is left, 0 to 1.
float tunnel_dark(float far_in) {
	return smoothstep(-1.0, 22.0, far_in);
}

// What the lamps give, brighter below each.
vec3 tunnel_light(float far_in) {
	float pool = 0.5 + 0.5 * cos((far_in / TUNNEL_LAMPS - 0.5) * 6.2831853);
	pool = mix(pool, 0.5, smoothstep(0.25, 0.8, fwidth(far_in / TUNNEL_LAMPS)));
	return TUNNEL_LIGHT * (0.28 + 0.34 * pool) * smoothstep(-0.5, 0.5, far_in);
}
