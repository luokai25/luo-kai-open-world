shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec4 shallow_color : source_color = vec4(0.10,0.32,0.34,0.82);
uniform vec4 deep_color : source_color = vec4(0.025,0.12,0.18,0.94);
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float wave_scale = 0.16;
void fragment(){
	float w1=sin(UV.x*38.0+TIME*1.2);
	float w2=sin(UV.y*27.0-TIME*.8);
	float w3=sin((UV.x+UV.y)*54.0+TIME*1.55);
	float w=(w1+w2+w3*.25)/2.25;
	float dx=cos(UV.x*38.0+TIME*1.2)*wave_scale+cos((UV.x+UV.y)*54.0+TIME*1.55)*wave_scale*.2;
	float dz=cos(UV.y*27.0-TIME*.8)*wave_scale+cos((UV.x+UV.y)*54.0+TIME*1.55)*wave_scale*.2;
	vec3 n=normalize(vec3(dx,1.0,dz));
	vec3 base=mix(shallow_color.rgb,deep_color.rgb,clamp(.5+w*.22,0.0,1.0));
	vec2 reflect_uv=clamp(SCREEN_UV+vec2(dx,dz)*.018,vec2(0.002),vec2(.998));
	vec3 reflected=texture(screen_texture,reflect_uv).rgb;
	float fresnel=pow(1.0-clamp(dot(n,normalize(VIEW)),0.0,1.0),4.0);
	ALBEDO=mix(base,reflected,.16+fresnel*.42);
	ROUGHNESS=.12;
	METALLIC=.28;
	ALPHA=.90;
	NORMAL=n;
}
