shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Triplanar-style PBR riverbank & mossy cliff shader with wet shoreline roughness darkening.

uniform vec3 mud_color : source_color = vec3(0.27, 0.20, 0.12);
uniform vec3 sand_color : source_color = vec3(0.68, 0.56, 0.36);
uniform vec3 rock_color : source_color = vec3(0.28, 0.30, 0.28);
uniform vec3 moss_color : source_color = vec3(0.14, 0.35, 0.15);
uniform float water_level = 0.0;
uniform float sand_amount = 0.25;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float h = v_world_pos.y - water_level;
	float slope = clamp(v_world_normal.y, 0.0, 1.0);
	float n = noise(v_world_pos.xz * 0.28) * 0.6 + noise(v_world_pos.xy * 0.45) * 0.4;

	vec3 low_col = mix(mud_color, sand_color, sand_amount);
	vec3 cliff_col = mix(rock_color * 0.78, rock_color * 1.15, n);
	vec3 base = mix(cliff_col, moss_color, smoothstep(0.42, 0.80, slope + n * 0.25));
	base = mix(low_col, base, smoothstep(0.4, 2.8, h + n * 0.6));

	// Wet shoreline darkening & lower roughness near waterline
	float wet = 1.0 - smoothstep(-0.2, 1.35, h);
	base *= mix(1.0, 0.54, wet);

	ALBEDO = base;
	ROUGHNESS = mix(0.86, 0.16, wet);
	METALLIC = 0.02;
}
