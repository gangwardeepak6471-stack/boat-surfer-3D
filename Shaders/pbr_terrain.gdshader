shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Deep shaded Amazon rainforest floor, wet dark earth/mud bank edge, and mossy wet rock cliffs.

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float water_level = 0.0;
uniform float sand_amount = 0.35;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float h = v_world_pos.y - water_level;
	float slope = clamp(v_world_normal.y, 0.0, 1.0);

	vec2 uv_xz = v_world_pos.xz * 0.16;
	vec2 uv_side = vec2(v_world_pos.z * 0.16, v_world_pos.y * 0.22);

	vec3 col_grass = texture(grass_tex, uv_xz).rgb * vec3(0.76, 0.80, 0.72);
	vec3 col_rock = texture(rock_tex, mix(uv_side, uv_xz, slope)).rgb * vec3(0.84, 0.86, 0.82);
	vec3 col_mud = texture(mud_sand_tex, uv_xz * 1.2).rgb * vec3(0.85, 0.80, 0.74);

	vec3 upper = mix(col_rock, col_grass, smoothstep(0.42, 0.78, slope));
	vec3 shore = mix(col_mud, col_rock, clamp(0.35 - sand_amount * 0.35, 0.1, 0.6));
	vec3 base = mix(shore, upper, smoothstep(0.45, 2.3, h));

	// Dark damp shoreline band right at waterline
	float wet = 1.0 - smoothstep(-0.2, 1.35, h);
	base *= mix(1.0, 0.56, wet);

	ALBEDO = base;
	ROUGHNESS = mix(0.88, 0.22, wet);
	METALLIC = 0.02;
}
