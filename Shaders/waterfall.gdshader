shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Animated cascading waterfall / stunt-ramp sheet shader.

uniform float scroll_time = 0.0;
uniform vec3 water_color : source_color = vec3(0.18, 0.68, 0.72);
uniform vec3 foam_color : source_color = vec3(0.92, 0.99, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv1 = vec2(UV.x * 5.0, UV.y * 2.5 - scroll_time * 2.8);
	vec2 uv2 = vec2(UV.x * 11.0, UV.y * 4.0 - scroll_time * 4.2);
	float streak = noise(uv1) * 0.6 + noise(uv2) * 0.4;
	float lip_foam = smoothstep(0.18, 0.0, UV.y) + smoothstep(0.75, 1.0, UV.y);
	float foam = clamp(smoothstep(0.54, 0.85, streak) + lip_foam * 0.75, 0.0, 1.0);
	ALBEDO = mix(water_color, foam_color, foam);
	ROUGHNESS = mix(0.12, 0.55, foam);
	EMISSION = foam_color * foam * 0.16;
}
