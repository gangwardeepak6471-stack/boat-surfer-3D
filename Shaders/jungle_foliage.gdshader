shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Opaque ALPHA_SCISSOR tropical foliage shader with jungle_leaf_card.png,
// multi-shade green per-instance variation, wind sway, and bright backlit canopy glow.

uniform vec3 leaf_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float wind_time = 0.0;
uniform float wind_strength = 0.34;
uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.42;
uniform sampler2D leaf_texture : source_color, filter_linear_mipmap;

varying float v_inst_tint;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_weight = clamp(VERTEX.y * 0.22 + 0.25, 0.0, 1.0);
	float sway = sin(wind_time * 1.85 + wpos.x * 0.31 + wpos.z * 0.27) * wind_strength * height_weight;
	float flutter = cos(wind_time * 3.2 + wpos.z * 0.72 + VERTEX.x * 1.5) * (wind_strength * 0.32) * height_weight;
	VERTEX.x += sway;
	VERTEX.z += flutter;
	v_inst_tint = fract(sin(dot(wpos.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 tex = texture(leaf_texture, UV);
	// Mix lush emerald, sunlit lime-green, and deep forest green across trees
	vec3 shade_a = vec3(0.76, 0.96, 0.72);
	vec3 shade_b = vec3(1.08, 1.18, 0.74);
	vec3 var_col = mix(shade_a, shade_b, v_inst_tint);
	ALBEDO = tex.rgb * leaf_tint * var_col;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.62;
	SPECULAR = 0.22;
	BACKLIGHT = vec3(0.26, 0.56, 0.14);
}
