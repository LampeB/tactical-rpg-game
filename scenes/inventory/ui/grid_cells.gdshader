shader_type canvas_item;
// Firelight on the cells of the backpack, from under the screen, and the wave
// that lays them out when the backpack opens.

uniform vec2 fire = vec2(960.0, 1040.0);
uniform float reach = 1150.0;
uniform vec3 glow : source_color = vec3(0.24, 0.10, 0.01);
uniform float wave = 10000.0;
uniform vec2 wave_from = vec2(0.0, 0.0);
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float lit = clamp(1.0 - distance(at, fire) / reach, 0.0, 1.0);
	lit *= 0.88 + 0.12 * sin(TIME * 8.0);
	float front = wave - distance(at, wave_from);
	COLOR.rgb += glow * lit + glow * 3.0 * (1.0 - smoothstep(0.0, 160.0, front));
	COLOR.a *= smoothstep(0.0, 60.0, front);
}
