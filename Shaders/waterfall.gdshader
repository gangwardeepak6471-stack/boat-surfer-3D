shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Weathered Amazon timber plank ramp with clean cream-wood chevrons.

uniform float scroll_time = 0.0;
uniform sampler2D plank_tex : source_color, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec3 base = texture(plank_tex, UV * vec2(1.0, 1.5)).rgb;
	ALBEDO = base;
	ROUGHNESS = 0.78;
	METALLIC = 0.02;
}
