shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Realistic glossy Amazon rainforest river shader.
// Deep olive-emerald / dark forest green water (NO neon cyan!), subtle muddy shore blend,
// Fresnel mirror reflection of cloudy tropical sky downriver + dark overhanging canopy edges,
// fine high-frequency dual-scrolling normal ripples catching golden sun glints,
// and soft white foamy V-wake behind the boat.

uniform float wave_time = 0.0;
uniform float wave_amplitude = 0.42;
uniform float wave_choppiness = 0.30;
uniform float current_speed = 3.0;

uniform vec3 shallow_color : source_color = vec3(0.075, 0.16, 0.09);
uniform vec3 deep_color : source_color = vec3(0.03, 0.09, 0.05);
uniform vec3 bank_mud_color : source_color = vec3(0.14, 0.11, 0.06);
uniform vec3 canopy_reflect_color : source_color = vec3(0.025, 0.065, 0.03);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 0.95);
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.62, 0.80);
uniform vec3 sun_dir = vec3(-0.28, 0.66, -0.69);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.76);
uniform vec3 boat_world_pos = vec3(0.0, 0.0, 0.0);
uniform float boat_yaw = 0.0;
uniform float river_half_width = 14.0;
uniform float rain_intensity = 0.0;
uniform float roughness_base : hint_range(0.02, 0.30) = 0.058;

uniform sampler2D normal_map_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_pano_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying float v_crest;
varying float v_bank_u;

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

	disp += gerstner_wave(wpos.xz, vec2(0.18, 0.98), 0.18 * wave_choppiness + 0.08, 16.0, 1.0, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(-0.62, 0.78), 0.14 * wave_choppiness + 0.06, 9.8, 1.18, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(0.75, 0.66), 0.10 * wave_choppiness + 0.04, 5.8, 1.32, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(-0.35, -0.94), 0.07 * wave_choppiness + 0.03, 3.6, 1.45, wave_time, tangent, binormal);

	VERTEX.xyz += disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_crest = clamp(disp.y * 1.4 + 0.25, 0.0, 1.0);
	v_bank_u = abs(UV.x * 2.0 - 1.0);

	vec3 wn = normalize(cross(binormal, tangent));
	NORMAL = normalize(mat3(MODEL_MATRIX) * wn);
}

void fragment() {
	// Smooth, lower-frequency dual normal ripples (ZERO silver/metallic tiling noise!)
	vec2 uv_a = v_world_pos.xz * 0.072 + vec2(wave_time * 0.015, -wave_time * current_speed * 0.025);
	vec2 uv_b = v_world_pos.xz * 0.118 + vec2(-wave_time * 0.022, -wave_time * current_speed * 0.038);
	vec3 na = texture(normal_map_a, uv_a).rgb * 2.0 - 1.0;
	vec3 nb = texture(normal_map_b, uv_b).rgb * 2.0 - 1.0;
	vec3 blend_n = normalize(vec3(na.xy + nb.xy, na.z * nb.z));

	vec3 norm = normalize(NORMAL + vec3(blend_n.x * 0.24, 0.0, blend_n.y * 0.24));
	vec3 view_dir = normalize(VIEW);
	float ndv = clamp(dot(norm, view_dir), 0.0, 1.0);
	float fresnel = clamp(0.05 + 0.72 * pow(1.0 - ndv, 3.6), 0.0, 0.78);

	// Smooth world-space reflection of cloudy tropical sky downriver
	vec3 view_world = normalize(mat3(INV_VIEW_MATRIX) * view_dir);
	vec3 norm_world = normalize(mat3(INV_VIEW_MATRIX) * norm);
	vec3 refl_dir = normalize(reflect(-view_world, norm_world));
	float sky_u = atan(refl_dir.z, refl_dir.x) / 6.2831853 + 0.5;
	float sky_v = clamp(0.50 - refl_dir.y * 0.44, 0.04, 0.52);
	vec3 pano_refl = texture(sky_pano_tex, vec2(sky_u, sky_v)).rgb;
	vec3 sky_refl = mix(sky_reflect_color * 0.65, pano_refl * 0.85, 0.78);

	// Dark green overhanging jungle canopy reflection framing both banks
	float canopy_mask = smoothstep(0.30, 0.90, v_bank_u);
	float canopy_dapple = smoothstep(0.28, 0.78, sin(v_world_pos.z * 0.19 + v_bank_u * 4.0) * 0.5 + 0.5);
	vec3 refl_col = mix(sky_refl, canopy_reflect_color, clamp(canopy_mask * (0.72 + 0.22 * canopy_dapple), 0.0, 0.92));

	float shallow_fac = smoothstep(0.32, 0.86, v_bank_u);
	vec3 body_col = mix(deep_color, shallow_color, clamp(shallow_fac * 0.82 + v_crest * 0.12, 0.0, 1.0));
	body_col = mix(body_col, bank_mud_color, smoothstep(0.84, 0.99, v_bank_u) * 0.62);

	vec2 foam_uv = v_world_pos.xz * 0.14 + vec2(wave_time * 0.02, -wave_time * current_speed * 0.04);
	float foam_lace = texture(foam_tex, foam_uv).a;
	float foam_lace2 = texture(foam_tex, foam_uv * 1.65 + vec2(-wave_time * 0.035, 0.0)).a;
	float bank_foam = smoothstep(0.91, 0.99, v_bank_u) * (0.22 + 0.48 * foam_lace);

	vec2 rel_w = v_world_pos.xz - boat_world_pos.xz;
	float cs = cos(-boat_yaw);
	float sn = sin(-boat_yaw);
	vec2 rel_b = vec2(rel_w.x * cs - rel_w.y * sn, rel_w.x * sn + rel_w.y * cs);
	float behind_len = rel_b.y;
	float wake_fade = (1.0 - clamp(behind_len / 24.0, 0.0, 1.0)) * smoothstep(-0.2, 1.2, behind_len);
	float wake_spread = 0.95 + behind_len * 0.26;
	float arm = smoothstep(1.35, 0.18, abs(abs(rel_b.x) - wake_spread)) * wake_fade;
	float prop_wash = smoothstep(1.75, 0.0, abs(rel_b.x)) * (1.0 - clamp(behind_len / 14.0, 0.0, 1.0)) * smoothstep(-0.2, 0.7, behind_len);
	float boat_wake = clamp((arm * 0.78 + prop_wash * 0.88) * (0.45 + 0.78 * foam_lace), 0.0, 1.0);

	float rain_spark = rain_intensity * smoothstep(0.68, 0.95, foam_lace2) * 0.22;
	float total_foam = clamp(max(bank_foam, boat_wake) + rain_spark, 0.0, 1.0);

	vec3 col = mix(body_col, refl_col, fresnel);
	vec3 half_v = normalize(normalize(sun_dir) + view_dir);
	float glint = pow(max(dot(norm, half_v), 0.0), 160.0) * 0.72;
	col += sun_color * glint * (1.0 - canopy_mask * 0.65);
	col = mix(col, foam_color, total_foam * 0.82);

	ALBEDO = col;
	ROUGHNESS = mix(roughness_base, 0.62, total_foam * 0.82);
	METALLIC = mix(0.02, 0.0, total_foam);
	SPECULAR = 0.56;
	NORMAL = norm;
}
