shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

uniform sampler2D tex_grama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_pedra : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_terra : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 cor_areia = vec3(0.76, 0.65, 0.44);
uniform vec3 cor_montanha = vec3(0.32, 0.30, 0.36);
uniform vec3 cor_pico = vec3(0.72, 0.75, 0.82);

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float h = v_world_pos.y;
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);

	// Amostra as texturas hand-painted tileable (equilibradas, sem estouro de brilho!)
	vec3 g_col = texture(tex_grama, wp * 0.14).rgb * 0.90;
	vec3 t_col = texture(tex_terra, wp * 0.15).rgb * 0.88;
	vec3 p_col = texture(tex_pedra, wp * 0.20).rgb * 0.86;

	// Leve variacao de tom natural para evitar repeticao obvia
	float var_macro = sin(wp.x * 0.08) * cos(wp.y * 0.07) * 0.06;
	vec3 col = clamp(g_col + var_macro, 0.0, 1.0);

	// Areia suave nas margens do rio (x = 24.0)
	float d_rio = abs(wp.x - 24.0);
	float m_areia = 1.0 - smoothstep(4.2, 7.6, d_rio);
	col = mix(col, t_col * vec3(1.06, 1.02, 0.92), m_areia * 0.85);

	// Estradas de terra em cruz
	float d_est = min(abs(wp.x), abs(wp.y));
	float m_est = (1.0 - smoothstep(2.6, 4.2, d_est)) * (1.0 - smoothstep(40.0, 48.0, max(abs(wp.x), abs(wp.y))));
	col = mix(col, t_col, m_est);

	// Praca central de pedra estilo Prontera
	float d_praca = max(abs(wp.x), abs(wp.y));
	float m_praca = 1.0 - smoothstep(10.6, 12.2, d_praca);
	col = mix(col, p_col, m_praca);

	// Rocha nas encostas/montanhas
	float m_rocha = clamp(smoothstep(0.20, 0.44, slope) + smoothstep(2.8, 6.4, h), 0.0, 1.0);
	col = mix(col, mix(cor_montanha, p_col * 0.65, 0.35), m_rocha);

	// Picos claros
	float m_pico = smoothstep(8.2, 11.8, h);
	col = mix(col, cor_pico, m_pico * 0.68);

	ALBEDO = col;
	ROUGHNESS = 1.0;
}
