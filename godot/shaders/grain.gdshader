shader_type canvas_item;
// Assinatura visual do Sargento Luiz: granulacao + dither + dessaturacao
// leve + vinheta, sobre o mundo (o HUD desenha por cima). Um toggle na
// pausa liga/desliga — intensidade baixa pra nao sujar a leitura.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float intensidade : hint_range(0.0, 0.15) = 0.045;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 cor = texture(screen_texture, SCREEN_UV);
	float lum = dot(cor.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 saida = mix(cor.rgb, vec3(lum), 0.18);
	float g = hash(SCREEN_UV * vec2(1280.0, 720.0) + vec2(TIME * 43.0, TIME * 71.0)) - 0.5;
	saida += g * intensidade * 2.0;
	saida = floor(saida * 24.0 + 0.5) / 24.0;
	float vin = smoothstep(1.25, 0.45, length(SCREEN_UV - 0.5) * 1.6);
	saida *= mix(0.82, 1.0, vin);
	COLOR = vec4(saida, 1.0);
}
