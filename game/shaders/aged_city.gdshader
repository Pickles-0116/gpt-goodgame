shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D palette : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.7,0.73,0.74,1.0);
uniform bool textured = true;
varying vec3 world_at;

void vertex() {
	world_at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 base=tint.rgb;
	if(textured) base*=texture(palette,UV).rgb;
	float grey=dot(base,vec3(0.299,0.587,0.114));
	base=mix(vec3(grey),base,0.48);
	float weather=sin(world_at.x*1.7+world_at.z*0.8)*sin(world_at.z*1.3+world_at.y*0.6);
	float streak=0.5+0.5*sin(world_at.x*8.0+world_at.z*6.0);
	float damp=(1.0-smoothstep(0.2,2.2,world_at.y))*(0.12+0.15*streak);
	ALBEDO=base*(1.0-damp-0.10*smoothstep(0.2,0.9,weather));
	ROUGHNESS=0.98;
}
