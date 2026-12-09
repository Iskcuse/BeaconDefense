shader_type canvas_item;
// Состояния врага: вспышка при попадании (перекрас в flash_color) и ледяной оттенок при замедлении.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.91, 0.92, 0.95, 1.0);
uniform float tint : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(0.616, 0.878, 0.878, 1.0);

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint_color.rgb, tint);
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
