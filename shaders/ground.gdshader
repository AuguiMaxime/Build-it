shader_type canvas_item;
// Sol de la carte : l'herbe reçoit des variations douces en coordonnées monde
// (prairie plus claire, zones plus sombres, petites fleurs), sans couture entre tuiles.
// Les pavés (chemins, entrée) ne sont pas touchés.
// Le bruit vient d'une texture (fiable en précision mobile, contrairement aux hash).

uniform sampler2D noise_tex : repeat_enable, filter_linear;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR;
	vec4 tex = texture(TEXTURE, UV);
	// Teinte du biome (modulate du calque) : rapport entre COLOR et la texture
	vec3 tint = c.rgb / max(tex.rgb, vec3(0.01));
	float grass = step(0.06, tex.g - max(tex.r, tex.b));
	if (grass > 0.5) {
		// Repère "à plat" (on annule l'écrasement isométrique)
		vec2 q = vec2(wpos.x, wpos.y * 2.0);
		float big = texture(noise_tex, q / 2600.0).r;
		float mid = texture(noise_tex, q / 700.0 + vec2(0.37, 0.71)).r;
		float fine = texture(noise_tex, q / 90.0).r;
		vec3 deep = vec3(0.45, 0.69, 0.31);
		vec3 lush = vec3(0.52, 0.77, 0.32);
		vec3 sun = vec3(0.68, 0.82, 0.38);
		vec3 g = mix(deep, lush, smoothstep(0.3, 0.6, big));
		g = mix(g, sun, smoothstep(0.55, 0.8, big) * 0.55);
		g *= 0.93 + 0.12 * mid;
		g *= 0.97 + 0.05 * fine;
		// Garde le détail de la tuile (touffes) via son écart à la teinte moyenne
		float detail = (tex.g - 0.70) * 0.9;
		g += vec3(detail * 0.6, detail, detail * 0.4);
		// Petites fleurs éparses (pics très fins du bruit)
		float spot = texture(noise_tex, q / 23.0 + vec2(0.5, 0.2)).r;
		if (spot > 0.93) {
			g = mix(vec3(1.0, 0.97, 0.88), vec3(1.0, 0.8, 0.35), step(0.5, fract(spot * 37.0)));
		}
		c.rgb = g * tint;
	}
	COLOR = c;
}
