shader_type canvas_item;
render_mode unshaded;

uniform vec2 foco = vec2(0.5);
uniform float recorte = 0.35;
uniform float progresso : hint_range(0.0, 1.0) = 0.0;
uniform float clarao : hint_range(0.0, 1.0) = 0.0;
uniform float esticar = 0.32;
uniform float rastro = 0.46;
uniform vec4 cinza : source_color = vec4(0.753, 0.753, 0.753, 1.0);
uniform bool reduzir_flash = false;

void fragment() {
	if (progresso <= 0.0) {
		COLOR = texture(TEXTURE, UV);
	} else {
		// O centro do vidro termina no centro da tela. O movimento acelera até o corte.
		float t = progresso;
		float avanco = t * t;
		vec2 destino = foco + (UV - 0.5) * recorte;
		vec2 origem = mix(UV, destino, avanco);
		vec2 raio = origem - foco;
		float pulso = smoothstep(0.06, 0.80, t) * (1.0 - smoothstep(0.82, 1.0, t));
		vec2 borda = UV - 0.5;
		raio /= 1.0 + esticar * pulso * 2.0 * dot(borda, borda);

		// Amostras em direção ao visor alongam o cenário sem borrar o ponto de fuga.
		vec3 rgb = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			float passo = float(i) / 11.0;
			vec2 uv = foco + raio * (1.0 - passo * rastro * pulso * pulso);
			rgb += textureLod(TEXTURE, uv, 0.0).rgb * (1.0 - 0.75 * passo);
		}
		rgb /= 7.5;
		float luz = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 mono = vec3(clamp((luz - 0.5) * 1.22 + 0.5, 0.0, 1.0));
		rgb = mix(rgb, mono, smoothstep(0.0, 0.55, t));
		vec3 final_cor = reduzir_flash ? vec3(0.0) : cinza.rgb;
		COLOR = vec4(mix(rgb, final_cor, smoothstep(0.0, 1.0, clarao)), 1.0);
	}
}
