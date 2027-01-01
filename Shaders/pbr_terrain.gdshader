shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Textured PBR riverbank shader blending lush green forest grass/moss, wet mossy rock cliffs,
// and warm sandy shoreline pebbles using real seamless PNG textures.

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float water_level = 0.0;
uniform float sand_amount = 0.45;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float h = v_world_pos.y - water_level;
	float slope = clamp(v_world_normal.y, 0.0, 1.0);

	vec2 uv_xz = v_world_pos.xz * 0.14;
	vec2 uv_side = vec2(v_world_pos.z * 0.14, v_world_pos.y * 0.20);

	vec3 col_grass = texture(grass_tex, uv_xz).rgb;
	vec3 col_rock = texture(rock_tex, mix(uv_side, uv_xz, slope)).rgb;
	vec3 col_sand = texture(mud_sand_tex, uv_xz * 1.15).rgb;

	// Steep bank faces show mossy rock; flat tops show rich lush green jungle floor
	vec3 upper = mix(col_rock, col_grass, smoothstep(0.45, 0.78, slope));
	// Narrow wet pebble/sand edge right near the waterline only
	vec3 shore = mix(col_rock * 0.85, col_sand, clamp(sand_amount + 0.25, 0.0, 0.9));
	vec3 base = mix(shore, upper, smoothstep(0.35, 2.0, h));

	// Wet shoreline darkening & glossy wetness right at water level
	float wet = 1.0 - smoothstep(-0.15, 1.15, h);
	base *= mix(1.0, 0.62, wet);

	ALBEDO = base;
	ROUGHNESS = mix(0.84, 0.20, wet);
	METALLIC = 0.02;
}
