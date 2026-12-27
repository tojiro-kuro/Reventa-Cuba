shader_type canvas_item;
// CRT ligero para equipos modestos: solo lineas y viñeta, sin leer la pantalla.
// Es mucho mas barato que crt.gdshader, que copia toda la imagen en cada fotograma.

uniform float scanline_strength : hint_range(0.0, 1.0) = 0.07;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.26;
uniform float curvature : hint_range(0.0, 0.3) = 0.012;

void fragment() {
	vec2 cc = UV - 0.5;
	float dist2 = dot(cc, cc);
	// lineas a resolucion logica del juego (384x216)
	float l = sin(UV.y * 216.0 * 3.14159265 * 0.5);
	float a = scanline_strength * abs(l);
	a += vignette_strength * pow(dist2 * 1.45, 1.6);
	COLOR = vec4(0.0, 0.0, 0.0, clamp(a, 0.0, 0.9));
}
