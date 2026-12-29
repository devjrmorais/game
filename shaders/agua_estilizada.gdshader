shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 cor_agua : source_color = vec4(0.14, 0.68, 0.80, 0.90);
uniform vec4 cor_espuma : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform float velocidade : hint_range(0.05, 2.0) = 0.35;

void fragment() {
	vec2 uv1 = UV * vec2(8.0, 22.0) + vec2(TIME * velocidade * 0.4, TIME * velocidade);
	vec2 uv2 = UV * vec2(12.0, 18.0) - vec2(TIME * velocidade * 0.25, TIME * velocidade * 0.6);
	float onda = sin(uv1.y * 3.14159 + sin(uv1.x) * 1.4) * 0.5 + 0.5;
	float onda2 = sin(uv2.x * 3.14159 + uv2.y * 2.0) * 0.5 + 0.5;
	float crista = smoothstep(0.76, 0.92, onda * 0.65 + onda2 * 0.35);
	// Espuma nas margens laterais do rio
	float borda = smoothstep(0.40, 0.49, abs(UV.x - 0.5));
	float espuma = max(crista * 0.55, borda * (0.75 + 0.25 * sin(TIME * 3.0 + UV.y * 30.0)));
	ALBEDO = mix(cor_agua.rgb, cor_espuma.rgb, clamp(espuma, 0.0, 1.0));
	ALPHA = mix(0.88, 1.0, espuma);
}
