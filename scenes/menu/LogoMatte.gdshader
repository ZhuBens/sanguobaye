shader_type canvas_item;

uniform float key_threshold : hint_range(0.0, 0.25) = 0.095;
uniform float key_softness : hint_range(0.01, 0.2) = 0.075;
uniform float sheen_speed = 0.24;
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.28;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float edge_dist = max(abs(UV.x - 0.5) * 2.0, abs(UV.y - 0.5) * 2.0);
	float border_fade = 1.0 - smoothstep(0.92, 0.995, edge_dist);
	float bg_key = smoothstep(key_threshold, key_threshold + key_softness, lum);
	float alpha = tex.a * bg_key * border_fade;

	// Periodic diagonal metallic sheen sweep across the steel typography
	float phase = fract(TIME * sheen_speed);
	float sweep_pos = phase * 2.8 - 0.6;
	float diag = UV.x * 0.85 + UV.y * 0.35;
	float band = 1.0 - smoothstep(0.0, 0.11, abs(diag - sweep_pos));
	vec3 sheen = vec3(1.0, 0.86, 0.65) * band * sheen_strength * smoothstep(0.18, 0.55, lum);

	COLOR = vec4(tex.rgb + sheen, alpha);
}
