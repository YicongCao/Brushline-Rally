shader_type spatial;
uniform float cinematic_time = -1.0;
float scene_time() { return cinematic_time >= 0.0 ? cinematic_time : TIME; }
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform bool grass_blades = false;
uniform sampler2D needles : filter_linear_mipmap, repeat_disable;
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 film_tint : source_color = vec4(0.0);
varying float canopy;
varying float film_leaves;
varying vec3 local;
varying float shade;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX;
	shade = .76+.18*sin(world.x*.81+world.z*.53)+.12*cos(world.x*2.81-world.z*1.76);
	canopy = smoothstep(2.0,5.5,VERTEX.y);
	film_leaves = smoothstep(1.1,2.8,VERTEX.y);
	float weight = grass_blades ? clamp(VERTEX.y / 0.65, 0.0, 1.0) : smoothstep(2.0, 8.0, VERTEX.y);
	float breeze = sin(world.x * 0.42 + world.z * 0.25 + scene_time() * 1.3);
	VERTEX.x += breeze * weight * (grass_blades ? 0.045 : 0.065);
	if (!grass_blades && UV.x>=0.0) NORMAL = normalize(mix(NORMAL,normalize(vec3(VERTEX.x,1.7,VERTEX.z)),.66*canopy));
	if (grass_blades) NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.82));
}

void fragment() {
	vec3 foliage = COLOR.rgb;
	if (UV.x>.1) {
		float alpha = texture(needles,UV).r;
		if (alpha<mix(.39,.19,smoothstep(12.0,85.0,length(VERTEX)))) discard;
		foliage *= .65+.65*alpha;
	} else if (UV.x<-.5) {
		vec2 bark_uv = vec2(atan(local.z,local.x)/TAU,local.y*.66);
		foliage *= .29+texture(bark,bark_uv).rgb*3.2;
	}
	if (film_tint.a>0.0) {
		float luminance = clamp(0.68+dot(COLOR.rgb,vec3(0.2126,0.7152,0.0722))*0.86,0.68,1.24);
		foliage = mix(foliage,film_tint.rgb*luminance,film_tint.a*(grass_blades ? 1.0 : film_leaves));
	}
	float root = mix(.49,1.0,smoothstep(.0,.3,local.y));
	ALBEDO = foliage*shade*root;
	if (grass_blades) ALBEDO = ALBEDO*1.55+vec3(.055,.041,.015)*root;
	else if (UV.x>=0.0) ALBEDO = ALBEDO*1.25+vec3(.027,.031,.012)*root;
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO*(grass_blades ? .18 : .07);
}

void light() {
	float diffuse = dot(NORMAL,LIGHT);
	float wrap = clamp((diffuse+.39)/1.39,.0,1.0);
	float back = pow(max(-dot(LIGHT,VIEW),0.0),4.0);
	float transmission = (grass_blades ? .42 : .58*canopy)*back;
	DIFFUSE_LIGHT += ALBEDO*(wrap+vec3(1.0,.86,.5)*transmission)*LIGHT_COLOR*ATTENUATION/PI;
}
