shader_type canvas_item;
render_mode unshaded;

// Recorta a hotbar onde a mão (ou a peça segurada) está, deixando o frame 3D
// aparecer por cima dos slots. As máscaras vêm do OcclusionOutline.

uniform sampler2D hand_mask : hint_default_black;
uniform sampler2D piece_mask : hint_default_black;
uniform float alpha_threshold : hint_range(0.0, 1.0, 0.01) = 0.1;


void fragment() {
	float hand = texture(hand_mask, SCREEN_UV).a;
	float piece = texture(piece_mask, SCREEN_UV).a;
	if (max(hand, piece) > alpha_threshold) {
		discard;
	}
}
