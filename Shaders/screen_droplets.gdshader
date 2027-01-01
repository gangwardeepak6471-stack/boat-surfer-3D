shader_type canvas_item;

// Subtle edge-only mist shader — strictly hidden in clear/sunny weather (alpha = 0).
// Only triggers softly along extreme screen borders during rainstorms or heavy ramp landings.

uniform float droplet_amount : hint_range(0.0, 1.0) = 0.0;
uniform float anim_time = 0.0;

void fragment() {
	if (droplet_amount <= 0.05) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		vec2 centered = UV - 0.5;
		float edge_mask = smoothstep(0.42, 0.72, length(centered));
		float wave = 0.85 + 0.15 * sin(UV.x * 16.0 + anim_time * 1.4) * cos(UV.y * 12.0 - anim_time * 1.1);
		float alpha = edge_mask * droplet_amount * 0.24 * wave;
		COLOR = vec4(0.84, 0.94, 0.96, alpha);
	}
}
