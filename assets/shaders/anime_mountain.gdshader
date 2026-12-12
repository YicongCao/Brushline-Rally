shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://assets/shaders/painted_rock.gdshaderinc"

uniform vec3 sun_direction = vec3(-.6,.3,-.6);
uniform vec4 shade_color : source_color;
uniform vec4 lit_color : source_color;
uniform float layer = 0.0;
varying vec3 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float light = clamp(dot(normal,sun_direction)*.84+.08,0.0,1.0);
	vec3 tone = mix(shade_color.rgb,lit_color.rgb,light);
	vec3 stone = painted_rock(world,normal,tone);
	float haze = 1.0-exp(-length(VERTEX)*.00038-.14*layer);
	ALBEDO = mix(stone,mix(shade_color.rgb,lit_color.rgb,.44),clamp(haze,0.0,.94));
}
