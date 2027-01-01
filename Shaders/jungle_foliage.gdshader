shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Realistic shaded Amazon rainforest foliage shader (NO neon plastic green!).
// Supports deep forest green, shaded olive, mossy dark green, and subtle sunlit leaf highlights.

uniform vec3 leaf_tint : source_color = vec3(0.92, 0.96, 0.88);
uniform float wind_time = 0.0;
uniform float wind_strength = 0.28;
uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.44;
uniform sampler2D leaf_texture : source_color, filter_linear_mipmap;

varying float v_inst_tint;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_weight = clamp(VERTEX.y * 0.14 + 0.2, 0.0, 1.0);
	float sway = sin(wind_time * 1.65 + wpos.x * 0.28 + wpos.z * 0.24) * wind_strength * height_weight;
	float flutter = cos(wind_time * 2.9 + wpos.z * 0.65 + VERTEX.x * 1.3) * (wind_strength * 0.28) * height_weight;
	VERTEX.x += sway;
	VERTEX.z += flutter;
	v_inst_tint = fract(sin(dot(wpos.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 tex = texture(leaf_texture, UV);
	// Realistic Amazon palette: deep forest green -> shaded olive -> warm sunlit leaf green
	vec3 deep_forest = vec3(0.62, 0.72, 0.56);
	vec3 sunlit_olive = vec3(0.96, 1.02, 0.68);
	vec3 var_col = mix(deep_forest, sunlit_olive, v_inst_tint);
	ALBEDO = tex.rgb * leaf_tint * var_col;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.72;
	SPECULAR = 0.18;
	BACKLIGHT = vec3(0.18, 0.28, 0.09);
}
