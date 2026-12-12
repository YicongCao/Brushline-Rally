shader_type spatial;
render_mode diffuse_burley;
#include "res://assets/shaders/painted_rock.gdshaderinc"

uniform bool road_mesh = false;
uniform bool desert = false;
uniform bool alpine_terrain = false;
uniform float wear_strength = .48;
uniform sampler2D wear_atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D loose : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D loose_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tar_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D verge : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D verge_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow : source_color, filter_linear_mipmap, repeat_enable;
uniform int mountain_section_count = 0;
uniform vec3 mountain_sections[4];
uniform vec3 grass_dark : source_color;
uniform vec3 grass_light : source_color;
uniform vec3 film_asphalt : source_color = vec3(0.0);
uniform float film_wetness = 0.0;
varying vec3 world;

float hash(vec2 point) {
	vec3 seed = fract(vec3(point.xyx)*.1031);
	seed += dot(seed,seed.yzx+33.33);
	return fract((seed.x+seed.y)*seed.z);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0),vec2(1.0),fract(point));
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),blend.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),blend.x),blend.y);
}

vec3 road_normal(vec3 point, vec2 uv, vec3 normal, vec2 slope) {
	vec3 right = cross(dFdy(point),normal);
	vec3 up = cross(normal,dFdx(point));
	vec3 tangent = right*dFdx(uv.x)+up*dFdy(uv.x);
	vec3 bitangent = right*dFdx(uv.y)+up*dFdy(uv.y);
	float scale = inversesqrt(max(max(dot(tangent,tangent),dot(bitangent,bitangent)),1e-12));
	return normalize(normal+(tangent*slope.x-bitangent*slope.y)*scale);
}

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	if (road_mesh && mountain_section_count>0) {
		float alpine = 0.0;
		for (int index=0; index<min(mountain_section_count,4); index++) {
			vec3 section = mountain_sections[index];
			alpine = max(alpine,smoothstep(section.x-35.0,section.x,UV.y)*(1.0-smoothstep(section.y-35.0,section.y,UV.y)));
		}
		if (abs(UV.x)>mix(22.0,UV2.x+3.5,alpine)) { discard; }
	}
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec2 ground_uv = world.xz*.29;
	float variation = noise(world.xz*.053)*.68+noise(world.xz*.31)*.32;
	vec3 debris = texture(verge,ground_uv).rgb;
	vec3 cover = texture(meadow,world.xz*.047).rgb;
	float coverage = clamp(.36+cover.g*2.2+variation*.32,0.0,1.0);
	vec3 turf = mix(grass_dark,grass_light,variation)*(.42+cover.g*3.5);
	vec3 color = mix(debris,turf*(.56+debris.g*3.8),coverage);
	if (desert) {
		float ripple = sin(world.x*6.1+world.z*2.2+sin(world.z*.73)*1.7);
		color = debris*vec3(1.02,1.12,1.28)*(.76+variation*.48+ripple*.042);
	}
	vec2 slope = texture(verge_normal,ground_uv).rg*2.0-1.0;
	vec3 surface_normal = normalize(normal+vec3(slope.x,0.0,-slope.y)*.65);
	float rough = .91;
	float spec = .26;
	if (!road_mesh) {
		float steep = smoothstep(.045,.32,1.0-abs(normal.y));
		vec3 rock = painted_rock(world,normal,desert ? vec3(.32,.132,.068) : vec3(.13,.133,.125));
		color = mix(color,rock,steep);
		surface_normal = normalize(mix(surface_normal,rock_normal(world*rock_scale,normal,.9),steep));
	} else {
		float half_width = UV2.x;
		float grain = noise(world.xz*3.1);
		float asphalt = clamp(COLOR.r,0.0,1.0);
		float mud = clamp(COLOR.b,0.0,1.0);
		float edge = abs(UV.x)-half_width+(grain-.5)*.29+(variation-.5)*.52;
		float lane = 1.0-smoothstep(-.12,.22,edge);
		float drift = (noise(vec2(0.0,UV.y*.046))-.5)*.42;
		float wheel = abs(abs(UV.x+drift)-.81);
		float track = 1.0-smoothstep(.05,.37,wheel+(grain-.5)*.12);
		float polish = track*(.55+.45*noise(UV*vec2(24.0,.55)));
		vec2 road_uv = UV+vec2(drift*.18,0.0);
		vec2 gravel_uv = road_uv*.355;
		vec3 gravel = texture(loose,gravel_uv).rgb;
		gravel *= desert ? vec3(1.11,1.04,1.0) : vec3(.76,1.10,1.52);
		if (desert && UV2.y>3.5) gravel = mix(gravel,debris,.68);
		vec3 dirt = texture(soil,road_uv*.34).rgb*vec3(1.2,1.8,2.55);
		vec3 tarmac = texture(tar,road_uv*.28).rgb;
		tarmac *= film_asphalt.r>0.0 ? film_asphalt*11.0 : vec3(.63,.675,.78);
		float paint = 1.0-smoothstep(.047,.072,abs(abs(UV.x)-half_width+.22));
		tarmac = mix(tarmac,vec3(.54,.52,.45),paint*clamp(.32+grain*tarmac.g*18.0,0.0,1.0));
		vec3 road = mix(mix(gravel,dirt,mud),tarmac,asphalt);
		float flank = smoothstep(half_width-.49,half_width+.08,abs(UV.x));
		road *= .80+variation*.34+flank*.12-polish*mix(.33,.13,asphalt);
		vec2 quadrant = mix(mix(vec2(1,0),vec2(0,1),step(.5,mud)),vec2(0),step(.5,asphalt));
		vec2 wear_uv = fract(road_uv/vec2(5.5,11.0));
		vec2 border = abs(wear_uv-.5)*2.0;
		float mask = (1.0-smoothstep(.72,.98,max(border.x,border.y)))*wear_strength;
		float wear = texture(wear_atlas,(quadrant+.04+wear_uv*.92)*.5).g;
		road *= mix(1.0,.82+wear*.7,mask);
		float shoulder = 1.0-smoothstep(.0,1.2,edge);
		color = mix(mix(color,mix(debris,gravel,.54),shoulder),road,lane);
		float moisture = max(film_wetness,COLOR.a);
		float damp = alpine_terrain ? smoothstep(.38,.74,variation*.65+grain*.15+polish*.24) : 0.0;
		float wet = clamp(max(moisture,damp*.84)+mud*.22,0.0,1.0)*lane;
		color *= 1.0-wet*.4;
		rough = mix(.88-polish*.14-asphalt*.10-mud*.24,.14,wet);
		spec = mix(.30,.55,wet);
		vec2 bumps = mix(texture(loose_normal,gravel_uv).rg,texture(soil_normal,road_uv*.34).rg,mud);
		bumps = mix(bumps,texture(tar_normal,road_uv*.28).rg,asphalt)*2.0-1.0;
		bumps *= (.78-.35*polish-.29*asphalt)*(1.0-.82*wet);
		surface_normal = normalize(mix(surface_normal,road_normal(world,UV,normal,bumps),lane));
	}
	ALBEDO = color;
	NORMAL = mat3(VIEW_MATRIX)*surface_normal;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
