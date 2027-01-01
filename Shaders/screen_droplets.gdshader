shader_type canvas_item;

// Screen-edge water droplet overlay during heavy splashes, jumps, and rainforest storms.

uniform float droplet_amount : hint_range(0.0, 1.0) = 0.0;
uniform float anim_time = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - 0.5;
	float edge_mask = smoothstep(0.24, 0.62, length(centered));
	vec2 grid = vec2(14.0, 9.0);
	vec2 cell_id = floor(uv * grid);
	vec2 cell_uv = fract(uv * grid) - 0.5;
	float rnd = hash21(cell_id);
	vec2 offset = vec2(rnd - 0.5, fract(rnd * 13.7 + anim_time * 0.09) - 0.5) * 0.5;
	float d = length((cell_uv - offset) * vec2(1.0, 0.72));
	float rad = 0.10 + rnd * 0.14;
	float drop = smoothstep(rad, rad * 0.35, d) * step(0.45, rnd);
	float alpha = drop * edge_mask * droplet_amount * 0.68;
	float glint = smoothstep(rad * 0.45, 0.0, length(cell_uv - offset - vec2(-0.04, -0.05))) * alpha;
	COLOR = vec4(vec3(0.75, 0.94, 1.0) + vec3(glint * 0.6), alpha);
}
