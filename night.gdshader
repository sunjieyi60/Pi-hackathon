shader_type canvas_item;
uniform vec2 blue;
uniform vec2 pink;
uniform vec2 radii;
uniform float warmth;
uniform float daylight;
varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float b = distance(world_pos, blue) / radii.x;
	float p = distance(world_pos, pink) / radii.y;
	float edge = min(b, p);
	float light = 1.0 - smoothstep(0.62, 1.05, edge);
	float fringe = exp(-pow(abs(edge - 0.86) * 4.8, 2.0));
	vec3 cool = mix(vec3(.32,.49,.89), vec3(.91,.35,.52), smoothstep(-.4,.4,b-p));
	vec3 hue = mix(cool,vec3(1.0,.72,.39),warmth);
	vec3 tint = mix(vec3(.047,.061,.136),hue,fringe*.28+light*.54);
	COLOR = vec4(tint,(1.0-daylight)*(.997-.89*light));
}
