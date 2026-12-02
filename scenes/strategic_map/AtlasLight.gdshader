shader_type canvas_item;
render_mode unshaded;

// 0.0 = Spring, 1.0 = Summer, 2.0 = Autumn, 3.0 = Winter (wraps smoothly mod 4)
uniform float season_phase = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec3 season_grade(float s) {
	float m = mod(s, 4.0);
	vec3 spring = vec3(0.96, 1.03, 0.94); // Fresh jade spring
	vec3 summer = vec3(0.95, 1.01, 0.96); // Lush deep summer
	vec3 autumn = vec3(1.08, 0.96, 0.82); // Warm golden autumn
	vec3 winter = vec3(0.88, 0.95, 1.05); // Crisp frost winter
	if (m < 1.0) return mix(spring, summer, m);
	if (m < 2.0) return mix(summer, autumn, m - 1.0);
	if (m < 3.0) return mix(autumn, winter, m - 2.0);
	return mix(winter, spring, m - 3.0);
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	vec2 centered = (UV - vec2(0.5)) * vec2(1.10, 0.92);
	float vignette = smoothstep(0.24, 0.72, length(centered));

	// Shimmering river & coast highlights
	float water = smoothstep(0.022, 0.14, ink.b - ink.r)
		* smoothstep(0.012, 0.075, ink.g - ink.r);
	float ripple = pow(0.5 + 0.5 * sin(UV.x * 92.0 + UV.y * 28.0 - TIME * 0.95), 3.0);
	float ripple2 = pow(0.5 + 0.5 * sin(UV.x * 46.0 - UV.y * 64.0 + TIME * 0.65), 3.0);

	// Slow drifting cloud shadows across the war map
	vec2 cloud_uv = UV * vec2(3.6, 2.4) - vec2(TIME * 0.016, TIME * 0.007);
	float cloud = noise(cloud_uv) * 0.65 + noise(cloud_uv * 2.1 + vec2(3.4, 1.7)) * 0.35;
	float cloud_shade = mix(0.91, 1.05, smoothstep(0.32, 0.76, cloud));

	// Seasonal lighting grade + winter frost dust on highland peaks
	vec3 grade = season_grade(season_phase);
	float winter_weight = clamp(1.0 - abs(mod(season_phase + 0.5, 4.0) - 3.5) * 1.4, 0.0, 1.0);
	float ridge_frost = smoothstep(0.42, 0.72, (ink.r + ink.g + ink.b) / 3.0) * (1.0 - water);

	vec3 landscape = ink.rgb * grade * cloud_shade * (1.03 - vignette * 0.31);
	landscape = mix(landscape, landscape + vec3(0.11, 0.14, 0.17), winter_weight * ridge_frost * 0.45);
	landscape += vec3(0.04, 0.09, 0.10) * water * (0.42 + (ripple * 0.38 + ripple2 * 0.20));
	landscape += vec3(0.035, 0.024, 0.010) * vignette * 0.45;
	COLOR = vec4(landscape, ink.a);
}
