shader_type canvas_item;
// Efecto CRT retro: scanlines, aberracion cromatica, curvatura y ruido.

uniform float scanline_strength : hint_range(0.0, 1.0) = 0.07;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.26;
uniform float aberration : hint_range(0.0, 3.0) = 0.3;
uniform float noise_amount : hint_range(0.0, 0.2) = 0.01;
uniform float curvature : hint_range(0.0, 0.3) = 0.012;
uniform float brightness : hint_range(0.5, 1.5) = 1.14;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;

void fragment() {
	vec2 uv = SCREEN_UV;
	// curvatura de tubo
	vec2 cc = uv - 0.5;
	float dist2 = dot(cc, cc);
	uv = uv + cc * dist2 * curvature;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		// tamaño de un pixel del juego (384x216) en UV: lineas y aberracion se miden
		// en pixeles del juego, no de la ventana, para que no cambien con la resolucion.
		vec2 px = vec2(1.0 / 384.0, 1.0 / 216.0);
		vec3 col;
		col.r = texture(screen_tex, uv + vec2(px.x * aberration, 0.0)).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - vec2(px.x * aberration, 0.0)).b;
		col *= brightness;
		// scanlines a resolucion logica
		float l = sin(uv.y / px.y * 3.14159265 * 0.5);
		col *= 1.0 - scanline_strength * abs(l);
		// mascara de fósforo
		float m = sin(uv.x / px.x * 3.14159265);
		col *= 1.0 - 0.06 * abs(m);
		// vignette
		col *= 1.0 - vignette_strength * pow(dist2 * 1.45, 1.6);
		// ruido
		float n = fract(sin(dot(uv * vec2(1024.0, 768.0) + TIME * 0.5, vec2(12.9898, 78.233))) * 43758.5453);
		col += (n - 0.5) * noise_amount;
		COLOR = vec4(col, 1.0);
	}
}
