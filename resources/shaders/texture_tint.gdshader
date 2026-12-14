shader_type canvas_item;
render_mode unshaded;

// Recolore uma textura cinza mantendo o sombreado da arte.
// O corpo cinza (154/255) recebe exatamente a cor do tint; tons mais escuros
// viram versões mais escuras da mesma cor e os realces quase brancos continuam
// claros. Assim uma única textura serve para qualquer cor.

uniform vec4 tint : source_color = vec4(1.0);

/** 0 = cor chapada; 1 = preserva sombra e brilho da textura. */
uniform float shading : hint_range(0.0, 1.0, 0.01) = 1.0;

/** Luminância do corpo cinza da textura. 154/255 = 0.604. */
uniform float base_luminance : hint_range(0.01, 1.0, 0.001) = 0.604;

/** A partir daqui o pixel é tratado como brilho e clareado. */
uniform float highlight_threshold : hint_range(0.0, 1.0, 0.01) = 0.85;


void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.2126, 0.7152, 0.0722));

	// Cinza-base -> 1.0; sombra -> < 1.0; brilho -> > 1.0.
	float shade = mix(1.0, lum / max(base_luminance, 0.001), shading);
	vec3 color = tint.rgb * shade;

	// Realces brancos continuam claros em vez de virarem a cor chapada.
	float highlight = smoothstep(highlight_threshold, 1.0, lum) * shading;
	color = mix(color, vec3(1.0), highlight);

	COLOR = vec4(color, tex.a * tint.a);
}
