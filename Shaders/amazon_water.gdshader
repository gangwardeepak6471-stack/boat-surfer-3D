shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Vibrant tropical Amazon emerald-teal Gerstner water shader.
// Uses dual scrolling seamless normal maps (water_normal_a/b.png) + lacy foam (water_foam.png)
// + shoreline hugging foam using UV.x distance from curved riverbanks + dynamic V-wake trail.

uniform float wave_time = 0.0;
uniform float wave_amplitude = 0.50;
uniform float wave_choppiness = 0.35;
uniform float current_speed = 3.2;

uniform vec3 shallow_color : source_color = vec3(0.06, 0.58, 0.48);
uniform vec3 deep_color : source_color = vec3(0.015, 0.28, 0.34);
uniform vec3 foam_color : source_color = vec3(0.90, 0.99, 1.0);
uniform vec3 sky_reflect_color : source_color = vec3(0.32, 0.72, 0.96);
uniform vec3 sun_dir = vec3(-0.32, 0.72, -0.62);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.78);
uniform vec3 boat_world_pos = vec3(0.0, 0.0, 0.0);
uniform float boat_yaw = 0.0;
uniform float river_half_width = 18.0;
uniform float rain_intensity = 0.0;
uniform float roughness_base : hint_range(0.02, 0.35) = 0.055;

uniform sampler2D normal_map_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying float v_crest;
varying float v_bank_u; // 0 = center, 1 = bank edge (passed through UV.x!)

vec3 gerstner_wave(vec2 pos, vec2 dir, float steep, float wl, float spd, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831853 / wl;
	float c = sqrt(9.81 / k) * spd;
	vec2 d = normalize(dir);
	float f = k * (dot(d, pos) - c * t);
	float a = (steep / k) * wave_amplitude;
	tangent += vec3(
		-d.x * d.x * (steep * sin(f)),
		d.x * (steep * cos(f)),
		-d.x * d.y * (steep * sin(f))
	) * wave_amplitude;
	binormal += vec3(
		-d.x * d.y * (steep * sin(f)),
		d.y * (steep * cos(f)),
		-d.y * d.y * (steep * sin(f))
	) * wave_amplitude;
	return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
}

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);

	disp += gerstner_wave(wpos.xz, vec2(0.18, 0.98), 0.24 * wave_choppiness + 0.12, 15.0, 1.05, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(-0.62, 0.78), 0.18 * wave_choppiness + 0.09, 9.2, 1.25, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(0.75, 0.66), 0.14 * wave_choppiness + 0.06, 5.4, 1.45, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(-0.35, -0.94), 0.10 * wave_choppiness + 0.04, 3.3, 1.65, wave_time, tangent, binormal);

	VERTEX.xyz += disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_crest = clamp(disp.y * 1.55 + 0.30, 0.0, 1.0);
	// Curved ribbon sets UV.x = 0.0 (left bank) .. 0.5 (center) .. 1.0 (right bank)
	v_bank_u = abs(UV.x * 2.0 - 1.0);

	vec3 wn = normalize(cross(binormal, tangent));
	NORMAL = normalize(mat3(MODEL_MATRIX) * wn);
}

void fragment() {
	// Dual scrolling normal maps for shimmering tropical sunlight sparkles
	vec2 uv_a = v_world_pos.xz * 0.085 + vec2(wave_time * 0.025, -wave_time * current_speed * 0.055);
	vec2 uv_b = v_world_pos.xz * 0.145 + vec2(-wave_time * 0.042, -wave_time * current_speed * 0.085);
	vec3 na = texture(normal_map_a, uv_a).rgb * 2.0 - 1.0;
	vec3 nb = texture(normal_map_b, uv_b).rgb * 2.0 - 1.0;
	vec3 blend_n = normalize(vec3(na.xy + nb.xy, na.z * nb.z));

	// Rain ripple boost during storms
	vec2 foam_uv = v_world_pos.xz * 0.16 + vec2(wave_time * 0.03, -wave_time * current_speed * 0.08);
	float foam_lace = texture(foam_tex, foam_uv).a;
	float foam_lace2 = texture(foam_tex, foam_uv * 1.9 + vec2(-wave_time * 0.06, 0.0)).a;

	vec3 norm = normalize(NORMAL + vec3(blend_n.x * 0.65, 0.0, blend_n.y * 0.65));
	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(norm, view_dir), 0.0, 1.0), 3.6);

	// Rich jade/turquoise edges -> deep Amazon emerald-teal center (ZERO brown/mud!)
	float shallow_fac = smoothstep(0.45, 0.98, v_bank_u);
	vec3 body_col = mix(deep_color, shallow_color, clamp(shallow_fac * 0.85 + v_crest * 0.22, 0.0, 1.0));

	// Sunlit subsurface emerald-jade glow on wave crests
	float sss = pow(clamp(v_crest, 0.0, 1.0), 2.2) * 0.35;
	body_col += vec3(0.06, 0.44, 0.38) * sss;

	// White animated shoreline foam hugging the curving banks
	float bank_foam = smoothstep(0.76, 0.98, v_bank_u) * (0.45 + 0.85 * foam_lace);

	// Subtle rapids crest foam
	float crest_foam = smoothstep(0.72, 0.98, v_crest) * foam_lace2 * wave_choppiness * 0.72;

	// Dynamic boat wake foam V-pattern behind boat oriented with boat_yaw
	vec2 rel_w = v_world_pos.xz - boat_world_pos.xz;
	float cs = cos(-boat_yaw);
	float sn = sin(-boat_yaw);
	vec2 rel_b = vec2(rel_w.x * cs - rel_w.y * sn, rel_w.x * sn + rel_w.y * cs);
	float behind_len = rel_b.y;
	float wake_fade = (1.0 - clamp(behind_len / 24.0, 0.0, 1.0)) * smoothstep(0.0, 1.2, behind_len);
	float wake_spread = 1.0 + behind_len * 0.23;
	float arm = smoothstep(1.15, 0.12, abs(abs(rel_b.x) - wake_spread)) * wake_fade;
	float prop_wash = smoothstep(1.5, 0.0, abs(rel_b.x)) * (1.0 - clamp(behind_len / 14.0, 0.0, 1.0)) * smoothstep(-0.2, 0.8, behind_len);
	float boat_wake = clamp((arm * 0.85 + prop_wash * 0.95) * (0.55 + 0.75 * foam_lace), 0.0, 1.0);

	float rain_spark = rain_intensity * smoothstep(0.65, 0.95, foam_lace2) * 0.35;
	float total_foam = clamp(max(max(bank_foam, crest_foam), boat_wake) + rain_spark, 0.0, 1.0);

	// Sky reflection + sparkling sun specular
	vec3 col = mix(body_col, sky_reflect_color, clamp(fresnel * 0.68 + 0.08, 0.0, 0.80));
	vec3 half_v = normalize(normalize(sun_dir) + view_dir);
	float spec = pow(max(dot(norm, half_v), 0.0), 180.0);
	float broad_spec = pow(max(dot(norm, half_v), 0.0), 32.0) * 0.16;
	col += sun_color * (spec * 1.45 + broad_spec);
	col = mix(col, foam_color, total_foam * 0.90);

	ALBEDO = col;
	ROUGHNESS = mix(roughness_base, 0.52, total_foam * 0.72);
	METALLIC = mix(0.06, 0.0, total_foam);
	SPECULAR = 0.82;
	NORMAL = norm;
}
