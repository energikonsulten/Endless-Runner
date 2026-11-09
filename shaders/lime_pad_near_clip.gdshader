shader_type spatial;
render_mode blend_mix, cull_back, depth_prepass_alpha;

// Lime jump pad. Fragments at the lens are discarded so a chase cam
// passing through the slab cannot fill the frame. Look matches the old
// StandardMaterial from outside the clip radius.
uniform vec4 albedo_color : source_color = vec4(0.42, 1.0, 0.12, 0.55);
uniform vec3 emission_color : source_color = vec3(0.5, 1.0, 0.14);
uniform float emission_energy = 2.2;
uniform float metallic : hint_range(0.0, 1.0) = 0.55;
uniform float roughness : hint_range(0.0, 1.0) = 0.28;
uniform float clip_near = 1.15;

void fragment() {
	// VERTEX is view-space; length is metres from the camera.
	if (length(VERTEX) < clip_near) {
		discard;
	}
	ALBEDO = albedo_color.rgb;
	ALPHA = albedo_color.a;
	EMISSION = emission_color * emission_energy;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
