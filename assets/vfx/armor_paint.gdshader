shader_type canvas_item;
// Repaints the pale, unsaturated armour plates of a sprite with another colour.
// Saturated parts (red eyes, glows, flames) and dark joints keep their colours.
uniform vec3 paint = vec3(1.0);
uniform float strength = 1.0;

void fragment() {
	vec4 color = texture(TEXTURE, UV) * COLOR;
	float high = max(color.r, max(color.g, color.b));
	float low = min(color.r, min(color.g, color.b));
	float saturation = high > 0.0 ? (high - low) / high : 0.0;
	float luma = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	float plate = (1.0 - smoothstep(0.18, 0.4, saturation)) * smoothstep(0.22, 0.5, luma) * strength;
	color.rgb = mix(color.rgb, luma * paint * 1.25, plate);
	COLOR = color;
}
