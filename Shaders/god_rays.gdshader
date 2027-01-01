shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Lightweight additive volumetric sun-shaft (god ray) shader piercing the jungle canopy.

uniform vec3 ray_color : source_color = vec3(1.0, 0.88, 0.58);
uniform float intensity : hint_range(0.0, 1.0) = 0.16;
uniform float shimmer_time = 0.0;

void fragment() {
	float edge = sin(UV.x * 3.14159265);
	float vert = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.45) * smoothstep(0.0, 0.18, UV.y);
	float pulse = 0.85 + 0.15 * sin(shimmer_time * 0.8 + UV.x * 6.0);
	float a = edge * edge * vert * intensity * pulse;
	ALBEDO = ray_color * a;
	ALPHA = a;
}
