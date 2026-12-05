shader_type spatial;
render_mode depth_draw_always, cull_disabled;

varying vec3 local_position;

float hash31(vec3 value) {
	value = fract(value * 0.1031);
	value += dot(value, value.yzx + 33.33);
	return fract((value.x + value.y) * value.z);
}

vec3 hash33(vec3 value) {
	return vec3(
		hash31(value),
		hash31(value + vec3(17.1, 31.7, 11.3)),
		hash31(value + vec3(47.7, 13.3, 29.1))
	);
}

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec3 pattern_position = local_position * 4.0;
	vec3 cell = floor(pattern_position);
	float cheese_distance = 10.0;
	float cheese_seed = 0.0;

	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 cell_id = cell + vec3(float(x), float(y), float(z));
				vec3 random_value = hash33(cell_id);
				vec3 center = cell_id + vec3(0.2) + random_value * 0.6;
				center += 0.09 * vec3(
					sin(TIME * 0.8 + random_value.x * 6.28),
					sin(TIME * 0.7 + random_value.y * 6.28),
					sin(TIME * 0.9 + random_value.z * 6.28)
				);

				vec3 half_size = vec3(0.22, 0.17, 0.20) * (0.8 + random_value * 0.4);
				vec3 q = abs((pattern_position - center) / half_size);
				float distance_to_chunk = (
					length(max(q - vec3(0.72), vec3(0.0)))
					+ min(max(q.x, max(q.y, q.z)) - 0.72, 0.0)
					- 0.12
				) * min(half_size.x, min(half_size.y, half_size.z));

				if (distance_to_chunk < cheese_distance) {
					cheese_distance = distance_to_chunk;
					cheese_seed = random_value.x;
				}
			}
		}
	}

	float cheese_mask = 1.0 - smoothstep(-0.015, 0.025, cheese_distance);
	float goo_variation = 0.5 + 0.5 * sin(local_position.x * 3.0 + local_position.y * 2.0 + local_position.z * 2.5);
	vec3 goo_color = mix(vec3(0.22, 0.025, 0.48), vec3(0.48, 0.08, 0.72), goo_variation * 0.28);
	vec3 cheese_color = mix(vec3(1.0, 0.55, 0.08), vec3(1.0, 0.82, 0.24), cheese_seed);

	ALBEDO = mix(goo_color, cheese_color, cheese_mask);
	ROUGHNESS = mix(0.2, 0.42, cheese_mask);
	SPECULAR = 0.75;
	METALLIC = 0.0;
	ALPHA = mix(0.78, 0.96, cheese_mask);
}
