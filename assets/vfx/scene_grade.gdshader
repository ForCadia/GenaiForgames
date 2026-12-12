shader_type canvas_item;
// Full-screen colour grade for the game world. The tints come from the average
// colour of the mission background, so sprites drawn in neutral colours pick up
// the scene's light and sit in it instead of on top of it.
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 shadow_tint = vec3(1.0);   // multiplies dark tones
uniform vec3 light_tint = vec3(1.0);    // multiplies bright tones
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float vignette = 0.0;           // how much the corners darken

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	// Dark tones take the scene colour strongly, bright tones only a little, so
	// muzzle flashes, hostile rounds and warning lines keep their own colour.
	vec3 graded = color * mix(shadow_tint, light_tint, smoothstep(0.05, 0.7, luma));
	graded = mix(vec3(dot(graded, vec3(0.299, 0.587, 0.114))), graded, saturation);
	graded = (graded - 0.5) * contrast + 0.5;
	float edge = smoothstep(0.38, 0.9, distance(SCREEN_UV, vec2(0.5)));
	graded *= 1.0 - vignette * edge;
	COLOR = vec4(clamp(graded, 0.0, 1.0), 1.0);
}
