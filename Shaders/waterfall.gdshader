shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Textured wood plank & animated chevron boost ramp shader.

uniform float scroll_time = 0.0;
uniform sampler2D plank_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 glow_color : source_color = vec3(0.18, 0.94, 1.0);

void fragment() {
	vec3 base = texture(plank_tex, UV * vec2(1.0, 1.8)).rgb;
	// Animated scrolling chevron boost pulse along ramp
	float pulse = smoothstep(0.55, 0.95, sin((UV.y * 12.0 + scroll_time * 7.0)) * 0.5 + 0.5);
	float is_cyan = step(0.45, base.b - base.r * 0.5);
	ALBEDO = base;
	EMISSION = glow_color * is_cyan * (0.45 + pulse * 0.95);
	ROUGHNESS = mix(0.72, 0.22, is_cyan);
}
