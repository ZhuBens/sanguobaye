shader_type canvas_item;

float patch(vec2 p, vec2 center, vec2 radii) {
	return 1.0 - smoothstep(0.12, 1.0, length((p - center) / radii));
}

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = UV;
	float t = TIME;
	// Cloth banner wave in the mountain wind while flagpoles stay anchored.
	float flags = patch(p, vec2(0.638, 0.409), vec2(0.026, 0.044));
	flags += patch(p, vec2(0.967, 0.324), vec2(0.042, 0.072));
	flags += patch(p, vec2(0.954, 0.715), vec2(0.050, 0.120));
	vec2 bend = vec2(sin(t * 2.4 + p.y * 42.0) * 0.0042, cos(t * 2.2 + p.x * 52.0) * 0.0020);
	vec3 art = texture(TEXTURE, p + bend * flags).rgb;

	// Warm sunlit sky glow pulsing gently behind the mountain peaks
	float sky_glow = patch(p, vec2(0.84, 0.14), vec2(0.45, 0.34)) * (0.85 + 0.15 * sin(t * 0.55));
	art += vec3(0.08, 0.045, 0.012) * sky_glow;

	// Layered rolling valley mist
	vec2 mist_pos = p * vec2(4.6, 10.5) - vec2(t * 0.085, t * 0.018);
	float mist = smoothstep(0.34, 0.86, lattice(mist_pos) * 0.65 +
		lattice(mist_pos * 1.95 + vec2(t * 0.048, 7.1)) * 0.35);
	float mist_bank = patch(p, vec2(0.48, 0.78), vec2(0.60, 0.32));
	art = mix(art, vec3(0.46, 0.56, 0.55), mist * mist_bank * 0.30);

	// Flickering brazier firelight with warm halo
	float fire = patch(p, vec2(0.675, 0.729), vec2(0.052, 0.085)) *
		(0.46 + 0.28 * sin(t * 7.4) + 0.16 * sin(t * 12.6));
	fire += patch(p, vec2(0.543, 0.525), vec2(0.036, 0.060)) *
		(0.42 + 0.26 * sin(t * 8.9 + 1.5));
	fire += patch(p, vec2(0.868, 0.727), vec2(0.055, 0.090)) *
		(0.46 + 0.26 * sin(t * 6.8 + 2.0) + 0.14 * sin(t * 13.8));
	art += vec3(0.42, 0.20, 0.052) * fire;

	// Cinematic contrast & subtle warm/cool grade for readable UI on the left
	art = pow(max(art, vec3(0.0)), vec3(0.97));
	float left_shade = 0.50 * (1.0 - smoothstep(0.18, 0.58, p.x));
	float bottom_shade = 0.68 * smoothstep(0.64, 1.0, p.y);
	float shade = max(left_shade, bottom_shade);
	COLOR = vec4(mix(art, vec3(0.028, 0.052, 0.054), shade), 1.0);
}
